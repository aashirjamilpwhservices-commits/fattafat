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
- [ ] 3. New Home, item sheet, all items page, search
- [ ] 4. Your order on one page, orders from two shops through tracking, My orders, admin and reports
- [ ] 5. Rider bulao, errand money steps, rider link
- [ ] 6. Call strip, floating button, phone orders, items from a CSV file
- [ ] 7. Every check on phone and computer sizes, all older tests
- [ ] 8. Own code review
- [ ] 9. Part 1 on the live database, once (not part 2)
- [ ] 10. Version 2.0.0, merge to main, GitHub release, test the published zip
