-- A catalogue of the things a business sells, so line items on quotations and invoices are picked
-- instead of retyped. Owner, admin and manager see and change it (it holds prices); staff do not.

create table public.catalog_items (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses on delete cascade,
  name text not null check (length(btrim(name)) between 1 and 160),
  description text not null default '' check (length(description) <= 500),
  rate numeric(14,2) not null default 0 check (rate >= 0),
  unit text not null default '' check (length(unit) <= 20),
  hsn text not null default '' check (hsn ~ '^(\d{4,8})?$'),
  -- Null means "use the document's tax rate".
  tax_rate numeric(5,2) check (tax_rate is null or tax_rate between 0 and 100),
  archived boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index catalog_items_business on public.catalog_items (business_id, name);

create trigger touch_updated_at before update on public.catalog_items
  for each row execute function private.touch_updated_at();
create trigger audit after insert or update or delete on public.catalog_items
  for each row execute function private.audit();

alter table public.catalog_items enable row level security;

create policy "managers read catalog" on public.catalog_items for select to authenticated
  using (business_id = (select private.my_business()) and (select private.sees_all()));
create policy "managers add catalog" on public.catalog_items for insert to authenticated
  with check (business_id = (select private.my_business()) and (select private.sees_all())
              and (select private.i_can_write()));
create policy "managers edit catalog" on public.catalog_items for update to authenticated
  using (business_id = (select private.my_business()) and (select private.sees_all())
         and (select private.i_can_write()))
  with check (business_id = (select private.my_business()));
create policy "managers delete catalog" on public.catalog_items for delete to authenticated
  using (business_id = (select private.my_business()) and (select private.sees_all())
         and (select private.i_can_write()));

grant select on public.catalog_items to authenticated;
grant insert (id, business_id, name, description, rate, unit, hsn, tax_rate, archived),
  update (name, description, rate, unit, hsn, tax_rate, archived),
  delete on public.catalog_items to authenticated;

do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    alter publication supabase_realtime add table public.catalog_items;
  end if;
end $$;
