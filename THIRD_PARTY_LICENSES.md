# Composants tiers

KAYZEN Flux est un logiciel libre et gratuit, distribué sous **licence MIT** (fichier [`LICENSE`](LICENSE), © 2026 Tarek Belhadj (KAYZEN)). Les composants ci-dessous restent soumis à leurs propres licences.

| Composant | Usage | Licence | Distribution |
| --- | --- | --- | --- |
| yt-dlp | Moteur de téléchargement (binaire officiel, non modifié) | Unlicense (domaine public) | Embarqué dans l'application de bureau |
| FFmpeg / FFprobe | Fusion et conversion audio/vidéo | **GPL v3** (builds [yt-dlp/FFmpeg-Builds](https://github.com/yt-dlp/FFmpeg-Builds) sous Linux/Windows, [ffmpeg-static](https://github.com/eugeneware/ffmpeg-static) sous macOS) | Embarqué comme **programme séparé**, appelé en ligne de commande. Texte de licence fourni (`FFMPEG-LICENSE.txt`). Code source : https://ffmpeg.org/download.html et dépôts de build ci-contre ; copie disponible sur demande à contact@kayzen-lyon.fr pendant 3 ans. |
| Deno | Moteur JavaScript requis par yt-dlp pour certains sites | MIT | Embarqué |
| Electron | Application de bureau | MIT (Chromium : licences BSD et autres, fichier `LICENSES.chromium.html`) | Embarqué |
| SponsorBlock (API) | Segments sponsorisés | Données sous [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/) — usage **non commercial** (application gratuite, sans publicité ni offre payante) | Appel réseau (application et extension), données non modifiées et non redistribuées. Attribution ci-dessous et dans la fenêtre de l'extension. |
| electron-updater 6 | Mise à jour automatique de l'application de bureau, uniquement avec l'accord de l'utilisateur | MIT. Dépendances intégrées : builder-util-runtime, fs-extra, jsonfile, universalify, js-yaml, lazy-val, lodash.escaperegexp, lodash.isequal, tiny-typed-emitter, debug, ms (MIT) ; semver (ISC) ; graceful-fs, sax (BlueOak-1.0.0) ; argparse (Python-2.0) | Embarqué (intégré au fichier main.cjs) |
| whisper.cpp (`whisper-cli`, ggml) | Transcription locale sans sous-titres | MIT — © The ggml authors ([ggml-org/whisper.cpp](https://github.com/ggml-org/whisper.cpp)) | **Non embarqué** : binaire officiel non modifié (release `b5454`, Linux x64/arm64, Windows x64/arm64) téléchargé à la demande de l'utilisateur depuis les releases GitHub officielles, vérifié par SHA-256 épinglé, stocké dans le dossier de données de l'application. Pas de binaire officiel macOS : fonction non proposée. |
| Modèles Whisper ggml (`ggml-base.bin`, `ggml-small.bin`) | Modèles de reconnaissance vocale multilingues | MIT (poids [OpenAI Whisper](https://github.com/openai/whisper), conversion ggml par le projet whisper.cpp) | **Non embarqués** : téléchargés à la demande depuis [huggingface.co/ggerganov/whisper.cpp](https://huggingface.co/ggerganov/whisper.cpp), vérifiés par SHA-256 épinglé. |
| Ollama | Résumé local des transcriptions (facultatif) | MIT | **Non redistribué** : installé séparément par l'utilisateur ; KAYZEN Flux ne dialogue qu'avec un serveur local (127.0.0.1:11434). Les modèles choisis par l'utilisateur dans Ollama relèvent de leurs propres licences. |
| React, React DOM | Interface | MIT | Embarqué |
| lucide-react | Icônes | ISC | Embarqué |
| Tailwind CSS | Styles | MIT | Embarqué (compilé) |
| Outfit, Plus Jakarta Sans (Fontsource) | Polices auto-hébergées | SIL OFL 1.1 | Embarqué |
| zod | Validation | MIT | Embarqué |

## Application 2 pour Windows, macOS et Linux (`apps/windows`, `packages/flux_core`)

L'application n'utilise plus Electron ni React : elle est écrite en Dart avec Flutter. yt-dlp, FFmpeg, Deno, whisper.cpp, SponsorBlock et Ollama y sont employés comme indiqué ci-dessus.

| Composant | Usage | Licence | Distribution |
| --- | --- | --- | --- |
| Flutter 3.50.4 et moteur Dart | Interface et exécution | BSD-3-Clause (moteur : textes complets dans l'application, *À propos > Licences*) | Embarqué |
| mpv (`libmpv-2.dll`) | Lecture audio et vidéo | **LGPL-2.1 ou ultérieure** (construction LGPL du projet [media-kit/libmpv-win32-video-cmake](https://github.com/media-kit/libmpv-win32-video-cmake), FFmpeg inclus en configuration LGPL) | Embarqué, **non modifié**, en bibliothèque séparée que l'utilisateur peut remplacer dans le dossier d'installation. Sources : dépôt ci-contre, https://github.com/mpv-player/mpv et https://ffmpeg.org ; copie sur demande à contact@kayzen-lyon.fr pendant 3 ans. |
| mpv sous macOS (`Mpv.framework` et bibliothèques associées) | Lecture audio et vidéo | **LGPL-2.1 ou ultérieure** (construction du projet [media-kit/libmpv-darwin-build](https://github.com/media-kit/libmpv-darwin-build)) | Embarqué, non modifié, en bibliothèques séparées. Sources : dépôt ci-contre ; copie sur demande à contact@kayzen-lyon.fr pendant 3 ans. |
| mpv sous Linux (`libmpv.so.1`) et ses dépendances, dont FFmpeg | Lecture audio et vidéo | **GPL-2.0 ou ultérieure** (paquets Ubuntu 22.04) ; autres bibliothèques : licence de chaque paquet | Embarqués, seul le chemin de recherche des bibliothèques est ajusté. Textes et versions exactes dans `resources/licences-lib` ; sources : https://launchpad.net/ubuntu, copie sur demande à contact@kayzen-lyon.fr pendant 3 ans. |
| ffmpeg-static 6.1.1 (macOS) | Fusion et conversion | **GPL v3** ([ffmpeg-static](https://github.com/eugeneware/ffmpeg-static)) | Programme séparé, non modifié |
| whisper.cpp b5454 (macOS) | Reconnaissance vocale | MIT | Compilé depuis la source officielle, sans modification |
| mimalloc (Linux) | Gestion de la mémoire | MIT | Embarqué (demandé par media_kit) |
| appimagetool, type2-runtime, dmgbuild | Fabrication des paquets | MIT | Outils de fabrication (le lanceur type2-runtime est inclus dans l'AppImage) |
| media_kit, media_kit_video, media_kit_libs_windows_video, media_kit_libs_macos_video, media_kit_libs_linux | Lien entre Flutter et mpv | MIT | Embarqué |
| riverpod, flutter_riverpod, state_notifier | Gestion d'état | MIT | Embarqué |
| material_ui, cupertino_ui, listen | Composants d'interface | BSD-3-Clause | Embarqué |
| lucide_icons_flutter (icônes Lucide) | Icônes | MIT (paquet), ISC (icônes) | Embarqué |
| desktop_drop, clock, material_color_utilities | Glisser-déposer, horloge, couleurs | Apache-2.0 | Embarqué |
| html (Dart) | Lecture des pages web | MIT | Embarqué |
| file_selector, cross_file, ffi, win32, crypto, path, intl, http, async, collection, characters, vector_math, package_info_plus, wakelock_plus, csslib | Utilitaires et accès à Windows | BSD-3-Clause | Embarqué |
| xml, petitparser, yaml, image, archive, posix, safe_local_storage, synchronized, universal_platform, uri_parser, uuid | Utilitaires | MIT | Embarqué |
| Bibliothèques Visual C++ (`msvcp140.dll`, `vcruntime140*.dll`) | Exécution | Conditions de redistribution Microsoft Visual Studio | Embarqué, non modifié |
| electron-builder 26, NSIS | Fabrication de l'installeur | MIT, zlib/libpng | **Outil de fabrication** (NSIS : programme d'installation) |

Le texte complet de chaque licence est consultable dans l'application, menu *À propos > Licences*.

## Attribution SponsorBlock

Les segments sponsorisés proviennent de [SponsorBlock](https://sponsor.ajay.app) (Ajay Ramachandran et contributeurs), base communautaire publiée sous licence [Creative Commons Attribution-NonCommercial-ShareAlike 4.0 International](https://creativecommons.org/licenses/by-nc-sa/4.0/). KAYZEN Flux interroge l'API publique à la demande, n'en modifie pas les données et ne les redistribue pas. Ces données ne peuvent pas être utilisées à des fins commerciales : toute réintroduction d'une offre payante ou de publicité imposerait de réexaminer cet usage.

NouTube (AGPL-3.0) a servi de référence d'architecture : **aucun code n'en est copié**.

## Application Android (`apps/android`)

Code de l'application : MIT (`apps/android/LICENSE`). La bibliothèque youtubedl-android (GPL-3.0) **n'est pas utilisée** (dépôts Maven inaccessibles lors de la création) ; aucun de ses fichiers n'est inclus.

| Composant | Usage | Licence | Distribution |
| --- | --- | --- | --- |
| yt-dlp (build officielle `yt-dlp_musllinux_aarch64`) | Moteur de téléchargement sur le téléphone | Unlicense (domaine public) | Embarqué dans `assets/runtime.zip` ; bytecode non modifié, réorganisé en arborescence Python par `scripts/repack_ytdlp_runtime.py`. Mise à jour à la demande (zipapp officiel GitHub, SHA-256 vérifié). |
| CPython 3.14 et dépendances de la build yt-dlp (OpenSSL 3 — Apache 2.0 ; certifi — MPL 2.0 ; brotli, websockets, requests, urllib3, mutagen, pycryptodomex, cryptography, curl_cffi, sqlite, zlib, libffi, bzip2, xz, zstd, mpdecimal…) | Interpréteur et bibliothèques | PSF-2.0 et licences listées dans `YTDLP-THIRD_PARTY_LICENSES.txt` (fourni par yt-dlp, copié dans l'APK) | Embarqué, inchangé |
| FFmpeg 6.1.1 / FFprobe | Conversion et fusion | **GPL v3** (`--enable-gpl --enable-version3`) | Compilé depuis le paquet source Ubuntu `ffmpeg 6.1.1-3ubuntu5` (options : `apps/android/scripts/build-native.sh`), embarqué comme **programme séparé** (`libkzffmpeg.so`). Texte GPL-3.0 dans l'APK. Source : https://ffmpeg.org/ ; copie sur demande à contact@kayzen-lyon.fr pendant 3 ans. |
| LAME 3.100 | Encodage MP3 (lié statiquement à FFmpeg) | LGPL 2.0+ | Paquet source Ubuntu `lame 3.100-6build1` |
| musl libc 1.2.4 | Chargeur dynamique (`libkzmusl.so`) et lanceur `kzpy` | MIT | Paquet source Ubuntu `musl 1.2.4-2`, non modifié |
| PyInstaller 6.16 | Lecture des archives de la build yt-dlp | GPL-2.0 avec exception | **Outil de build uniquement**, non distribué |
| Outils du SDK Android (aapt, d8, apksigner, zipalign, android.jar) | Construction de l'APK | Apache 2.0 | Outils de build, non distribués |

## Police Atkinson Hyperlegible (site vitrine, option « police lisible »)

- Fichier : `apps/site/public/assets/atkinson.woff2`
- Auteur : Braille Institute of America
- Licence : SIL Open Font License 1.1 (OFL-1.1) — https://openfontlicense.org
