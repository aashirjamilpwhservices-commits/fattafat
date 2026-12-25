# FattaFat v2.0.0

**Status: final.** Build everything in this file, in one release. It is on top of v1.5.0. Where it differs from an earlier file, this file wins. Anything it doesn't mention stays as it is.

Pictures: `FattaFat 2.0 customer design.png` and `FattaFat 2.0 admin and rider design.png`. They show layout, spacing, colours and wording. Shops, items, prices and the phone number in them are examples. Real shop and item photos replace the coloured icon areas, as today.

## What changes

1. New Home: hero with three slides, three services, items on Home
2. Item sheet, shop menu, all items page
3. One order page instead of cart and checkout
4. Shop location, shop radius, delivery fee by distance
5. One order from two shops
6. Rider bulao: send a parcel, buy for me
7. Rider link
8. Call and WhatsApp
9. Admin: Rates, shop location, phone order, items from a CSV file, orders, reports
10. Map

## Rules for every screen

- Everything works the same at 360, 390, 768, 1024 and 1366 px and wider. Nothing overlaps, no text is cut in the middle of a price, no sideways page scroll. Every tap target is at least 48 px.
- Colours, spacing and text sizes come from `lib/core/tokens.dart`, text from `lib/core/strings.dart`, icons only from Material Symbols Rounded. Flat colours, no gradients.
- Every list and page has its loading (the existing shimmer, same size as the content), empty, error with Try again, and loaded state.
- Every rate, limit, number and switch comes from the database and changes live on open pages, as v1.5 does.
- Money is worked out only by the database functions below. The app never calculates a fee itself.
- A button that saves shows progress, can't be tapped twice, and keeps everything typed if it fails.
- Use one word for one thing: shop, item, order, rider, parcel, errand (admin) and "Buy for me" (customers).
- Add no other permanent banners, popups or sounds.

## 1. Home

Order on phones and computers: hero, location bar (phones), three services, search, category chips, Popular near you, Deals, call strip, shops, footer. The bar for an active order stays as it is. "How it works" (computers) moves below the shops.

**Hero.** The owner allows a new hero. Three slides, exactly as in the picture:

| Slide | Colour | Title | Line | Button |
|---|---|---|---|---|
| 1 | primary | Bhook lagi? FattaFat mangwao. | Talagang ki dukanon se, aap ke darwaze par. | See shops: scrolls to the shops, never opens the map |
| 2 | accent | Kuch bhejna hai? Rider bulao. | Hum aap se le kar un tak pohanchate hain. | Send a parcel |
| 3 | text (near black) | Kuch mangwana hai? Hum le aate hain. | List likhein, rider khareed kar pohancha dega. | Buy for me |

- The status label (open, closed, no rider) stays on every slide. While customers can't order, slide 1 shows the v1.5 closed or no rider line in place of its own.
- Changes every 6 seconds with a 300 ms slide. It stops for good on this visit after a swipe, a dot or a Pause tap. It waits while a finger, mouse or keyboard focus is on it, while the tab is hidden and while the hero is off screen. With reduced motion it never moves by itself.
- Swipe on touch, dots and arrow keys. Every dot has a label ("Slide 2 of 3"). The Pause icon changes to Play.
- All slides have the same height at every width, so the page never jumps.
- A service that is switched off in Rates loses its slide and its tile. With one slide there are no dots and no Pause.
- `web/index.html` paints slide 1 in exactly the same place and size, so nothing moves when the app takes over.

**Location.** Phones: the bar under the hero. Computers: the outlined button in the hero. Without a location it says "Set your location to see delivery fees". The map opens only from here, or where an address is needed.

**Three services.** Order from shops (scrolls to the shops), Send a parcel, Buy for me. Always visible, because people miss what is only on a later slide.

**Items.** `find_items` with the saved location, the chosen category and the section:
- **Popular near you** (`popular`, 12): items the admin marked as featured, then the most delivered in 30 days. If it is empty, use `all` with the title **Items near you**. Hide it only when there are no items.
- **Deals** (`deals`, 12): hidden when there are none.
- "See all" opens `/items` with that section.
- Cards as in the picture: photo, name (2 lines at most), shop, price, crossed out old price, Add. All cards in a row are the same height. After Add the button becomes minus, quantity, plus in the same place. Tapping the rest of the card opens the item.
- An item of a closed shop shows "Closed" and can't be added.

**Search** finds shops and items (`find_items` with `p_query`), 300 ms after typing stops. An older, slower answer never replaces a newer one. Remove the loading of up to 3,000 items at start: Home loads only what it shows.

**Shops.** `nearby_shops` decides which shops show. Without a location: every shop, without a fee. With a location: only shops that deliver there, with their own fee. None: "No shop delivers to this location yet" with Change location and Call us.

## 2. Item, menu, all items

- **Item sheet** (bottom sheet on phones, dialog on computers), as in the picture: photo, name, price, old price, unit, description, shop with status and fee, **See full menu**, quantity, Add, **Order now**. Address `/item/<id>`, so Back closes it, a refresh keeps it and the link can be shared. An item that is gone says so and offers the shop or Home.
- **Order now** adds the item and opens Your order.
- **Shop page** keeps its menu as today, with the same item cards behaviour. A shop that doesn't deliver to the saved location opens normally from a link, but says "This shop doesn't deliver to your location" with Change location, and Add is off.
- **`/items`**: search, category chips, All, Popular, Deals, 24 items at a time with "Show more". Back returns to the same scroll position.

## 3. Your order: one page

`/cart` and `/checkout` become one page, **Your order**, as in the picture. The old addresses lead to it. The side panel for the cart on the computer shop page stays, and its button opens this page.

- From top to bottom: items grouped by shop, Deliver to, Your details, note, payment, **Place order, Rs X**.
- A returning customer sees their saved address and details filled in, so the way is Add, View order, Place order.
- A new customer fills in the fields on the same page. No steps and no extra page.
- "Order for someone else" stays, closed at first.
- The fee, each extra shop and the total show before Place order, from `shop_quote`. While it is being worked out, that line shimmers and Place order waits.
- If something is missing, Place order scrolls to the first field, focuses it and says what is needed.
- Every refusal of `create_order` has its own clear sentence and a way to fix it, for example `SHOP_OUT_OF_RANGE`: "Burger Point doesn't deliver to this location", with Change location and Remove its items. `PRICE_CHANGED` shows the new total and asks once.
- The bar at the bottom of the other pages says "2 items, Rs 1,350, View order".

## 4. Location, radius and fee

- Every shop has a pin and a radius. The city circle stays as the outer border. Both are straight lines, so the circle on the map is what is checked.
- Fee = base + per km x road distance from shop to customer, rounded up to Rs 10. Road distance = straight line x the road number in Rates.
- The rider's pay counts the whole trip: office to shop to customer.
- A shop without a pin uses the office location, and a shop without a radius uses the city radius, so all shops of today keep working.
- `delivery_bands` is no longer used and leaves the admin screens. Its table stays.
- Every order saves its distances and the rates used. New rates never change an old order.
- Use `location_check` in the location picker. PostGIS isn't needed.

## 5. One order from two shops

- The cart holds items from several shops, up to the number in Rates. The "start a new cart" question goes away.
- A shop too many: "One order can have items from 2 shops. Remove Burger Point to add this." with Remove and Keep. Shops too far apart: "These shops are too far from each other for one order." The numbers come from Rates.
- The first time a second shop is added, say once: "Second shop adds Rs 60 to delivery".
- A cart saved by v1.5 on the phone opens correctly.
- Inside: `orders`, `order_stores`, `order_items`. The customer sees one order, one total and one order number.
- Tracking shows each shop with Preparing or Picked up. If one shop cancels, its items are crossed out with the reason, and the new total shows.
- Order again puts back the items of all its shops, and says which are gone.

## 6. Rider bulao

One page, `/rider`, with two tabs, as in the picture. `/rider?for=parcel` and `/rider?for=errand` open the right one. Switching tabs keeps what was typed.

**Send a parcel:** what is it, pick up from (map pin, address, name, phone), deliver to (map pin, address, landmark, name, phone), who pays (sender at pickup, or receiver at delivery), the rider's fee. "I am the sender" and "I am the receiver" fill in the customer's own details. Line: "It must fit on a motorbike. No passengers, cash, jewellery, weapons or anything illegal."

**Buy for me:** what should we buy, from which shop (Any shop, or a pin and its name), don't spend more than, deliver to, details, the fee, "You pay at most Rs X". Under the amount: "Up to Rs 3,000. Above Rs 1,000 you pay for the items first." with the numbers from Rates. Before the button: "You see the shop's receipt before you pay. If you order something and don't take it, you still owe its price." Not allowed: prescription medicine, cigarettes, anything illegal.

- Fee from `point_quote`, order from `create_order`. The button is **Call a rider**.
- Closed, no rider and outside the area work as they do for shops.
- After ordering: the same confirmed page, My orders, tracking and Find my order, with the right words: "Rider confirmed", "Picked up", "Items bought", "On the way", "Delivered". No "Preparing" for a parcel.
- When payment first is needed: "We call you to confirm and tell you where to send Rs 2,000. The rider shops after it arrives." Tracking shows Waiting for payment, then Payment received.
- After buying, tracking shows the real price, the receipt photo and the new total.

## 7. Rider link

`/rider-job/<token>`, no sign-in, only for that order. It uses only `rider_job` and `rider_step`.

