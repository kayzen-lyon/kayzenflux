#!/usr/bin/env bash
# Essai réel : essai-mac.sh <image disque> <dossier des médias> <dossier des captures>
set -uo pipefail
dmg="$1"; media="$2"; shots="$3"; mkdir -p "$shots"
where=$(hdiutil attach -nobrowse "$dmg" | awk -F'\t' '/Volumes/{print $NF}'); ls -la "$where"
rm -rf "/Applications/KAYZEN Flux.app"; ditto "$where/KAYZEN Flux.app" "/Applications/KAYZEN Flux.app"; hdiutil detach -quiet "$where"
(cd "$media" && python3 -m http.server 8765 --bind 127.0.0.1 >/dev/null 2>&1) & web=$!
trap 'kill $web 2>/dev/null' EXIT
data=$(mktemp -d); files=$(mktemp -d)
shot() { sleep "$2"; screencapture -x "$shots/$1.png" || echo "capture $1 impossible"; }
open -a "KAYZEN Flux" --env KAYZEN_ALLOW_LOCAL=1 --env KAYZEN_DATA_DIR="$data" --env KAYZEN_DOWNLOAD_DIR="$files"
shot 1-accueil 12
open "kayzenflux://add?url=http%3A%2F%2F127.0.0.1%3A8765%2Fcourt.mp4"
shot 2-lien 15
for step in ${KAYZEN_ETAPES:-}; do
  case "$step" in
    touche:*) osascript -e "tell application \"System Events\" to ${step#touche:}" ;;
    attendre:*) sleep "${step#attendre:}" ;;
    capture:*) shot "${step#capture:}" 1 ;;
  esac
done
ls -la "$files" | tee "$shots/fichiers.txt"; tail -30 "$data/logs/flux.log"
pgrep -fl "KAYZEN Flux.app/Contents/MacOS" || { echo "L'application s'est arrêtée"; ls -t ~/Library/Logs/DiagnosticReports | head; exit 1; }
osascript -e 'quit app "KAYZEN Flux"'; sleep 4
if pgrep -f "KAYZEN Flux.app/Contents/MacOS"; then echo "Quitter n'a pas fermé l'application"; exit 1; fi
