#!/usr/bin/env bash
# Reprend les composants natifs (musl, FFmpeg, Python et yt-dlp) d'un APK déjà publié,
# sans les recompiler : utile quand seul le code Java ou l'interface change.
# Usage : scripts/runtime-from-apk.sh <kayzen-flux-x.y.z-android.apk>
set -euo pipefail
APK="$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"
OUT="$(cd "$(dirname "$0")/.." && pwd)/runtime"   # ignoré par git
mkdir -p "$OUT/lib/arm64-v8a"
unzip -qo "$APK" -d "$OUT/_apk" assets/runtime.zip assets/licenses/YTDLP-THIRD_PARTY_LICENSES.txt 'lib/arm64-v8a/*.so'
mv -f "$OUT/_apk/assets/runtime.zip" "$OUT/runtime.zip"
mv -f "$OUT/_apk/assets/licenses/YTDLP-THIRD_PARTY_LICENSES.txt" "$OUT/"
mv -f "$OUT/_apk/lib/arm64-v8a/"*.so "$OUT/lib/arm64-v8a/"
rm -rf "$OUT/_apk"
echo "Composants natifs prêts dans $OUT"
