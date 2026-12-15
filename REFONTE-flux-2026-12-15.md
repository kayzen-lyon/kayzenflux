# Suivi — refonte de flux, 15 décembre 2026

Branche `refonte/2026-12-15` (depuis `origin/main`, 39a329c). Worktree `D:/1x/kayzenflux-refonte`.

| Lot | État |
|---|---|
| 0 Audit et PRD | fait, Lighthouse prod 99 / 100 / 100 / 100 |
| 1 Gabarit identique à www | fait (comparaison 375 px et 1440 px, thème clair) |
| 2 Mentions légales et identité | fait |
| 3 Contenu français | fait |
| 4 Langues | fait (français seul, hreflang fr + x-default) |
| 5 Contrôles | en cours |
| 6 Préversion Worker | à faire |
| 7 Publication | à faire |

Régénération : `npm run pages` (HTML), `npm run css` (Tailwind de www, nécessite le dépôt de www), `npm run qr` (carte de contact). Ne pas modifier `public/*.html` à la main : éditer `src/pages.mjs` / `src/gabarit.mjs`.