- As in the picture: order number, pickups in the given order with items, Call, Map and Picked; then the customer with address, landmark, Call and Map; then the cash to collect in large text; then Delivered. The rider's own pay shows in a small line at the bottom.
- **Map** opens Google Maps directions to the pin: `https://www.google.com/maps/dir/?api=1&destination=<lat>,<lng>&travelmode=two-wheeler`. If a phone doesn't accept two-wheeler it still opens. No pin: hide Map.
- A tap on Picked shows Undo for 10 seconds, and the card keeps a small "Not picked" afterwards.
- Delivered asks once: "Did you collect Rs 1,300?" with Yes, delivered and Not yet.
- Parcel paid by the sender: the cash box is under Pick up and says "Collect from the sender".
- Errand: the list, the most to spend, then "I bought it" with the price on the receipt and its photo. Make the photo smaller than 1 MB on the phone, upload it to `receipts/<upload_key>/<random name>.jpg`, then call `rider_step` with `bought`. If the photo fails, the price can still be saved, and the photo tried again. If there is an advance, show "Give back Rs X" or "Collect Rs X".
- Bad internet: the tap stays marked as "Not sent yet" and is sent again when the internet returns. Doing a step twice is safe.
- Refresh the job every 15 seconds while visible, and when the tab returns.
- After delivery: "Delivered. Thank you." and nothing about the customer. Cancelled and wrong links have their own page.
- `noindex`, and no `Referer` to other sites. The page doesn't load admin code.

## 8. Call and WhatsApp

- **Call strip** on Home: "Call karke order karein", the number, Call. As in the picture.
- **Floating Call button** on phones, on customer pages. Tapping it opens a small sheet with Call and WhatsApp. It sits above the order bar and the bottom menu, and never covers a button, price or the last line of a page.
- On Your order, Rider bulao and the map it isn't shown, because it would cover the main button. Those pages have "Need help? Call us" as text below the button.
- The Call and WhatsApp icons in the top bar on phones go away, since the floating button replaces them. Computers show the number in the top bar.
- Errors that stop an order show "Or order by phone" with Call.
- The number comes only from Settings.
- Every tap calls `log_call_tap` without waiting for it. It counts taps, not real calls, and the report says so.

## 9. Admin

**Rates**, a new page in the menu, and a button on the Dashboard. As in the picture, with these additions: switches for Send a parcel and Buy for me, and phones show the examples under the fields.
- Customer rates save to `settings`, rider pay to `rider_rates`.
- Examples come from `preview_rates` while typing. A loss is shown in red but doesn't stop saving.
- "New rates count for new orders only."
- Leaving with unsaved changes asks first.
- The old fee bands leave the Delivery page. The rest of that page (office pin, city circle, rider switch) stays.

**Shop form:** location pin with the circle on a map, radius (empty: city radius), extra delivery fee ("For shops far from the office"). It shows the road distance to the office. The shop list shows "Location not set" until the pin is saved. A shop outside the city circle gets a warning.

**Item form:** "Old price" (must be more than the price, then the item is in Deals), Featured as today, and Draft or Live.

