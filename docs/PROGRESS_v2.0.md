# FattaFat v2.0.0: progress

Steps from the owner's v2.0 request. Each finished step is committed and pushed.

- [x] 1. Spec and pictures in the repo, CLAUDE.md updated. Test database built with every migration
  (`tool/testdb`, see its README). Part 1 ran there in one transaction without errors.
  The published v1.5.0 zip placed an order on the test database before part 1 (FF-0003) and after it (FF-0004).
  Orders the old site makes between part 1 and part 2 have no shop row until part 2 runs `backfill_order_stores()`,
  so the v2.0 screens must show such orders from `orders` alone.
- [x] 2. Shop location, radius and fee, the Rates page, the free map.
  Admin Rates page (menu and Dashboard button) with live examples from `preview_rates`; fee bands left the admin.
  Shop form: pin with its circle and the city circle, radius (empty = city radius), extra fee, road distance to
  the office and a warning outside the city (`location_check`); "Location not set" in the shop list.
  The location picker checks the city with `location_check`. Every map is now OpenFreeMap vector tiles drawn by
  MapLibre GL JS 5 (BSD), shipped in `assets/maplibre/` and loaded only when a map opens (about 280 KB gzip).
  On a 4x slowed phone it pans at 37 frames a second. `flutter_map` is removed. A map that doesn't load says
  "The map didn't load" with Try again and Call us. Test: `tool/testdb/tests/t21_step2.js`, 16 of 16 passed.
- [x] 3. New Home, item sheet, all items page, search
  - Home: three-slide hero (6 s, Pause/Play, dots, swipe, arrow keys, waits on hover, focus, touch,
    hidden tab, off screen; never moves with reduced motion; all slides one height), location bar on
    phones and outlined location button on computers, three services, search, chips, Popular near you
    (falls back to Items near you), Deals, shops from nearby_shops with each shop's own fee, "No shop
    delivers to this location yet" with Change location and Call us, How it works under the shops on
    computers. The 3,000-item preload is gone: search and rows use find_items.
  - Item sheet at /item/<id>: bottom sheet on phones, dialog on computers, over the bottom bar.
    Back closes it, a refresh keeps it, a gone item offers the shop or Home. Order now adds and opens
    the cart (Your order comes in step 4).
  - /items: search, All/Popular/Deals, categories, 24 at a time with Show more, scroll kept on Back.
  - Shop page: a row opens the item sheet, deals show the old price, a shop outside the saved
    location says "This shop doesn't deliver to your location" and Add is off.
  - web/index.html paints hero slide 1, the location bar and services exactly like the app
    (compared pixel by pixel at 390 and 1366).
  - Test: tool/testdb/tests/t22_step3.js, 32/32 on the test database; t21 still 16/16;
    flutter test 43/43.
- [x] 4. Your order on one page, orders from two shops through tracking, My orders, admin and reports
  - Your order at /order (/cart and /checkout lead there): items by shop, Deliver to, House, street or shop,
    Nearby landmark, Your details (a returning customer sees one card with Change), Order for someone else,
    note, payment with Items, Delivery x km, Second shop and Total from shop_quote (shimmers while it loads,
    Place order waits), Place order, Need help? Call us. Missing fields scroll to the first one. Each
    create_order refusal has its own sentence; a shop out of range shows under that shop with Remove its
    items; PRICE_CHANGED shows the new total once and the next tap orders at it.
  - Cart: up to max_shops shops; one too many asks to remove the shop added first (Remove / Keep); shops too
    far apart are refused through shop_quote when a location is set; "Second shop adds Rs 60 to delivery"
    is said once per device. A v1.5 cart opens under its shop.
  - Phones: "2 items, Rs 1,350, View order" bar on every page but Your order; bottom navigation is Home and
    My orders, as in the picture. Computers: Home, My orders, Your order; the shop page panel groups by
    shop and its button opens Your order. The HTML first screen matches.
  - Tracking: each shop shows Preparing or Picked up; a shop that couldn't deliver has its items crossed out
    with the reason, and the new total. My orders shows both names; Order again restores every shop's
    available items and says how many are gone.
  - Admin order: items by shop, "<shop> can't deliver" with a reason (cancel_order_store) while placed or
    confirmed and more than one shop is left, distances and how the fee was worked out, Copy for rider by
    shop. The shop filter and shop delete checks include two-shop orders. order_admin rows already exist,
    so the admin saves update them (upsert). Reports read item_sales, which splits by shop in the database.
  - Test: tool/testdb/tests/t23_step4.js on the test database; flutter test 46/46.
