# Changelog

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
