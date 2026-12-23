-- FattaFat v1.2.0. Run once, after the v1.1 migrations. Keeps all existing data.

-- ---------- 1. Quantity limit set by the admin instead of a fixed 20 ----------
alter table settings add column max_quantity int not null default 100
  check (max_quantity between 1 and 999);

alter table order_items drop constraint order_items_quantity_check;
alter table order_items add constraint order_items_quantity_check check (quantity between 1 and 999);

-- Recreated so it includes the new settings column
drop view store_status;
create view store_status with (security_invoker = true) as
select s.*, (s.is_open and is_open_now(s.opens_at, s.closes_at)) as open_now
from settings s;
revoke all on store_status from anon, authenticated;
grant select on store_status to anon, authenticated;

create or replace function place_order(
  p_client_ref uuid, p_restaurant_id uuid, p_area_name text,
  p_name text, p_phone text, p_address text, p_landmark text,
  p_lat double precision, p_lng double precision, p_note text,
  p_items jsonb, p_expected_total numeric
) returns json
language plpgsql security definer set search_path = public as $$
declare
  s settings%rowtype; r restaurants%rowtype; o orders%rowtype;
  v_uid uuid := auth.uid();
  v_phone text := normalize_phone(p_phone);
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
  if length(p_name) > 80 or length(p_address) > 300 or length(p_area_name) > 120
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
    subtotal, delivery_fee, total)
  values (p_client_ref, v_uid, r.id, r.name, r.eta_minutes,
    coalesce(nullif(btrim(p_area_name), ''), 'Pinned location'), btrim(p_name), v_phone,
    btrim(p_address), nullif(btrim(p_landmark), ''), p_lat, p_lng,
    (v_quote ->> 'distance_km')::numeric, nullif(btrim(p_note), ''),
    v_subtotal, v_fee, v_subtotal + v_fee)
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

-- ---------- 2. "I didn't get my order" ----------
alter table orders
  add column not_received_at timestamptz,
  add column not_received_note text check (length(not_received_note) <= 300);

create function report_not_received(p_order_id uuid, p_note text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if length(p_note) > 300 then raise exception 'TEXT_TOO_LONG'; end if;
  update orders set not_received_at = now(), not_received_note = nullif(btrim(p_note), '')
  where id = p_order_id and (user_id = auth.uid() or account_email = my_email())
    and status = 'delivered' and customer_received_at is null
    and delivered_at > now() - interval '24 hours';
  if not found then raise exception 'CANNOT_REPORT'; end if;
end $$;

-- Admin closes the report after speaking to the customer and the rider
create function resolve_not_received(p_order_id uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not is_admin() then raise exception 'NOT_ALLOWED'; end if;
  update orders set not_received_at = null, not_received_note = null where id = p_order_id;
end $$;

-- Confirming, or going back to Out for delivery, also closes the report
create function clear_not_received() returns trigger
language plpgsql set search_path = '' as $$
begin
  if (new.customer_received_at is not null and old.customer_received_at is null)
     or (new.status <> 'delivered' and old.status = 'delivered') then
    new.not_received_at := null; new.not_received_note := null;
  end if;
  return new;
end $$;
create trigger trg_clear_not_received before update on orders
for each row execute function clear_not_received();

-- ---------- 3. Find an order on any device: order number + phone ----------
-- Returns only the tracking token. The tracking page shows no name, phone or address.
create table find_order_tries (
  phone text not null,
  tried_at timestamptz not null default now()
);
create index on find_order_tries (phone, tried_at);
alter table find_order_tries enable row level security;   -- no policy: only the function uses it
revoke all on find_order_tries from anon, authenticated;

create function find_order(p_order_number text, p_phone text) returns json
language plpgsql volatile security definer set search_path = public as $$
declare v_phone text := normalize_phone(p_phone); v_no text; v_token text;
begin
  if v_phone !~ '^03[0-9]{9}$' then return json_build_object('ok', false, 'reason', 'BAD_PHONE'); end if;
  delete from find_order_tries where tried_at < now() - interval '1 day';
  if (select count(*) from find_order_tries
      where phone = v_phone and tried_at > now() - interval '1 hour') >= 10 then
    return json_build_object('ok', false, 'reason', 'TOO_MANY_TRIES');
  end if;
  insert into find_order_tries (phone) values (v_phone);
  v_no := regexp_replace(coalesce(p_order_number, ''), '[^0-9]', '', 'g');   -- "ff 14", "FF-0014", "14"
  if v_no <> '' and length(v_no) <= 9 then
    select tracking_token into v_token from orders
    where order_number = 'FF-' || lpad(ltrim(v_no, '0'), greatest(4, length(ltrim(v_no, '0'))), '0')
      and customer_phone = v_phone;
  end if;
  if v_token is null then return json_build_object('ok', false, 'reason', 'NOT_FOUND'); end if;
  return json_build_object('ok', true, 'tracking_token', v_token);
end $$;

revoke execute on function report_not_received(uuid, text), resolve_not_received(uuid) from public, anon;
grant execute on function report_not_received(uuid, text), resolve_not_received(uuid) to authenticated;
grant execute on function find_order(text, text) to anon, authenticated;
