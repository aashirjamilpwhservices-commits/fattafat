-- FattaFat simple accounts: email only, no password. Run after the v1.1.0 migration.

-- The email a customer typed for tracking on other devices
alter table orders add column account_email text
  check (account_email = lower(account_email) and length(account_email) <= 254);
create index on orders (account_email);

-- The signed-in customer's email. Empty for guests. Trusted only because
-- Supabase "Confirm email" is on, so nobody gets a session without the code.
create function my_email() returns text
language sql stable set search_path = '' as $$
  select case when coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false) then null
              else nullif(lower(auth.jwt() ->> 'email'), '') end
$$;

-- Guest adds their email to all orders made on this browser
create function save_account_email(p_email text) returns int
language plpgsql security definer set search_path = public as $$
declare v text := lower(btrim(p_email)); n int;
begin
  if auth.uid() is null or is_admin() then raise exception 'NOT_ALLOWED'; end if;
  if v is null or length(v) > 254 or v !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' then
    raise exception 'BAD_EMAIL';
  end if;
  update orders set account_email = v where user_id = auth.uid();
  get diagnostics n = row_count;
  return n;
end $$;

-- An order is mine if I placed it on this browser, or proved I own its email
drop policy own_orders on orders;
create policy own_orders on orders for select using (
  user_id = auth.uid() or account_email = my_email() or is_admin());

drop policy own_order_items on order_items;
create policy own_order_items on order_items for select using (
  is_admin() or exists (select 1 from orders o where o.id = order_id
    and (o.user_id = auth.uid() or o.account_email = my_email())));

drop policy read_reviews on order_reviews;
create policy read_reviews on order_reviews for select using (
  is_admin() or exists (select 1 from orders o where o.id = order_id
    and (o.user_id = auth.uid() or o.account_email = my_email())));

create or replace function confirm_received(p_order_id uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  update orders set status = 'delivered', customer_received_at = coalesce(customer_received_at, now())
  where id = p_order_id and (user_id = auth.uid() or account_email = my_email())
    and status in ('out_for_delivery', 'delivered');
  if not found then raise exception 'CANNOT_CONFIRM'; end if;
end $$;

create or replace function submit_review(p_order_id uuid, p_rating int, p_comment text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from orders where id = p_order_id
      and (user_id = auth.uid() or account_email = my_email()) and status = 'delivered') then
    raise exception 'CANNOT_REVIEW';
  end if;
  if p_rating is null or p_rating not between 1 and 5 then raise exception 'BAD_RATING'; end if;
  if length(p_comment) > 500 then raise exception 'TEXT_TOO_LONG'; end if;
  insert into order_reviews (order_id, rating, comment)
  values (p_order_id, p_rating, nullif(btrim(p_comment), ''))
  on conflict (order_id) do nothing;
  if not found then raise exception 'ALREADY_REVIEWED'; end if;
end $$;

-- No longer needed: orders are found by email instead of being moved
drop function claim_guest_orders(uuid);
drop function create_guest_claim();
drop table guest_claims;

revoke execute on function save_account_email(text) from public, anon;
grant execute on function save_account_email(text) to authenticated;
grant execute on function my_email() to anon, authenticated;
