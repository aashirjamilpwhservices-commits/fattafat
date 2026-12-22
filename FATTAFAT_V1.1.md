# FattaFat update: v1.1.0

This file adds to `FATTAFAT_BUILD.md`. The picture `FattaFat home design.png` comes with it and shows the approved Home design. Where the two differ, this file wins. All existing design rules still apply, on every new and old screen: Google's latest Material 3 Expressive design system, Google Sans Flex, and only Google's official Material Symbols Rounded icons (the WhatsApp logo is the single exception). Also tokens only, shared components, Material Symbols Rounded, the same spacing and type styles, four states per screen, and responsive from 320 to 1920 px.

**What changes**

1. Hostinger loading fix
2. Free OpenStreetMap location and a delivery radius the admin controls
3. Optional customer accounts, so orders can be seen on any device
4. Everything updates in real time on both sides, with no reload
5. Sound for the customer when the status changes
6. Customer confirms delivery
7. Reviews from both sides
8. New Home design, footer and a UI clean-up of every customer and admin screen
9. Shop types, so grocery, crockery, garments and more can be added later
10. Full self-testing before release

**The standard:** a first-time visitor should say "wah". Ordering stays fast, with no login in the way. The owner should find no obvious bug or untidy screen, so test and fix everything yourself first.

**How to work**

1. Read this file, then check the current code before changing it.
2. Before the migration, confirm the live database matches `20261222000000_init.sql`. Don't delete any data, including sample data and test orders. The owner is still testing.
3. Build in the order of section 11. Commit and push to `main` after each part.
4. Never ask for or print a password, client secret or `service_role` key.
5. If something can't work as written, say so and suggest the closest option.

## 1. Hostinger loading fix

**What happened:** on Hostinger the live app stayed on the loading screen forever, although it ran locally. Hostinger served `canvaskit.wasm` as `text/plain`, and Chrome refused it: "Incorrect response MIME type. Expected 'application/wasm'". The owner added the lines below to `.htaccess` on the server and the app now opens. Make it permanent so the next zip doesn't bring the problem back.

- Put this at the top of `web/.htaccess`, and update the block in `FATTAFAT_BUILD.md` section 10:

```apache
AddType application/wasm .wasm
<FilesMatch "\.wasm$">
  ForceType application/wasm
</FilesMatch>
```

- **Old visitors can still be stuck.** Checked on the live site: the server now sends the right type, but a browser that opened the site before the fix keeps the wrong type in its cache, because the file itself didn't change. Give the file a new address in each release: rename `build/web/canvaskit` to `canvaskit-<version>` in the release workflow, set `canvasKitBaseUrl` to match, and check the built app opens.
- The release workflow must fail if the built `.htaccess` doesn't contain `application/wasm`.
- If the app fails to start, or isn't ready after 30 seconds, the loading screen shows "FattaFat is taking too long to open" with a **Try again** button.

## 2. Map location and delivery radius

Use **OpenStreetMap** with the `flutter_map` package. **No Google Maps API, no Mapbox, no paid service, no API key, and nothing that asks for a card, now or later.** If something seems to need a paid service, stop and ask.

### Rules for the free services

- Map tiles: `https://tile.openstreetmap.org/{z}/{x}/{y}.png`. Address lookup: Nominatim (`https://nominatim.openstreetmap.org/reverse` and `/search`). Keep both addresses in one config file, so the provider can be changed later.
- Always show "© OpenStreetMap contributors" on every map, linked to `https://www.openstreetmap.org/copyright`.
- Nominatim allows at most **1 request per second**, and no search-as-you-type. Look up an address only after the pin has been still for 1 second. Search only when the user taps Search. Remember results for the session.
- Don't preload or bulk download tiles.
- These services give no uptime guarantee. If the map or address lookup fails, the customer must still be able to order using "Use my current location" and a typed address.
- Load the map code only when a map is needed, so Home doesn't get slower.

### Customer: choosing a location

The old Area dropdown with its dummy areas is **removed**. A map pin is now required.

