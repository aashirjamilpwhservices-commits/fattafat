# FattaFat build file

This is the single source of truth for building FattaFat. It replaces the older "Garma Garam MVP spec". Where the two differ, follow this file. Never show the name "Garma Garam" anywhere.

**How to work**

1. Read this whole file before writing code.
2. Build in the phases of section 11, in order. At the end of each phase, run its "Done when" checks, commit, push, and report in a few lines what works and what doesn't.
3. Confirm with the owner that the connected Supabase project is new and empty before running any SQL. If it already has tables, stop and ask. Never drop or overwrite existing data.
4. Never ask for, print, or commit a password, the database password, or the `service_role` / secret key. The app uses only the project URL and the anon / publishable key.
5. Use the current stable Flutter and current stable package versions. Check a package's docs when unsure.
6. If something here can't be done as written, say so and propose the closest option. Don't silently skip it.

**Version 1.1.0: the app as it now is**

This file was written for v1.0.0. Version 1.1.0 changed the parts below; the detail is in `FATTAFAT_V1.1.md` and, for accounts, `FATTAFAT_ACCOUNT_SIMPLE.md`. Everything else in this file still describes the app.

- **Delivery by map, not areas.** The customer drops a pin on a free OpenStreetMap map (tiles and Nominatim address search, no key). Admin sets a hub, a radius for today, distance fee bands and a Rider available switch on **Delivery area** (`/admin/delivery`; the old `/admin/areas` redirects there). `place_order` checks the radius and the rider on the server; the old 12-argument `place_order` is removed by `20261223000009_v1_1_retire_old_order.sql`.
- **Shop types.** Restaurants belong to a type (Restaurants, Bakeries and any added in **Shop types**, `/admin/shop-types`). Home shows a chip per active type; a new type appears without a release.
- **Live on both sides.** Orders, reviews and every admin change (prices, availability, radius, store and shop switches, shop types) reach open pages through Realtime within about a second, with refetch on reconnect and when a tab returns. Admin plays one sound per change.
- **Delivery confirm and reviews.** When the order is out for delivery the customer can tap **I got my order**. After delivery the customer rates the order (1 to 5 stars and a comment) once; staff add a private review that customers never receive. Admin has a **Reviews** screen.
- **New Home and footer.** Home follows `docs/design/FattaFat home design.png`: red hero with the open or closed line, location bar and Find food, type chips, search for shops and items, FattaFat picks (featured items), active order, Order again. When FattaFat is closed every shop is listed under Opening later. A site footer with links, contact and hours is on every customer page except checkout. `/privacy` explains what is stored.
- **Dashboard.** `/admin` is a dashboard: store and rider switches, Needs attention, today's figures against yesterday, and orders for the last 7 days.
- **Simple accounts.** Customers never use a password. At checkout they choose **Guest** (preselected) or **With email**; the order is always placed first. Signing in on another device is an email and a 6-digit code. `/account` (My account) shows all orders for the browser or the email, details for the next order, and Sign out. Details are in section 2, Sign-in.

## 1. What we are building

FattaFat is a food ordering web app for Talagang city, Pakistan. It runs a 2-week market test: will people order through our own app and pay a delivery fee? We have no restaurant partnerships. Our rider buys the food at menu price, delivers it and collects cash.

| Result after 2 weeks | Decision |
|---|---|
| 30+ delivered orders and 20%+ repeat customers | Demand is real, plan the full app |
| 30+ delivered orders, under 20% repeat | People try it but don't return, find out why |
| 10 to 29 delivered orders | Weak demand, study areas, items and times |
| Under 10 delivered orders | Stop |

**In scope:** one responsive Flutter web app with a customer side (7 screens plus a public tracking page) and an admin panel at `/admin` (8 screens plus login), on one Supabase backend.

**Not in scope, do not build:** Android or iOS builds, passwords or social sign-in for customers, rider app, restaurant app, online payment, push notifications, coupons, free delivery offers, onboarding slides, item variants, dark mode. (Since v1.1.0, email accounts with a 6-digit code, ratings and a delivery radius are in scope.) Sizes such as Half/Full are entered as separate items.

**Fixed decisions**

- Everyone pays the delivery fee. Default Rs 100 per area.
- Default ordering hours are 6 pm to 10 pm, Pakistan time.
- Cash on delivery only. One restaurant per order.
- Contact number `03085162578`. Show it as `0308 5162578`, call with `tel:+923085162578`, WhatsApp with `https://wa.me/923085162578`. Always read it from settings, never hardcode it in a screen.
- The interface is in simple English. Keep all text in one strings file so Urdu can be added later.

## 2. Technical setup

- **Flutter web**, Riverpod for state, go_router for routes, supabase_flutter for the backend.
- **Clean URLs:** use the path URL strategy, no `#`. Every route must survive a refresh and the browser's Back button.
- **Keys:** pass `SUPABASE_URL` and `SUPABASE_ANON_KEY` with `--dart-define-from-file=env.json`. Commit `env.example.json`, and put `env.json` in `.gitignore`.
- **Admin code** loads through a deferred import, so customers don't download it.
- **Database SQL** lives in `supabase/migrations/`.

