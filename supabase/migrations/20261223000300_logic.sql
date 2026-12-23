-- Rules the database enforces itself, so every client (phone, web, scripts) gets the same result.

-- Line items and totals ----------------------------------------------------------------------
-- items: [{ "description": text, "quantity": number > 0, "rate": number >= 0 }]
-- Same arithmetic as Totals in the app: tax applies after the discount, never below zero.

create or replace function private.apply_totals() returns trigger
language plpgsql set search_path = '' as $$
declare
  item jsonb;
  subtotal numeric := 0;
  taxable numeric;
begin
  if jsonb_typeof(new.items) <> 'array' then
    raise exception 'Line items must be a list' using errcode = '22023';
  end if;
  if jsonb_array_length(new.items) > 200 then
    raise exception 'Too many line items' using errcode = '22023';
  end if;
  for item in select * from jsonb_array_elements(new.items) loop
    if jsonb_typeof(item) <> 'object'
       or jsonb_typeof(item -> 'description') <> 'string'
       or length(btrim(item ->> 'description')) = 0
       or jsonb_typeof(item -> 'quantity') <> 'number' or (item ->> 'quantity')::numeric <= 0
       or jsonb_typeof(item -> 'rate') <> 'number' or (item ->> 'rate')::numeric < 0 then
      raise exception 'Each line item needs a description, a quantity above 0 and a rate'
        using errcode = '22023';
    end if;
    subtotal := subtotal + (item ->> 'quantity')::numeric * (item ->> 'rate')::numeric;
  end loop;
  taxable := greatest(subtotal - new.discount, 0);
  new.subtotal := round(subtotal, 2);
  new.tax := round(taxable * new.tax_rate / 100, 2);
  new.total := round(taxable, 2) + new.tax;
  return new;
end $$;

create trigger apply_totals before insert or update of items, discount, tax_rate
  on public.quotations for each row execute function private.apply_totals();
create trigger apply_totals before insert or update of items, discount, tax_rate
  on public.invoices for each row execute function private.apply_totals();

-- Document numbers ---------------------------------------------------------------------------
-- QT-0001, INV-0001, ... from the business's prefixes. Numbers are given by the server and never
-- change; a counter row per business makes this safe when two people save at once.

create or replace function private.assign_number() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  doc_kind text := case tg_table_name when 'quotations' then 'quotation' else 'invoice' end;
  prefix text;
  n integer;
begin
  if tg_op = 'UPDATE' then
    new.number := old.number;
    return new;
  end if;
  select case doc_kind when 'quotation' then quote_prefix else invoice_prefix end
    into prefix from public.businesses where id = new.business_id;
  insert into public.document_counters as c (business_id, kind, last_value)
    values (new.business_id, doc_kind, 1)
    on conflict on constraint document_counters_pkey do update set last_value = c.last_value + 1
    returning last_value into n;
  new.number := upper(prefix) || '-' || lpad(n::text, 4, '0');
  return new;
end $$;

create trigger assign_number before insert or update on public.quotations
  for each row execute function private.assign_number();
create trigger assign_number before insert or update on public.invoices
  for each row execute function private.assign_number();

-- Status rules -------------------------------------------------------------------------------

create or replace function private.guard_invoice() returns trigger
language plpgsql set search_path = '' as $$
begin
  if tg_op = 'UPDATE' and old.status = 'cancelled' and new.status <> 'cancelled' then
    raise exception 'A cancelled invoice cannot be reopened' using errcode = '22023';
  end if;
  if tg_op = 'UPDATE' and old.status <> 'draft' and new.status = 'draft' then
    raise exception 'An issued invoice cannot go back to draft' using errcode = '22023';
  end if;
  if tg_op = 'UPDATE' and new.status = 'cancelled' and old.status <> 'cancelled'
     and exists (select 1 from public.payments where invoice_id = new.id) then
    raise exception 'Remove the payments before cancelling this invoice' using errcode = '22023';
  end if;
  return new;
end $$;

create trigger guard_invoice before update on public.invoices
  for each row execute function private.guard_invoice();

-- Payments: only on issued invoices, never more than what is still owed.
create or replace function private.guard_payment() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  inv public.invoices;
  paid numeric;
begin
  select * into inv from public.invoices
    where id = new.invoice_id and business_id = new.business_id for update;
  if inv.status <> 'issued' then
    raise exception 'Payments can only be recorded on issued invoices' using errcode = '22023';
  end if;
  select coalesce(sum(amount), 0) into paid from public.payments where invoice_id = inv.id;
  if paid + new.amount > inv.total then
    raise exception 'This is more than the % still owed', inv.total - paid using errcode = '22023';
  end if;
  new.recorded_by := coalesce(new.recorded_by, private.my_member_id());
  return new;
end $$;

create trigger guard_payment before insert on public.payments
  for each row execute function private.guard_payment();

create or replace function private.stamp_expense() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  new.by_id := coalesce(new.by_id, private.my_member_id());
  return new;
end $$;

