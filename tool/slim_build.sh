#!/usr/bin/env bash
# Run after `flutter build web --release --dart-define-from-file=env.json`.
# 1. Drops icon fonts the app doesn't use.
# 2. Moves the app's code, CanvasKit, fonts and assets into a folder named
#    after the version (v1.2.0/). Browsers keep that folder for a year, and a
#    new release has a new folder, so nobody gets a mix of old and new files.
# 3. Writes Brotli copies of the JS, wasm and fonts next to the originals.
# 4. Fills in the folder name, and the Supabase URL and anon key for the HTML
#    first screen in index.html (the same public values the app uses).
set -euo pipefail
cd "$(dirname "$0")/.."
root=$PWD
cd build/web

# ---------- 1. Unused icon fonts ----------
# The app only uses the Rounded icon style. Flutter trims icon fonts to the
# icons in use, but ships unused icon fonts whole, and the browser downloads
# every font in the manifest.
manifest=assets/FontManifest.json
jq -e 'map(.family) | index("packages/material_symbols_icons/MaterialSymbolsRounded")' "$manifest" >/dev/null \
  || { echo "Rounded icon font missing from $manifest"; exit 1; }
jq -c 'map(select(.family != "packages/material_symbols_icons/MaterialSymbolsOutlined"
                  and .family != "packages/material_symbols_icons/MaterialSymbolsSharp"))' "$manifest" > "$manifest.tmp"
mv "$manifest.tmp" "$manifest"
rm -f assets/packages/material_symbols_icons/lib/fonts/MaterialSymbolsOutlined.ttf \
      assets/packages/material_symbols_icons/lib/fonts/MaterialSymbolsSharp.ttf
for f in assets/AssetManifest.json; do
  [ -f "$f" ] && jq -c 'with_entries(select(.key | test("MaterialSymbols(Outlined|Sharp)") | not))' "$f" > "$f.tmp" && mv "$f.tmp" "$f"
done

# Debug symbols and source maps are never downloaded by visitors.
[ -d canvaskit ] && find canvaskit -name '*.symbols' -delete
rm -f ./*.map

# ---------- 2. The versioned app folder ----------
version=$(sed -nE 's/^version:[[:space:]]*([0-9]+\.[0-9]+\.[0-9]+).*/\1/p' "$root/pubspec.yaml")
test -n "$version" || { echo "No version in pubspec.yaml"; exit 1; }
app="v$version"
rm -rf "$app" canvaskit-*/
mkdir "$app"
mv main.dart.js "$app/"
for f in main.dart.js_*.part.js; do [ -e "$f" ] && mv "$f" "$app/"; done
mv canvaskit assets "$app/"
cp "$root/tool/app.htaccess" "$app/.htaccess"

test -f .htaccess || cp "$root/web/.htaccess" .htaccess
grep -q 'application/wasm' .htaccess || { echo ".htaccess has no application/wasm lines"; exit 1; }
grep -q 'application/wasm' "$app/.htaccess" || { echo "$app/.htaccess has no application/wasm lines"; exit 1; }

# ---------- 3. Brotli copies ----------
node "$root/tool/brotli.mjs" "$app"

# ---------- 4. Fill in the placeholders ----------
grep -q '"APP_DIR"' flutter_bootstrap.js || { echo "APP_DIR not found in flutter_bootstrap.js"; exit 1; }
grep -q "'APP_DIR'" index.html || { echo "APP_DIR not found in index.html"; exit 1; }
sed -i "s#APP_DIR#$app#g" flutter_bootstrap.js index.html check.html
url=$(jq -r '.SUPABASE_URL // empty' "$root/env.json")
key=$(jq -r '.SUPABASE_ANON_KEY // empty' "$root/env.json")
test -n "$url" && test -n "$key" || { echo "env.json needs SUPABASE_URL and SUPABASE_ANON_KEY"; exit 1; }
# Escape for sed: the values are a URL and a JWT or publishable key.
sed -i "s#%SUPABASE_URL%#${url%/}#g; s#%SUPABASE_ANON_KEY%#${key}#g" index.html
# The admin address (optional, never printed): the same rule as lib/core/admin_path.dart.
adm=$(jq -r '.ADMIN_PATH // empty' "$root/env.json" | sed -E 's#^/+##; s#/+$##')
echo "$adm" | grep -qE '^[A-Za-z0-9._~-]+(/[A-Za-z0-9._~-]+)*$' || adm=admin
sed -i "s#%ADMIN_ROOT%#/${adm}#g" index.html
! grep -q 'APP_DIR\|%SUPABASE_' index.html flutter_bootstrap.js check.html || { echo "A placeholder was left in index.html"; exit 1; }
test -f "$app/main.dart.js" && test -f "$app/canvaskit/canvaskit.wasm" || { echo "App files missing from $app"; exit 1; }
# Order alerts (v1.5): the worker and the admin manifest stay at the root.
test -f admin-push-sw.js && test -f admin.webmanifest || { echo "admin-push-sw.js or admin.webmanifest missing"; exit 1; }

echo "Build slimmed: $(du -sh . | cut -f1) on disk, app files in $app/"