```
lib/
  main.dart  router.dart
  core/       theme, tokens, strings, formatters, supabase client, error messages
  widgets/    shared components from section 4
  data/       models and repositories (the only code that talks to Supabase)
  customer/   home, menu, cart, checkout, confirmed, tracking, my_orders
  admin/      login, shell, dashboard, orders, restaurants, menu, areas, settings, customers, reports
```

**Routes**

| Route | Screen |
|---|---|
| `/` | Home |
| `/r/:restaurantId` | Restaurant menu |
| `/cart` | Cart |
| `/checkout` | Checkout |
| `/order/:orderId/confirmed` | Order confirmed |
| `/order/:orderId` | Order tracking (own order) |
| `/orders` | My orders |
| `/account` | My account (since v1.1.0) |
| `/privacy` | Privacy (since v1.1.0) |
| `/track/:token` | Public tracking link |
| `/admin/login` | Admin login |
| `/admin`, `/admin/orders`, `/admin/orders/:id`, `/admin/restaurants`, `/admin/menu`, `/admin/delivery`, `/admin/shop-types`, `/admin/settings`, `/admin/customers`, `/admin/reviews`, `/admin/reports` | Admin panel (`/admin/areas` redirects to `/admin/delivery`) |

Every `/admin` route except login redirects to `/admin/login` unless the session's `app_metadata.role` is `admin`. This redirect is only for convenience. The database rules are the real protection.

### Sign-in

- **Customers** never need a login. Reading the menu needs no session. When the customer taps **Place order**, call `signInAnonymously()` only if there is no session, then call `place_order`.
- **Customer email (v1.1.0).** At checkout the customer picks **Guest** (preselected) or **With email**, which asks only for an email. After the order is placed, `save_account_email` attaches the email to every order of this browser's session; if that fails, the order still stands and Order confirmed offers **Add your email**. On another device the customer signs in with `signInWithOtp` (email) and `verifyOTP` (6-digit code, Confirm email stays on). Orders are read by `user_id` **or** an `account_email` that matches the signed-in email (`my_email()` comes from the JWT and is null for anonymous sessions). **Sign out** removes the session, saved details and location from the browser. No passwords, no Google, no transfer codes.
- **My account** appears in the top bar only after the first order on this browser or when signed in. **Sign in** is in the footer, on the empty My orders page and at checkout.
- **Admins** sign in with email and password. There is no sign-up screen and no "forgot password" in the MVP.
- One browser holds one session. If an admin orders as a customer in the same browser, that order belongs to the admin account. Always filter My orders by `user_id = current user id`, because an admin's database access covers everyone's orders. Tell the admin to test the customer side in another browser.

## 3. Design system

Material 3 (`useMaterial3: true`) in the current Expressive style: rounded shapes, clear hierarchy, confident type. Flat colors only, **no gradients**. The food photos bring the color, so the interface stays quiet around them.

Put every value below in `core/tokens.dart`. Screens must use tokens, never raw numbers or hex codes.

### Color

| Token | Hex | Use |
|---|---|---|
| primary | `#C62F1B` | Main buttons, active states, links |
| onPrimary | `#FFFFFF` | Text and icons on primary |
| primaryPressed | `#A3200F` | Pressed and hover |
| primaryContainer | `#FDE7E3` | Selected chips, soft highlights |
| onPrimaryContainer | `#7A1A0D` | Text on primaryContainer |
| accent | `#FFB81C` | Small highlights only |
| onAccent | `#2A1F00` | Text on accent. Never put white on accent |
| surface | `#FFFFFF` | Page and card background |
| surfaceDim | `#F6F3F2` | Section bands, input fill, image placeholder |
| text | `#1F1B1A` | Main text |
| textMuted | `#5E5653` | Secondary text |
| outline | `#857B78` | Input borders |
| divider | `#E7E1DF` | Card borders and dividers |

Build the `ColorScheme` from these exact values. Do not let `fromSeed` replace them.

**Status colors** (background / text). Always pair the color with an icon and a word.

| Status | Background | Text | Material Symbol |
|---|---|---|---|
| Placed | `#FFF1CF` | `#6B4A00` | `receipt_long` |
| Confirmed | `#E4EEF9` | `#1D4E89` | `task_alt` |
| Out for delivery | `#FDE7E3` | `#7A1A0D` | `two_wheeler` |
| Delivered | `#E3F4E8` | `#1B6B3A` | `check_circle` |
| Cancelled | `#F6F3F2` | `#5E5653` | `cancel` |

Open uses the Delivered pair and Closed uses the Cancelled pair.

### Type

Font: **Google Sans Flex** (open source, OFL). Bundle it in `assets/fonts/` as Latin-subset WOFF2 or TTF in weights 400, 500 and 700, instead of the full variable font, so it stays small on slow connections. Fallback: Roboto.

