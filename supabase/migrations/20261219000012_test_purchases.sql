-- Cloud backup with Apple's TEST purchases (Xcode's StoreKit testing; no real money). Until the App Store
-- check (an Edge Function using the App Store Server API) is written, the app records a test subscription
-- here so backups can be tried. It only works where test purchases are switched on, which the dev sample data
-- (supabase/seed/dev_seed.sql) does. A production project never switches it on.
create table if not exists private.app_settings (
  key text primary key,
  value text not null
);

create or replace function public.record_test_cloud_backup(product_id text, transaction_id text, expires_at timestamptz)
returns boolean
language plpgsql security definer set search_path = private, public as $$
begin
  if auth.uid() is null then raise exception 'Not signed in'; end if;
  if coalesce((select value from private.app_settings where key = 'test_purchases'), 'off') <> 'on' then
    return false;
  end if;
  if product_id not in ('KK.Homeschool.cloudbackup.monthly', 'KK.Homeschool.cloudbackup.yearly') then
    raise exception 'Unknown product';
  end if;
  insert into private.cloud_entitlements (user_id, product_id, original_transaction_id, expires_at, updated_at)
  values (auth.uid(), product_id, 'test-' || auth.uid() || '-' || transaction_id,
          least(expires_at, now() + interval '400 days'), now())
  on conflict (user_id) do update set product_id = excluded.product_id,
    original_transaction_id = excluded.original_transaction_id, expires_at = excluded.expires_at, updated_at = now();
  return true;
end $$;
revoke all on function public.record_test_cloud_backup(text, text, timestamptz) from public, anon;
grant execute on function public.record_test_cloud_backup(text, text, timestamptz) to authenticated;
