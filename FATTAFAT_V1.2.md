# FattaFat update: v1.2.0

Fixes from the first round of testing on the live v1.1.0 site. This file adds to `FATTAFAT_BUILD.md`, `FATTAFAT_V1.1.md` and `FATTAFAT_ACCOUNT_SIMPLE.md`. Where they differ, **this file wins**. All design rules stay: tokens only, shared components, Material 3 Expressive, Material Symbols Rounded, and the same spacing and type on every screen from 320 to 1920 px.

**Keep in mind:** FattaFat is for every kind of shop, not only restaurants. Use "shop" and "item" in all shared text.

| Part | Change |
|---|---|
| A | Opens much faster, and no missing icons after an update |
| B | One checkout with no Guest or Email choice, and Find my order |
| C | Shops section in admin: type, then shop, then items |
| D | Shop page: category filter chips, cart panel fixes, no 20-item limit |
| E | Home: active orders, shop types, square cards, footer |
| F | Delivered and "I didn't get it" |
| G | Order sound without Start shift |
| H | Test, docs, release |

## A. Opening speed and missing icons

**Measured on the live site:** the first visit downloads about 3.4 MB before anything but the logo appears: `canvaskit.wasm` 2.08 MB and `main.dart.js` 1.30 MB. On a fast connection Home takes 4 to 6 seconds. On a slow phone it was about 19. Both files have `no-cache`, and shop data is only requested after the app starts.

1. **Show a real first screen at once.** Replace the logo splash on `/` with a light HTML and CSS version of Home in `index.html`: top bar, red hero with its text and location bar, shop type chips and shop cards. It looks the same as the Flutter page, so the change-over isn't noticeable. Its small script gets `store_status` and `restaurant_list` straight from Supabase while Flutter downloads. A tap on a shop, Find food or the location bar is remembered and opens as soon as Flutter is ready, with a small progress line at the top. No extra font downloads. Other pages show a matching skeleton, not a logo.
2. **Smaller files.** Compress the wasm and JS files with Brotli level 11 in the release workflow. This was measured on the v1.1.0 files: 1.55 MB and 0.79 MB, about 1 MB less. Serve the `.br` files through `.htaccess` with the correct `Content-Type` and `Content-Encoding`, keep the normal files as a fallback, and make sure nothing is compressed twice.
3. **Less code at start.** Load the map, checkout, tracking, sign-in and admin code only when needed. Remove unused packages. Report the size of `main.dart.js` before and after.
4. **Everything in parallel.** Preload the wasm, JS and the fonts Home uses from `index.html`.
5. **Instant second visit.** Put the app's files in a folder named after the version, and let browsers keep that folder for a year (`immutable`). Only `index.html`, `flutter_bootstrap.js`, `version.json` and `manifest.json` stay `no-cache`.
6. **Missing icons.** In browsers that opened v1.0.0, the hero tiles and some chips have no icon, because `MaterialSymbolsRounded.ttf` changed but kept its address and is cached for 7 days. The versioned folder in point 5 must include fonts and all assets. Test by opening v1.0.0, then the new build, in the same browser profile.

**Targets:** on normal 4G (9 Mbps, 170 ms), the first screen with real shops within 1.5 seconds and fully usable within 5. On a second visit, usable within 2. Measure before and after with the same settings and put both in the report. If a target can't be met, say so and explain why.

## B. One simple checkout

Customers shouldn't have to choose a mode. **Remove** the "How do you want to order?" chips, the email field, sign-in, My account and every Sign in link. Leave their database parts in place, unused. The admin login doesn't change. SMTP is no longer needed.

**Checkout:** location, name, phone, address, landmark (optional), note (optional), Place order. Nothing else.

**How customers follow an order**

1. **Same browser:** My orders shows everything, as now.
2. **Tracking link:** Order confirmed keeps **Save link on WhatsApp**. The admin's Confirm step also offers **Send tracking link**, already filled in for WhatsApp.
3. **Any other device: Find my order.** A small form with **order number** and **phone number**, on the My orders page. It calls `find_order(number, phone)` and opens `/track/:token`. That page shows the status, items and total, and never the name, phone or address.
   - `NOT_FOUND`: "We couldn't find an order with this number and phone." Use the same message whichever one is wrong.
   - `TOO_MANY_TRIES`: "Too many tries. Please wait an hour or call us."
   - `BAD_PHONE`: the usual phone message.