| Style | Size / line height | Weight | Use |
|---|---|---|---|
| display | 32 / 40 | 700 | Order number, dashboard figures |
| headline | 24 / 32 | 700 | Page titles |
| title | 18 / 24 | 700 | Section titles, restaurant names |
| itemTitle | 16 / 24 | 500 | Item names, prices |
| body | 16 / 24 | 400 | Main text, inputs |
| bodySmall | 14 / 20 | 400 | Descriptions, helper text |
| label | 14 / 20 | 500 | Buttons, chips, tabs |
| caption | 12 / 16 | 500 | Badges, timestamps |

These eight styles are the only ones allowed. Nothing goes below 12. Use tabular figures for prices and tables.

### Spacing, shape and size

- **Spacing scale:** 4, 8, 12, 16, 24, 32, 48. No other values.
- **Same rhythm on every page:** page title to content 16, between sections 32, section title to its content 12, between cards 12 on phones and 16 on larger screens, card padding 16, icon to text 8, field to field 16.
- **Corners:** inputs and small images 12, cards 16, dialogs and sheets 24, buttons and chips fully rounded.
- **Depth:** cards use a 1 px `divider` border and no shadow. Only sticky bars, menus, sheets and dialogs get a soft shadow.
- **Touch targets:** at least 48 × 48. Main buttons are 52 high.
- **Icons:** Material Symbols Rounded only, 24 default and 20 inside buttons. No emoji, no text arrows, no self-drawn icons. The one exception is the logo below.

### Responsive layout

| Width | Customer side | Admin side |
|---|---|---|
| Under 600 | 1 column, side margin 16, bottom navigation | Bottom bar: Dashboard, Orders, Menu, More |
| 600 to 839 | 2-column restaurant grid, margin 24 | Navigation rail with icons |
| 840 to 1199 | 3-column grid, margin 24, cart panel beside the menu | Rail with labels, list and detail side by side |
| 1200 and up | Content max 1200, centered | Side navigation, content max 1400 |

- Design at 360 wide first. Test at 320, 360, 412, 768, 1024, 1440 and 1920.
- Forms are at most 560 wide. Reading text is at most 680 wide.
- No horizontal page scrolling at any width. Admin tables become cards under 840.
- Nothing may break at 200% browser zoom or with long names (test a 60-character item name).
- When the keyboard opens, the focused field and its error must stay visible.

### Logo

App icon, stored as `assets/brand/icon.svg`:

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512" role="img" aria-label="FattaFat">
  <rect width="512" height="512" rx="116" fill="#C62F1B"/>
  <g transform="translate(66 0) skewX(-12)">
    <path fill="#FFFFFF" d="M196 116h214a10 10 0 0 1 10 10v48a10 10 0 0 1-10 10H264v50h112a10 10 0 0 1 10 10v44a10 10 0 0 1-10 10H264v88a10 10 0 0 1-10 10h-58a10 10 0 0 1-10-10V126a10 10 0 0 1 10-10z"/>
    <rect x="96" y="234" width="66" height="28" rx="14" fill="#FFB81C"/>
    <rect x="60" y="290" width="102" height="28" rx="14" fill="#FFB81C"/>
    <rect x="112" y="346" width="50" height="28" rx="14" fill="#FFB81C"/>
  </g>
</svg>
```

- **Wordmark:** the icon at 32 px, an 8 px gap, then "FattaFat" in Google Sans Flex 700, 22 px, color `text`. Write it exactly as FattaFat.
- Export the favicon, 192 and 512 PNG icons, and maskable versions (full-bleed red square, F inside the safe zone) for `web/manifest.json`. Theme color `#C62F1B`.
- Make a 1200 × 630 share image `web/og.png`: white background, the icon, "FattaFat", and "Food delivery in Talagang". Reference it with an absolute URL in `index.html` Open Graph tags so the link looks right on WhatsApp and Facebook.

## 4. Shared components

Build these once in `lib/widgets/` and use them on every screen. If a screen needs something slightly different, extend the component. Don't make a copy.

| Component | Rules |
|---|---|
| `AppButton` | Filled, tonal, outlined, text. While working it shows a spinner, keeps its width and ignores taps |
| `AppTextField` | Label always visible above the field, helper or error text below, correct keyboard type and autofill hint |
| `AppCard`, `SectionHeader`, `PageScaffold` | Own all padding and spacing, so pages line up |
| `StatusChip` | Colors and icons from section 3 |
| `FoodImage` | Fixed aspect ratio, lazy loading, `surfaceDim` placeholder with a `restaurant` symbol when there is no photo |
| `QtyStepper` | Minus, number, plus. Range 1 to 20. Minus at 1 removes the item and offers Undo |
| `PriceText` | `Rs 1,250`. No decimals unless the price has them |
| `BillSummary` | Subtotal, Delivery fee, Total. Same block in cart, checkout, confirmed, tracking and admin |
| `OrderTimeline` | Vertical steps with time under each finished step |
| `EmptyState`, `ErrorState` | Symbol, one-line message, one action button |
| `Skeleton` | Matches the shape of what is loading. No full-page spinners |
| `AppDialog`, `AppSnackbar` | Confirmations and short results |

