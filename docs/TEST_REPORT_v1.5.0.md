# FattaFat v1.5.0 test report

Tests follow `FATTAFAT_V1.5.md`. Unless a line says otherwise, a test ran in headless Chromium against the release build, served by Apache with the release `.htaccess`. Every request to the database was answered by a local copy of test rows, so no live data was read or changed, and the store switch, the rider switch and the shop categories were changed only in that copy. Test names start with "Autotest". Where a customer and the admin had to see each other's changes, both pages ran at the same time on one shared copy of the data, which sends live updates the way the app expects them. "v1.4.0" means the published v1.4.0 zip, served next to the new build.

The real admin address appears nowhere in this report. The local build used `/admin`.

## Database and server

- `supabase/migrations/20261231000000_v1_5.sql` (from the spec) was run once on the live database. It only adds things: the `push_devices` table, its functions and the order trigger.
- `supabase/migrations/20261231000001_v1_5_alert_access.sql` was added and run: this project gives the server's own role no table access, so the alert function could not read the order. It may now read orders, order items and devices, and remove a device that is gone.
- The `admin-alert` function was deployed. The private VAPID key and the alert key are only in the function secrets; the function address and the alert key are in Vault as `admin_alert_url` and `admin_alert_key`. No key was printed or written to a file in the repository.

## Reproduced first, then fixed

Sections 1 to 5 were run on the published v1.4.0 first, then on v1.5.0, with the same test.

| Section | v1.4.0 | v1.5.0 |
|---|---|---|
| 1 Closed messages | "Ordering starts at 9:00 AM" with the saved "Shaam 9 baje" line; switched off still showed "Ordering starts at 12:00 AM" | "Closed now. Opens at 9:00 AM" / "Subah 9 baje"; switched off "Closed for now", no time |
| 2 See shops | Opened the map | Scrolls to the shops only |
| 3 No rider | No message anywhere before a location | Shown on Home, shop, cart and checkout |
| 4 Picks | 1 or 2 picks didn't show | Shown from 1 pick |
| 5 Filters | One category showed no chips (app and first screen) | All plus the category |

Totals: 3 of 37 passed on v1.4.0, 37 of 37 on v1.5.0.

## Checks

| Check | Result |
|---|---|
| Opening at 9:00 AM, 9:30 AM, 12:00 PM, 5:00 PM, 9:00 PM and 12:00 AM | Passed at 390 and 1366 px: Home, first screen, shop page and cart agree ("Subah 9 baje", "Subah 9:30 baje", "Dopahar 12 baje", "Shaam 5 baje", "Raat 9 baje", "Raat 12 baje") |
| Switched off during the hours | Passed at 390 and 1366 px: no time on Home, first screen, shop, cart or checkout; checkout says "We're closed for now. Please try again later." with Place order off. Switched on: Home and checkout open again without a refresh |
| Shop page while switched off | The shop reads Closed and its own hours are hidden, so no time shows (found in this step and fixed) |
| The saved "Shaam 9 baje se order karein" | Appears nowhere (the old text was kept in the test data on purpose) |
| The opening hour reached on an open page | The page turned Open by itself, without a refresh |
| See shops without a location | Passed with 0, 1 and 10 shops at 390 and 1366 px, also tapped before the app had loaded: the map never opens and the shops title ends just below the top bar |
| Rider off | Matches the picture on phone and computer: Home label and line, amber box on the shop page, box above Checkout and above Place order, before any location. Shops stay Open and items can be added |
| Rider back | Checkout works without a refresh, the cart and everything typed are kept, "A rider is available again. You can order now." shows once (not with an empty cart) |
| Rider off while filling in checkout | Nothing typed is lost, Place order is off, no order is created |
| Location picker with no rider | No rider error; only the distance is checked |
| Customer and admin together | The admin's Rider and Store switches changed the customer's open checkout within seconds, at 390 and 1366 px, with nothing typed lost and no order created |
| Picks | 0, 1, 2, 3, 6 and 8 picks, and 5 after deleting one of 6: shown live, 1 and 2 cards keep their size |
| Filters | 0, 1, 2 and 6 categories at 390 and 1366 px, in the app and on the first screen; a hidden chosen category goes back to All; a rename is live |
| Settings | No Closed message field; the switch says "Customers can order from 9:00 AM to 10:00 PM" or "Nobody can order until you switch it on again" |
| The hero when open | Pixel for pixel the same as v1.4.0 at 390 and 1366 px |

