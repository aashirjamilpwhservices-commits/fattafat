# Order alerts (v1.5)

FattaFat can send the admin a notification for every new order, also when the
admin page is closed. It uses free web push: no paid service, no app store.

## Already set up

- The `admin-alert` function in Supabase sends the notifications.
- Its two secrets (the private VAPID key and the alert key) are saved only in
  the function's secrets in Supabase. They are not in this repository.
- The database knows the function's address and the alert key through two
  Vault entries, `admin_alert_url` and `admin_alert_key`.

Nothing else is needed on the server. If one of these is ever removed, the
Settings card says "Order alerts aren't set up yet", and orders still work.

## Turn alerts on, on each device

Each phone or computer is turned on separately. Every device with alerts on
gets its own notification.

**Computer or Android phone (Chrome, Edge, Firefox, Samsung Internet)**

1. Open the admin panel and sign in.
2. Go to Settings, "Order alerts on this device", and tap **Turn on**.
3. Allow notifications when the browser asks.
4. Tap **Send a test**. A notification arrives within a few seconds.

On Windows, Chrome must be running, also in the background.

**iPhone or iPad (iOS 16.4 or later)**

1. Open the admin panel in Safari.
2. Tap Share, then Add to Home Screen.
3. Open FattaFat admin from the Home Screen.
4. Sign in, go to Settings and tap **Turn on**, then allow notifications.

## Good to know

- The sound is the device's own notification sound. Change it in the
  device's notification settings.
- While the admin page is open and in front, the app plays its own tone and
  no notification is shown. When the page is hidden, minimised or closed,
  only the notification sounds.
- Signing out turns alerts off on that device. Other devices keep theirs.
- Settings lists every device with alerts. Remove one there if a phone is
  lost or given away.
- If notifications were blocked, allow them in the browser's site settings
  and tap Try again.
- Notifications never show a customer's name, phone or address.
