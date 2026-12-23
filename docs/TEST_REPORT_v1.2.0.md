# FattaFat v1.2.0 test report

Tests follow `FATTAFAT_V1.2.md`. Each part is added as it is finished.

## Part A: opening speed and missing icons

### How it was measured

- Same settings before and after. Headless Chromium with 4G throttling through the DevTools protocol: 9 Mbps down, 170 ms latency. Phone size (390 × 844). Empty cache on the first visit, then a second visit in the same profile.
- Both builds were served by Apache with their own `.htaccess`, as Hostinger serves them.
- "Usable" means Flutter's Home has drawn and the shops are on screen. "Shops shown" means real shops from the database are visible (in v1.1.0 that happens only once Flutter is ready).
- Median of 3 runs. The "4× slower CPU" runs add CPU throttling to stand in for a cheap phone.

### Results

| | v1.1.0 (before) | v1.2.0 (after) | Target |
|---|---|---|---|
| First visit: real shops on screen | 4.5 s | **0.8 s** | 1.5 s |
| First visit: app usable | 4.5 s | **2.9 s** | 5 s |
| First visit: downloaded | 3,394 KB | **2,543 KB** | |
| Second visit: app usable | 4.1 s | **1.3 s** | 2 s |
| Second visit: downloaded | 3,086 KB | **24 KB** | |
| 4× slower CPU, first visit usable | 5.5 s | **3.9 s** | |
| 4× slower CPU, second visit usable | 5.2 s | **2.8 s** | |

All three targets are met on 4G. On a slow phone, the second visit is still above 2 s: by then nothing is downloaded, and the remaining time is the phone starting Flutter's engine.

`main.dart.js`: 3,464 KB before, 3,407 KB after. Sent with Brotli it is **759 KB** (about 1,000 KB with gzip before). Checkout, Order confirmed, tracking, privacy, the map and admin now load only when opened. Part B removes the sign-in pages, which makes it smaller again.

### What changed

- `web/index.html` draws a light HTML and CSS copy of Home at once: top bar, red hero with the location bar, shop type chips and shop cards with real data. It uses the same fonts and icons as the app, from the same files, so nothing is downloaded twice.
- Its small script asks Supabase for the store status, the shop list and the delivery fees while Flutter downloads. Flutter then uses those same answers instead of asking again (`lib/core/boot.dart`).
- A tap on a shop, Find food, the location bar, Cart or My orders before Flutter is ready shows a thin progress line at the top. It opens as soon as Flutter is ready. Other pages show a matching grey skeleton, not the logo.
- `tool/brotli.mjs` writes Brotli (level 11) copies of the JS, wasm, fonts and JSON. `.htaccess` sends them to browsers that accept Brotli with the right Content-Type and `Content-Encoding: br`, and keeps the plain files for the rest. The server never compresses them again.
- The app's files live in a folder named after the version (`v1.2.0/`), cached for a year (`immutable`). Only `index.html`, `flutter_bootstrap.js`, `version.json` and `manifest.json` are checked on every visit.
- `index.html` preloads `main.dart.js`, the right CanvasKit build, and the Home fonts and icons.
- Flutter downloaded Roboto from Google's font servers (63 KB). The app now names its own font Roboto too, so opening it needs no font from another site.
- The `font_awesome_flutter` package was removed. Only the WhatsApp logo was used from it; it is now a tiny font in `assets/fonts/`.

Checked with curl on Apache: `v…/main.dart.js` comes back as `Content-Encoding: br`, `Content-Type: text/javascript`, `Cache-Control: public, max-age=31536000, immutable`. The wasm comes back as `application/wasm`. Without Brotli in the request the plain file is sent (gzip). `index.html` is `no-cache`.

### Screenshots

HTML first screen (left / top) and Flutter's Home (right / bottom), same size:

![Phone](test-screenshots/v1.2.0/A1_first_screen_vs_flutter_phone.jpg)
![Desktop](test-screenshots/v1.2.0/A1_first_screen_vs_flutter_desktop.jpg)

### Missing icons

