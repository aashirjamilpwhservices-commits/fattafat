# FattaFat v1.4.0 test report

Tests follow `FATTAFAT_V1.4.md`. Unless a line says otherwise, a test ran in headless Chromium against the release build, served by Apache with the release `.htaccess`. Every request to the database was answered by a local copy of test rows, so no live data was read or changed. Test names start with "Autotest". Where a customer and the admin had to see each other's changes, both pages ran at the same time on one shared copy of the data, which sends live updates the way the app expects them. "v1.3.0" means the published v1.3.0 zip, served next to the new build.

The real admin address appears nowhere in this report. The local build used `/admin`.

## Database update

`supabase/migrations/20261230000000_v1_4.sql` was run once on the live database at the start (step 1). It keeps all data.

Two things were done in the app instead of the database, because changing live data was not allowed in this release:

- **Hiding empty shops.** The app asks the database which shops have at least one available item and shows customers only those, on the first screen before the app loads too. Checked on the live database, read only: it has 4 item categories and no items, and the question answers "none", so the filter is understood by the live server.
- **The closed message default.** The live message was left as it is. The app treats a message that is still exactly the old default as the new default.

## Reproduced first, then fixed

Each point marked "reproduced" in the spec was run on the old app first, then on v1.4.0.

| Point | Old app | v1.4.0 |
|---|---|---|
| 1, wording | 3 of 9 wording checks passed | 9 of 9 |
| 2.1 New shop category | Stayed on the Shops page | Opens the category with "Autotest Garments was added. Now add the first autotest garments shop." |
| 2.2, 2.8 New shop | Opened Details with `?tab=details&saved=1` in the address | Opens Items with the two steps; the address is clean; a reload shows no message |
| 2.3 Save in view | The shop form's Save was below the screen; the item dialog's Save at y 788 and 872 in a 650 and 740 px window | Save in view in every form at 1366 × 650 and 375 × 740 |
| 2.4 Empty name | No focus, no message | Cursor in the field, field scrolled into view, "Check the marked fields" beside Save |
| 2.5 Moved shop | Opened under the old category | Opens under the new one |
| 2.6 Item list after save | After a click outside and Esc: 2 rows instead of 3 | 3 rows each way (outside, Esc, Done) |
| 2.7 Save and add another | The cursor went to Price; Save on an empty form didn't close | Back to Item name; an empty Save closes |
| 2.9 Unsaved changes | Esc, a click outside, Cancel and a menu entry left without asking | "Leave without saving?" with Keep editing (text kept) and Leave; without changes it closes at once |
| 2.10 Empty shop | Listed for customers in all 4 cases (no category, a category without items, only an unavailable item, an available item) | Hidden until it has an available item; amber note in admin |
| 2.11 Same name | Saved a second Zaiqa | Asks "There is already a Zaiqa in Restaurants. Add another one?" for shops and item categories |
| 2.12 Price 0 | Accepted | "Enter a price above 0" |
| 2.13 Arrows | Disabled and active arrows looked the same (darkest pixel 28 and 28) | Disabled ones are light (182 against 28) |
| 2.14 Saved message | Spanned the whole width (x 16 to 1350), over the side menu | As wide as its text (x 774 to 848), bottom centre of the content |
| 2.15 Phone bar | Dashboard, Orders, Items, More | Dashboard, Orders, Shops, Items, More |
| 3 Phone fields | All 6 fields took letters, 12 digits, "+92 300 1234567" as typed, and gave no message for a short number | All 6: digits only, 11 at most, +92, 0092 and dashes turned into 03001234567, messages for short and wrong numbers, the message goes while typing |
| 5 Reconnecting | 10 short drops showed "Reconnecting" for 10 s; a 60 s block showed it the whole time; it stayed after the connection was back (step 2) | See Checks |
| 6 Location search | At 390 × 844 and 412 × 915 the search lost the keyboard 3 times out of 3; at 360 × 640 Confirm location was hidden | Text and keyboard kept 3 of 3 at 360, 375, 390 and 412 px wide; Confirm location fully visible (48 of 48 px) |

The admin results: 2 of 45 checks passed on the old app, 45 of 45 on v1.4.0.

Note on point 5: a rerun on the v1.3.0 zip with today's test did not show the bar, while the run in step 2 on the unchanged code did. The new app passes the same test either way.

## Checks

