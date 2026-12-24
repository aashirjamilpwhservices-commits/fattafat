# FattaFat update: v1.3.0

**Status: final.** Build everything in this file. Three pictures belong to it and show the look to match:

| Picture | Shows |
|---|---|
| `FattaFat orders design.png` | Admin Orders, filters (section 12) |
| `FattaFat dashboard design.png` | Admin dashboard, computer and phone (section 13) |
| `FattaFat customer design.png` | My orders, footer, shop page, buttons, photos (sections 10, 11, 15 to 18) |

Names, numbers and the chat symbol in the pictures are examples: keep the app's own WhatsApp symbol, and the bottom navigation on phones, which isn't drawn.

**v1.2.0 is finished and live. Don't build it again.** This file has only what changes after it, from the owner's testing. The older FattaFat files are background. Where they differ, **this file wins**. All design rules stay the same. First check the code: if a point is already built, only check it against this file.

This is the last release before launch, so there are no new features beyond this list.

## 1. When a customer forgets the order number

1. **Find my order** gets a link: **Forgot your order number?** It opens WhatsApp to the contact number from Settings with this message ready: "I forgot my order number. My phone number is {phone}. Please send me my tracking link." Use the phone typed in the form or saved in this browser. If there is none, leave that sentence out.
2. **Order confirmed** shows the order number clearly with a **Copy** button. Under Save link on WhatsApp: "Save this to track your order on any phone."
3. **Admin, after Confirm:** Send tracking link is the main button. Until it is tapped, the order shows "Tracking link not sent". Tapping it saves `order_admin.tracking_sent_at`. It can always be sent again.
4. **Admin Orders** gets a search by phone number, order number or name. It searches all dates, and accepts phone numbers with spaces, dashes or +92.

## 2. Ordering for someone else

For a customer who isn't at home and orders for the family.

1. At checkout, under Phone, a switch: **Ordering for someone else?** Off by default. When on, it shows two required fields, **Receiver's name** and **Receiver's phone**, and this line: "The receiver pays Rs {total} in cash. Please let them know."
2. The person who orders stays the customer. The confirmation call, tracking link, Find my order and customer history all use their phone.
3. **Admin** shows a "For someone else" label on the order, both people clearly named, and a Call button for each. **Copy for rider** uses the receiver's name and phone.
4. The public tracking page never shows the receiver's name or phone.
5. Remember the switch and receiver for this order only, not the next one.
6. If the pin is far from the customer's own GPS position, don't warn. That is normal here.

| Code from `place_order` | Message |
|---|---|
| `RECEIVER_DETAILS` | Please add the receiver's name and phone. |
| `BAD_RECEIVER_PHONE` | Enter the receiver's mobile number like 0300 1234567. |

## 3. Words that fit every shop

Some text still says "food". Use words that fit any shop, and keep the hero headline. Known places: the tagline and `manifest.json` ("Food delivery in Talagang" becomes "Local delivery in Talagang"), the footer text, "when your food arrives" at checkout, "given you the food" on tracking, and "Food cost" in admin (becomes "Shop cost"). Search the whole app for others.

**Symbols too.** A garments shop's cart and items show a knife and fork, because `AppIcons.restaurant` is used for everything. Beside a shop's name, on its items without a photo, and in the cart, checkout and orders, use **the symbol of that shop's type**. Where no single shop is meant, such as an empty cart, use `storefront`.

## 4. Admin sounds: short, never endless

What happened in testing: five old orders were waiting, so the alarm started by itself after login and kept ringing until it was muted. **This replaces the repeating alarm of every earlier file.**

| Event | Sound |
|---|---|
| Login, refresh, or opening admin with old orders waiting | **None** |
| Admin turns **Store open** on | Three short beeps, then silence |
| Store turned off | None |
| **New order** | The order tone **once** (about 3 seconds), then silence |
| Customer cancels, says "I didn't get it", confirms delivery, or sends a review | The tone once |
| Several events within 5 seconds | One tone, not one for each |

- A sound plays only for something that happens **after** the admin panel was opened. Never for older orders, also after a lost connection: then play one tone for everything that was missed.
- **Nothing ever repeats by itself**, so the admin never has to mute to get silence. The bell stays as a simple sound on or off switch.
- Because the tone plays only once, waiting orders must be impossible to overlook: a red count on Orders, "(2) New orders" in the tab title, and a waiting timer on the order that turns red after 2 minutes. These stay; the banner doesn't.
- **Settings, "Remind me if a new order isn't opened":** Off (default), 2 minutes or 5 minutes. When on, it plays the tone **one** more time for that order, then stops.

### The new order banner shows once, then goes

In v1.2.0 the red "3 new orders" bar stays on top of every page until the orders are dealt with, which disturbs the admin. Change it:

| Moment | Banner |
|---|---|
| A new order arrives | Slides in once: "New order FF-0016. 4 orders waiting" with **Open** and a close button. Leaves by itself after 8 seconds |
| Another order arrives while it is showing | The same banner updates its text and starts its 8 seconds again. Never two banners |
| Login or refresh with orders waiting | Once, without sound: "3 orders waiting" with **Open orders**, 8 seconds |
| Moving between admin pages | Doesn't come back |

- When only one order is waiting, leave out the total: "New order FF-0016".
- **Open** goes to that order. If several arrived together: "2 new orders. 5 orders waiting" with **Open orders**.
- It floats over the page and never pushes the content down or covers a button in use. The timer pauses while the pointer or keyboard focus is on it, and screen readers announce it once.
- **The red count beside Orders in the menu is the lasting sign**: the number of orders still at Placed. It is live, goes down as each is confirmed or cancelled, and disappears at 0. On a phone, where the menu is closed, show the same count on the menu button.
- If the reminder in Settings is on, the reminder shows the banner once more with its tone.
- The "Connection lost" message is different: it stays until the connection is back, because orders can't arrive meanwhile.

## 5. The customer can cancel