**Every screen needs four states:** loading (skeleton), empty, error with **Try again**, and normal.

**Motion:** 150 to 250 ms, standard Material easing, only to explain a change. Respect the reduced-motion setting.

**Accessibility:** a semantic label on every icon button and image, visible keyboard focus, logical tab order, and never color alone to carry meaning.

## 5. Customer side

App bar: wordmark on the left; Call and WhatsApp icon buttons on the right. Bottom navigation on phones: Home, Cart (with item count), My orders. On wider screens these sit in the top bar.

### Home `/`

- Banner from `store_status`. Open: "Open now, order until 10:00 PM". Closed: `closed_message` plus today's hours.
- Restaurant cards from `restaurant_list`, open ones first, then `sort_order`. Each has a 16:9 photo, name, Open or Closed chip, and "About 40 min".
- Closed restaurants are greyed but still open to browse, with adding turned off.
- Empty: "Restaurants are coming soon" with a WhatsApp button.

### Restaurant menu `/r/:restaurantId`

- Header photo, name, status, hours, delivery time.
- Sticky category chips that scroll to their section and highlight while scrolling.
- Item row: name, two-line description, price, 96 px square photo, Add button. After adding, the button becomes `QtyStepper`.
- Unavailable items stay visible with an "Unavailable" badge and Add turned off.
- Sticky bar at the bottom: "2 items, Rs 1,140" and **View cart**.
- Adding from a second restaurant asks: "Start a new cart? Your cart has items from Sample Karahi House." Buttons: **Keep cart**, **Start new cart**.

### Cart `/cart`

- Items with steppers and `BillSummary`.
- The delivery fee depends on the area. If the customer picked an area before, show its fee. If not, show "From Rs 100, depends on your area" using the lowest active fee.
- Below the minimum order: "Add Rs 150 more to order" and Checkout is off.
- The cart is saved in the browser. When it opens, reload prices and availability, and clearly mark anything that changed.

### Checkout `/checkout`

One page, not a wizard, with these fields in order:

1. **Name**, required
2. **Phone**, required, numeric keyboard, hint `0300 1234567`. Accept spaces, dashes, `+92` and `92`
3. **Area**, required, dropdown of active areas with each fee shown
4. **Address**, required, multi-line
5. **Landmark**, optional, helper "Mosque, school or shop nearby"
6. **Share my location**, optional button. Ask for browser location only after the tap. Save latitude and longitude, then show "Location added" with a remove button. If refused, continue without it
7. **Note**, optional, helper "Less spicy, call at the gate"

Then: "Cash on delivery", `BillSummary`, and a sticky **Place order, Rs 1,240** button.

- Show each error under its own field after the customer leaves it, and jump to the first error on submit.
- Create one `client_ref` UUID when checkout opens and send the same one on every retry, so a double tap or weak signal can't create two orders. Make a new one only after success, or when the cart changes.
- Remember name, phone, area, address and landmark in the browser for next time.
- On a network failure: "We couldn't confirm your order. Tap Try again. It won't create a second order." Keep everything typed.

**Error messages for `place_order` codes**

| Code | Message | Then |
|---|---|---|
| `STORE_CLOSED` | We're closed right now. We take orders from {opens} to {closes}. | Stay |
| `RESTAURANT_CLOSED` | This restaurant just closed. Please choose another one. | Link to Home |
| `ITEM_UNAVAILABLE` | Something in your cart just ran out. Please check your cart. | Reload cart |
| `PRICE_CHANGED` | A price has changed. Please check the new total. | Reload prices and fees |
| `BELOW_MIN_ORDER` | The minimum order is Rs {min}. | Link to cart |
| `AREA_NOT_SERVED` | We don't deliver to this area yet. | Focus Area |
| `BAD_PHONE` | Enter a mobile number like 0300 1234567. | Focus Phone |
| `MISSING_DETAILS` | Please fill in your name and address. | Focus first empty |
| `TEXT_TOO_LONG` | Please shorten your address or note. | Focus field |
| `BAD_QUANTITY` | You can order up to 20 of each item. | Link to cart |
| `EMPTY_CART` | Your cart is empty. | Link to Home |
| `TOO_MANY_OPEN_ORDERS` | You already have orders waiting. We'll call you soon. | Link to My orders |
| `NOT_SIGNED_IN` | Something went wrong. Please try again. | Sign in again and retry once |
| anything else | Something went wrong. Please try again or call us. | Call and WhatsApp |

### Order confirmed `/order/:orderId/confirmed`

- Large order number, total, and "We'll call you in a few minutes to confirm."
- **Track order** is the main button.
- **Save link on WhatsApp** opens `https://wa.me/?text=` with the order number and tracking link, so the customer can send it to themselves.
- Call and WhatsApp buttons. The browser's Back button goes Home, not back to checkout.

