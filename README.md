# FattaFat

Food ordering web app for Talagang, built with Flutter web and Supabase. `FATTAFAT_BUILD.md` is the full spec.

## Run locally

```bash
cp env.example.json env.json   # then fill in the project URL and anon key
flutter run -d chrome --dart-define-from-file=env.json
```

`env.json` holds only the project URL and the anon key, and is never committed.

## Build for Hostinger

```bash
flutter build web --release --dart-define-from-file=env.json
bash tool/slim_build.sh
```

`tool/slim_build.sh` removes two icon fonts the app doesn't use (about 19 MB) and copies `.htaccess` into the build.
Zip the contents of `build/web`, so `index.html` is at the top of the zip.

## Releases

Raising `version:` in `pubspec.yaml` and pushing to `main` builds the app on GitHub and publishes a release with
`fattafat-web-vX.Y.Z.zip` attached. See section 10 of `FATTAFAT_BUILD.md` and `CHANGELOG.md`.

Repository variables (Settings → Secrets and variables → Actions → Variables):

- `SUPABASE_URL` and `SUPABASE_ANON_KEY`: required.
- `SITE_URL`: optional, the website address such as `https://order.example.com`, used for link previews.
  It fills the `%SITE_URL%` placeholder in `web/index.html`, the only place the address is written.

## Upload to Hostinger

1. Create the subdomain and turn on SSL.
2. Open File Manager in that subdomain's folder, upload the zip and extract it there.
3. Check that `/`, `/admin` and a tracking link all open and survive a refresh.

For an update, replace the old files with the new zip's files.
