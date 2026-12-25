# KAYZEN Flux 2.0 pour Windows : réécriture en Dart (Flutter)

Date : 25/12/2026. Statut : approche A et lots 1 à 3 validés par Tarek ; document relu, à valider avant de coder.

Repères : **[vérifié]** = constaté dans le code ou à la source ; **[à tester]** = hypothèse, avec le jalon qui la tranche.

## 1. Intention

Tarek veut réécrire entièrement l'application Windows avec Dart, pour une interface rapide, élégante, bien animée et une gestion d'état propre, et y ajouter des fonctions inspirées de trois dépôts étudiés. Il a retenu l'approche A et les lots 1, 2 et 3.

**Objectifs**
- Remplacer l'application Electron sous Windows par une application Flutter, sans serveur local, au moins aussi complète que la 1.0.
- Livrer les quinze fonctions des lots 1, 2 et 3 (sections 6, 7 et 7 bis), dans cet ordre.
- Conserver les réglages, la bibliothèque, les abonnements et les liens `kayzenflux://` des utilisateurs actuels.

**Hors périmètre**
- Mac, Linux, Android, extension et site : inchangés, sauf les textes du site qui décrivent la version Windows.
- Import de cookies, comptes utilisateur, contournement de DRM ou de contrôle anti-robot.

**Ce qui serait un échec**
- Perdre une donnée utilisateur, ou bloquer la mise à jour d'une version 1.0 installée.
- Annoncer des téléchargements plus rapides « grâce à Dart » : le débit dépend de yt-dlp.
- Publier la 2.0 sous Windows avec une fonction de la 1.0 en moins.

## 2. Approches étudiées

| Approche | Pour | Contre |
|---|---|---|
| **A. Tout en Dart (retenue par Tarek)** | Une seule application et un seul langage, ni Chromium, ni Node, ni serveur local | Il faut réécrire le cœur et ses tests |
| B. Interface Flutter + moteur Node actuel | Moins de code à réécrire | Deux langages, Node embarqué, serveur local conservé |
| C. Garder Electron | Risque minimal | Ne répond pas à la demande |

## 3. Contraintes

Les règles 1 à 8 de `CLAUDE.md` s'appliquent. Conséquences directes :
- Omni Downloader (GPL-3.0) : idées seulement. Aucun code copié ni traduit.
- yt-dlp, ffmpeg et Deno restent des programmes séparés et non modifiés.
- Arguments toujours en tableau, `--ignore-config`, URL validée et placée après `--`.
- Aucun journal ne contient d'URL, de titre ou de chemin personnel.
- FLAC et WAV issus d'une source compressée ne sont jamais présentés comme « sans perte ».
- Coût zéro. Interface en français, thème clair par défaut, thème sombre conservé.

## 4. Architecture

```
packages/flux_core/        Dart pur, sans Flutter, licence MIT
  lib/src/engine/          arguments yt-dlp, lecture de la progression, erreurs
  lib/src/convert/         arguments ffmpeg, étiquettes, ffprobe
  lib/src/model/           tâches, réglages, bibliothèque, abonnements (objets immuables)
  lib/src/transcript/      sous-titres, whisper, résumé Ollama
  lib/src/update/          lecture de latest.yml, états de mise à jour
  test/                    tests portés depuis packages/core + nouveaux
apps/windows/              application Flutter « kayzen_flux »
  lib/services/            processus, file, stockage, abonnements, système Windows
  lib/state/               fournisseurs Riverpod
  lib/ui/                  thème, composants, pages
  windows/                 lanceur natif C++
```

- **Séparation :** `flux_core` ne lance aucun processus et n'écrit aucun fichier. Il transforme des données, donc il se teste sans Windows ni réseau. `services/` exécute.
- **État :** Riverpod. Les services exposent des flux d'états immuables ; les pages n'appellent jamais un processus directement.
- **Aucun port ouvert :** le démon HTTP disparaît sous Windows. L'extension n'en dépend pas, elle ouvre seulement `kayzenflux://add?url=…` **[vérifié]**.
- **Cohabitation :** `packages/core` (TypeScript) reste la référence pour Mac et Linux. Pour éviter que les deux divergent, des cas communs (entrée → arguments attendus) sont stockés en JSON dans `packages/core/test/fixtures/shared/` et lus par les deux suites de tests.
- **Règle à adapter dans `CLAUDE.md` :** « tout appel à yt-dlp passe par `packages/core` » devient « … par `packages/core` ou `packages/flux_core` ».