- While the order is **Placed**, the tracking page and My orders show **Cancel order**. It asks "Cancel this order?" with an optional reason: Changed my mind, Ordered by mistake, Taking too long, Other. Buttons: **Cancel order** and **Keep order**.
- It calls `cancel_my_order(order_id, reason)`. The admin sees it at once, hears one tone, and the order shows "Cancelled by customer" with the reason.
- After the admin confirms, the button is replaced by "To cancel, please call us" with Call and WhatsApp, because the rider may already have bought the items.
- If the admin confirms at the same moment, `CANNOT_CANCEL` shows "This order is already confirmed. Please call us to cancel."
- The public tracking link never shows Cancel.
- If the customer says no on the phone, the admin cancels as now. Add quick reasons: Customer changed their mind, No answer, Shop closed, Item not available, Too far, Test order.

## 6. The admin can delete orders and customers

**Orders.** A **Delivered** or **Cancelled** order has **Delete FF-0014** in its menu. In Orders, the Finished group and those two filters allow selecting several and deleting them together. It calls `delete_orders(ids)`.

- An order in progress has no Delete. Its menu says "Finish or cancel this order first".
- Dialog for a cancelled order: "Delete FF-0014 for good? This can't be undone."
- Dialog for a delivered order: "Delete FF-0014 for good? Its Rs 1,450 also leaves your sales and profit reports. This can't be undone." For several, give the number and the sum.
- A tracking link to a deleted order shows "We couldn't find this order".

**Customers.** Each customer has **Delete {name}**. It calls `delete_customer(phone)` and removes the name, phone, addresses, all orders and reviews of that phone number.

- Dialog: "Delete Aashir Jamil? This removes the phone number, addresses and 4 orders (Rs 3,200) for good, also from your reports."
- `CUSTOMER_HAS_ACTIVE_ORDERS`: "Aashir Jamil has 1 order in progress. Finish or cancel it first." with **See orders**.
- This is also how the owner keeps the promise on the Privacy page to delete someone's details.

The dialogs follow section 9: name the thing, say what goes with it, then ask.

## 7. Admin address

- `/admin` is easy to guess. Move the whole panel to an address set at build time with the GitHub variable `ADMIN_PATH`, for example `ff-counter-7k2m`. The owner chooses it. Never write the real value in the code, docs, tests, changelog or release notes, because the repository is public. Without the variable, keep `admin`.
- `/admin` and everything under it then shows the normal "We couldn't find this page", with no hint and no redirect. Nothing on the customer side links to the panel. Add `noindex`, and don't list the address in `robots.txt`.
- All admin links, redirects, breadcrumbs, `.htaccess` and the tests must work with any value.
- This only keeps curious visitors away. The value can still be found inside the app's files. The real protection stays the admin login and the database rules, so change nothing there.
- After 5 wrong passwords in a row, wait 1 minute before the next try, with a clear message. Supabase's own limits stay on.

## 8. Admin: Items is one list of every item

Today **Items** shows the shops again, and a click goes back into Shops. That repeats the Shops section and confuses the admin. **This replaces the Items shortcut from v1.2.** Shops is for managing shops. Items is for finding and changing any item quickly.

- **Items** (`/admin/items`) lists every item from every shop, such as Chicken Tikka, Seekh Kabab and Chocolate Cake. It never opens the Shops section.
- **Filters at the top:**
  - **Shop** dropdown: **All shops** first and selected at the start, then every shop under its type (Restaurants: Hassan Tikka Shop, Zaiqa; Bakeries: Sample Bakery). It can be searched when there are more than 10 shops. Choosing one shows only its items.
  - **Category** dropdown: appears after a shop is chosen, with All first.
  - **Availability:** All, Available, Unavailable.
  - **Search** by item name. It works together with the filters.
- The filters are in the address, so refresh and Back keep them. Show the count, such as "42 items", and Clear filters when any is on.
- **Each row:** photo, item name, shop, category, price with its size or pack, the Available switch, Edit, and Delete in a menu. On phones each item is a card with the same details.
- **Without leaving the list:** the Available switch saves at once, tapping the price edits it in place, and Edit opens the item form in a side sheet (full page on phones). Saving returns to the same place in the list.
- **Add item** asks for the shop and category first. They are already filled in when the filters have one chosen. A new category can be added from there.
- Sort by shop, then category, then the menu order. Load 50 at a time while scrolling.
- Items of a hidden shop show a "Hidden shop" label.
- Changes show on the customer side and in the shop's own Items tab in real time.
- The Items tab inside a shop stays as it is, for building that shop's menu and changing its order.
- Empty: "No items yet" with Add item. With filters: "No items match" with Clear filters.

## 9. Admin: delete says what it deletes, and works

**Clear names.** Every delete button and dialog in admin names the exact thing, never only "Delete shop":

| Where | Button | Dialog title |
|---|---|---|
| Shop type page | Delete Restaurants | Delete "Restaurants"? |
| Shop, Details tab | Delete Zaiqa | Delete "Zaiqa"? |
| Category | Delete Kabab | Delete "Kabab"? |
| Item | Delete Seekh Kabab | Delete "Seekh Kabab"? |

- A long name is cut with "…" on the button and shown in full in the dialog.
- The confirm button repeats it: **Delete Zaiqa**, beside **Cancel**. The dialog also says what goes with it, as below.

**Shops with old orders can be deleted.** Today a shop that ever had one order can never be deleted. Now only an order **in progress** (Placed, Confirmed or Out for delivery) blocks it:

**The dialog tells the admin the shop's situation first.** Count its orders when the dialog opens, and show one of three versions:

| Situation | Title | Message | Buttons |
|---|---|---|---|
| Never had an order | Delete "Zaiqa"? | "This shop has no orders yet. Its 3 categories and 14 items will be deleted too. This can't be undone." | **Delete Zaiqa**, Cancel |
| Only past orders | Delete "Zaiqa"? | "This shop has 25 past orders: 22 delivered, 3 cancelled. They stay in your reports. Its 3 categories and 14 items will be deleted. This can't be undone. Do you still want to delete it?" | **Delete Zaiqa**, Hide from app, Cancel |
| Orders in progress | "Zaiqa" can't be deleted now | "2 orders are in progress: FF-0014, FF-0015. Finish or cancel them first." | **See orders**, Hide from app, Close |

