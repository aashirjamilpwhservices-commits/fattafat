#!/usr/bin/env bash
# Run after `flutter build web`. The app only uses the Rounded icon style.
# Flutter trims icon fonts to the icons in use, but ships unused icon fonts
# whole (about 19 MB), and the browser downloads every font in the manifest.
# This removes the two unused styles from the build.
set -euo pipefail
cd "$(dirname "$0")/../build/web"
manifest=assets/FontManifest.json
jq -e 'map(.family) | index("packages/material_symbols_icons/MaterialSymbolsRounded")' "$manifest" >/dev/null \
  || { echo "Rounded icon font missing from $manifest"; exit 1; }
jq -c 'map(select(.family != "packages/material_symbols_icons/MaterialSymbolsOutlined"
                  and .family != "packages/material_symbols_icons/MaterialSymbolsSharp"))' "$manifest" > "$manifest.tmp"
mv "$manifest.tmp" "$manifest"
rm -f assets/packages/material_symbols_icons/lib/fonts/MaterialSymbolsOutlined.ttf \
      assets/packages/material_symbols_icons/lib/fonts/MaterialSymbolsSharp.ttf
# AssetManifest lists files too; drop the removed fonts from it.
for f in assets/AssetManifest.json; do
  [ -f "$f" ] && jq -c 'with_entries(select(.key | test("MaterialSymbols(Outlined|Sharp)") | not))' "$f" > "$f.tmp" && mv "$f.tmp" "$f"
done
test -f .htaccess || cp ../../web/.htaccess .htaccess
echo "Build slimmed: $(du -sh . | cut -f1) on disk"
