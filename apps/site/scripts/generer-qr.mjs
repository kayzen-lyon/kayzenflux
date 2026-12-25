/* Génère la carte de contact KAYZEN (vCard 3.0, sans nom de personne) et son QR code SVG statique.
 * Sorties : public/kayzen-lyon.vcf et public/assets/qr-vcard.svg.
 * Le QR est calculé localement (aucun service en ligne, CSP img-src 'self').
 * Utilise le module « qrcode » du dépôt de www (variable KAYZEN_CF). */
import { writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { join } from 'node:path';

const cf = process.env.KAYZEN_CF || 'D:/1x/kayzen-elevate-spark-main24042026/kayzen-cf';
const QR = createRequire(join(cf, 'package.json'))('qrcode');
const public_ = join(import.meta.dirname, '..', 'public');

const VCARD = [
  'BEGIN:VCARD', 'VERSION:3.0', 'N:KAYZEN;;;;', 'FN:KAYZEN', 'ORG:KAYZEN',
  'TITLE:Création de sites internet et de logiciels',
  'TEL;TYPE=WORK,VOICE:+33487776861', 'EMAIL;TYPE=WORK:contact@kayzen-lyon.fr',
  'URL:https://www.kayzen-lyon.com', 'ADR;TYPE=WORK:;;6 rue Pierre Termier;Lyon;;69009;France', 'END:VCARD',
].join('\r\n') + '\r\n';

const qr = QR.create(VCARD, { errorCorrectionLevel: 'M' });
const n = qr.modules.size, border = 2, taille = n + border * 2;
let d = '';
for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) if (qr.modules.get(x, y)) d += `M${x + border},${y + border}h1v1h-1z`;
const svg = `<svg width="292" height="292" version="1.1" viewBox="0 0 ${taille} ${taille}" xmlns="http://www.w3.org/2000/svg"><rect fill="white" x="0" y="0" width="100%" height="100%"/><path d="${d}" fill="#000000"/></svg>`;
writeFileSync(join(public_, 'kayzen-lyon.vcf'), VCARD, 'utf8');
writeFileSync(join(public_, 'assets', 'qr-vcard.svg'), svg, 'utf8');
console.log(`QR ${n}×${n} modules, ${VCARD.length} octets`);