- The third version has **no delete button at all**. Each uses a matching symbol: `delete`, `history`, `block`.
- Leave out parts that are zero, and use the singular for 1: "1 past order", "1 item".
- If an order arrives while the dialog is open, it changes to the third version by itself. If the server still answers `SHOP_HAS_ACTIVE_ORDERS`, show the third version.
- On success: "Zaiqa was deleted".
- Use the same idea for a shop type, category and item: say what is inside or affected before asking.
- Past orders keep the shop's name, items and prices. `orders.restaurant_id` becomes empty, so the whole app must handle an empty value: order lists, tracking, Order again ("This shop is no longer available"), reports and CSV.
- Delete the shop's and items' photos from storage after a successful delete.

**A shop type** can be deleted only when it has no shops: "Restaurants has 3 shops. Move or delete them first." with **See shops**.

## 10. Customer: breadcrumbs on every page

Every customer page except Home shows where the customer is, in the same place: directly under the header, lined up with the left edge of the content.

| Page | Breadcrumbs |
|---|---|
| Shop | Home › Garments › PWH Garments |
| Cart | Home › PWH Garments › Cart |
| Checkout | Home › PWH Garments › Cart › Checkout |
| My orders | Home › My orders |
| One order, and order placed | Home › My orders › FF-0016 |
| Tracking link | Home › Track order › FF-0016 ("Track order" is plain text) |
| Privacy | Home › Privacy |

- Every part except the last is a link. The shop type opens Home with that type already chosen. The last part is the current page, in the stronger text colour.
- With an empty cart, leave out the shop: Home › Cart.
- **Use one shared component for customer and admin**: move the admin's `Breadcrumbs` to `lib/widgets`, with the Material symbol `chevron_right` between parts, not a typed character. Links have a hover and focus state and a touch height of at least 48.
- Always one line. When it doesn't fit, shorten a long shop name with "…". On phones show only the page one level up, with a back symbol: "‹ PWH Garments". It goes to that page, not to the browser's previous page. Remove any other back button that would then appear twice.
- It scrolls away with the page and doesn't stick.

## 11. Customer: the cart panel must not squash

What happened in testing (PWH Garments, 2 items, a short page): while scrolling, the item list in the cart panel was squashed to about 25 px. "Jeans" was cut in half, T Shirt was gone, and "Deliver to" slid up over it.

**Cause:** `_StickyPanel` in `lib/customer/menu_page.dart` makes the panel **shorter** when the footer comes near, down to `_minHeight = 360`. The title, address, bill and Checkout already need almost all of that, so nothing is left for the items. A short menu puts the footer near from the start.

**The rule now: scrolling never changes the panel's height.** Replace the shrinking with ordinary sticky behaviour:

1. The panel's height depends only on its content and the window, never on the footer or the scroll position.
2. While the menu scrolls, the panel stays in place below the header. When the end of the menu area reaches it, **the whole panel moves up together with the page** at the same speed, and the footer follows below it with the usual gap.
3. The menu area is always **at least as tall as the panel**, so with only one or two items the footer moves down and never reaches the panel.
4. The item list gets its own scroll only when the cart is too long for the window. It always shows at least 2 full items, or 1 if there is only 1.
5. If the window is too low for that, don't show the panel. Use the phone layout with the **View cart** bar at the bottom.
6. An **empty** cart panel is only as tall as its content: symbol, "Your cart is empty", "Tap Add on any item." It never stretches down the page.
7. Keep 16 px between the item list and the "Deliver to" box. The box's border must never touch or cover an item.
8. No jumps: work out the position in the same frame as the scroll (a sliver, or layout), not after the frame as `_later()` does now.

Adding or removing an item may change the height, with a short, smooth animation.

## 12. Admin: Orders shows at a glance what is new

What happened in testing: a new order arrived, but its card looked like every other card. "New" and "Placed" were two labels for one state, and two sets of filter pills took five rows above the list. `FattaFat orders design.png` shows the result to build.

**One word for one state.** In admin a Placed order is called **New** everywhere: list, filter, dashboard and order page. Remove the separate grey "New" badge. The customer still sees "Placed".

**Three groups**, each with its count. Leave out a group that is empty:

1. **New**: longest waiting first
2. **In progress**: Confirmed and Out for delivery, newest first
3. **Finished**: Delivered and Cancelled, newest first

An order moves to its new group by itself when its status changes. "Customer didn't get it" stays above all groups, as today. When one status is chosen in the filter, show no group titles.

**Colours.** Each card has a 6 px bar on the left and a status chip in the same colour, always with a symbol and a word:

| State | Card | Bar | Chip background / text | Symbol |
|---|---|---|---|---|
| **New** | `#FDE7E3`, border `#C62F1B` | `#C62F1B` | `#C62F1B` / `#FFFFFF` | `notifications_active` |
| Confirmed | white | `#1D4E89` | `#E4EEF9` / `#1D4E89` | `task_alt` |
| Out for delivery | white | `#4F2E87` | `#EFE7FA` / `#4F2E87` | `two_wheeler` |
| Delivered | white | `#1B6B3A` | `#E3F4E8` / `#1B6B3A` | `check_circle` |
| Cancelled | white | `#857B78` | `#F6F3F2` / `#5E5653` | `cancel` |

- **Only new orders have a filled red card**, so nothing else competes with them. Out for delivery changes from red to purple for this reason, for the customer too.
- The order that is open on the right has a 2 px dark outline (`#1F1B1A`), not a red fill, so it isn't mistaken for a new one.
- When a new order arrives, its card slides in at the top of New and its border **pulses 3 times, then stays still**. No endless blinking. With "reduce motion" on, no pulse.
- The card stays red until the order is confirmed or cancelled, not only until it is opened. The waiting time is bold on a new order, and after 2 minutes gets a `warning` symbol.
- Use the same colours in Live orders on the dashboard (section 13) and the same card in a customer's history.

**Filters: one row instead of five.** Under the title: the search field, then two filter chips that open a menu:

| Chip | Menu |
|---|---|
| **All orders ▾** (`filter_list`) | All orders, New, Confirmed, Out for delivery, Delivered, Cancelled, a divider, Needs costs. Each with its symbol and live count |
| **All dates ▾** (`calendar_today`) | All dates, Today, Yesterday, Last 7 days, Choose dates (a date range picker) |

