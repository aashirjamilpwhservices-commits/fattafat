# FattaFat update: v1.5.0

**Status: final.** Build everything in this file. `FattaFat no rider design.png` belongs to section 3. It was made from the live v1.4.0 screens and shows only the new messages. Everything else on it stays as it is today, and the shops and prices are examples.

v1.4.0 is finished and live. Don't build it again. This file has only what changes after it, and wins over older files. Everything it doesn't mention stays exactly as it is, above all the look of the hero.

## 1. Closed store: one true message

What happened in testing: the label said "Ordering starts at 9:00 AM" and the line below it said "Shaam 9 baje se order karein". The second line is a text the owner typed in Settings, so it never follows the real hours. Also, with the store switched off **by hand** during opening hours, the label still said "Ordering starts at 12:00 AM", which isn't true.

**The app writes both lines itself, from the real state.** The admin can't type a time any more.

| State | Label in the hero | Line below the headline |
|---|---|---|
| Open | as today | as today: "Talagang ki pasandeeda dukanon se, seedha aap ke darwaze par." |
| Switch on, outside the hours | Closed now. Opens at 9:00 AM | Abhi orders band hain. **Subah 9 baje** se order karein. |
| Switched off by hand, at any time | Closed for now | Abhi orders band hain. Thori dair baad dobara dekhein. |

- The word before the time comes from the opening hour: 4:00 to 11:59 **Subah**, 12:00 to 15:59 **Dopahar**, 16:00 to 18:59 **Shaam**, 19:00 to 3:59 **Raat**. 9:00 is "9 baje", 9:30 is "9:30 baje", 0:00 is "Raat 12 baje", 12:00 is "Dopahar 12 baje".
- Never show an opening time while the switch is off, because nobody knows when it will be switched on.
- Use the same two states everywhere: shop page, cart, checkout, order errors, and the preview in Settings. Checkout with the switch off says "We're closed for now. Please try again later.", without hours.
- **Remove the field Closed message from Settings.** Don't show the saved text anywhere. The column `settings.closed_message` stays in the database, unused.
- Under the Store open switch in Settings, say what happens: on "Customers can order from 9:00 AM to 11:00 PM", off "Nobody can order until you switch it on again".
- The state changes by itself on open pages when the hour is reached or the switch is used.

## 2. See shops always goes to the shops

What happened in testing: with no shop added, a first-time visitor who tapped See shops got the map. Later the same button scrolled down.

**Cause:** `_findFood` in `lib/customer/home_page.dart` opens the location picker whenever no location is saved.

- **See shops only scrolls to the shops section, always**: with or without a saved location, with many shops or none. With none, it stops at "Shops are coming soon".
- The location is asked for when the customer taps **Set your location**, and at checkout, as today.
- The same for a tap made before the app has loaded (`action:find` in `web/index.html`), and for See shops on other pages.
- It scrolls so that the title of the section is visible below the top bar, also on phones.

## 3. No rider: say it at the start, not at the map

What happened in testing: with Rider available off, the customer filled a cart and heard about it only in the map at checkout.

Treat "no rider" like "closed": **the customer sees it before choosing anything**, can still look around and fill the cart, and can't check out.

| Place | What the customer sees while no rider is available |
|---|---|
| Hero label on Home | **No rider available right now**, symbol `two_wheeler` |
| Line below the headline | The owner's message from Delivery area. If it is empty: "Abhi rider available nahi hai. Thori dair baad try karein." |
| Shop page, under the shop's name | Amber box (`InfoBanner.warning`, symbol `two_wheeler`): "No rider available right now. Fill your cart and order when a rider is back." |
| Cart and cart panel | The same amber box directly above Checkout: "No rider available right now. Your cart is saved. Order when a rider is back." Checkout is disabled |
| Checkout, if it was already open | The box of the cart, directly above Place order, which is disabled. Everything typed stays |
| Location picker | No error about the rider. It checks only the distance, and the location can be saved |

- **The shops stay open.** They keep their Open label and normal colours, and Home never says "All shops are closed right now" because of the rider.
- Everything is live. When the rider is back, the messages leave and the buttons work without a refresh. If the customer has items in the cart, show one short message once: "A rider is available again. You can order now."
- The cart stays saved.
- If the store is closed too, show only the closed message of section 1.
- One shared rule for all pages, such as `orderingState` with open, closedByHours, closedByHand, noRider. No page decides this for itself.
- `delivery_quote` still answers `RIDER_UNAVAILABLE`, and `place_order` still refuses. The picker compares `distance_km` with the radius from the settings.

## 4. FattaFat picks shows from the first item

What happened in testing: 1 and 2 picked items didn't show, and after deleting one of three, all disappeared. That was a rule of v1.3. **It is cancelled.**

- Show the section with **1 or more** available picks. With 0 there is no section.
- 1 or 2 cards keep the normal card size and start at the left. They are never stretched.
- Remove `Sizes.minPicks`. The help text in admin becomes "Shown on Home".
- Turning a pick on, off, or deleting the item changes Home at once.

