-- FattaFat clean start. Run by hand, once. NOT a migration.
-- Deletes all shops, items, orders, reviews and customers, rider links, receipt photos,
-- customer flags and call taps.
-- Keeps the admin, settings, rates and rider pay, delivery area, and shop types.
begin;
do $$ begin
  if not exists (select 1 from auth.users where raw_app_meta_data ->> 'role' = 'admin') then
    raise exception 'No admin found. Nothing was deleted.';
  end if;
end $$;
delete from orders;         -- also order items, shops of an order, costs, reviews and rider links
delete from restaurants;    -- also categories and items
delete from find_order_tries;
delete from customer_flags;  -- "payment first" marks for phone numbers
delete from call_taps;
delete from storage.objects where bucket_id = 'receipts';
delete from auth.users where coalesce(raw_app_meta_data ->> 'role', '') <> 'admin';
alter sequence order_seq restart with 1;   -- the next order is FF-0001
commit;
