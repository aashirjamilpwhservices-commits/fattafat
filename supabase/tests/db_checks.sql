-- Database checks from FATTAFAT_BUILD.md section 12 (DB).
-- Everything runs in one transaction that is rolled back, so nothing is kept.
begin;
create temp table results (n serial, check_name text, pass boolean, detail text);
grant all on results to public;
grant all on sequence results_n_seq to public;

-- Open the store for the test only (rolled back at the end).
update settings set is_open = true, opens_at = '00:00', closes_at = '00:00';
update restaurants set opens_at = '00:00', closes_at = '00:00';

create or replace function pg_temp.as_user(p_role text, p_uid uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    case when p_uid is null then json_build_object('role', p_role)::text
         else json_build_object('role', p_role, 'sub', p_uid, 'app_metadata', '{}'::json)::text end, true);
  perform set_config('request.jwt.claim.sub', coalesce(p_uid::text, ''), true);
  perform set_config('role', p_role, true);
end $$;

create or replace function pg_temp.res(n text, ok boolean, d text default null) returns void language sql as $$
  insert into results (check_name, pass, detail) values (n, ok, d) $$;

do $$
declare
  ua uuid := gen_random_uuid(); ub uuid := gen_random_uuid();
  area uuid; rk uuid; rp uuid; naan uuid; karahi uuid; pizza uuid; cake uuid;
  ref uuid := gen_random_uuid(); tok text; o1 json; o2 json; oid uuid; n int; msg text;
