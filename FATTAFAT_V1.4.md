# FattaFat update: v1.4.0

**Status: final.** Build everything in this file. `FattaFat See shops spacing.png` belongs to section 9. It shows only the white location bar, before and after, not the whole hero.

v1.3.0 is finished and live. Don't build it again. This file has only what changes after it, and wins over older files. All design rules stay the same.

The points marked **(reproduced)** were seen by running the published v1.3.0 app against a test database.

## 1. Admin: shop categories instead of "types"

"Add type" means nothing to an admin. Garments, Bakery and Grocery are **categories of shops**. The order is:

**Shop category** (Garments) → **Shop** (Khan Garments) → **Item category** (Shirts) → **Item** (Blue shirt)

The left menu keeps **Shops**. Two things are called category, so always use the full name.

| Place | Now | New |
|---|---|---|
| Shops page, button | Add type | **Add shop category** |
| Dialog title | Add type / Edit shop type | **Add shop category** / Edit shop category |
| Dialog field | Name, "Grocery, Crockery, Garments" | **Category name**, hint "For example: Restaurants, Garments, Grocery" |
| Dialog switch | Active | **Show in app**, "Turn off to hide this category and its shops" |
| Shops page, line above the cards | Turning a type off hides its shops. | "Choose a category to see its shops." |
| Switch on a card | On | **Show in app**. The same switch has one name everywhere |
| Shop form | Shop type, Choose a shop type, Name | **Shop category**, Choose a shop category, **Shop name** with the hint "For example: Khan Garments" |
| Menu of a category | Edit type | Edit category |
| Other texts | shop type, Shops without a type | shop category, Shops without a category |
| Inside a shop | Add category, Edit category, Category name | **Add item category**, Edit item category, "For example: Shirts" |
| Item form | Category | Item category |

Search the whole app, setup checklist, filters, messages and delete dialogs for "type". Database names don't change.

**The add button inside a category says which kind of shop.** Today "Add garment" sounds like adding a piece of clothing, and unknown names give only "Add shop".

- A category that already names a place gets its singular: Restaurants → **Add restaurant**, Hotel or Hotels → **Add hotel**, Bakeries or Bakery → **Add bakery**, Supermarkets → **Add supermarket**, Super stores → **Add super store**, Pharmacies → **Add pharmacy**, Cafes → **Add cafe**, General stores → **Add general store**.
- Every other category names goods: "Add {name} shop", as written but in small letters: Garments → **Add garments shop**, Grocery → **Add grocery shop**, Crockery → **Add crockery shop**. A name in capitals stays: ABC → **Add ABC shop**.
- The page title when adding uses the same words: "Add garments shop", not "New shop". The empty state too: "No garments shops yet".
- Decide by the last word: restaurant, hotel, bakery, cafe, store, shop, mart, supermarket, pharmacy, dhaba, salon and their plurals are places. Cover it with unit tests for all names above, in capital and small letters.

## 2. Admin: from category to first item without getting lost

Everything here was found by walking the whole way. **(reproduced)**

