import { describe, expect, it } from 'vitest';
import { readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';

// Garde-fous du gabarit KAYZEN repris de www.kayzen-lyon.com (src/gabarit.mjs) et du contenu de l'accueil.
const pub = join(import.meta.dirname, '..', 'public');
const read = (f) => readFileSync(join(pub, f), 'utf8');
const pages = readdirSync(pub).filter((f) => f.endsWith('.html') && f !== '404.html'); // la 404 n'a ni canonical ni hreflang (noindex)
const css = read('assets/site.css');
const js = read('assets/site.js');

describe('enveloppe commune : bandeau, en-tête, menu, pied de page', () => {
  it.each(pages)('%s : bandeau de www, en-tête intelligent, méga-menu, langue, thème, carte de contact', (page) => {
    const h = read(page);
    expect(h).toContain('https://www.kayzen-lyon.com/rendez-vous');
    expect(h).toMatch(/id="site-header" class="site-chrome/);
    expect(h).toMatch(/data-mega-menu/);
    expect(h).toMatch(/data-lang-menu/);
    expect(h).toMatch(/data-theme-toggle/);
    expect(h).toMatch(/<dialog class="vcard" data-vcard/);
    expect(h).toMatch(/data-to-top/);
    expect(h).toMatch(/data-a11y-btn/);
    expect(h).toMatch(/scroll-progress-bar/);
  });

  it.each(pages)('%s : pied de page en ligne, six applications, barre légale, sans zone Lyon', (page) => {
    const h = read(page);
    const pied = h.slice(h.indexOf('<footer'), h.indexOf('</footer>'));
    for (const app of ['JURIS LIMEN', 'KAYZEN CRM', 'KAYZEN Inbox', 'Kleaner', 'KAYZ', 'Kayzen Kloud']) expect(pied).toContain(app);
    expect(pied).toMatch(/© <span data-year>2026<\/span> KAYZEN EI/);
    expect(pied).toMatch(/href="\/mentions-legales"/);
    expect(pied).toMatch(/href="\/cgu"/);
    expect(pied).not.toMatch(/zone d.intervention|zones? desservies|Lyon et sa région/i);
    expect(pied).not.toMatch(/SIRET|Tarek/);
  });

  it('le logo de Flux ne change pas', () => {
    for (const p of pages) expect(read(p)).toContain('/assets/logo-mark.png');
  });

  it('thème clair par défaut, jamais celui du système', () => {
    const init = read('assets/theme-init.js');
    expect(init).toMatch(/var theme = 'light'/);
    expect(init).not.toMatch(/prefers-color-scheme/);
    expect(js).not.toMatch(/prefers-color-scheme/);
  });

  it('les polices sont locales et le thème sombre existe', () => {
    expect(css).not.toMatch(/url\(["']?https?:/);
    expect(css).toMatch(/\.dark/);
    expect(css).toMatch(/Outfit/);
  });
});

describe('langues : seulement celles dont le contenu existe', () => {
  it.each(pages)('%s : sélecteur limité au français, hreflang réciproques', (page) => {
    const h = read(page);
    const menu = h.slice(h.indexOf('data-lang-menu'), h.indexOf('</div>', h.indexOf('data-lang-menu')));
    expect(menu.match(/role="menuitem"/g)).toHaveLength(1);
    const alt = h.match(/<link rel="alternate" hreflang="[^"]+" href="[^"]+" \/>/g) ?? [];
    expect(alt.map((a) => a.match(/hreflang="([^"]+)"/)[1]).sort()).toEqual(['fr', 'x-default']);
    const canon = h.match(/<link rel="canonical" href="([^"]+)"/)[1];
    for (const a of alt) expect(a).toContain(`href="${canon}"`);
  });
});

describe('accueil : contenu du produit et avertissements de droits', () => {
  const html = read('index.html');
  it('un seul H1, le champ de lien en premier, puis l’installation', () => {
    expect(html.match(/<h1\b/g)).toHaveLength(1);
    const hero = html.slice(html.indexOf('id="hero-title"'), html.indexOf('<ul class="rv-pop mt-8'));
    expect(hero.match(/bg-primary /g)).toHaveLength(1);
    expect(hero).toMatch(/<form[^>]*data-lien[^>]*>\s*<label for="lien"/);
    expect(hero).toContain('href="/#telecharger"');
  });
  it('le champ de lien n’envoie rien au site : il ouvre l’application', () => {
    expect(html).not.toMatch(/<form[^>]*(action|method)=/);
    const bloc = js.slice(js.indexOf('[data-lien]'));
    expect(bloc).toContain('kayzenflux://add?url=${encodeURIComponent(url)}');
    expect(bloc).not.toMatch(/fetch|XMLHttpRequest|sendBeacon|store\.set|localStorage/);
  });
  it('garde l’avertissement sur les droits et les DRM', () => {
    expect(html).toMatch(/Est-ce légal \?/);
    expect(html).toMatch(/mesures techniques \(DRM\)/);
    expect(html).toMatch(/conditions d'utilisation de certaines plateformes/);
  });
  it('ne promet rien d’illégal', () => {
    expect(html).not.toMatch(/contourn|sans limite de droits|télécharger n'importe|toutes les plateformes/i);
  });
  it('« Lyon » n’apparaît pas hors adresse légale', () => {
    // Adresse (pied de page, données structurées) et identifiant X exclus : ce sont des coordonnées, pas du positionnement.
    const texte = html.replace(/69009 Lyon|"Lyon"|Lyon 9e|KayzenLyon/g, '');
    expect(texte).not.toMatch(/Lyon/);
  });
  it('FAQPage reprend toutes les questions de la FAQ affichée', () => {
    const ld = JSON.parse(html.match(/<script type="application\/ld\+json">(.*?)<\/script>/s)[1]);
    const faq = ld['@graph'].find((n) => n['@type'] === 'FAQPage');
    const visibles = [...html.matchAll(/<summary[^>]*>([^<]+)</g)].map((m) => m[1]);
    expect(faq.mainEntity.map((q) => q.name)).toEqual(visibles);
  });
  it('title ≤ 60, description ≤ 155 caractères sur toutes les pages', () => {
    for (const p of pages) {
      const h = read(p);
      expect(h.match(/<title>([^<]*)<\/title>/)[1].length, p).toBeLessThanOrEqual(60);
      expect(h.match(/<meta name="description" content="([^"]*)"/)[1].length, p).toBeLessThanOrEqual(155);
    }
  });
});

describe('page 404', () => {
  it('est noindex, a un seul main et un viewport zoomable', () => {
    const h = readFileSync(join(pub, '404.html'), 'utf8');
    expect(h).toContain('noindex');
    expect(h.match(/<main[ >]/g)).toHaveLength(1);
    expect(h).not.toMatch(/maximum-scale|user-scalable/);
  });
});