### Briques

| Besoin | Choix | Remarque |
|---|---|---|
| Interface | Flutter 3.50.4 / Dart 3.14.4 | Stable au 21/12/2026 **[vérifié]** |
| État | flutter_riverpod 3 | |
| Fenêtre, icône près de l'horloge | window_manager, tray_manager | Mis à jour en décembre 2026 **[vérifié]** |
| Notifications | flutter_local_notifications | Fonctionnement hors Microsoft Store **[à tester, J5]** |
| Lien `kayzenflux://` | app_links + instance unique | |
| Glisser-déposer, choix de dossier | desktop_drop, file_selector | |
| Barre des tâches, presse-papiers, groupes de processus | win32 (appels directs) | `windows_taskbar` n'a pas évolué depuis 2023 |
| Lecteur | media_kit 1.2.6 | MIT. La recette de libmpv désactive GPL (`-Dgpl=false`, `--disable-gpl`) **[vérifié dans la recette ; à confirmer sur la DLL livrée, J0]**. Le paquet embarque un libmpv d'octobre 2024 : vérifier ses failles connues, et prendre une construction plus récente du même dépôt si besoin |
| Étiquettes audio | ffmpeg / ffprobe déjà embarqués | Aucune dépendance en plus |

Chaque brique retenue est ajoutée à `THIRD_PARTY_LICENSES.md`.

### Processus

- Chaque lancement est placé dans un **Job Object** Windows (groupe de processus). `yt-dlp.exe` relance un processus enfant et appelle ffmpeg et Deno : arrêter seulement le premier peut laisser les autres tourner. Fermer le groupe les arrête tous, y compris si l'application plante.
- Sortie lue en UTF-8 (`--encoding utf-8`), testée avec accents et emoji.
- Deno est désigné explicitement (`--js-runtimes deno:<chemin>`), sans modifier `PATH`.
- Seul yt-dlp est copié dans le dossier utilisateur, pour pouvoir se mettre à jour. ffmpeg et Deno sont lus depuis le dossier d'installation. La copie est remplacée si la version livrée est plus récente.
- Les empreintes SHA-256 des outils livrés sont contrôlées au démarrage, comme aujourd'hui, mais sans bloquer l'affichage de la fenêtre.

## 5. Données et migration

Dossier inchangé : `%APPDATA%\KAYZEN Flux` **[vérifié sur ce PC]**. Le format JSON est conservé : volumes faibles, lisible, et retour à la 1.0 possible.