- **Location bar** inside the Home hero (section 8): a `location_on` symbol, "Deliver to: Main Bazaar" or "Set your location", and Change. Show whether we deliver there and the fee.
- It opens a **location picker**: a full-screen page on phones, a dialog on larger screens. It has:
  - a map with a fixed center pin; the customer moves the map under it
  - a **Use my current location** button; ask for permission only after the tap
  - a search field with a Search button, limited to Pakistan and the area around the hub
  - the delivery circle drawn lightly on the map
  - the found address, the distance and the fee, or the reason we can't deliver
  - **Confirm location**, off when we can't deliver there
- If permission is refused, explain that they can move the map instead. Never block them.
- **Checkout** shows a small map preview with Change, then the full address (house, street), which stays required because map data for Talagang has few house details. Fill in what the lookup found, and never overwrite what the customer typed.
- Get the fee and distance from `delivery_quote(lat, lng)`. Never calculate them in the app. Show "From Rs 100" (lowest band) until a location is set.
- Save the location in the browser, and in the account if signed in.

New `place_order` codes. `AREA_NOT_SERVED` is no longer used.

| Code | Message |
|---|---|
| `LOCATION_REQUIRED` | Please set your location on the map. |
| `OUT_OF_RANGE` | Sorry, we deliver within {radius} km today. You are {distance} km away. |
| `RIDER_UNAVAILABLE` | Show `rider_off_message` from settings. |

`place_order` now takes `p_area_name` (the neighbourhood from the lookup, or empty) in place of `p_area_id`. `p_lat` and `p_lng` are required.

### Admin: Delivery area

Replace the "Areas & fees" screen with **Delivery area** (route `/admin/delivery`; redirect the old route).

- **Rider available** switch at the top, with the message customers see when it's off. Show this switch on the Dashboard too. When it's off, nobody can order, but the menu can still be browsed.
- **Radius today:** quick chips for 1, 2, 3, 5 and 10 km, plus a field for any value up to 50. The circle on the map changes immediately, before saving.
- **Hub:** a draggable pin for where the radius starts. The default is Talagang center. Ask the owner to place it correctly.
- **Fees by distance:** rows such as "Up to 2 km: Rs 100" and "Up to 5 km: Rs 150". Add, edit and delete, and keep at least one row. Explain: "Beyond the last row, the last fee applies."
- Distance is a straight line from the hub, so the road distance will be longer. Say this on the screen.
- Order detail shows distance, a small map, and **Open in Google Maps** for the rider. This is a normal link, not an API.

**Not included:** live tracking of the rider on the map. It would need a rider app that sends its location. The customer sees status steps, not a moving rider.

Leave the old `areas` table in the database because past orders refer to it, but stop using it in the app.

## 3. Customer accounts (optional)

Guest ordering stays exactly as it is. **Never** show a login when the site opens or while browsing. An account is always a choice.

### What the visitor sees in the top bar

| Visitor | Top bar | It opens |
|---|---|---|
| New: no order on this browser, not signed in | **Nothing about accounts.** No Sign in, no My account | |
| Has ordered on this browser as a guest | **My account** (`account_circle`) | Their orders on this browser, plus "Create an account to track on any device" |
| Signed in | **My account** | Profile and all orders from every device |

A customer with an account who opens the site on a new phone looks like a new visitor, so they need a way in that isn't in the top bar:

- **My orders**, when empty: "Ordered on another device? Sign in"
- **Checkout:** "Already have an account? Sign in"
- **Footer:** Sign in

My account sits in the top bar on every screen size. The phone's bottom bar keeps Home, Cart and My orders. Route `/account`.

### The choice at checkout

After the delivery details and before the bill, ask **How do you want to order?** with two Material 3 choice chips, as shown in the design picture:

| Chip | Line under it | Extra fields |
|---|---|---|
| **Guest** (already selected) | "You can track this order only on this browser." | None |
| **Create account** | "Track your orders on any phone or computer." | Email, password, confirm password |

