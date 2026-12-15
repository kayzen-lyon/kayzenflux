/* Génère public/assets/site.css : la feuille de www.kayzen-lyon.com (Tailwind),
 * réduite aux classes que les pages de ce site utilisent.
 *
 * Entrée  : design/index.css (copie de kayzen-cf/src/index.css, polices locales)
 * Config  : design/tailwind.config.cjs (copie de celle de www)
 * Sortie  : public/assets/site.css (versionnée : le site se publie tel quel)
 *
 * Il faut le dépôt de www à côté (variable KAYZEN_CF, par défaut
 * D:/1x/kayzen-elevate-spark-main24042026/kayzen-cf) pour son Tailwind.
 * À relancer après toute modification des pages ou de design/.
 */
import { spawnSync } from 'node:child_process';
import { join } from 'node:path';

const site = join(import.meta.dirname, '..');
const cf = process.env.KAYZEN_CF || 'D:/1x/kayzen-elevate-spark-main24042026/kayzen-cf';
const bin = join(cf, 'node_modules', 'tailwindcss', 'lib', 'cli.js');

const res = spawnSync(
  process.execPath,
  [bin, '-c', join(site, 'design', 'tailwind.config.cjs'), '-i', join(site, 'design', 'index.css'), '-o', join(site, 'public', 'assets', 'site.css'), '--minify'],
  { stdio: 'inherit', env: { ...process.env, KAYZEN_CF: cf } },
);
process.exit(res.status ?? 1);