### Order tracking `/order/:orderId` and `/track/:token`

- Same page design for both: `OrderTimeline`, items, bill, Call and WhatsApp.
- `/order/:orderId` reads the customer's own order and updates through Supabase Realtime. Also refetch on reconnect and when the tab becomes visible.
- `/track/:token` calls `track_order(token)` and refreshes every 15 seconds while visible. It stops when the order is delivered or cancelled. It works on any phone without a session and shows no name, phone, address or note.
- Cancelled orders replace the timeline with a clear message. The own-order page also shows the reason.
- An unknown token shows "We couldn't find this order" with contact buttons. Never reveal more.

### My orders `/orders` and My account `/account`

- The customer's orders on this browser or for the signed-in email, newest first: number, restaurant, date, total, status, with live updates, **I got my order**, a review prompt and **Order again** after delivery.
- Empty: "No orders yet on this browser", "Ordered on another phone? Open the tracking link we sent you." and **Ordered on another device? Sign in**.
- My account adds Signed in as or Add your email, the details used for the next order, and Sign out.

## 6. Admin panel

Used on both a phone and a laptop. Speed matters more than decoration. Every save shows a snackbar, and every destructive action asks first.

### Dashboard

Today's orders, sales, profit and pending orders, plus the store open or closed switch and the newest orders. If `missing_costs` is above 0, show "2 orders need costs entered. Profit is not complete." linking to those orders.

### Orders

- Live list, newest first, filtered by status and date. Orders in `placed` stay at the top with a waiting timer that turns `primary` after 2 minutes.
- **Start shift button.** Browsers block sound until someone taps the page. The button unlocks audio, plays a short test sound, and requests a screen wake lock where supported. Until it is tapped, show a bar: "Sound is off. Tap Start shift to hear new orders."
- **Alarm.** A new order rings and repeats every few seconds until the order is opened or the alarm is muted. Show the count in the tab title: "(2) New orders".
- **Never miss an order.** Listen through Realtime, and also refetch every 20 seconds and whenever the connection or tab returns. Alarm on any new `placed` order found either way, once per order. Show a red bar when the connection is lost.
- **Order detail:** items, bill, customer, address, landmark, note, map link (`https://www.google.com/maps?q=lat,lng`), Call, WhatsApp, and **Send tracking link** (WhatsApp to the customer with the link).
- **Status:** one large button for the next step (Confirm, Out for delivery, Delivered). A secondary menu holds Cancel and "Go back one step". Cancel requires a reason, with the note "The customer can see this".
- **Copy for rider:** copies restaurant, items, address, phone, map link and cash to collect as text for WhatsApp.
- **Costs and feedback:** food cost, rider pay, "Why us instead of EkDelivery or Tokrii?" and a private note. Save with an upsert to `order_admin`. Show the profit for the order.

An order's items can't be edited. If the shop has run out of something, cancel the order and let the customer order again.

### Restaurants

List with photo, name, open switch and active switch. The form has name, phone, photo, opening and closing time, delivery time and order in list. Explain the switches: **Open today** pauses orders, **Show in app** hides the restaurant completely. A restaurant that has orders can't be deleted, so offer "Hide from app" instead. The restaurant's phone number is for staff only and must never appear on the customer side.

### Menu

Pick a restaurant, then manage categories and items: name, price, description, photo, available switch, sort by drag or up and down buttons. The available switch works directly in the list. Add **Save and add another**, because full menus will be typed here. Deleting a category warns how many items go with it.

**Photo upload:** resize in the browser to at most 1200 px on the long side, compress to JPEG or WebP under 300 KB, give it a unique file name in the `images` bucket, show progress, and delete the old file after a successful replacement.

### Areas & fees, Settings, Customers, Reports

- **Areas & fees:** name, fee, active switch, sort order.
- **Settings:** store open switch, hours, minimum order, contact number, closed message. Preview what customers see now.
- **Customers:** phone, name, orders, last order, Repeat chip, search by phone or name.
- **Reports:** the market test result from `test_summary` against its targets, then orders per day, sales, profit, top items and top areas for a chosen date range, with CSV export. Escape cells beginning with `=`, `+`, `-` or `@` in the CSV so a spreadsheet doesn't run them as formulas.

## 7. Database

Save this as the first migration and run it once on the empty project. It has been run and tested on PostgreSQL.

Main differences from the old spec: costs live in the admin-only `order_admin` table, phone numbers are saved in one format, repeated taps can't create two orders, totals can't be edited, and there is a private tracking link.

```sql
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
```

**Tables and views the app uses**

| Side | Reads | Writes |
|---|---|---|
| Customer | `store_status`, `restaurant_list`, `areas`, `categories`, `menu_items`, own `orders` and `order_items` | only `place_order(...)` |
| Public link | only `track_order(token)` | nothing |
| Admin | everything, plus `customer_stats`, `daily_report`, `item_sales`, `area_sales`, `test_summary` | settings, areas, restaurants, categories, menu, `order_admin`, and `status` and `cancel_reason` on `orders` |