- Guest is selected first, so a fast order needs no extra tap.
- Ask only for those three account fields. Name, phone, address and location come from the same checkout form, so never ask twice.
- Password: at least 8 characters, with a show/hide button and correct autofill hints. Check both passwords match before Place order.
- Switching chips never clears anything the customer typed.
- If the customer is signed in, hide this section and show "Ordering as ali@example.com".
- "Already have an account? Sign in" opens a dialog, then returns to the same checkout with the cart and form unchanged.

**The order always comes first.** On Place order: place the order, then create the account, then move the order into it (below). If the account step fails, the order still stands. Order confirmed then says what happened and offers the fix, such as "This email already has an account. Sign in to add this order." Never lose or delay an order because of an account or a confirmation email.

- A guest can create an account later from Order confirmed or My account, with the same three fields.
- **Continue with Google** appears on the sign-in and create-account forms outside checkout, only when the Google provider is on. Check the project's public `/auth/v1/settings`.
- **Signed in:** name, phone, saved address and location (all editable), all orders with live status, Order again, change password, Sign out. Checkout fills in from this profile.
- **Order again** puts the same available items in the cart at today's prices, and says which items are no longer available.
- Phone OTP is not included, because SMS costs money.

### Keeping guest orders

When a guest signs up or signs in, **all** their earlier orders on that browser move into the account, whether they do it at checkout or days later. The orders keep their number, status and history, and stay live:

1. While still a guest, call `create_guest_claim()` and keep the code in browser storage. It must survive the Google redirect or email confirmation.
2. After sign-in, call `claim_guest_orders(code)` once, then delete the code.
3. Show "2 orders added to your account".

Do **not** link orders by matching phone numbers. Phones aren't verified, so anyone could read another person's address by typing their number.

### Details

- Facebook's in-app browser blocks Google sign-in. Detect it (`FBAN`, `FBAV`, `Instagram` in the user agent), hide the Google button, and show "To use Google, open this page in Chrome". Email sign-in must still work there.
- After sign-out, clear the profile, saved address and order list from the screen and browser. The next order creates a new guest.
- Customers can never open `/admin`. If an admin signs in through My account, show a link to the admin panel.
- Show the same message whether an email exists or not, on sign-in and on password reset.
- Add a short `/privacy` page: what we save (name, phone, address, location, orders), why, that map lookups go to OpenStreetMap, and how to contact us to delete an account.

## 4. Real time on both sides

Everything one side does shows on the other side by itself. Nobody ever needs to refresh. Target: **under 2 seconds** on a normal connection.

| Change | Who sees it | Source |
|---|---|---|
| New order | Admin Orders, Dashboard, Customers, Reports | Realtime on `orders` |
| Status change by admin | Customer: tracking, My orders, My account | Realtime on `orders` |
| Delivery confirmed by customer | Admin Orders, order detail, Dashboard | Realtime on `orders` |
| New review | Admin Reviews, order detail, Dashboard | Realtime on `order_reviews` |
| Store open or closed, rider, radius, fees, shop types, shops, menu, prices, availability | Every open customer page and other admin devices | Realtime on `live_version` |
| Public tracking link | Anyone with the link | Refetch every 5 seconds while visible |

- `live_version` is one row that changes whenever any shop, menu, price or setting changes. Listen to that single row and refetch what the current page shows, after a 300 ms pause so a burst of edits causes one refetch.
- If something in the cart changes price or sells out, show it at once and update the total.
- Build one shared live service and use it everywhere. Don't write separate logic for each screen.
- **Backup:** Realtime can drop on mobile networks. Also refetch every 20 seconds while visible, on reconnect, and when the tab becomes visible again.
- The free Supabase plan limits simultaneous connections. Use one connection per browser, and close it when the tab has been hidden for 2 minutes, except for the admin during a shift and a customer with an active order.
- Update only what changed. No full-page loader, no scroll jump, and never clear a form someone is typing in. If another admin edits the same record, say so before saving over it.
- If the connection drops, show a small "Reconnecting" note and catch up afterwards.

## 5. Sound for the customer

