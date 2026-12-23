-- What a quotation or invoice needs to look like it comes from a real business: a logo, the tax
-- registration number (GSTIN in India), where to pay, and the customer's own tax number for
-- business-to-business bills.

alter table public.businesses
  add column tax_id text not null default '' check (length(tax_id) <= 30),
  add column payment_details text not null default '' check (length(payment_details) <= 1000),
  -- Path of the logo file inside the private "logos" bucket: <business id>/<file name>.
  add column logo_path text
    check (logo_path is null or logo_path ~ ('^' || id::text || '/[A-Za-z0-9._-]{1,80}$'));

alter table public.customers
  add column tax_id text not null default '' check (length(tax_id) <= 30);

grant update (tax_id, payment_details, logo_path) on public.businesses to authenticated;
grant insert (tax_id), update (tax_id) on public.customers to authenticated;

-- Logos ---------------------------------------------------------------------------------------
-- A private bucket (nothing is public). Anyone in the business can read its logo, to print it on
-- documents; only the owner and admins can add or remove it, and only while the workspace is open.
-- Skipped where Supabase Storage is not installed (a bare Postgres).

do $$
begin
  if to_regclass('storage.objects') is null then
    return;
  end if;

  insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
  values ('logos', 'logos', false, 1048576, array['image/png', 'image/jpeg', 'image/webp'])
  on conflict (id) do update set
    public = false,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

  create policy "read own business logo" on storage.objects for select to authenticated
    using (bucket_id = 'logos'
           and (storage.foldername(name))[1] = (select private.my_business())::text);

  create policy "owner and admin add the logo" on storage.objects for insert to authenticated
    with check (bucket_id = 'logos'
                and (storage.foldername(name))[1] = (select private.my_business())::text
                and (select private.my_role()) in ('owner', 'admin')
                and (select private.i_can_write()));

  create policy "owner and admin remove the logo" on storage.objects for delete to authenticated
    using (bucket_id = 'logos'
           and (storage.foldername(name))[1] = (select private.my_business())::text
           and (select private.my_role()) in ('owner', 'admin')
           and (select private.i_can_write()));
end $$;