Always filter customer-side `areas` by `is_active = true`.

## 8. Supabase settings the owner does

1. Authentication → Sign In / Providers: turn on **Anonymous sign-ins**.
2. Authentication → Rate Limits: check the hourly limit for anonymous sign-ins and raise it before launch. Mobile users often share one IP address, so a low limit can block real customers.
3. Authentication → Users: create the admin user with a strong password.
4. SQL Editor: give that user the admin role, then sign out and in again. Replace the email first:

```sql
update auth.users
set raw_app_meta_data = coalesce(raw_app_meta_data, '{}'::jsonb) || '{"role":"admin"}'::jsonb
where email = 'admin@example.com';
```

If fake orders appear, turn on CAPTCHA for sign-ins and add its widget to checkout.

**Email sign-in (v1.1.0)**

5. Authentication → Sign In / Providers → Email: keep **Confirm email** on. The code length is set to **6** digits (done).
6. Authentication → Emails → SMTP Settings: add your own SMTP sender, for example `noreply@pwhservices.tech` from your Hostinger email. Supabase's built-in sender only mails addresses in your own team and allows about 2 emails an hour, so real customers can't get codes until this is done.
7. After SMTP is on, Authentication → Emails → Templates: for **Confirm signup** and **Magic link**, set the subject to `Your FattaFat code` and paste the body from `supabase/templates/code_email.html`. It shows only the 6-digit code, no link. (Supabase refuses template changes on the free plan until custom SMTP is set.)
8. Authentication → Rate Limits: raise **emails sent per hour** to suit your SMTP provider.

## 9. Sample data for testing

Remove all of it before launch by deleting everything named "Sample".

```sql
-- Sample data for testing only. Every name starts with "Sample".
insert into areas (name, delivery_fee, sort_order) values
  ('Sample Area 1', 100, 1), ('Sample Area 2', 100, 2);

with r as (
  insert into restaurants (name, opens_at, closes_at, eta_minutes, sort_order) values
    ('Sample Karahi House', '12:00', '23:30', 45, 1),
    ('Sample Pizza Point', '12:00', '23:30', 40, 2),
    ('Sample Bakery', '09:00', '22:00', 30, 3)
  returning id, name
), c as (
  insert into categories (restaurant_id, name, sort_order)
  select r.id, v.cat, v.ord from r join (values
    ('Sample Karahi House', 'Karahi', 1), ('Sample Karahi House', 'Naan & Roti', 2),
    ('Sample Pizza Point', 'Pizza', 1), ('Sample Bakery', 'Cakes', 1)
  ) v(rest, cat, ord) on v.rest = r.name
  returning id, name
)
insert into menu_items (category_id, name, description, price, is_available, sort_order)
select c.id, v.item, v.descr, v.price, v.avail, v.ord from c join (values
  ('Karahi', 'Chicken Karahi (Half)', 'Serves 2', 900, true, 1),
  ('Karahi', 'Chicken Karahi (Full)', 'Serves 4', 1700, true, 2),
  ('Naan & Roti', 'Roghni Naan', null, 60, true, 1),
  ('Pizza', 'Chicken Tikka Pizza (Small)', '7 inch', 550, true, 1),
  ('Pizza', 'Chicken Tikka Pizza (Large)', '12 inch', 1350, true, 2),
  ('Cakes', 'Chocolate Cake (1 lb)', null, 800, false, 1)
) v(cat, item, descr, price, avail, ord) on v.cat = c.name;
```

Test orders must be deleted before launch too, or they will distort the market test. After the owner agrees, run `truncate orders cascade;` and `alter sequence order_seq restart with 1;` before deleting the sample restaurants.

## 10. Build, Hostinger zip and releases

```
flutter build web --release --dart-define-from-file=env.json
```

Zip the **contents** of `build/web`, so `index.html` is at the top level of `fattafat-web.zip`. The site runs at the root of a domain or subdomain. For a subfolder, `--base-href` would be needed.

Put this in `web/.htaccess` so it is copied into the build, and check it is in the zip:

```apache
AddType application/wasm .wasm
<FilesMatch "\.wasm$">
  ForceType application/wasm
</FilesMatch>

Options -Indexes

<IfModule mod_rewrite.c>
  RewriteEngine On
  RewriteCond %{HTTPS} !=on
  RewriteCond %{HTTP:X-Forwarded-Proto} !=https
  RewriteRule ^ https://%{HTTP_HOST}%{REQUEST_URI} [L,R=301]

  RewriteCond %{REQUEST_FILENAME} -f [OR]
  RewriteCond %{REQUEST_FILENAME} -d
  RewriteRule ^ - [L]
  RewriteRule ^ index.html [L]
</IfModule>

<IfModule mod_deflate.c>
  AddOutputFilterByType DEFLATE text/html text/css application/javascript text/javascript application/json application/wasm image/svg+xml font/ttf
</IfModule>

<IfModule mod_headers.c>
  Header set X-Content-Type-Options "nosniff"
  Header set Referrer-Policy "strict-origin-when-cross-origin"
  # Flutter file names don't change between builds, so browsers must check for new ones
  <FilesMatch "\.(html|js|json|wasm)$">
    Header set Cache-Control "no-cache"
  </FilesMatch>
  <FilesMatch "\.(png|jpg|webp|svg|woff2|ttf|otf)$">
    Header set Cache-Control "public, max-age=604800"
  </FilesMatch>
</IfModule>
```

