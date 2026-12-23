-- ADVIO: one business workspace per account, shared by its team.
--
-- Conventions
--   * Every business record carries business_id; row-level security (next migration) keeps each
--     business's rows to its own team.
--   * Enum-like columns store the app's enum names (newLead, inProgress, pastDue, ...), checked here.
--   * Calendar dates (due dates, follow-ups, invoice dates) are `date`; moments are `timestamptz`.
--   * References inside a business are composite (business_id, id), so a row can never point at
--     another business's row even if someone guesses its id.
--   * Money is numeric(14,2). Quotation and invoice totals are worked out by the database.

create schema if not exists private;
revoke all on schema private from public;

-- Shared trigger: keep updated_at current.
create or replace function private.touch_updated_at() returns trigger
language plpgsql set search_path = '' as $$
begin
  new.updated_at := now();
  return new;
end $$;

-- Businesses ---------------------------------------------------------------------------------

create table public.businesses (
  id uuid primary key default gen_random_uuid(),
  name text not null check (length(btrim(name)) between 1 and 120),
  type text not null default '' check (length(type) <= 80),
  currency text not null default 'INR' check (currency ~ '^[A-Z]{3}$'),
  timezone text not null default 'Asia/Kolkata' check (length(timezone) between 1 and 64),
  email text not null default '' check (length(email) <= 254),
  phone text not null default '' check (length(phone) <= 32),
  address text not null default '' check (length(address) <= 500),
  tax_label text not null default 'GST' check (length(tax_label) between 1 and 20),
  tax_rate numeric(5,2) not null default 0 check (tax_rate between 0 and 100),
  quote_prefix text not null default 'QT' check (quote_prefix ~ '^[A-Za-z]{1,6}$'),
  invoice_prefix text not null default 'INV' check (invoice_prefix ~ '^[A-Za-z]{1,6}$'),
  terms text not null default '' check (length(terms) <= 4000),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Members: the people in a business. A member can exist before they have a login (they were
-- invited); user_id is filled in when they first sign in with the invited email.
-- One workspace per account, so user_id is unique across all businesses.

create table public.members (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses on delete cascade,
  user_id uuid unique references auth.users on delete set null,
  name text not null check (length(btrim(name)) between 1 and 120),
  email text not null check (email ~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' and length(email) <= 254),
  phone text not null default '' check (length(phone) <= 32),
  role text not null check (role in ('owner', 'admin', 'manager', 'staff')),
  active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (business_id, id)
);
create unique index members_email_per_business on public.members (business_id, lower(email));
create unique index members_one_owner on public.members (business_id) where role = 'owner';

-- Subscription: written only by the server (create_business, billing webhook, scheduled jobs).

create table public.subscriptions (
  business_id uuid primary key references public.businesses on delete cascade,
  state text not null default 'trialing'
    check (state in ('trialing', 'active', 'pastDue', 'expired', 'cancelled', 'suspended')),
  trial_ends_at timestamptz not null default now() + interval '7 days',
  renews_at timestamptz,
  provider text,
  provider_customer_id text,
  provider_subscription_id text,
  updated_at timestamptz not null default now()
);

-- Leads and customers ------------------------------------------------------------------------

create table public.customers (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses on delete cascade,
  name text not null check (length(btrim(name)) between 1 and 160),
  company text not null default '' check (length(company) <= 160),
  phone text not null default '' check (length(phone) <= 32),
  email text not null default '' check (length(email) <= 254),
  address text not null default '' check (length(address) <= 500),
  notes text not null default '' check (length(notes) <= 4000),
  archived boolean not null default false,
  lead_id uuid,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (business_id, id)
);

create table public.leads (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses on delete cascade,
  name text not null check (length(btrim(name)) between 1 and 160),
  company text not null default '' check (length(company) <= 160),
  phone text not null default '' check (length(phone) <= 32),
  email text not null default '' check (length(email) <= 254),
  source text not null default 'other' check (source in
    ('website', 'referral', 'instagram', 'whatsapp', 'googleMaps', 'upwork', 'fiverr', 'other')),
  stage text not null default 'newLead' check (stage in
    ('newLead', 'contacted', 'followUp', 'proposal', 'negotiation', 'won', 'lost')),
  owner_id uuid,
  value numeric(14,2) not null default 0 check (value >= 0),
  notes text not null default '' check (length(notes) <= 4000),
  follow_up date,
  archived boolean not null default false,
  customer_id uuid,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (business_id, id),
  foreign key (business_id, owner_id) references public.members (business_id, id),
  foreign key (business_id, customer_id) references public.customers (business_id, id)
    on delete set null (customer_id)
);

alter table public.customers
  add foreign key (business_id, lead_id) references public.leads (business_id, id)
    on delete set null (lead_id);

-- Work ---------------------------------------------------------------------------------------

create table public.quotations (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses on delete cascade,
  number text not null default '',
  customer_id uuid not null,
  date date not null default current_date,
  valid_until date not null,
  items jsonb not null default '[]',
  discount numeric(14,2) not null default 0 check (discount >= 0),
  tax_rate numeric(5,2) not null default 0 check (tax_rate between 0 and 100),
  terms text not null default '' check (length(terms) <= 4000),
  -- "expired" is not stored: a sent quotation past valid_until reads as expired.
  status text not null default 'draft' check (status in ('draft', 'sent', 'accepted', 'rejected')),
  subtotal numeric(14,2) not null default 0,
  tax numeric(14,2) not null default 0,
  total numeric(14,2) not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (business_id, id),
  unique (business_id, number),
  check (valid_until >= date),
  foreign key (business_id, customer_id) references public.customers (business_id, id)
);

create table public.projects (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses on delete cascade,
  customer_id uuid not null,
  name text not null check (length(btrim(name)) between 1 and 160),
  status text not null default 'planned' check (status in ('planned', 'active', 'onHold', 'completed')),
  owner_id uuid,
  start_date date,
  end_date date,
  quotation_id uuid,
  description text not null default '' check (length(description) <= 4000),
  -- [{ "title": text, "done": bool }]
  milestones jsonb not null default '[]' check (jsonb_typeof(milestones) = 'array'),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (business_id, id),
  check (end_date is null or start_date is null or end_date >= start_date),
  foreign key (business_id, customer_id) references public.customers (business_id, id),
  foreign key (business_id, owner_id) references public.members (business_id, id),
  foreign key (business_id, quotation_id) references public.quotations (business_id, id)
    on delete set null (quotation_id)
);

create table public.tasks (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses on delete cascade,
  title text not null check (length(btrim(title)) between 1 and 200),
  description text not null default '' check (length(description) <= 4000),
  status text not null default 'todo' check (status in ('todo', 'inProgress', 'completed')),
  priority text not null default 'medium' check (priority in ('low', 'medium', 'high')),
  due date,
  assignee_id uuid,
  project_id uuid,
  customer_id uuid,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (business_id, id),
  foreign key (business_id, assignee_id) references public.members (business_id, id),
  foreign key (business_id, project_id) references public.projects (business_id, id)
    on delete set null (project_id),
  foreign key (business_id, customer_id) references public.customers (business_id, id)
    on delete set null (customer_id)
);

-- Timeline entries: notes and changes on a lead, customer or task (history and comments).

create table public.activities (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses on delete cascade,
  lead_id uuid,
  customer_id uuid,
  task_id uuid,
  body text not null check (length(btrim(body)) between 1 and 2000),
  by_id uuid,
  at timestamptz not null default now(),
  check (num_nonnulls(lead_id, customer_id, task_id) = 1),
  foreign key (business_id, lead_id) references public.leads (business_id, id) on delete cascade,
  foreign key (business_id, customer_id) references public.customers (business_id, id) on delete cascade,
  foreign key (business_id, task_id) references public.tasks (business_id, id) on delete cascade,
  foreign key (business_id, by_id) references public.members (business_id, id)
);
create index activities_lead on public.activities (lead_id, at desc) where lead_id is not null;
create index activities_customer on public.activities (customer_id, at desc) where customer_id is not null;
create index activities_task on public.activities (task_id, at desc) where task_id is not null;

-- Billing ------------------------------------------------------------------------------------

create table public.invoices (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses on delete cascade,
  number text not null default '',
  customer_id uuid not null,
  quotation_id uuid,
  issue_date date not null default current_date,
  due_date date not null,
  items jsonb not null default '[]',
  discount numeric(14,2) not null default 0 check (discount >= 0),
  tax_rate numeric(5,2) not null default 0 check (tax_rate between 0 and 100),
  terms text not null default '' check (length(terms) <= 4000),
  -- Partly paid, paid and overdue follow from payments and the due date, so they are not stored.
  status text not null default 'draft' check (status in ('draft', 'issued', 'cancelled')),
  subtotal numeric(14,2) not null default 0,
  tax numeric(14,2) not null default 0,
  total numeric(14,2) not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (business_id, id),
  unique (business_id, number),
  check (due_date >= issue_date),
  foreign key (business_id, customer_id) references public.customers (business_id, id),
  foreign key (business_id, quotation_id) references public.quotations (business_id, id)
    on delete set null (quotation_id)
);

create table public.payments (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses on delete cascade,
  invoice_id uuid not null,
  amount numeric(14,2) not null check (amount > 0),
  date date not null default current_date,
  method text not null default 'upi' check (method in ('cash', 'upi', 'bank', 'card', 'cheque', 'other')),
  note text not null default '' check (length(note) <= 500),
  recorded_by uuid,
  created_at timestamptz not null default now(),
  foreign key (business_id, invoice_id) references public.invoices (business_id, id),
  foreign key (business_id, recorded_by) references public.members (business_id, id)
);
create index payments_invoice on public.payments (invoice_id);

create table public.expenses (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses on delete cascade,
  title text not null check (length(btrim(title)) between 1 and 160),
  amount numeric(14,2) not null check (amount > 0),
  date date not null default current_date,
  category text not null default 'other' check (category in
    ('software', 'hosting', 'advertising', 'travel', 'contractor', 'equipment', 'office', 'other')),
  vendor text not null default '' check (length(vendor) <= 160),
  note text not null default '' check (length(note) <= 1000),
  project_id uuid,
  by_id uuid,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key (business_id, project_id) references public.projects (business_id, id)
    on delete set null (project_id),
  foreign key (business_id, by_id) references public.members (business_id, id)
);

-- Server-side bookkeeping --------------------------------------------------------------------

-- Next quotation and invoice number per business. Taken atomically, so two people saving at the
-- same moment never get the same number.
create table public.document_counters (
  business_id uuid not null references public.businesses on delete cascade,
  kind text not null check (kind in ('quotation', 'invoice')),
  last_value integer not null default 0,
  primary key (business_id, kind)
);

create table public.notifications (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses on delete cascade,
  member_id uuid not null,
  title text not null,
  body text not null default '',
  route text,
  key text,
  read boolean not null default false,
  at timestamptz not null default now(),
  foreign key (business_id, member_id) references public.members (business_id, id) on delete cascade
);
-- The same event never alerts the same person twice.
create unique index notifications_once on public.notifications (member_id, key);
create index notifications_inbox on public.notifications (member_id, at desc);

create table public.audit_log (
  id bigint generated always as identity primary key,
  -- No foreign key: the trail outlives deletes, including the cascade when a business closes.
  business_id uuid not null,
  actor_user_id uuid,
  table_name text not null,
  row_id uuid,
  action text not null check (action in ('insert', 'update', 'delete')),
  changes jsonb not null default '{}',
  at timestamptz not null default now()
);
create index audit_log_recent on public.audit_log (business_id, at desc);

-- Push notification tokens (FCM), one row per device.
create table public.device_tokens (
  token text primary key check (length(token) between 10 and 4096),
  user_id uuid not null references auth.users on delete cascade,
  platform text not null check (platform in ('android', 'ios', 'web')),
  updated_at timestamptz not null default now()
);

-- Payment-provider events already applied, so a retried webhook is ignored.
create table public.billing_events (
  id text primary key,
  business_id uuid references public.businesses on delete set null,
  type text not null,
  payload jsonb not null default '{}',
  received_at timestamptz not null default now()
);

-- Lookups the app makes all the time.
create index leads_business on public.leads (business_id, created_at desc);
create index leads_owner on public.leads (owner_id);
create index customers_business on public.customers (business_id, created_at desc);
create index projects_business on public.projects (business_id);
create index projects_owner on public.projects (owner_id);
create index tasks_business on public.tasks (business_id);
create index tasks_assignee on public.tasks (assignee_id);
create index tasks_project on public.tasks (project_id);
create index quotations_business on public.quotations (business_id, date desc);
create index invoices_business on public.invoices (business_id, issue_date desc);
create index expenses_business on public.expenses (business_id, date desc);

do $$
declare t text;
begin
  foreach t in array array['businesses', 'members', 'subscriptions', 'customers', 'leads',
    'quotations', 'projects', 'tasks', 'invoices', 'expenses']
  loop
    execute format(
      'create trigger touch_updated_at before update on public.%I
       for each row execute function private.touch_updated_at()', t);
  end loop;
end $$;