One browser profile opened v1.0.0, then v1.1.0, then the new build. v1.1.0 shows the old problem: the hero tiles and some chip icons are empty, because the browser kept v1.0.0's icon font under the same address. The new build shows every icon on Home and in the cart, because its files sit under a new folder.

![v1.0.0, v1.1.0, new Home, new cart](test-screenshots/v1.2.0/A6_icons_v100_v110_new.jpg)

### Other checks

| Check | Result |
|---|---|
| Shop tap before Flutter is ready opens that shop | PASS |
| Cart tap before Flutter is ready opens the cart | PASS |
| Location bar tap before Flutter is ready opens the location picker | PASS |
| The shop list is fetched once, not twice | PASS (1 request) |
| No errors in the console on Home and Checkout at 390 and 1440 px | PASS |
| Older suites: guard, public pages, missing costs, states, slow network and keyboard, admin, reports, location and radius, units, live updates, reviews, sign-out, new shop type | PASS |
| Unit tests (27) | PASS |

## Part B: one simple checkout

Customer accounts are removed. Their database parts stay in place, unused, and the admin login is unchanged. Someone who signed in with an email code in v1.1 still sees those orders on that browser.

Find my order calls the new `find_order` function. That function is in the v1.2 migration, which runs on the live database just before release (Part H). Until then these tests use the test copy of the database, which follows the migration's rules: 10 tries per phone per hour, and the same message whichever detail is wrong. Part H repeats Find my order on the live database from a second browser.

| Check | Result |
|---|---|
| Checkout fields are only name, phone, location, address, landmark (optional), note (optional) and Place order | PASS |
| No "How do you want to order?", Guest, With email or Sign in on checkout | PASS |
| No Sign in or My account on My orders or in the footer | PASS |
| `/account` opens `/orders` | PASS |
| Find my order: wrong phone shows "We couldn't find an order with this number and phone." and opens nothing | PASS |
| Find my order: wrong number shows the same message | PASS |
| Find my order: bad phone shows the usual phone message | PASS |
| Find my order: "ff 8" with the right phone opens `/track/:token` | PASS |
| The tracking page shows the order and its total, never the name, phone or address | PASS |
| 11th try in an hour: "Too many tries. Please wait an hour or call us." | PASS |
| Your details shows name, phone, address and location; Edit saves | PASS |
| Clear my details removes them from the browser | PASS |
| Admin Confirm step offers Send tracking link, filled in for WhatsApp with the tracking link | PASS |

The account tests from v1.1 (sign in, sign out, email at checkout) were removed with the features.

![My orders](test-screenshots/v1.2.0/B1_my_orders_phone.jpg)
![Checkout](test-screenshots/v1.2.0/B2_checkout_phone.jpg)

## Part C: admin Shops section

Restaurants and Shop types are now one **Shops** section with three levels. **Items** stays in the side menu as a shortcut. These tests use the test copy of the data (a fake admin session in the test browser), so nothing reached the live database. Each was run at 1280 px and 390 px.

| Check | 1280 px | 390 px |
|---|---|---|
| Side menu has Shops and Items; Restaurants, Shop types and Menu are gone | PASS | (phone menu) |
| Shops: a card per type with icon, name, shop count and on/off; Add type; search | PASS | PASS |
| Search finds any shop by name and opens it | PASS | PASS |
| Breadcrumbs Shops › Restaurants › Hassan Tikka Shop; each part a link; Back goes up one level | PASS | PASS |
| One shop: Items tab first, Details tab with the shop form; the tab is in the address | PASS | PASS |
| "Position on Home" with "1 shows first"; delivery time helper "An average. Customers see About 40 min" | PASS | PASS |
| Type page lists its shops with Open today and Show in app | PASS | PASS |
| Main button reads "Add restaurant" for Restaurants, "Add bakery" for Bakeries, "Add supermarket" for Supermarkets | PASS | PASS |
| Top menu has Edit type, Turn off and Delete | PASS | PASS |
| Add type, then add a shop in it: the type is already chosen, the shop opens on Details | PASS | PASS |
| After saving a new shop: "Add the first item" asks for a section, then the item | PASS | PASS |
| `/admin/restaurants` and `/admin/shop-types` open Shops; `/admin/menu?r=…` opens that shop's Items tab | PASS | PASS |
| The Items shortcut lists shops by type and opens the chosen shop's Items tab | PASS | PASS |
| The Dashboard checklist links to Shops and Items | PASS | PASS |