## 5. The category filters show from the first category

What happened in testing: with only Garments turned on, Home showed no filters at all, not even All. They appeared only after Bakery was added.

**Cause:** `types.length > 1` in `lib/customer/home_page.dart`, and the same rule in the first screen of `web/index.html`.

- Show **All and every shop category that is turned on, from the first one**. With only Garments: All, Garments. With Garments and Bakery: All, Garments, Bakery.
- With no category turned on there are no filters.
- All is chosen at the start. If the chosen category is turned off or deleted, the choice goes back to All.
- A new, renamed, hidden or deleted category changes the filters at once, without a refresh.
- Change Flutter and `web/index.html` together, so the row doesn't appear late or jump when the app takes over.
- Nothing else about the filters changes: same place under the search, same look, same order.

## 6. Order alerts when the admin page is closed

Today the tone plays only while the admin page is open. When it is closed, the store stays open and orders arrive, but nobody hears them. Add **web push notifications** for the admin, free of charge.

**What sends one, once per event:** a new order, a customer's cancellation, and "I didn't get it". Nothing else, and never a repeat.

| Event | Title | Text |
|---|---|---|
| New order | New order FF-0016 | Khan Garments, 3 items, Rs 1,450 |
| Cancelled by the customer | FF-0016 was cancelled | The customer cancelled it |
| Not received | FF-0016: not received | The customer says it didn't arrive |

No name, phone or address, because it can show on a locked screen. A tap opens that order in admin (the login first, if needed) and uses an admin tab that is already open.

**Turning it on.** Settings gets a card **Order alerts on this device**:

- Text: "Get a notification for every new order, also when this page is closed." Button **Turn on**. Only this tap asks the browser for permission, never by itself.
- When on: "On for this device", **Send a test** and **Turn off**. Below it a list of all devices, such as "Chrome on Windows", each with a remove button.
- Permission blocked: "Notifications are blocked for this site. Allow them in the browser's site settings, then try again."
- iPhone and iPad: web push works only from the Home Screen (iOS 16.4 or later). Show the steps: Share, Add to Home Screen, open FattaFat admin from there, Turn on. For this, admin pages use their own `admin.webmanifest` with the name "FattaFat admin", `display: standalone` and **no** `start_url`, so the icon opens the page it was added from. Never write the admin address in this file.
- On Windows, below the button: "Chrome must be running, also in the background."
- **Sign out removes this device**, so no alerts reach someone who is signed out.
- While the store is open and no device has alerts, Needs attention on the dashboard shows "Order alerts are off" with "You won't hear new orders when this page is closed" and **Turn on**.

**Several devices.** The same admin can be signed in on a laptop and a phone. Alerts are turned on for each device separately, and **every device with alerts on gets its own notification**. Turning off or signing out on one doesn't change the others. When an order was already confirmed on one device, a tap on the notification on another opens the order with its real status.

**The sound** of a notification is the device's own notification sound: browsers don't allow a website to choose another one. Ask for vibration on phones, and never set `silent`. Under the card, one line says: "The sound follows this device's notification settings."

**One sound per device, never two:**

| Admin page on this device | Result |
|---|---|
| Open and visible | The app's tone and banner, as today. No notification |
| Open but hidden or minimised | Only the notification with the device's own sound, if alerts are on here. Otherwise the app's tone, as today |
| Closed | The notification with the device's own sound |

**How it is built**

- `web/admin-push-sw.js` in the root folder: only `push` and `notificationclick`. No `fetch` handler and no cache, so it can never serve an old version. Register it only after Turn on. Send it with `Cache-Control: no-cache`. It keeps the notification on screen until it is closed (`requireInteraction`), with the order as `tag`.
- An Edge Function `admin-alert`, called by the database with the migration below. It accepts only calls with the right `x-alert-key`, reads the order with the service role inside the function, and sends to every row of `push_devices` with VAPID and high urgency. With `device_id` it sends only the test to that device. When the push service answers 404 or 410, it deletes that device.
- Use a small, maintained library that works in Deno, or the Web Crypto API.
- **Keys:** make the VAPID pair and a random alert key yourself. The private key and the alert key go only into the Supabase function secrets, and the address and alert key into Vault as `admin_alert_url` and `admin_alert_key`. The public VAPID key may be in the app. Never print or commit the others, and don't put them in a migration.
- Everything must fit in the free plan. No paid service, and no Firebase or OneSignal account.
- If you can't create the function, its secrets or the Vault entries with the access you have, build everything else, and give the owner exact steps for what is left. Until then the app works as before, and the card says "Order alerts aren't set up yet".

**An alert must never stop an order.** The database part catches every error, and it was tested that an order is still placed when sending fails.

## Database migration

Save as `supabase/migrations/20261231000000_v1_5.sql` and run it once, after the v1.4 migration. It was tested on top of the older migrations, with stand-ins for `pg_net` and Vault. The live v1.4.0 site keeps working after it.

