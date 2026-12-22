# FattaFat v1.1.0 test report

Tested on 22 December 2026 (Pakistan time). Every line marked **Pass** was run by an automated test on the real built app (`flutter build web --release`, served locally) in headless Chromium. Nothing here is marked passed without running it.

## How it was tested

- **Real database:** the live Supabase project, using orders named "Autotest…". Each test deletes its own Autotest orders afterwards. The owner's 6 real orders (FF-0005 to FF-0009 and FF-0013), 4 shops and 8 menu items were checked after every run and were never changed.
- **Two browsers at once:** a customer browser and a second side that changes the order with the same database updates the admin panel sends (real database), plus an admin browser on a test harness that answers like Supabase and pushes Realtime messages (mock).
- **No real admin user was created.** Making a temporary admin account in the live project was refused as too risky, so admin screens were tested on the harness, with the same app code.
- **Email codes:** Supabase's built-in email sender can't reach real customers (see "What a person must check"). The two sign-in calls were answered by the test; everything around them (attaching orders, wrong code, resend timer, send failure, signed-in view, sign out) ran in the app and the database.
- **Database rules:** checked with SQL as the customer roles inside a transaction that is rolled back, so no data was written.

## Results

| Suite | What it covers | Data | Result |
|---|---|---|---|
| Unit tests (`flutter test`) | Formatters, distance fee, admin comparisons, last 7 days | none | 27/27 pass |
| `flutter analyze` | Code check | none | No issues |
| Accounts rules (SQL) | Who can see and review which orders | real, rolled back | 10/10 pass |
| t_b1 | Location picker, fee, checkout with map | real | 14/14 pass |
| t_b2 | Radius and rider switch, map blocked, location refused | real (settings restored) | 8/8 pass |
| t_b3 | Delivery area, Shop types, order detail map (admin) | mock | 16/16 pass |
| t_b4 | Item units at 320 px | mock | 4/4 pass |
| t_c1 | Live order updates and sounds, customer and admin together | real | 13/13 pass |
| t_c2 | Admin live updates, alarm, one sound per change, reconnect | mock | 11/11 pass |
| t_c3 | Edit conflicts, live price in cart, hidden tabs | mock | 6/6 pass |
| t_d1 | Delivery confirm, reviews, refusals, staff review privacy | real | 19/19 pass |
| t_d2 | Admin order detail, staff review, Reviews screen, CSV | mock | 12/12 pass |
| t_e1 | New Home: picks, search, type chips, active order, Order again, footer | real | 13/13 pass |
| t_f1 | Guest and email checkout, adding an email later, sign-in dialog | real | 22/22 pass |
| t_f2 | Signed-in customer, My account, sign out | mock | 11/11 pass |
| t_g1 | Closed Home, new shop type appears live | mock | 7/7 pass |
| t_slow | Fast 3G load and keyboard order at checkout | real (read only) | splash in 0.2 s, ready in 18.8 s, Tab order correct |
| t_guard | First-load size, admin code kept out of customer pages | none | see Loading |
| t_public | Public tracking link shows no personal details | real (read only) | pass |

The final run of the mock suites, t_b1, t_b2, t_b4, t_slow, t_guard and t_public used the release build. t_c1, t_d1, t_e1 and t_f1 place real orders, so they need the store open (until 10:00 PM). They last passed earlier the same day. After that, three things changed: Home shows shops as closed while FattaFat is closed, checkout errors scroll into view, and keyboard order and screen reader grouping were fixed. Those changes are covered by t_b1, t_f2 and t_g1, which passed afterwards. In t_b1, the server refused the after-hours order with `STORE_CLOSED`, and the message with the opening hours scrolled into view.

## Checklist from FATTAFAT_V1.1.md section 13

**Loading**

| Check | Result | Test |
|---|---|---|
| The zip's `.htaccess` has the wasm lines, and the workflow fails without them | Pass | release workflow and `tool/slim_build.sh` both stop the build without them |
| First-load size hasn't grown noticeably | Pass: 3,988 KB in v1.0.0, 4,077 KB now (+2%, gzip, same files). The browser measured 3.20 MB on the wire. Unused Font Awesome styles removed (216 KB) | t_guard, size comparison |

**Map and radius**

| Check | Result | Test |
|---|---|---|
| Pin inside the radius can order, just outside can't, even calling the database directly | Pass | t_b2, t_b1; server check in `place_order` |
| Rider off stops orders and shows the message | Pass | t_b2, t_c1 |
| The fee is the same in picker, cart, checkout and order | Pass | t_b1 |
| Ordering works with location refused and with the map blocked | Pass | t_b2 |
| OpenStreetMap credit on every map | Pass | t_b1, t_b3 |

**Live updates and sound**

