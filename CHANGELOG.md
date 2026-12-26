# Changelog

## 2.0.0 (26 Dec 2026)

A new Home, one Your order page, orders from two shops, Rider bulao for parcels and errands, a private link for riders, call orders, rates the admin sets, phone orders and items from a file.

- **New Home.** A three-slide hero (shops, Send a parcel, Buy for me), the location bar, the three services, search, category chips, Popular near you, Deals, the call strip "Call karke order karein", then the shops.
- **Items everywhere.** Each item opens a sheet with its picture, price, shop, "See full menu" and "Order now". All items has search and category filters. Search finds items and shops together.
- **One Your order page** instead of Cart and Checkout: items, location, address, your details, the fee and the total, then Place order. A returning customer orders in three taps.
- **Every shop has its own location, delivery radius and fee.** With a location, customers see only the shops that deliver there, each with its own fee. Without one, every shop shows without a fee. Shops with no pin yet use the office location, so today's shops keep working.
- **One order from two shops.** The fee for the extra shop shows before Place order. Tracking, My orders, Find my order, admin and reports show each shop, and one shop can be cancelled on its own.
- **Rider bulao.** Send a parcel (sender or receiver pays) and Buy for me (a list and the most to spend). Large amounts, or numbers the admin marks, pay first. The rider gets a private link: pick-ups in order, Call, Map, Picked with Undo, "I bought it" with the receipt price and photo, the cash to collect or give back, and Delivered. It works on a weak signal.
- **Call orders.** A yellow Call button on phone pages opens Call and WhatsApp. Computers show the number at the top. Every tap is counted in Reports.
- **Admin: Rates page** for the delivery fee, extra shop, rider pay and the parcel and errand limits, with a preview. Nothing is fixed in the app.
- **Admin: Phone order** on Orders and Dashboard, for shop items, parcels and errands. A known number fills in the name and address. It starts as Confirmed, without a sound.
- **Admin: items from a CSV file**, with a sample, a preview, a list of mistakes to download, drafts and Publish all. Items can have an old price for Deals.
- **Reports** show losses, orders by kind and call taps.
- **Free vector map** (OpenFreeMap with MapLibre). If it can't load, it says so with Try again and Call us.
- **Easier with a keyboard and a screen reader**: focus now follows on every button, chip and card.

**For the owner**

- Part 1 of the database update (`supabase/migrations/20270101000000_v2_0.sql`) has already been run. It keeps all your shops, items, photos, settings, orders and customers, and the v1.5 site keeps working with it.
- Upload `fattafat-web.zip` to Hostinger as before, then write "live". Part 2 (`20270101000001_v2_0_after_upload.sql`) is run only then: after it, only the new site can place orders.
- Then, in admin: check the Rates page, and put each shop's pin on the map in its form (with its radius, if it delivers less far than the city).
- After uploading, open `/check.html` on the site. It should say everything works.

## 1.5.0 (25 Dec 2026)

The store's messages now write themselves, "no rider" works like "closed", and the admin can get a notification for every order, also with the page closed.

- **Closed messages write themselves.** Outside the hours: "Closed now. Opens at 9:00 AM" with "Abhi orders band hain. Subah 9 baje se order karein." (Subah, Dopahar, Shaam or Raat from the time). Switched off: "Closed for now", and no time anywhere. Settings has no Closed message field any more, and the Store open switch says what it does.
- **Pages change by themselves** when the opening hour comes or a switch is used, without a refresh.
- **See shops** only scrolls to the shops. It never opens the map, also when tapped before the app has loaded.
- **No rider available** shows from the start, like closed: on Home, above the shop's items, above Checkout and above Place order. Shops stay open, the cart is kept, and nothing typed is lost. When a rider is back, checkout works again by itself and says "A rider is available again. You can order now."
- **FattaFat picks** show from the first pick, and **category filters** from the first category, in the app and on the first screen.
- **Order alerts.** Turn them on per phone or computer in Settings, "Order alerts on this device". Each device gets its own notification for a new order, a customer's cancel and "not received", with the device's own sound. A tap opens that order. Free web push, no paid service.

**For the owner**