The "Add …" wording comes from the type's name: known types use a set word, single-word plurals lose the "s", and anything else falls back to "Add shop". This is covered by a unit test.

![Shops](test-screenshots/v1.2.0/C1_shops_desktop.jpg)
![One type](test-screenshots/v1.2.0/C2_type_desktop.jpg)
![One shop, Items tab](test-screenshots/v1.2.0/C3_shop_items_desktop.jpg)
![Shops on a phone](test-screenshots/v1.2.0/C4_shops_phone.jpg)

## Part D: shop page

Tests use the test copy of the data (Sample Karahi House plus a test "Drinks" section with 10 items).

| Check | Result |
|---|---|
| Chips start with **All**, then each section; All shows every section with its heading | PASS |
| Tapping Karahi shows only Karahi items at once; `?c=` is in the address | PASS |
| 3 of one Karahi item, then 2 drinks under Drinks: the cart keeps all 5, total Rs 2,807 is right | PASS |
| The View cart bar shows all 5 items and the total | PASS |
| A chip shows its count in the cart ("Karahi 3"; read aloud as "Karahi, 3 in your cart") | PASS |
| The chip row stays in view while scrolling, and scrolls sideways on a phone | PASS |
| Refresh keeps the chosen chip; All shows everything again | PASS |
| Tapping the number opens a number field; 60 of one item can be ordered | PASS |
| Typing 150 keeps 100 and shows "For more than 100, please call us" with Call | PASS |
| With the admin limit set to 10, plus stops at 10 and shows the call message | PASS |
| 1280, 1366, 1600 and 1920 px with 1, 3 and 10 items: Checkout is visible at the top of the page and at the very end, and the panel never covers the footer | PASS (12 of 12) |
| Delivery fee "From Rs 100" lines up on the right with the other amounts | PASS (screenshot) |
| The chip row has a thin line only while it is stuck, with no shadow | PASS (screenshot) |
| A size of only "8" is not shown to customers; "500 ml" is | PASS |
| Admin marks the number-only size "Fix size or pack" | PASS |
| The field is "Size or pack (optional)", helper "For example 1 kg, 500 ml or 6 pieces" | PASS |
| Saving "12" is refused with "Add what the number means, such as 8 pieces"; "8 pieces" saves | PASS |
| Settings has "Most of one item per order" and saves `max_quantity` | PASS |
| An order over Rs 10,000 shows "Large order" in the list and on the order | PASS |

**Bug found and fixed:** at the end of a long page, the cart panel used to cover the footer and Checkout could not be seen. The panel measured the footer's position before the page had redrawn after a scroll, so it was always one step behind. It now measures after each frame and sets its height to end above the footer. Only the item list scrolls; the bill and Checkout stay at the bottom.

**Accessibility fixes found by these tests:**
- Dialog titles and messages were not read by screen readers; only the buttons were. All dialogs now read their title and message.
- An item row in admin can be tapped but was not announced as a button. It is now.

Until the database update in Part H runs, the old limit of 20 still applies on the server. The new setting is shown but cannot be changed before then, and the app falls back to 100 on the screen.

![The limit message on a phone](test-screenshots/v1.2.0/D2_limit_phone.jpg)
![Cart panel at 1600 px, top of the page](test-screenshots/v1.2.0/D3_panel_1600_top.jpg)
![Cart panel at 1600 px, end of the page](test-screenshots/v1.2.0/D3_panel_1600_end.jpg)

## Part E: Home and footer

Tests use the test copy of the data, with a signed-in test customer, a new type "Supermarkets" with no shop, and a type that is turned off.