**Slow connections:** put the logo and a simple loading bar as plain HTML and CSS in `web/index.html`, so something appears before Flutter loads. Remove it on the first Flutter frame. Keep dependencies few, and report the compressed first-load size at each phase.

**Uploading:** create the subdomain, turn on SSL, upload the zip to that subdomain's folder, extract it there, and check that `/`, `/admin` and a tracking link all open and survive a refresh. For an update, replace the old files with the new build.

### App folder, compression and the plain fallback (since v1.2.0)

`tool/slim_build.sh` runs after `flutter build web` (locally and in the release workflow):

- The app's code, CanvasKit, fonts and assets move into a folder named after the version, such as `v1.2.0/`. Its own `.htaccess` (from `tool/app.htaccess`) lets browsers keep these files for a year. A new release has a new folder, so nobody gets a mix of old and new files. Only `index.html`, `flutter_bootstrap.js`, `check.html` and other small entry files are checked on every visit.
- Brotli copies (`.br`) sit next to the JS, wasm, font and JSON files over 1 KB. The server sends them to browsers that accept Brotli.
- **Plain fallback.** `v1.2.0/plain/…` is a second address for every file in the folder. It always sends the normal file, never the Brotli copy. If a compressed file fails to load or decode, `index.html` reloads the page once from `plain/`, and the browser stays on `plain/` for that version. A new address is needed because a broken copy may be kept for a year. If the plain files fail too, the page shows Try again, and it never reloads in a loop.
- **`check.html`** at the site root fetches the main files from both addresses and says whether the server sends the compressed files correctly. Use it after every upload.
- The zip has no domain in it, except the link preview (`SITE_URL`). The same zip works on any subdomain at its root, such as a test subdomain and the live one.

### Admin address (since v1.3.0)

The admin panel lives at an address the owner chooses, read at build time from a repository **secret** named `ADMIN_PATH` (Settings, Secrets and variables, Actions, Secrets). The release workflow hides it in the logs and passes it to the build in `env.json`; `tool/slim_build.sh` writes it into `index.html`. GitHub shows plain variables in the public logs, so a variable with that name is not used: the workflow warns and keeps `/admin`. Without the secret the panel stays at `/admin`. Never write the value in code, docs, tests, commits or release notes.

To rebuild a release after adding or changing the secret, run the Release workflow by hand with **Replace** turned on: it builds again and replaces the zip of the existing release.

**Quick check after an upload** (replace the address and version):

```
curl -sI -H 'Accept-Encoding: br' https://order.example.com/v1.2.0/main.dart.js | grep -i content-encoding
```

It should print `content-encoding: br`. Then open `https://order.example.com/check.html`. It should say "Everything works. All files are sent compressed (Brotli)." If it says the server breaks the compressed files, the app still opens, using the plain files.

### Automatic GitHub releases

Every new version becomes a GitHub Release with the Hostinger zip attached. The trigger is the `version:` line in `pubspec.yaml`: when a push to `main` contains a version that has no release yet, GitHub builds the app and publishes it. Pushes that don't change the version release nothing.

Create `.github/workflows/release.yml` in Phase 8:

```yaml
name: Release
on:
  push:
    branches: [main]
    paths: [pubspec.yaml]
  workflow_dispatch:

permissions:
  contents: write

concurrency:
  group: release
  cancel-in-progress: false

jobs:
  release:
    runs-on: ubuntu-latest
    env:
      GH_TOKEN: ${{ github.token }}
      SUPABASE_URL: ${{ vars.SUPABASE_URL }}
      SUPABASE_ANON_KEY: ${{ vars.SUPABASE_ANON_KEY }}
    steps:
      - uses: actions/checkout@v4

      - name: Check version
        id: version
        run: |
          VERSION=$(sed -nE 's/^version:[[:space:]]*([0-9]+\.[0-9]+\.[0-9]+).*/\1/p' pubspec.yaml)
          test -n "$VERSION" || { echo "No valid version in pubspec.yaml"; exit 1; }
          echo "tag=v$VERSION" >> "$GITHUB_OUTPUT"
          if gh release view "v$VERSION" >/dev/null 2>&1; then
            echo "Release v$VERSION already exists, nothing to do"
            echo "new=false" >> "$GITHUB_OUTPUT"
          else
            echo "new=true" >> "$GITHUB_OUTPUT"
          fi

      - uses: subosito/flutter-action@v2
        if: steps.version.outputs.new == 'true'
        with:
          channel: stable
          cache: true

      - name: Test and build
        if: steps.version.outputs.new == 'true'
        run: |
          test -n "$SUPABASE_URL" && test -n "$SUPABASE_ANON_KEY" || { echo "Add the two repository variables first"; exit 1; }
          jq -n '{SUPABASE_URL: env.SUPABASE_URL, SUPABASE_ANON_KEY: env.SUPABASE_ANON_KEY}' > env.json
          flutter pub get
          flutter analyze
          flutter test
          flutter build web --release --dart-define-from-file=env.json
          test -f build/web/.htaccess || cp web/.htaccess build/web/.htaccess

      - name: Zip and publish
        if: steps.version.outputs.new == 'true'
        env:
          TAG: ${{ steps.version.outputs.tag }}
        run: |
          ZIP="$PWD/fattafat-web-$TAG.zip"
          (cd build/web && zip -qr "$ZIP" .)
          gh release create "$TAG" "$ZIP" --target "$GITHUB_SHA" --title "FattaFat $TAG" --generate-notes
```