- The database updates for this version (`supabase/migrations/20261231000000_v1_5.sql` and `20261231000001_v1_5_alert_access.sql`) have already been run, and the order alert function and its keys are set up.
- Turn alerts on on each phone and computer you use: see `docs/ORDER_ALERTS.md`. On iPhone, add FattaFat admin to the Home Screen first.
- The old Closed message text stays saved in the database but is no longer shown anywhere.
- After uploading, open `/check.html` on the site. It should say everything works.

## 1.4.0 (25 Dec 2026)

Fixes from using v1.3.0 with real shops: adding the first shop and its items is now a guided path, and every admin form keeps Save in view.

- **"Shop category" instead of "type"** everywhere in admin. The add button is named from the category: Add restaurant, Add bakery, Add garments shop.
- **A guided start.** After a new shop category, its page opens with "Now add the first … shop". After a new shop, its Items tab opens with two steps: 1. Add an item category, 2. Add an item.
- **Save always in view.** Every admin form and dialog has Cancel and Save in a bar at the bottom that never scrolls away. A mistake puts the cursor in the first wrong field and shows "Check the marked fields" beside Save.
- **Nothing typed is lost.** Leaving with unsaved changes asks "Leave without saving?". Save and add another goes back to Item name, and the item list always shows what was saved.
- **Empty shops are hidden from customers** until they have at least one available item. Admin marks them in amber: "No items yet. Customers can't see it."
- **Smaller fixes:** a moved shop opens under its new category, a warning for the same name twice, prices must be above 0, arrows that can't move look greyed out, a small "Saved" message that never covers the menu, and Shops in the phone bottom bar.
- **Customers:** phone numbers take digits only, exactly 11, in every field. Find my order also works with the receiver's number. No more "Reconnecting" bar. The location search keeps the keyboard open. "(optional)" shows once. Phones no longer show the how-it-works steps on Home, and the Home location bar has equal space at both ends.
- **Clearer words while ordering:** "Place order" shows no amount until the location is set, "You are 5.1 km away", "Open 24 hours" when a shop opens and closes at the same time, and the closed message adds the opening time by itself.

**For the owner**

- The database update for this version (`supabase/migrations/20261230000000_v1_4.sql`) has already been run.
- Your shops have no items yet, so customers won't see them until you add at least one available item to each.
- The admin address needs a repository **secret** named `ADMIN_PATH` (Settings, Secrets and variables, Actions, Secrets), not a variable.
- After uploading, open `/check.html` on the site. It should say everything works.

## 1.3.0 (24 Dec 2026)

The launch release: everything the owner found while testing v1.2.0, so every screen, sentence and button is ready for real customers.

- **Customers can cancel** an order while it is still Placed, with an optional reason. Once it is confirmed they are asked to call.
- **Order for someone else.** Checkout can take the receiver's name and phone. The admin sees both people, the rider text has the receiver, and the tracking page shows neither name.
- **Forgot your order number?** Find my order opens WhatsApp with a ready message, including the phone number when it is known.
- **Words for every shop.** No "food" or knife and fork for a garments shop: each shop shows the symbol of its type, and every sentence was rewritten in plain words.
- **Breadcrumbs** on every customer page except Home, always on one line, and a cart panel that never changes height while you scroll.
- **A calm Home, a clearer My orders and footer,** square photos that are never cut, the same button sizes everywhere, and a shimmer while pages load.
- **Admin Orders and dashboard** were redrawn: new orders stand out in red, filters fit on one row, and the dashboard shows live orders, what needs attention and the week at a glance.
- **Short sounds.** Three short beeps when the store opens and one tone for a new order. Nothing repeats, and logging in is silent.
- **One Items list** of every shop's items, with search, filters, and price and availability changed right in the list.
- **Delete for good.** Finished orders, customers and shops can be deleted, and every dialog names exactly what goes. Orders in progress are protected.
- **A private admin address**, set by the owner when the zip is built.

**For the owner**

- The database update for this version (`supabase/migrations/20261228000000_v1_3.sql`) has already been run.
- The admin address comes from a repository **secret** named `ADMIN_PATH` (Settings, Secrets and variables, Actions, Secrets). GitHub shows plain variables in the public logs, so a variable is not used. Without the secret the panel stays at `/admin`.
- After uploading, open `/check.html` on the site. It should say everything works.