| Fichier | Contenu | Évolution |
|---|---|---|
| `settings.json` | Réglages de la 1.0 | Inchangé, toujours tenu à jour |
| `settings-v2.json` | Réglages ajoutés par la 2.0 | Nouveau. Séparé, car la 1.0 efface les champs qu'elle ne connaît pas |
| `library.json` | Bibliothèque | Champ facultatif `profile` ajouté |
| `archives\` | Éléments déjà pris, par playlist et format | Nouveau ; l'ancien `playlist-archive.txt` est conservé mais n'est plus lu |
| `subscriptions.json` | Abonnements | Champ `follow` ajouté (lot 3) |
| `whisper\` | Moteur et modèles de transcription | Réutilisé, rien à retélécharger |
| `jobs.json` | File de téléchargement | Nouveau |
| `playback.json` | Positions de lecture, 500 au plus | Nouveau |
| `feed.json` | Fil « Nouveautés » | Nouveau (lot 3) |

- Au premier lancement, les trois fichiers existants sont copiés dans `backup-v1\` avant toute écriture.
- Écriture atomique (fichier temporaire puis renommage), une seule à la fois par fichier.
- Un fichier illisible est renommé `.corrompu-<date>` et signalé. Il n'est jamais écrasé en silence.
- **Bibliothèque :** `preset` garde toujours l'un des sept identifiants actuels, le plus proche (Montage → `mp4-2160`, WAV → `flac`). `profile` décrit le format réel, et la 2.0 affiche ce dernier. La 1.0 ne sait pas lire un identifiant inconnu.
- **Conversions personnelles :** elles entrent dans la bibliothèque avec `sourceUrl` vide et `site` « Fichier local ».
- **Retour à la 1.0 :** possible en réinstallant la 1.0, après avoir désactivé la mise à jour automatique. Réglages, bibliothèque et abonnements restent lisibles ; les ajouts de la 2.0 sont ignorés. La procédure est écrite dans la documentation.
- **Thème :** la 1.0 le stocke dans le navigateur embarqué, pas dans ces fichiers. Il n'est pas repris : la 2.0 démarre en clair, avec « Clair », « Sombre » et « Comme Windows » dans les paramètres. C'est la seule préférence perdue.
- Une valeur de réglage invalide garde la valeur précédente, comme `sanitizeSettings` aujourd'hui.
- Après un premier démarrage réussi, les anciens `bin\ffmpeg.exe`, `bin\ffprobe.exe` et `bin\deno.exe` sont supprimés, ainsi que les caches Chromium figurant dans une liste fermée. L'application les avait elle-même créés.

## 6. Lot 1

**1. Pause, reprise, file persistante.**
- États : en attente, connexion, téléchargement, traitement, en pause, terminé, échec, annulé.
- Chaque tâche écrit ses fichiers partiels dans `<dossier de téléchargement>\.flux-temp\<id>`. Mettre en pause arrête le groupe de processus ; reprendre relance la même commande, et yt-dlp continue le fichier `.part`.
- La pause est proposée pendant le téléchargement, pas pendant le traitement ffmpeg.
- La file est enregistrée à chaque changement d'état, pas à chaque progression. Au démarrage, les tâches interrompues reprennent (réglage, activé par défaut) ; celles mises en pause par l'utilisateur restent en pause.
- Annuler supprime le dossier temporaire de cette tâche, et lui seul.
- Playlists : relancer une playlist ne prend que les nouveautés, comme aujourd'hui, mais l'archive est tenue par playlist **et par format**. Une option « Tout reprendre » l'ignore. Aujourd'hui il est commun à tout et ne tient pas compte du format : une playlist prise en MP3 puis demandée en MP4 serait ignorée **[déduit du code ; à confirmer par un test, J2]**.
- Bouton « Réessayer » et réorganisation de la file par glisser-déposer.

**2. Débit et morceaux simultanés.**
- Morceaux simultanés : 1 à 8, 4 par défaut (`-N`). Utile seulement quand le site découpe la vidéo ; l'aide le dit.
- Limite de débit globale, divisée par le nombre de téléchargements simultanés autorisés (`--limit-rate`).
- Plage horaire facultative avec sa propre limite, y compris à cheval sur minuit. Elle s'applique aux tâches lancées ou reprises ; l'interface le précise.

**3. Extrait.**
- Début et fin au format `h:mm:ss`, contrôlés par rapport à la durée (`--download-sections "*80-225"`).
- Coupe rapide par défaut, « Coupe précise » en option (`--force-keyframes-at-cuts`, plus lente car réencodée).
- L'intervalle est ajouté au nom du fichier, pour ne pas écraser la vidéo complète.
- Indisponible pour les playlists. Coupe SponsorBlock et découpage en chapitres désactivés dans ce mode. Pas de pause : une relance repart de zéro, et l'interface le dit.

**4. Taille estimée.** Calculée depuis les formats annoncés (`filesize`, `filesize_approx`, sinon débit × durée), toujours précédée de « environ ». Si une donnée manque : « Taille inconnue ». Un avertissement s'affiche si l'espace libre est inférieur à l'estimation.

**5. Format, codec, sous-titres.**
- Les sept préréglages gardent leurs identifiants, car la bibliothèque et les abonnements les utilisent. Un panneau « Personnaliser » ajoute :
  - conteneur MP4, MKV ou WebM ;
  - codec automatique, H.264, H.265, VP9 ou AV1. C'est une préférence (`-S`), pas une garantie ;
  - WebM limité à VP9 ou AV1 avec Opus. Sans piste compatible : message clair, jamais de réencodage silencieux.
- Sous-titres : langues au choix (`fr` et `en` par défaut), intégrés ou en fichier `.srt`, sous-titres automatiques en option. WebM : fichier séparé seulement.

**6. Intégration Windows.**
- Icône près de l'horloge : ouvrir, tout mettre en pause, tout reprendre, quitter.
- À la première fermeture avec une tâche en cours, l'application demande : continuer en arrière-plan ou quitter. Le choix est mémorisé et modifiable.
- Notifications de fin et d'échec, regroupées pour une playlist. Progression dans la barre des tâches. Chaque élément est désactivable.

**7. Détection des liens copiés.** Désactivée par défaut. Une fois activée, un lien http(s) copié affiche une proposition discrète ; rien n'est analysé ni téléchargé sans clic. Le contenu du presse-papiers n'est ni enregistré ni journalisé.

## 7. Lot 2

**8. Étiquettes et pochettes.**
- MP3, M4A, FLAC et Opus : titre, artiste, album, artiste de l'album, piste, année, genre, commentaire, pochette.
- Depuis la bibliothèque ou par dépôt de fichiers. Par lot, seuls les champs modifiés sont écrits.
- Écriture sans réencodage (`-c copy`) dans un fichier temporaire, contrôle avec ffprobe (pistes, codec, durée), puis remplacement. En cas d'échec, l'original reste intact.
- Un aperçu avant/après précède toute écriture par lot.
- La pochette Opus passe par le champ `METADATA_BLOCK_PICTURE` **[à tester, J6]**. Si le résultat n'est pas lisible dans deux lecteurs courants, la pochette Opus est retirée de l'interface.

**9. SponsorBlock.** Trois modes : désactivé, marquer en chapitres (`--sponsorblock-mark`), couper (`--sponsorblock-remove`). Catégories au choix, avec leur explication en français. Un utilisateur qui avait activé l'option garde « couper » avec les trois catégories actuelles. L'attribution SponsorBlock est affichée.

**10. Conversion de fichiers personnels.**
- Page « Convertir » : déposer des fichiers, choisir un préréglage, lancer. Les conversions passent dans la même file.
- L'original n'est jamais modifié ni écrasé ; un nom déjà pris reçoit un numéro.
- Sorties : MP3, M4A, Opus, FLAC, WAV, MP4 (H.264) et MKV sans réencodage.
- Un fichier chiffré (`drms`, `enca`, `encv` selon ffprobe) est refusé.
- Convertir une source compressée en FLAC ou WAV affiche l'avertissement de la règle 8.

**11. Préréglage « Montage ».**
- MP4, H.264 High, 8 bits 4:2:0, AAC, cadence constante, jusqu'à 4K.
- Une source déjà conforme est gardée telle quelle. Sinon, réencodage local avec x264 (CRF 18), annoncé avant le lancement car long en 4K. Une source SDR est préférée.
- Présenté comme « adapté aux logiciels de montage ». Premiere et DaVinci Resolve ne sont cités qu'après un essai réel dans chacun.

**12. Reprise de lecture et file d'écoute.**
- Position enregistrée après 5 s, puis toutes les 10 s et à la pause. Élément « vu » à 95 %.
- File d'écoute réorganisable, enchaînement automatique, lecture continue pendant la navigation.
- « Effacer l'historique de lecture » dans les paramètres.

## 7 bis. Lot 3

**13. Reconnaissance d'un morceau.**
- Lancée par un bouton dans l'éditeur d'étiquettes, jamais automatiquement.
- Au premier usage, un écran d'accord explique ce qui part : une empreinte acoustique et la durée vers AcoustID, puis des identifiants vers MusicBrainz et Cover Art Archive. Le fichier audio, son nom et son chemin ne partent jamais. L'accord se retire dans les paramètres.
- L'empreinte est calculée sur l'ordinateur par ffmpeg (format `chromaprint`) **[à tester, J7]**.
- L'application présente les candidats avec leur score ; l'utilisateur choisit les champs à appliquer, et l'écriture suit la fonction 8. Aucun résultat : message clair.
- Une requête par seconde au plus vers MusicBrainz, avec un en-tête nommant l'application et son site.
- **Action de Tarek :** créer la clé d'application AcoustID. Cette clé identifie l'application, pas l'utilisateur, et sera lisible dans l'application. Sans clé, le bouton n'apparaît pas.

**14. Enregistrement d'un direct.**
- Un direct est reconnu à l'analyse. Choix : depuis maintenant, ou depuis le début (`--live-from-start`), affiché « expérimental » et proposé seulement pour les sites pris en charge par yt-dlp.
- Un direct programmé peut être attendu (`--wait-for-video`), tant que l'application est ouverte.
- « Arrêter et garder » termine l'enregistrement et produit un fichier lisible. Fermer brutalement le groupe de processus laisserait un fichier incomplet : il faut envoyer une interruption propre, attendre la finalisation, puis assembler les fichiers partiels avec ffmpeg si nécessaire **[à tester, J7]**.
- Durée maximale facultative. Arrêt propre s'il reste moins de 2 Go sur le disque. Pas de pause.
- Un direct occupe une place de téléchargement ; l'interface le montre.

**15. Fil « Nouveautés » et import d'abonnements.**
- Fil chronologique des chaînes suivies, avec « Télécharger », « Masquer » et un filtre par chaîne.
- Lecture du flux RSS public quand il existe, sinon yt-dlp. Avec RSS, la date affichée est celle de publication. Sans RSS, c'est la date de découverte (« repéré le… »), pour éviter une requête par vidéo. L'API YouTube Data n'est pas utilisée (règle 5).
- Chaque abonnement a un mode : « Télécharger automatiquement » (comportement actuel) ou « Suivre seulement ». Les abonnements importés sont en « Suivre seulement », pour ne pas lancer des centaines de téléchargements.
- « Suivre seulement » est enregistré avec `enabled: false` et un champ `follow: true` : en cas de retour à la 1.0, rien ne se télécharge tout seul.
- Import : CSV de Google Takeout, JSON de NewPipe, OPML. Aperçu, dédoublonnage, contrôle de chaque URL ; entités externes refusées dans l'OPML ; fichier de 10 Mo au plus. Export en JSON et OPML.
- La limite passe de 100 à 500 abonnements, avec des vérifications étalées. Le fil garde 90 jours dans `feed.json`.

## 8. Fonctions de la 1.0 à conserver

Critère de sortie avant tout remplacement :
- suppression du fichier sur le disque, export JSON de la bibliothèque, effacement de l'historique, filtres audio et vidéo ;
- téléchargement des N derniers éléments à l'abonnement, page des raccourcis, liens du menu Aide ;
- analyse d'un lien, collage global, playlists jusqu'à 5 000 éléments, 6 téléchargements en parallèle ;
- sept préréglages, quatre modèles de nom, métadonnées et pochette, chapitres séparés, normalisation du volume ;
- bibliothèque : recherche, favoris, ouverture du dossier, retrait, lecteur ;
- abonnements : 100 au plus, intervalles de 1, 3, 6, 12 et 24 h ;
- transcription par sous-titres puis whisper, avec empreintes épinglées ; résumé Ollama limité à la machine ;
- mise à jour de yt-dlp, mise à jour de l'application avec consentement ;
- raccourcis clavier, thèmes clair et sombre, lien `kayzenflux://` qui préremplit sans lancer ;
- refus du DRM et des adresses privées, messages d'erreur en français.