| Check | Result | Test |
|---|---|---|
| Every change appears on the other side within 2 s | Pass: 0.8 to 1.9 s | t_c1, t_c2, t_e1, t_d1 |
| Price, availability, radius or store change shows on an open customer page | Pass | t_c1, t_c3, t_e1, t_g1 |
| Two admin devices stay in sync | Pass (rider switched off on another device appears on the Dashboard) | t_c2 |
| One sound per change, none for old changes after reload | Pass | t_c1, t_c2 |
| After the internet drops and returns, both sides catch up | Pass | t_c2, t_c3 |
| A half-filled form isn't cleared by an update | Pass (edit conflict warning, no overwrite) | t_c3 |

**Delivery and reviews**

| Check | Result | Test |
|---|---|---|
| Only the order's own customer can confirm or review it | Pass | t_d1, accounts SQL |
| A second review on the same order is refused | Pass | t_d1 |
| The staff review never reaches a customer (network checked) | Pass: 8 responses, 0 leaks | t_d1 |

**Accounts**

| Check | Result | Test |
|---|---|---|
| The site opens and an order can be placed with no login shown | Pass | t_f1 |
| Guest order on a computer, sign in there, then on a phone: the order is there | Pass for everything but the real email: the guest orders get the email before the code is checked (t_f1); a signed-in customer sees orders by email from another device (t_f2, accounts SQL). Receiving the code by email needs SMTP | t_f1, t_f2, SQL |
| One customer can't see another's orders or profile | Pass | accounts SQL, t_f2, t_d1 |
| Sign-out clears personal details from the browser | Pass | t_f2 |
| A new visitor sees no Sign in or My account in the top bar; My account appears after the first order | Pass | t_f1 |
| Guest is preselected, an order needs no account | Pass | t_f1 |
| Order with email: it appears for that email, and on a second device after signing in | Pass (as above) | t_f1, t_f2 |
| If the email service is down, the order is still placed | Pass | t_f1 |
| Two guest orders, then an email: both move to it and keep updating live | Pass | t_f1, accounts SQL |

**Design**

| Check | Result | Test |
|---|---|---|
| Home matches the design picture at 375 and 1440 px, open and closed | Pass | screenshots below, t_g1 |
| No grey empty image boxes | Pass | screenshots |
| Footer on every customer page except checkout, all links work | Pass | t_e1, screenshots |
| Clean-up list for every screen | Pass | screenshots at 320, 768, 1440 and 1920 px |
| A new shop type in admin appears on Home without a release | Pass: 0.8 s | t_g1 |

**Everything else**

| Check | Result | Test |
|---|---|---|
| All v1.0.0 checks still pass, new tests cover the new features | Pass, with one exception: the v1.0 order scripts weren't re-run against the live database, because they create orders without "Autotest" names. The same journey (browse, cart, checkout, order, tracking, status steps, public link) is covered by t_b1, t_c1, t_d1, t_e1 and t_f1 | all suites |
| All new screens at 320, 768 and 1440 px | Pass | width sweep |

## Problems found and fixed while testing

- Checkout errors (for example "We're closed right now") appeared under the bill, off-screen on a phone. They now scroll into view.
- When FattaFat was closed, Home still listed shops as Open. Shops now show under Opening later with the time ordering starts, and the owner's closed message replaces the tagline.
- With the keyboard, Tab hit an unlabelled group after Phone and reached Place order before Note. Both are fixed for every page with a bottom bar.
- The footer phone link, the map credit and the hero location couldn't be focused or tapped by screen readers. Fixed.
- The "How it works" footer link didn't scroll on phones. Fixed.
- Sign out didn't go Home. Fixed.

## Screenshots

Every screen at phone (375 px) and desktop (1440 px) width is in `docs/test-screenshots/v1.1.0/`. Customer names, phones and addresses in them are samples.

Customer: `01_home`, `02_shop`, `03_cart`, `04_checkout`, `05_checkout_with_email`, `06_my_orders_empty`, `07_sign_in`, `08_privacy`, `09_not_found`, `10_home_signed_in`, `11_order_confirmed`, `12_tracking`, `13_my_orders`, `14_my_account`.
Admin: `20_admin_dashboard`, `21_admin_orders`, `22_admin_order`, `23_admin_restaurants`, `24_admin_menu`, `25_admin_delivery`, `26_admin_shop_types`, `27_admin_settings`, `28_admin_customers`, `29_admin_reviews`, `30_admin_reports`.

## What a person must check

- **Sound on real phones:** the new-order alarm on the admin phone (Start shift, screen locked and unlocked), and the customer's status tones.
- **Email codes:** after SMTP is set up in Supabase, sign in on a second phone with a real email and check that the 6-digit code arrives quickly, is not in spam, and opens your orders.
- **Facebook and Instagram in-app browsers:** open the site from a Facebook post, place an order, and open a tracking link.
- **Location on a real phone:** "Use my current location" with GPS, and moving the pin with a finger.
- **Delivery on the road:** the rider's Google Maps link and "Copy for rider" on WhatsApp.
- **Hostinger:** after uploading, open `/`, `/admin` and a tracking link, and refresh each one.
