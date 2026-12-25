# Mise en production de KAYZEN Flux — ce qu'il reste à faire de ton côté

KAYZEN Flux est **entièrement gratuit et open source (licence MIT)** : plus de vente, plus de paiement, plus de clé de licence.
Les étapes ci-dessous engagent ton nom ou des comptes à ton nom : c'est à toi de les faire, dans cet ordre.

## 0. Validation juridique (avant toute publication)

À soumettre à un avocat en propriété intellectuelle :

- [ ] Positionnement du produit (téléchargeur local, copie privée, article L.335-2-1 du CPI).
- [ ] Textes du site : `apps/site/public/mentions-legales.html`, `cgu.html`, `confidentialite.html` (les CGV ont été supprimées : rien n'est vendu).
- [ ] **SponsorBlock** : données sous licence CC BY-NC-SA 4.0. L'application étant gratuite, sans publicité ni offre payante, l'usage est non commercial ; l'attribution figure dans `THIRD_PARTY_LICENSES.md` et dans la fenêtre de l'extension. Toute monétisation future imposerait de réexaminer ce point.
- [ ] **FFmpeg** livré en version GPL (seule disponible chez la source utilisée), comme programme séparé appelé en ligne de commande. Vérifier l'analyse et l'offre de code source (`THIRD_PARTY_LICENSES.md`).

## Publier l'application Windows (2.x)

1. Changer la version à trois endroits (la fabrication refuse des versions différentes) : `apps/windows/pubspec.yaml`, `apps/windows/packaging/package.json`, `appVersion` dans `apps/windows/lib/state/app.dart`. Écrire `docs/versions/X.Y.Z.md`.
2. Fusionner dans `main`, puis *Actions > release > Run workflow* **depuis `main`** (GitHub refuse de créer une version depuis une branche qui modifie la chaîne elle-même). La chaîne teste, fabrique l'installeur, puis l'installe par-dessus la vraie 1.0 publiée (Windows Server 2022 et 2025, installation silencieuse, visible et dans un dossier personnalisé) et par-dessus la dernière version publiée et vérifie que les données sont intactes. Le brouillon n'est créé que si tout réussit, avec **le fichier testé**.
3. Publier le brouillon GitHub `vX.Y.Z`. Ne pas y ajouter de `.blockmap`.
4. Mettre `WINDOWS_RELEASE` à `X.Y.Z` dans `apps/site/relais.js`, `VERSION_WINDOWS` dans `apps/site/src/donnees.mjs` et le lien de `apps/site/public/assets/config.js`, puis `node scripts/generer-pages.mjs` et `npx wrangler deploy` dans `apps/site`. À partir de là, les applications installées se voient proposer la mise à jour.
5. *Actions > release* avec l'option `check_online` : une vraie 1.0 installée doit se mettre à jour toute seule depuis le site.
6. **Retour en arrière** : `WINDOWS_RELEASE = null` et redéployer. Les mises à jour reviennent à la 1.0 conservée chez IONOS ; les postes déjà passés à la version suivante y restent.

Attention à l'ordre : un envoi sur `main` redéploie aussi le site. Ne changer les numéros du site (étape 4) qu'une fois la version GitHub publiée.

Le site (Cloudflare Worker) relaie les applications et leurs annonces de version depuis GitHub, l'extension et les fichiers 1.0 depuis IONOS. Rien n'est à déposer chez IONOS pour les applications.

## Publier l'application macOS et Linux (2.x)

Même code que Windows (`apps/windows`), même numéro de version, mais une version GitHub à part.

1. Changer la version comme pour Windows et écrire `docs/versions/mac-linux-X.Y.Z.md`.
2. Fusionner dans `main`, puis *Actions > mac-linux > Run workflow* avec `draft_release`. La chaîne analyse, essaie le vrai moteur sur les deux systèmes, fabrique `.dmg`, `.AppImage` et `.deb`, installe le `.deb` par-dessus la 1.0 publiée, ouvre l'application sur plusieurs distributions et sur Mac Intel et Apple, et garde des captures d'écran **à regarder avant de publier**.
3. Publier le brouillon `mac-linux-vX.Y.Z` **sans le marquer comme dernière version** (« dernière version » désigne Windows).
4. Mettre `MAC_LINUX_RELEASE` à `X.Y.Z` dans `apps/site/relais.js`, `VERSION_MAC_LINUX` dans `apps/site/src/donnees.mjs` et les quatre liens de `apps/site/public/assets/config.js`, puis régénérer les pages et envoyer sur `main`.

Mises à jour : l'AppImage lit `latest-linux.yml` et se remplace seule (ce fichier reste celui de la 1.0 tant que la 2.0.1 n'a pas été essayée, voir `relais.js`) ; Mac et `.deb` annoncent la version et renvoient au site. `latest-mac.yml` reste celui de la 1.0 : sans signature Apple, une 1.0 ne peut pas installer seule une nouvelle version.