create trigger stamp_expense before insert on public.expenses
  for each row execute function private.stamp_expense();

-- Alerts -------------------------------------------------------------------------------------
-- Same alerts, titles and keys as the app shows in the demo. A key makes each alert one-off.

create or replace function private.notify(
  bid uuid, recipients uuid[], title text, body text, route text, key text
) returns void
language sql security definer set search_path = '' as $$
  insert into public.notifications (business_id, member_id, title, body, route, key)
  select bid, m.id, title, body, route, key
  from public.members m
  where m.business_id = bid and m.active and m.id = any(recipients)
  on conflict (member_id, key) do nothing
$$;

-- Owners and admins, except whoever made the change.
create or replace function private.managers_except_me(bid uuid) returns uuid[]
language sql stable security definer set search_path = '' as $$
  select coalesce(array_agg(id), '{}') from public.members
  where business_id = bid and active and role in ('owner', 'admin')
    and id is distinct from private.my_member_id()
$$;

create or replace function private.customer_name(cid uuid) returns text
language sql stable security definer set search_path = '' as $$
  select coalesce(nullif(company, ''), name) from public.customers where id = cid
$$;

create or replace function private.alert_on_change() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.my_member_id();
begin
  case tg_table_name
  when 'leads' then
    if new.owner_id is not null and new.owner_id is distinct from me
       and (tg_op = 'INSERT' or new.owner_id is distinct from old.owner_id) then
      perform private.notify(new.business_id, array[new.owner_id], 'A lead was assigned to you',
        case when new.company = '' then new.name else new.name || ', ' || new.company end,
        '/leads/' || new.id, 'lead-assigned:' || new.id || ':' || new.owner_id);
    end if;
  when 'tasks' then
    if new.assignee_id is not null and new.assignee_id is distinct from me
       and (tg_op = 'INSERT' or new.assignee_id is distinct from old.assignee_id) then
      perform private.notify(new.business_id, array[new.assignee_id], 'A task was assigned to you',
        new.title, '/work/tasks/' || new.id, 'task-assigned:' || new.id || ':' || new.assignee_id);
    end if;
  when 'quotations' then
    if new.status in ('accepted', 'rejected')
       and (tg_op = 'INSERT' or new.status is distinct from old.status) then
      perform private.notify(new.business_id, private.managers_except_me(new.business_id),
        'Quotation ' || new.number || ' was ' || new.status,
        coalesce(private.customer_name(new.customer_id), ''),
        '/billing/quotations/' || new.id, 'quotation-' || new.status || ':' || new.id);
    end if;
  when 'invoices' then
    if new.status = 'issued' and (tg_op = 'INSERT' or old.status = 'draft') then
      perform private.notify(new.business_id, private.managers_except_me(new.business_id),
        'Invoice ' || new.number || ' was issued',
        coalesce(private.customer_name(new.customer_id), ''),
        '/billing/invoices/' || new.id, 'invoice-issued:' || new.id);
    end if;
  when 'payments' then
    perform private.notify(new.business_id, private.managers_except_me(new.business_id),
      'Payment of ' || b.currency || ' ' || to_char(new.amount, 'FM999,999,999,990.00') || ' recorded',
      coalesce(private.customer_name(i.customer_id), '') || ', ' || i.number,
      '/billing/invoices/' || i.id, 'payment:' || new.id)
    from public.invoices i join public.businesses b on b.id = i.business_id
    where i.id = new.invoice_id;
  end case;
  return null;
end $$;

create trigger alert_on_change after insert or update of owner_id on public.leads
  for each row execute function private.alert_on_change();
create trigger alert_on_change after insert or update of assignee_id on public.tasks
  for each row execute function private.alert_on_change();
create trigger alert_on_change after insert or update of status on public.quotations
  for each row execute function private.alert_on_change();
create trigger alert_on_change after insert or update of status on public.invoices
  for each row execute function private.alert_on_change();
create trigger alert_on_change after insert on public.payments
  for each row execute function private.alert_on_change();

-- Audit trail --------------------------------------------------------------------------------
-- Who changed what and when. For updates only the changed columns are kept.

create or replace function private.audit() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  before jsonb := case when tg_op <> 'INSERT' then to_jsonb(old) end;
  after jsonb := case when tg_op <> 'DELETE' then to_jsonb(new) end;
  diff jsonb := '{}';
  k text;
begin
  if tg_op = 'UPDATE' then
    for k in select jsonb_object_keys(after) loop
      if k <> 'updated_at' and after -> k is distinct from before -> k then
        diff := diff || jsonb_build_object(k, after -> k);
      end if;
    end loop;
    if diff = '{}' then
      return null;
    end if;
  elsif tg_op = 'INSERT' then
    diff := after;
  end if;
  insert into public.audit_log (business_id, actor_user_id, table_name, row_id, action, changes)
  values (
    coalesce(after ->> 'business_id', before ->> 'business_id', after ->> 'id', before ->> 'id')::uuid,
    auth.uid(), tg_table_name, coalesce(after ->> 'id', before ->> 'id')::uuid, lower(tg_op), diff);
  return null;