- The arrow is the Material symbol `arrow_drop_down`, not a typed character. The menu is the Material menu on computers and a bottom sheet on phones. One tap chooses and closes it.
- The two work together: Delivered with Today. A chip shows its chosen value and turns `#FDE7E3` when it isn't the default. Then **Clear** appears beside them and resets both.
- The counts in the order menu follow the chosen dates. Count in the database, not from the 200 loaded orders.
- With dates chosen, a new order outside the filter must not be missed: show "1 new order" with **Show** above the list.
- Nothing found: "No delivered orders today" with **Clear filters**.
- Keep the filters in the address (`?status=delivered&date=today`), so Back and refresh keep them. The dashboard's links open Orders with the right filter.
- Use the same filter chips on Items (section 8), Customers, Reviews and Reports, so every admin list works the same way.

## 13. Admin: a clearer dashboard

What happened in testing: Live orders sat far down the page in three columns. Two were empty while Confirmed held 6 orders one under the other. Build it like `FattaFat dashboard design.png`, which shows a computer and a phone. **All the information of today stays**; only the layout changes.

**Order of the page**

| Computer (content 960 px or wider) | Phone and narrow windows |
|---|---|
| 1. Greeting and date, with the two switches at the right | 1. Greeting, two switches side by side |
| 2. Four figures in one row | 2. Live orders |
| 3. Left: Live orders. Right (320 px): Needs attention, Last 7 days | 3. Needs attention |
| | 4. Figures, two per row |
| | 5. Last 7 days |

The setup checklist, while it isn't complete, stands above Live orders and can be folded.

**Switches.** Small pills instead of two large cards: symbol, name, switch. Green when on, grey when off. When off, a line below says what customers see. On phones the names are "Store" and "Rider".

**Live orders: one list with filter chips instead of three columns**

- Chips with live counts: **All, New, Confirmed, Out for delivery**. The count on New is red when it isn't 0. On phones the chips scroll sideways. All is chosen every time the dashboard opens.
- One row per order: number and status chip, customer and shop, total and time, and one button for the next step. Colours, symbols and the red New row are those of section 12. On phones the row becomes a card with a full width button of 48 px.
- Sorting: New (longest waiting first), then Out for delivery, then Confirmed, oldest first.
- Show at most 8, then "See all 14 orders". **See all orders** opens Orders.
- Clicking anywhere else on the row opens the order.
- Empty: "No live orders" or, with a chip chosen, "No confirmed orders". Never a column that says None.

**Buttons say what they do.** A button named "Out for delivery" beside a status chip looks like a second status. Use these names on the dashboard and on the order page:

| Status | Button |
|---|---|
| New | **Open** (the admin has to call the customer before confirming) |
| Confirmed | **Send out** |
| Out for delivery | **Mark delivered** |

After Send out or Mark delivered, a message at the bottom offers **Undo** for 8 seconds, because one wrong tap also tells the customer.

**Needs attention** has everything except new orders, which are already the red rows of Live orders:

1. The customer didn't get it (red, always first)
2. **New: orders forgotten from an earlier day.** "1 order still open from yesterday", or "3 orders still open from before today", with **See**. In Live orders these rows show "Since yesterday" or "Since 22 Dec" in amber (`#6B4A00`) with the `schedule` symbol
3. Orders that need costs
4. Low ratings this week

With nothing to show: "All clear" in green, in one line.

**Figures.** The difference to yesterday gets the symbol `trending_up` or `trending_down`. Green only for better; no red for less.

**Last 7 days.** Today's bar is `#C62F1B` and named "Today", the other days `#F0B5AB`. A day with 0 orders has no bar, only the 0. Hover or tap shows the date and count.

## 14. Customer: a calm Home

**Rule: nothing about the customer's past orders takes space on Home, and nothing pushes the page down.** Home is only for finding something to order.

1. **Remove "Order again from {shop}" from Home**, with `_OrderAgainCard`. The customer may have ordered for someone else, and didn't ask for it. **Order again stays as a button on each delivered order in My orders**, where the customer looks for it.
2. **The floating order bar** ("FF-0085, Confirmed. Track") is the only personal thing on Home:
   - Only while an order is in progress. It leaves by itself when the order is delivered or cancelled. Never for a finished order, a review or an offer.
   - Always one bar, also with several orders: "2 orders in progress, View".
   - **After the customer closes it, it stays closed**, also after a refresh, until they place another order. This replaces "until the next status change" in V1.2, section E1.
   - The status in the bar updates quietly, without moving or flashing.
   - The count on My orders in the navigation always leads to the orders, so nothing is lost by closing the bar.
3. **Search and shop types belong together.** Under "What do you need?": first the search field, then the type chips, 12 px apart. The field has its text inside ("Search shops and items") and a search symbol at the left, a soft `surfaceDim` fill, 28 px corners and **no dark border** until it has focus. Remove the separate label above it, but keep it for screen readers. The first screen in `index.html` must match, so nothing jumps when the app takes over.
4. **FattaFat picks** shows only with 3 or more available picks. One card alone in a row looks unfinished. In admin, the pick switch explains: "Shown on Home when at least 3 items are picked".

Home, from top to bottom: hero, three steps (last on phones), search with types, picks, shops, footer. Don't add any other section.

## 15. Customer: My orders

Follow `FattaFat customer design.png`. Two columns from 960 px: orders on the left, a 360 px column on the right. Below that, one column in this order: orders, find an order, your details.

**In progress** (only when there is one). One card per order:

- The shop's square picture, shop name, order number, number of items, time and total
- The four steps Placed, Confirmed, On the way, Delivered with their symbols, live. Done steps are green, the current one uses its status colour
- One short sentence for the current step: "We will call you soon to confirm", "The shop is getting it ready", "On the way to you"
- **Track order** (main button) and **Call**. "Did you get it?" and its answers stay here as today

**Past orders.** One list with a row per order: the shop's square picture (56 px), shop name, order number, up to two items and "+2 more", date, status chip, total, and **Order again** (small button). A cancelled order has **Details** instead. A tap on the row opens the order. On phones the button moves to its own line. Show 10, then **Show more**. The review question appears inside the row of its order, for the latest delivered order only.

