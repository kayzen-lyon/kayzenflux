/* Génère les pages HTML de public/ à partir de src/pages.mjs et de l'enveloppe src/gabarit.mjs.
 * Usage : node scripts/generer-pages.mjs  (ou npm run pages) */
import { writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { bandeau, carteContact, entete, flottants, menuMobile, piedDePage } from '../src/gabarit.mjs';
import { page404, pages } from '../src/pages.mjs';

const racine = join(dirname(fileURLToPath(import.meta.url)), '..', 'public');

const enveloppe = (p) => `${p.tete}
<body>
<a href="#main-content" class="skip-link">Aller au contenu principal</a>
<div class="fixed top-[var(--topbanner-h)] left-0 right-0 h-0.5 z-[80] scroll-progress-bar bg-primary motion-reduce:hidden" aria-hidden="true"></div>
${bandeau()}
${entete()}
${menuMobile()}
${carteContact()}
${p.main}
${piedDePage()}
${flottants()}
</body>
</html>
`;

for (const p of [...pages(), page404()]) {
  writeFileSync(join(racine, p.fichier), enveloppe(p), 'utf8');
  console.log(`écrit : ${p.fichier}`);
}
