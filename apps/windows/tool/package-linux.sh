#!/usr/bin/env bash
# Fabrique l'AppImage, le paquet .deb et latest-linux.yml dans packaging/release.
#   node tool/fetch-tools.mjs linux-x64 && flutter build linux --release && tool/package-linux.sh
# À lancer sur la plus ancienne distribution prise en charge (Ubuntu 22.04, glibc 2.35).
set -euo pipefail
app="$(cd "$(dirname "$0")/.." && pwd)"; repo="$(cd "$app/../.." && pwd)"
built="$app/build/linux/x64/release/bundle"; work="$app/packaging/build"; out="$app/packaging/release"
v=$(sed -n 's/^version: *\([0-9.]*\).*/\1/p' "$app/pubspec.yaml")
grep -q "appVersion = '$v'" "$app/lib/state/app.dart" || { echo "Versions différentes" >&2; exit 1; }
rm -rf "$work" "$out"; mkdir -p "$work" "$out"
stage="$work/app"; cp -a "$built" "$stage"
mkdir -p "$stage/resources"; cp -a "$app/packaging/tools/bin" "$stage/resources/bin"
cp "$repo/LICENSE" "$stage/resources/LICENSE.txt"; cp "$repo/THIRD_PARTY_LICENSES.md" "$stage/resources/"

# libmpv et ses dépendances, sauf ce que tout bureau GTK fournit déjà (pilotes, X11, GTK, son).
# D'après https://github.com/AppImageCommunity/pkg2appimage/blob/master/excludelist, plus GTK et GLib.
system='^(ld-linux.*|lib(c|m|dl|rt|pthread|resolv|util|stdc\+\+|gcc_s|z|expat|uuid|com_err|gpg-error|drm|gbm|asound|selinux|mount|blkid|systemd|dbus-1|udev)'
system+='|libGL.*|libEGL.*|libOpenGL.*|libX(11|11-xcb|au|dmcp|ext|render|fixes|i|cursor|randr|inerama|composite|damage|tst|au)|libxcb.*|libwayland.*|libxkbcommon.*|libfontconfig|libfreetype|libharfbuzz.*|libfribidi|libgtk-3|libgdk.*|libpango.*|libcairo.*|libatk.*|libatspi|libepoxy|libglib-.*|libgobject-.*|libgio-.*|libgmodule-.*|libgthread-.*|libthai|libdatrie|libgraphite2|libpixman-.*)\.so'
mpv=$(ldconfig -p | awk '/libmpv\.so\.1 .*x86-64/{print $NF; exit}')
copy() { cp -L "$1" "$stage/lib/$(basename "$1")"; chmod 644 "$stage/lib/$(basename "$1")"; }
copy "$mpv"
while read -r name _ path _; do
  [ -f "$path" ] || continue
  if [[ "$name" =~ $system ]]; then echo "  du système : $name"; else copy "$path"; fi
