#!/usr/bin/env bash
# Essai réel sous un écran virtuel : essai-linux.sh <programme> <dossier des médias> <dossier des captures>
# Ouvre l'application avec un lien, télécharge, lit la vidéo et garde une capture de chaque étape.
set -uo pipefail
exe="$1"; media="$2"; shots="$3"; mkdir -p "$shots"
export DISPLAY=:97 KAYZEN_ALLOW_LOCAL=1 KAYZEN_DATA_DIR="$(mktemp -d)" KAYZEN_DOWNLOAD_DIR="$(mktemp -d)" LIBGL_ALWAYS_SOFTWARE=1
Xvfb :97 -screen 0 1440x960x24 >/dev/null 2>&1 & xvfb=$!
sleep 1; (command -v openbox >/dev/null && openbox >/dev/null 2>&1) &
(cd "$media" && python3 -m http.server 8765 --bind 127.0.0.1 >/dev/null 2>&1) & web=$!
trap 'kill $xvfb $web ${pid:-} 2>/dev/null' EXIT
shot() { sleep "$2"; import -window root "$shots/$1.png" || echo "capture $1 impossible"; }
"$exe" "kayzenflux://add?url=http%3A%2F%2F127.0.0.1%3A8765%2Fcourt.mp4" > "$shots/sortie.txt" 2>&1 & pid=$!
for _ in $(seq 40); do xdotool search --name 'KAYZEN Flux' >/dev/null 2>&1 && break; sleep 0.5; done
shot 1-analyse 14
win=$(xdotool search --name 'KAYZEN Flux' | tail -1); xdotool windowfocus "$win" 2>/dev/null
for step in ${KAYZEN_ETAPES:-}; do
  case "$step" in
    clic:*) IFS=, read -r x y <<<"${step#clic:}"; xdotool mousemove "$x" "$y" sleep 0.2 click 1 ;;
    touche:*) xdotool key "${step#touche:}" ;;
    glisser:*) IFS=, read -r x y a b <<<"${step#glisser:}"; xdotool mousemove "$x" "$y" mousedown 1 sleep 0.2 mousemove $((x+8)) "$y" sleep 0.2 mousemove "$a" "$b" sleep 0.2 mouseup 1 ;;
    attendre:*) sleep "${step#attendre:}" ;;
    capture:*) shot "${step#capture:}" 1 ;;
  esac
done
ls -la "$KAYZEN_DOWNLOAD_DIR" | tee "$shots/fichiers.txt"
cat "$KAYZEN_DATA_DIR"/logs/flux.log "$shots/sortie.txt" 2>/dev/null | tail -30
kill -0 "$pid" 2>/dev/null || { echo "L'application s'est arrêtée"; exit 1; }
