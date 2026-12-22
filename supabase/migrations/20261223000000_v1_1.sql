-- FattaFat v1.1.0. Run once, after 20261222000000_init.sql. Keeps all existing data.

-- ---------- 1. Map location and delivery radius ----------
alter table settings
  add column hub_lat double precision not null default 32.9277 check (hub_lat between -90 and 90),
  add column hub_lng double precision not null default 72.4156 check (hub_lng between -180 and 180),
  add column delivery_radius_km numeric(5,2) not null default 5 check (delivery_radius_km > 0 and delivery_radius_km <= 50),
  add column rider_available boolean not null default true,
  add column rider_off_message text not null default 'Abhi rider available nahi hai. Thori dair baad try karein.';

create table delivery_bands (
  id uuid primary key default gen_random_uuid(),
  up_to_km numeric(5,2) not null unique check (up_to_km > 0),
  fee numeric(10,2) not null check (fee >= 0)
);
insert into delivery_bands (up_to_km, fee) values (5, 100);

alter table orders
  add column distance_km numeric(6,2),
  add column customer_received_at timestamptz;

-- Straight-line distance in km
create or replace function distance_km(lat1 double precision, lng1 double precision,
  lat2 double precision, lng2 double precision) returns numeric
language sql immutable set search_path = '' as $$
  select round((6371 * 2 * asin(least(1, sqrt(
    power(sin(radians(lat2 - lat1) / 2), 2)
    + cos(radians(lat1)) * cos(radians(lat2)) * power(sin(radians(lng2 - lng1) / 2), 2)
  ))))::numeric, 2)
$$;

-- Can we deliver here, and for how much? Beyond the last band, the last band's fee applies.
create or replace function delivery_quote(p_lat double precision, p_lng double precision) returns json
language plpgsql stable security definer set search_path = public as $$
declare s settings%rowtype; d numeric; f numeric;
begin
  select * into s from settings where id = 1;
  if p_lat is null or p_lng is null
     or p_lat not between -90 and 90 or p_lng not between -180 and 180 then
    return json_build_object('ok', false, 'reason', 'LOCATION_REQUIRED');
  end if;
  d := distance_km(s.hub_lat, s.hub_lng, p_lat, p_lng);
  if not s.rider_available then
    return json_build_object('ok', false, 'reason', 'RIDER_UNAVAILABLE', 'distance_km', d);
  end if;
  if d > s.delivery_radius_km then
    return json_build_object('ok', false, 'reason', 'OUT_OF_RANGE', 'distance_km', d,
      'radius_km', s.delivery_radius_km);
  end if;
  select fee into f from delivery_bands
    order by (up_to_km >= d) desc, case when up_to_km >= d then up_to_km else -up_to_km end limit 1;
  if f is null then
    return json_build_object('ok', false, 'reason', 'RIDER_UNAVAILABLE', 'distance_km', d);
  end if;
  return json_build_object('ok', true, 'distance_km', d, 'fee', f);
end $$;

-- The old place_order (with p_area_id) is dropped in 20261223000009_v1_1_retire_old_order.sql,
-- run just before the v1.1.0 zip goes live, so the v1.0 site keeps taking orders until then.

create function place_order(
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
        or sum(i.quantity) > 20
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

-- Recreated so it includes the new settings columns
drop view store_status;
create view store_status with (security_invoker = true) as
select s.*, (s.is_open and is_open_now(s.opens_at, s.closes_at)) as open_now
from settings s;

-- ---------- 2. Customer accounts ----------
create or replace function is_guest() returns boolean
language sql stable set search_path = '' as $$
  select coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false)
$$;

create table profiles (
  user_id uuid primary key default auth.uid() references auth.users(id) on delete cascade,
  name text check (length(name) <= 80),
  phone text check (phone ~ '^03[0-9]{9}$'),
  address text check (length(address) <= 300),
  landmark text check (length(landmark) <= 150),
  area_name text check (length(area_name) <= 120),
  lat double precision,
  lng double precision,
  updated_at timestamptz not null default now()
);

-- Moves guest orders into an account. The guest browser proves it owns the
-- orders by asking for a one-time code before signing in.
create table guest_claims (
  code uuid primary key default gen_random_uuid(),
  guest_id uuid not null,
  expires_at timestamptz not null default now() + interval '1 day'
);

create function create_guest_claim() returns uuid
language plpgsql security definer set search_path = public as $$
declare v uuid;
begin
  if auth.uid() is null or not is_guest() then raise exception 'NOT_A_GUEST'; end if;
  delete from guest_claims where guest_id = auth.uid() or expires_at < now();
  insert into guest_claims (guest_id) values (auth.uid()) returning code into v;
  return v;
