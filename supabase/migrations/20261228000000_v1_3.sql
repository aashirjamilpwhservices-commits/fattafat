-- FattaFat v1.3.0. Run once, after the v1.2 migration. Keeps all existing data.

-- ---------- Ordering for someone else ----------
alter table orders
  add column receiver_name text check (length(receiver_name) <= 80),
  add column receiver_phone text check (receiver_phone ~ '^03[0-9]{9}$'),
  add constraint receiver_both check ((receiver_name is null) = (receiver_phone is null));

-- Same function with two optional values, so the v1.2 site keeps working
drop function place_order(uuid,uuid,text,text,text,text,text,double precision,double precision,text,jsonb,numeric);

create function place_order(
  p_client_ref uuid, p_restaurant_id uuid, p_area_name text,
  p_name text, p_phone text, p_address text, p_landmark text,
  p_lat double precision, p_lng double precision, p_note text,
  p_items jsonb, p_expected_total numeric,
  p_receiver_name text default null, p_receiver_phone text default null
) returns json
language plpgsql security definer set search_path = public as $$
declare
  s settings%rowtype; r restaurants%rowtype; o orders%rowtype;
  v_uid uuid := auth.uid();
  v_phone text := normalize_phone(p_phone);
  v_rname text := nullif(btrim(p_receiver_name), '');
  v_rphone text := nullif(normalize_phone(p_receiver_phone), '');
  v_wanted int; v_found int; v_subtotal numeric; v_quote json; v_fee numeric;
begin
  if v_uid is null then raise exception 'NOT_SIGNED_IN'; end if;
  if p_client_ref is null then raise exception 'MISSING_DETAILS'; end if;

  select * into o from orders where user_id = v_uid and client_ref = p_client_ref;
  if found then
    return json_build_object('id', o.id, 'order_number', o.order_number,
      'total', o.total, 'tracking_token', o.tracking_token);
  end if;

  select * into s from settings where id = 1;
  if not s.is_open or not is_open_now(s.opens_at, s.closes_at) then
    raise exception 'STORE_CLOSED';
  end if;

  select * into r from restaurants where id = p_restaurant_id and is_active;
  if not found or not r.is_open or not is_open_now(r.opens_at, r.closes_at) then
    raise exception 'RESTAURANT_CLOSED';
  end if;

  v_quote := delivery_quote(p_lat, p_lng);
  if not (v_quote ->> 'ok')::boolean then
    raise exception '%', v_quote ->> 'reason';
  end if;
  v_fee := (v_quote ->> 'fee')::numeric;

  if v_phone !~ '^03[0-9]{9}$' then raise exception 'BAD_PHONE'; end if;
  if coalesce(btrim(p_name), '') = '' or coalesce(btrim(p_address), '') = '' then
    raise exception 'MISSING_DETAILS';
  end if;
  -- Both receiver fields or neither
  if (v_rname is null) <> (v_rphone is null) then raise exception 'RECEIVER_DETAILS'; end if;
  if v_rphone is not null and v_rphone !~ '^03[0-9]{9}$' then raise exception 'BAD_RECEIVER_PHONE'; end if;
  if length(v_rname) > 80 or length(p_name) > 80 or length(p_address) > 300 or length(p_area_name) > 120
     or length(p_landmark) > 150 or length(p_note) > 300 then
    raise exception 'TEXT_TOO_LONG';
  end if;

  if (select count(*) from orders
      where status = 'placed' and (user_id = v_uid or customer_phone = v_phone)) >= 3 then
    raise exception 'TOO_MANY_OPEN_ORDERS';
  end if;

  if p_items is null or jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) = 0 then
    raise exception 'EMPTY_CART';
  end if;
  if exists (
    select 1 from jsonb_to_recordset(p_items) as i(menu_item_id uuid, quantity int)
    group by i.menu_item_id
    having i.menu_item_id is null or bool_or(i.quantity is null or i.quantity < 1)
        or sum(i.quantity) > s.max_quantity
  ) then
    raise exception 'BAD_QUANTITY';
  end if;

  with w as (
    select menu_item_id, sum(quantity) as q
    from jsonb_to_recordset(p_items) as i(menu_item_id uuid, quantity int)
    group by menu_item_id
  )
  select (select count(*) from w), count(*), coalesce(sum(m.price * w.q), 0)
    into v_wanted, v_found, v_subtotal
  from w
  join menu_items m on m.id = w.menu_item_id and m.is_available
  join categories c on c.id = m.category_id and c.restaurant_id = r.id;

  if v_found <> v_wanted then raise exception 'ITEM_UNAVAILABLE'; end if;
  if v_subtotal < s.min_order then raise exception 'BELOW_MIN_ORDER'; end if;
  if p_expected_total is not null and p_expected_total <> v_subtotal + v_fee then
    raise exception 'PRICE_CHANGED';
  end if;

  insert into orders (client_ref, user_id, restaurant_id, restaurant_name, eta_minutes,
    area_name, customer_name, customer_phone, address, landmark, lat, lng, distance_km, note,
    subtotal, delivery_fee, total, receiver_name, receiver_phone)
  values (p_client_ref, v_uid, r.id, r.name, r.eta_minutes,
    coalesce(nullif(btrim(p_area_name), ''), 'Pinned location'), btrim(p_name), v_phone,
    btrim(p_address), nullif(btrim(p_landmark), ''), p_lat, p_lng,
    (v_quote ->> 'distance_km')::numeric, nullif(btrim(p_note), ''),
    v_subtotal, v_fee, v_subtotal + v_fee, v_rname, v_rphone)
  on conflict (user_id, client_ref) do nothing
  returning * into o;

  if o.id is null then
    select * into o from orders where user_id = v_uid and client_ref = p_client_ref;
  else
    insert into order_items (order_id, menu_item_id, name, price, quantity)
    select o.id, m.id, m.name, m.price, sum(i.quantity)::int
    from jsonb_to_recordset(p_items) as i(menu_item_id uuid, quantity int)
    join menu_items m on m.id = i.menu_item_id
    group by m.id, m.name, m.price;
  end if;

  return json_build_object('id', o.id, 'order_number', o.order_number,
    'total', o.total, 'tracking_token', o.tracking_token);
