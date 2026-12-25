#!/usr/bin/env bash
# Essai réel : essai-mac.sh <image disque> <dossier des médias> <dossier des captures>
set -uo pipefail
dmg="$1"; media="$2"; shots="$3"; mkdir -p "$shots"
where=$(hdiutil attach -nobrowse "$dmg" | awk -F'\t' '/Volumes/{print $NF}'); ls -la "$where"
rm -rf "/Applications/KAYZEN Flux.app"; ditto "$where/KAYZEN Flux.app" "/Applications/KAYZEN Flux.app"; hdiutil detach -quiet "$where"
python3 "$(dirname "$0")/essai-serveur.py" "$media" >/dev/null 2>&1 & web=$!
trap 'kill $web 2>/dev/null' EXIT
data=$(mktemp -d); files=$(mktemp -d)
shot() { sleep "$2"; screencapture -x "$shots/$1.png" || echo "capture $1 impossible"; }
# Lancé directement pour garder sa sortie ; « open » le retrouve ensuite pour lui passer le lien.
KAYZEN_ALLOW_LOCAL=1 KAYZEN_DATA_DIR="$data" KAYZEN_DOWNLOAD_DIR="$files" "/Applications/KAYZEN Flux.app/Contents/MacOS/KAYZEN Flux" > "$shots/sortie.txt" 2>&1 & app=$!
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
ls -la "$files" "$data" | tee "$shots/fichiers.txt"; tail -30 "$data/logs/flux.log"; head -c 4000 "$shots/sortie.txt"
kill -0 $app 2>/dev/null || { wait $app; echo "L'application s'est arrêtée (code $?)"; log show --last 2m --style compact --predicate 'process == "KAYZEN Flux" OR eventMessage CONTAINS "fr.kayzen.flux"' | tail -60 | cut -c1-300; find ~/Library/Logs/DiagnosticReports /Library/Logs/DiagnosticReports -name "KAYZEN*" -exec head -c 6000 {} +; exit 1; }
osascript -e 'quit app "KAYZEN Flux"'; sleep 4
if kill -0 $app 2>/dev/null; then echo "Quitter n'a pas fermé l'application"; exit 1; fi
