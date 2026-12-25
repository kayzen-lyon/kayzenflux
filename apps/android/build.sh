#!/usr/bin/env bash
# Construit et signe l'APK sans Gradle, avec le SDK Android officiel (Linux, macOS, ou Git Bash sous Windows).
#   ANDROID_HOME : SDK avec build-tools et une plateforme ; JDK 11 à 21 dans le PATH ou JAVA_HOME.
#   JUNIT_JARS   : junit 4 et hamcrest (par défaut : ceux d'Ubuntu, sinon ceux du cache Gradle).
# d8 est obligatoire : l'ancien « dalvik-exchange » laissait les lambdas Java telles quelles,
# et la 1.0.0 plantait dès l'ouverture sur tous les téléphones.
# Usage : ./build.sh [test|apk|all]   (défaut : all)
# Signature : KZ_KEYSTORE / KZ_KEYSTORE_PASS / KZ_KEY_ALIAS ; à défaut, une clé locale
# est générée HORS du dépôt (~/.config/kayzen-flux/android-local.jks).
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
cd "$HERE"
MODE="${1:-all}"
SEP=":"; EXE=""
case "$(uname -s)" in MINGW*|MSYS*) SEP=";"; EXE=".exe" ;; esac
native() { if [ -n "$EXE" ]; then cygpath -m "$1"; else printf '%s' "$1"; fi; }
HERE="$(native "$HERE")"
SDK="$(native "${ANDROID_HOME:-${LOCALAPPDATA:-$HOME}/Android/Sdk}")"
BT="${ANDROID_BUILD_TOOLS:-$(ls -d "$SDK"/build-tools/* | sort -V | tail -1)}"
ANDROID_JAR="${ANDROID_JAR:-$(ls -d "$SDK"/platforms/android-*/android.jar | sort -V | tail -1)}"
if [ -n "${JAVA_HOME:-}" ]; then JB="$JAVA_HOME/bin/"; else JB=""; fi
find_jar() { ls "/usr/share/java/$1.jar" 2>/dev/null || find "$HOME/.gradle/caches/modules-2" -name "$1-[0-9]*.jar" ! -name '*sources*' 2>/dev/null | head -1; }
B="$HERE/app/build"
SRC="$HERE/app/src"
VERSION="$(sed -n 's/.*android:versionName="\([^"]*\)".*/\1/p' "$SRC/main/AndroidManifest.xml")"

run_tests() {
  rm -rf "$B/test-classes" && mkdir -p "$B/test-classes" "$B/test-results"
  JUNIT_CP="${JUNIT_JARS:-$(native "$(find_jar junit4 || true)")}"
  [ -n "$JUNIT_CP" ] || JUNIT_CP="$(native "$(find_jar junit)")"
  JUNIT_CP="$JUNIT_CP$SEP$(native "$(find_jar hamcrest-core)")"
  "${JB}javac" -nowarn --release 8 -encoding UTF-8 -d "$B/test-classes" -cp "$JUNIT_CP" \
    "$SRC"/main/java/fr/kayzen/flux/core/*.java "$SRC"/test/java/fr/kayzen/flux/core/*.java
  "${JB}java" -cp "$B/test-classes$SEP$JUNIT_CP" org.junit.runner.JUnitCore fr.kayzen.flux.core.CoreTest 2>&1 \
    | grep -v JAVA_TOOL_OPTIONS | tee "$B/test-results/CoreTest.txt"
  grep -q '^OK (' "$B/test-results/CoreTest.txt"
}

build_apk() {
  [ -f runtime/runtime.zip ] || { echo "runtime/ absent : lancez scripts/build-native.sh (Linux) ou scripts/runtime-from-apk.sh <apk publié>" >&2; exit 1; }
  rm -rf "$B/gen" "$B/classes" "$B/apk" && mkdir -p "$B/gen" "$B/classes" "$B/apk/assets/licenses" "$B/outputs/apk/release"
  # Ressources et R.java
  "$BT/aapt$EXE" package -f -m -J "$B/gen" -M "$SRC/main/AndroidManifest.xml" -S "$SRC/main/res" -I "$ANDROID_JAR"
  # Java 8 → dex (d8 réécrit les lambdas, inconnues d'Android)
  "${JB}javac" -nowarn --release 8 -encoding UTF-8 -d "$B/classes" -cp "$ANDROID_JAR" \
    "$SRC"/main/java/fr/kayzen/flux/*.java "$SRC"/main/java/fr/kayzen/flux/core/*.java "$B"/gen/fr/kayzen/flux/R.java
  "${JB}jar" cf "$B/classes.jar" -C "$B/classes" .
  "${JB}java" -cp "$BT/lib/d8.jar" com.android.tools.r8.D8 --release --min-api 26 --lib "$ANDROID_JAR" \
    --output "$B/apk" "$B/classes.jar"
  # Garde-fou : cette classe n'existe pas sur Android ; la trouver ici, c'est un plantage assuré.
  if grep -qa 'LambdaMetafactory' "$B/apk/classes.dex"; then echo "classes.dex contient des lambdas non réécrites" >&2; exit 1; fi
  # Assets : licences + environnement Python (stocké sans recompression)
  cp -r "$SRC/main/assets/." "$B/apk/assets/"
  cp runtime/runtime.zip "$B/apk/assets/runtime.zip"
  cp runtime/YTDLP-THIRD_PARTY_LICENSES.txt "$B/apk/assets/licenses/"
  mkdir -p "$B/apk/lib/arm64-v8a" && cp runtime/lib/arm64-v8a/*.so "$B/apk/lib/arm64-v8a/"
  "$BT/aapt$EXE" package -f -0 zip -M "$SRC/main/AndroidManifest.xml" -S "$SRC/main/res" -A "$B/apk/assets" \
    -I "$ANDROID_JAR" -F "$B/unsigned.apk"
  (cd "$B/apk" && "$BT/aapt$EXE" add "$B/unsigned.apk" classes.dex lib/arm64-v8a/*.so >/dev/null)
  "$BT/zipalign$EXE" -f -p 4 "$B/unsigned.apk" "$B/aligned.apk"
  # Signature
  local ks="${KZ_KEYSTORE:-$HOME/.config/kayzen-flux/android-local.jks}"
  local alias="${KZ_KEY_ALIAS:-kayzen-local}"
  local pass="${KZ_KEYSTORE_PASS:-}"
  if [ -z "$pass" ]; then
    mkdir -p "$(dirname "$ks")"; chmod 700 "$(dirname "$ks")"
    local pf="$(dirname "$ks")/android-local.pass"
    [ -f "$pf" ] || (umask 077; head -c 24 /dev/urandom | base64 | tr -d '/+=' > "$pf")
    pass="$(cat "$pf")"
    [ -f "$ks" ] || "${JB}keytool" -genkeypair -keystore "$ks" -storetype PKCS12 -alias "$alias" -keyalg RSA -keysize 3072 \
      -validity 10000 -storepass:file "$(native "$pf")" -keypass:file "$(native "$pf")" -dname "CN=KAYZEN Flux, O=KAYZEN, L=Lyon, C=FR" 2>&1 | grep -v JAVA_TOOL_OPTIONS || true
  fi
  local out="$B/outputs/apk/release/kayzen-flux-$VERSION-android.apk"
  KZ_PASS="$pass" "${JB}java" -jar "$BT/lib/apksigner.jar" sign --ks "$(native "$ks")" --ks-key-alias "$alias" --ks-pass env:KZ_PASS --key-pass env:KZ_PASS \
    --out "$out" "$B/aligned.apk"
  "${JB}java" -jar "$BT/lib/apksigner.jar" verify --print-certs "$out" | grep -v JAVA_TOOL_OPTIONS | head -3
  ls -la "$out"
}

case "$MODE" in
  test) run_tests ;;
  apk) build_apk ;;
  all) run_tests && build_apk ;;
  *) echo "Usage : $0 [test|apk|all]" >&2; exit 2 ;;
esac