end $$;

revoke execute on function place_order(uuid,uuid,text,text,text,text,text,double precision,double precision,text,jsonb,numeric,text,text) from public, anon;
grant execute on function place_order(uuid,uuid,text,text,text,text,text,double precision,double precision,text,jsonb,numeric,text,text) to authenticated;

-- ---------- Was the tracking link sent? ----------
alter table order_admin add column tracking_sent_at timestamptz;

-- ---------- Customer cancels, only before the admin confirms ----------
alter table orders add column cancelled_by text check (cancelled_by in ('customer', 'admin'));

create function cancel_my_order(p_order_id uuid, p_reason text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if length(p_reason) > 200 then raise exception 'TEXT_TOO_LONG'; end if;
  update orders set status = 'cancelled', cancelled_by = 'customer',
    cancel_reason = coalesce(nullif(btrim(p_reason), ''), 'Cancelled by customer')
  where id = p_order_id and status = 'placed'
    and (user_id = auth.uid() or account_email = my_email());
  if not found then raise exception 'CANNOT_CANCEL'; end if;
end $$;

-- Everyone else who cancels is the admin. Reopening an order clears it.
create function stamp_cancelled_by() returns trigger
language plpgsql set search_path = '' as $$
begin
  if new.status = 'cancelled' and old.status <> 'cancelled' then
    new.cancelled_by := coalesce(new.cancelled_by, 'admin');
  elsif new.status <> 'cancelled' then
    new.cancelled_by := null;
  end if;
  return new;
end $$;
create trigger trg_stamp_cancelled_by before update on orders
for each row execute function stamp_cancelled_by();

-- ---------- Admin deletes finished orders, or a customer, for good ----------
create function delete_orders(p_ids uuid[]) returns int
language plpgsql security definer set search_path = public as $$
declare n int;
begin
  if not is_admin() then raise exception 'NOT_ALLOWED'; end if;
  delete from orders where id = any(p_ids) and status in ('delivered', 'cancelled');
  get diagnostics n = row_count;
  return n;
end $$;

-- A customer is a phone number: all their orders, costs and reviews go
create function delete_customer(p_phone text) returns int
language plpgsql security definer set search_path = public as $$
declare n int;
begin
  if not is_admin() then raise exception 'NOT_ALLOWED'; end if;
  if exists (select 1 from orders where customer_phone = p_phone
             and status in ('placed', 'confirmed', 'out_for_delivery')) then
    raise exception 'CUSTOMER_HAS_ACTIVE_ORDERS';
  end if;
  delete from orders where customer_phone = p_phone;
  get diagnostics n = row_count;
  return n;
end $$;

revoke execute on function cancel_my_order(uuid, text), delete_orders(uuid[]), delete_customer(text) from public, anon;
grant execute on function cancel_my_order(uuid, text), delete_orders(uuid[]), delete_customer(text) to authenticated;

-- ---------- A shop can be deleted once it has no order in progress ----------
-- Past orders keep the shop's name, items and prices, so reports don't change.
alter table orders alter column restaurant_id drop not null;
alter table orders drop constraint orders_restaurant_id_fkey;
alter table orders add constraint orders_restaurant_id_fkey
  foreign key (restaurant_id) references restaurants(id) on delete set null;
create index on orders (restaurant_id);

create function guard_shop_delete() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if exists (select 1 from orders where restaurant_id = old.id
             and status in ('placed', 'confirmed', 'out_for_delivery')) then
    raise exception 'SHOP_HAS_ACTIVE_ORDERS';
  end if;
  return old;
end $$;
create trigger trg_guard_shop_delete before delete on restaurants
for each row execute function guard_shop_delete();