## Order alerts

| Check | Result |
|---|---|
| Settings card | Text, Turn on, Windows line and sound line shown; no permission is asked until Turn on is tapped |
| Turn on | Saves this device as "Chrome on Windows" with this site's admin address; shows "On for this device", Send a test, Turn off and the device list |
| Service worker | Registered only after Turn on, at the site root, with its own scope; only `push` and `notificationclick`, no fetch handler or cache; sent with `Cache-Control: no-cache` |
| Two devices | A second browser at phone size saved its own row; both are listed; Turn off on one removed only that one; removing a device from the list works |
| Page open and visible | The app's tone plays once; the worker shows no notification |
| Page hidden or minimised, alerts on | No app tone; the notification sounds instead |
| Admin tab closed | The notification shows "New order FF-0016" / "Autotest Khan Garments, 3 items, Rs 1,450", stays until closed, vibrates, is never silent, and opens that order |
| Same order twice | One notification, replaced |
| Tap with an admin tab open | That tab opens the order |
| Signed out | The device row and the browser subscription are removed |
| Blocked | "Notifications are blocked for this site. Allow them in the browser's site settings, then try again." |
| iPhone in Safari | The four Home Screen steps (checked from the screenshot) |
| Manifest | Admin pages use `admin.webmanifest`: "FattaFat admin", standalone, no `start_url`, no admin address; customer pages keep `manifest.json` |
| Dashboard | "Order alerts are off" with Turn on while the store is open and no device has alerts; not shown when a device has alerts or the store is closed |
| Function, live | No key and a wrong key: 401. The right key: 200. The database reaches the function: 200 |
| Function, with stand-in push services | The new order reached both devices and decrypted correctly; a gone device (410) was removed; urgency high; the test went only to its device; cancel and "not received" texts correct; no name, phone or address in any message |
| Orders never stop | On live, in a transaction that was rolled back: an order was saved with a wrong alert key, with the function address dead, and with no alert set up. Afterwards: 0 test orders, Vault unchanged |
| Who can see devices | Without signing in: reading, adding, and the test call are all refused; the function refuses the public key. The table allows only the admin |
| Secrets | The private VAPID key and the alert key are in no file in the repository; the function logs only error messages |

## Nothing older broke

The v1.4 test suites were run again on v1.5.0: admin (45 of 45), the empty-app walk (13 of 13), the first visit (30 of 30), the empty customer screens (14 of 14), the phone fields and the connection messages (same results as v1.4.0). A few checks in the v1.4 forms and section 10 tests no longer pass in this test browser; they fail the same way on a fresh build of v1.4.0, so v1.5.0 did not cause them. The checks about the old Closed message field fail because v1.5.0 removed that field on purpose.

## Not tested

- Real delivery through Google, Mozilla or Apple push servers to a real phone or computer. The test browser can't reach them, so the push itself was checked with stand-in push services and DevTools.
- A real iPhone or iPad. The iPhone card was checked at iPhone size with an iPhone browser name.
- The device's own notification sound and vibration on real hardware.

## Unit tests and analysis

`flutter analyze`: no issues. `flutter test`: 43 tests pass (new: Urdu times, the ordering rule, the time until the next change, device names).

## Screenshots

In `docs/test-screenshots/v1.5.0/`.

## The published zip

`fattafat-web-v1.5.0.zip` was downloaded from the release, unpacked and served by Apache with its own `.htaccess`. The admin address was read from the zip without showing it.

| Check | Result |
|---|---|
| Sections 1 to 5, the same test as above | 37 of 37 |
| The live parts (hour reached, rider back, picks, filters, Settings) | 42 of 42 |
| Order alerts in the browser, at the zip's admin address | 38 of 38 |
| The Checks (opening times, switched off, See shops, filters, customer and admin together) | 102 of 102 |
| The open hero next to the published v1.4.0 zip | Same pixels at 390 and 1366 px |
| `admin-push-sw.js` and `admin.webmanifest` | Served with `Cache-Control: no-cache`; neither contains the admin address |
| `/admin` | Not the admin panel; the panel is only at the private address |
| Release notes | Contain neither key nor the admin address |
| Live database | No Autotest rows left; the owner's real orders FF-0010 and FF-0011 each reached the alert function (status 200, nothing sent because no device is turned on yet) |
