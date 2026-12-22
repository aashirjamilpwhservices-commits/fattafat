# FattaFat

`FATTAFAT_BUILD.md` is the single source of truth for this project. Always read it and follow it exactly before changing anything.

- Never show the name "Garma Garam" anywhere.
- Never ask for, print or commit a password, the database password, or the `service_role` / secret key. The app uses only the project URL and the anon key, passed with `--dart-define-from-file=env.json` (`env.json` is gitignored).
- Never drop or overwrite existing Supabase data.
- Screens use values from `lib/core/tokens.dart` and text from `lib/core/strings.dart` only, and the shared components in `lib/widgets/`.
- Only `lib/data/` talks to Supabase.
- When the owner says "make a new release", follow the release steps in section 10 of `FATTAFAT_BUILD.md`.

Material comes from `package:material_ui/material_ui.dart` (Flutter 3.50 split it out of the framework).