## 1.2.0 (23 Dec 2026)

Fixes from the first round of testing on the live site: FattaFat opens much faster, ordering is simpler, and it works for every kind of shop.

- **Opens much faster.** Shops show in under a second on a good connection, before the app has finished loading. The app's files are smaller and stay saved in the browser until the next version, so a second visit takes about a second.
- **One simple checkout, no accounts.** An order needs only the location, name, phone and address. **Find my order** works on any phone with the order number and phone number.
- **Admin Shops.** Restaurants and Shop types are now one Shops section: types, then their shops, then each shop's items, with a clear path back.
- **Shop page.** Section chips at the top, a cart panel that always shows Checkout on computers, up to 100 of one item (the admin can set a lower limit), and sizes that always say what the number means.
- **Home.** One small floating bar for orders in progress, a chip for every shop type that is turned on (types without shops say "coming soon"), square shop pictures, and a footer with only real pages.
- **"I didn't get it."** After the admin marks an order Delivered, the customer can say it didn't arrive. The admin hears the alarm and sees it first on the Dashboard, then solves it or sends the order back to Out for delivery. Delivered now asks whether the rider has the cash.
- **Sound without Start shift.** The first tap in admin turns the order sound on. A bell in the top bar turns it on or off.
- **Never stuck on a bad server.** If the server breaks a compressed file, the app switches to the normal files by itself. `check.html` shows whether the server sends the files correctly.

**For the owner**

- Run the database update for this version (`supabase/migrations/20261224000000_v1_2.sql`) before uploading the zip. It keeps all orders, shops, items, photos and settings.
- After uploading, open `/check.html` on the site. It should say everything works.
- A test subdomain uses the same database as the live one: orders placed there are real.

## 1.1.0 (23 Dec 2026)

A bigger, livelier FattaFat with delivery by map and simple email accounts.

- **New Home.** A red welcome banner with the open or closed time, a location bar and Find food, shop type chips, search for shops and dishes, FattaFat picks, your active order and Order again. A footer with links, contact and hours is on every page except checkout, plus a Privacy page.
- **Delivery by map.** Customers drop a pin on a free OpenStreetMap map. The fee comes from the distance, and orders outside today's radius, or while the rider is off, are refused with a clear message.
- **Live everywhere.** Order status, reviews, prices, availability, radius and open or closed switches show on the other side within about a second, without a reload. Admin hears one sound per change.
- **Got my order and reviews.** Customers confirm delivery and rate each order once. Staff can add a private review that customers never see.
- **Simple accounts, no passwords.** At checkout choose Guest (already chosen) or With email. The order always goes through first. On another phone, sign in with your email and a 6-digit code to see every order. My account holds your orders, your details for next time and Sign out.
- **Admin.** A new Dashboard, Delivery area (hub, radius, fee bands, rider switch), Shop types and Reviews screens.
- **Easier to use.** Same alignment and spacing from 320 to 1920 px, Material Symbols Rounded icons everywhere, and better keyboard and screen reader support. Errors at checkout now scroll into view.

**For the owner**

- The database already has everything this version needs. The old way of placing orders is removed separately (`20261223000009_v1_1_retire_old_order.sql`), right after this zip is live.
- Customers get their 6-digit code by email only after you add your own SMTP sender in Supabase (Authentication → Emails → SMTP Settings), then set the code template from `supabase/templates/code_email.html`. Until then, Guest orders and orders with an email work normally, but signing in on another phone doesn't.
- Check which shop type each restaurant got in Admin → Restaurants.

## 1.0.0 (22 Dec 2026)

First launch for the two-week market test in Talagang.

- Customers browse open restaurants, add food to a cart and order with cash on delivery, without an account.
- Orders can be tracked live, and a private tracking link works on any phone.
- The admin panel at `/admin` manages restaurants, menus with photos, areas and fees, hours and settings.
- New orders ring an alarm until opened, and every order has status steps, rider copy, costs and profit.
- Customers and Reports pages show the market test result, daily figures, top items and areas, with CSV export.
- Works with Supabase's new publishable key as well as the older anon key.
