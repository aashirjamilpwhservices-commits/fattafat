# FattaFat

Food ordering web app for Talagang, built with Flutter web and Supabase. See `FATTAFAT_BUILD.md`.

```bash
cp env.example.json env.json   # then fill in the project URL and anon key
flutter run -d chrome --dart-define-from-file=env.json
flutter build web --release --dart-define-from-file=env.json
```