1. **After saving a shop category, open it**, with "Garments was added. Now add the first garments shop." Today the admin stays on the list with no next step.
2. **After saving a shop, open its Items tab**, not the long Details form again. Show one box: "Khan Garments was added. Now add what it sells." with two numbered steps: 1. Add an item category, 2. Add an item. Step 2 is active after step 1. Today "Add the first item" opens a dialog called "Add category" without saying why.
3. **Save must always be visible.** In the shop form and the item dialog, Cancel and Save are below the screen. Keep them in a bar at the bottom that doesn't scroll, on computer and phone, for every admin form and dialog. Buttons at the right, the main one last.
4. **Save with a missing field seems to do nothing**, because the red text is above the visible part. On an error, scroll to the first wrong field, focus it, and show "Check the marked fields" beside Save.
5. **A shop saved under another category opens under the wrong one.** Add from Restaurants, change the category to Garments, save: the page says Shops › Restaurants › Khan Garments. Cause: `onDone` in `shops_page.dart` looks in the old shop list and falls back to `widget.typeId`. Return the saved category from the form.
6. **A saved item is missing from the list.** After "Save and add another", clicking outside the dialog closes it with `null`, so the list isn't loaded again and still says 0 items. Refresh after every saved item, however the dialog closes.
7. **After "Save and add another"** the form goes back to the top, focus is on Item name and the name field is visible. If all fields are empty, **Save** closes the dialog instead of showing errors.
8. **Dialogs open by themselves after a refresh.** `?add=1` and `?saved=1` stay in the address. Remove them as soon as they are used.
9. **Typed text is lost without a question.** Clicking outside, Esc, Cancel, Back or a menu entry with unsaved changes asks: "Leave without saving?" with **Keep editing** and **Leave**. Without changes it closes at once.
10. **An empty shop is hidden from customers** until it has at least one available item, on Home, in search and in the category chips. In admin it shows an amber "No items yet. Customers can't see it."
11. **The same name twice:** adding a shop or an item category whose name already exists in the same place asks "There is already a Zaiqa in Restaurants. Add another one?" Compare without capitals and spaces.
12. **Price 0** isn't accepted: "Enter a price above 0".
13. **Arrows that can't move** (up on the first, down on the last) look disabled. Today they look the same as the others.
14. The dark "Saved" message is as wide as its text, sits at the bottom centre of the content, and never covers the side menu, Sign out or a dialog's buttons.
15. **Phones:** Shops is hidden under More. The bottom bar becomes Dashboard, Orders, Shops, Items, More.

## 3. Phone numbers: digits only, exactly 11

