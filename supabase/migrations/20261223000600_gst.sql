-- GST that holds up on a real invoice: where the supplier and the buyer are (to split the tax into
-- CGST + SGST or IGST), an HSN/SAC code on each line, and a tax rate per line.

alter table public.businesses
  add column state_code text not null default '' check (state_code ~ '^(\d{2})?$');
alter table public.customers
  add column state_code text not null default '' check (state_code ~ '^(\d{2})?$');
-- Place of supply is copied onto each document when it is made, so editing the customer later
-- never changes a bill that was already issued.
alter table public.quotations
  add column place_of_supply text not null default '' check (place_of_supply ~ '^(\d{2})?$');
alter table public.invoices
  add column place_of_supply text not null default '' check (place_of_supply ~ '^(\d{2})?$');

grant update (state_code) on public.businesses to authenticated;
grant insert (state_code), update (state_code) on public.customers to authenticated;
grant insert (place_of_supply), update (place_of_supply) on public.quotations to authenticated;
grant insert (place_of_supply), update (place_of_supply) on public.invoices to authenticated;

-- Totals ---------------------------------------------------------------------------------------
-- items: [{ description, quantity > 0, rate >= 0, hsn?: "1234".."12345678", tax_rate?: 0..100 }]
-- A line without its own tax_rate uses the document's. The discount is shared across the lines in
-- proportion to their amounts, then each line is taxed at its own rate. With one rate everywhere
-- this is the same as before: (subtotal - discount) x rate.

create or replace function private.apply_totals() returns trigger
language plpgsql set search_path = '' as $$
declare
  item jsonb;
  amount numeric;
  subtotal numeric := 0;
  full_tax numeric := 0;
  keep numeric;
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
    if item ? 'hsn' and jsonb_typeof(item -> 'hsn') <> 'null'
       and (jsonb_typeof(item -> 'hsn') <> 'string' or item ->> 'hsn' !~ '^(\d{4,8})?$') then
      raise exception 'An HSN or SAC code has 4 to 8 digits' using errcode = '22023';
    end if;
    if item ? 'tax_rate' and jsonb_typeof(item -> 'tax_rate') <> 'null'
       and (jsonb_typeof(item -> 'tax_rate') <> 'number'
            or (item ->> 'tax_rate')::numeric not between 0 and 100) then
      raise exception 'A line tax rate is between 0 and 100' using errcode = '22023';
    end if;
    amount := (item ->> 'quantity')::numeric * (item ->> 'rate')::numeric;
    subtotal := subtotal + amount;
    full_tax := full_tax + amount * coalesce((item ->> 'tax_rate')::numeric, new.tax_rate) / 100;
  end loop;
  keep := case when subtotal > 0 then greatest(subtotal - new.discount, 0) / subtotal else 0 end;
  new.subtotal := round(subtotal, 2);
  new.tax := round(full_tax * keep, 2);
  new.total := round(greatest(subtotal - new.discount, 0), 2) + new.tax;
  return new;
end $$;