| Check | Result |
|---|---|
| Add-button names | Pass. Unit tests for places (Restaurants → Add restaurant, Bakeries → Add bakery, Pharmacy, Dhaba, Mart and the rest), other names (Garments → Add garments shop), capitals (ABC → Add ABC shop), the page title and the empty state |
| Empty app → first item at 1366 × 650 and 375 × 740, Save always visible | Pass, 30 of 30: No shop categories yet → Add shop category → the category opens with its next step → Add autotest garments shop (page titled the same) → the shop opens on Items with the two steps, step 2 waiting → Add item category → step 2 active → Add item → listed, steps gone, amber note gone. Save was in view at every step |
| Save with an empty name focuses the field | Pass in every form, at both sizes: Add shop category, the shop form, Add item category, Add item, Edit item on the Items page, Settings, Delivery area, the delivery fee row. Screen readers read "Check the marked fields" too |
| A moved shop opens under its new category | Pass |
| Save and add another, then close by outside click, Esc and Done | Pass: the item is listed each time |
| Refresh: no dialogs or old messages come back | Pass |
| Typed text is never lost | Pass: unsaved text in Settings and Delivery area survives the store and rider switches and is saved after; "Leave without saving?" appears in dialogs (Esc, click outside, Cancel) and on the shop form before a menu entry |
| An empty shop is hidden, and appears after its first available item | Pass at 1366 and 375 px: on Home, in search, under its chip, at its own address ("We couldn't find this shop") and on the first screen before the app loads |
| Phone fields | Pass (see the table above) |
| Find my order with the orderer's and the receiver's number | Pass (step 2) |
| Live drops 10×, a 5-minute block, offline | Pass with a full 300 s block: no message on 10 short drops or the block, a new order reached the admin in 0.9 s during the block, offline showed "No internet" after 8 s, and it went away within 0.1 s once back |
| Location search at 640, 740, 844, 915 px high | Pass, 3 of 3 at each size |
| No double "(optional)" | Pass. A unit test reads every optional label |
| Hero compared with v1.3.0 | Pass. Pixel comparison at 320, 375 and 1366 px, with and without a location: only the white bar changed. At 768 px the how-it-works steps now sit under the hero, as section 8 asks for tablets |
| No steps on phone Home; 12 px at 320, 375, 1366 | Pass: pin and See shops 12 px from the bar's ends, the button 36 px high with 10 px above and below, touch area 48 px; no steps below 600 px; the first screen before the app loads measures the same |
| Checkout without a location shows no amount | Pass: "Place order" and "The receiver pays in cash. Please let them know."; with a location "Place order, Rs 650" |
| The full way as customer and admin | Pass, 13 of 13, both open together (below) |

## First-time walk (step 7)

On an empty app, with the admin at 1366 × 768 and a customer at 390 × 844 open together:

1. The customer sees no shops and no error.
2. The admin adds the shop category Autotest Garments and the shop Autotest Khan Garments. The customer still sees no shop, because it has no items.
3. The admin adds the item category Autotest Shirts and the item Autotest Kurta, Rs 1,500. The customer now sees the shop and the Autotest Garments chip, and the shop page lists Autotest Kurta.
4. The customer adds it, sets a location and fills in the name, phone and address. The button says "Place order, Rs 1,600". Order placed, FF-0010.
5. The admin sees the order with the customer's name and the item, and confirms it.
6. Without reloading, the customer sees "Your order FF-0010 is confirmed. The shop is getting it ready."

## Also found and fixed while testing

| Seen | Fixed |
|---|---|
| On phones, the two steps squeezed "Add an item category" into three lines beside its button | The button goes under its step on narrow screens |
| In dialogs, the cursor did not come back to the empty field after Save | The field takes the keyboard back once the tap has settled |
| Screen readers did not read "Check the marked fields" inside dialogs | It is its own item for screen readers now |
| With a message showing, the item dialog's buttons broke onto two lines | Wide: one line; narrow: the message above the buttons |
| Settings and Delivery area lost typed text when a switch on the same page reloaded it | The form stays for the whole visit |

## The published zip

`fattafat-web-v1.4.0.zip` was downloaded from the GitHub release, unpacked into an empty folder and served by Apache with its own `.htaccess`. The release log had no warning about the admin address, so the build used the `ADMIN_PATH` secret.

- `check.html`: "Everything works. All files are sent compressed (Brotli)."
- The app files come from the `v1.4.0/` folder, compressed.
- `/admin` is not the panel; the panel opens at the address from the secret, and its pages stay under it.
- Customer Home lists shops with items and hides the shop without one.
- A tracking link opens after a refresh.
- The whole first-time walk above passed again on the zip, 13 of 13, with no page errors.

## Not tested

- The live server could only be checked for empty shops in the "no items" case, because the live data has no items and no test data was added to it. The case with items was tested with the local copy.
- Phone keyboards were imitated by making the window 300 px shorter, not on real phones.
- Whether the repository has the `ADMIN_PATH` secret can't be read from here. The release log says whether the build used it.

## Left as it is

- The new order banner covers the page title and the top-right button for its 8 seconds without moving the page, as v1.3.0 decided. It pauses while the pointer is on it and has a close button.

## Screenshots

In `docs/test-screenshots/v1.4.0/`: the empty app to the first item on a phone and a computer, the two steps on a phone, the customer's walk, the Saved message, checkout and the dashboard, and a dialog with a marked field.
