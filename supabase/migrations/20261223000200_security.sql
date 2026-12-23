-- Who can see and change what.
--
--   Owner    everything, including the subscription. Exactly one per business.
--   Admin    everything except the subscription; manages managers and staff.
--   Manager  all business records and money; cannot manage the team or settings.
--   Staff    only the leads and tasks assigned to them, the projects they lead or work on, and the
--            customers behind those. No money: quotations, invoices, payments, expenses, reports.
--
-- A locked workspace (trial over, plan expired or suspended) stays readable but nothing can be
-- written until the owner subscribes. Data is never deleted.
--
-- The helpers below are security definer so policies can ask "who am I here" without tripping
-- over the policies on members themselves. They live in the private schema, which the API does
-- not expose.

grant usage on schema private to authenticated, service_role;

create or replace function private.my_member() returns public.members
language sql stable security definer set search_path = '' as $$
  select m from public.members m where m.user_id = auth.uid() and m.active
$$;

create or replace function private.my_business() returns uuid
language sql stable security definer set search_path = '' as $$
  select business_id from public.members where user_id = auth.uid() and active
$$;

create or replace function private.my_member_id() returns uuid
language sql stable security definer set search_path = '' as $$
  select id from public.members where user_id = auth.uid() and active
$$;

create or replace function private.my_role() returns text
language sql stable security definer set search_path = '' as $$
  select role from public.members where user_id = auth.uid() and active
$$;

-- Owner, admin or manager: sees every record and the money.
create or replace function private.sees_all() returns boolean
language sql stable security definer set search_path = '' as $$
  select coalesce(private.my_role() in ('owner', 'admin', 'manager'), false)
$$;