## 9. Interface

```
┌──────────┬───────────────────────────────────────────────┐
│ FLUX     │  Collez un lien                               │
│          │  [ https://…                     ] [Analyser] │
│ Accueil  │                                               │
│ Télécharg│  ┌ miniature ┐ Titre · auteur · 12:40         │
│ Biblioth.│  └───────────┘ [Vidéo] [Audio] [Montage]      │
│ Convertir│   1080p · MP4 · environ 214 Mo                │
│ Abonnem. │   ▸ Extrait   ▸ Personnaliser                 │
│          │                          [ Télécharger ]      │
│ Paramètr.│                                               │
├──────────┴───────────────────────────────────────────────┤
│ ▶ lecteur        ━━━━━━●────────        file d'écoute    │
└──────────────────────────────────────────────────────────┘
```

- Identité actuelle reprise : crème `#F6F0E6`, marine `#0F1D30`, orange `#B4471A`, polices Outfit et Plus Jakarta Sans embarquées. Ce ne sont ni les composants Material par défaut ni une nouvelle charte.
- L'éditeur d'étiquettes s'ouvre depuis la bibliothèque et depuis « Convertir ».
- Animations courtes et utiles : changement de page (180 ms), carte qui passe de l'accueil à la file, progression lissée, réorganisation des listes. Elles sont coupées si Windows demande de réduire les animations.
- Accessibilité : tout au clavier, focus visible, contrastes AA, étiquettes lues par le Narrateur et NVDA, texte agrandi à 200 % sans perte. Fenêtre utilisable dès 380 × 600.

