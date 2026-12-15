# PRD — Refonte de KAYZEN Flux (flux.kayzen-lyon.com), 15 décembre 2026

## Constat (lot 0)
- Site statique servi par le Worker Cloudflare `kayzenflux` (dossier `apps/site/public/`), production = branche `main` (39a329c). En ligne : 200, `Server: cloudflare`.
- Gabarit sans rapport avec www : pas de bandeau, pas d'en-tête intelligent ni de méga-menu, pied de page différent (SIRET, TVA et hébergeur en pied), pas de sélecteur de langue, feuille `style.css` maison, mur animé `immersif.js`.
- Mentions fausses : hébergeur déclaré « Vercel Inc. » alors que le site est sur Cloudflare ; « TVA non applicable, art. 293 B du CGI » (la mention actuelle est L. 233-3 du CIBS) ; politique de confidentialité fondée sur Vercel (DPA Vercel).
- Contenu : positionnement « Lyon » (« Conçue à Lyon », « KAYZEN Lyon »), QR de carte de contact dans le corps de page, vCard au nom de la personne, `llms.txt` avec des liens `*.vercel.app`.
- Lighthouse mobile de la production (Edge headless) : performance 99, accessibilité 100, bonnes pratiques 100, SEO 100 (FCP 1,3 s, LCP 2,1 s, TBT 0, CLS 0). Rapport : `lighthouse-prod-avant.json`.

## Cible
Même enveloppe que www.kayzen-lyon.com, contenu produit conservé, mentions exactes, aucune régression sur les scores ci-dessus.

## Lots
0. Audit (ce document, `REFONTE-flux-2026-12-15.md`, Lighthouse).
1. Gabarit : bandeau (offre de www), en-tête intelligent, méga-menu avec entrées vers www et les autres applications, menu mobile, sélecteur de langue, thème clair par défaut sans flash (jamais « système »), progression et retour en haut, bouton d'accessibilité, carte de contact, pied de page en ligne de www, Outfit. CSS = Tailwind compilé avec la configuration de www ; pages générées par `scripts/generer-pages.mjs`.
2. Légal : bloc faits légaux de www (EI, SIREN/SIRET, APE 62.01Z, siège, locaux, TVA L. 233-3 CIBS, hébergeur Cloudflare, IONOS pour le domaine et les installeurs).
3. Contenu : France + Europe, « Lyon » retiré hors adresse, réponse directe en tête, FAQ élargie et `FAQPage` cohérent, date de vérification, avertissements de droits conservés.
4. Langues : un seul contenu existe (français) ; hreflang `fr` + `x-default` auto-référencés.
5. Contrôles : tests, build, balises (title ≤ 60, description ≤ 155, un H1, canonical, robots, sitemap), Lighthouse.
6. Préversion Worker (`--preview-alias refonte`), comparaison des liaisons avec la production.
7. Publication si 5 et 6 sont verts.

## Décisions prises (accord permanent de Tarek, aucune question posée)
- **Pas de React** : le site reste statique. Je porte le gabarit de Kloud (déjà porté) et compile la feuille avec Tailwind et la configuration de www, pour que classes et rendu soient identiques.
- **Héros à deux boutons** : « Télécharger gratuitement » (bouton du produit, premier) puis « Réserver un échange de 30 min » (www/rendez-vous). Le lien « Voir le code source » descend dans la section « Libre et gratuit ».
- **Bandeau** : l'offre en cours de www (−30 % jusqu'au 31/12/2026, « Obtenir mon devis » vers www). Il se masque tout seul après cette date.
- **Logo** : inchangé (`logo-mark.png`), mot-symbole « Flux / by KAYZEN » à côté.
- **Langues** : le sélecteur ne propose que le français, faute de contenu traduit ; aucune nouvelle langue dans cette vague.
- **Pied de page** : comme www (contact sur une ligne, six applications phares, barre légale en bas). SIRET, TVA et hébergeur ne sont plus en pied : ils sont dans les mentions légales.
- **Nom de Tarek** : uniquement dans mentions légales, confidentialité et CGU ; retiré de la carte de contact (vCard `KAYZEN`, QR régénéré), du pied et des données structurées (éditeur = KAYZEN, www).
- **Mur animé et `style.css`** : supprimés (remplacés par l'enveloppe de www) ; `apercu/` reste hors publication.
- **`vercel.json`, `worker.js`, `wrangler.jsonc`, `_headers`** : non modifiés (les en-têtes et le relais des téléchargements restent identiques).
- **Questions de droits** : l'avertissement « Est-ce légal ? », la mention des DRM et des conditions des plateformes sont conservés tels quels.
- **Commentaire « MODÈLE À FAIRE VALIDER PAR UN AVOCAT »** des pages légales conservé.
