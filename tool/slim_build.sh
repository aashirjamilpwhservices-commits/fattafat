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
# Font Awesome: only the WhatsApp logo from the Brands font is used, so the
# Solid and Regular fonts (about 216 KB compressed) go too.
jq -e 'map(.family) | index("packages/font_awesome_flutter/FontAwesomeBrands")' "$manifest" >/dev/null \
  || { echo "Font Awesome Brands font missing from $manifest"; exit 1; }
jq -c 'map(select(.family != "packages/font_awesome_flutter/FontAwesomeSolid"
                  and .family != "packages/font_awesome_flutter/FontAwesomeRegular"))' "$manifest" > "$manifest.tmp"
mv "$manifest.tmp" "$manifest"
rm -f assets/packages/font_awesome_flutter/lib/fonts/Font-Awesome-7-Free-Solid-900.otf \
      assets/packages/font_awesome_flutter/lib/fonts/Font-Awesome-7-Free-Regular-400.otf
# AssetManifest lists files too; drop the removed fonts from it.
for f in assets/AssetManifest.json; do
  [ -f "$f" ] && jq -c 'with_entries(select(.key | test("MaterialSymbols(Outlined|Sharp)|Font-Awesome-7-Free-(Solid|Regular)") | not))' "$f" > "$f.tmp" && mv "$f.tmp" "$f"
done
test -f .htaccess || cp ../../web/.htaccess .htaccess
grep -q 'application/wasm' .htaccess || { echo ".htaccess has no application/wasm lines"; exit 1; }

# Debug symbols are never downloaded by visitors.
[ -d canvaskit ] && find canvaskit -name '*.symbols' -delete

# Give CanvasKit a new address in every release. Browsers that cached the
# wasm file with a wrong type before a server fix would otherwise keep it.
version=$(sed -nE 's/^version:[[:space:]]*([0-9]+\.[0-9]+\.[0-9]+).*/\1/p' ../../pubspec.yaml)
test -n "$version" || { echo "No version in pubspec.yaml"; exit 1; }
if [ -d canvaskit ]; then
  rm -rf "canvaskit-$version"
  mv canvaskit "canvaskit-$version"
fi
grep -q 'canvasKitBaseUrl: "canvaskit/"' flutter_bootstrap.js \
  || { echo "canvasKitBaseUrl not found in flutter_bootstrap.js"; exit 1; }
sed -i "s#canvasKitBaseUrl: \"canvaskit/\"#canvasKitBaseUrl: \"canvaskit-$version/\"#" flutter_bootstrap.js
echo "Build slimmed: $(du -sh . | cut -f1) on disk"
