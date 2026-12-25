# FattaFat v2.0.0: progress

Steps from the owner's v2.0 request. Each finished step is committed and pushed.

- [x] 1. Spec and pictures in the repo, CLAUDE.md updated. Test database built with every migration
  (`tool/testdb`, see its README). Part 1 ran there in one transaction without errors.
  The published v1.5.0 zip placed an order on the test database before part 1 (FF-0003) and after it (FF-0004).
  Orders the old site makes between part 1 and part 2 have no shop row until part 2 runs `backfill_order_stores()`,
  so the v2.0 screens must show such orders from `orders` alone.
- [ ] 2. Shop location, radius and fee, the Rates page, the free map
- [ ] 3. New Home, item sheet, all items page, search
- [ ] 4. Your order on one page, orders from two shops through tracking, My orders, admin and reports
- [ ] 5. Rider bulao, errand money steps, rider link
- [ ] 6. Call strip, floating button, phone orders, items from a CSV file
- [ ] 7. Every check on phone and computer sizes, all older tests
- [ ] 8. Own code review
- [ ] 9. Part 1 on the live database, once (not part 2)
- [ ] 10. Version 2.0.0, merge to main, GitHub release, test the published zip