- When the admin changes a status, the customer hears the **same tone** as the admin alarm, played **once** (about 2 seconds). Also show a banner such as "Your order is out for delivery" and vibrate where supported.
- It works on every customer page while the app is open, not only on tracking.
- Play once per status change, even if Realtime and refetch both report it. No sound for old changes when the page first loads.
- Browsers block sound until the person taps the page. Unlock audio on **Place order**. After a reload, show "Tap to turn on order sounds" until any tap unlocks it.
- Add a sound on/off button on the tracking page and remember the choice.
- The **admin** hears the tone once, not repeating, when a customer confirms delivery or leaves a review. The repeating alarm stays only for new orders.
- **Limit, tell the owner plainly:** a website can't play sound when the tab is closed or the phone is locked. Phones may also pause it in the background. The status will be correct when the customer returns. Push notifications would be a separate future feature.

## 6. Customer confirms delivery

- When the order is **Out for delivery**, the customer sees a large **I received my order** button on their own tracking page. It asks "Did you receive your order and pay Rs 1,240?" with **Yes, received** and **Not yet**.
- It calls `confirm_received(order_id)`. The order becomes Delivered, and the admin sees it immediately with the tone and a "Confirmed by customer" label.
- If the admin already marked it Delivered, the customer can still confirm.
- The admin can still mark Delivered without the customer. Many customers won't tap the button.
- The admin still counts cash with the rider. The customer's tap isn't proof of payment. If it's wrong, the admin uses "Go back one step".
- The public tracking link is view only and never shows this button.

## 7. Reviews

**Customer reviews FattaFat**

- After Delivered, show "How was our service?" with 1 to 5 stars and an optional comment (500 characters). It appears right after they confirm, and stays on that order in tracking, My orders and My account until they send it or dismiss it.
- Calls `submit_review(order_id, rating, comment)`. One review per order, and it can't be edited. Codes: `CANNOT_REVIEW`, `ALREADY_REVIEWED`, `BAD_RATING`.
- Reviews are visible only to the admin and that customer. Don't show them publicly in this version.

**Admin reviews the customer**

- On a delivered or cancelled order: 1 to 5 stars and a private note, for example "paid on time" or "phone was off". Save to `customer_rating` and `customer_review` in `order_admin`.
- This is **staff only** and must never appear on the customer side. Label it "Only staff can see this".
- When a customer orders again, show their past staff rating, number of orders and cancellations on the order detail, so the admin knows before calling.

**Admin screens**

- New **Reviews** screen: average, total, newest first, filter by stars, with a link to the order.
- Dashboard: average rating and number of reviews.
- Customers: add staff rating and cancelled orders.
- Reports CSV: add customer rating, comment, distance and "confirmed by customer".

Use the `star` symbol, filled and unfilled, always with the number beside it. Stars need labels for screen readers and must work with the keyboard.

## 8. Home, footer and UI clean-up

These problems were seen on the live v1.0.0 site at 375 and 1440 px:

- Shops without a photo are **large empty grey boxes** with a fork and knife. They fill most of Home and the top of the shop page, so the app looks unfinished.
- Home is only a thin green strip and a grid. Nothing says what FattaFat is or why to use it.
- At 1440 px a shop without a photo has a 350 px high grey block before the menu starts.
- WhatsApp uses a plain chat icon that nobody recognises as WhatsApp.
- There is no footer, and short pages such as My orders leave most of the screen empty.
- "Open" is the only strong sign on a card. The delivery fee is missing.

### Customer Home

Build it to match `FattaFat home design.png`. Use existing tokens and flat colors. **No gradients, no stock photos, no invented ratings, customer numbers or testimonials.**

Sections in order on larger screens:

1. **Top bar:** wordmark, Home, Cart, My orders, and My account only as section 3 says.
2. **Hero:** a `primary` panel with 24 corners.
   - Status pill: "Open now, until 10:00 PM", or the closed message with the next opening time
   - Headline: **Bhook lagi? FattaFat mangwao.** Text: "Talagang ke pasandeeda khane, garam garam, aap ke darwaze par."
   - Location bar with **Find food**. With no location it opens the picker. With one, it shows the area and fee and scrolls to the shops
   - Beside it, a mosaic of rounded tiles in accent, white, primaryPressed and primaryContainer with large filled Material Symbols: `lunch_dining`, `two_wheeler`, `local_pizza`, `bakery_dining`, `ramen_dining`, `outdoor_grill`. The tiles appear one after another once, in under 600 ms in total. Skip this with reduced motion