```sql
-- FattaFat v1.5.0. Run once, after the v1.4 migration. Keeps all existing data.
create extension if not exists pg_net;

-- ---------- Devices that get order alerts, also when the admin page is closed ----------
create table push_devices (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  endpoint text not null unique check (endpoint ~ '^https://' and length(endpoint) <= 2000),
  p256dh text not null check (length(p256dh) <= 300),
  auth text not null check (length(auth) <= 100),
  label text not null check (length(label) between 1 and 60),   -- "Chrome on Windows"
  admin_url text not null check (admin_url ~ '^https?://' and length(admin_url) <= 300),
  created_at timestamptz not null default now()
);
alter table push_devices enable row level security;
revoke all on push_devices from anon, authenticated;
grant select, delete on push_devices to authenticated;
create policy push_devices_admin on push_devices for all to authenticated
  using (is_admin()) with check (is_admin());

create function save_push_device(p_endpoint text, p_p256dh text, p_auth text, p_label text, p_admin_url text)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not is_admin() then raise exception 'NOT_ALLOWED'; end if;
  insert into push_devices (user_id, endpoint, p256dh, auth, label, admin_url)
  values (auth.uid(), p_endpoint, p_p256dh, p_auth, p_label, p_admin_url)
  on conflict (endpoint) do update set user_id = excluded.user_id, p256dh = excluded.p256dh,
    auth = excluded.auth, label = excluded.label, admin_url = excluded.admin_url;
end $$;

-- ---------- Tell the Edge Function, once per event ----------
-- The address and key come from Vault. Without them nothing is sent, and an
-- alert that fails must never stop an order.
create function send_admin_alert(p_event text, p_order_id uuid, p_device_id uuid default null) returns void
language plpgsql security definer set search_path = public as $$
declare v_url text; v_key text;
begin
  select decrypted_secret into v_url from vault.decrypted_secrets where name = 'admin_alert_url';
  select decrypted_secret into v_key from vault.decrypted_secrets where name = 'admin_alert_key';
  if v_url is null or v_key is null then return; end if;
  perform net.http_post(
    url := v_url,
    body := jsonb_build_object('event', p_event, 'order_id', p_order_id, 'device_id', p_device_id),
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-alert-key', v_key));
exception when others then
  raise warning 'Admin alert not sent: %', sqlerrm;
end $$;
revoke execute on function send_admin_alert(text, uuid, uuid) from public, anon, authenticated;

create function order_alert() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' then
    perform send_admin_alert('new_order', new.id);
  elsif new.status = 'cancelled' and old.status <> 'cancelled' and new.cancelled_by = 'customer' then
    perform send_admin_alert('customer_cancelled', new.id);
  elsif new.not_received_at is not null and old.not_received_at is null then
    perform send_admin_alert('not_received', new.id);
  end if;
  return null;
end $$;
create trigger trg_order_alert after insert or update on orders
for each row execute function order_alert();

create function test_push_device(p_device_id uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not is_admin() then raise exception 'NOT_ALLOWED'; end if;
  perform send_admin_alert('test', null, p_device_id);
end $$;

revoke execute on function save_push_device(text, text, text, text, text), test_push_device(uuid), order_alert() from public, anon;
grant execute on function save_push_device(text, text, text, text, text), test_push_device(uuid) to authenticated;
```

## Checks

- [ ] Hero and all other places with the hours 9:00 AM, 9:30 AM, 12:00 PM, 5:00 PM, 9:00 PM and 12:00 AM: the word (Subah, Dopahar, Shaam, Raat) and the time agree with the label
- [ ] Switch the store off during opening hours: no time is shown anywhere. Switch it on: everything is back without a refresh
- [ ] The text "Shaam 9 baje se order karein" that is saved now doesn't appear anywhere
- [ ] See shops in a new private window, without a location: with 0, 1 and 10 shops, on phone and computer, also tapped before the app has loaded. The map never opens
- [ ] Rider off matches `FattaFat no rider design.png` on phone and computer: visible on Home, shop, cart and checkout before any location is set, and the shops still look open. Items can be added. Rider on again: checkout works without a refresh and the cart is still there
- [ ] Rider off while a customer is filling in checkout: nothing typed is lost, and no order is created
- [ ] Picks with 0, 1, 2, 3 and 8 items, and after deleting one: always the right number
- [ ] Category filters with 0, 1, 2 and 6 categories, on phone and computer, in the first screen and in the app: with one category, All and that category show
- [ ] Alerts: page visible, minimised, tab closed, and signed out. Exactly one sound for each order, none after signing out
- [ ] Alerts on two devices: both get one notification for the same order. Turn one off: only the other gets it
- [ ] An order is placed normally when the function is down, the key is wrong, or no device is saved
- [ ] The function refuses a call without the right key. Nobody but the admin can read or add devices
- [ ] The admin address, the private VAPID key and the alert key aren't in the repo, the logs or the release notes
- [ ] The hero looks the same as in v1.4.0 when the store is open
