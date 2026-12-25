<h1 align="center">KAYZEN Flux</h1>

<p align="center"><b>Télécharger et convertir vidéos et musiques en MP3, M4A, Opus, FLAC ou MP4, sur votre appareil. Gratuit, libre, sans publicité ni compte. Une alternative à notube et aux convertisseurs en ligne.</b></p>

<p align="center">
  <a href="https://flux.kayzen-lyon.com"><img src="https://img.shields.io/badge/Site-flux.kayzen--lyon.com-B7481F" alt="Site : flux.kayzen-lyon.com"></a>
  <a href="https://flux.kayzen-lyon.com/#telecharger"><img src="https://img.shields.io/badge/T%C3%A9l%C3%A9charger-gratuit-B7481F" alt="Télécharger : gratuit"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/Licence-MIT-1F3B61" alt="Licence : MIT"></a>
  <a href="https://flux.kayzen-lyon.com"><img src="https://img.shields.io/badge/Plateformes-Windows%20%C2%B7%20macOS%20%C2%B7%20Linux%20%C2%B7%20Android-0BBE6D" alt="Plateformes : Windows · macOS · Linux · Android"></a>
</p>

<p align="center">
  <a href="https://flux.kayzen-lyon.com"><img src="docs/captures/apercu-site.png" alt="Capture d'écran du site KAYZEN Flux" width="860"></a>
</p>