3. **How it works:** Pick your food, We call to confirm, Pay cash at your door.
4. **What do you need?** Shop type chips (section 9). Hide this section when only one type has shops.
5. **Search** for shops and items, by name, with results as you type from data already loaded.
6. **FattaFat picks:** a row of items the admin marked as featured, with photo, price, shop and Add. Hide it when there are none.
7. **Open near you**, then **Opening later** for closed shops.
8. **Footer.**

On phones the order is: hero, active order, types, search, picks, shops, how it works, footer. Shops must be reachable quickly, so the hero is at most 440 px high at 375 wide, and shop cards show a 120 px image area.

- **Active order card:** a customer with an order in progress sees it at the very top of Home, with live status and Track.
- **Returning customer:** greet by first name if signed in, and show "Order again" for the last delivered order.
- **Closed:** the page must still look good. Browsing stays open, and a clear line says when ordering starts.
- Add `hero` to the type scale: 48/56 on large screens, 32/40 on phones, weight 700. It is used only here.

### Shops and items without a photo

Never show an empty grey box again. Build one `ShopImage` component: a soft color block with the shop's first letter (display size, bold) at the bottom left, and a large faint symbol for its shop type at the bottom right.

- Choose the color from the shop's id, so it is always the same. Use these existing pairs: `#FDE7E3`/`#7A1A0D`, `#FFF1CF`/`#6B4A00`, `#E3F4E8`/`#1B6B3A`, `#E4EEF9`/`#1D4E89`.
- On the shop page the header without a photo is at most 160 px high, or 120 on phones.
- An item without a photo shows **no image box at all**. Its text uses the full width, with Add on the right.
- In admin, shops and items without a photo show a small "Add photo" hint, because real photos improve the page more than anything else.

### Footer

On every customer page except checkout, where it would distract. Background `text` (`#1F1B1A`), white headings, `#D9D1CE` links.