One shared `PhoneField` for **every** phone number: checkout (own and receiver's), Your details, Find my order, the shop phone, and the contact number in Settings.

- Only digits can be typed. Letters, spaces and signs don't appear. The number keyboard opens. Today the shop phone accepts "ABC".
- It stops at **11 digits**. Today checkout accepts 16.
- Pasted or filled in by the phone: `+92 300 1234567`, `0092300...` and `0300-1234567` become `03001234567`. Convert first, then cut to 11.
- The hint is `03001234567`, without a space, because that is how it is typed.
- On leaving the field, or on Save: fewer than 11 digits "Enter all 11 digits", not starting with 03 "Start with 03, for example 03001234567". The message disappears as soon as the number is right.
- The shop phone stays optional. The database keeps its own check.

## 4. An order for someone else: both can track it

Find my order works with the order number and **either** phone number: the one who ordered or the receiver. Today only the one who ordered finds it.

- The migration below changes `find_order`. The limit of 10 tries per hour counts for each number. The tracking page still shows no names, phones or address.
- Text on Find my order: "Enter the order number and the phone number used for the order. If it was ordered for you, use your own number."
- On Order placed, for an order for someone else: "You and Ammi can both track this order with the order number and your own phone number."
- Only the person who ordered can cancel, confirm it arrived or review it, as today.

## 5. No more "Reconnecting" **(reproduced)**

**Cause:** `lib/data/live.dart` sets `connected` to false on every status that isn't `subscribed`. A live connection that drops for a moment is normal and repairs itself. In the test one short drop showed the bar for 0.8 seconds. When only the live channel was blocked, the bar stayed although the internet worked and the backup check every 20 seconds kept the data fresh.

- **Customers never see it.** Remove the bar and the text "Reconnecting…" from customer pages.
- Repair silently: join again after 1, 2, 5, 10, then every 30 seconds. While the live channel is down, the backup check runs every 5 seconds, so changes still arrive.
- Ignore answers from an old channel after `_close()` and `_open()`: give each channel a number and check it in the callback.
- **Only a real loss of internet is shown**, to both sides: the browser is offline, or the backup check has failed for 20 seconds in a row. Customer: "No internet. Your order is safe, this page updates when you're back." Admin: "No internet. New orders can't arrive until you're back." It disappears by itself.
- The message floats and never pushes the page down.

## 6. Set your location: the keyboard flickers on some phones **(reproduced)**

**Cause:** in `lib/customer/location_picker.dart` the `LayoutBuilder` uses two different layouts, above and below `Sizes.pickerMinHeight` (600). On a tall phone the keyboard makes the space smaller than 600, the other layout is built, the search field is created again and loses focus, the keyboard closes, the space grows, and so on. Tested: at 740 px height it works, at 844 and 915 px the focus is lost.

- Use **one layout** for all heights. Opening the keyboard must never move the field to another place in the widget tree. Give the search field one `FocusNode` that lives in the state.
- While the search field has focus on a phone, show only the search field and its results. The map and the buttons come back afterwards. The map keeps its place and isn't built again.
- **Confirm location is below the screen on most phones** (on 375 × 740 only 9 px of it are visible, and dragging moves the map instead of the page). Keep the address, the fee, **Use my current location** and **Confirm location** in a panel at the bottom that is always visible. The map takes what is left.
- On phones the picker covers the whole screen, also the bottom navigation and the top bar.
- Check every other text field on phones for the same mistake: look for `LayoutBuilder` and height checks around a text field, in checkout, Find my order, reviews, notes, and the admin dialogs.

## 7. "(optional)" appears twice

In "Didn't get your order?" the label is `Note (optional)` and the field adds "(optional)" again. The text `notReceivedNoteLabel` becomes "Note". No label text contains "(optional)" where the field already adds it. Add a test for this.

## 8. Phones: no steps on Home

On phones the three boxes Pick what you need, We call to confirm and Pay cash at your door, with the title How it works, are **removed**. The footer already says the same. On tablets and computers they stay under the hero.

## 9. Hero: equal white space at both ends of the location bar

In the white bar the pin has 16 px of white at its left, but **See shops** has only 4 px at its right. It looks pushed to the edge, most of all on phones.

**Change only the space inside this white bar. Nothing else in the hero changes:** the headline, the line "Talagang ki pasandeeda dukanon se, seedha aap ke darwaze par.", the Open now label, the coloured tiles with symbols, the colours, the sizes and the order all stay exactly as in v1.3.0. The picture shows only the bar, cut out of the hero.

- **12 px at the left before the pin and 12 px at the right after See shops.** The pin symbol has a little empty space of its own, so both ends look the same.
- See shops becomes the Small button of `AppButton`: 36 px high with **16 px side padding instead of 20 to 24**, so the text keeps its room. In the 56 px bar that leaves 10 px above and below. The touch area stays 48 px high.
- The same with and without a chosen location ("Talagang, Delivery Rs 100"), on phones, tablets and computers.
- Change it in Flutter and in the first screen of `web/index.html` (`.ff-find`, `.ff-loc`, `.ff-btn`), so nothing moves when the app takes over.
- At 320 px width the text is shortened with "…", never the button.

## 10. More found while ordering

1. **The amount is wrong until the location is set.** Without a location the button says "Place order, Rs 150" and "The receiver pays Rs 150", without the delivery fee. Until the fee is known the button says only **Place order**, and the receiver's line says "The receiver pays in cash. Please let them know."
2. **"We deliver within 5 km today. You are 5 km away."** makes no sense. When the rounded number isn't larger than the limit, show one more decimal, rounded up: "You are 5.1 km away".
3. **Open 24 hours** instead of "12:00 AM to 12:00 AM" when both times are the same, on the shop page, cards, footer and in messages.
4. An error under a field disappears while typing, as soon as the value is right, not only after leaving the field.
5. **Closed message in Settings:** the default says "Shaam 6 baje se order karein", which is wrong with other opening hours. The new default is "Abhi orders band hain.", and the app adds "Ordering starts at 9:00 AM" by itself. Help text: "Don't write a time here. The app adds it." Change the saved message only if it is still exactly the old default.
6. Customers list: a customer whose only order was cancelled shows "0 orders · 1 cancelled" and "Last order". Count every order: "1 order · 0 delivered · 1 cancelled".
7. Needs attention: "Until then, profit isn't exact." and "To see your profit" say the same. Keep "2 orders need costs" with "To see your profit".

## Database migration

Save as `supabase/migrations/20261230000000_v1_4.sql` and run it once, after the v1.3 migration. It was tested on top of the older migrations. The live v1.3.0 site keeps working after it.

```sql
-- FattaFat v1.4.0. Run once, after the v1.3 migration. Keeps all existing data.

-- ---------- Find my order: the person who ordered and the receiver ----------
create or replace function find_order(p_order_number text, p_phone text) returns json
language plpgsql volatile security definer set search_path = public as $$
declare v_phone text := normalize_phone(p_phone); v_no text; v_token text;
begin
  if v_phone !~ '^03[0-9]{9}$' then return json_build_object('ok', false, 'reason', 'BAD_PHONE'); end if;
  delete from find_order_tries where tried_at < now() - interval '1 day';
  if (select count(*) from find_order_tries
      where phone = v_phone and tried_at > now() - interval '1 hour') >= 10 then
    return json_build_object('ok', false, 'reason', 'TOO_MANY_TRIES');
  end if;
  insert into find_order_tries (phone) values (v_phone);
  v_no := regexp_replace(coalesce(p_order_number, ''), '[^0-9]', '', 'g');   -- "ff 14", "FF-0014", "14"
  if v_no <> '' and length(v_no) <= 9 then
    select tracking_token into v_token from orders
    where order_number = 'FF-' || lpad(ltrim(v_no, '0'), greatest(4, length(ltrim(v_no, '0'))), '0')
      and (customer_phone = v_phone or receiver_phone = v_phone);
  end if;
  if v_token is null then return json_build_object('ok', false, 'reason', 'NOT_FOUND'); end if;
  return json_build_object('ok', true, 'tracking_token', v_token);
end $$;
```

## Checks

- [ ] No admin text says "type" for a shop category. The add button is right for: Restaurants, Hotel, Bakery, Bakeries, Garments, Grocery, Crockery, Super stores, ABC
- [ ] From an empty app to the first item, on a computer at 1366 × 650 and a phone at 375 × 740: every next step is offered, and Save is visible at every moment
- [ ] Save with an empty name in each admin form: the wrong field is visible and focused
- [ ] A shop moved to another category while adding opens under that category
- [ ] "Save and add another", then close by clicking outside, Esc and Done: the item is in the list each time
- [ ] Refresh after each step: no dialog opens by itself and no old message returns
- [ ] Typed text is never lost without a question
- [ ] A shop without items isn't visible to customers, and appears by itself after the first available item
- [ ] Every phone field: letters, a 12th digit, and pasting `+92 300 1234567` and `0300-1234567`
- [ ] Find my order with the orderer's and with the receiver's number. Another number finds nothing
- [ ] Drop the live connection 10 times and block it for 5 minutes with working internet: no message on any page, and a new order still arrives within 5 seconds. Switch the internet off: the message comes, and goes again afterwards
- [ ] Location search on phones with 640, 740, 844 and 915 px height: open the keyboard (300 px less height) three times. The focus and the text stay. Confirm location is fully visible
- [ ] No label shows "(optional)" twice
- [ ] Compare the hero with v1.3.0 side by side: everything except the space inside the white bar is the same
- [ ] Home on phones has no steps. In the hero bar the pin starts 12 px from the left end and See shops ends 12 px from the right end, measured at 320, 375 and 1366 px
- [ ] Checkout without a location shows no amount in the button
- [ ] The full way once more as a customer and as an admin, on phone and computer. Nothing is left that needs an explanation
