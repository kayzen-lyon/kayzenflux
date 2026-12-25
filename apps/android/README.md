# KAYZEN Flux — Android

Application Android native (Java, vues Android, API 26+, **arm64-v8a uniquement**) :
téléchargement et conversion audio/vidéo **sur le téléphone** (yt-dlp + FFmpeg embarqués),
sans aucun serveur KAYZEN. Distribution directe (APK), pas de Play Store.
Licence du code : MIT (`LICENSE`) ; FFmpeg embarqué : GPL v3 (voir `THIRD_PARTY_LICENSES.md`).

## Fonctions
- Champ de lien, bouton Coller, partage depuis d'autres apps (`ACTION_SEND text/plain`).
- Analyse : titre, durée, auteur, miniature ; **refus des contenus DRM**.
- Préréglages (tous gratuits) : MP3 192 kbps, M4A, Opus, FLAC (conteneur), MP4 720p, MP4 1080p, meilleure qualité.
- Progression, annulation, enregistrement dans `Téléchargements/KAYZEN Flux` (MediaStore, Android 10+).
- Liste des fichiers récupérés, mise à jour de yt-dlp en un bouton (GitHub officiel, SHA-256 vérifié).
- Écran « À propos » (version, licence, lien source), mode sombre automatique.

## Architecture du moteur
- `libkzmusl.so` : chargeur dynamique musl (aarch64) ; seul fichier exécuté, depuis le dossier
  des bibliothèques natives de l'APK (contrainte W^X d'Android).
- `assets/runtime.zip` : CPython 3.14 + yt-dlp de la build officielle `yt-dlp_musllinux_aarch64`,
  réorganisée en `PYTHONHOME` classique par `scripts/repack_ytdlp_runtime.py` (bytecode inchangé),
  plus le lanceur `native/kzpy.c`. Décompressé au premier lancement (~110 Mo).
- `libkzffmpeg.so`/`libkzffprobe.so` : FFmpeg 6.1.1 statique (GPL v3, LAME), sans réseau.
- `LocalProxy` : relais HTTP sur 127.0.0.1 protégé par jeton, qui résout les noms via Android
  (musl ne peut pas lire la config DNS d'Android). Le TLS reste de bout en bout.

## Construire
Sans Gradle, avec le SDK Android officiel (`build-tools`, une plateforme) et un JDK 11 à 21.
1. Composants natifs : lancer l'action GitHub `android-native`, puis déposer son résultat dans `runtime/`
   (`gh run download <id> -n android-runtime -D runtime`). Pour changer seulement le code Java :
   `scripts/runtime-from-apk.sh <apk publié>`.
2. `./build.sh` : tests JUnit, puis APK signé dans
   `app/build/outputs/apk/release/kayzen-flux-1.0.1-android.apk`. Fonctionne sous Linux et dans Git Bash (Windows).

Deux pièges à l'origine des pannes de la 1.0.0, désormais contrôlés à la fabrication :
- les lambdas Java doivent être réécrites par `d8`, sinon l'application s'arrête à l'ouverture ;
- FFmpeg doit être lié à musl : Android arrête un exécutable statique glibc dès son démarrage.

## Signer
La clé est lue dans `~/.config/kayzen-flux/` (`android-local.jks` et son mot de passe), hors du dépôt ; elle est créée
au premier usage. `KZ_KEYSTORE`, `KZ_KEY_ALIAS` et `KZ_KEYSTORE_PASS` permettent d'en désigner une autre.
**Gardez une copie de ce dossier en lieu sûr** : sans cette clé, une mise à jour oblige à désinstaller l'application.
La 1.0.0 était signée avec une clé de test perdue.

## Limites connues
- arm64-v8a uniquement ; essayé sur un Redmi 13C (Android 15).
- Téléchargement lié à l'écran ouvert (pas de service de premier plan) ; écran maintenu allumé.
- Pas de moteur JavaScript (Deno) : certains sites (dont les plus gros hébergeurs vidéo)
  peuvent proposer moins de formats ou échouer.
- Opus : sans réencodage uniquement si la source est déjà en Opus (pas de libopus).