**My orders** also gets a small **Your details** card (name, phone, address, location saved on this browser) with Edit and **Clear my details**.

Redirect `/account` to `/orders`.

## C. Admin: one Shops section

Remove **Restaurants** and **Shop types** from the menu. Add one item, **Shops** (`storefront`), with three levels:

1. **Shops** (`/admin/shops`): a grid of shop types, such as Restaurants, Bakeries, Supermarkets and Marts. Each card shows the icon, name, number of shops and an on/off state. Main button: **Add type**. A search field finds any shop by name.
2. **One type** (`/admin/shops/:typeId`): every shop of that type, with photo, name, Open today and Show in app. Main button: **Add restaurant**, **Add bakery** and so on, using the type's name. The type is already chosen. Edit type, turn off and delete are in a menu at the top.
3. **One shop** (`/admin/shops/:typeId/:shopId`): two tabs, **Items** (categories and items, everything now on the Menu page) and **Details** (the shop form). A new shop opens on Details first, then offers "Add the first item".

- Breadcrumbs at the top: Shops, Restaurants, Hassan Tikka Shop. Each part is a link. Back goes up one level.
- Store types with a singular name for the button. Derive it in the app for the common ones, and fall back to "Add shop".
- Keep **Items** in the side menu (today's Menu page, renamed) as a shortcut: choose a shop, then go to its Items tab.
- Redirect the old addresses. The Dashboard checklist and every link must use the new ones.
- Rename **Order in list** to **Position on Home**, helper: "1 shows first". Rename "Delivery time (minutes)" helper to "An average. Customers see About 40 min".

## D. Shop page

**1. Category chips are filters.** Today a chip only scrolls the full list. Change it:

- The first chip is **All**, selected at the start, showing every category with its heading.
- Tapping **Kabab** shows only Kabab items, at once, with no page load. The other categories are hidden.
- **The cart never changes when the chip changes.** Items added under Kabab stay when the customer opens Rice. The cart panel, or the View cart bar on phones, is always visible and shows everything.
- A chip shows how many of its items are in the cart, such as "Kabab 3".
- Changing chips keeps the page at the top of the list. The chip row stays in view while scrolling, and scrolls sideways on phones.
- The chosen chip is in the address (`?c=`), so refresh and Back keep it.

**2. No 20-item limit.** The limit was protection against mistakes. It is now an admin setting: **Most of one item per order**, default 100 (`settings.max_quantity`, also in `store_status`).

- Tapping the number in the stepper opens a number field, so nobody has to tap plus 50 times.
- At the limit: "For more than 100, please call us" with the Call button.
- Orders with a total above Rs 10,000, or more than 20 of one item, get a "Large order" label in admin, as a reminder to confirm carefully on the phone.

**3. Cart panel on large screens** (seen at 1600 px):

- The panel is cut off at Total and lies over the footer, and **the Checkout button can't be seen**. Bill and Checkout must always be visible at the bottom of the panel, and only the item list scrolls. The panel must never cover the footer.
- "From Rs 100" isn't lined up with the other amounts. Align all amounts to the right edge.
- The chip row has a heavy shadow and too much space below it. Use a thin divider only while it is stuck.

**4. Unit.** Items show "Rs 1,200 · 8" because a plain number was typed as the unit. Rename the field to **Size or pack (optional)**, helper "For example 1 kg, 500 ml or 6 pieces". Refuse a value that is only a number: "Add what the number means, such as 8 pieces". For existing ones, don't show a unit that is only a number, and mark it in admin as needing a fix.

## E. Home and footer

**1. Active orders must not push the page down.** Remove the order bars above the hero. Show **one** slim bar that floats at the bottom of the screen, above the bottom navigation on phones and at the bottom right on larger screens:

- One order: status symbol, "FF-0014, Out for delivery", **Track**.
- Two or more: "3 orders in progress", **View**, which opens My orders.
- Always one bar, however many orders. It updates live, can be closed until the next status change, and never covers a button or the end of the page.
- My orders in the navigation shows a small count.

**2. Every shop type shows.** Supermarkets and other new types are missing from the chips because the app only lists types that already have a shop. Show a chip for **every type that is turned on**, in the admin's order. A type with no visible shop shows "Supermarkets are coming soon" with a WhatsApp button. Turning a type off in admin hides it.

**3. Shop cards.** Same width and design, but the picture is now **square (1:1)**. Two cards in a row on phones, three from 600 px, four from 1200 px. Fill the square without stretching, and show the middle of the photo. In admin, the photo upload shows a square crop with move and zoom, and asks for a square photo of at least 800 px. The colored letter block is square too.

**4. Wording for all shops.** "Pick your food" becomes "Pick what you need". "Find food" becomes "See shops". Keep the headline.

**5. Footer.** Link only to pages that exist: **All shops, My orders, Cart, Privacy**, then Call, WhatsApp and hours. Remove How it works and Sign in. The three steps stay on Home as they are.

## F. Delivered, and what if it didn't arrive

**The rule:** the admin marks **Delivered** after the rider says the food is handed over and the cash is collected. This finishes the order. The customer's confirmation is helpful but never required.

**Admin**

- **Delivered** asks: "Has the rider handed over the order and collected Rs 1,240?" **Yes, delivered** or **Not yet**.

**Customer**

- While Out for delivery: **I received my order** stays, as an optional extra.
- When the admin marks Delivered first: "Your order was delivered. Did you get it?" with **Yes, I got it** (then the review) and **No, I didn't get it**. It disappears after 24 hours.
- **No** asks for an optional note and calls `report_not_received(order_id, note)`. The customer sees "We're checking with the rider and will call you", plus Call and WhatsApp.

**Admin again**

- A report rings the alarm like a new order. It appears first under Needs attention: "FF-0014: customer says it didn't arrive".
- The order shows the note, Call customer, and two choices: **Go back to Out for delivery**, or **Problem solved** (`resolve_not_received`).
- Reports show how many orders were reported.

Codes: `CANNOT_REPORT` shows "Please call us about this order."

## G. Sound without Start shift

Start shift and the store switch looked like two switches for the same thing. They aren't: the store switch lets customers order, and Start shift only unlocked sound, because browsers block it until someone taps. Make this automatic:

- Any first tap or key press in admin, including Sign in, turns the sound on. Turning the store on does too.
- Remove the Start shift button and its bar. Only if sound is really blocked and the store is open, show one small line: "Tap anywhere to hear new orders".
- A bell button in the top bar shows Sound on or Sound off, plays a test tone when turned on, and remembers the choice.
- The alarm, wake lock and repeat rules stay the same, and run whenever the store is open.

## Database migration

Save as `supabase/migrations/20261224000000_v1_2.sql` and run it once, after the two v1.1 migrations. It was tested on top of them with 74 checks and keeps all data. The live v1.1.0 site keeps working after it runs.

```sql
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
```

## H. Testing and release

Test it yourself before release, with a customer and an admin open together. The database rules are the same for your test data as before: names start with "Autotest", and only those are deleted.

**Must pass**

- [ ] First screen and second visit times, before and after, on the same settings
- [ ] v1.0.0, then v1.1.0, then this build in one browser profile: every icon shows
- [ ] An order needs only location, name, phone and address. No mode, email or sign-in anywhere
- [ ] Find my order works on another device, and a wrong phone shows nothing
- [ ] Add 3 items under one chip, switch to another chip and add 2: the cart has all 5 and the total is right
- [ ] 60 of one item can be ordered, and the admin limit works
- [ ] At 1280, 1366, 1600 and 1920 px with 1, 3 and 10 items in the cart: Checkout is always visible and nothing covers the footer
- [ ] With 0, 1 and 4 active orders, the hero stays in the same place
- [ ] A new shop type shows on Home at once, before it has any shop
- [ ] Add type, shop, category and item in one go, on a phone and on a computer
- [ ] "I didn't get it" rings in admin, and both ways of closing it work
- [ ] A new order rings after a normal login, with no Start shift
- [ ] Every footer link opens a real page
- [ ] All older tests still pass. Remove only the tests for features this file removes

**Release**

- Update `FATTAFAT_BUILD.md` and `CHANGELOG.md`, and write `docs/TEST_REPORT_v1.2.0.md` with screenshots.
- Set the version to `1.2.0`, push to `main`, wait for the workflow, and check the zip.
- Give the owner the release link, the Hostinger steps, the before and after speed, and a short honest list of what a person must still check on a real phone.