**No orders yet.** "No orders yet on this browser" means nothing to a customer. New words:

- Title: **Your orders will show up here**
- Text: "Pick something from a shop near you. You can follow it here, from the shop to your door."
- Button: **See shops**, symbol `storefront`

**Finding an order.** The right column. Title **Already ordered?** without orders, **Can't see an order?** with orders. Text: "If you ordered on another phone, enter the order number and the phone number you used." Then the two fields, **Find order** in full width, and "Forgot your order number? Ask on WhatsApp" (section 1).

**Your details** comes below it, only when something is saved: name, phone, address, **Edit** and **Clear my details**.

**Words in the whole app.** Read every sentence a customer can see as someone who has never used an app. No "browser", "device", "session", "cache", "sync" or "invalid". Say what happened and what to do next.

## 16. Customer: footer

Follow the picture. Five columns from 1000 px, two per row on tablets and phones, with the first and last in full width on phones.

| Column | Content |
|---|---|
| FattaFat | Logo, "Local delivery in Talagang. Order from the shops you know, and pay cash at your door.", then with symbols: We call to confirm every order, Follow your order live, Pay cash, no card needed |
| Shops | All shops, then up to 5 shop types that have a visible shop. Each opens Home with that type chosen |
| Your order | My orders, Find my order, Cart |
| Contact | Call, WhatsApp, opening hours |
| Where we deliver | "Talagang, up to {radius} km from the centre", with the radius from the settings, and **Check my location**, which opens the existing location picker |

- **No map in the footer.** It would load map pictures on every page and slow the app down. The picker's map opens only when asked for.
- The last line is **centred**: "© 2026 FattaFat, Talagang · Privacy · Built by PWH Services". On phones it may take two lines, also centred.
- Links are close together to the eye (32 px on computers), with a 48 px touch height on phones.

## 17. Button and menu sizes, customer and admin

Buttons look too big because every button is at least 48 px high. Use three sizes in `AppButton`, for the whole app:

| Size | Height | Side padding | Text | Use |
|---|---|---|---|---|
| Small | 36 | 14 | 14, medium | Add, the plus and minus control, Order again, buttons inside rows and small cards |
| Normal (default) | 40 | 20 | 14, medium | Edit, Save in a panel, Call, dialog buttons |
| Main | 48 | 24 | 15, medium | The one most important button of a page: Checkout, Place order, Track order, Find order |

- **The touch area stays 48 px** on touch screens for every size, with invisible space around the button. Two touch areas never overlap.
- One Main button per page or card at most. On phones a Main button may take the full width; on computers it does only inside a narrow panel.
- **Item row:** name, description and price on the left, then the photo if there is one, and **Add** at the right, in the middle of the row's height. Not under the price. Add has the same height as the plus and minus control, so the row never moves. The same on phones.
- **Pick card:** price on the left and Add on the right, on one line.
- **Navigation at the top:** 36 px high pills, 14 px side padding, 20 px symbols, text 14 medium. Only the current page has a fill. Admin side menu: rows of 44 px with 20 px symbols.
- **Chips:** 36 px. **Text fields:** 48 px high, white, 1 px `outline` border, 12 px corners.
- **Symbols:** only Material Symbols Rounded, one weight (400). 20 px in buttons and rows, 24 px alone, filled only for the current menu entry. Look at each symbol in the hero, steps, chips, admin and empty states, and correct any that is off centre, stretched, cut, of another style or doesn't fit its meaning.

## 18. Photos are never cut

What happened in testing: the picture of Hassan Tikka Shop was cut at the top and bottom, because the shop page shows a wide strip.

**One rule: every photo is shown in a square (1:1) and the whole photo is visible.** This covers shop cards, shop page, items, picks, search, cart, My orders and admin.

- **Shop page:** the wide strip goes away. Show the photo as a square beside the name: 128 px on computers, 88 px on phones, then name, Open, hours and time. The items start higher on the page.
- **Uploading in admin:** the photo opens in the square frame with the **whole photo fitted inside**, whatever its shape. The empty space is filled with one flat colour: the average colour of the photo's edge, or white for a transparent logo. No blur and no gradient. The admin can still zoom and move it to fill the square, and **Show whole photo** goes back.
- A dashed line in the frame marks the safe area, the middle 80%, with "Keep names and logos inside the line".
- The result is saved as a 1200 × 1200 WebP, as small as today, so every place shows the same finished square. The live preview in admin shows it as a shop card and as a small item photo.
- **Photos already uploaded** that aren't square are shown whole (`BoxFit.contain`) on `surfaceDim`. Don't change the owner's files. In admin they get the hint "Upload again for a better fit".
- Corners are rounded only outside the safe area. Never stretch a photo.
- Help text beside every upload: "Best: square, 1200 × 1200 px, JPG, PNG or WebP. At least 800 × 800 px." A smaller photo is accepted with a warning that it may look blurred.

## 19. Last look at every screen

Before the release, open **every** customer and admin screen at 360, 768, 1280 and 1920 px, with real and with extreme content (60-letter names, Rs 999,999, no photo, 40 items, empty lists). Take a screenshot of each, look at it, and correct what you see:

- Left and right edges line up, the same gaps between the same kinds of things, nothing cut, nothing overlapping, no large empty area without a reason
- The same thing looks the same everywhere: cards, chips, buttons, filters, dialogs, empty states
- No layout jumps while loading or scrolling

## 20. Every sentence, corrected

All texts in `lib/core/strings.dart`, `web/index.html` and `manifest.json` were read for launch. **These are wrong or unclear. Use the new words exactly.**

