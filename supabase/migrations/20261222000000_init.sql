-- FattaFat database. Run once on an empty Supabase project.

-- ---------- Helpers ----------
create or replace function is_admin() returns boolean
language sql stable set search_path = '' as $$
  select coalesce((auth.jwt() -> 'app_metadata' ->> 'role') = 'admin', false)
$$;

-- Inside an opening window, Pakistan time? Handles closing after midnight.
-- Same opening and closing time means open 24 hours.
create or replace function is_open_now(p_open time, p_close time) returns boolean
language sql stable set search_path = '' as $$
  select case
    when p_open = p_close then true
    when p_open < p_close then t >= p_open and t < p_close
    else t >= p_open or t < p_close
  end
  from (select (now() at time zone 'Asia/Karachi')::time as t) x
$$;

-- 0300-1234567, +92 300 1234567, 923001234567 all become 03001234567
create or replace function normalize_phone(p text) returns text
language sql immutable set search_path = '' as $$
  select regexp_replace(regexp_replace(coalesce(p, ''), '[^0-9]', '', 'g'), '^(0092|92)', '0')
$$;

-- ---------- Tables ----------
create table settings (
  id int primary key default 1 check (id = 1),
  is_open boolean not null default false,
  opens_at time not null default '18:00',
  closes_at time not null default '22:00',
  min_order numeric(10,2) not null default 0 check (min_order >= 0),
  contact_number text not null default '03085162578' check (contact_number ~ '^03[0-9]{9}$'),
  closed_message text not null default 'Abhi orders band hain. Shaam 6 baje se order karein.'
);
insert into settings default values;

create table areas (
  id uuid primary key default gen_random_uuid(),
  name text not null unique,
  delivery_fee numeric(10,2) not null default 100 check (delivery_fee >= 0),
  is_active boolean not null default true,
  sort_order int not null default 0
);

create table restaurants (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  phone text,
  image_url text,
  opens_at time not null default '12:00',
  closes_at time not null default '23:00',
  eta_minutes int not null default 40 check (eta_minutes > 0),
  is_open boolean not null default true,    -- today's manual switch
  is_active boolean not null default true,  -- shown in the app at all
  sort_order int not null default 0,
  created_at timestamptz not null default now()
);

create table categories (
  id uuid primary key default gen_random_uuid(),
  restaurant_id uuid not null references restaurants(id) on delete cascade,
  name text not null,
  sort_order int not null default 0
);
create index on categories (restaurant_id);

create table menu_items (
  id uuid primary key default gen_random_uuid(),
  category_id uuid not null references categories(id) on delete cascade,
  name text not null,
  description text,
  price numeric(10,2) not null check (price >= 0),
  image_url text,
  is_available boolean not null default true,
  sort_order int not null default 0
);
create index on menu_items (category_id);

create sequence order_seq;

create table orders (
  id uuid primary key default gen_random_uuid(),
  order_number text unique not null
    default ('FF-' || lpad(nextval('order_seq')::text, 4, '0')),
  tracking_token text unique not null
    default replace(gen_random_uuid()::text, '-', ''),
  client_ref uuid not null,                 -- stops double orders on double tap
  user_id uuid not null,
  restaurant_id uuid not null references restaurants(id),
  restaurant_name text not null,
  eta_minutes int not null,
  area_id uuid references areas(id) on delete set null,
  area_name text not null,
  status text not null default 'placed'
    check (status in ('placed','confirmed','out_for_delivery','delivered','cancelled')),
  customer_name text not null,
  customer_phone text not null check (customer_phone ~ '^03[0-9]{9}$'),
  address text not null,
  landmark text,
  lat double precision,
  lng double precision,
  note text,
  subtotal numeric(10,2) not null,
  delivery_fee numeric(10,2) not null,
  total numeric(10,2) not null,
  cancel_reason text,                       -- the customer can see this
  confirmed_at timestamptz,
  out_at timestamptz,
  delivered_at timestamptz,
  cancelled_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (user_id, client_ref)
);
create index on orders (created_at desc);
create index on orders (status);
create index on orders (customer_phone);

create table order_items (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references orders(id) on delete cascade,
  menu_item_id uuid references menu_items(id) on delete set null,
  name text not null,
  price numeric(10,2) not null,
  quantity int not null check (quantity between 1 and 20)
);
create index on order_items (order_id);

-- Admin-only facts. Kept apart so customers can never read them.
create table order_admin (
  order_id uuid primary key references orders(id) on delete cascade,
  cost_paid numeric(10,2) check (cost_paid >= 0),    -- food cost paid at the shop
  rider_cost numeric(10,2) check (rider_cost >= 0),  -- paid to the rider
  why_us text,                                       -- why not EkDelivery or Tokrii
  admin_note text,
  updated_at timestamptz not null default now()
);