Téléchargeur et convertisseur multimédia **local-first**, **gratuit et open source** (licence MIT),
sans publicité ni télémétrie, propulsé par [yt-dlp](https://github.com/yt-dlp/yt-dlp).
Applications pour ordinateur et Android, extension navigateur de lecture sans pub et site vitrine.

| Système | Version | Fichier |
| --- | --- | --- |
| Windows 10 et 11 (64 bits) | **2.0.1** ([nouveautés](docs/versions/2.0.1.md)) | installeur `.exe` |
| Android 8 ou plus récent (ARM 64 bits) | **1.0.1** ([nouveautés](docs/versions/android-1.0.1.md)) | `.apk`, hors Play Store |
| macOS 12 ou plus récent (Apple Silicon, Intel) | **2.0.1** ([nouveautés](docs/versions/mac-linux-2.0.1.md)) | `.dmg` |
| Linux x86_64 (glibc 2.35 ou plus récente) | **2.0.1** ([nouveautés](docs/versions/mac-linux-2.0.1.md)) | `.AppImage`, `.deb` |
| Extension Chrome, Edge, Firefox | 1.0.0 | installation manuelle |

Dépôt : https://github.com/kayzen-lyon/kayzenflux · Installeurs : https://flux.kayzen-lyon.com/#telecharger

> Usage personnel, pour des contenus que l'utilisateur a le droit de copier. Les contenus protégés par DRM sont refusés.

## Contenu du dépôt

| Dossier | Rôle | Tests |
| --- | --- | --- |
| `apps/windows` | **Application 2 pour Windows, macOS et Linux** (Flutter, Dart ; le dossier garde son nom d'origine) : interface, file de téléchargements, bibliothèque, lecteur, installeurs | essais réels du moteur + mise à jour depuis la 1.0 |
| `packages/flux_core` | Cœur en Dart de l'application 2 (mêmes règles que `packages/core`, cas de test communs) | oui |
| `packages/core` | Cœur en TypeScript (application 1.x, extension) : URL, formats, arguments yt-dlp, progression, DRM, erreurs, transcription, flux | couverture ≥ 80 % exigée |
| `apps/daemon` | Moteur local (127.0.0.1) : file de tâches, temps réel, bibliothèque, abonnements, transcription | dont téléchargements réels |
| `apps/ui` | Interface React + Tailwind (maquette Stitch Kayzen, clair/sombre) | — (vérifiée par captures) |
| `apps/desktop` | Ancienne application Electron 1.x, conservée pour les postes restés en 1.0 : moteur intégré, binaires embarqués vérifiés, lien `kayzenflux://` | oui |
| `apps/android` | Application Android (Java, sans Gradle) : yt-dlp et FFmpeg sur le téléphone ([détails](apps/android/README.md)) | JUnit + essai sur téléphone |
| `apps/extension` | Extension MV3 Chrome/Edge/Firefox : lecture sans pub, SponsorBlock, « Envoyer vers » | oui + test dans Chrome |
| `apps/site` | Site statique et pages légales. Un Worker Cloudflare relaie les installeurs (`relais.js`) ; il ne voit jamais les vidéos ni leurs liens | gabarit, pages, relais |

## Fonctions

Tout est gratuit, sans compte ni clé de licence. Sur ordinateur :
MP3, M4A, Opus, FLAC (conteneur : n'ajoute aucune qualité à la source), MP4 jusqu'en 4K · SponsorBlock ·
titre/artiste/pochette · sous-titres · playlists jusqu'à 5 000 éléments · jusqu'à 6 téléchargements en parallèle ·
abonnements à des chaînes, playlists ou podcasts (téléchargement automatique des nouveautés) ·
un fichier par chapitre · volume normalisé (EBU R128) · transcription Markdown horodatée (sous-titres ou
reconnaissance vocale locale whisper.cpp) · résumé local via Ollama · bibliothèque, recherche, favoris, export ·
lecteur audio/vidéo hors connexion · modèles de nom de fichier · raccourcis clavier · mode sombre.

**Nouveau dans la 2.x (Windows, macOS, Linux)** : recherche des vidéos et des sons publics dans une page web que yt-dlp ne connaît pas ·
 pause et reprise, même après un redémarrage · extrait précis · conversion de fichiers personnels
(MP4, MKV, MP3, M4A, Opus, FLAC, WAV) · préréglage « Montage » (H.264 à cadence constante) · éditeur d'étiquettes et de pochettes ·
enregistrement de directs · limite de débit et horaires · page des nouveautés d'abonnements, import OPML, NewPipe et Google Takeout ·
icône près de l'horloge (Windows) ou dans la barre des menus (macOS) · onglet « À propos » avec recherche de mise à jour.

**Android** : coller un lien ou le partager depuis une autre application, MP3, M4A, Opus, FLAC (conteneur), MP4 720p ou 1080p,
enregistrement dans Téléchargements › KAYZEN Flux, mise à jour de yt-dlp en un bouton.

**Site** : le champ de la page d'accueil ouvre l'application installée sur l'ordinateur avec le lien collé (`kayzenflux://`).
Le site ne télécharge rien et ne reçoit pas ce lien.

**Extension** : blocage des publicités (requêtes, emplacements, données du lecteur, filet de sécurité),
saut des segments sponsorisés (requête anonymisée par préfixe de hachage), masquage des Shorts,
bouton et menu contextuel « Envoyer vers KAYZEN Flux ». Aucune collecte de données, aucun téléchargement.

## Construire

Prérequis : Node.js 22+, pnpm 10, et pour les tests de bout en bout `yt-dlp` + `ffmpeg` dans le PATH.

```bash
pnpm install
pnpm test                      # tous les tests
pnpm typecheck
pnpm build                     # core, démon, interface, application, extension

pnpm start                     # version navigateur : http://127.0.0.1:49152
pnpm --filter @kayzen-flux/desktop start        # application de bureau (dev)
pnpm --filter @kayzen-flux/extension build      # extension → apps/extension/dist/{chromium,firefox}
pnpm --filter @kayzen-flux/desktop dist:linux   # AppImage + .deb (dist:win, dist:mac sur leur système)
```

Application Windows (Flutter 3.50.4, Visual Studio 2022 avec le développement C++) :

```bash
cd packages/flux_core && dart pub get && dart test
cd ../../apps/windows
node tool/fetch-tools.mjs          # yt-dlp, ffmpeg, Deno et mpv, empreintes vérifiées
flutter run -d windows             # développement
flutter build windows --release && node tool/package.mjs    # installeur dans packaging/release
```

Sous macOS (Xcode) et Linux (Ubuntu 22.04 : `clang cmake ninja-build libgtk-3-dev libmpv-dev patchelf`), dans `apps/windows` :

```bash
node tool/fetch-tools.mjs mac-arm64 && flutter build macos --release && tool/package-mac.sh arm64    # ou mac-x64 / x64
node tool/fetch-tools.mjs linux-x64 && flutter build linux --release && tool/package-linux.sh
```

Les fichiers macOS et Linux officiels sont fabriqués et essayés par `.github/workflows/mac-linux.yml`. L'installeur Windows officiel est fabriqué par GitHub Actions (`.github/workflows/release.yml`), qui essaie aussi la mise à jour
depuis la 1.0 et depuis la dernière version publiée. Application Android : voir [`apps/android/README.md`](apps/android/README.md).
Publication pas à pas : [`docs/MISE-EN-PRODUCTION.md`](docs/MISE-EN-PRODUCTION.md).

## Contribuer

Les contributions sont bienvenues (rapports de bogue, corrections, traductions).

1. Ouvrez d'abord un ticket pour discuter d'un changement important.
2. Créez une branche, ajoutez des tests pour tout changement (tout correctif de bogue ajoute un test), puis
   vérifiez : `pnpm typecheck && pnpm test && pnpm build` (Windows : `dart test` et `flutter analyze` ; Android : `./build.sh test`).
3. Conventions : TypeScript strict, pas de `any` hors tests, messages utilisateur en français, code et identifiants en anglais.
4. Règles du projet à respecter (détail dans `CLAUDE.md`) : traitement uniquement local, **aucun contournement de DRM**,
   aucune utilisation de cookies ou d'identifiants pour accéder à un contenu payant, aucune télémétrie sans consentement,
   aucune marque tierce dans le nom ou les visuels, licences des composants tiers respectées (`THIRD_PARTY_LICENSES.md`).
5. Ouvrez une demande de fusion (pull request) en décrivant le changement et les vérifications effectuées.
   En contribuant, vous acceptez que votre code soit publié sous licence MIT.

## Sécurité

- Démon : écoute sur 127.0.0.1 uniquement, en-tête Host vérifié, jeton de session sur toute l'API, JSON obligatoire en écriture, CSP stricte, seuls les fichiers de la bibliothèque sont lisibles.
- yt-dlp lancé sans shell, arguments en tableau, `--ignore-config`, URL validée et placée après `--`, adresses privées refusées.
- Application : fenêtre isolée (sandbox, sans Node), navigation externe ouverte dans le navigateur, binaires embarqués vérifiés par SHA-256 au démarrage, aucun appel réseau implicite.

## Limites connues

- Taille de l'installeur (151 Mo sous Windows) : ffmpeg, Deno et mpv sont embarqués. Piste : build ffmpeg minimal.
- Installeurs non signés : Windows SmartScreen et macOS Gatekeeper affichent un avertissement.
- Les sites vidéo changent souvent : prévoir des mises à jour régulières du moteur (un clic dans l'app) et de l'extension.
- La recherche dans une page web ne marche pas partout : certains sites chargent leur lecteur après coup ou refusent les programmes de téléchargement, et les médias réservés aux abonnés sont ignorés.
- Android : sans moteur JavaScript, certains sites proposent moins de formats ou échouent ; le téléchargement s'arrête si l'application est fermée.
- macOS et paquet `.deb` : l'application annonce une nouvelle version, à télécharger sur le site ; Windows et l'AppImage se mettent à jour seuls. Android reste en 1.0.1, sans les nouveautés de la 2.0.

## Licence

Code source sous licence **MIT** — voir [`LICENSE`](LICENSE). © 2026 Tarek Belhadj (KAYZEN).

Les composants tiers (yt-dlp, FFmpeg, Deno, Flutter, mpv, Electron, whisper.cpp…) restent soumis à leurs propres licences :
voir [`THIRD_PARTY_LICENSES.md`](THIRD_PARTY_LICENSES.md). Les données de segments SponsorBlock sont sous licence
CC BY-NC-SA 4.0 (usage non commercial, attribution requise). Le nom et le logo KAYZEN Flux ne sont pas couverts par la licence MIT.

---

<!-- kayzen-ecosysteme -->
## Écosystème KAYZEN

Ce projet fait partie des outils publiés par [KAYZEN](https://www.kayzen-lyon.com), agence web et studio produit à Lyon (Tarek Belhadj).
Autres outils : [Kleaner](https://kleaner.kayzen-lyon.com) (nettoyeur PC) · [KAYZEN Flux](https://flux.kayzen-lyon.com) (vidéos et musiques) · [DocuSûr](https://docusur.kayzen-lyon.com) (PDF locaux) · [Kreate](https://kreate.kayzen-lyon.com) (DESIGN.md) · [Konsent](https://konsent.kayzen-lyon.com) (audit RGPD) · [Kloud](https://kloud.kayzen-lyon.com) (Telegram en lecteur) · [Sillage](https://sillage.kayzen-lyon.com) (audience sans cookie) · [Nexus](https://nexus.kayzen-lyon.com) (SEO et IA) · [Sentinel](https://sentinel.kayzen-lyon.com) (pentest IA) · [Omnillink](https://omnillink.kayzen-lyon.com) (API de liens) · [Kosmos](https://kosmos.kayzen-lyon.com) (astronomie).

Un site, une application ou un outil sur mesure ? [Parlons-en](https://www.kayzen-lyon.com/contact) · contact@kayzen-lyon.fr