done < <(ldd "$mpv" | grep '=>')
for f in "$stage"/lib/*.so*; do case "$(basename "$f")" in libapp.so|libflutter*) ;; *) patchelf --set-rpath '$ORIGIN' "$f" ;; esac; done
if ldd "$stage"/lib/libmpv.so.1 "$stage"/lib/*plugin*.so | grep 'not found'; then exit 1; fi
echo "Bibliothèques livrées : $(ls "$stage/lib" | wc -l), $(du -sh "$stage/lib" | cut -f1)"
mkdir -p "$stage/resources/licences-lib"
for f in "$stage"/lib/*.so*; do
  pkg=$(dpkg -S "$(basename "$f")" 2>/dev/null | head -1 | cut -d: -f1 || true)
  [ -n "$pkg" ] && [ -f "/usr/share/doc/$pkg/copyright" ] && cp -L "/usr/share/doc/$pkg/copyright" "$stage/resources/licences-lib/$pkg.txt" && dpkg-query -W -f '${source:Package} ${source:Version}\n' "$pkg"
done | sort -u > "$stage/resources/licences-lib/SOURCES.txt"

desktop() { cat <<D
[Desktop Entry]
Type=Application
Name=KAYZEN Flux
GenericName=Téléchargeur et convertisseur
Comment=Téléchargeur et convertisseur multimédia local, sans publicité
Exec=$1 %u
Icon=kayzen-flux
Terminal=false
Categories=AudioVideo;
MimeType=x-scheme-handler/kayzenflux;
StartupWMClass=kayzen-flux
D
}
icon="$work/kayzen-flux.png"; ffmpeg -hide_banner -loglevel error -y -i "$repo/apps/desktop/build/icon.png" -vf scale=512:512:flags=lanczos "$icon"

# --- .deb
deb="$work/deb"; mkdir -p "$deb/DEBIAN" "$deb/opt" "$deb/usr/share/applications" "$deb/usr/share/icons/hicolor/512x512/apps" "$deb/usr/share/doc/kayzen-flux"
cp -a "$stage" "$deb/opt/kayzen-flux"; cp "$icon" "$deb/usr/share/icons/hicolor/512x512/apps/"
cp "$repo/LICENSE" "$deb/usr/share/doc/kayzen-flux/copyright"
desktop /opt/kayzen-flux/kayzen-flux > "$deb/usr/share/applications/kayzen-flux.desktop"
# Noms valables sous Debian comme sous Ubuntu ; « t64 » d'abord, sinon Ubuntu 24.04 choisit un remplaçant
# incomplet de libasound2. L'essai sur chaque distribution vérifie qu'aucune bibliothèque ne manque.
depends='libgtk-3-0t64 | libgtk-3-0, libasound2t64 | libasound2, libgles2, libegl1, libgl1, libgbm1, libdrm2, libstdc++6, zlib1g, libuuid1, libexpat1, libcom-err2, libgpg-error0, libsystemd0, libdbus-1-3, libudev1, libx11-6, libx11-xcb1, libxext6, libxrandr2, libxinerama1, libxi6, libxcursor1, libxfixes3, libxcomposite1, libxdamage1, libxtst6, libxkbcommon0, libwayland-client0, libwayland-cursor0, libwayland-egl1, libxcb-shm0, libxcb-render0, libxcb-shape0, libxcb-xfixes0, libxcb-dri3-0, libharfbuzz-icu0'
echo "Dépendances du .deb : $depends"
cat > "$deb/DEBIAN/control" <<D
Package: kayzen-flux
Version: $v
Architecture: amd64
Maintainer: KAYZEN <contact@kayzen-lyon.fr>
Installed-Size: $(du -sk "$deb/opt" | cut -f1)
Depends: libc6 (>= 2.35), $depends
Section: video
Priority: optional
Homepage: https://flux.kayzen-lyon.com
Description: Téléchargeur et convertisseur multimédia local, sans publicité
 KAYZEN Flux télécharge et convertit vidéos et musiques sur votre ordinateur.
 Gratuit, sans compte ni publicité, code ouvert sous licence MIT.
D
# Le lien est créé après coup : en passant de la 1.0, l'ancien paquet efface le sien.
cat > "$deb/DEBIAN/postinst" <<'D'
#!/bin/sh
set -e
[ -L /etc/alternatives/kayzen-flux ] && update-alternatives --remove-all kayzen-flux >/dev/null 2>&1 || true
ln -sf /opt/kayzen-flux/kayzen-flux /usr/bin/kayzen-flux
command -v update-desktop-database >/dev/null && update-desktop-database -q /usr/share/applications || true
command -v gtk-update-icon-cache >/dev/null && gtk-update-icon-cache -q -f /usr/share/icons/hicolor || true
D
cat > "$deb/DEBIAN/postrm" <<'D'
#!/bin/sh
set -e
if [ "$1" = remove ] || [ "$1" = purge ]; then rm -f /usr/bin/kayzen-flux; fi
command -v update-desktop-database >/dev/null && update-desktop-database -q /usr/share/applications || true
D
chmod 755 "$deb/DEBIAN/postinst" "$deb/DEBIAN/postrm"

# --- AppImage (outil et lanceur officiels, empreintes épinglées)
dir="$work/AppDir"; cp -a "$stage" "$dir"
cp "$icon" "$dir/kayzen-flux.png"; ln -s kayzen-flux.png "$dir/.DirIcon"; ln -s kayzen-flux "$dir/AppRun"
desktop kayzen-flux > "$dir/kayzen-flux.desktop"
get() { curl -fsSL --retry 3 -o "$2" "$1"; echo "$3  $2" | sha256sum -c -; }
get https://github.com/AppImage/appimagetool/releases/download/1.9.1/appimagetool-x86_64.AppImage "$work/appimagetool" ed4ce84f0d9caff66f50bcca6ff6f35aae54ce8135408b3fa33abfc3cb384eb0
get https://github.com/AppImage/type2-runtime/releases/download/20251108/runtime-x86_64 "$work/runtime" 2fca8b443c92510f1483a883f60061ad09b46b978b2631c807cd873a47ec260d
chmod +x "$work/appimagetool"
image="kayzen-flux-$v-linux-x86_64.AppImage"
dpkg-deb --root-owner-group -Zxz --build "$deb" "$out/kayzen-flux-$v-linux-amd64.deb" >/dev/null &
ARCH=x86_64 "$work/appimagetool" --appimage-extract-and-run --no-appstream --runtime-file "$work/runtime" "$dir" "$out/$image" >/dev/null 2>"$work/appimage.log" || { cat "$work/appimage.log"; exit 1; }
wait
sha=$(openssl dgst -sha512 -binary "$out/$image" | base64 -w0); size=$(stat -c %s "$out/$image")
# Même format que la 1.0 : ses AppImage installées se mettent à jour avec ce fichier.
cat > "$out/latest-linux.yml" <<D
version: $v
files:
  - url: $image
    sha512: $sha
    size: $size
path: $image
sha512: $sha
releaseDate: '$(date -u +%Y-%m-%dT%H:%M:%S.000Z)'
D
rm -rf "$work"; ls -la "$out"
