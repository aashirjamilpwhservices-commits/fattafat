# FattaFat v1.3.0 test report

Tests follow `FATTAFAT_V1.3.md`. Unless a line says otherwise, a test ran in headless Chromium against the release build, served by Apache with the release `.htaccess`. Every request to the database was answered by a local copy of test rows, so no live data was read or changed. Test names start with "Autotest". Where a customer and the admin had to see each other's changes, both pages ran at the same time on one shared copy of the data, which sends live updates the way the app expects them.

The real admin address appears nowhere in this report. The address tests used a made-up test address.

## Database update

`supabase/migrations/20261228000000_v1_3.sql` was run once on the live database at the start (step 1). It keeps all data. The live v1.2.0 site kept working after it.

## Section 19: every screen at 360, 768, 1280 and 1920 px

Every customer and admin screen (22 screens) was opened at 360 × 780, 768 × 1024, 1280 × 800 and 1920 × 1080. Each was taken three ways: with normal content; with extreme content (60-letter names, Rs 999,999, no photos, 40 items); and with empty lists. That is 264 screenshots. Each one was looked at, and these were corrected:

| Seen | Corrected |
|---|---|
| A long item name in the side cart pushed the price out | The name stops at two lines with "…" |
| Home stayed highlighted in the top menu on Privacy and on the page-not-found page | Nothing is highlighted there |
| A missing shop or shop type in admin said "We couldn't find this order" | "We couldn't find this shop. It may have been deleted." and the same for a shop type |
| Dashboard live orders at 768 and 1280 px cut the customer's name ("Test Cu…") and the "Out for delivery" chip | The time moved under the shop line, so the name and chip fit; "Mark delivered" is never cut |
| A delete button with a 60-letter name broke into two cramped lines inside the button | Delete buttons and menu entries stay on one line and end with "…"; the full name is in the dialog's title |

The contact sheets are in `docs/test-screenshots/v1.3.0/`: `sheet_normal_NN.jpg`, `sheet_extreme_NN.jpg` and `sheet_empty_NN.jpg`, taken with the final build.

Left as it is, on purpose: the Delivery area and Settings forms keep a readable column on wide screens instead of stretching, and the new order banner covers the page title for its 8 seconds without moving the page, as section 4 asks.

## Checks