- Columns: wordmark with one line about FattaFat, **Order** (All shops, My orders, Cart), **Help** (How it works, Privacy, Sign in or My account), **Contact** (Call, WhatsApp, today's hours). Read the number and hours from settings.
- Bottom line: "© 2026 FattaFat, Talagang. Built by PWH Services." with the current year. PWH Services links to `https://pwhservices.tech`.
- Two columns on phones, with space for the bottom bar. On short pages it stays at the bottom of the window, not floating in the middle.
- Every link must work. Don't add social icons until the owner gives real links.

WhatsApp buttons: use the official WhatsApp glyph with the word "WhatsApp". This is the one allowed exception to the Material Symbols rule, because people know that logo.

### Admin Dashboard

It must answer "what needs me now?" in one look:

1. Greeting with date, and the store and rider switches side by side with clear On or Off states.
2. **Needs attention:** new orders waiting with a timer, orders missing costs, low ratings (1 or 2 stars). When there is nothing: "All clear".
3. Today's orders, sales, profit and average rating, each compared with yesterday in words, such as "3 more than yesterday". No arrow icons.
4. Orders per day for the last 7 days as a simple bar chart in `primary`.
5. **Live orders** grouped as New, Confirmed and Out for delivery. Columns from 840 px, a list on phones, with the next-step button on each card.
6. A setup checklist until it is complete: hub set, fees set, first shop, first item, photos added, store opened once.

### UI clean-up of every screen

Go through every customer and admin screen at 320, 375, 768, 1024, 1440 and 1920 px, in all four states, and fix what looks wrong. Check:

- [ ] Same page margins, title position and section spacing everywhere
- [ ] Edges line up. Nothing is cut off, overlapping, squeezed or stretched
- [ ] Short pages look intentional, not empty
- [ ] Buttons have one clear main action per screen, and matching sizes in a row
- [ ] Long names, large prices and empty data still look right
- [ ] Tap targets are at least 48 px, and the keyboard never hides a field
- [ ] Hover, focus, pressed, loading and disabled states exist and look alike

Take before and after screenshots of each screen. Look at them yourself and fix them again until you would be happy to show them to a customer.

## 9. Ready for more than food

FattaFat starts with restaurants and bakeries. Later it may add grocery, crockery, garments and other shops. Prepare for this now without showing anything unfinished.

- **Shop types** come from the `store_types` table. The admin gets a **Shop types** screen: name, icon, order, active switch. Turning a type off hides its shops.
- The icon is chosen from a fixed list built into the app, because icon fonts are trimmed at build time: `restaurant`, `bakery_dining`, `grocery`, `checkroom`, `flatware`, `local_pharmacy`, `devices`, `toys`, `menu_book`, `spa`, `storefront`.
- Each shop has one type, required in its form. The migration sorts the existing shops, so ask the owner to check them.
- Use neutral words in shared text and code comments: shop, item, category. Use "menu" only for food types and "products" for others. Keep the existing `restaurants` table and `/r/:id` links as they are. Renaming them now only adds risk.
- Items can have a **unit label** such as "1 kg" or "Set of 6", shown beside the price and saved with the order.
- Load long lists in pages and images only when visible, so a shop with 500 items still scrolls smoothly.
- The hero text and symbols must be easy to change in one place when other types launch.

**Not in this version:** sizes and colors for garments, stock counts, weight-based pricing, and orders from several shops at once. Each needs its own design. Today a size is a separate item.

## 10. Database migration

Save as `supabase/migrations/20261223000000_v1_1.sql` and run it once. It has been tested on top of the v1.0 database with 49 checks and keeps existing orders.

The old `place_order` is removed on purpose, so nobody can order around the radius check. **From the moment this runs until the new zip is on Hostinger, the live site can't take orders.** Run it, test, then release quickly, and tell the owner.

```sql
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

-- The old version is removed, so nobody can order around the radius check
drop function place_order(uuid,uuid,uuid,text,text,text,text,double precision,double precision,text,jsonb,numeric);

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
```

## 11. Order of work

| Part | Work | Done when |
|---|---|---|
| A | Hostinger fix, versioned canvaskit, loading timeout | The built zip contains the wasm lines, and a blocked wasm file shows Try again |
| B | Migration, map, radius, Delivery area and Shop types screens | Changing the radius in admin allows or refuses the same pin on the customer side |
| C | Live service, sounds | Both sides update without a reload, and each change sounds once |
| D | Confirm delivery, reviews | The full order cycle works from both sides |
| E | Home, footer, `ShopImage`, Dashboard, UI clean-up | Home matches the design picture, and every screen passes the section 8 list |
| F | Accounts, guest order transfer, privacy page | An order placed as a guest on a computer shows on a phone after signing in |
| G | Full testing, docs, release | Section 13 passes and v1.1.0 is on GitHub |

Parts A to E don't need anything from the owner. Give the owner the steps in section 12 at the start, so they can do them while you work.

## 12. What the owner must do for accounts

Give these to the owner step by step, with the exact values to paste.

1. **Website address:** confirm the final address. The current one is `https://fattafat.pwhservices.tech`. Add it as the GitHub variable `SITE_URL`.
2. **Supabase → Authentication → URL Configuration:** Site URL is the website address. Redirect URLs: `https://fattafat.pwhservices.tech/**` and `http://localhost:8000/**`.
3. **Google sign-in (free):** in Google Cloud Console, create an OAuth client of type Web application. Its redirect URI is the callback address shown in Supabase → Authentication → Sign In / Providers → Google. The owner pastes the client ID and secret directly into Supabase, never in chat. Publish the consent screen so it isn't limited to test users.
4. **Email sending:** Supabase's built-in email is only for testing and is very limited. For sign-up confirmation and password reset, the owner creates a mailbox, such as `noreply@pwhservices.tech`, and enters its SMTP details in Supabase → Authentication → Emails → SMTP Settings. Keep **Confirm email** on.

**Accounts must work even if the owner does only steps 1 and 2:**

- **Google not set up:** hide the Google button.
- **SMTP not set up:** turn **Confirm email** off, so email and password work at once, and keep Google off. "Forgot password" then says "Contact us on WhatsApp and we'll help". Warn the owner that nobody can reset a password alone until SMTP is set up.
- **SMTP set up:** turn Confirm email on and use the normal reset link.

## 13. Testing: do this yourself, fully

The owner wants to receive something that already works. Don't hand over a list of things to try. Test them.

**How**

- Write automated browser tests that run the **real built app** with two browsers at once, one customer and one admin, against a real Supabase database. Use a local Supabase if Docker is available. If not, use the live project with shops, accounts and orders whose names start with "Autotest", and delete only those afterwards.
- For admin tests, create a temporary admin user for the test and delete it at the end. Never ask for the owner's password.
- Cover the whole journey: set location, browse, add, checkout, order, alarm, every status, sound event, confirm, both reviews, costs, reports, account, second device, sign out.
- Test on slow mobile speed, with the internet dropping, with double taps, and with wrong input in every field.
- When something fails, fix the cause, then run **all** tests again.
- Save results in `docs/TEST_REPORT_v1.1.0.md`: each test, pass or fail, and screenshots of every screen on phone and desktop. Never mark something passed that you didn't run.

**Loading**

- [ ] The release zip's `.htaccess` has the wasm lines, and the workflow fails without them
- [ ] First-load size hasn't grown noticeably. Report before and after

**Map and radius**

- [ ] A pin inside the radius can order; one just outside can't, even by calling the database directly
- [ ] Rider off stops orders and shows the message
- [ ] The fee is the same in the picker, cart, checkout and order
- [ ] Ordering works with location permission refused, and with the map blocked
- [ ] OpenStreetMap credit is visible on every map

**Live updates and sound**

- [ ] With both screens open, every change in the section 4 table appears on the other side within 2 seconds, or 20 without Realtime
- [ ] A price, availability, radius or store change in admin shows on an open customer page without a reload
- [ ] Two admin devices stay in sync
- [ ] One sound per change, and none for old changes after a reload
- [ ] After the internet drops and returns, both sides catch up
- [ ] A half-filled form isn't cleared by an update

**Delivery and reviews**

- [ ] Only the order's own customer can confirm or review it
- [ ] A second review on the same order is refused
- [ ] The staff review never appears in any customer response. Check the network data, not only the screen

**Accounts**

- [ ] The site opens and an order can be placed with no login shown
- [ ] Guest order on a computer, sign in there, then sign in on a phone: the order is there
- [ ] One customer can't see another's orders or profile
- [ ] Sign-out clears personal details from the browser

- [ ] A brand-new visitor sees no Sign in or My account in the top bar. My account appears after their first order
- [ ] Guest is preselected at checkout, and an order needs no account
- [ ] Create account at checkout: the order appears in the account, and on a second device after signing in
- [ ] If the email is already used, or the email service is down, the order is still placed
- [ ] Two guest orders, then an account: both orders move into it and keep updating live

**Design**

- [ ] Home matches the design picture at 375 and 1440 px, open and closed
- [ ] No grey empty image boxes anywhere
- [ ] The footer is on every customer page except checkout, and all its links work
- [ ] The section 8 clean-up list passes for every customer and admin screen
- [ ] Adding a new shop type in admin makes it appear on Home without a new release

**Everything else**

- [ ] All v1.0.0 checks still pass, and new automated tests cover these features
- [ ] All new screens checked at 320, 768 and 1440 px

## 14. Release

- Update `FATTAFAT_BUILD.md` so it describes the app as it now is.
- Add a plain-language v1.1.0 entry to `CHANGELOG.md`.
- Set the version to `1.1.0` and push to `main`. Wait for the workflow, fix it if it fails, then confirm that `fattafat-web-v1.1.0.zip` is attached and opens.
- Give the owner the release link, the Hostinger steps, the test report, and a short honest list of what only a person can check: hearing the sound on real phones, the Facebook app, and delivery on the road. In the steps, say to delete old files **only inside the fattafat subdomain's own folder**, and to clear the Hostinger cache after uploading.