end $$;

create function claim_guest_orders(p_code uuid) returns int
language plpgsql security definer set search_path = public as $$
declare v_guest uuid; n int;
begin
  if auth.uid() is null or is_guest() or is_admin() then raise exception 'ACCOUNT_REQUIRED'; end if;
  delete from guest_claims where code = p_code and expires_at > now() returning guest_id into v_guest;
  if v_guest is null then return 0; end if;
  update orders set user_id = auth.uid() where user_id = v_guest;
  get diagnostics n = row_count;
  return n;
end $$;

-- ---------- 3. Customer confirms delivery ----------
create or replace function stamp_order_status() returns trigger
language plpgsql set search_path = '' as $$
begin
  new.updated_at := now();
  if new.status is distinct from old.status then
    if (old.status, new.status) not in (
      ('placed','confirmed'), ('confirmed','out_for_delivery'), ('out_for_delivery','delivered'),
      ('placed','cancelled'), ('confirmed','cancelled'), ('out_for_delivery','cancelled'),
      ('out_for_delivery','confirmed'), ('delivered','out_for_delivery'), ('cancelled','confirmed')
    ) then
      raise exception 'BAD_STATUS_CHANGE';
    end if;

    if new.status = 'cancelled' and coalesce(btrim(new.cancel_reason), '') = '' then
      raise exception 'CANCEL_REASON_REQUIRED';
    end if;

    case new.status
      when 'confirmed' then
        new.confirmed_at := coalesce(old.confirmed_at, now());
        new.out_at := null; new.cancelled_at := null; new.cancel_reason := null;
      when 'out_for_delivery' then
        new.out_at := coalesce(old.out_at, now());
        new.delivered_at := null; new.customer_received_at := null;
      when 'delivered' then new.delivered_at := now();
      when 'cancelled' then new.cancelled_at := now();
      else null;
    end case;
  end if;
  return new;
end $$;

