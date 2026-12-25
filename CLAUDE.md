# FattaFat

`FATTAFAT_BUILD.md` is the single source of truth for this project. `FATTAFAT_V1.1.md` adds the v1.1.0 changes, with the approved Home and checkout design in `docs/design/FattaFat home design.png`; where the two differ, `FATTAFAT_V1.1.md` wins. `FATTAFAT_ACCOUNT_SIMPLE.md` replaces the accounts parts of `FATTAFAT_V1.1.md` (section 3 and the account items in sections 12 and 13): customers use only an email and a 6-digit code, never a password. `FATTAFAT_V1.2.md` adds the v1.2.0 fixes and wins over all three: it removes customer accounts again (one checkout, plus Find my order by order number and phone), merges admin Restaurants and Shop types into one Shops section, and makes the app open much faster. `FATTAFAT_V1.3.md` adds the v1.3.0 launch release and wins over all of them: shorter admin sounds, customer cancel, ordering for someone else, admin delete for orders, customers and shops, a secret admin address from the `ADMIN_PATH` build variable, one Items list, new Orders and dashboard layouts (`docs/design/FattaFat orders design.png`, `FattaFat dashboard design.png`), and the customer design in `FattaFat customer design.png`. `FATTAFAT_V1.4.md` adds the v1.4.0 fixes and wins over all of them: "shop category" instead of "type" in admin, a guided way from a new shop category to the first item, one `PhoneField` with exactly 11 digits, Find my order with the receiver's number too, no "Reconnecting" bar, a location picker that keeps the keyboard, and the hero bar spacing in `docs/design/FattaFat See shops spacing.png`. `FATTAFAT_V1.5.md` adds the v1.5.0 changes and wins over all of them: the app writes the closed messages itself (no Closed message field), See shops only scrolls to the shops, "no rider" is shown from the start like "closed" (`docs/design/FattaFat no rider design.png`), picks and category filters show from the first one, and web push order alerts for the admin. Always read all seven and follow them exactly before changing anything.

- Never write the real admin address (the `ADMIN_PATH` value) in code, docs, tests, commits or release notes.

- FattaFat is for every kind of shop, not only restaurants: use "shop" and "item" in shared text.

- Never show the name "Garma Garam" anywhere.
- Never ask for, print or commit a password, the database password, or the `service_role` / secret key. The app uses only the project URL and the anon key, passed with `--dart-define-from-file=env.json` (`env.json` is gitignored).
- Never drop or overwrite existing Supabase data.
- Screens use values from `lib/core/tokens.dart` and text from `lib/core/strings.dart` only, and the shared components in `lib/widgets/`.
- Only `lib/data/` talks to Supabase.
- Maps use only free OpenStreetMap services (tiles and Nominatim), never a paid API or one that needs a key.
- When the owner says "make a new release", follow the release steps in section 10 of `FATTAFAT_BUILD.md`.

Material comes from `package:material_ui/material_ui.dart` (Flutter 3.50 split it out of the framework).