-- Whether a business's workspace is open for changes. Mirrors Subscription.isLocked in the app.
create or replace function private.is_open(bid uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select coalesce((
    select case s.state
      when 'active' then true
      when 'pastDue' then true
      when 'trialing' then s.trial_ends_at > now()
      when 'cancelled' then s.renews_at is not null and s.renews_at > now()
      else false
    end
    from public.subscriptions s where s.business_id = bid
  ), false)
$$;

create or replace function private.i_can_write() returns boolean
language sql stable security definer set search_path = '' as $$
  select private.my_business() is not null and private.is_open(private.my_business())
$$;

-- What staff may see beyond their own leads and tasks: the projects they lead or have a task in,
-- and the customers behind their leads, tasks and projects.
create or replace function private.my_project_ids() returns setof uuid
language sql stable security definer set search_path = '' as $$
  select p.id from public.projects p
  where p.business_id = private.my_business()
    and (p.owner_id = private.my_member_id()
      or exists (select 1 from public.tasks t
                 where t.project_id = p.id and t.assignee_id = private.my_member_id()))
$$;

create or replace function private.my_customer_ids() returns setof uuid
language sql stable security definer set search_path = '' as $$
  select customer_id from public.leads
    where business_id = private.my_business() and owner_id = private.my_member_id()
      and customer_id is not null
  union
  select customer_id from public.tasks
    where business_id = private.my_business() and assignee_id = private.my_member_id()
      and customer_id is not null
  union
  select customer_id from public.projects where id in (select private.my_project_ids())
$$;

grant execute on all functions in schema private to authenticated, service_role;

-- Team rules ---------------------------------------------------------------------------------
-- Enforced in a trigger because they compare the old and new row and the person making the
-- change. The server itself (no signed-in user, e.g. service role or scheduled jobs) is trusted.

create or replace function private.guard_member_change() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  me public.members := private.my_member();
begin
  if auth.uid() is null then
    return new;
  end if;
  if me.id is null or me.business_id <> old.business_id then
    raise exception 'Not a member of this business' using errcode = '42501';
  end if;
  if new.business_id <> old.business_id or new.user_id is distinct from old.user_id
     or new.email <> old.email then
    raise exception 'Business, login and email cannot be changed here' using errcode = '42501';
  end if;

  if new.role <> old.role or new.active <> old.active then
    if old.id = me.id then
      raise exception 'You cannot change your own role or access' using errcode = '42501';
    end if;
    if old.role = 'owner' or new.role = 'owner' then
      raise exception 'The owner''s role cannot be changed or given away here' using errcode = '42501';
    end if;
  end if;

  if old.id <> me.id then
    -- Editing someone else: owners manage everyone, admins manage managers and staff.
    if not (me.role = 'owner'
            or (me.role = 'admin' and old.role in ('manager', 'staff')
                and new.role in ('manager', 'staff'))) then
      raise exception 'You cannot change this person' using errcode = '42501';
    end if;
  end if;
  return new;
end $$;

create trigger guard_member_change before update on public.members
  for each row execute function private.guard_member_change();

-- Staff can only link their tasks to projects and customers they can already see, so a task can
-- never be used to peek at another customer.
create or replace function private.guard_staff_task() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null or private.sees_all() then
    return new;
  end if;
  if new.project_id is not null
     and (tg_op = 'INSERT' or new.project_id is distinct from old.project_id)
     and new.project_id not in (select private.my_project_ids()) then
    raise exception 'You can only link tasks to your own projects' using errcode = '42501';
  end if;
  if new.customer_id is not null
     and (tg_op = 'INSERT' or new.customer_id is distinct from old.customer_id)
     and new.customer_id not in (select private.my_customer_ids()) then
    raise exception 'You can only link tasks to your own customers' using errcode = '42501';
  end if;
  return new;
end $$;

create trigger guard_staff_task before insert or update on public.tasks
  for each row execute function private.guard_staff_task();

-- Row-level security -------------------------------------------------------------------------

alter table public.businesses enable row level security;
alter table public.members enable row level security;
alter table public.subscriptions enable row level security;
alter table public.customers enable row level security;
alter table public.leads enable row level security;
alter table public.quotations enable row level security;
alter table public.projects enable row level security;
alter table public.tasks enable row level security;
alter table public.activities enable row level security;
alter table public.invoices enable row level security;
alter table public.payments enable row level security;
alter table public.expenses enable row level security;
alter table public.document_counters enable row level security;
alter table public.notifications enable row level security;
alter table public.audit_log enable row level security;
alter table public.device_tokens enable row level security;
alter table public.billing_events enable row level security;

-- Business settings: everyone in the business reads them; owner and admin change them.
create policy "members read their business" on public.businesses for select to authenticated
  using (id = (select private.my_business()));
create policy "owner and admin edit settings" on public.businesses for update to authenticated
  using (id = (select private.my_business()) and (select private.my_role()) in ('owner', 'admin')
         and (select private.i_can_write()))
  with check (id = (select private.my_business()));

-- Team: everyone sees the team (names on assignments). Changes are checked by the trigger above.
create policy "members read the team" on public.members for select to authenticated
  using (business_id = (select private.my_business()));
create policy "people edit themselves, owner and admin edit the team" on public.members
  for update to authenticated
  using (business_id = (select private.my_business()) and (select private.i_can_write())
         and (id = (select private.my_member_id())
              or (select private.my_role()) in ('owner', 'admin')))
  with check (business_id = (select private.my_business()));

create policy "members read the subscription" on public.subscriptions for select to authenticated
  using (business_id = (select private.my_business()));

-- Leads: staff see and change only their own, and anything they create is theirs.
create policy "read leads" on public.leads for select to authenticated
  using (business_id = (select private.my_business())
         and ((select private.sees_all()) or owner_id = (select private.my_member_id())));
create policy "add leads" on public.leads for insert to authenticated
  with check (business_id = (select private.my_business()) and (select private.i_can_write())
              and ((select private.sees_all()) or owner_id = (select private.my_member_id())));
create policy "edit leads" on public.leads for update to authenticated
  using (business_id = (select private.my_business()) and (select private.i_can_write())
         and ((select private.sees_all()) or owner_id = (select private.my_member_id())))
  with check (business_id = (select private.my_business())
              and ((select private.sees_all()) or owner_id = (select private.my_member_id())));
create policy "managers delete leads" on public.leads for delete to authenticated
  using (business_id = (select private.my_business()) and (select private.sees_all())
         and (select private.i_can_write()));

-- Customers and projects: staff read the ones connected to their work; managers and up change them.
create policy "read customers" on public.customers for select to authenticated
  using (business_id = (select private.my_business())
         and ((select private.sees_all()) or id in (select private.my_customer_ids())));
create policy "read projects" on public.projects for select to authenticated
  using (business_id = (select private.my_business())
         and ((select private.sees_all()) or id in (select private.my_project_ids())));

-- Tasks: staff see, add and update their own (and cannot hand them to someone else).
create policy "read tasks" on public.tasks for select to authenticated
  using (business_id = (select private.my_business())
         and ((select private.sees_all()) or assignee_id = (select private.my_member_id())));
create policy "add tasks" on public.tasks for insert to authenticated
  with check (business_id = (select private.my_business()) and (select private.i_can_write())
              and ((select private.sees_all()) or assignee_id = (select private.my_member_id())));
create policy "edit tasks" on public.tasks for update to authenticated
  using (business_id = (select private.my_business()) and (select private.i_can_write())
         and ((select private.sees_all()) or assignee_id = (select private.my_member_id())))
  with check (business_id = (select private.my_business())
              and ((select private.sees_all()) or assignee_id = (select private.my_member_id())));
create policy "managers delete tasks" on public.tasks for delete to authenticated
  using (business_id = (select private.my_business()) and (select private.sees_all())
         and (select private.i_can_write()));

-- Records only owner, admin and manager change (customers, projects) or see at all (money).
do $$
declare t text;
begin
  foreach t in array array['customers', 'projects', 'quotations', 'invoices', 'payments', 'expenses']
  loop
    if t not in ('customers', 'projects') then
      execute format($f$
        create policy "managers read %1$s" on public.%1$I for select to authenticated
          using (business_id = (select private.my_business()) and (select private.sees_all()))
      $f$, t);
    end if;
    execute format($f$
      create policy "managers add %1$s" on public.%1$I for insert to authenticated
        with check (business_id = (select private.my_business()) and (select private.sees_all())
                    and (select private.i_can_write()))
    $f$, t);
    execute format($f$
      create policy "managers edit %1$s" on public.%1$I for update to authenticated
        using (business_id = (select private.my_business()) and (select private.sees_all())
               and (select private.i_can_write()))
        with check (business_id = (select private.my_business()))
    $f$, t);
    if t <> 'invoices' then
      execute format($f$
        create policy "managers delete %1$s" on public.%1$I for delete to authenticated
          using (business_id = (select private.my_business()) and (select private.sees_all())
                 and (select private.i_can_write()))
      $f$, t);
    end if;
  end loop;
end $$;

-- Only drafts can be deleted; issued invoices are cancelled instead, so the numbering has no gaps.
create policy "managers delete draft invoices" on public.invoices for delete to authenticated
  using (business_id = (select private.my_business()) and (select private.sees_all())
         and (select private.i_can_write()) and status = 'draft');

-- Timeline entries follow the record they belong to: if you can see the lead, customer or task,
-- you can see and add to its timeline. Entries are signed by whoever adds them.
create policy "read timeline" on public.activities for select to authenticated
  using (business_id = (select private.my_business())
         and (exists (select 1 from public.leads l where l.id = lead_id)
              or exists (select 1 from public.customers c where c.id = customer_id)
              or exists (select 1 from public.tasks t where t.id = task_id)));
create policy "add to timeline" on public.activities for insert to authenticated
  with check (business_id = (select private.my_business()) and (select private.i_can_write())
              and by_id = (select private.my_member_id())
              and (exists (select 1 from public.leads l where l.id = lead_id)
                   or exists (select 1 from public.customers c where c.id = customer_id)
                   or exists (select 1 from public.tasks t where t.id = task_id)));
create policy "remove own timeline entries" on public.activities for delete to authenticated
  using (business_id = (select private.my_business()) and (select private.i_can_write())
         and (by_id = (select private.my_member_id()) or (select private.sees_all())));

-- Alerts: each person sees and clears only their own. Marking read works even while locked.
create policy "read own alerts" on public.notifications for select to authenticated
  using (member_id = (select private.my_member_id()));
create policy "mark own alerts read" on public.notifications for update to authenticated
  using (member_id = (select private.my_member_id()))
  with check (member_id = (select private.my_member_id()));
create policy "clear own alerts" on public.notifications for delete to authenticated
  using (member_id = (select private.my_member_id()));

create policy "owner and admin read the audit log" on public.audit_log for select to authenticated
  using (business_id = (select private.my_business())
         and (select private.my_role()) in ('owner', 'admin'));

create policy "own devices" on public.device_tokens for all to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

-- document_counters and billing_events: no policies, so only the server touches them.

-- Table privileges ---------------------------------------------------------------------------
-- Signed-out visitors get nothing. Signed-in people get only the operations the app uses;
-- row-level security then narrows them to the right rows. Columns the server owns (ids,
-- business, totals, numbers, timestamps) are left out of insert and update grants.

revoke all on all tables in schema public from anon, authenticated;

grant select on all tables in schema public to authenticated;
revoke select on public.document_counters, public.billing_events from authenticated;

grant update (name, type, currency, timezone, email, phone, address, tax_label, tax_rate,
  quote_prefix, invoice_prefix, terms) on public.businesses to authenticated;
grant update (name, phone, role, active) on public.members to authenticated;

grant insert (id, business_id, name, company, phone, email, address, notes, archived, lead_id),
  update (name, company, phone, email, address, notes, archived),
  delete on public.customers to authenticated;
-- leads.customer_id is set only by convert_lead().
grant insert (id, business_id, name, company, phone, email, source, stage, owner_id, value, notes,
    follow_up, archived),
  update (name, company, phone, email, source, stage, owner_id, value, notes, follow_up, archived),
  delete on public.leads to authenticated;
grant insert (id, business_id, customer_id, date, valid_until, items, discount, tax_rate, terms, status),
  update (customer_id, date, valid_until, items, discount, tax_rate, terms, status),
  delete on public.quotations to authenticated;
grant insert (id, business_id, customer_id, name, status, owner_id, start_date, end_date,
    quotation_id, description, milestones),
  update (customer_id, name, status, owner_id, start_date, end_date, description, milestones),
  delete on public.projects to authenticated;
grant insert (id, business_id, title, description, status, priority, due, assignee_id, project_id,
    customer_id),
  update (title, description, status, priority, due, assignee_id, project_id, customer_id),
  delete on public.tasks to authenticated;
grant insert (id, business_id, lead_id, customer_id, task_id, body, by_id),
  delete on public.activities to authenticated;
grant insert (id, business_id, customer_id, quotation_id, issue_date, due_date, items, discount,
    tax_rate, terms, status),
  update (customer_id, issue_date, due_date, items, discount, tax_rate, terms, status),
  delete on public.invoices to authenticated;
grant insert (id, business_id, invoice_id, amount, date, method, note),
  delete on public.payments to authenticated;
grant insert (id, business_id, title, amount, date, category, vendor, note, project_id),
  update (title, amount, date, category, vendor, note, project_id),
  delete on public.expenses to authenticated;
grant update (read), delete on public.notifications to authenticated;
grant insert, update, delete on public.device_tokens to authenticated;

grant all on all tables in schema public to service_role;