### Finitions attendues (demande de Tarek du 25/12/2026)

- **Fenêtre** : barre de titre dessinée par l'application, aux couleurs de la charte. Boutons réduire, agrandir et fermer redessinés, avec survol, infobulle et état « restaurer ». Glisser pour déplacer, double-clic pour agrandir, ombre et redimensionnement natifs conservés.
- **Clic droit partout où il est utile** : barre de titre, onglets de navigation, téléchargements, bibliothèque, abonnements, nouveautés, champs de texte. Menus maison : icône, libellé lisible, raccourci aligné à droite, séparateurs, action dangereuse en rouge, flèches, Entrée et Échap.
- **Icône près de l'horloge** : menu complet en français.
- **Détails** : infobulles, survols et focus visibles, états vides, squelettes de chargement, fenêtres de confirmation maison (jamais de boîte grise de Windows), messages discrets empilés avec « Annuler » quand l'action est réversible, défilement fin, texte sélectionnable, position et taille de fenêtre mémorisées.
- **Bibliothèques** : composants gratuits et de licence compatible seulement, ajoutés à `THIRD_PARTY_LICENSES.md`.

## 10. Installeur et mise à jour

- L'installeur NSIS reste produit par electron-builder, avec le même identifiant (`fr.kayzen.flux`), à partir du dossier compilé par Flutter (`--prepackaged`). Electron n'est pas embarqué. But : la 2.0 remplace la 1.0 au même endroit, avec le même désinstalleur **[à tester, J0]**.
- Deux chemins à tester depuis la 1.0 : « Redémarrer pour installer » (`--updated --force-run`, installeur visible) et l'installation à la fermeture (`--updated /S`, silencieuse). Les tester aussi avec un dossier d'installation personnalisé.
- Repli si l'essai échoue : script NSIS écrit à la main, qui accepte ces mêmes options. Inno Setup est écarté, car ses options silencieuses sont différentes.
- L'exécutable garde le nom `kayzen-flux.exe`. Les bibliothèques Visual C++ nécessaires sont livrées avec l'application.
- L'application lit le même `https://flux.kayzen-lyon.com/updates/latest.yml`, en https seulement. Elle vérifie le sha512 avant d'installer, n'envoie aucun identifiant et ne cherche rien sans accord. `KAYZEN_DISABLE_UPDATES=1` reste respecté. Mac et Linux utilisent d'autres fichiers et ne sont pas touchés.
- ffmpeg passe à la construction « gpl-shared » du même fournisseur : archive de 90 Mo au lieu de 198 Mo **[vérifié]**. Le H.264 du préréglage « Montage » a besoin de x264, donc de la version GPL, comme aujourd'hui.
- Objectif : installeur sous 200 Mo, contre 277 Mo. C'est une estimation, mesurée au jalon 0.
- Sans certificat, Windows SmartScreen continuera d'avertir, comme pour la 1.0.