| Check | Result |
|---|---|
| 390 and 1280 px, 1 active order: one slim bar, "FF-0020, Out for delivery" with **Track** | PASS |
| On a phone the bar floats above the bottom navigation; on a computer it sits at the bottom right | PASS |
| At the very end of the page the bar covers nothing (the footer text ends above it) | PASS |
| The bar can be closed, and comes back at the next status change | PASS |
| 4 active orders: still one bar, "4 orders in progress" with **View**, which opens My orders | PASS |
| My orders in the navigation shows the count (read aloud as "My orders, 1 in progress") | PASS |
| The hero stays in exactly the same place with 0, 1 and 4 active orders (390 and 1280 px) | PASS |
| A chip for every type that is turned on, in the admin's order, even with no shop | PASS |
| A type with no shop shows "Supermarkets are coming soon" with WhatsApp | PASS |
| Turning a type off hides its chip | PASS |
| Shop pictures are square: 2 a row at 320 and 390 px, 3 at 700 px, 4 at 1280 and 1920 px | PASS |
| "See shops" and "Pick what you need"; no "Find food" or "Pick your food" | PASS |
| HTML first screen (before the app starts): square cards, 2 a row on a phone, 4 on a computer | PASS |
| HTML first screen: the same wording and the same chips, including the coming-soon message | PASS |
| Footer: All shops, My orders, Cart, Privacy, then Call, WhatsApp, hours; no How it works or Sign in | PASS |
| Each footer link opens a real page (Home shop list, Privacy, Cart, My orders) | PASS |
| Admin photo upload shows a square crop with move and zoom, and asks for at least 800 × 800 px | PASS |
| Zooming in past 800 px of the photo warns that it may look blurry | PASS |
| The uploaded photo is square (640 × 640 from a 1200 × 800 photo) | PASS |

The "Tap anywhere to turn on order sounds" line used to sit above the hero on Home and pushed it down. On Home it is now a small line inside the floating bar, so the hero never moves.

![Floating bar on a phone](test-screenshots/v1.2.0/E1_bar_one_390.jpg)
![Floating bar on a computer](test-screenshots/v1.2.0/E1_bar_one_1280.jpg)
![End of the page: the bar covers nothing](test-screenshots/v1.2.0/E1_bar_end_390.jpg)
![A type with no shop yet](test-screenshots/v1.2.0/E2_coming_soon_390.jpg)
![Square cards on a phone](test-screenshots/v1.2.0/E3_cards_390.jpg)
![Square cards on a computer](test-screenshots/v1.2.0/E3_cards_1280.jpg)
![HTML first screen on a phone](test-screenshots/v1.2.0/E4_first_screen_390.jpg)
![Square photo crop in admin](test-screenshots/v1.2.0/E5_crop_dialog.jpg)

## Part F: Delivered, and what if it didn't arrive

A customer (phone, 390 px) and an admin (computer, 1280 px) were open at the same time on one shared test database, so each saw the other's changes live.

| Check | Result |
|---|---|
| Out for delivery: the customer sees **I received my order** | PASS |
| Admin **Delivered** asks "Has the rider handed over the order and collected Rs 1,240?" | PASS |
| **Not yet** leaves it Out for delivery; **Yes, delivered** marks it Delivered | PASS |
| The customer sees "Your order was delivered. Did you get it?" at once, with **Yes, I got it** and **No, I didn't get it** | PASS |
| No review is asked for until the question is answered | PASS |
| **No** asks for an optional note; the note is sent with `report_not_received` | PASS |
| The customer then sees "We're checking with the rider and will call you" with Call and WhatsApp | PASS |
| The report rings the admin alarm like a new order | PASS |
| It shows first under Needs attention: "FF-0031: customer says it didn't arrive" | PASS |
| The order shows the note, Call customer, **Go back to Out for delivery** and **Problem solved** | PASS |
| Opening the order stops the alarm | PASS |
| The orders list marks it "Didn't arrive" | PASS |
| Reports show how many orders were reported ("Said it didn't arrive: 1") | PASS |
| **Problem solved** closes the report (`resolve_not_received`) | PASS |
| A report with an empty note works, and the admin sees "The customer left no note" | PASS |
| **Go back to Out for delivery** closes the report, and the customer sees I received my order again | PASS |
| **Yes, I got it** confirms the order, then asks for the review | PASS |
| After 24 hours the question is gone and the review is asked for | PASS |
| `CANNOT_REPORT` shows "Please call us about this order." with Call and WhatsApp | PASS |
| My orders asks "Did you get it?" too | PASS |

