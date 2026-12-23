-- Scheduled work, billing events and live updates.

-- Due alerts ---------------------------------------------------------------------------------
-- Tasks due today or overdue, follow-ups due, overdue invoices and a trial about to end. "Today"
-- is the business's own date. Runs hourly; each alert is created once (see notifications_once).

create or replace function private.sync_due_alerts() returns void
language plpgsql security definer set search_path = '' as $$
begin
  -- Tasks due today
  insert into public.notifications (business_id, member_id, title, body, route, key)
  select t.business_id, t.assignee_id, 'Task due today', t.title, '/work/tasks/' || t.id,
         'task-due:' || t.id || ':' || t.due
  from public.tasks t
  join public.businesses b on b.id = t.business_id
  join public.members m on m.id = t.assignee_id and m.active
  where t.status <> 'completed' and t.due = (now() at time zone b.timezone)::date
  on conflict (member_id, key) do nothing;

  -- Tasks overdue
  insert into public.notifications (business_id, member_id, title, body, route, key)
  select t.business_id, t.assignee_id, 'Task overdue', t.title, '/work/tasks/' || t.id,
         'task-overdue:' || t.id
  from public.tasks t
  join public.businesses b on b.id = t.business_id
  join public.members m on m.id = t.assignee_id and m.active
  where t.status <> 'completed' and t.due < (now() at time zone b.timezone)::date
  on conflict (member_id, key) do nothing;

  -- Follow-ups due today or earlier, on open leads
  insert into public.notifications (business_id, member_id, title, body, route, key)
  select l.business_id, l.owner_id, 'Follow-up due',
         case when l.company = '' then l.name else l.name || ', ' || l.company end,
         '/leads/' || l.id, 'followup:' || l.id || ':' || l.follow_up
  from public.leads l
  join public.businesses b on b.id = l.business_id
  join public.members m on m.id = l.owner_id and m.active
  where not l.archived and l.stage not in ('won', 'lost')
    and l.follow_up <= (now() at time zone b.timezone)::date
  on conflict (member_id, key) do nothing;

  -- Overdue invoices, for owners and admins
  insert into public.notifications (business_id, member_id, title, body, route, key)
  select i.business_id, m.id, 'Invoice ' || i.number || ' is overdue',
         coalesce(private.customer_name(i.customer_id), 'A customer') || ' has an unpaid balance',
         '/billing/invoices/' || i.id, 'invoice-overdue:' || i.id
  from public.invoices i
  join public.businesses b on b.id = i.business_id
  join public.members m on m.business_id = i.business_id and m.active and m.role in ('owner', 'admin')
  where i.status = 'issued' and i.due_date < (now() at time zone b.timezone)::date
    and i.total > (select coalesce(sum(p.amount), 0) from public.payments p where p.invoice_id = i.id)
  on conflict (member_id, key) do nothing;

  -- Trial ending in 3 days or fewer, for the owner
  insert into public.notifications (business_id, member_id, title, body, route, key)
  select s.business_id, m.id,
         case when d.days_left = 0 then 'Your free trial ends today'
              when d.days_left = 1 then 'Your free trial ends in 1 day'
              else 'Your free trial ends in ' || d.days_left || ' days' end,
         'Choose a plan to keep using ADVIO.', '/subscription', 'trial-ending:' || d.days_left
  from public.subscriptions s
  join public.members m on m.business_id = s.business_id and m.role = 'owner' and m.active
  cross join lateral (select greatest(ceil(extract(epoch from s.trial_ends_at - now()) / 86400), 0)::int
                      as days_left) d
  where s.state = 'trialing' and d.days_left <= 3
  on conflict (member_id, key) do nothing;
end $$;

-- Subscription states that time changes: trials and cancelled plans run out. The workspace is
-- already locked by private.is_open the moment the date passes; this keeps the stored state honest.
create or replace function private.expire_subscriptions() returns void
language sql security definer set search_path = '' as $$
  update public.subscriptions set state = 'expired'
  where (state = 'trialing' and trial_ends_at <= now())
     or (state = 'cancelled' and (renews_at is null or renews_at <= now()))
$$;

-- Billing events -----------------------------------------------------------------------------
-- Called only by the billing-webhook function (service role) after it has checked the
-- signature. Provider-neutral: the function maps the provider's event to one of these types.
-- Returns 'applied', or 'duplicate' if this event id was seen before.

create or replace function public.apply_billing_event(
  event_id text,
  event_type text,
  business uuid,
  period_end timestamptz default null,
  payload jsonb default '{}'
) returns text
language plpgsql security definer set search_path = '' as $$
declare
  next_state text := case event_type
    when 'subscription.activated' then 'active'
    when 'subscription.renewed' then 'active'
    when 'payment.failed' then 'pastDue'
    when 'subscription.cancelled' then 'cancelled'
    when 'subscription.expired' then 'expired'
    when 'subscription.suspended' then 'suspended'
  end;
begin
  if next_state is null then
    raise exception 'Unknown billing event type: %', event_type using errcode = '22023';
  end if;
  if not exists (select 1 from public.subscriptions where business_id = business) then
    raise exception 'Unknown business' using errcode = 'P0002';
  end if;
  insert into public.billing_events (id, business_id, type, payload)
    values (event_id, business, event_type, coalesce(payload, '{}'))
    on conflict (id) do nothing;
  if not found then
    return 'duplicate';
  end if;
  update public.subscriptions set
    state = next_state,
    renews_at = coalesce(period_end, renews_at),
    provider = coalesce(payload ->> 'provider', provider),
    provider_customer_id = coalesce(payload ->> 'customer_id', provider_customer_id),
    provider_subscription_id = coalesce(payload ->> 'subscription_id', provider_subscription_id)
  where business_id = business;
  return 'applied';
end $$;

revoke execute on function public.apply_billing_event(text, text, uuid, timestamptz, jsonb)
  from public, anon, authenticated;
grant execute on function public.apply_billing_event(text, text, uuid, timestamptz, jsonb)
  to service_role;

-- Schedule (Supabase has pg_cron; local test databases may not) -----------------------------

do $$
begin
  if exists (select 1 from pg_available_extensions where name = 'pg_cron') then
    create extension if not exists pg_cron;
    perform cron.schedule('advio-due-alerts', '5 * * * *', 'select private.sync_due_alerts()');
    perform cron.schedule('advio-expire-subscriptions', '*/15 * * * *',
                          'select private.expire_subscriptions()');
  end if;
end $$;

-- Live updates: the app listens to these tables. Realtime still applies row-level security.

do $$
declare t text;
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    foreach t in array array['businesses', 'members', 'subscriptions', 'customers', 'leads',
      'projects', 'tasks', 'activities', 'quotations', 'invoices', 'payments', 'expenses',
      'notifications']
    loop
      execute format('alter publication supabase_realtime add table public.%I', t);
    end loop;
  end if;
end $$;
