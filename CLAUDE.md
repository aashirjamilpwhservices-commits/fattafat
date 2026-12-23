# FattaFat

`FATTAFAT_BUILD.md` is the single source of truth for this project. `FATTAFAT_V1.1.md` adds the v1.1.0 changes, with the approved Home and checkout design in `docs/design/FattaFat home design.png`; where the two differ, `FATTAFAT_V1.1.md` wins. `FATTAFAT_ACCOUNT_SIMPLE.md` replaces the accounts parts of `FATTAFAT_V1.1.md` (section 3 and the account items in sections 12 and 13): customers use only an email and a 6-digit code, never a password. `FATTAFAT_V1.2.md` adds the v1.2.0 fixes and wins over all three: it removes customer accounts again (one checkout, plus Find my order by order number and phone), merges admin Restaurants and Shop types into one Shops section, and makes the app open much faster. Always read all four and follow them exactly before changing anything.

- FattaFat is for every kind of shop, not only restaurants: use "shop" and "item" in shared text.

- Never show the name "Garma Garam" anywhere.
- Never ask for, print or commit a password, the database password, or the `service_role` / secret key. The app uses only the project URL and the anon key, passed with `--dart-define-from-file=env.json` (`env.json` is gitignored).
- Never drop or overwrite existing Supabase data.
- Screens use values from `lib/core/tokens.dart` and text from `lib/core/strings.dart` only, and the shared components in `lib/widgets/`.
- Only `lib/data/` talks to Supabase.
- Maps use only free OpenStreetMap services (tiles and Nominatim), never a paid API or one that needs a key.
- When the owner says "make a new release", follow the release steps in section 10 of `FATTAFAT_BUILD.md`.

Material comes from `package:material_ui/material_ui.dart` (Flutter 3.50 split it out of the framework).