## 11. Erreurs et sécurité

- Chaque erreur a un code, un message en français et une action (Réessayer, Mettre à jour le moteur, Ouvrir les paramètres). Les règles de `errors.ts` sont reprises.
- « Copier le rapport » : versions, code d'erreur et système, sans URL ni chemin. Aucun envoi automatique.
- Entrées non fiables contrôlées : URL, lien `kayzenflux://`, JSON de yt-dlp, `latest.yml`, noms de fichiers, étiquettes, réponses d'Ollama.
- Toute suppression se limite à un dossier créé par l'application et vérifié après résolution du chemin.

## 12. Tests

- `flux_core` : tests écrits d'abord, couverture d'au moins 80 %, cas communs avec TypeScript.
- Services : faux `yt-dlp` et faux `ffmpeg` pour la pause, l'annulation, le redémarrage, l'arrêt brutal et le disque plein.
- Bout en bout sous Windows : petit serveur local de médias libres et vrais outils. Aucun site tiers dans les tests automatiques.
- Interface : tests de composants et captures de référence des écrans, en clair et en sombre.
- Avant chaque fin de jalon : `dart analyze`, `dart test`, `flutter test`, `flutter build windows`, plus `pnpm typecheck && pnpm test && pnpm build` si du TypeScript a changé.
- Mesures comparées à la 1.0 sur le même PC : temps d'ouverture, mémoire au repos, taille. Aucun chiffre n'est publié sans mesure.

## 13. Jalons

Chaque jalon laisse l'application Electron intacte et utilisable.