## Publier l'application Android

1. Changer la version à deux endroits : `versionCode` et `versionName` dans `apps/android/app/src/main/AndroidManifest.xml`, puis `BuildInfo.java`. Écrire `docs/versions/android-X.Y.Z.md`.
2. Fabriquer l'APK : voir `apps/android/README.md`. **Toujours avec la même clé** (`~/.config/kayzen-flux`, à sauvegarder hors de l'ordinateur) ; sinon les utilisateurs doivent désinstaller l'application.
3. L'essayer sur un vrai téléphone : ouverture, un MP3 et une vidéo. La 1.0.0 avait été publiée sans cet essai et ne s'ouvrait sur aucun appareil.
4. Publier la version GitHub `android-vX.Y.Z` avec l'APK, **sans la marquer comme dernière version** : `gh release create android-vX.Y.Z --latest=false …` (« dernière version » désigne Windows).
5. Mettre `ANDROID_RELEASE` à `X.Y.Z` dans `apps/site/relais.js`, `VERSION_ANDROID` dans `apps/site/src/donnees.mjs` et le lien de `apps/site/public/assets/config.js`, puis régénérer les pages et `npx wrangler deploy`.

## 1. Dépôt GitHub et installeurs (ancienne application 1.x et extension)

- Dépôt **public** : https://github.com/kayzen-lyon/kayzenflux, licence MIT (fichier `LICENSE`). L'ancien dépôt kayzenlyon-ai n'est plus utilisé.
- Avec l'option « other_systems », la chaîne GitHub Actions (`.github/workflows/release.yml`) fabrique aussi macOS Apple Silicon et Intel (.dmg), Linux (.AppImage, .deb) et l'extension, disponibles en artefacts de l'exécution.
- Nouvelle version : augmenter `version` dans `apps/desktop/package.json` (et `apps/extension/package.json`), pousser, puis *Actions > release > Run workflow*.
- Aucun secret n'est obligatoire : sans certificat, les installeurs sont produits mais non signés.
- Signature (recommandée, sinon avertissements Windows SmartScreen / macOS Gatekeeper) : ajouter les secrets `WIN_CSC_LINK`, `WIN_CSC_KEY_PASSWORD` (certificat Windows), `CSC_LINK`, `CSC_KEY_PASSWORD`, `APPLE_ID`, `APPLE_APP_SPECIFIC_PASSWORD`, `APPLE_TEAM_ID` (Apple Developer Program). Ils sont pris en compte automatiquement.
- **Signature Windows gratuite** : la [SignPath Foundation](https://signpath.org) signe gratuitement les projets open source (licence reconnue par l'OSI, comme MIT). Candidater sur https://signpath.org avec le dépôt public ; une fois accepté, la signature se fait depuis GitHub Actions via leur action officielle (requête de signature sur l'artefact Windows produit par la CI), à ajouter au job `desktop` de `release.yml`. Conditions à vérifier au moment de la demande (projet actif, construction reproductible sur la CI, aucun composant propriétaire).
- **Microsoft Store** : l'inscription est gratuite pour les développeurs individuels (compte Partner Center). Le Store signe lui-même les paquets qu'il distribue, ce qui supprime l'avertissement SmartScreen pour les utilisateurs qui passent par lui. Fiche et règles : voir `docs/STORES.md`.

## 2. Hébergement de l'extension et des installeurs 1.0 (IONOS)

- Les installeurs publics 1.0 et l'extension sont hébergés chez **IONOS** et servis sur **https://telechargements.kayzen-lyon.com/**.
- **HTTPS (depuis le 25/12/2026)** : il est assuré par **Cloudflare**, qui gère le DNS de `kayzen-lyon.com`. IONOS n'a pas de certificat pour ce sous-domaine : le trajet visiteur → Cloudflare est chiffré, le trajet Cloudflare → IONOS reste en HTTP. Réglages à conserver dans Cloudflare :
  - DNS : enregistrements `telechargements` en mode **proxy** (en « DNS seulement », l'erreur de certificat revient) ;
  - règle de configuration : SSL **Flexible** pour `telechargements.kayzen-lyon.com` seulement (le reste de la zone est en « Full ») ;
  - règle de redirection : l'accueil `/` renvoie (302) vers `https://flux.kayzen-lyon.com/#telecharger` ; les fichiers restent servis directement ;
  - Worker `redirection-www-telechargements` : `www.telechargements.kayzen-lyon.com` renvoie (301) vers la même adresse sans `www`. Son certificat vient du domaine personnalisé du Worker ; celui de la zone ne couvre qu'un niveau de sous-domaine.
- Pour chiffrer aussi le trajet Cloudflare → IONOS : activer un certificat chez IONOS pour ce sous-domaine, puis supprimer la règle Flexible.
- Déposer pour chaque version les fichiers de `apps/desktop/release/` (artefacts de la CI) : `.dmg`, `.zip` macOS, `.AppImage`, `.deb`, et les archives de l'extension.
- Renseigner ensuite les liens publics dans `apps/site/public/assets/config.js` (rubrique `downloads`).
- Limiter la conservation des journaux d'accès IONOS (adresse IP) au strict nécessaire : la politique de confidentialité mentionne cet hébergement.

## 2 bis. Mises à jour automatiques de l'ancienne application 1.x

L'application demande l'accord de l'utilisateur au premier lancement (rien n'est vérifié sans réponse), puis vérifie au démarrage et toutes les 6 h, télécharge en arrière-plan et propose « Redémarrer pour installer » (jamais imposé ; sinon installation à la fermeture). Bouton « Rechercher maintenant » dans *Moteur & Paramètres*.

- **Adresse** : `publish.url` dans `apps/desktop/electron-builder.yml`, par défaut `https://flux.kayzen-lyon.com/updates/` (https obligatoire). Autre adresse pour un build : `electron-builder … -c.publish.url=https://exemple.fr/maj/`. Désactivation sur un poste : variable `KAYZEN_DISABLE_UPDATES=1`.
- **Fichiers à déposer** dans ce dossier, pour chaque version, depuis `apps/desktop/release/` (ils sont dans les artefacts de la CI) :
  - Windows : rien, voir « Publier l'application Windows » ;
  - macOS : `latest-mac.yml`, les `.zip` (arm64 et x64) et leurs `.blockmap` (le `.zip` est indispensable, le `.dmg` ne sert qu'à la première installation) ;
  - Linux : rien, `latest-linux.yml` vient de la version GitHub macOS et Linux. Le paquet `.deb` ne se met **pas** à jour seul : l'application renvoie vers la page de téléchargement.
  - Déposer les installeurs **avant** les `latest*.yml` (sinon les clients voient une version introuvable).
- **Hébergement** : déposer ces fichiers à la racine de l'espace IONOS de `telechargements.kayzen-lyon.com` (pas de sous-dossier `updates/`). Le Worker du site les relaie sous `https://flux.kayzen-lyon.com/updates/` (`apps/site/relais.js`).
- **Sécurité** : electron-updater vérifie l'empreinte **sha512** annoncée dans `latest*.yml` avant d'installer. Cela détecte un fichier corrompu, mais pas un serveur compromis (qui changerait aussi le `.yml`) : seule la **signature de code** (Windows, et macOS où elle est obligatoire pour la mise à jour) garantit l'origine. Signer les versions avant d'ouvrir les mises à jour au public.
- **Confidentialité** : aucune donnée personnelle envoyée ; l'identifiant aléatoire qu'electron-updater ajoute normalement à chaque requête est remplacé par une valeur identique pour tous. Le serveur voit l'adresse IP et la version (en-tête User-Agent) : limiter la conservation des journaux d'accès.

## 3. Site (Cloudflare Workers) — EN LIGNE

1. FAIT : Worker Cloudflare `kayzenflux` (`apps/site/wrangler.jsonc`), déploiement automatique à chaque envoi sur `main` (Workers Builds). Le site était auparavant sur Vercel.
2. Site 100 % statique : plus aucune fonction serveur ni variable d'environnement. **Supprimer** dans Vercel les anciennes variables `STRIPE_WEBHOOK_SECRET`, `KAYZEN_LICENSE_PRIVATE_KEY`, `RESEND_API_KEY`, `MAIL_FROM` si elles existent, puis désactiver le webhook et les liens de paiement Stripe et le domaine d'envoi Resend s'ils avaient été créés.
3. Domaine `flux.kayzen-lyon.com` : domaine personnalisé du Worker, déclaré dans `wrangler.jsonc`. Le DNS de `kayzen-lyon.com` se gère chez Cloudflare ; IONOS garde l'enregistrement du nom de domaine.
4. L'ancienne clé privée de licence (`keys/private.pem`) ne sert plus : la conserver hors ligne ou la détruire, mais ne jamais la publier.
5. Les pages HTML sont générées : modifier `apps/site/src/`, puis `node scripts/generer-pages.mjs` (et `node scripts/generer-css.mjs` si des classes changent), puis `npx vitest run`. Ne pas modifier `public/*.html` à la main.
6. La fréquentation est mesurée par Sillage, sans cookie ; le refus et les durées sont décrits dans la politique de confidentialité.

## 4. Extension

Fiches complètes, justifications des autorisations et visuels : **`docs/STORES.md`** et `docs/store-assets/`.

- **Chrome Web Store** (compte développeur payant, frais unique) : téléverse `kayzen-flux-extension-chromium-1.0.0.zip`. Déclarations : aucune donnée collectée ; justification de chaque permission (`storage` réglages, `scripting` lecture sans pub, `declarativeNetRequest` blocage des publicités, `contextMenus` menu « Envoyer vers », `activeTab` envoi de la page courante, accès aux sites vidéo et à `sponsor.ajay.app`).
- **Firefox Add-ons** (gratuit) : `kayzen-flux-extension-firefox-1.0.0.zip`.
- **Edge Add-ons** (gratuit) : même archive que Chrome.
- Renseigne ensuite les liens des stores dans `config.js`.

## 5. Avant d'annoncer le lancement

- [ ] Tester sur une vraie machine Windows, Mac et Linux : installation, lien depuis l'extension, téléchargement réel (audio et vidéo), abonnement à une chaîne, mise à jour du moteur.
- [ ] Tester l'extension sur les vrais sites vidéo (le blocage des publicités dépend de sites qui changent souvent : prévoir des mises à jour régulières).
- [ ] Vérifier les adresses des hébergeurs (Cloudflare, IONOS) et du registrar dans les mentions légales.
- [ ] Retirer le commentaire « MODÈLE À FAIRE VALIDER » en tête des pages légales une fois validées.