| Check | Result |
|---|---|
| Forgot your order number opens WhatsApp with the right message | Pass. Without a phone: "I forgot my order number. Please send me my tracking link." With one: "…My phone number is 0300 1234567. Please send me…" to the contact number from Settings |
| "Tracking link not sent" shows until the link is sent | Pass: after Send tracking link, WhatsApp opens with the message, the line becomes "Tracking link sent Today, 5:13 PM", and Send out becomes the main button |
| Admin search finds an old order by phone in any format, by number and by name | Pass: 03155706348, +92 315 5706348, 0315-5706348, "8", "ff-0008" and the name in small letters all find it |
| An order for yourself is exactly as before | Pass: no receiver values are sent |
| An order for someone else | Pass. The admin sees "Ordered by" and "Receiver" with a Call button each, and a "For someone else" badge. The rider text says "Give to: Autotest Receiver" with the receiver's phone. Tracking shows neither name |
| Breadcrumbs on every customer page except Home; a 60-letter shop name on one line at 360 px | Pass: on phones "‹ Autotest PWH Garments and Ladies Suits Ho…" |
| Cart panel height while scrolling | Pass, see below |
| The same at 125% and 150% zoom | Pass, see below |
| A garments shop shows no knife and fork, and no customer text says "food" | Pass: shop, cart and items show the hanger symbol; no customer text contains "food" |
| A new order among older ones: on top, the only filled red card, pulses | Pass (step 4) |
| Orders matches the design; filters on one row at 360, 768, 1366 and 1920 px; first order visible at 1366 × 768 | Pass |
| Status and date filters alone and together, counts, Back and refresh | Pass (step 4); refresh keeps `?status=delivered` also at a custom address |
| Statuses can be told apart in black and white | Pass: every status has its own symbol and word |
| Dashboard matches the design at 375, 768, 1280 and 1920 px; live orders visible at 1280 × 720 | Pass after the row fix above |
| Live orders with 0, 1, 6 and 30 orders in one status | Pass: 30 confirmed shows "All 30, New 0, Confirmed 30", 8 rows, then "See all 30 orders"; the New chip says "No new orders" |
| Undo after Send out and Mark delivered | Pass: the status goes back for the admin and on the customer's tracking page |
| An order confirmed yesterday | Pass: "Since yesterday" on the row and "1 order still open from yesterday" in Needs attention |
| Home with 0, 1 and 10 past orders is the same page; Order again only in My orders | Pass: the page text is identical; My orders shows Order again |
| The order bar | Pass: shows with an active order, stays closed after closing, after a status change and after a refresh, and comes back for a new order ("2 orders in progress") |
| My orders, footer, shop page and buttons match the customer design | Pass (step 3 and section 19) |
| Button, chip and menu sizes; 48 px touch area on phones | Pass (step 2) |
| Wide, tall and square photos and a transparent logo | Pass. Each upload opens fitted whole in the square and is saved as a 1200 × 1200 WebP. The test images have a circle in the middle, and it stays round in every saved file. The gaps are filled with the edge colour, and with white behind the transparent logo |
| The footer loads no map picture; radius, hours and types follow the settings | Pass (step 3) |
| Screenshots of section 19 in this report | Yes, above |
| Every row of section 20 changed; search for restaurant, food, menu, browser, hub and section | Pass. Only correct uses remain: the Restaurants type, "Add restaurant" for that type, and an admin-only tip that names a browser |
| Shimmer matches the layout and doesn't show for live updates | Pass (step 2) |
| Log in with 5 old orders waiting: silence | Pass |
| The new order banner leaves after 8 s and returns only for the next new order | Pass |
| The red count on Orders after a new order, a confirm and a cancel, on computer and phone | Pass: 2, then 1, then gone, on both |
| Store on: three short beeps; new order: one tone; nothing repeats | Pass: one 0.9 s sound for the store, one 3 s tone for new orders, nothing in the next 45 s |
| Cancel while Placed, live for the admin; refused after Confirm | Pass: the admin's list updated without a refresh; a confirmed order shows no Cancel button |
| Items lists every shop's items with the right filters and counts | Pass |
| Price, availability and Edit from the list | Pass |
| Every delete button and dialog names the thing, 60-letter name on a phone | Pass after the fix above |
| A shop with only past orders is deleted; its orders stay | Pass: the shop is gone and its cancelled order still shows the shop's name |
| The three shop delete dialogs, switching live | Pass. No orders: "This shop has no orders yet. Its 1 category and 1 item will be deleted too." Past orders: "This shop has 1 past order: 1 cancelled. It stays in your reports…" with Hide from app. In progress: "3 orders are in progress: FF-0005, FF-0006, FF-0007. Finish or cancel them first." When an order arrived while the first dialog was open, it switched by itself to "1 order is in progress: FF-0020" |
| A shop with an order in progress, and a type with shops, are refused | Pass: "Bakeries has 1 shop. Move or delete it first." with See shops |
| Delivered and cancelled orders can be deleted, one or many; orders in progress can't | Pass. One: "Delete FF-0008 for good? Its Rs 1,200 also leaves your sales and profit reports." Many: "Delete 2 orders for good? Their Rs 1,200 also leave…" (the cancelled one was never a sale). An order in progress shows "Finish or cancel this order first" in its menu |
| A customer can be deleted with their orders, not while one is in progress | Pass |
| With ADMIN_PATH set, the panel opens there and survives a refresh; `/admin` shows page not found | Pass with a test address; the panel page has `noindex, nofollow` |
| The real admin address appears nowhere | Pass: the value isn't known to the code, and the workflow reads it only from a secret, hidden in the logs |
| Older tests pass | Pass: 30 of 30 |

### Cart panel height

The height of the cart panel was recorded 50 times while scrolling slowly to the bottom and back. This was done for a shop with 2 items and one with 40, with 1, 2, 5 and 20 items in the cart, at 1366 × 768, 1600 × 830 and 1920 × 1080. Carts with 5 items were also tried at 125% and 150% zoom.

- The height never changed while scrolling, in any case. It only depends on the cart: 445 px with 1 item, 582 px with 2. With more items, the list scrolls inside the panel: 607 px at 1366 × 768, 669 px at 1600 × 830 and 919 px at 1920 × 1080.
- Checkout was never below the screen, and the panel never covered the footer.
- On the 2-item shop, at the end of the page, the whole panel moves up with the page and the footer follows with its gap. Two readings looked shorter there, but the screenshots show that was the panel's title passing under the top bar.
- Where the window is too low for two full items (150% zoom, and 125% at 1366 and 1600 px), the panel isn't shown and the View cart bar is used, as the rule says.

## Section 22: ready for launch