| Jalon | Contenu | Terminé quand |
|---|---|---|
| **J0. Lever les risques** | Installer Flutter ; prototype jetable : installeur, arrêt des processus, lecteur, licence de libmpv | Une 1.0 installée dans un environnement de test passe à la 2.0 sans perdre ses données ; aucun processus orphelin ; vidéo VP9 et audio Opus lus ; taille mesurée |
| **J1. Cœur Dart** | `flux_core`, tests portés, cas communs | Tests des deux langages verts, couverture ≥ 80 % |
| **J2. Moteur** | Processus, stockage, migration, file persistante (1) | Pause, redémarrage et coupure brutale testés |
| **J3. Interface principale** | Thème, navigation, accueil, téléchargements, paramètres (2 à 5) | Un lien se télécharge dans chaque préréglage |
| **J4. Parité** | Bibliothèque, lecteur, abonnements, transcription, résumé, mises à jour | Toute la section 8 cochée |
| **J5. Windows** | Icône, notifications, barre des tâches, liens copiés (6, 7) | Essais sous Windows 10 ; Windows 11 par Tarek |
| **J6. Lot 2** | Étiquettes, SponsorBlock, conversion, montage, lecture (8 à 12) | Fichiers relus dans des logiciels tiers |
| **J7. Lot 3** | Reconnaissance, directs, « Nouveautés » et import (13 à 15) | Un direct arrêté donne un fichier lisible ; import des trois formats testé ; rien ne part sans accord |
| **J8. Publication** | CI, licences, documentation, site, version 2.0.0 | Mise à jour réelle 1.0 → 2.0 réussie, puis mise en ligne |

- L'essai de mise à jour ne se fait pas sur l'installation personnelle de Tarek, présente sur ce PC, mais sur les machines Windows de GitHub Actions, gratuites pour ce dépôt public, avec des données fictives. Ce PC est sous Windows 10 Famille, sans bac à sable Windows.
- L'aspect visuel est contrôlé sur ce PC, en lançant l'application sans l'installer, avec un dossier de données séparé.
- Windows 11, Premiere et DaVinci Resolve demandent un essai par Tarek. Sans cet essai, ils ne sont pas annoncés comme testés.
- `latest.yml` n'est remplacé qu'en J8. L'installeur 1.0 reste disponible pour revenir en arrière.
- Après stabilisation, la cible Windows d'Electron est retirée. Electron reste pour Mac et Linux.

## 14. Risques

| Risque | Réponse |
|---|---|
| La mise à jour 1.0 → 2.0 échoue | Premier essai dès J0, repli sur un script NSIS dédié |
| AcoustID est réservé à un usage non commercial **[vérifié]** | Flux est gratuit et open source, mais édité par une entreprise : obtenir leur confirmation avant J7, sinon retirer la fonction 13 |
| Deux cœurs à maintenir (TypeScript et Dart) | Cas de test communs ; passage de Mac et Linux à Flutter à étudier plus tard |
| Chemin du projet long et avec une espace | Flutter installé dans un chemin court ; compilation vérifiée en J0 |
| Espace disque : environ 20 Go libres sur D: | Seuil de 10 Go contrôlé avant compilation, nettoyage après chaque jalon |
| libmpv ancien | Construction plus récente du même dépôt, licence contrôlée |

## 15. Laissé au développeur

Découpage fin des composants, noms internes, organisation des fournisseurs Riverpod, durées exactes des animations, textes d'aide, versions correctives des paquets.

## 16. Résultats du jalon 0 (25/12/2026)

- **Mise à jour 1.0 → 2.0 [vérifié]** : six essais réussis dans GitHub Actions (run 51733672352), sous Windows Server 2022 et 2025, en mode silencieux, en mode « Redémarrer pour installer » et avec un dossier d'installation personnalisé. Une seule entrée de désinstallation, même dossier, ancien Electron retiré, données et lien `kayzenflux://` intacts, désinstallation propre.
- **Correction trouvée grâce à l'essai** : avec `--updated`, l'installeur d'electron-builder attendait un clic sur sa dernière page. Un fichier `installer.nsh` rend maintenant toute mise à jour silencieuse ; l'application est relancée si `--force-run` est présent.
- **Taille [vérifié]** : installeur d'essai de 147 Mo, contre 277 Mo pour la 1.0.
- **Processus [vérifié]** : le Job Object arrête tous les enfants, à l'arrêt demandé comme au plantage ; le fichier `.part` est repris.
- **Lecteur [vérifié]** : VP9, H.264 et Opus lus ; libmpv de novembre 2026, sous LGPL.
- **Non vérifié** : Windows 11 sur un vrai PC, Premiere, DaVinci Resolve.