create function confirm_received(p_order_id uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  update orders set status = 'delivered', customer_received_at = coalesce(customer_received_at, now())
  where id = p_order_id and user_id = auth.uid() and status in ('out_for_delivery', 'delivered');
  if not found then raise exception 'CANNOT_CONFIRM'; end if;
end $$;

-- ---------- 4. Reviews from both sides ----------
create table order_reviews (            -- customer reviews FattaFat
  order_id uuid primary key references orders(id) on delete cascade,
  rating int not null check (rating between 1 and 5),
  comment text check (length(comment) <= 500),
  created_at timestamptz not null default now()
);

alter table order_admin                 -- staff review of the customer, never shown to them
  add column customer_rating int check (customer_rating between 1 and 5),
  add column customer_review text check (length(customer_review) <= 500);

create function submit_review(p_order_id uuid, p_rating int, p_comment text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from orders where id = p_order_id and user_id = auth.uid()
                 and status = 'delivered') then
    raise exception 'CANNOT_REVIEW';
  end if;
  if p_rating is null or p_rating not between 1 and 5 then raise exception 'BAD_RATING'; end if;
  if length(p_comment) > 500 then raise exception 'TEXT_TOO_LONG'; end if;
  insert into order_reviews (order_id, rating, comment)
  values (p_order_id, p_rating, nullif(btrim(p_comment), ''))
  on conflict (order_id) do nothing;
  if not found then raise exception 'ALREADY_REVIEWED'; end if;
end $$;

create or replace view customer_stats with (security_invoker = true) as
select o.customer_phone,
  (array_agg(o.customer_name order by o.created_at desc))[1] as name,
  count(*) filter (where o.status <> 'cancelled') as orders,
  count(*) filter (where o.status = 'delivered') as delivered_orders,
  max(o.created_at) as last_order,
  count(*) filter (where o.status = 'delivered') > 1 as is_repeat,
  round(avg(x.customer_rating), 1) as staff_rating,
  count(*) filter (where o.status = 'cancelled') as cancelled_orders
from orders o left join order_admin x on x.order_id = o.id
group by o.customer_phone;

create view review_summary with (security_invoker = true) as
select count(*) as reviews, round(avg(rating), 1) as average from order_reviews;

-- ---------- 5. Live updates ----------
alter publication supabase_realtime add table order_reviews;

-- ---------- 6. Security ----------
alter table delivery_bands enable row level security;
alter table profiles       enable row level security;
alter table guest_claims   enable row level security;  -- no policy: only the functions use it
alter table order_reviews  enable row level security;

create policy read_bands on delivery_bands for select using (true);
create policy admin_bands on delivery_bands for all using (is_admin()) with check (is_admin());
create policy own_profile on profiles for all
  using (user_id = auth.uid() and not is_guest()) with check (user_id = auth.uid() and not is_guest());
create policy read_reviews on order_reviews for select using (
  is_admin() or exists (select 1 from orders o where o.id = order_id and o.user_id = auth.uid()));

revoke all on delivery_bands, profiles, guest_claims, order_reviews, store_status,
  customer_stats, review_summary from anon, authenticated;
grant select on store_status, delivery_bands to anon, authenticated;
grant insert, update, delete on delivery_bands to authenticated;
grant select, insert, update on profiles to authenticated;
grant select on order_reviews, customer_stats, review_summary to authenticated;

revoke execute on function
  place_order(uuid,uuid,text,text,text,text,text,double precision,double precision,text,jsonb,numeric),
  create_guest_claim(), claim_guest_orders(uuid), confirm_received(uuid), submit_review(uuid,int,text)
  from public, anon;
grant execute on function
  place_order(uuid,uuid,text,text,text,text,text,double precision,double precision,text,jsonb,numeric),
  create_guest_claim(), claim_guest_orders(uuid), confirm_received(uuid), submit_review(uuid,int,text)
  to authenticated;
grant execute on function delivery_quote(double precision,double precision),
  distance_km(double precision,double precision,double precision,double precision), is_guest()
  to anon, authenticated;

-- ---------- 7. Ready for more than food ----------
-- Restaurants and bakeries now. Grocery, crockery, garments and others later,
-- added from the admin panel without code changes.
create table store_types (
  id uuid primary key default gen_random_uuid(),
  name text not null unique check (length(name) between 1 and 40),  -- "Restaurants"
  icon text not null default 'storefront',     -- Material Symbol from the app's fixed list
  is_active boolean not null default true,
  sort_order int not null default 0
);
insert into store_types (name, icon, sort_order) values
  ('Restaurants', 'restaurant', 1), ('Bakeries', 'bakery_dining', 2);

alter table restaurants add column store_type_id uuid references store_types(id);
update restaurants set store_type_id = (select id from store_types
  where name = case when restaurants.name ilike '%bake%' then 'Bakeries' else 'Restaurants' end);
alter table restaurants alter column store_type_id set not null;
create index on restaurants (store_type_id);

alter table menu_items
  add column unit_label text check (length(unit_label) <= 30),   -- "1 kg", "Set of 6"
  add column is_featured boolean not null default false;         -- shown on Home
alter table order_items add column unit_label text;              -- frozen at order time

create function stamp_order_item() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  select unit_label into new.unit_label from menu_items where id = new.menu_item_id;
  return new;
end $$;
create trigger trg_stamp_order_item before insert on order_items
for each row execute function stamp_order_item();

create or replace view restaurant_list with (security_invoker = true) as
select r.id, r.name, r.image_url, r.opens_at, r.closes_at, r.eta_minutes, r.sort_order,
  (r.is_open and is_open_now(r.opens_at, r.closes_at)) as open_now,
  t.id as store_type_id, t.name as store_type, t.icon as store_type_icon
from restaurants r join store_types t on t.id = r.store_type_id
where r.is_active and t.is_active;

-- ---------- 8. One live signal for every shop, menu, price and settings change ----------
create table live_version (
  id int primary key default 1 check (id = 1),
  version bigint not null default 1,
  changed_at timestamptz not null default now()
);
insert into live_version default values;

create function bump_live_version() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  update live_version set version = version + 1, changed_at = now() where id = 1;
  return null;
end $$;

create trigger live_settings    after update on settings
  for each statement execute function bump_live_version();
create trigger live_bands       after insert or update or delete on delivery_bands
  for each statement execute function bump_live_version();
create trigger live_types       after insert or update or delete on store_types
  for each statement execute function bump_live_version();
create trigger live_restaurants after insert or update or delete on restaurants
  for each statement execute function bump_live_version();
create trigger live_categories  after insert or update or delete on categories
  for each statement execute function bump_live_version();
create trigger live_menu        after insert or update or delete on menu_items
  for each statement execute function bump_live_version();

alter publication supabase_realtime add table live_version;

alter table store_types  enable row level security;
alter table live_version enable row level security;
create policy read_types on store_types for select using (is_active or is_admin());
create policy admin_types on store_types for all using (is_admin()) with check (is_admin());
create policy read_live on live_version for select using (true);

revoke all on store_types, live_version from anon, authenticated;
grant select on store_types, live_version to anon, authenticated;
grant insert, update, delete on store_types to authenticated;