alter publication supabase_realtime add table orders;

-- ---------- Order status rules ----------
create or replace function stamp_order_status() returns trigger
language plpgsql set search_path = '' as $$
begin
  new.updated_at := now();
  if new.status is distinct from old.status then
    -- Forward steps, plus one step back to correct a wrong tap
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
        new.out_at := coalesce(old.out_at, now()); new.delivered_at := null;
      when 'delivered' then new.delivered_at := now();
      when 'cancelled' then new.cancelled_at := now();
      else null;
    end case;
  end if;
  return new;
end $$;

create trigger trg_stamp_order before update on orders
for each row execute function stamp_order_status();

-- ---------- Place an order ----------
create or replace function place_order(
  p_client_ref uuid, p_restaurant_id uuid, p_area_id uuid,
  p_name text, p_phone text, p_address text, p_landmark text,
  p_lat double precision, p_lng double precision, p_note text,
  p_items jsonb,              -- [{"menu_item_id": "...", "quantity": 2}]
  p_expected_total numeric    -- total the customer saw
) returns json
language plpgsql security definer set search_path = public as $$
declare
  s settings%rowtype; r restaurants%rowtype; a areas%rowtype; o orders%rowtype;
  v_uid uuid := auth.uid();
  v_phone text := normalize_phone(p_phone);
  v_wanted int; v_found int; v_subtotal numeric;
begin
  if v_uid is null then raise exception 'NOT_SIGNED_IN'; end if;
  if p_client_ref is null then raise exception 'MISSING_DETAILS'; end if;

  -- Same tap sent twice: return the first order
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

  select * into a from areas where id = p_area_id and is_active;
  if not found then raise exception 'AREA_NOT_SERVED'; end if;

  if v_phone !~ '^03[0-9]{9}$' then raise exception 'BAD_PHONE'; end if;
  if coalesce(btrim(p_name), '') = '' or coalesce(btrim(p_address), '') = '' then
    raise exception 'MISSING_DETAILS';
  end if;
  if length(p_name) > 80 or length(p_address) > 300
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
  if p_expected_total is not null and p_expected_total <> v_subtotal + a.delivery_fee then
    raise exception 'PRICE_CHANGED';
  end if;

  insert into orders (client_ref, user_id, restaurant_id, restaurant_name, eta_minutes,
    area_id, area_name, customer_name, customer_phone, address, landmark, lat, lng, note,
    subtotal, delivery_fee, total)
  values (p_client_ref, v_uid, r.id, r.name, r.eta_minutes,
    a.id, a.name, btrim(p_name), v_phone, btrim(p_address), nullif(btrim(p_landmark), ''),
    p_lat, p_lng, nullif(btrim(p_note), ''),
    v_subtotal, a.delivery_fee, v_subtotal + a.delivery_fee)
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

-- ---------- Private tracking link (no login, no personal details) ----------
create or replace function track_order(p_token text) returns json
language sql stable security definer set search_path = public as $$
  select json_build_object(
    'order_number', o.order_number, 'status', o.status,
    'restaurant_name', o.restaurant_name, 'eta_minutes', o.eta_minutes,
    'subtotal', o.subtotal, 'delivery_fee', o.delivery_fee, 'total', o.total,
    'created_at', o.created_at, 'confirmed_at', o.confirmed_at, 'out_at', o.out_at,
    'delivered_at', o.delivered_at, 'cancelled_at', o.cancelled_at,
    'items', (select json_agg(json_build_object('name', i.name, 'price', i.price,
                'quantity', i.quantity) order by i.name)
              from order_items i where i.order_id = o.id)
  )
  from orders o where o.tracking_token = p_token
$$;

-- ---------- Customer views (open/closed worked out on the server clock) ----------
create view store_status with (security_invoker = true) as
select s.*, (s.is_open and is_open_now(s.opens_at, s.closes_at)) as open_now
from settings s;

create view restaurant_list with (security_invoker = true) as
select id, name, image_url, opens_at, closes_at, eta_minutes, sort_order,
  (is_open and is_open_now(opens_at, closes_at)) as open_now
from restaurants where is_active;