These tests use the test copy of the database, which follows the same rules as the new database functions. The real functions are added by the database update in Part H, and are checked again there.

Reports count the reports that are still open. **Problem solved** clears the report on the order, as the spec's database update says, so solved reports are not counted.

![Delivered asks first](test-screenshots/v1.2.0/F1_delivered_ask.jpg)
![Did you get it?](test-screenshots/v1.2.0/F2_did_you_get_it.jpg)
![After No](test-screenshots/v1.2.0/F3_checking.jpg)
![Needs attention](test-screenshots/v1.2.0/F4_needs_attention.jpg)
![The report on the order](test-screenshots/v1.2.0/F5_order_report.jpg)

## Part G: sound without Start shift

Headless test browsers allow sound without a tap, which would hide this whole feature. So the test copy of the browser's sound works like a phone's: it stays blocked until a real tap or key press (a script's click does not count).

| Check | Result |
|---|---|
| Sign in page: the first key press turns the sound on | PASS |
| 1280 and 390 px: no Start shift button or bar | PASS |
| Before any tap (store open): one small line, "Tap anywhere to hear new orders" | PASS |
| The bell in the top bar says Sound on (phone app bar; next to the logo on wider screens) | PASS |
| The store is open, so the screen is kept awake and the live connection stays open | PASS |
| The first tap anywhere turns the sound on, and the line goes away | PASS |
| An order that is waiting rings, repeating, as before | PASS |
| After a reload, the first tap turns it on again; opening the order stops the alarm | PASS |
| A new order rings, with no Start shift | PASS |
| The bell turns the sound off, and the alarm stops | PASS |
| Sound off is remembered after a reload, and then no line asks for a tap | PASS |
| Turning the bell on plays a test tone, and the waiting order rings again | PASS |
| Store closed: no "Tap anywhere" line and the screen is not kept awake | PASS |
| Turning the store on turns the sound on and keeps the screen awake | PASS |

![Before the first tap](test-screenshots/v1.2.0/G1_before_tap.jpg)
![The bell on a phone](test-screenshots/v1.2.0/G2_phone_bell.jpg)

## Safety step: if a compressed file fails

The app's files have Brotli copies that the server sends to browsers that accept them. If one ever fails to load or decode, the app now switches by itself to the normal files:

- Every app file has a second address, `v1.2.0/plain/…`, that always sends the normal file. Because the address is new, a broken copy that a browser has kept (for up to a year) is never used again.
- The first time a compressed file fails, the page reloads once from `plain/`. Once that has worked, this browser stays on `plain/` for this version. The next version starts fresh with the compressed files.
- If a page's code that loads later fails (for example Privacy), that page reloads once from `plain/`.
- If the plain files fail too, it shows "FattaFat is taking too long to open" with **Try again**. It never reloads in a loop.
- A slow start is not treated as broken: after 30 seconds it shows Try again, and Try again uses the plain files.

Tested with Apache serving a copy of the build, broken on purpose:

| Check | Result |
|---|---|
| Working server: opens from the compressed files, no reload, no `plain/` requests | PASS |
| `check.html`: "Everything works. All files are sent compressed (Brotli)." | PASS |
| `curl`: `main.dart.js` comes as Brotli, `plain/main.dart.js` does not | PASS |
| Broken `main.dart.js.br`: the app still opens (one reload, about 0.7 s), from `plain/` | PASS |
| Broken CanvasKit `.wasm.br`: the app still opens, from `plain/` | PASS |
| Broken icon font `.ttf.br`: the app still opens from `plain/`, and the icons show | PASS |
| After each: the browser keeps `plain/`, and the next visit opens without a reload | PASS |
| Broken code for a page opened later (Privacy): that page reloads once from `plain/` and opens | PASS |
| `.br` sent without the Content-Encoding header: the app still opens, from `plain/`, with icons | PASS |
| `check.html` on a broken server says so, and that the app still opens | PASS |
| Both copies broken: one reload, then Try again, no loop | PASS |

At start the app loads only one JSON file (`FontManifest.json`), and it is too small to have a Brotli copy, so there is no compressed JSON to break there.

**The same zip on the test and the live subdomain.** Nothing in the zip names a domain. All app files use relative addresses, tracking links use whatever address the admin is on, and both subdomains use the same Supabase project. The link preview tags (`og:url`, `og:image`) would carry the site address only if the repository variable `SITE_URL` were set. It is not set, so in the published zip they are `/` and `/og.png`, the same on both subdomains. The zip published on GitHub was served unchanged and passed the safety and smoke tests.

The test subdomain uses the same database as the live one. Orders placed there are real orders, and admin changes there change the live shop.

![Broken main.dart.js.br: the app opened](test-screenshots/v1.2.0/S1_broken_br_opens.jpg)
![.br without Content-Encoding: the app opened](test-screenshots/v1.2.0/S2_no_header_opens.jpg)

## Part H: full test before release

### Database update

`supabase/migrations/20261224000000_v1_2.sql` ran on the live project in one transaction. Before and after: 15 orders (the owner's 6 real orders, FF-0005 to FF-0013, plus 9 test orders), 6 shops, 14 items, 4 shop types, 2 photos and the same settings. Nothing was removed. Checked on the live database afterwards:

- The order limit is 100, and the store and shop hours are unchanged.
- `find_order` with the right order number ("ff 5") and phone returns the tracking link. A wrong phone returns "not found" and nothing else.
- Visitors who aren't signed in can't call `report_not_received` or `resolve_not_received`. A visitor who didn't place the order gets `CANNOT_REPORT`, and the order is not changed.
- `place_order` on the live database, inside a transaction that was then rolled back: 60 of one item is accepted, 100 is accepted, 101 is refused. With an admin limit of 10, 10 is accepted and 11 is refused. Nothing was kept.

### Speed (final build, same method as Part A, median of 3)

| | v1.1.0 | v1.2.0 |
|---|---|---|
| First visit: real shops on screen | 4.5 s | **1.0 s** |
| First visit: app usable | 4.5 s | **3.0 s** |
| Second visit: app usable | 4.1 s | **1.3 s** |
| Second visit: downloaded | 3,086 KB | **27 KB** |
| 4× slower CPU: first visit usable | 5.5 s | **4.3 s** |
| 4× slower CPU: second visit usable | 5.2 s | **2.4 s** |

### Checklist

| Check | Result | Where |
|---|---|---|
| Speed before and after | PASS | above |
| One browser: v1.0.0 → v1.1.0 → v1.2.0, every icon shows | PASS | upgrade test (screenshots checked) |
| An order needs only location, name, phone and address | PASS | Part B suite |
| Find my order works on another device, and a wrong phone shows nothing | PASS | Part B suite, and the live database |
| 3 + 2 items under two chips: 5 in the cart, right total | PASS | Part D suite |
| 60 of one item can be ordered, and the admin limit works | PASS | Part D suite, and the live database |
| 1280, 1366, 1600 and 1920 px with 1, 3 and 10 items: Checkout visible, footer not covered | PASS | Part D suite |
| 0, 1 and 4 active orders: the hero stays in place | PASS | Part E suite |
| A new type shows on Home at once, before it has any shop | PASS | new test: shows in about 0.4 s without a reload, and says it is coming soon |
| Add type, shop, section and item on a phone (390 px) and a computer (1280 px) | PASS | Part C suite |
| "I didn't get it" rings, and both ways of closing it work | PASS | Part F suite |
| A new order rings after sign in, without Start shift | PASS | Part G suite |
| Every footer link opens a real page | PASS | Part E suite |
| Customer and admin open together (live updates in both directions) | PASS | Part F suite, v1.1 live suites |
| Broken or unlabelled compressed files: the app still opens | PASS | safety suite |
| Earlier tests (v1.0 and v1.1 suites, 19 in all) and 30 unit tests | PASS | |

One older test, the slow-network keyboard test, uses the real store, which is closed at night in Pakistan, and it was written before the new checkout. Its loading part passes; its ordering part is covered by the Part B suite.

![A new type on Home without a reload](test-screenshots/v1.2.0/H1_new_type_live.jpg)
