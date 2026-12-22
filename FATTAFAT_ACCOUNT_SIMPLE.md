# FattaFat: simple accounts

This replaces **section 3 (accounts)** of `FATTAFAT_V1.1.md`, and everything about accounts in its sections 12 and 13. Everything else in that file stays the same.

**The idea:** email only. No password for customers, ever.

## What to remove if it is already built

Customer passwords, confirm password, create-account pages, forgot and change password for customers, Google sign-in, "sign out of all devices", and the guest order transfer. The **admin login stays as it is**: email and password at `/admin/login`. Don't build forgot password for the admin.

## At checkout

**How do you want to order?** Two choice chips, as in the design picture:

| Chip | Line under it | Extra field |
|---|---|---|
| **Guest** (already selected) | "You can track this order only on this browser." | None |
| **With email** | "Track your orders on any phone or computer." | **Email**, nothing else |

- Use "With email" instead of "Create account" from the picture, and show only the email field. No code and no waiting at checkout.
- On Place order: call `place_order` first, then `save_account_email(email)`. If the second call fails, the order still stands. Retry it quietly, then show "Add your email" on Order confirmed.
- Remember the email in this browser, choose the same chip next time, and attach it to later orders too.
- A guest can add an email later from Order confirmed or My account.
- "Already ordered with email? Sign in" stays as a small link.

## Top bar

- New visitor: nothing about accounts.
- After the first order on this browser, or when signed in: **My account**.
- On a new device, the Sign in link is on the empty My orders page, at checkout and in the footer.

## Signing in on another device

One small dialog, two steps:

1. **Enter your email.** Call `signInWithOtp(email)`.
2. **Enter the 6-digit code we sent you.** Call `verifyOTP`, then show My account with all orders for that email.

- Resend after 60 seconds. Wrong or old code: "This code is wrong or has expired. Send a new one."
- After step 1 always say "We sent a code to ali@example.com". Don't reveal whether the email has orders. If there are none, My account says "No orders with this email yet".
- If this browser has guest orders, call `save_account_email` with the same email before `verifyOTP`, so they aren't left behind.
- The customer stays signed in until Sign out, so the code is needed once per device.
- If the code can't be sent: "We couldn't send the code. Please call or WhatsApp us."

**Never open an account from an email alone.** The orders contain a name, phone number, home address and map location. Without the code, anyone who knows a customer's email could see where they live.

## My account

- All orders with live status, tracking, delivery confirm, review and Order again
- Name, phone, address and location for the next order, editable
- Email, and **Sign out**. Sign out clears personal details from the browser

For the order list, get orders where `user_id` is the current user **or** `account_email` is the signed-in email. Don't rely on database access alone, because an admin can read everyone's orders.

## Supabase settings

- **Confirm email must stay ON.** The security depends on it. This replaces the older advice to turn it off without SMTP.
- Put `{{ .Token }}` as a 6-digit code in both the **Confirm signup** and **Magic link** email templates, with a simple FattaFat design and no link.
- The owner adds SMTP details in Authentication → Emails → SMTP Settings (a Hostinger mailbox such as `noreply@pwhservices.tech` works). Until then, ordering, guest tracking and My account on the same browser all work. Only signing in on another device waits for it. Say this clearly in the report.

## Database

Save as a new migration that runs after the v1.1.0 one. If the v1.1.0 migration already ran, don't change that file. It has been tested on top of v1.0 and v1.1 with 55 checks.

```sql
-- FattaFat simple accounts: email only, no password. Run after the v1.1.0 migration.

-- The email a customer typed for tracking on other devices
alter table orders add column account_email text
  check (account_email = lower(account_email) and length(account_email) <= 254);
create index on orders (account_email);

-- The signed-in customer's email. Empty for guests. Trusted only because
-- Supabase "Confirm email" is on, so nobody gets a session without the code.
create function my_email() returns text
language sql stable set search_path = '' as $$
  select case when coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false) then null
              else nullif(lower(auth.jwt() ->> 'email'), '') end
$$;

-- Guest adds their email to all orders made on this browser
create function save_account_email(p_email text) returns int
language plpgsql security definer set search_path = public as $$
declare v text := lower(btrim(p_email)); n int;
begin
  if auth.uid() is null or is_admin() then raise exception 'NOT_ALLOWED'; end if;
  if v is null or length(v) > 254 or v !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' then
    raise exception 'BAD_EMAIL';
  end if;
  update orders set account_email = v where user_id = auth.uid();
  get diagnostics n = row_count;
  return n;
end $$;

-- An order is mine if I placed it on this browser, or proved I own its email
drop policy own_orders on orders;
create policy own_orders on orders for select using (
  user_id = auth.uid() or account_email = my_email() or is_admin());

drop policy own_order_items on order_items;
create policy own_order_items on order_items for select using (
  is_admin() or exists (select 1 from orders o where o.id = order_id
    and (o.user_id = auth.uid() or o.account_email = my_email())));

drop policy read_reviews on order_reviews;
create policy read_reviews on order_reviews for select using (
  is_admin() or exists (select 1 from orders o where o.id = order_id
    and (o.user_id = auth.uid() or o.account_email = my_email())));

create or replace function confirm_received(p_order_id uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  update orders set status = 'delivered', customer_received_at = coalesce(customer_received_at, now())
  where id = p_order_id and (user_id = auth.uid() or account_email = my_email())
    and status in ('out_for_delivery', 'delivered');
  if not found then raise exception 'CANNOT_CONFIRM'; end if;
end $$;

create or replace function submit_review(p_order_id uuid, p_rating int, p_comment text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from orders where id = p_order_id
      and (user_id = auth.uid() or account_email = my_email()) and status = 'delivered') then
    raise exception 'CANNOT_REVIEW';
  end if;
  if p_rating is null or p_rating not between 1 and 5 then raise exception 'BAD_RATING'; end if;
  if length(p_comment) > 500 then raise exception 'TEXT_TOO_LONG'; end if;
  insert into order_reviews (order_id, rating, comment)
  values (p_order_id, p_rating, nullif(btrim(p_comment), ''))
  on conflict (order_id) do nothing;
  if not found then raise exception 'ALREADY_REVIEWED'; end if;
end $$;

-- No longer needed: orders are found by email instead of being moved
drop function claim_guest_orders(uuid);
drop function create_guest_claim();
drop table guest_claims;

revoke execute on function save_account_email(text) from public, anon;
grant execute on function save_account_email(text) to authenticated;
grant execute on function my_email() to anon, authenticated;
```

## Checks

- [ ] A guest order needs no email, and a "With email" order needs only the email
- [ ] The order goes through even if saving the email fails
- [ ] Order on a computer with an email, sign in on a phone with the code: the order is there and updates live on **both**
- [ ] Without the right code, no order, name, phone or address is shown
- [ ] A different email shows nothing
- [ ] Two guest orders, then an email added later: both appear on the other device
- [ ] Sign out clears personal details
- [ ] Admin login still works as before