- [x] 5. Rider bulao, errand money steps, rider link
  - /rider (deferred): Send a parcel and Buy for me tabs, /rider?for=parcel|errand opens the right one and
    switching keeps what was typed. Parcel: what, pick-up pin (its own map title), address, sender, deliver
    to, receiver, "I am the sender/receiver", who pays, the rules line. Buy for me: list, Any shop or a pin,
    the most to spend with the Rates numbers, payment first note, "You pay at most", the receipt sentence.
    Fee from point_quote, order from create_order; each refusal has its sentence.
  - Confirmed page, My orders and tracking: Rider confirmed / Picked up / Items bought, Waiting for payment,
    Payment received, the receipt price and photo, "You pay at most" before buying.
  - /rider-job/<token> (deferred, outside the shell, no admin code, noindex and no-referrer in the page and
    in .htaccess): pick-up cards with Picked, Undo for 10 s then "Not picked", Map only with a pin, the cash
    box, Delivered asks once, Buy for me with "I bought it", receipt photo under 1 MB with a retry and
    "Save the price without the photo"; taps without internet stay "Not sent yet" and are sent when back
    online; refreshes every 15 s and when the tab returns; done, cancelled and wrong links have their pages.
  - Admin: kind label and filter, Rider card (earlier riders suggested, WhatsApp, Copy link, Change rider,
    live progress), errand money (most to spend, Received, receipt price, office cash, cash returned,
    "The customer didn't take it" with the loss and "Payment first next time"), Return Rs X after a cancel.
    Alerts say New parcel / New errand; phone orders make no alert.
  - Test: tool/testdb/tests/t24_step5.js on the test database, including what the public key can't read.
- [x] 6. Call strip, floating button, phone orders, items from a CSV file
  - Customer: call strip on Home, yellow Call button on phone pages (not on Your order or Rider bulao) with a
    Call / WhatsApp sheet, red number in the computer top bar, "Or order by phone" under errors, tab titles,
    footer links Send a parcel and Buy for me. Every Call and WhatsApp tap is counted by screen.
  - Admin: Phone order (shop items, parcel, buy for me; known number fills in; pin or fee by hand; starts
    Confirmed, no alert), item Old price and Live/Draft, Drafts filter with Publish, Add from a file (CSV with
    sample, preview, mistakes download, drafts, Publish all), Reports with losses, orders by kind and call taps.
  - supabase/clean_start.sql also clears customer flags, call taps and receipt photos.
  - Test: tool/testdb/tests/t25_step6.js 54/54 on the test database; flutter test 55/55.
- [x] 7. Every check on phone and computer sizes, all older tests
  - New check suites on the test database: t26a_checks.js (customer: hero, 0/40 shops, 2,000 items, Rs 1 and
    Rs 100,000, radius, search, item sheet, same fee everywhere, lost answer, double tap, 3 taps for a returning
    customer, every refusal), t26b_checks.js (Rates, shop pin, CSV, phone orders, number change, floating
    button at 360 px, map refused/failed, reports against a hand count, customer + admin + rider together),
    t26c_checks.js (parcel and errand money, receipt photo retry, give back, two-shop rider link, keyboard
    only, unnamed buttons, 200% text).
  - Fixed: keyboard and screen-reader focus on hero dots, service tiles, item cards, quantity, chips and
    buttons; item cards no longer leave an unnamed button; the minimum-order message uses fresh settings; the
    floating Call button on the shop page; a map that can't load no longer reloads the whole app (shows "The
    map didn't load" with Try again); the rider keeps a receipt photo after "Save the price without the photo".
  - Results: t21 16, t22 32, t23 41, t24 77, t25 54, t26a 83, t26b 45, t26c 47, v1.5 alerts 38, all passing;
    flutter test 55/55.
- [x] 8. Own code review
  - Database: every function the public key or a customer can run checked; admin-only fields (phone order,
    fee by hand) refused for customers; customers read no rider pay, rider links, flags, taps, drafts or other
    people's orders; tracking shows no phones or rider details; call taps only add to fixed counters.
  - Indexes cover every new lookup; retries are safe (client_ref for orders and phone orders, the same CSV
    twice); loading, error and empty states checked on each new screen.
  - Fixed: the contact number was also written in the app for the moment before settings load. Now it comes
    only from the database and is remembered on the device; with no number known, call buttons hide
    (tool/testdb/tests/t27_contact.js).
- [x] 9. Part 1 on the live database, once (not part 2)
  - Run once in one transaction: the 2 existing orders got their shop link; shops, items, categories, orders
    and settings unchanged; the v1.5 functions stay until part 2.
- [x] 10. Version 2.0.0, merge to main, GitHub release, test the published zip
  - https://github.com/aashirjamilpwhservices-commits/fattafat/releases/tag/v2.0.0 (fattafat-web-v2.0.0.zip),
    built with the ADMIN_PATH secret.
  - The published zip itself, served by Apache with its .htaccess, on the test database: t26a 83, t26c
    parcel/errand/rider link 23, t22 32, t27 4, all passing; /admin is not the admin panel; no secret key in it.
- [x] Part 2 on the live database, after the owner wrote "live" (check.html: everything works)
  - Run once in one transaction: the old place_order and delivery_quote are gone; the v2.0 functions answer
    (store open, parcel fee, location check). Orders unchanged (2).
