#!/usr/bin/env bash
# Fabrique les médias utilisés par test/queue_test.dart : essai-medias.sh <dossier des outils> <dossier de sortie>
set -euo pipefail
ff="$1/ffmpeg"; out="$2"; mkdir -p "$out"; cd "$out"
q=(-hide_banner -loglevel error -y)
video="testsrc2=size=640x360:rate=25,noise=alls=40:allf=t"
"$ff" "${q[@]}" -f lavfi -i "$video" -f lavfi -i "sine=440:sample_rate=48000" -t 12 -c:v libx264 -preset veryfast -b:v 10M -pix_fmt yuv420p -c:a aac -movflags +faststart court.mp4 &
"$ff" "${q[@]}" -f lavfi -i "testsrc2=size=640x360:rate=25" -f lavfi -i "sine=440:sample_rate=48000" -t 8 -c:v libvpx-vp9 -deadline realtime -cpu-used 8 -b:v 1M -c:a libopus court.webm &
"$ff" "${q[@]}" -f lavfi -i "testsrc2=size=640x360:rate=25" -f lavfi -i "sine=440:sample_rate=48000" -t 118 -c:v libx264 -preset ultrafast -pix_fmt yuv420p -force_key_frames "expr:gte(t,n_forced*1)" -c:a aac -f segment -segment_time 1 -segment_format mpegts 'live%d.ts' &
for e in mp3 m4a flac opus; do "$ff" "${q[@]}" -f lavfi -i "sine=440:sample_rate=48000" -t 6 "ton.$e"; done
"$ff" "${q[@]}" -f lavfi -i "color=orange:size=600x600" -frames:v 1 c.jpg
wait
ls -la court.* ton.* c.jpg; ls live*.ts | wc -l