| Check | Result |
|---|---|
| A first-time customer on a phone, Home to Order placed | Pass. With the location set: 5 typed fields when ordering for someone else (name, phone, receiver's name, receiver's phone, address) and 2 taps (the switch and Place order). For yourself: name, phone and address, and one tap. The address is filled in from the map when it can be, and nothing else is asked |
| Every button and link does something | Covered by the tests in this report and those in steps 3 and 4. Not every link was clicked one by one in this final round |
| Internet off, slow and back again | Pass at checkout: "Your internet dropped. Tap Try again. Your order won't be sent twice." with "Reconnecting…". The details stay filled in. Try again sent the same order reference and made exactly one order. Home, shop, tracking and admin Orders were tested this way for v1.2.0 and not again in this round |
| Refresh, Back and links opened directly | Pass for the pages tested; refresh keeps filters and the admin address |
| Two customers and one admin at the same time | Pass. One customer and the admin together: a new order, a confirm, Send out with Undo, and a customer cancel all showed on the other side without a refresh. Then two customers and the admin together: the admin confirmed one order and cancelled the other, and each customer's tracking page changed by itself (Confirmed; "Your order FF-0032 was cancelled") |
| Chrome, Edge, Firefox and WebKit, no console errors | Chromium only (Chrome and Edge use the same engine). Firefox and WebKit couldn't be installed here. No console errors, except the browser's own line when the server refuses an old sign-in, which the app then handles |
| Another customer can't see, change or cancel an order that isn't theirs; nobody without the admin role reads admin data | Pass. On the live database, a visitor without a sign-in was refused for orders, order items, reviews, customers and all reports, and for changing an order, deleting a shop and deleting orders. The rules in the database limit orders and cancelling to the order's own customer or the admin |
| First visit on 4G isn't slower than v1.2.0 | Pass. 4 Mbps, 150 ms latency, 4× slower CPU, median of 6 runs: v1.2.0 8.59 s, v1.3.0 8.60 s to usable. Downloaded: 2,575 KB before, 2,593 KB after |
| No sample, test or placeholder text in the code | Pass |

### A phone that used the app before the clean start

Tested before the clean start with a browser that had an expired sign-in, a cart from a shop that no longer exists, and an old tracking link.

- The refused sign-in didn't stop the app.
- Home showed the shops.
- The cart was emptied with "This shop is no longer available". This was added in this round.
- The old link showed "We couldn't find this order" with Call us and WhatsApp us.

### The same phone after the real clean start

A browser used the live app before the clean start: it placed an Autotest order (so it had a real sign-in), kept the order link, and had an item in its cart. After the clean start it opened the published v1.3.0 zip with no console errors. Home showed "This shop is no longer available" and "Shops are coming soon", the cart was empty, and the old order link showed "We couldn't find this order".

## The published zip

The zip from the v1.3.0 GitHub release was downloaded, unpacked into an empty folder, served with Apache and used against the live database.

- check.html: "Everything works. All files are sent compressed (Brotli)." App folder v1.3.0/.
- The app files are cached for a year and index.html is never cached.
- Home opened in about 5.5 s with the live shops and no console errors.
- A real order: shop page, Add, View cart, Checkout, Place order showed "Order placed, FF-0086". Then the customer cancelled it from My orders.
- Refreshing a shop page or a tracking page keeps the page. An unknown address shows "We couldn't find this page" and a bad tracking link shows "We couldn't find this order".
- /admin shows the admin sign-in. The release was built with /admin because ADMIN_PATH is saved as a variable, not a secret. The workflow warned about this, as designed.

## Clean start

`supabase/clean_start.sql` was run once against the live database, after the release.

| | Before | After |
|---|---|---|
| Orders | 18 | 0 |
| Order items | 22 | 0 |
| Order costs (order_admin) | 2 | 0 |
| Reviews | 1 | 0 |
| Shops | 6 | 0 |
| Categories | 10 | 0 |
| Items | 15 | 0 |
| Find my order tries | 3 | 0 |
| Users | 68 (1 admin, 66 anonymous customer sign-ins, 1 old customer account) | 1 (the admin) |

- Settings, delivery areas, delivery fees and the 3 shop types are exactly the same as before.
- The order counter restarts, so the next order is FF-0001.
- The admin account is still confirmed, not blocked, has its password and the admin role. Signing in with it was not tried, because the password isn't known here.
- The 3 photos in the storage bucket `images` were not deleted. Only an admin sign-in or the secret key can delete them, and neither is used here.
- `supabase/seed_sample.sql` was removed so the old sample shops can't come back.
- With no data: Home says "Shops are coming soon", the cart, My orders and the admin sign-in look right at phone and desktop size, and an old shop link shows "We couldn't find this shop".

## Not tested

- Firefox, WebKit (Safari) and real phones.
- The release workflow reading the secret: the owner saved ADMIN_PATH as a variable, so the secret path has not run yet.
- Admin sign-in after the clean start (the password isn't known here).