-- ---------- Admin report views (the caller's RLS applies) ----------
create view customer_stats with (security_invoker = true) as
select customer_phone,
  (array_agg(customer_name order by created_at desc))[1] as name,
  count(*) filter (where status <> 'cancelled') as orders,
  count(*) filter (where status = 'delivered') as delivered_orders,
  max(created_at) as last_order,
  count(*) filter (where status = 'delivered') > 1 as is_repeat
from orders group by customer_phone;

-- Profit counts only orders whose costs are entered; missing_costs shows the rest.
create view daily_report with (security_invoker = true) as
select (o.created_at at time zone 'Asia/Karachi')::date as day,
  count(*) as orders,
  count(*) filter (where o.status = 'delivered') as delivered,
  count(*) filter (where o.status = 'cancelled') as cancelled,
  coalesce(sum(o.total) filter (where o.status = 'delivered'), 0) as sales,
  coalesce(sum(o.total - x.cost_paid - x.rider_cost) filter (where o.status = 'delivered'), 0) as profit,
  count(*) filter (where o.status = 'delivered'
    and (x.cost_paid is null or x.rider_cost is null)) as missing_costs
from orders o left join order_admin x on x.order_id = o.id
group by 1;

create view item_sales with (security_invoker = true) as
select (o.created_at at time zone 'Asia/Karachi')::date as day,
  o.restaurant_name, i.name as item_name,
  sum(i.quantity) as quantity, sum(i.quantity * i.price) as sales
from orders o join order_items i on i.order_id = o.id
where o.status = 'delivered' group by 1, 2, 3;

create view area_sales with (security_invoker = true) as
select (created_at at time zone 'Asia/Karachi')::date as day,
  area_name, count(*) as orders, sum(total) as sales
from orders where status = 'delivered' group by 1, 2;

-- The market test result in one row
create view test_summary with (security_invoker = true) as
select coalesce(sum(delivered_orders), 0) as delivered_orders,
  count(*) filter (where delivered_orders > 0) as customers,
  count(*) filter (where is_repeat) as repeat_customers,
  coalesce(round(100.0 * count(*) filter (where is_repeat)
    / nullif(count(*) filter (where delivered_orders > 0), 0), 1), 0) as repeat_rate
from customer_stats;

-- ---------- Security ----------
alter table settings    enable row level security;
alter table areas       enable row level security;
alter table restaurants enable row level security;
alter table categories  enable row level security;
alter table menu_items  enable row level security;
alter table orders      enable row level security;
alter table order_items enable row level security;
alter table order_admin enable row level security;

create policy read_settings on settings for select using (true);
create policy admin_settings on settings for update using (is_admin()) with check (is_admin());

create policy read_areas on areas for select using (is_active or is_admin());
create policy admin_areas on areas for all using (is_admin()) with check (is_admin());

create policy read_restaurants on restaurants for select using (is_active or is_admin());
create policy admin_restaurants on restaurants for all using (is_admin()) with check (is_admin());

create policy read_categories on categories for select using (
  is_admin() or exists (select 1 from restaurants r where r.id = restaurant_id and r.is_active));
create policy admin_categories on categories for all using (is_admin()) with check (is_admin());

create policy read_menu on menu_items for select using (
  is_admin() or exists (select 1 from categories c where c.id = category_id));
create policy admin_menu on menu_items for all using (is_admin()) with check (is_admin());

-- Orders: no insert policy, so orders are created only by place_order
create policy own_orders on orders for select using (user_id = auth.uid() or is_admin());
create policy admin_update_orders on orders for update using (is_admin()) with check (is_admin());

create policy own_order_items on order_items for select using (
  is_admin() or exists (select 1 from orders o where o.id = order_id and o.user_id = auth.uid()));

create policy admin_only on order_admin for all using (is_admin()) with check (is_admin());

-- ---------- Grants (explicit, so they do not depend on project defaults) ----------
revoke all on all tables in schema public from anon, authenticated;
grant select on settings, areas, restaurants, categories, menu_items,
  store_status, restaurant_list to anon, authenticated;
grant select on orders, order_items, order_admin,
  customer_stats, daily_report, item_sales, area_sales, test_summary to authenticated;
grant update on settings to authenticated;
grant insert, update, delete on areas, restaurants, categories, menu_items, order_admin to authenticated;
grant update (status, cancel_reason) on orders to authenticated;  -- totals can never be edited

revoke execute on function place_order(uuid,uuid,uuid,text,text,text,text,double precision,double precision,text,jsonb,numeric) from public, anon;
grant execute on function place_order(uuid,uuid,uuid,text,text,text,text,double precision,double precision,text,jsonb,numeric) to authenticated;
grant execute on function track_order(text), is_admin(), is_open_now(time, time), normalize_phone(text) to anon, authenticated;

-- ---------- Photos: public read, admin upload, 2 MB, images only ----------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('images', 'images', true, 2097152, array['image/jpeg','image/png','image/webp']);

create policy admin_images on storage.objects for all to authenticated
  using (bucket_id = 'images' and public.is_admin())
  with check (bucket_id = 'images' and public.is_admin());