**Items from a file** (button on the shop's items and on the Items list, where the shop is chosen first):
1. **Download sample**: `category,name,price,unit,description` with 3 example rows, UTF-8 with BOM so Excel shows Urdu correctly.
2. Upload a `.csv`. Read commas, semicolons and tabs, quotes, line breaks inside quotes, any letter case and order of the headings, empty lines, UTF-8 and Windows-1252. A missing heading is named. More than 1,000 rows or 2 MB: say so. An `.xlsx` file: "Save it as CSV first" with the two steps.
3. **Preview** from `import_items` with `p_apply` false, as in the picture. Wrong rows are red and each has its own sentence. Filter by New, New price, Same, Mistakes.
4. The button says exactly what will happen. Wrong rows are skipped, and "Download mistakes" gives them back as a CSV with the reason.
5. New items are drafts. After that: "18 items saved as drafts" with **Publish all** and **Check them first**. The Items list gets a Draft filter, selecting several, and Publish.
6. The same category and name in the same shop changes only the price.

**Phone order** (button on Orders and Dashboard): type (shop items, parcel, buy for me), phone first. A known number fills in the last name and address. Then the items from any shop with search, address, landmark, a map pin or "No pin, set the fee by hand", and the total. Save calls `create_order` with `source: phone`. The order starts as Confirmed, without a sound or alert, and has a "Phone" label. The admin may take one while the store is closed: show a small note.

**Orders:**
- Labels Shop, Parcel, Buy for me and Phone, plus a filter for them. Shop orders with two shops show both names.
- Order page: items by shop, "This shop can't deliver" with a reason (`cancel_order_store`) while there are two shops, distances, fee parts, rider pay.
- **Rider**: name and phone (earlier riders are suggested), then Send on WhatsApp and Copy link. "Change rider" stops the old link. The page shows live what the rider has done.
- **Errand**: the list, the most to spend with Change, Payment first with "Received Rs X", real price and receipt, office cash given, "Cash returned", and "The customer didn't take it" which cancels the order, saves the loss (filled in with the item price plus the rider's pay, and the admin can change it), and offers "Payment first next time for this number".
- When a cancelled order has an advance, show "Return Rs X to the customer" until it is marked as returned (`advance_returned_at`).
- `order_admin` now has a row from the start with the rider's pay filled in. The admin can still change it. Every place that saved a new row must update it instead.

**Alerts:** `admin-alert` says "New order", "New parcel" or "New errand". Nothing for phone orders.

**Reports:** profit now counts losses from errands. Add losses, orders by kind and source (`kind_report`), and call taps by screen.

**Other files:** update `supabase/clean_start.sql`, the privacy page (the rider sees the name, phone and address of that order; receipts), the footer (Send a parcel, Buy for me) and the page titles.

## 10. Map

- Use OpenFreeMap (`https://tiles.openfreemap.org/styles/liberty`), free and without a key, because the present OpenStreetMap tile server may stop commercial apps at any time. Keep the "OpenStreetMap" and "OpenFreeMap" credits on the map.
- The address of the map style is in one place in the code.
- These are vector tiles. Choose the free package that works best in Flutter web, test it on a 4x slowed down phone, and load it only when a map opens. If no package is smooth and reliable, keep the present map, and say so in your report.
- Pin, GPS, zoom, the circle and the keyboard behaviour of the picker stay as they are. Pin plus landmark is the main way; address search stays an extra.
- If the map can't load: "The map didn't load" with Try again and Call us.

## Speed and safety

- The first screen isn't slower than v1.5.0: measure both, on the same slowed down phone. Admin, map, CSV and rider pages load only when opened.
- Photos load small in cards and only near the screen.
- Customers can't read rider pay, rider links, drafts, customer flags, call taps or other people's orders. Test each with the public key.

## Database

Two parts. The live v1.5 site keeps taking orders after part 1.

**Part 1**, `supabase/migrations/20270101000000_v2_0.sql`. Run it once on the live database after it passed on a test database with a copy of the structure.

```sql
-- FattaFat v2.0.0, part 1. Run once, after the v1.5 migrations. Keeps all existing data.
-- The v1.5 site keeps working after it: the old place_order and delivery_quote stay until part 2.

-- ---------- 1. Rates and limits, all set by the admin ----------
-- Everybody can read settings, so what the rider is paid has its own private table.
alter table settings
  add column road_factor        numeric(4,2)  not null default 1.3  check (road_factor between 1 and 3),
  add column fee_base           numeric(10,2) not null default 80   check (fee_base >= 0),
  add column fee_per_km         numeric(10,2) not null default 25   check (fee_per_km >= 0),
  add column extra_shop_fee     numeric(10,2) not null default 60   check (extra_shop_fee >= 0),
  add column max_shops          int           not null default 2    check (max_shops between 1 and 5),
  add column max_shop_gap_km    numeric(5,2)  not null default 2    check (max_shop_gap_km > 0),
  add column parcel_on          boolean       not null default true,
  add column parcel_base        numeric(10,2) not null default 80   check (parcel_base >= 0),
  add column parcel_per_km      numeric(10,2) not null default 25   check (parcel_per_km >= 0),
  add column errand_on          boolean       not null default true,
  add column errand_base        numeric(10,2) not null default 80   check (errand_base >= 0),
  add column errand_per_km      numeric(10,2) not null default 25   check (errand_per_km >= 0),
  add column errand_service_fee numeric(10,2) not null default 30   check (errand_service_fee >= 0),
  add column errand_max         numeric(10,2) not null default 3000 check (errand_max > 0),
  add column errand_advance_over numeric(10,2) not null default 1000 check (errand_advance_over >= 0);

create table rider_rates (
  id int primary key default 1 check (id = 1),
  per_order  numeric(10,2) not null default 40 check (per_order >= 0),
  per_km     numeric(10,2) not null default 15 check (per_km >= 0),
  extra_shop numeric(10,2) not null default 20 check (extra_shop >= 0)
);
insert into rider_rates default values;
alter table rider_rates enable row level security;
create policy admin_rider_rates on rider_rates for all using (is_admin()) with check (is_admin());
revoke all on rider_rates from anon, authenticated;
grant select, update on rider_rates to authenticated;

drop view store_status;
create view store_status with (security_invoker = true) as
select s.*, (s.is_open and is_open_now(s.opens_at, s.closes_at)) as open_now
from settings s;
revoke all on store_status from anon, authenticated;
grant select on store_status to anon, authenticated;

-- ---------- 2. Where each shop is and how far it delivers ----------
-- No location yet: the office is used, exactly like today. No radius: the city radius.
alter table restaurants
  add column lat double precision check (lat between -90 and 90),
  add column lng double precision check (lng between -180 and 180),
  add column radius_km numeric(5,2) check (radius_km > 0 and radius_km <= 50),
  add column extra_fee numeric(10,2) not null default 0 check (extra_fee >= 0),
  add constraint shop_pin_both check ((lat is null) = (lng is null));

create or replace view restaurant_list with (security_invoker = true) as
select r.id, r.name, r.image_url, r.opens_at, r.closes_at, r.eta_minutes, r.sort_order,
  (r.is_open and is_open_now(r.opens_at, r.closes_at)) as open_now,
  t.id as store_type_id, t.name as store_type, t.icon as store_type_icon
from restaurants r join store_types t on t.id = r.store_type_id
where r.is_active and t.is_active;

-- ---------- 3. Items: drafts and deals ----------
alter table menu_items
  add column is_draft boolean not null default false,
  add column old_price numeric(10,2) check (old_price > 0);   -- shown crossed out while above price

drop policy read_menu on menu_items;
create policy read_menu on menu_items for select using (
  is_admin() or (not is_draft and exists (select 1 from categories c where c.id = category_id)));

-- ---------- 4. Orders: several shops, parcels, errands, phone orders ----------
alter table orders
  add column kind text not null default 'shop' check (kind in ('shop', 'parcel', 'errand')),
  add column source text not null default 'app' check (source in ('app', 'phone')),
  add column pickup_lat double precision,
  add column pickup_lng double precision,
  add column pickup_address text check (length(pickup_address) <= 300),
  add column pickup_name text check (length(pickup_name) <= 80),
  add column pickup_phone text check (pickup_phone ~ '^03[0-9]{9}$'),
  add column parcel_payer text check (parcel_payer in ('sender', 'receiver')),
  add column what text check (length(what) <= 500),              -- what to carry or to buy
  add column goods_limit numeric(10,2) check (goods_limit > 0),  -- errand: don't spend more
  add column goods_actual numeric(10,2) check (goods_actual >= 0),
  add column receipt_url text check (length(receipt_url) <= 500),
  add column advance_required boolean not null default false,
  add column advance_amount numeric(10,2) not null default 0 check (advance_amount >= 0),
  add column advance_paid_at timestamptz,
  add column office_km numeric(6,2),                             -- office to the first stop, by road
  add column trip_km numeric(6,2),                               -- what the customer pays for, by road
  add column fee_parts jsonb,                                    -- the rates used, so old orders never change
  add column picked_at timestamptz;                              -- parcel or errand picked up

alter table order_admin
  add column cash_given numeric(10,2) check (cash_given >= 0),   -- office cash the rider took
  add column cash_returned_at timestamptz,
  add column advance_returned_at timestamptz,                    -- advance given back after a cancel
  add column loss numeric(10,2) check (loss >= 0);               -- goods nobody paid for

create table order_stores (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references orders(id) on delete cascade,
  restaurant_id uuid references restaurants(id) on delete set null,
  name text not null,
  position int not null,                                         -- pickup order for the rider
  lat double precision,
  lng double precision,
  subtotal numeric(10,2) not null,
  status text not null default 'active' check (status in ('active', 'cancelled')),
  cancel_reason text check (length(cancel_reason) <= 200),
  picked_at timestamptz,
  unique (order_id, position)
);
create index on order_stores (restaurant_id);
alter table order_items add column order_store_id uuid references order_stores(id) on delete cascade;
create index on order_items (order_store_id);

alter table order_stores enable row level security;
create policy own_order_stores on order_stores for select using (
  is_admin() or exists (select 1 from orders o where o.id = order_id
    and (o.user_id = auth.uid() or o.account_email = my_email())));
revoke all on order_stores from anon, authenticated;
grant select on order_stores to authenticated;
grant select on order_stores to service_role;

-- Every order made before this version, and by the old site until part 2, gets its one shop
create function backfill_order_stores() returns int
language plpgsql security definer set search_path = public as $$
declare n int;
begin
  insert into order_stores (order_id, restaurant_id, name, position, subtotal)
  select o.id, o.restaurant_id, o.restaurant_name, 1, o.subtotal
  from orders o where o.kind = 'shop' and not exists (select 1 from order_stores s where s.order_id = o.id);
  get diagnostics n = row_count;
  update order_items i set order_store_id = s.id
  from order_stores s where s.order_id = i.order_id and i.order_store_id is null and s.position = 1;
  return n;
end $$;
revoke execute on function backfill_order_stores() from public, anon, authenticated;
select backfill_order_stores();

create or replace function guard_shop_delete() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if exists (select 1 from orders o left join order_stores s on s.order_id = o.id
             where o.status in ('placed', 'confirmed', 'out_for_delivery')
               and (o.restaurant_id = old.id or (s.restaurant_id = old.id and s.status = 'active'))) then
    raise exception 'SHOP_HAS_ACTIVE_ORDERS';
  end if;
  return old;
end $$;

-- ---------- 5. Quotes. One place works out every fee ----------
create function round_fee(p numeric) returns numeric
language sql immutable set search_path = '' as $$ select ceil(p / 10) * 10 $$;

-- Is this point inside the city circle?
create function location_check(p_lat double precision, p_lng double precision) returns json
language plpgsql stable security definer set search_path = public as $$
declare s settings%rowtype; d numeric;
begin
  select * into s from settings where id = 1;
  if p_lat is null or p_lng is null
     or p_lat not between -90 and 90 or p_lng not between -180 and 180 then
    return json_build_object('ok', false, 'reason', 'LOCATION_REQUIRED');
  end if;
  d := distance_km(s.hub_lat, s.hub_lng, p_lat, p_lng);
  return json_build_object('ok', d <= s.delivery_radius_km, 'distance_km', d,
    'radius_km', s.delivery_radius_km,
    'reason', case when d > s.delivery_radius_km then 'OUT_OF_RANGE' end);
end $$;

-- Private: includes what the rider is paid
create function shop_quote_full(p_shops uuid[], p_lat double precision, p_lng double precision) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  s settings%rowtype; rr rider_rates%rowtype; c json; v record;
  n int := 0; prev_lat double precision; prev_lng double precision;
  v_office numeric := 0; v_between numeric := 0; v_trip numeric := 0; v_last numeric := 0;
  v_shop_extra numeric := 0; v_stops jsonb := '[]'; v_fee numeric; v_pay numeric; v_bad uuid;
begin
  select * into s from settings where id = 1;
  select * into rr from rider_rates where id = 1;
  c := location_check(p_lat, p_lng);
  if not (c ->> 'ok')::boolean then return c::jsonb; end if;
  if not s.rider_available then return '{"ok":false,"reason":"RIDER_UNAVAILABLE"}'; end if;
  if coalesce(cardinality(p_shops), 0) = 0 then return '{"ok":false,"reason":"EMPTY_CART"}'; end if;
  if (select count(distinct x) from unnest(p_shops) x) > s.max_shops then
    return jsonb_build_object('ok', false, 'reason', 'TOO_MANY_SHOPS', 'max_shops', s.max_shops);
  end if;

  select a.id into v_bad from restaurants a
  where a.id = any(p_shops)
    and distance_km(coalesce(a.lat, s.hub_lat), coalesce(a.lng, s.hub_lng), p_lat, p_lng)
        > coalesce(a.radius_km, s.delivery_radius_km) limit 1;
  if found then return jsonb_build_object('ok', false, 'reason', 'SHOP_OUT_OF_RANGE', 'shop_id', v_bad); end if;

  if exists (select 1 from restaurants a join restaurants b on a.id < b.id
      where a.id = any(p_shops) and b.id = any(p_shops)
        and distance_km(coalesce(a.lat, s.hub_lat), coalesce(a.lng, s.hub_lng),
                        coalesce(b.lat, s.hub_lat), coalesce(b.lng, s.hub_lng)) > s.max_shop_gap_km) then
    return jsonb_build_object('ok', false, 'reason', 'SHOPS_TOO_FAR', 'max_gap_km', s.max_shop_gap_km);
  end if;

  -- The shop farthest from the customer first, the nearest last
  for v in
    select r.id, r.extra_fee, coalesce(r.lat, s.hub_lat) as la, coalesce(r.lng, s.hub_lng) as ln,
      distance_km(coalesce(r.lat, s.hub_lat), coalesce(r.lng, s.hub_lng), p_lat, p_lng) as d
    from restaurants r where r.id = any(p_shops) order by d desc, r.id
  loop
    n := n + 1;
    if n = 1 then
      v_office := round(distance_km(s.hub_lat, s.hub_lng, v.la, v.ln) * s.road_factor, 2);
      v_trip := round(v.d * s.road_factor, 2);
    else
      v_between := v_between + round(distance_km(prev_lat, prev_lng, v.la, v.ln) * s.road_factor, 2);
    end if;
    v_last := round(v.d * s.road_factor, 2);
    v_shop_extra := v_shop_extra + v.extra_fee;
    v_stops := v_stops || jsonb_build_object('id', v.id, 'lat', v.la, 'lng', v.ln);
    prev_lat := v.la; prev_lng := v.ln;
  end loop;
  if n <> (select count(distinct x) from unnest(p_shops) x) then
    return '{"ok":false,"reason":"RESTAURANT_CLOSED"}';
  end if;

  v_fee := round_fee(s.fee_base + s.fee_per_km * v_trip + v_shop_extra) + s.extra_shop_fee * (n - 1);
  v_pay := round_fee(rr.per_order + rr.per_km * (v_office + v_between + v_last)) + rr.extra_shop * (n - 1);
  return jsonb_build_object('ok', true, 'fee', v_fee, 'trip_km', v_trip, 'office_km', v_office,
    'rider_pay', v_pay, 'stops', v_stops,
    'parts', jsonb_build_object('base', s.fee_base, 'per_km', s.fee_per_km, 'km', v_trip,
      'shop_extra', v_shop_extra, 'extra_shops', n - 1, 'extra_shop_fee', s.extra_shop_fee));
end $$;

-- p_pick empty: an errand from any shop, so the trip starts at the office
create function point_quote_full(p_kind text, p_pick_lat double precision, p_pick_lng double precision,
  p_lat double precision, p_lng double precision) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  s settings%rowtype; rr rider_rates%rowtype; c json;
  la double precision; ln double precision; v_office numeric; v_trip numeric; v_base numeric; v_km numeric; v_service numeric;
begin
  select * into s from settings where id = 1;
  select * into rr from rider_rates where id = 1;
  if p_kind not in ('parcel', 'errand')
     or (p_kind = 'parcel' and not s.parcel_on) or (p_kind = 'errand' and not s.errand_on) then
    return '{"ok":false,"reason":"SERVICE_OFF"}';
  end if;
  if p_kind = 'parcel' and (p_pick_lat is null or p_pick_lng is null) then
    return '{"ok":false,"reason":"PICKUP_REQUIRED"}';
  end if;
  la := coalesce(p_pick_lat, s.hub_lat); ln := coalesce(p_pick_lng, s.hub_lng);
  c := location_check(la, ln);
  if not (c ->> 'ok')::boolean then return '{"ok":false,"reason":"PICKUP_OUT_OF_RANGE"}'; end if;
  c := location_check(p_lat, p_lng);
  if not (c ->> 'ok')::boolean then return c::jsonb; end if;
  if not s.rider_available then return '{"ok":false,"reason":"RIDER_UNAVAILABLE"}'; end if;

  v_office := round(distance_km(s.hub_lat, s.hub_lng, la, ln) * s.road_factor, 2);
  v_trip := round(distance_km(la, ln, p_lat, p_lng) * s.road_factor, 2);
  v_base := case p_kind when 'parcel' then s.parcel_base else s.errand_base end;
  v_km := case p_kind when 'parcel' then s.parcel_per_km else s.errand_per_km end;
  v_service := case p_kind when 'errand' then s.errand_service_fee else 0 end;
  return jsonb_build_object('ok', true, 'fee', round_fee(v_base + v_km * v_trip + v_service),
    'trip_km', v_trip, 'office_km', v_office,
    'rider_pay', round_fee(rr.per_order + rr.per_km * (v_office + v_trip)),
    'parts', jsonb_build_object('base', v_base, 'per_km', v_km, 'km', v_trip, 'service_fee', v_service));
end $$;

-- What customers may see
create function shop_quote(p_shops uuid[], p_lat double precision, p_lng double precision) returns jsonb
language sql stable security definer set search_path = public as $$
  select shop_quote_full(p_shops, p_lat, p_lng) - 'rider_pay' - 'office_km' - 'stops'
$$;
create function point_quote(p_kind text, p_pick_lat double precision, p_pick_lng double precision,
  p_lat double precision, p_lng double precision) returns jsonb
language sql stable security definer set search_path = public as $$
  select point_quote_full(p_kind, p_pick_lat, p_pick_lng, p_lat, p_lng) - 'rider_pay' - 'office_km'
$$;

-- Shops that deliver to this point, with the fee for each. Without a point: every shop, no fee.
create function nearby_shops(p_lat double precision default null, p_lng double precision default null)
returns table (id uuid, distance_km numeric, fee numeric)
language sql stable security definer set search_path = public as $$
  select r.id, x.d,
    case when x.d is not null then round_fee(s.fee_base + s.fee_per_km * round(x.d * s.road_factor, 2) + r.extra_fee) end
  from restaurants r join store_types t on t.id = r.store_type_id and t.is_active
  cross join settings s
  cross join lateral (select case when p_lat is null or p_lng is null then null else
    distance_km(coalesce(r.lat, s.hub_lat), coalesce(r.lng, s.hub_lng), p_lat, p_lng) end as d) x
  where r.is_active and s.id = 1
    and (x.d is null or (x.d <= coalesce(r.radius_km, s.delivery_radius_km)
      and distance_km(s.hub_lat, s.hub_lng, p_lat, p_lng) <= s.delivery_radius_km))
$$;

-- ---------- 6. Items for Home, the items page and search ----------
create function find_items(p_section text default 'all', p_lat double precision default null,
  p_lng double precision default null, p_type uuid default null, p_query text default null,
  p_offset int default 0, p_limit int default 24)
returns table (id uuid, name text, description text, price numeric, old_price numeric, unit_label text,
  image_url text, category text, shop_id uuid, shop_name text, store_type_id uuid, store_type_icon text,
  shop_open boolean, has_photo boolean)
language sql stable security definer set search_path = public as $$
  with sold as (
    select i.menu_item_id, sum(i.quantity) as n
    from order_items i join orders o on o.id = i.order_id
    where p_section = 'popular' and o.status = 'delivered' and o.created_at > now() - interval '30 days'
    group by 1
  ), x as (
    select m.*, c.name as cat, r.id as rid, r.name as rname, r.sort_order as rsort, t.id as tid, t.icon as ticon,
      (r.is_open and is_open_now(r.opens_at, r.closes_at)) as ropen, coalesce(sold.n, 0) as n,
      row_number() over (partition by r.id order by (m.image_url is null), m.is_featured desc, m.sort_order, m.id) as rn
    from menu_items m
    join categories c on c.id = m.category_id
    join restaurants r on r.id = c.restaurant_id and r.is_active
    join store_types t on t.id = r.store_type_id and t.is_active
    join nearby_shops(p_lat, p_lng) near on near.id = r.id
    left join sold on sold.menu_item_id = m.id
    where m.is_available and not m.is_draft
      and (p_type is null or t.id = p_type)
      and (p_section <> 'popular' or m.is_featured or sold.n > 0)
      and (p_section <> 'deals' or m.old_price > m.price)
      and not exists (                        -- every word typed must be somewhere in the item
        select 1 from regexp_split_to_table(lower(btrim(coalesce(p_query, ''))), '\s+') w
        where w <> '' and position(w in lower(m.name || ' ' || coalesce(m.description, '') || ' ' || c.name || ' ' || r.name)) = 0)
  )
  select x.id, x.name, x.description, x.price, case when x.old_price > x.price then x.old_price end,
    x.unit_label, x.image_url, x.cat, x.rid, x.rname, x.tid, x.ticon, x.ropen, x.image_url is not null
  from x
  order by x.ropen desc,
    case when p_section = 'popular' then x.is_featured end desc nulls last,
    case when p_section = 'popular' then x.n end desc nulls last,
    x.rn, x.rsort, x.id                       -- one item from each shop in turn
  offset greatest(p_offset, 0) limit least(greatest(p_limit, 1), 60)
$$;

-- ---------- 7. Placing any order ----------
create table customer_flags (                 -- set by the admin, never shown to customers
  phone text primary key check (phone ~ '^03[0-9]{9}$'),
  errand_advance_only boolean not null default false
);
alter table customer_flags enable row level security;
create policy admin_flags on customer_flags for all using (is_admin()) with check (is_admin());
revoke all on customer_flags from anon, authenticated;
grant select, insert, update, delete on customer_flags to authenticated;

-- p: client_ref, kind, items [{menu_item_id, quantity}], name, phone, address, area_name, landmark, lat, lng,
-- note, receiver_name, receiver_phone, expected_total,
-- pickup_lat, pickup_lng, pickup_address, pickup_name, pickup_phone, payer, what, goods_limit,
-- and only from the admin: source 'phone', fee_override
create function create_order(p jsonb) returns json
language plpgsql security definer set search_path = public as $$
declare
  s settings%rowtype; o orders%rowtype; q jsonb;
  v_uid uuid := auth.uid();
  v_ref uuid := (p ->> 'client_ref')::uuid;
  v_kind text := coalesce(p ->> 'kind', 'shop');
  v_phone_order boolean := coalesce(p ->> 'source', 'app') = 'phone';
  v_phone text := normalize_phone(p ->> 'phone');
  v_rname text := nullif(btrim(p ->> 'receiver_name'), '');
  v_rphone text := nullif(normalize_phone(p ->> 'receiver_phone'), '');
  v_pname text := nullif(btrim(p ->> 'pickup_name'), '');
  v_pphone text := nullif(normalize_phone(p ->> 'pickup_phone'), '');
  v_paddr text := nullif(btrim(p ->> 'pickup_address'), '');
  v_what text := nullif(btrim(p ->> 'what'), '');
  v_payer text := p ->> 'payer';
  v_lat double precision := (p ->> 'lat')::double precision;
  v_lng double precision := (p ->> 'lng')::double precision;
  v_plat double precision := (p ->> 'pickup_lat')::double precision;
  v_plng double precision := (p ->> 'pickup_lng')::double precision;
  v_limit numeric := (p ->> 'goods_limit')::numeric;
  v_override numeric := (p ->> 'fee_override')::numeric;
  v_items jsonb := p -> 'items';
  v_shops uuid[]; v_names text; v_eta int; v_wanted int; v_found int;
  v_subtotal numeric := 0; v_fee numeric; v_advance boolean := false;
begin
  if v_uid is null then raise exception 'NOT_SIGNED_IN'; end if;
  if v_ref is null or v_kind not in ('shop', 'parcel', 'errand') then raise exception 'MISSING_DETAILS'; end if;
  if (v_phone_order or v_override is not null) and not is_admin() then raise exception 'NOT_ALLOWED'; end if;
  if v_override < 0 then raise exception 'BAD_AMOUNT'; end if;

  select * into o from orders where user_id = v_uid and client_ref = v_ref;
  if found then
    return json_build_object('id', o.id, 'order_number', o.order_number, 'total', o.total, 'tracking_token', o.tracking_token);
  end if;

  select * into s from settings where id = 1;
  -- The admin on the phone decides about opening hours. Customers can't order while closed.
  if not v_phone_order and (not s.is_open or not is_open_now(s.opens_at, s.closes_at)) then
    raise exception 'STORE_CLOSED';
  end if;

  if v_phone !~ '^03[0-9]{9}$' then raise exception 'BAD_PHONE'; end if;
  if coalesce(btrim(p ->> 'name'), '') = '' or coalesce(btrim(p ->> 'address'), '') = '' then
    raise exception 'MISSING_DETAILS';
  end if;
  if (v_rname is null) <> (v_rphone is null) then raise exception 'RECEIVER_DETAILS'; end if;
  if v_rphone !~ '^03[0-9]{9}$' then raise exception 'BAD_RECEIVER_PHONE'; end if;
  if length(v_rname) > 80 or length(p ->> 'name') > 80 or length(p ->> 'address') > 300
     or length(p ->> 'area_name') > 120 or length(p ->> 'landmark') > 150 or length(p ->> 'note') > 300
     or length(v_pname) > 80 or length(v_paddr) > 300 or length(v_what) > 500 then
    raise exception 'TEXT_TOO_LONG';
  end if;
  if not is_admin() and (select count(*) from orders
      where status = 'placed' and (user_id = v_uid or customer_phone = v_phone)) >= 3 then
    raise exception 'TOO_MANY_OPEN_ORDERS';
  end if;

  if v_kind = 'shop' then
    if v_items is null or jsonb_typeof(v_items) <> 'array' or jsonb_array_length(v_items) = 0 then
      raise exception 'EMPTY_CART';
    end if;
    if exists (select 1 from jsonb_to_recordset(v_items) as i(menu_item_id uuid, quantity int)
        group by i.menu_item_id
        having i.menu_item_id is null or bool_or(i.quantity is null or i.quantity < 1)
            or sum(i.quantity) > s.max_quantity) then
      raise exception 'BAD_QUANTITY';
    end if;
    with w as (select menu_item_id, sum(quantity) as q
      from jsonb_to_recordset(v_items) as i(menu_item_id uuid, quantity int) group by 1)
    select (select count(*) from w), count(*), coalesce(sum(m.price * w.q), 0), array_agg(distinct c.restaurant_id)
      into v_wanted, v_found, v_subtotal, v_shops
    from w join menu_items m on m.id = w.menu_item_id and m.is_available and not m.is_draft
    join categories c on c.id = m.category_id;
    if v_found <> v_wanted then raise exception 'ITEM_UNAVAILABLE'; end if;
    if exists (select 1 from restaurants r where r.id = any(v_shops) and (not r.is_active
        or (not v_phone_order and (not r.is_open or not is_open_now(r.opens_at, r.closes_at))))) then
      raise exception 'RESTAURANT_CLOSED';
    end if;
    if v_subtotal < s.min_order and not v_phone_order then raise exception 'BELOW_MIN_ORDER'; end if;
    select string_agg(name, ' + ' order by name), max(eta_minutes) into v_names, v_eta
      from restaurants where id = any(v_shops);
    q := shop_quote_full(v_shops, v_lat, v_lng);
  else
    if v_what is null then raise exception 'MISSING_DETAILS'; end if;
    v_names := case v_kind when 'parcel' then 'Parcel' else 'Errand' end;
    v_eta := 45;
    if v_kind = 'parcel' then
      if v_paddr is null or v_pname is null or v_pphone is null or v_rname is null then raise exception 'MISSING_DETAILS'; end if;
      if v_pphone !~ '^03[0-9]{9}$' then raise exception 'BAD_PICKUP_PHONE'; end if;
      if v_payer is null or v_payer not in ('sender', 'receiver') then raise exception 'MISSING_DETAILS'; end if;
      v_limit := null;
    else
      if v_limit is null or v_limit <= 0 then raise exception 'BAD_AMOUNT'; end if;
      if v_limit > s.errand_max then raise exception 'AMOUNT_TOO_HIGH'; end if;
      v_payer := null;
      v_advance := v_limit > s.errand_advance_over
        or exists (select 1 from customer_flags f where f.phone = v_phone and f.errand_advance_only);
    end if;
    q := point_quote_full(v_kind, v_plat, v_plng, v_lat, v_lng);
  end if;

  if not (q ->> 'ok')::boolean then
    -- On the phone the admin may take an order without a map pin and set the fee by hand
    if not (v_phone_order and v_override is not null and q ->> 'reason' in ('LOCATION_REQUIRED', 'PICKUP_REQUIRED')) then
      raise exception '%', q ->> 'reason';
    end if;
  end if;
  v_fee := coalesce(v_override, (q ->> 'fee')::numeric);
  if p ->> 'expected_total' is not null and (p ->> 'expected_total')::numeric <> v_subtotal + v_fee then
    raise exception 'PRICE_CHANGED';
  end if;

  insert into orders (client_ref, user_id, kind, source, status, confirmed_at, restaurant_id, restaurant_name, eta_minutes,
    area_name, customer_name, customer_phone, address, landmark, lat, lng, note, distance_km, office_km, trip_km, fee_parts,
    subtotal, delivery_fee, total, receiver_name, receiver_phone,
    pickup_lat, pickup_lng, pickup_address, pickup_name, pickup_phone, parcel_payer, what, goods_limit, advance_required)
  values (v_ref, v_uid, v_kind, case when v_phone_order then 'phone' else 'app' end,
    case when v_phone_order then 'confirmed' else 'placed' end, case when v_phone_order then now() end,
    case when cardinality(v_shops) = 1 then v_shops[1] end, v_names, v_eta,
    coalesce(nullif(btrim(p ->> 'area_name'), ''), 'Pinned location'), btrim(p ->> 'name'), v_phone,
    btrim(p ->> 'address'), nullif(btrim(p ->> 'landmark'), ''), v_lat, v_lng, nullif(btrim(p ->> 'note'), ''),
    case when v_lat is not null then distance_km(s.hub_lat, s.hub_lng, v_lat, v_lng) end,
    (q ->> 'office_km')::numeric, (q ->> 'trip_km')::numeric,
    coalesce(q -> 'parts', '{}') || case when v_override is null then '{}' else jsonb_build_object('set_by_hand', v_override) end,
    v_subtotal, v_fee, v_subtotal + v_fee, v_rname, v_rphone,
    v_plat, v_plng, v_paddr, v_pname, v_pphone, v_payer, v_what, v_limit, v_advance)
  on conflict (user_id, client_ref) do nothing
  returning * into o;

  if o.id is null then
    select * into o from orders where user_id = v_uid and client_ref = v_ref;
  else
    if v_kind = 'shop' then
      insert into order_stores (order_id, restaurant_id, name, position, lat, lng, subtotal)
      select o.id, r.id, r.name,
        row_number() over (order by coalesce(st.pos, 0), r.name),
        r.lat, r.lng,
        (select sum(m.price * i.quantity) from jsonb_to_recordset(v_items) as i(menu_item_id uuid, quantity int)
         join menu_items m on m.id = i.menu_item_id join categories c on c.id = m.category_id and c.restaurant_id = r.id)
      from restaurants r
      left join lateral (select t.ord as pos from jsonb_array_elements(q -> 'stops') with ordinality t(e, ord)
                         where (t.e ->> 'id')::uuid = r.id) st on true
      where r.id = any(v_shops);

      insert into order_items (order_id, order_store_id, menu_item_id, name, price, quantity)
      select o.id, os.id, m.id, m.name, m.price, sum(i.quantity)::int
      from jsonb_to_recordset(v_items) as i(menu_item_id uuid, quantity int)
      join menu_items m on m.id = i.menu_item_id
      join categories c on c.id = m.category_id
      join order_stores os on os.order_id = o.id and os.restaurant_id = c.restaurant_id
      group by os.id, m.id, m.name, m.price;
    end if;
    -- What the rider earns, filled in for the admin, who can still change it
    insert into order_admin (order_id, rider_cost) values (o.id, (q ->> 'rider_pay')::numeric);
  end if;
  return json_build_object('id', o.id, 'order_number', o.order_number, 'total', o.total, 'tracking_token', o.tracking_token);
end $$;

-- No alert for an order the admin is typing in
create or replace function order_alert() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' then
    if new.source = 'app' then perform send_admin_alert('new_order', new.id); end if;
  elsif new.status = 'cancelled' and old.status <> 'cancelled' and new.cancelled_by = 'customer' then
    perform send_admin_alert('customer_cancelled', new.id);
  elsif new.not_received_at is not null and old.not_received_at is null then
    perform send_admin_alert('not_received', new.id);
  end if;
  return null;
end $$;

-- One shop of a two-shop order can't deliver: only its part goes
create function cancel_order_store(p_store_id uuid, p_reason text) returns void
language plpgsql security definer set search_path = public as $$
declare st order_stores%rowtype; o orders%rowtype; v_off numeric;
begin
  if not is_admin() then raise exception 'NOT_ALLOWED'; end if;
  if coalesce(btrim(p_reason), '') = '' then raise exception 'CANCEL_REASON_REQUIRED'; end if;
  select * into st from order_stores where id = p_store_id;
  if not found then raise exception 'NOT_FOUND'; end if;
  select * into o from orders where id = st.order_id for update;
  select * into st from order_stores where id = p_store_id;
  if o.status not in ('placed', 'confirmed') or st.status <> 'active' or st.picked_at is not null then
    raise exception 'CANNOT_CANCEL';
  end if;
  if (select count(*) from order_stores where order_id = o.id and status = 'active') < 2 then
    raise exception 'LAST_SHOP';
  end if;
  update order_stores set status = 'cancelled', cancel_reason = btrim(p_reason) where id = st.id;
  -- The extra shop fee charged on this order goes away too. A fee set by hand stays.
  v_off := case when o.fee_parts ? 'set_by_hand' then 0
    else least(o.delivery_fee, coalesce((o.fee_parts ->> 'extra_shop_fee')::numeric, 0)) end;
  update orders set subtotal = subtotal - st.subtotal, delivery_fee = delivery_fee - v_off,
    total = total - st.subtotal - v_off,
    restaurant_name = (select string_agg(name, ' + ' order by name) from order_stores where order_id = o.id and status = 'active'),
    -- The rider already has everything that is left: the order is on its way
    status = case when o.status = 'confirmed' and not exists (select 1 from order_stores
      where order_id = o.id and status = 'active' and picked_at is null) then 'out_for_delivery' else status end
  where id = o.id;
end $$;

-- ---------- 8. Errand money ----------
create function set_goods_private(p_order_id uuid, p_amount numeric, p_receipt text) returns void
language plpgsql security definer set search_path = public as $$
declare o orders%rowtype;
begin
  select * into o from orders where id = p_order_id and kind = 'errand' for update;
  if not found or o.status not in ('confirmed', 'out_for_delivery') then raise exception 'NOT_ALLOWED'; end if;
  if o.advance_required and o.advance_paid_at is null then raise exception 'ADVANCE_NOT_PAID'; end if;
  if p_amount is null or p_amount <= 0 then raise exception 'BAD_AMOUNT'; end if;
  if p_amount > o.goods_limit then raise exception 'OVER_LIMIT'; end if;
  update orders set goods_actual = p_amount, subtotal = p_amount, total = p_amount + delivery_fee,
    receipt_url = coalesce(nullif(p_receipt, ''), receipt_url), picked_at = coalesce(picked_at, now()),
    status = 'out_for_delivery'
  where id = o.id;
  insert into order_admin (order_id, cost_paid) values (o.id, p_amount)
  on conflict (order_id) do update set cost_paid = excluded.cost_paid, updated_at = now();
end $$;

create function set_goods_cost(p_order_id uuid, p_amount numeric) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not is_admin() then raise exception 'NOT_ALLOWED'; end if;
  perform set_goods_private(p_order_id, p_amount, null);
end $$;

create function set_advance_paid(p_order_id uuid, p_amount numeric) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not is_admin() then raise exception 'NOT_ALLOWED'; end if;
  if p_amount is null or p_amount < 0 then raise exception 'BAD_AMOUNT'; end if;
  update orders set advance_amount = p_amount, advance_paid_at = case when p_amount > 0 then now() end
  where id = p_order_id and kind = 'errand' and status in ('placed', 'confirmed')
    and (p_amount = 0 or not advance_required or p_amount >= goods_limit);
  if not found then raise exception 'ADVANCE_TOO_LOW'; end if;
end $$;

-- The customer agrees on the phone to spend more
create function set_goods_limit(p_order_id uuid, p_limit numeric) returns void
language plpgsql security definer set search_path = public as $$
declare s settings%rowtype;
begin
  if not is_admin() then raise exception 'NOT_ALLOWED'; end if;
  select * into s from settings where id = 1;
  if p_limit is null or p_limit <= 0 then raise exception 'BAD_AMOUNT'; end if;
  if p_limit > s.errand_max then raise exception 'AMOUNT_TOO_HIGH'; end if;
  update orders set goods_limit = p_limit,
    advance_required = advance_required or p_limit > s.errand_advance_over,
    -- A bigger limit than the advance already sent needs the rest first
    advance_paid_at = case when advance_paid_at is not null and advance_amount >= p_limit then advance_paid_at end
  where id = p_order_id and kind = 'errand' and status in ('placed', 'confirmed') and goods_actual is null;
  if not found then raise exception 'NOT_ALLOWED'; end if;
end $$;

-- ---------- 9. The rider's private link, no sign-in ----------
create table rider_links (
  order_id uuid primary key references orders(id) on delete cascade,
  token text unique not null default replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', ''),
  upload_key uuid unique not null default gen_random_uuid(),     -- only allows a receipt photo
  rider_name text not null check (length(rider_name) between 1 and 80),
  rider_phone text not null check (rider_phone ~ '^03[0-9]{9}$'),
  created_at timestamptz not null default now()
);
alter table rider_links enable row level security;
create policy admin_rider_links on rider_links for select using (is_admin());
revoke all on rider_links from anon, authenticated;
grant select on rider_links to authenticated;

-- A new rider gets a new link, and the old one stops working. The same rider keeps the link.
create function make_rider_link(p_order_id uuid, p_name text, p_phone text) returns text
language plpgsql security definer set search_path = public as $$
declare o orders%rowtype; v_phone text := normalize_phone(p_phone); v text;
begin
  if not is_admin() then raise exception 'NOT_ALLOWED'; end if;
  select * into o from orders where id = p_order_id;
  if not found or o.status not in ('confirmed', 'out_for_delivery') then raise exception 'NOT_CONFIRMED'; end if;
  if o.advance_required and o.advance_paid_at is null then raise exception 'ADVANCE_NOT_PAID'; end if;
  if coalesce(btrim(p_name), '') = '' or v_phone !~ '^03[0-9]{9}$' then raise exception 'MISSING_DETAILS'; end if;
  select token into v from rider_links where order_id = p_order_id and rider_phone = v_phone;
  if found then return v; end if;
  delete from rider_links where order_id = p_order_id;
  insert into rider_links (order_id, rider_name, rider_phone) values (p_order_id, btrim(p_name), v_phone)
  returning token into v;
  return v;
end $$;

create function rider_job(p_token text) returns json
language plpgsql stable security definer set search_path = public as $$
declare l rider_links%rowtype; o orders%rowtype; s settings%rowtype;
begin
  select * into l from rider_links where token = p_token;
  if not found then return json_build_object('state', 'invalid'); end if;
  select * into o from orders where id = l.order_id;
  -- After the delivery the link shows nothing about the customer
  if o.status = 'delivered' then return json_build_object('state', 'done', 'order_number', o.order_number); end if;
  if o.status not in ('confirmed', 'out_for_delivery') then
    return json_build_object('state', 'cancelled', 'order_number', o.order_number);
  end if;
  select * into s from settings where id = 1;
  return json_build_object('state', 'active', 'order_number', o.order_number, 'kind', o.kind, 'status', o.status,
    'rider_name', l.rider_name, 'upload_key', l.upload_key, 'office_phone', s.contact_number,
    'your_pay', (select rider_cost from order_admin where order_id = o.id),
    'stores', (select json_agg(json_build_object('id', t.id, 'name', t.name, 'phone', r.phone,
        'lat', coalesce(t.lat, r.lat), 'lng', coalesce(t.lng, r.lng), 'picked', t.picked_at is not null, 'subtotal', t.subtotal,
        'items', (select json_agg(json_build_object('name', i.name, 'unit', i.unit_label, 'quantity', i.quantity) order by i.name)
                  from order_items i where i.order_store_id = t.id)) order by t.position)
      from order_stores t left join restaurants r on r.id = t.restaurant_id
      where t.order_id = o.id and t.status = 'active'),
    'pickup', case when o.kind <> 'shop' then json_build_object('name', o.pickup_name, 'phone', o.pickup_phone,
        'address', o.pickup_address, 'lat', o.pickup_lat, 'lng', o.pickup_lng, 'picked', o.picked_at is not null) end,
    'what', o.what, 'goods_limit', o.goods_limit, 'goods_actual', o.goods_actual,
    'payer', o.parcel_payer, 'note', o.note,
    'drop', json_build_object('name', coalesce(o.receiver_name, o.customer_name), 'phone', coalesce(o.receiver_phone, o.customer_phone),
        'address', o.address, 'landmark', o.landmark, 'area', o.area_name, 'lat', o.lat, 'lng', o.lng),
    'collect', greatest(o.total - o.advance_amount, 0), 'give_back', greatest(o.advance_amount - o.total, 0));
end $$;

-- Steps: picked, not_picked (shop p_store_id, or a parcel), bought (p_amount, p_receipt), delivered.
-- Tapping twice, or again after bad internet, changes nothing.
create function rider_step(p_token text, p_step text, p_store_id uuid default null,
  p_amount numeric default null, p_receipt text default null) returns json
language plpgsql security definer set search_path = public as $$
declare o orders%rowtype; v_left int;
begin
  select x.* into o from orders x join rider_links l on l.order_id = x.id where l.token = p_token for update of x;
  if not found then raise exception 'LINK_INVALID'; end if;
  if o.status = 'delivered' and p_step = 'delivered' then return rider_job(p_token); end if;
  if o.status not in ('confirmed', 'out_for_delivery') then raise exception 'LINK_CLOSED'; end if;

  if p_step in ('picked', 'not_picked') and o.kind <> 'errand' then
    if o.kind = 'shop' then
      update order_stores set picked_at = case when p_step = 'picked' then coalesce(picked_at, now()) end
      where id = p_store_id and order_id = o.id and status = 'active';
      if not found then raise exception 'NOT_FOUND'; end if;
      select count(*) into v_left from order_stores where order_id = o.id and status = 'active' and picked_at is null;
    else
      v_left := case when p_step = 'picked' then 0 else 1 end;
    end if;
    update orders set updated_at = now(),
      picked_at = case when v_left = 0 then coalesce(picked_at, now()) end,
      status = case when v_left = 0 then 'out_for_delivery' else 'confirmed' end
    where id = o.id;
  elsif p_step = 'bought' and o.kind = 'errand' then
    if p_receipt is not null and p_receipt !~ '^https://[^/]+/storage/v1/object/public/receipts/' then
      raise exception 'BAD_RECEIPT';
    end if;
    perform set_goods_private(o.id, p_amount, p_receipt);
  elsif p_step = 'delivered' then
    if o.status <> 'out_for_delivery' then raise exception 'PICK_UP_FIRST'; end if;
    if o.kind = 'errand' and o.goods_actual is null then raise exception 'PICK_UP_FIRST'; end if;
    update orders set status = 'delivered' where id = o.id;
  else
    raise exception 'BAD_STEP';
  end if;
  return rider_job(p_token);
end $$;

-- Receipt photos: the rider may add up to 5 while the errand is running
create function can_upload_receipt(p_path text) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from rider_links l join orders o on o.id = l.order_id
    where l.upload_key::text = split_part(p_path, '/', 1) and o.kind = 'errand'
      and o.status in ('confirmed', 'out_for_delivery')
      and (select count(*) from storage.objects f where f.bucket_id = 'receipts'
           and split_part(f.name, '/', 1) = l.upload_key::text) < 5)
$$;
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('receipts', 'receipts', true, 2097152, array['image/jpeg', 'image/png', 'image/webp']);
create policy rider_receipts on storage.objects for insert to anon, authenticated
  with check (bucket_id = 'receipts' and public.can_upload_receipt(name));
create policy admin_receipts on storage.objects for all to authenticated
  using (bucket_id = 'receipts' and public.is_admin()) with check (bucket_id = 'receipts' and public.is_admin());

-- ---------- 10. Tracking page: shops, parcel, errand ----------
create or replace function track_order(p_token text) returns json
language sql stable security definer set search_path = public as $$
  select json_build_object(
    'order_number', o.order_number, 'status', o.status, 'kind', o.kind,
    'restaurant_name', o.restaurant_name, 'eta_minutes', o.eta_minutes,
    'subtotal', o.subtotal, 'delivery_fee', o.delivery_fee, 'total', o.total,
    'created_at', o.created_at, 'confirmed_at', o.confirmed_at, 'out_at', o.out_at,
    'delivered_at', o.delivered_at, 'cancelled_at', o.cancelled_at, 'picked_at', o.picked_at,
    'what', o.what, 'goods_limit', o.goods_limit, 'goods_actual', o.goods_actual, 'receipt_url', o.receipt_url,
    'advance_required', o.advance_required, 'advance_amount', o.advance_amount, 'advance_paid', o.advance_paid_at is not null,
    'stores', (select json_agg(json_build_object('id', t.id, 'name', t.name, 'status', t.status,
                 'cancel_reason', t.cancel_reason, 'picked', t.picked_at is not null) order by t.position)
               from order_stores t where t.order_id = o.id),
    'items', (select json_agg(json_build_object('name', i.name, 'price', i.price,
                'quantity', i.quantity, 'store_id', i.order_store_id) order by i.name)
              from order_items i where i.order_id = o.id)
  )
  from orders o where o.tracking_token = p_token
$$;

-- ---------- 11. CSV: many items at once ----------
-- p_apply false: only checks. True: adds the good rows as drafts, changes prices, skips wrong rows.
create function import_items(p_shop_id uuid, p_rows jsonb, p_apply boolean default false) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v record; out_rows jsonb := '[]'; v_seen text[] := '{}'; v_key text;
  v_cat text; v_name text; v_price numeric; v_old numeric; v_raw text; v_err text; v_action text;
  v_cat_id uuid; v_item menu_items%rowtype; v_same int; v_new_ids uuid[] := '{}'; v_id uuid;
begin
  if not is_admin() then raise exception 'NOT_ALLOWED'; end if;
  if not exists (select 1 from restaurants where id = p_shop_id) then raise exception 'NOT_FOUND'; end if;
  if jsonb_typeof(p_rows) is distinct from 'array' or jsonb_array_length(p_rows) = 0 then raise exception 'EMPTY_FILE'; end if;
  if jsonb_array_length(p_rows) > 1000 then raise exception 'TOO_MANY_ROWS'; end if;

  for v in select e, ord from jsonb_array_elements(p_rows) with ordinality x(e, ord) order by ord loop
    v_err := null; v_action := null; v_price := null; v_old := null; v_cat_id := null; v_same := 0; v_item := null;
    v_cat := regexp_replace(btrim(coalesce(v.e ->> 'category', '')), '\s+', ' ', 'g');
    v_name := regexp_replace(btrim(coalesce(v.e ->> 'name', '')), '\s+', ' ', 'g');
    -- "Rs 1,200", "1,200/-" and "1200.00" are all 1200
    v_raw := regexp_replace(lower(coalesce(v.e ->> 'price', '')), '(rs\.?|pkr|/-|,|\s)', '', 'g');
    if v_name = '' then v_err := 'NAME_MISSING';
    elsif length(v_name) > 80 then v_err := 'NAME_TOO_LONG';
    elsif v_cat = '' then v_err := 'CATEGORY_MISSING';
    elsif length(v_cat) > 60 then v_err := 'CATEGORY_TOO_LONG';
    elsif v_raw = '' then v_err := 'PRICE_MISSING';
    elsif v_raw !~ '^[0-9]{1,7}(\.[0-9]{1,2})?$' or v_raw::numeric <= 0 then v_err := 'PRICE_WRONG';
    elsif length(coalesce(v.e ->> 'description', '')) > 300 then v_err := 'DESCRIPTION_TOO_LONG';
    elsif length(coalesce(v.e ->> 'unit', '')) > 30 then v_err := 'UNIT_TOO_LONG';
    end if;
    v_key := lower(v_cat) || chr(31) || lower(v_name);
    if v_err is null and v_key = any(v_seen) then v_err := 'TWICE_IN_FILE'; end if;
    if v_err is null then
      v_seen := v_seen || v_key;
      v_price := v_raw::numeric;
      select count(*) into v_same from menu_items m join categories c on c.id = m.category_id
        where c.restaurant_id = p_shop_id and lower(btrim(c.name)) = lower(v_cat) and lower(btrim(m.name)) = lower(v_name);
      if v_same > 1 then v_err := 'TWICE_IN_SHOP';
      elsif v_same = 1 then
        select m.* into v_item from menu_items m join categories c on c.id = m.category_id
          where c.restaurant_id = p_shop_id and lower(btrim(c.name)) = lower(v_cat) and lower(btrim(m.name)) = lower(v_name);
        v_old := v_item.price;
        v_action := case when v_item.price = v_price then 'same' else 'price' end;
      else v_action := 'new';
      end if;
    end if;

    if p_apply and v_err is null and v_action = 'price' then
      update menu_items set price = v_price where id = v_item.id;         -- nothing else changes
    elsif p_apply and v_err is null and v_action = 'new' then
      select id into v_cat_id from categories where restaurant_id = p_shop_id and lower(btrim(name)) = lower(v_cat)
        order by sort_order, id limit 1;
      if v_cat_id is null then
        insert into categories (restaurant_id, name, sort_order)
        values (p_shop_id, v_cat, (select coalesce(max(sort_order), 0) + 1 from categories where restaurant_id = p_shop_id))
        returning id into v_cat_id;
      end if;
      insert into menu_items (category_id, name, description, price, unit_label, is_draft, sort_order)
      values (v_cat_id, v_name, nullif(btrim(v.e ->> 'description'), ''), v_price, nullif(btrim(v.e ->> 'unit'), ''), true,
        (select coalesce(max(sort_order), 0) + 1 from menu_items where category_id = v_cat_id))
      returning id into v_id;
      v_new_ids := v_new_ids || v_id;
    end if;
    out_rows := out_rows || jsonb_build_object('row', v.ord, 'category', v_cat, 'name', v_name, 'price', v_price,
      'old_price', v_old, 'action', coalesce(v_action, 'error'), 'error', v_err);
  end loop;
  return jsonb_build_object('rows', out_rows, 'new_ids', to_jsonb(v_new_ids),
    'new', (select count(*) from jsonb_array_elements(out_rows) r where r ->> 'action' = 'new'),
    'price', (select count(*) from jsonb_array_elements(out_rows) r where r ->> 'action' = 'price'),
    'same', (select count(*) from jsonb_array_elements(out_rows) r where r ->> 'action' = 'same'),
    'errors', (select count(*) from jsonb_array_elements(out_rows) r where r ->> 'action' = 'error'));
end $$;

create function publish_items(p_ids uuid[]) returns int
language plpgsql security definer set search_path = public as $$
declare n int;
begin
  if not is_admin() then raise exception 'NOT_ALLOWED'; end if;
  update menu_items set is_draft = false where id = any(p_ids) and is_draft;
  get diagnostics n = row_count;
  return n;
end $$;

-- ---------- 12. Call and WhatsApp taps, one number per day and screen ----------
create table call_taps (
  day date not null,
  screen text not null,
  way text not null check (way in ('call', 'whatsapp')),
  taps int not null default 0,
  primary key (day, screen, way)
);
alter table call_taps enable row level security;
create policy admin_call_taps on call_taps for select using (is_admin());
revoke all on call_taps from anon, authenticated;
grant select on call_taps to authenticated;

create function log_call_tap(p_screen text, p_way text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if p_way not in ('call', 'whatsapp') or p_screen not in
    ('home', 'items', 'shop', 'order', 'rider', 'orders', 'tracking', 'error', 'other') then return; end if;
  insert into call_taps (day, screen, way, taps) values ((now() at time zone 'Asia/Karachi')::date, p_screen, p_way, 1)
  on conflict (day, screen, way) do update set taps = call_taps.taps + 1;
end $$;

-- ---------- 13. Reports ----------
create or replace view daily_report with (security_invoker = true) as
select (o.created_at at time zone 'Asia/Karachi')::date as day,
  count(*) as orders,
  count(*) filter (where o.status = 'delivered') as delivered,
  count(*) filter (where o.status = 'cancelled') as cancelled,
  coalesce(sum(o.total) filter (where o.status = 'delivered'), 0) as sales,
  coalesce(sum(o.total - x.cost_paid - x.rider_cost) filter (where o.status = 'delivered' and o.kind <> 'parcel'), 0)
    + coalesce(sum(o.total - x.rider_cost) filter (where o.status = 'delivered' and o.kind = 'parcel'), 0)
    - coalesce(sum(x.loss), 0) as profit,
  count(*) filter (where o.status = 'delivered'
    and ((x.cost_paid is null and o.kind <> 'parcel') or x.rider_cost is null)) as missing_costs,
  coalesce(sum(x.loss), 0) as losses
from orders o left join order_admin x on x.order_id = o.id
group by 1;

create or replace view item_sales with (security_invoker = true) as
select (o.created_at at time zone 'Asia/Karachi')::date as day,
  coalesce(t.name, o.restaurant_name) as restaurant_name, i.name as item_name,
  sum(i.quantity) as quantity, sum(i.quantity * i.price) as sales
from orders o join order_items i on i.order_id = o.id
left join order_stores t on t.id = i.order_store_id
where o.status = 'delivered' and coalesce(t.status, 'active') = 'active' group by 1, 2, 3;

create view kind_report with (security_invoker = true) as
select (created_at at time zone 'Asia/Karachi')::date as day, kind, source,
  count(*) as orders, count(*) filter (where status = 'delivered') as delivered,
  coalesce(sum(total) filter (where status = 'delivered'), 0) as sales
from orders group by 1, 2, 3;
revoke all on kind_report from anon, authenticated;
grant select on kind_report to authenticated;

-- ---------- 14. Who may call what ----------
revoke execute on function shop_quote_full(uuid[], double precision, double precision),
  point_quote_full(text, double precision, double precision, double precision, double precision),
  set_goods_private(uuid, numeric, text) from public, anon, authenticated;
revoke execute on function create_order(jsonb), cancel_order_store(uuid, text), set_goods_cost(uuid, numeric),
  set_advance_paid(uuid, numeric), set_goods_limit(uuid, numeric), make_rider_link(uuid, text, text),
  import_items(uuid, jsonb, boolean), publish_items(uuid[]) from public, anon;
grant execute on function create_order(jsonb), cancel_order_store(uuid, text), set_goods_cost(uuid, numeric),
  set_advance_paid(uuid, numeric), set_goods_limit(uuid, numeric), make_rider_link(uuid, text, text),
  import_items(uuid, jsonb, boolean), publish_items(uuid[]) to authenticated;
grant execute on function round_fee(numeric), location_check(double precision, double precision),
  shop_quote(uuid[], double precision, double precision),
  point_quote(text, double precision, double precision, double precision, double precision),
  nearby_shops(double precision, double precision),
  find_items(text, double precision, double precision, uuid, text, int, int),
  rider_job(text), rider_step(text, text, uuid, numeric, text), can_upload_receipt(text),
  log_call_tap(text, text) to anon, authenticated;

create function preview_rates(p jsonb) returns jsonb
language sql immutable set search_path = public as $$
  -- The admin's example while typing: the same formula as the real quote
  select jsonb_build_object('fee', f, 'rider', r, 'left', f - r) from (select
    round_fee((p ->> 'base')::numeric + (p ->> 'per_km')::numeric * (p ->> 'trip_km')::numeric + coalesce((p ->> 'service')::numeric, 0)) as f,
    round_fee((p ->> 'rider_order')::numeric + (p ->> 'rider_km')::numeric
      * ((p ->> 'office_km')::numeric + (p ->> 'trip_km')::numeric)) as r) x
$$;
grant execute on function preview_rates(jsonb) to authenticated;
```

**Part 2**, `supabase/migrations/20270101000001_v2_0_after_upload.sql`. Don't run it with part 1. Run it only when the owner writes that the v2.0.0 zip is live.

```sql
-- FattaFat v2.0.0, part 2. Run right after the v2.0.0 zip is live. The v1.5 site can't place orders after it.
select backfill_order_stores();
drop function place_order(uuid,uuid,text,text,text,text,text,double precision,double precision,text,jsonb,numeric,text,text);
drop function delivery_quote(double precision, double precision);
```

Notes:
- If the storage policies can't be made by the migration role, make them in the dashboard and say exactly what to click.
- Part 1 was tested on PostgreSQL with all earlier migrations. Don't rewrite it. If something fails on the live project, fix that one thing and report it.

## Checks

Use a test database and names starting with "Autotest". Run every line at 390 and 1366 px, unless it says otherwise.

- [ ] Hero: timing, swipe, dots, arrow keys, Pause, hover, focus, hidden tab, reduced motion, one service off, both off, closed, no rider. The page never jumps, and the first screen and the app match pixel for pixel
- [ ] Home with 0, 1 and 40 shops, 0, 1 and 2,000 items, no deals, no photos, very long names, prices of Rs 1 and Rs 100,000
- [ ] No location, near, outside one shop's radius, outside the city: shops, items, search, item link, shop link and order agree
- [ ] Search: fast typing, slow internet, two words, no result, Urdu text
- [ ] Item sheet: Back, refresh, shared link, deleted item, closed shop, Order now with an empty and a full cart
- [ ] Order as a new customer and as a returning one. Count the taps for the returning one: Add, View order, Place order
- [ ] Each refusal of `create_order` shows its own sentence, and nothing typed is lost
- [ ] Double tap on Place order, and lost internet at that moment: one order
- [ ] The fee on the shop card, in the item sheet, on Your order and in the saved order is the same
- [ ] Two shops: fee, third shop, shops too far apart, one closes while ordering, one cancelled before and after pickup, Order again, a cart from v1.5
- [ ] Parcel paid by the sender and by the receiver, from order to delivered
- [ ] Errand without and with payment first, over the limit, higher limit, receipt fails, money to give back, customer doesn't take it, flagged number
- [ ] Rider link: two shops, undo, double taps, no internet, new rider, after delivery, cancelled, wrong link, no pin
- [ ] Rates: change one with a customer page open; the new fee shows without a refresh, old orders don't change; empty, negative and very large numbers are refused
- [ ] Shop pin and radius, a shop without either, a shop outside the city circle
- [ ] CSV: the sample itself, Excel files with commas and semicolons, "Rs 1,200", Urdu, quotes, a line break in a cell, missing heading, wrong rows, 1,000 rows, the same file twice, publish
- [ ] Phone order: known and new number, store closed, no pin, two shops, no sound; the caller finds it with Find my order
- [ ] Call: strip, floating button, text links, number changed in Settings, taps counted; the button covers nothing on any page at 360 px
- [ ] Map: GPS allowed, refused and slow; keyboard open at 740 px height; map doesn't load
- [ ] Reports: totals match a hand count of the test orders, and old numbers are unchanged
- [ ] Customer, admin and rider open together: each change shows on the others without a refresh
- [ ] Keyboard only, screen reader names, 200% text size
- [ ] All earlier test suites, order alerts included. Explain any test that changed because this file changed the behaviour
- [ ] After part 1 the published v1.5.0 zip still places an order on the test database, and after part 2 v2.0.0 does
