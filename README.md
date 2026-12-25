<h1 align="center">KAYZEN Flux</h1>

<p align="center"><b>Télécharger et convertir vidéos et musiques en MP3, M4A, Opus, FLAC ou MP4, sur votre ordinateur. Gratuit, libre, sans publicité ni compte. Une alternative à notube et aux convertisseurs en ligne.</b></p>

<p align="center">
  <a href="https://flux.kayzen-lyon.com"><img src="https://img.shields.io/badge/Site-flux.kayzen--lyon.com-B7481F" alt="Site : flux.kayzen-lyon.com"></a>
  <a href="https://flux.kayzen-lyon.com/#telecharger"><img src="https://img.shields.io/badge/T%C3%A9l%C3%A9charger-gratuit-B7481F" alt="Télécharger : gratuit"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/Licence-MIT-1F3B61" alt="Licence : MIT"></a>
  <a href="https://flux.kayzen-lyon.com"><img src="https://img.shields.io/badge/Plateformes-Windows%20%C2%B7%20macOS%20%C2%B7%20Linux-0BBE6D" alt="Plateformes : Windows · macOS · Linux"></a>
</p>

<p align="center">
  <a href="https://flux.kayzen-lyon.com"><img src="docs/captures/apercu-site.png" alt="Capture d'écran du site KAYZEN Flux" width="860"></a>
</p>

Téléchargeur et convertisseur multimédia **local-first**, **gratuit et open source** (licence MIT),
sans publicité ni pistage, propulsé par [yt-dlp](https://github.com/yt-dlp/yt-dlp).
Application de bureau (Windows en version 2.0, macOS et Linux en version 1.0), extension navigateur de lecture sans pub et site vitrine.

Dépôt : https://github.com/kayzen-lyon/kayzenflux · Installeurs : https://flux.kayzen-lyon.com/#telecharger

> Usage personnel, pour des contenus que l'utilisateur a le droit de copier. Les contenus protégés par DRM sont refusés.
> **Avant publication : suivre [`docs/MISE-EN-PRODUCTION.md`](docs/MISE-EN-PRODUCTION.md).**

## Contenu du dépôt

| Dossier | Rôle | Tests |
| --- | --- | --- |
| `apps/windows` | **Application Windows 2** (Flutter, Dart) : interface, file de téléchargements, bibliothèque, lecteur, installeur | essais réels du moteur + mise à jour depuis la 1.0 |
| `packages/flux_core` | Cœur en Dart de l'application Windows (mêmes règles que `packages/core`, cas de test communs) | oui |
| `packages/core` | Cœur en TypeScript (macOS, Linux) : URL, formats, arguments yt-dlp, progression, DRM, erreurs, transcription, flux | couverture ≥ 80 % exigée |
| `apps/daemon` | Moteur local (127.0.0.1) : file de tâches, temps réel, bibliothèque, abonnements, transcription | dont téléchargements réels |
| `apps/ui` | Interface React + Tailwind (maquette Stitch Kayzen, clair/sombre) | — (vérifiée par captures) |
| `apps/desktop` | Application Electron 1.x (macOS et Linux) : moteur intégré, binaires embarqués vérifiés, lien `kayzenflux://` | oui |
| `apps/extension` | Extension MV3 Chrome/Edge/Firefox : lecture sans pub, SponsorBlock, « Envoyer vers » | oui + test dans Chrome |
| `apps/site` | Site vitrine statique + pages légales (aucune fonction serveur) | pages légales |

## Fonctions

Tout est gratuit, sans compte ni clé de licence :
MP3, M4A, Opus, FLAC (conteneur : n'ajoute aucune qualité à la source), MP4 jusqu'en 4K · SponsorBlock ·
titre/artiste/pochette · sous-titres · playlists jusqu'à 5 000 éléments · jusqu'à 6 téléchargements en parallèle ·
abonnements à des chaînes, playlists ou podcasts (téléchargement automatique des nouveautés) ·
un fichier par chapitre · volume normalisé (EBU R128) · transcription Markdown horodatée (sous-titres ou
reconnaissance vocale locale whisper.cpp) · résumé local via Ollama · bibliothèque, recherche, favoris, export ·
lecteur audio/vidéo hors connexion · modèles de nom de fichier · raccourcis clavier · mode sombre.

**En plus sous Windows (2.0)** : pause et reprise, même après un redémarrage · extrait précis · conversion de fichiers personnels
(MP4, MKV, MP3, M4A, Opus, FLAC, WAV) · préréglage « Montage » (H.264 à cadence constante) · éditeur d'étiquettes et de pochettes ·
enregistrement de directs · limite de débit et horaires · page des nouveautés d'abonnements, import OPML, NewPipe et Google Takeout ·
icône près de l'horloge.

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

Les installeurs officiels sont fabriqués par GitHub Actions (`.github/workflows/release.yml`).

## Contribuer

Les contributions sont bienvenues (rapports de bogue, corrections, traductions).

1. Ouvrez d'abord un ticket pour discuter d'un changement important.
2. Créez une branche, ajoutez des tests pour tout changement (tout correctif de bogue ajoute un test), puis
   vérifiez : `pnpm typecheck && pnpm test && pnpm build`.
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
- Les nouveautés de la 2.0 n'existent que sous Windows ; macOS et Linux restent en 1.0, Android en 1.0.1.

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