begin
  select id into area from areas where name = 'Sample Area 1';
  select id into rk from restaurants where name = 'Sample Karahi House';
  select id into rp from restaurants where name = 'Sample Pizza Point';
  select id into karahi from menu_items where name = 'Chicken Karahi (Half)';
  select id into naan from menu_items where name = 'Roghni Naan';
  select id into pizza from menu_items where name = 'Chicken Tikka Pizza (Small)';
  select id into cake from menu_items where name = 'Chocolate Cake (1 lb)';

  -- 1. Signed-out visitors can read the menu but not orders
  perform pg_temp.as_user('anon', null);
  select count(*) into n from menu_items;
  perform pg_temp.res('Signed-out visitor can read the menu', n = 6, n || ' items');
  select count(*) into n from restaurant_list;
  perform pg_temp.res('Signed-out visitor can read restaurant_list and store_status',
    n = 3 and (select count(*) from store_status) = 1, n || ' restaurants');
  begin
    perform count(*) from orders;
    perform pg_temp.res('Signed-out visitor cannot read orders', false, 'select worked');
  exception when insufficient_privilege then
    perform pg_temp.res('Signed-out visitor cannot read orders', true, 'permission denied');
  end;
  begin
    perform place_order(gen_random_uuid(), rk, area, 'X', '03001234567', 'Addr', null, null, null, null,
      json_build_array(json_build_object('menu_item_id', karahi, 'quantity', 1))::jsonb, null);
    perform pg_temp.res('Signed-out visitor cannot call place_order', false, 'worked');
  exception when insufficient_privilege then
    perform pg_temp.res('Signed-out visitor cannot call place_order', true, 'permission denied');
  end;
  perform pg_temp.as_user('postgres', null);

  -- Customer A places an order
  perform pg_temp.as_user('authenticated', ua);
  o1 := place_order(ref, rk, area, 'Ali', '0300-1234567', 'House 1', 'Mosque', 32.9, 72.4, 'Less spicy',
    json_build_array(json_build_object('menu_item_id', karahi, 'quantity', 1),
                     json_build_object('menu_item_id', naan, 'quantity', 2))::jsonb, 1120);
  oid := (o1->>'id')::uuid;
  perform pg_temp.res('Customer can place an order', oid is not null, o1::text);

  -- 4. Same client_ref twice gives one order
  o2 := place_order(ref, rk, area, 'Ali', '0300-1234567', 'House 1', 'Mosque', 32.9, 72.4, 'Less spicy',
    json_build_array(json_build_object('menu_item_id', karahi, 'quantity', 1),
                     json_build_object('menu_item_id', naan, 'quantity', 2))::jsonb, 1120);
  select count(*) into n from orders where client_ref = ref;
  perform pg_temp.res('Same client_ref twice gives one order', (o2->>'id') = (o1->>'id') and n = 1, n || ' row(s)');

  -- 3. Wrong total, negative quantity, another restaurant's item
  begin
    perform place_order(gen_random_uuid(), rk, area, 'Ali', '03001234567', 'House 1', null, null, null, null,
      json_build_array(json_build_object('menu_item_id', karahi, 'quantity', 1))::jsonb, 999);
    perform pg_temp.res('Wrong total is rejected', false, 'accepted');
  exception when others then
    perform pg_temp.res('Wrong total is rejected', sqlerrm = 'PRICE_CHANGED', sqlerrm);
  end;
  begin
    perform place_order(gen_random_uuid(), rk, area, 'Ali', '03001234567', 'House 1', null, null, null, null,
      json_build_array(json_build_object('menu_item_id', karahi, 'quantity', -2))::jsonb, null);
    perform pg_temp.res('Negative quantity is rejected', false, 'accepted');
  exception when others then
    perform pg_temp.res('Negative quantity is rejected', sqlerrm = 'BAD_QUANTITY', sqlerrm);
  end;
  begin
    perform place_order(gen_random_uuid(), rk, area, 'Ali', '03001234567', 'House 1', null, null, null, null,
      json_build_array(json_build_object('menu_item_id', karahi, 'quantity', 15),
                       json_build_object('menu_item_id', karahi, 'quantity', 6))::jsonb, null);
    perform pg_temp.res('More than 20 of one item (split across lines) is rejected', false, 'accepted');
  exception when others then
    perform pg_temp.res('More than 20 of one item (split across lines) is rejected', sqlerrm = 'BAD_QUANTITY', sqlerrm);
  end;
  begin
    perform place_order(gen_random_uuid(), rk, area, 'Ali', '03001234567', 'House 1', null, null, null, null,
      json_build_array(json_build_object('menu_item_id', pizza, 'quantity', 1))::jsonb, null);
    perform pg_temp.res('Another restaurant''s item is rejected', false, 'accepted');
  exception when others then
    perform pg_temp.res('Another restaurant''s item is rejected', sqlerrm = 'ITEM_UNAVAILABLE', sqlerrm);
  end;
  begin
    perform place_order(gen_random_uuid(), rk, area, 'Ali', '12345', 'House 1', null, null, null, null,
      json_build_array(json_build_object('menu_item_id', karahi, 'quantity', 1))::jsonb, null);
    perform pg_temp.res('Bad phone is rejected', false, 'accepted');
  exception when others then
    perform pg_temp.res('Bad phone is rejected', sqlerrm = 'BAD_PHONE', sqlerrm);
  end;
  perform pg_temp.as_user('postgres', null);

  -- 2. Customer B can't read A's order, order_admin, or change price/status
  insert into order_admin (order_id, cost_paid, rider_cost) values (oid, 900, 100);
  perform pg_temp.as_user('authenticated', ub);
  select count(*) into n from orders where id = oid;
  perform pg_temp.res('Another customer cannot read the order', n = 0, n || ' rows');
  select count(*) into n from order_items where order_id = oid;
  perform pg_temp.res('Another customer cannot read its items', n = 0, n || ' rows');
  select count(*) into n from order_admin;
  perform pg_temp.res('A customer cannot read any row of order_admin', n = 0, n || ' rows');
  update orders set status = 'confirmed' where id = oid;
  get diagnostics n = row_count;
  perform pg_temp.res('Another customer cannot change status', n = 0, n || ' rows changed');
  perform pg_temp.as_user('postgres', null);

  perform pg_temp.as_user('authenticated', ua);
  select count(*) into n from orders where id = oid;
  perform pg_temp.res('The customer can read their own order', n = 1, n || ' rows');
  select count(*) into n from order_admin;
  perform pg_temp.res('The ordering customer cannot read order_admin', n = 0, n || ' rows');
  update orders set status = 'confirmed' where id = oid;
  get diagnostics n = row_count;
  perform pg_temp.res('The customer cannot change their own status', n = 0, n || ' rows changed');
  begin
    update orders set total = 1 where id = oid;
    perform pg_temp.res('The customer cannot change the total', false, 'update allowed');
  exception when insufficient_privilege then
    perform pg_temp.res('The customer cannot change the total', true, 'permission denied');
  end;
  begin
    update menu_items set price = 1 where id = karahi;
    get diagnostics n = row_count;
    perform pg_temp.res('A customer cannot change a menu price', n = 0, n || ' rows changed');
  exception when insufficient_privilege then
    perform pg_temp.res('A customer cannot change a menu price', true, 'permission denied');
  end;
  begin
    insert into orders (client_ref, user_id, restaurant_id, restaurant_name, eta_minutes, area_name,
      customer_name, customer_phone, address, subtotal, delivery_fee, total)
    values (gen_random_uuid(), ua, rk, 'x', 1, 'x', 'x', '03001234567', 'x', 0, 0, 0);
    perform pg_temp.res('A customer cannot insert orders directly', false, 'insert allowed');
  exception when insufficient_privilege then
    perform pg_temp.res('A customer cannot insert orders directly', true, 'permission denied');
  end;
  perform pg_temp.as_user('postgres', null);

  -- Admin can update status, and totals are still locked
  perform set_config('request.jwt.claims', json_build_object('role','authenticated','sub',gen_random_uuid(),
    'app_metadata', json_build_object('role','admin'))::text, true);
  perform set_config('role', 'authenticated', true);
  update orders set status = 'confirmed' where id = oid;
  get diagnostics n = row_count;
  perform pg_temp.res('Admin can confirm an order', n = 1, n || ' rows changed');
  begin
    update orders set status = 'delivered' where id = oid;
    perform pg_temp.res('Skipping a status step is rejected', false, 'allowed');
  exception when others then
    perform pg_temp.res('Skipping a status step is rejected', sqlerrm = 'BAD_STATUS_CHANGE', sqlerrm);
  end;
  begin
    update orders set total = 1 where id = oid;
    perform pg_temp.res('Even an admin cannot edit totals', false, 'allowed');
  exception when insufficient_privilege then
    perform pg_temp.res('Even an admin cannot edit totals', true, 'permission denied');
  end;
  select count(*) into n from order_admin;
  perform pg_temp.res('Admin can read order_admin', n = 1, n || ' rows');
  perform pg_temp.as_user('postgres', null);

  -- Public tracking link has no personal details
  select tracking_token into tok from orders where id = oid;
  perform pg_temp.as_user('anon', null);
  o2 := track_order(tok);
  perform pg_temp.res('Tracking link works without a session and has no personal details',
    o2 is not null and o2::text not like '%Ali%' and o2::text not like '%House 1%' and o2::text not like '%0300%',
    left(o2::text, 120));
  perform pg_temp.res('Unknown tracking token returns nothing', track_order('nope') is null, null);
  perform pg_temp.as_user('postgres', null);

  -- 5. 0300-1234567 and +92 300 1234567 count as one customer
  perform pg_temp.as_user('authenticated', ub);
  perform place_order(gen_random_uuid(), rk, area, 'Ali B', '+92 300 1234567', 'House 2', null, null, null, null,
    json_build_array(json_build_object('menu_item_id', karahi, 'quantity', 1))::jsonb, null);
  perform pg_temp.as_user('postgres', null);
  select count(*) into n from customer_stats where customer_phone = '03001234567';
  perform pg_temp.res('0300-1234567 and +92 300 1234567 are one customer',
    n = 1 and (select orders from customer_stats where customer_phone = '03001234567') = 2
    and normalize_phone('0300-1234567') = normalize_phone('+92 300 1234567'), n || ' customer row(s)');

  -- 6. Hours that pass midnight
  perform pg_temp.res('is_open_now: 6 pm to 1 am logic (both branches)',
    is_open_now((now() at time zone 'Asia/Karachi')::time + interval '2 hours', (now() at time zone 'Asia/Karachi')::time + interval '1 hour') = true
    and is_open_now((now() at time zone 'Asia/Karachi')::time + interval '1 hour', (now() at time zone 'Asia/Karachi')::time + interval '2 hours') = false
    and is_open_now((now() at time zone 'Asia/Karachi')::time - interval '1 hour', (now() at time zone 'Asia/Karachi')::time + interval '1 hour') = true
    and is_open_now('18:00', '18:00') = true,
    'PK time now ' || (now() at time zone 'Asia/Karachi')::time(0));
end $$;

select n, pass, check_name, detail from results order by n;
rollback;
