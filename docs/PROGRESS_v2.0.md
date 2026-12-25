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
- [ ] 4. Your order on one page, orders from two shops through tracking, My orders, admin and reports
- [ ] 5. Rider bulao, errand money steps, rider link
- [ ] 6. Call strip, floating button, phone orders, items from a CSV file
- [ ] 7. Every check on phone and computer sizes, all older tests
- [ ] 8. Own code review
- [ ] 9. Part 1 on the live database, once (not part 2)
- [ ] 10. Version 2.0.0, merge to main, GitHub release, test the published zip
