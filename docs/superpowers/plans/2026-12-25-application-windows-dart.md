# Application Windows 2.0 en Dart : plan d'exécution

**But :** remplacer l'application Electron sous Windows par une application Flutter complète, puis publier la 2.0 et le site.
**Conception :** `docs/superpowers/specs/2026-12-25-application-windows-dart-design.md` (fait foi pour chaque comportement).
**Exécution :** native, sans pause de validation (Tarek a donné tous les droits et attend le produit fini).

## Contraintes globales
- Règles 1 à 8 de `CLAUDE.md`. Aucun achat, aucune donnée irrécupérable supprimée.
- Rien n'est mis en ligne tant que la mise à jour 1.0 → 2.0 n'est pas verte dans GitHub Actions.
- `flux_core` : Dart pur, sans processus ni écriture, couverture ≥ 80 %.
- Essais avec `KAYZEN_DATA_DIR` séparé, jamais sur l'installation de Tarek ; son coupé.

## Tâches
- [ ] **T1. Cœur** `packages/flux_core` : engine (url, errors, presets, args, progress, info, feed), convert (args, probe, tags), model (settings, job, library, subscription), transcript (subtitles, whisper, summary), update (latest, state, redact), deeplink, import (Takeout, NewPipe, OPML). Cas communs dans `packages/core/test/fixtures/shared/`.
- [ ] **T2. Services** `apps/windows/lib/services` : JobGroup (Job Object), ProcessRunner, JsonStore (migration, sauvegarde, atomique), Tools, JobQueue (pause, reprise, persistance, conversions, directs), Subscriptions, Whisper, Ollama, Updater. Essais avec de vrais outils et un serveur local.
- [ ] **T3. Interface** : composants premium d'abord (barre de titre, menus contextuels, dialogues, messages ; voir « Finitions attendues » dans la conception), puis thème, navigation, accueil, téléchargements, bibliothèque, lecteur, abonnements et nouveautés, convertir, étiquettes, paramètres, raccourcis.
- [ ] **T4. Windows** : icône, notifications, barre des tâches, presse-papiers, lien, instance unique.
- [ ] **T5. Fabrication** : outils embarqués, installeur, CI, essai de mise à jour 1.0 → 2.0 avec la vraie application.
- [ ] **T6. Relecture** indépendante, corrections, captures.
- [ ] **T7. Site et documents**, publication, contrôle en ligne.

## Points de vigilance (à couvrir par des tests)
1. Fermeture brutale pendant un téléchargement : la tâche revient et reprend le `.part`.
2. `library.json` abîmé : renommé et signalé, jamais écrasé.
3. Titre avec emoji, accents, 300 caractères ou nom réservé Windows.
4. Fichier déplacé ou supprimé hors de l'application : message clair, aucune exception.
5. `latest.yml` malformé, http, ou empreinte fausse : aucune installation.

## Décisions prises en route
- **Fonction 13 (reconnaissance d'un morceau) non livrée** : AcoustID demande un compte, une clé et un accord pour un éditeur professionnel. Le bouton n'existe pas et le site n'en parle pas.
- **Hébergement de l'installeur 2.0** : version GitHub du dépôt public, relayée par le Worker du site. IONOS demande des identifiants que je n'ai pas ; R2 demande une carte.