| Now | New | Why |
|---|---|---|
| You can order up to 20 of each item. | For more than {max}, please call us | The limit of 20 is gone. {max} is the setting |
| We couldn't find this restaurant | We couldn't find this shop | Not every shop is a restaurant |
| This restaurant is closed now. You can order when it opens. | This shop is closed now. You can order when it opens. | Same |
| This restaurant just closed. Please choose another one. | This shop just closed. Please choose another one. | Same |
| Choose another restaurant | Choose another shop | Same |
| Restaurant: (Copy for rider, CSV) | Shop: | Same |
| No {type} open right now. | No {type in small letters} are open right now | Reads as a sentence |
| No shops are open right now. You can still look at the menus. | All shops are closed right now. You can still look around. | A garments shop has no menu |
| Closed now. You can still look at the menu. | Closed now. You can still look around. | Same |
| This menu is coming soon | This shop is still adding its items | Same |
| Talagang ke pasandeeda khane, garam garam, aap ke darwaze par. | Talagang ki pasandeeda dukanon se, seedha aap ke darwaze par. | Fits every shop. The headline stays |
| Pay the rider in cash when your food arrives. | Pay the rider in cash when your order arrives. | Same |
| Tap this when the rider has given you the food. | Tap this when you have your order. | Same |
| Less spicy, call at the gate | For example: call at the gate | Same |
| House, street, block | House, street, area | Clearer in Talagang |
| We couldn't confirm your order. Tap Try again. It won't create a second order. | Your internet dropped. Tap Try again. Your order won't be sent twice. | Says what happened |
| Your order {n} is confirmed. We are preparing it. | Your order {n} is confirmed. The shop is getting it ready. | True for every shop |
| Your order {n} was delivered. Enjoy! | Your order {n} was delivered. Did you get it? | Leads to the question that follows |
| Your order {n} is placed again. | We are checking your order {n} again. | Shown when the admin goes one step back |
| Hi {name}, your FattaFat order {n} is being handled. Track it here: | Hi {name}, your FattaFat order {n} is confirmed. Track it here: | It is sent after Confirm |
| Saved on this browser for your next order. | Saved here, so your next order is faster. | No "browser" |
| ...are removed from this browser. Your orders stay. | Your name, phone, address and location will be removed. Your orders stay. | Same |
| Location, "Helps the rider find you. Optional." | Helps the rider find you. | The location is required now |
| Menu sections, Add section, No sections yet... | Category everywhere: Categories, Add category, "No categories yet. Add one, such as Karahi, Cakes or Shirts." | One word for one thing |
| Hub, "place it on your kitchen or shop" | Start point, "Where deliveries start. Drag the pin or tap the map." | "Hub" says nothing to staff |
| {n} km from the hub | {n} km from the start point | Same |
| Nobody can order. The menu can still be browsed. | Nobody can order. Customers can still look around. | Simpler |
| 1 order needs costs entered. Profit is not complete. | 1 order needs costs. Until then, profit isn't exact. | Clearer |
| Food cost, "Enter food cost and rider pay to see profit" | Shop cost, "Enter shop cost and rider pay to see profit" | Every shop |
| Why us instead of EkDelivery or Tokrii? | Why did the customer choose us? | No names of other companies |
| FattaFat is taking too long to open | FattaFat is taking too long. Check your internet and try again. | Says what to do |
| Food delivery in Talagang (tagline, manifest) | Local delivery in Talagang | Every shop |

**Privacy page.** Two things are missing and one word changes:

- Under What we save, add: "If you order for someone else, their name and phone number too."
- New part **Who sees it**: "Our team, and the rider who brings your order. The rider gets the phone number and address, nothing more."
- "On this device" becomes **On your phone or computer**: "Your cart, location and sound setting are saved here. Clear my details in My orders removes your name, phone, address and location."

Then:

- Delete texts that nothing uses any more, so old wording can't come back.
- Read the texts added by this release in the same way. One idea per sentence, no full stop after a button or title, the same word for the same thing everywhere, right singular and plural for 0, 1 and 2.
- Customer texts must be clear to someone who has never ordered online. No text is cut off or runs over its box at 360 px.

## 21. Loading with a shimmer

Grey placeholders exist, but they only fade in and out. Make them a calm **shimmer**: a light band moves from left to right over the grey shapes every 1.4 seconds. This is the only place where a gradient is allowed.

- One shared animation for the whole page, so all shapes shine together. It runs only while something is loading. With "reduce motion" on, the shapes stand still.
- **The shapes have the size and place of what comes**, following the new designs, so nothing jumps: shop cards, picks, shop page (square photo, name, item rows), My orders, tracking, and in admin the dashboard, Orders, Items, Shops, Customers, Reviews, Reports and the order page.
- Photos show the shimmer in their square until they are loaded, then fade in within 200 ms.
- Show it only when loading takes longer than 200 ms, so fast answers don't flash.
- **Changing a filter, chip or date:** keep the old list, slightly faded, and show the shimmer only after 300 ms. Live updates and going back never show it: the known data stays and changes quietly.
- After 10 seconds without an answer, show the error with **Try again**, never an endless shimmer.
- Buttons keep their small spinner while saving.

## 22. Ready for launch

This release goes live for real customers. Besides Checks, test these and write the result of each in the report:

- [ ] A first-time customer on a phone gets from Home to Order placed without help. Count the taps and typed fields, and remove any that isn't needed
- [ ] Every button and link on every page does something and goes to the right place. Click them all, in customer and admin
- [ ] Internet off, slow and back again, on Home, shop, checkout, tracking and admin Orders: a clear message, nothing lost, and exactly one order
- [ ] Refresh and Back on every page, and a link opened directly, work
- [ ] Two customers and one admin at the same time: every change shows everywhere without a refresh
- [ ] Chrome, Edge and Firefox, and WebKit for Safari, on phone and computer sizes. No error in the console
- [ ] Another customer can't see, change or cancel an order that isn't theirs, and nobody without the admin role can read admin data
- [ ] First visit on 4G isn't slower than v1.2.0
- [ ] No sample, test or placeholder text is part of the code

## Not decided, don't build

- **Admin sign-in with a second code** from an authenticator app (free in Supabase). Stronger than a hidden address.
- **Delivery time:** show a range such as "35-50 min", and let the admin enter the real time when confirming.

## Database migration

Save as `supabase/migrations/20261228000000_v1_3.sql` and run it once, after the v1.2 migration. It was tested on top of the older migrations and keeps all data. The live v1.2.0 site keeps working after it runs, but tell the owner not to delete any shop until the new zip is uploaded, because v1.2.0 expects every order to have a shop.