end $$;

do $$
declare t text;
begin
  foreach t in array array['businesses', 'members', 'subscriptions', 'customers', 'leads',
    'quotations', 'projects', 'tasks', 'invoices', 'payments', 'expenses']
  loop
    execute format(
      'create trigger audit after insert or update or delete on public.%I
       for each row execute function private.audit()', t);
  end loop;
end $$;

-- Linking logins to invitations --------------------------------------------------------------
-- When someone confirms an email that was invited, their login is attached to that member.

create or replace function private.link_invited_login() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.email_confirmed_at is not null and new.email is not null
     and not exists (select 1 from public.members where user_id = new.id) then
    update public.members set user_id = new.id
    where id = (select id from public.members
                where user_id is null and active and lower(email) = lower(new.email)
                order by created_at limit 1);
  end if;
  return new;
end $$;

create trigger link_invited_login after insert or update of email_confirmed_at on auth.users
  for each row execute function private.link_invited_login();

-- RPCs the app calls -------------------------------------------------------------------------

-- Sets up a new business for the signed-in person: the business, them as its owner, and a
-- 7-day trial. Called once, from onboarding.
create or replace function public.create_business(
  business_name text,
  business_type text default '',
  owner_name text default null,
  currency text default 'INR'
) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := auth.uid();
  login auth.users;
  bid uuid;
begin
  if uid is null then
    raise exception 'Sign in first' using errcode = '42501';
  end if;
  if exists (select 1 from public.members where user_id = uid) then
    raise exception 'This account already belongs to a business' using errcode = '23505';
  end if;
  select * into login from auth.users where id = uid;
  insert into public.businesses (name, type, currency, email)
    values (btrim(business_name), coalesce(business_type, ''), currency, coalesce(login.email, ''))
    returning id into bid;
  insert into public.members (business_id, user_id, name, email, role)
    values (bid, uid,
      coalesce(nullif(btrim(owner_name), ''), login.raw_user_meta_data ->> 'name',
               split_part(login.email, '@', 1)),
      login.email, 'owner');
  insert into public.subscriptions (business_id, state, trial_ends_at)
    values (bid, 'trialing', now() + interval '7 days');
  return bid;
end $$;

-- Adds someone to the team. The invite-member function calls this with the inviter's own login,
-- then emails the invitation; the login is linked when they confirm it.
create or replace function public.invite_member(
  member_name text, member_email text, member_role text, member_phone text default ''
) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  me public.members := private.my_member();
  new_id uuid;
begin
  if me.id is null then
    raise exception 'Not a member of a business' using errcode = '42501';
  end if;
  if not private.is_open(me.business_id) then
    raise exception 'The workspace is locked' using errcode = '42501';
  end if;
  if not (me.role = 'owner' and member_role in ('admin', 'manager', 'staff')
          or me.role = 'admin' and member_role in ('manager', 'staff')) then
    raise exception 'You cannot add someone with this role' using errcode = '42501';
  end if;
  insert into public.members (business_id, name, email, phone, role)
    values (me.business_id, btrim(member_name), lower(btrim(member_email)),
            coalesce(member_phone, ''), member_role)
    returning id into new_id;
  -- Someone who already has a confirmed login (and no business) is linked straight away.
  update public.members m set user_id = u.id
    from auth.users u
    where m.id = new_id and lower(u.email) = lower(btrim(member_email))
      and u.email_confirmed_at is not null
      and not exists (select 1 from public.members x where x.user_id = u.id);
  return new_id;
end $$;

-- Turns a lead into a customer: copies the contact details, marks the lead won and notes it on
-- the lead's timeline. Doing it again returns the same customer.
create or replace function public.convert_lead(lead uuid) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  me public.members := private.my_member();
  l public.leads;
  cid uuid;
begin
  select * into l from public.leads where id = lead and business_id = me.business_id for update;
  if l.id is null or not (me.role in ('owner', 'admin', 'manager') or l.owner_id = me.id) then
    raise exception 'Lead not found' using errcode = 'P0002';
  end if;
  if not private.is_open(me.business_id) then
    raise exception 'The workspace is locked' using errcode = '42501';
  end if;
  if l.customer_id is not null then
    return l.customer_id;
  end if;
  insert into public.customers (business_id, name, company, phone, email, notes, lead_id)
    values (l.business_id, l.name, l.company, l.phone, l.email, l.notes, l.id)
    returning id into cid;
  update public.leads set stage = 'won', customer_id = cid, follow_up = null where id = l.id;
  insert into public.activities (business_id, lead_id, body, by_id)
    values (l.business_id, l.id, 'Converted to customer', me.id);
  return cid;
end $$;

revoke execute on all functions in schema public from public, anon;
grant execute on function public.create_business(text, text, text, text) to authenticated;
grant execute on function public.invite_member(text, text, text, text) to authenticated;
grant execute on function public.convert_lead(uuid) to authenticated;
