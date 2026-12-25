#!/usr/bin/env bash
# Fabrique une image disque par processeur : package-mac.sh arm64|x64 (après « flutter build macos --release »
# et « node tool/fetch-tools.mjs mac-arm64|mac-x64 »). macos.yml est écrit par package-mac.sh flux.
# Sans certificat Apple, l'application n'a qu'une signature locale (« ad hoc ») : macOS demande une confirmation.
set -euo pipefail
app="$(cd "$(dirname "$0")/.." && pwd)"; repo="$(cd "$app/../.." && pwd)"; out="$app/packaging/release"
v=$(sed -n 's/^version: *\([0-9.]*\).*/\1/p' "$app/pubspec.yaml")
grep -q "appVersion = '$v'" "$app/lib/state/app.dart" || { echo "Versions différentes" >&2; exit 1; }
arch="$1"; mkdir -p "$out"
if [ "$arch" = flux ]; then
  { echo "version: $v"; echo "files:"
    for a in arm64 x64; do f="kayzen-flux-$v-mac-$a.dmg"
      printf '  - url: %s\n    sha512: %s\n    size: %s\n' "$f" "$(openssl dgst -sha512 -binary "$out/$f" | base64 | tr -d '\n')" "$(stat -f %z "$out/$f")"
    done; } > "$out/macos.yml"
  cat "$out/macos.yml"; exit 0
fi
cpu=$([ "$arch" = x64 ] && echo x86_64 || echo arm64)
work="$app/packaging/build"; rm -rf "$work"; mkdir -p "$work"
bundle="$work/KAYZEN Flux.app"
ditto --arch "$cpu" "$app/build/macos/Build/Products/Release/KAYZEN Flux.app" "$bundle"
res="$bundle/Contents/Resources"
ditto "$app/packaging/tools/bin" "$res/bin"
cp "$repo/LICENSE" "$res/LICENSE.txt"; cp "$repo/THIRD_PARTY_LICENSES.md" "$res/"
# Du plus profond au plus général. Les programmes de Resources/bin gardent leur signature d'origine.
find "$bundle/Contents/Frameworks" -depth \( -name '*.framework' -o -name '*.dylib' -o -name '*.bundle' \) -print0 | xargs -0 -n1 codesign --force --sign -
codesign --force --sign - --entitlements "$app/macos/Runner/Release.entitlements" "$bundle"
codesign --verify --deep --strict "$bundle"
lipo -archs "$bundle/Contents/MacOS/KAYZEN Flux"
python3 -m dmgbuild -s "$app/packaging/dmg.py" -D app="$bundle" "KAYZEN Flux" "$out/kayzen-flux-$v-mac-$arch.dmg" >/dev/null
hdiutil verify -quiet "$out/kayzen-flux-$v-mac-$arch.dmg"
rm -rf "$work"; ls -la "$out"