- **Pin Flutter:** set `flutter-version` in the workflow to the exact version used in development, so releases build the same way.
- **Owner setup, once:** GitHub repo → Settings → Secrets and variables → Actions → **Variables** → add `SUPABASE_URL` and `SUPABASE_ANON_KEY`. Never add the `service_role` key.
- **Version numbers:** first launch is `1.0.0`. A fix is `1.0.1`, a new feature is `1.1.0`, a major redesign is `2.0.0`.
- **When the owner says "make a new release":** check everything works, raise the version in `pubspec.yaml`, add a short plain-language entry to `CHANGELOG.md`, commit, push to `main`, wait for the workflow, then report the release link or the error. Never reuse or overwrite a published version. If a release is bad, publish a new one.
- **Database changes** are not in the zip. If a version needs a new migration, apply it to Supabase before the zip is uploaded, keep it compatible with the live version, and say so in the changelog.
- The release does not update the live site. The owner uploads the new zip to Hostinger. To go back, upload the zip of an older release.

## 11. Build phases

| Phase | Work | Done when |
|---|---|---|
| 1 | Flutter project, tokens, theme, fonts, logo, routes, shared components, a temporary `/dev/components` page | Every component looks right at 320, 768 and 1440 |
| 2 | Database migration, sample data, storage bucket, Supabase settings | All checks in section 12 marked DB pass |
| 3 | Admin login, shell, Restaurants, Areas & fees, Menu, Settings, photo upload | A new restaurant with a full menu can be added on a phone |
| 4 | Customer Home, Menu, Cart | Cart totals match, closed and unavailable states work |
| 5 | Checkout, Confirmed, Tracking, public link, My orders, all error messages | A real order goes through on a phone |
| 6 | Admin Orders with alarm, costs, rider copy, Dashboard | An order placed on a phone rings on the laptop and its status updates live |
| 7 | Customers, Reports, CSV | Figures match the orders list |
| 8 | Speed, accessibility, responsive pass, `.htaccess`, release workflow. Remove `/dev/components` | Section 12 fully passes, release `v1.0.0` appears on GitHub with its zip, and that zip works on Hostinger |

## 12. Final checks

**Database (DB)**

- [ ] Signed-out visitors can read the menu but not orders
- [ ] A customer can't read another customer's order, any row of `order_admin`, or change any price or status
- [ ] A wrong total, a negative quantity or another restaurant's item is rejected
- [ ] Sending the same `client_ref` twice gives one order
- [ ] `0300-1234567` and `+92 300 1234567` count as one customer
- [ ] Hours that pass midnight, such as 6 pm to 1 am, work

**Customer**

- [ ] Order end to end from three different phones, one inside Facebook's browser
- [ ] Turn off the internet during Place order, turn it on, retry: one order only
- [ ] The tracking link opens on another phone and shows no personal details
- [ ] Refresh and Back work on every page
- [ ] Usable on a throttled slow connection

**Admin**

- [ ] The alarm rings with the tab in the background on a laptop
- [ ] Turn the internet off, place an order from a phone, reconnect: the alarm still rings
- [ ] A normal customer session can't open `/admin`
- [ ] Profit is correct, and missing costs are flagged

**Design**

- [ ] No raw colors, sizes or spacing outside `tokens.dart`
- [ ] Every page has the same margins, title position and section spacing
- [ ] No horizontal scroll or cut-off text at 320 to 1920
- [ ] Every screen has loading, empty and error states

**Releases**

- [ ] Changing the version in `pubspec.yaml` creates a new release with a zip
- [ ] A normal push without a version change creates no release

**Before launch**

- [ ] Sample data and test orders deleted
- [ ] 4 to 5 real restaurants, real areas and fees entered
- [ ] Contact number and hours correct, store switched on
- [ ] Repository contains no `env.json`, password or secret key