```sql
-- FattaFat v1.3.0. Run once, after the v1.2 migration. Keeps all existing data.

-- ---------- Ordering for someone else ----------
alter table orders
  add column receiver_name text check (length(receiver_name) <= 80),
  add column receiver_phone text check (receiver_phone ~ '^03[0-9]{9}$'),
  add constraint receiver_both check ((receiver_name is null) = (receiver_phone is null));

-- Same function with two optional values, so the v1.2 site keeps working
drop function place_order(uuid,uuid,text,text,text,text,text,double precision,double precision,text,jsonb,numeric);

create function place_order(
  p_client_ref uuid, p_restaurant_id uuid, p_area_name text,
  p_name text, p_phone text, p_address text, p_landmark text,
  p_lat double precision, p_lng double precision, p_note text,
  p_items jsonb, p_expected_total numeric,
  p_receiver_name text default null, p_receiver_phone text default null
) returns json
language plpgsql security definer set search_path = public as $$
declare
  s settings%rowtype; r restaurants%rowtype; o orders%rowtype;
  v_uid uuid := auth.uid();
  v_phone text := normalize_phone(p_phone);
  v_rname text := nullif(btrim(p_receiver_name), '');
  v_rphone text := nullif(normalize_phone(p_receiver_phone), '');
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
  -- Both receiver fields or neither
  if (v_rname is null) <> (v_rphone is null) then raise exception 'RECEIVER_DETAILS'; end if;
  if v_rphone is not null and v_rphone !~ '^03[0-9]{9}$' then raise exception 'BAD_RECEIVER_PHONE'; end if;
  if length(v_rname) > 80 or length(p_name) > 80 or length(p_address) > 300 or length(p_area_name) > 120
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
        or sum(i.quantity) > s.max_quantity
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
    subtotal, delivery_fee, total, receiver_name, receiver_phone)
  values (p_client_ref, v_uid, r.id, r.name, r.eta_minutes,
    coalesce(nullif(btrim(p_area_name), ''), 'Pinned location'), btrim(p_name), v_phone,
    btrim(p_address), nullif(btrim(p_landmark), ''), p_lat, p_lng,
    (v_quote ->> 'distance_km')::numeric, nullif(btrim(p_note), ''),
    v_subtotal, v_fee, v_subtotal + v_fee, v_rname, v_rphone)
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

revoke execute on function place_order(uuid,uuid,text,text,text,text,text,double precision,double precision,text,jsonb,numeric,text,text) from public, anon;
grant execute on function place_order(uuid,uuid,text,text,text,text,text,double precision,double precision,text,jsonb,numeric,text,text) to authenticated;

-- ---------- Was the tracking link sent? ----------
alter table order_admin add column tracking_sent_at timestamptz;

-- ---------- Customer cancels, only before the admin confirms ----------
alter table orders add column cancelled_by text check (cancelled_by in ('customer', 'admin'));

create function cancel_my_order(p_order_id uuid, p_reason text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if length(p_reason) > 200 then raise exception 'TEXT_TOO_LONG'; end if;
  update orders set status = 'cancelled', cancelled_by = 'customer',
    cancel_reason = coalesce(nullif(btrim(p_reason), ''), 'Cancelled by customer')
  where id = p_order_id and status = 'placed'
    and (user_id = auth.uid() or account_email = my_email());
  if not found then raise exception 'CANNOT_CANCEL'; end if;
end $$;

-- Everyone else who cancels is the admin. Reopening an order clears it.
create function stamp_cancelled_by() returns trigger
language plpgsql set search_path = '' as $$
begin
  if new.status = 'cancelled' and old.status <> 'cancelled' then
    new.cancelled_by := coalesce(new.cancelled_by, 'admin');
  elsif new.status <> 'cancelled' then
    new.cancelled_by := null;
  end if;
  return new;
end $$;
create trigger trg_stamp_cancelled_by before update on orders
for each row execute function stamp_cancelled_by();

-- ---------- Admin deletes finished orders, or a customer, for good ----------
create function delete_orders(p_ids uuid[]) returns int
language plpgsql security definer set search_path = public as $$
declare n int;
begin
  if not is_admin() then raise exception 'NOT_ALLOWED'; end if;
  delete from orders where id = any(p_ids) and status in ('delivered', 'cancelled');
  get diagnostics n = row_count;
  return n;
end $$;

-- A customer is a phone number: all their orders, costs and reviews go
create function delete_customer(p_phone text) returns int
language plpgsql security definer set search_path = public as $$
declare n int;
begin
  if not is_admin() then raise exception 'NOT_ALLOWED'; end if;
  if exists (select 1 from orders where customer_phone = p_phone
             and status in ('placed', 'confirmed', 'out_for_delivery')) then
    raise exception 'CUSTOMER_HAS_ACTIVE_ORDERS';
  end if;
  delete from orders where customer_phone = p_phone;
  get diagnostics n = row_count;
  return n;
end $$;

revoke execute on function cancel_my_order(uuid, text), delete_orders(uuid[]), delete_customer(text) from public, anon;
grant execute on function cancel_my_order(uuid, text), delete_orders(uuid[]), delete_customer(text) to authenticated;

-- ---------- A shop can be deleted once it has no order in progress ----------
-- Past orders keep the shop's name, items and prices, so reports don't change.
alter table orders alter column restaurant_id drop not null;
alter table orders drop constraint orders_restaurant_id_fkey;
alter table orders add constraint orders_restaurant_id_fkey
  foreign key (restaurant_id) references restaurants(id) on delete set null;
create index on orders (restaurant_id);

create function guard_shop_delete() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if exists (select 1 from orders where restaurant_id = old.id
             and status in ('placed', 'confirmed', 'out_for_delivery')) then
    raise exception 'SHOP_HAS_ACTIVE_ORDERS';
  end if;
  return old;
end $$;
create trigger trg_guard_shop_delete before delete on restaurants
for each row execute function guard_shop_delete();
```

## Clean start, the very last step

The owner wants to begin with an empty app and add the first shop himself. After **all** tests have passed and the release is published:

1. Count and note the rows in `orders`, `restaurants`, `menu_items` and `auth.users`.
2. Save this as `supabase/clean_start.sql`, **outside** the migrations folder, so it never runs by itself. Then run it once:

```sql
-- FattaFat clean start. Run by hand, once. NOT a migration.
-- Deletes all shops, items, orders, reviews and customers.
-- Keeps the admin, settings, delivery area and fees, and shop types.
begin;
do $$ begin
  if not exists (select 1 from auth.users where raw_app_meta_data ->> 'role' = 'admin') then
    raise exception 'No admin found. Nothing was deleted.';
  end if;
end $$;
delete from orders;         -- also order items, costs and reviews
delete from restaurants;    -- also categories and items
delete from find_order_tries;
delete from auth.users where coalesce(raw_app_meta_data ->> 'role', '') <> 'admin';
alter sequence order_seq restart with 1;   -- the next order is FF-0001
commit;
```

3. Delete all photos in the storage bucket `images` through the Storage API or the dashboard, not with SQL.
4. Check: no shops, items, orders or customers. The admin can still sign in. Settings, delivery area, fees and shop types are unchanged. Order numbers start at FF-0001.
5. Open the app as a customer: every page looks right when empty. Home says shops are coming soon.
6. Don't add sample shops or test orders afterwards, and make sure no migration or seed file brings the old samples back.

**Phones that used the app before** still hold a sign-in, a cart and order links from the deleted data. The app must notice this and start fresh by itself: get a new anonymous sign-in when the old one is refused, empty a cart whose shop is gone with "This shop is no longer available", and never show an error or a blank page. Test this with a browser that had a cart and an order before the clean start. Test it before step 2 by deleting an Autotest shop and its Autotest sign-in while that browser still has them.

## Checks

- [ ] Forgot your order number opens WhatsApp with the right message, with and without a phone
- [ ] "Tracking link not sent" shows until the link is sent
- [ ] Admin search finds an old order by phone in any format, by number and by name
- [ ] An order for yourself is exactly as before, with no extra fields
- [ ] An order for someone else: the admin sees both people, the rider text has the receiver, and tracking shows neither
- [ ] Every customer page except Home has breadcrumbs in the same place, each link goes to the right page, and a 60-letter shop name stays on one line at 360 px
- [ ] Cart panel: record its height while scrolling slowly from top to bottom and back, with 1, 2, 5 and 20 items in the cart, on a shop with 2 items and one with 40, at 1366 × 768, 1600 × 830 and 1920 × 1080. **The height never changes while scrolling**, no item is cut off by the address box, and the panel never covers the footer
- [ ] The same at 125% and 150% browser zoom
- [ ] A garments shop shows no knife and fork anywhere, and no customer text says "food" outside the hero headline
- [ ] Place an order while 10 older ones are listed: the new one is on top, the only filled red card, and pulses 3 times. After Confirm it moves to In progress and turns blue
- [ ] Orders matches `FattaFat orders design.png`. The filters take one row at 360, 768, 1366 and 1920 px, and the first order is visible without scrolling at 1366 × 768
- [ ] Status and date filters work alone and together, the counts match the database, and Back and refresh keep them
- [ ] In a black and white screenshot, each status can still be told apart by its symbol and word
- [ ] The dashboard matches `FattaFat dashboard design.png` at 375, 768, 1280 and 1920 px. At 1280 × 720 the first live orders are visible without scrolling
- [ ] Live orders with 0, 1, 6 and 30 orders, all in one status: no empty columns, right counts, rows move by themselves when a status changes
- [ ] Undo after Send out and Mark delivered restores the status for the admin and the customer
- [ ] An order confirmed yesterday shows "Since yesterday" and appears in Needs attention
- [ ] Home for a customer with 0, 1 and 10 past orders is exactly the same page. No "Order again" on Home, but it works in My orders
- [ ] The order bar shows with an active order, stays closed after closing, a status change and a refresh, and returns only after a new order
- [ ] My orders, footer, shop page and buttons match `FattaFat customer design.png` on computer and phone, with 0, 1 and 25 orders
- [ ] Measure every button, chip and menu entry: only the sizes in section 17, and a 48 px touch area on phones
- [ ] Upload a wide, a tall and a square photo and a transparent logo for a shop and an item: each is fully visible, not stretched, everywhere it appears
- [ ] The footer loads no map picture, and its radius, hours and shop types follow the settings
- [ ] The screenshots of section 19 are in the test report, with what was corrected
- [ ] Every row of section 20 is changed, in the app and in `index.html`. Search for restaurant, food, menu, browser, hub and section in the texts: only correct uses remain
- [ ] The shimmer matches the real layout on every listed page, and doesn't show for live updates
- [ ] Log in with 5 old orders waiting: complete silence
- [ ] The new order banner leaves after 8 seconds, stays away when changing pages, and returns only for the next new order. The page content never moves
- [ ] The red count on Orders is right after a new order, a confirm and a cancel, on computer and phone, and disappears at 0
- [ ] Store on: three short beeps. New order: one tone. Nothing repeats after 1 minute
- [ ] Cancel works while Placed, on phone and computer, and the admin sees it live. It is refused after Confirm
- [ ] Items lists every shop's items, never the shops. All, one shop, category, availability and search each show the right items and count
- [ ] Price, availability and Edit work from the list, keep the place in it, and show on the customer side at once
- [ ] Every delete button and dialog names the thing. Test with a 60-letter name on a phone
- [ ] A shop with only past orders is deleted, and those orders, tracking links and reports look the same as before
- [ ] The three delete dialogs show the right counts and words for 0, 1 and many orders, and switch live when a new order arrives
- [ ] A shop with an order in progress, and a type with shops, are refused with the right message
- [ ] Delivered and cancelled orders can be deleted, one or many, orders in progress can't, and the reports are right afterwards
- [ ] A customer can be deleted with all their orders, but not while an order is in progress
- [ ] With `ADMIN_PATH` set, the panel opens there and survives a refresh, and `/admin` shows page not found
- [ ] The real admin address appears nowhere in the repository or release notes
- [ ] All older tests still pass, except those for the repeating alarm, which are replaced
