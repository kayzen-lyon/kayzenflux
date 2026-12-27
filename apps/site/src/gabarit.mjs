/* Enveloppe KAYZEN (bandeau, en-tête, méga-menu, menu mobile, carte de contact,
 * pied de page, boutons flottants) : reprise de www.kayzen-lyon.com
 * (kayzen-cf, src/components/layout/*) et du portage déjà fait pour Kloud
 * (Petaoctet/site). Mêmes classes Tailwind, mêmes comportements (assets/site.js).
 * Le contenu propre au produit reste dans src/pages.mjs. */
import { ic, MARQUES } from './icones.mjs';
import { APPS, ENTREPRISE, LIENS_WWW, MENU, NAV, PROMO, WWW } from './donnees.mjs';

const esc = (s) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/"/g, '&quot;');
const COULEURS = { violet: 'text-violet', cyan: 'text-cyan', rose: 'text-rose', primary: 'text-primary' };
const externe = (href) => /^https?:/.test(href);
/** Lien du groupe qui ouvre un autre site : nouvel onglet signalé aux lecteurs d'écran. */
const ONGLET = ' target="_blank" rel="noopener"';

/* ── Bandeau : l'offre en cours de www, tant qu'elle dure ── */
export function bandeau() {
  return `<aside class="bg-navy-deep fixed inset-x-0 top-0 z-[60] h-[var(--topbanner-h)] flex items-center overflow-hidden max-[359.98px]:hidden" aria-label="Offre en cours">
  <div class="max-w-7xl mx-auto w-full px-4 sm:px-6 flex items-center justify-center gap-3 text-xs md:text-sm">
    <a data-promo="${PROMO.fin}" href="${LIENS_WWW.tarifs}" class="relative !min-h-6 after:absolute after:inset-x-0 after:-inset-y-1.5 inline-flex shrink-0 items-center gap-1.5 rounded-full bg-gold-bright px-2.5 py-0.5 font-display font-bold text-navy-deep whitespace-nowrap hover:bg-white transition-colors"><span dir="ltr">−${PROMO.pourcent}&nbsp;%</span><span class="hidden md:inline">Création de sites · ${PROMO.finAffichee}</span><span class="sr-only md:hidden">Création de sites · ${PROMO.finAffichee}</span></a>
    <span class="text-white/85 truncate"><span class="hidden sm:inline">Devis gratuit, réponse sous 24&nbsp;h — paiement en trois étapes</span><span class="sm:hidden">Devis gratuit sous 24&nbsp;h</span></span>
    <a href="${LIENS_WWW.devis}" class="relative after:absolute after:-inset-x-1.5 after:-inset-y-2.5 inline-flex items-center gap-1 font-display font-bold text-gold-bright hover:text-white transition-colors whitespace-nowrap underline underline-offset-4 decoration-gold-bright/40 hover:decoration-white">Obtenir mon devis${ic('arrow-right', 'w-3 h-3')}</a>
  </div>
</aside>`;
}

/* ── Logo : le logo de Flux ne change pas ── */
const logo = (cls = '') => `<img src="/assets/logo-mark.png" alt="" class="h-9 w-auto shrink-0 dark:hidden ${cls}" width="44" height="34" loading="eager" decoding="sync" />
      <img src="/assets/logo-mark-light.png" alt="" class="hidden h-9 w-auto shrink-0 dark:block ${cls}" width="44" height="34" loading="eager" decoding="sync" />`;

/* ── Méga-menu (bureau) ── */
function colonneMega(col) {
  const items = col.items
    .map(
      (i) =>
        `<li><a href="${i.href}" data-img="${i.img}" data-desc="${esc(i.d)}" class="block text-sm transition-colors duration-200 text-muted-foreground hover:text-foreground">${i.t}${externe(i.href) ? `<span class="sr-only"> (nouvel onglet)</span>` : ''}</a></li>`,
    )
    .join('');
  return `<div role="group" aria-label="${esc(col.titre)}" class="mb-7 break-inside-avoid last:mb-0">
          <div class="flex items-center gap-2 mb-3">${ic(col.icone, `h-4 w-4 ${COULEURS[col.couleur]}`)}<p class="text-xs font-display font-bold uppercase tracking-widest ${COULEURS[col.couleur]}">${col.titre}</p></div>
          <ul class="space-y-2">${items}</ul></div>`;
}

function megaMenu() {
  const premier = MENU[0].items[0];
  return `<div data-mega-menu hidden class="absolute left-0 top-full z-40 w-full border-b border-border bg-popover shadow-premium mega-menu-active">
    <div class="mx-auto max-w-7xl px-6 py-8">
      <div class="grid grid-cols-[minmax(0,1fr)_18rem] gap-10 xl:grid-cols-[minmax(0,1fr)_23rem]">
        <div class="columns-2 gap-x-8">${MENU.map(colonneMega).join('')}</div>
        <div class="mega-preview" data-mega-preview aria-hidden="true">
          <div class="block w-full aspect-[3/2] overflow-hidden rounded-2xl bg-muted"><img src="${premier.img}" alt="" width="1400" height="875" class="h-full w-full object-cover object-left-top" loading="lazy" decoding="async" /></div>
          <p class="mt-4 font-display text-base font-bold text-foreground" data-mp-title>${premier.t}</p>
          <p class="mt-1 text-sm leading-relaxed text-muted-foreground line-clamp-2" data-mp-desc>${premier.d}</p>
        </div>
      </div>
      <div class="mt-6 -mx-6 px-6 py-4 bg-secondary/60 border-t border-border flex flex-wrap items-center justify-between gap-4 rounded-b-xl">
        <a href="${LIENS_WWW.produits}" class="text-sm font-display font-semibold text-primary hover:underline">Voir toutes les applications KAYZEN<span class="sr-only"> (nouvel onglet)</span></a>
        <a href="/#telecharger" class="inline-flex items-center gap-2 h-11 px-6 bg-primary text-primary-foreground rounded-full text-sm font-display font-bold hover:bg-primary/90 transition-colors">${ic('download')}Télécharger gratuitement</a>
      </div>
    </div>
  </div>`;
}

/* ── Sélecteur de langue : seulement les langues dont le contenu existe ── */
function langues() {
  return `<div class="relative" data-lang>
        <button type="button" data-lang-btn aria-haspopup="menu" aria-expanded="false" aria-label="Langue : Français" class="flex h-11 w-11 items-center justify-center rounded-full text-muted-foreground transition-colors duration-150 hover:bg-muted hover:text-foreground"><img src="/flags/fr.svg" alt="" width="22" height="16" class="h-4 w-[22px] rounded-[2px] object-cover shadow-[0_0_0_1px_hsl(var(--border))]" decoding="sync" /></button>
        <div role="menu" aria-label="Choisir la langue" data-lang-menu hidden class="absolute end-0 top-full z-50 mt-2 max-h-[min(70vh,34rem)] min-w-[13rem] overflow-y-auto overscroll-contain rounded-2xl border border-border bg-popover py-2 shadow-premium">
          <a role="menuitem" href="" lang="fr" aria-current="true" data-lang-fr class="flex w-full items-center gap-3 px-4 py-2.5 text-start text-sm font-display font-semibold bg-muted/60 text-primary"><img src="/flags/fr.svg" alt="" width="22" height="16" class="h-4 w-[22px] shrink-0 rounded-[2px] object-cover shadow-[0_0_0_1px_hsl(var(--border))]" /><span class="flex-1">Français</span>${ic('check', 'h-4 w-4 shrink-0')}</a>
        </div>
      </div>`;
}

/* ── En-tête ── */
export function entete() {
  const liens = NAV.map((l) =>
    l.mega
      ? `<div class="relative" data-mega-wrap>
          <a href="${l.href}" data-mega-trigger aria-expanded="false" class="flex items-center gap-1 py-2 text-sm font-display font-semibold whitespace-nowrap transition-colors duration-150 text-foreground hover:text-primary">${l.t}${ic('chevron-down', 'h-3.5 w-3.5 transition-transform duration-200')}</a></div>`
      : `<a href="${l.href}" class="py-2 text-sm font-display font-semibold whitespace-nowrap transition-colors duration-150 border-b-2 text-foreground hover:text-primary border-transparent">${l.t}</a>`,
  ).join('');
  return `<header id="site-header" class="site-chrome fixed top-[var(--topbanner-h)] z-50 w-full translate-y-0">
  <nav class="mx-auto flex h-[var(--header-h)] max-w-7xl items-center justify-between px-4 sm:px-6" aria-label="Navigation principale">
    <a href="/" class="relative z-50 flex items-center gap-2.5" aria-label="Flux by KAYZEN, accueil">
      ${logo()}
      <span class="flex flex-col leading-none max-[359.98px]:hidden lg:hidden xl:flex"><span class="font-display text-xl sm:text-2xl font-extrabold tracking-tight text-navy">Fl<span class="text-primary">ux</span></span> <span class="mt-0.5 font-display text-[0.6875rem] font-semibold tracking-[0.2em] text-navy/80">by KAYZEN</span></span>
    </a>
    <div class="hidden items-center gap-4 lg:flex xl:gap-6">
      ${liens}
      <a href="/#telecharger" class="group flex h-11 items-center justify-center gap-1.5 rounded-full bg-primary px-5 text-sm font-display font-bold text-primary-foreground transition-colors duration-150 hover:bg-primary/90">Installer${ic('arrow-right', 'h-3.5 w-3.5 transition-transform duration-200 group-hover:translate-x-0.5')}</a>
    </div>
    <div class="relative z-50 flex items-center gap-2">
      <button type="button" data-vcard-open class="flex h-11 w-11 items-center justify-center rounded-full text-muted-foreground transition-colors duration-150 hover:bg-muted hover:text-foreground" aria-label="Carte de contact numérique" aria-haspopup="dialog">${ic('qr-code', 'h-5 w-5')}</button>
      ${langues()}
      <button type="button" data-theme-toggle class="flex h-11 w-11 items-center justify-center rounded-full text-muted-foreground transition-colors duration-150 hover:bg-muted hover:text-foreground" aria-label="Thème sombre" aria-pressed="false">${ic('moon', 'h-5 w-5 dark:hidden')}${ic('sun', 'h-5 w-5 hidden dark:block')}</button>
      <button type="button" data-menu-toggle class="flex h-11 w-11 items-center justify-center rounded-full text-foreground transition-colors duration-150 hover:bg-muted lg:hidden" aria-label="Ouvrir le menu de navigation" aria-expanded="false" aria-controls="mobile-menu-panel">${ic('menu', 'h-6 w-6')}</button>
    </div>
  </nav>
  ${megaMenu()}
</header>`;
}

/* ── Menu mobile ── */
export function menuMobile() {
  const puces = [...NAV.map((l) => ({ t: l.t === 'Flux' ? 'Fonctions' : l.t, href: l.href })), { t: 'Agence KAYZEN', href: WWW }]
    .map((l) => `<a href="${l.href}" class="rounded-full border px-4 py-2 text-sm font-display font-semibold transition-colors duration-200 border-border bg-card text-foreground hover:border-primary hover:text-primary">${l.t}</a>`)
    .join('');
  const cartes = MENU.map((col) => {
    const items = col.items
      .map(
        (i) =>
          `<li><a href="${i.href}" class="block rounded-2xl border border-transparent px-3 py-2 transition-colors duration-200 hover:border-border hover:bg-muted/50"><span class="block text-sm font-display font-semibold text-foreground">${i.t}${externe(i.href) ? `<span class="sr-only"> (nouvel onglet)</span>` : ''}</span><span class="block text-xs text-muted-foreground">${i.d}</span></a></li>`,
      )
      .join('');
    return `<div class="rounded-3xl border border-border bg-card p-4 shadow-premium">
          <div class="mb-4 h-28 overflow-hidden rounded-2xl bg-muted"><img src="${col.img}" alt="" width="1400" height="875" class="h-full w-full object-cover object-left-top" loading="lazy" decoding="async" /></div>
          <p class="mb-3 font-display text-sm font-bold uppercase tracking-[0.18em] ${COULEURS[col.couleur]}">${col.titre}</p>
          <ul class="space-y-2">${items}</ul></div>`;
  }).join('');
  return `<div id="mobile-menu-panel" hidden class="fixed inset-x-0 top-[calc(var(--topbanner-h)+var(--header-h))] bottom-0 z-[80] overflow-y-auto bg-background lg:hidden menu-panel-enter" role="dialog" aria-modal="true" aria-label="Menu">
  <div class="mx-auto max-w-5xl px-5 py-6"><div class="space-y-6">
    <div class="flex items-start gap-3">
      <div class="flex flex-1 flex-wrap gap-2">${puces}</div>
      <button type="button" data-menu-close aria-label="Fermer le menu" class="flex h-11 w-11 shrink-0 items-center justify-center rounded-full border border-border bg-card text-foreground transition-colors duration-150 hover:bg-muted">${ic('x', 'h-5 w-5')}</button>
    </div>
    <a href="/#telecharger" class="block h-14 w-full rounded-full bg-primary text-center font-display text-base font-bold leading-[3.5rem] text-primary-foreground transition-colors hover:bg-primary/90">Télécharger gratuitement</a>
    <div class="grid grid-cols-1 gap-4 sm:grid-cols-2">${cartes}</div>
  </div></div>
</div>`;
}

/* ── Carte de contact numérique ── */
export function carteContact() {
  const ligne = (icone, libelle, valeur, href, ext = false) =>
    `<li><a class="vcard-row" href="${href}"${ext ? ONGLET : ''}><span class="vcard-row-ico">${ic(icone)}</span><span class="vcard-row-txt"><span class="vcard-row-label">${libelle}</span><span class="vcard-row-value">${valeur}</span></span>${ext ? '<span class="sr-only"> (nouvel onglet)</span>' : ''}</a></li>`;
  return `<dialog class="vcard" data-vcard aria-labelledby="vcard-title">
<div class="vcard-shell">
<div class="vcard-head"><span class="vcard-monogram" aria-hidden="true">K</span><div class="vcard-id"><h2 id="vcard-title" class="vcard-title">Carte de contact, KAYZEN</h2><p class="vcard-sub">Éditeur de KAYZEN Flux</p></div><button type="button" class="vcard-close" data-vcard-close aria-label="Fermer la carte de contact">${ic('x')}</button></div>
<div class="vcard-divider"></div>
<div class="vcard-qr-frame"><img src="/assets/qr-vcard.svg" alt="QR code de la carte de contact KAYZEN, à scanner pour l'enregistrer dans votre téléphone" width="264" height="264" decoding="async" /><span class="qr-corner qr-tl" aria-hidden="true"></span><span class="qr-corner qr-tr" aria-hidden="true"></span><span class="qr-corner qr-bl" aria-hidden="true"></span><span class="qr-corner qr-br" aria-hidden="true"></span></div>
<ul class="vcard-rows">${ligne('phone', 'Téléphone', ENTREPRISE.tel, ENTREPRISE.telHref)}${ligne('mail', 'E-mail', ENTREPRISE.mail, `mailto:${ENTREPRISE.mail}`)}${ligne('map-pin', 'Adresse', '6 rue Pierre Termier, 69009 Lyon', ENTREPRISE.fiche, true)}</ul>
<a class="vcard-download" href="/kayzen-lyon.vcf" download="kayzen.vcf">${ic('download')}Enregistrer dans mes contacts</a>
</div>
</dialog>`;
}

/* ── Pied de page : en ligne, comme www ── */
const LIEN_PIED = 'flex items-center gap-1 min-h-11 sm:min-h-8 text-sm text-white/75 hover:text-white transition-colors duration-150';
const pied = (t, href, ext = false, badge = '') =>
  `<li><a href="${href}"${ext ? ONGLET : ''} class="${LIEN_PIED}"><span class="link-grow">${t}</span>${badge}${ext ? `${ic('arrow-up-right', 'w-3 h-3 text-white/50')}<span class="sr-only"> (nouvel onglet)</span>` : ''}</a></li>`;
const MIT = '<span class="rounded border border-white/30 px-1 text-xs uppercase tracking-wider" translate="no">MIT</span>';

export function piedDePage() {
  const vignettes = APPS.map(
    (a) => `<li><a href="${a.href}"${ONGLET} class="group block overflow-hidden rounded-xl border border-white/10 bg-white/[0.03] transition-colors duration-200 hover:border-gold-bright/50 focus-visible:border-gold-bright">
          <div class="aspect-[16/10] overflow-hidden bg-white/5"><img src="/assets/apps/${a.img}.webp" alt="" loading="lazy" decoding="async" width="320" height="200" class="h-full w-full object-cover object-top transition-transform duration-500 ease-apple group-hover:scale-[1.04] motion-reduce:transition-none motion-reduce:group-hover:scale-100" /></div>
          <div class="flex items-center gap-2 px-3 py-2.5">${ic(a.icone, 'w-4 h-4 shrink-0 text-gold-bright')}<span class="min-w-0 text-sm font-medium leading-tight text-white/90 group-hover:text-white">${a.nom}</span>${ic('arrow-up-right', 'ml-auto hidden sm:block w-3.5 h-3.5 shrink-0 text-white/40 transition-colors group-hover:text-white')}<span class="sr-only">(nouvel onglet)</span></div></a></li>`,
  ).join('');
  const colFlux = [
    pied('Fonctions', '/#fonctions'), pied('Extension', '/#extension'), pied('Libre et gratuit', '/#libre'), pied('Télécharger', '/#telecharger'),
    pied('Questions fréquentes', '/#faq'), pied('Guide d\'installation', '/installer-extension'),
  ].join('');
  const colKayzen = [
    pied('Agence web KAYZEN', WWW, true), pied('Applications', LIENS_WWW.produits, true), pied('Réalisations', LIENS_WWW.portfolio, true), pied('Méthode', LIENS_WWW.methode, true),
    pied('Tarifs', LIENS_WWW.tarifs, true), pied('Réserver un échange de 30 min', LIENS_WWW.rdv, true), pied('Contact', LIENS_WWW.contact, true),
  ].join('');
  const colLibre = [
    pied('Code source de KAYZEN Flux', 'https://github.com/kayzen-lyon/kayzenflux', true, MIT),
    pied('EU Web Compliance', 'https://eu-web-compliance.kayzen-lyon.com/', true, MIT),
    pied('Kreate', 'https://kreate.kayzen-lyon.com/', true, MIT),
  ].join('');
  const legal = [['Mentions légales', '/mentions-legales'], ['Confidentialité', '/confidentialite'], ['CGU', '/cgu'], ['Accessibilité', '/accessibilite']]
    .map(([t, h]) => `<li><a href="${h}" class="inline-flex min-h-11 items-center text-xs text-white/75 transition-colors hover:text-white"><span class="link-grow">${t}</span></a></li>`)
    .join('');
  return `<footer class="below-fold-section bg-navy-deep text-white">
  <div class="border-b border-white/10">
    <div class="max-w-7xl mx-auto px-6 py-5 flex flex-col gap-2 lg:flex-row lg:items-center lg:justify-between lg:gap-8">
      <p class="max-w-3xl text-sm leading-relaxed text-white/80"><strong class="font-semibold text-white">KAYZEN Flux est libre et gratuit.</strong> Ce site vous a été utile ? Votre avis Google, positif ou non, aide d'autres personnes à nous découvrir.</p>
      <div class="flex shrink-0 flex-wrap gap-x-6"><a href="https://www.kayzen-lyon.com/avis-google" target="_blank" rel="noopener noreferrer" class="inline-flex min-h-11 items-center text-sm font-semibold text-gold-bright underline underline-offset-4 hover:text-white transition-colors">Laisser un avis Google<span class="sr-only"> (nouvel onglet)</span></a><a href="https://www.kayzen-lyon.com/produits" target="_blank" rel="noopener noreferrer" class="inline-flex min-h-11 items-center text-sm font-semibold text-gold-bright underline underline-offset-4 hover:text-white transition-colors">Tous les outils KAYZEN<span class="sr-only"> (nouvel onglet)</span></a></div>
    </div>
  </div>
  <div class="border-b border-white/10">
    <div class="max-w-7xl mx-auto px-6 py-8 flex flex-col gap-6 lg:flex-row lg:items-center lg:justify-between">
      <div class="min-w-0 flex flex-col gap-2 sm:flex-row sm:flex-wrap sm:items-baseline sm:gap-x-8">
        <a href="mailto:${ENTREPRISE.mail}" class="break-words font-display font-semibold tracking-tight text-white text-lg md:text-xl hover:text-gold-bright transition-colors">${ENTREPRISE.mail}</a>
        <a href="${ENTREPRISE.telHref}" class="font-display font-semibold tracking-tight text-white/75 text-lg md:text-xl hover:text-white transition-colors">${ENTREPRISE.telIntl}</a>
      </div>
      <a href="/#telecharger" class="group inline-flex h-12 shrink-0 items-center gap-2 self-start rounded-full bg-primary px-7 font-display font-bold text-primary-foreground hover:bg-primary/90 transition-colors lg:self-auto">Télécharger KAYZEN Flux${ic('arrow-right', 'w-4 h-4 transition-transform duration-300 group-hover:translate-x-1')}</a>
    </div>
  </div>
  <div class="max-w-7xl mx-auto px-6 pt-12 pb-8" data-reveal>
    <nav aria-label="Applications développées par KAYZEN" class="rv-clip">
      <div class="flex flex-col gap-2 sm:flex-row sm:items-end sm:justify-between">
        <div>
          <p class="font-display text-xl font-bold tracking-tight text-white">Nos applications</p>
          <p class="mt-1 max-w-xl text-sm text-white/65">Des applications conçues par notre équipe, avec un accès direct aux outils disponibles.</p>
        </div>
        <a href="${LIENS_WWW.produits}"${ONGLET} class="group inline-flex min-h-11 shrink-0 items-center gap-1.5 text-sm font-semibold text-gold-bright transition-colors hover:text-white"><span class="link-grow">Toutes les applications</span>${ic('arrow-right', 'w-3.5 h-3.5 transition-transform duration-300 ease-apple group-hover:translate-x-0.5')}<span class="sr-only"> (nouvel onglet)</span></a>
      </div>
      <ul class="mt-5 grid grid-cols-2 gap-3 sm:grid-cols-4 xl:grid-cols-8">${vignettes}</ul>
    </nav>
    <div class="mt-12 grid grid-cols-1 gap-10 border-t border-white/10 pt-10 lg:grid-cols-12 lg:gap-8">
      <div class="rv-pop lg:col-span-4">
        <a href="/" class="group inline-flex items-center gap-2" aria-label="KAYZEN Flux, accueil"><img src="/assets/logo-mark-light.png" alt="" class="h-9 w-auto transition-transform duration-500 ease-apple group-hover:scale-105 group-hover:-rotate-2" width="44" height="34" loading="lazy" decoding="async" /><span class="text-lg font-display font-bold tracking-tight uppercase text-white">KAYZEN Flux</span></a>
        <p class="mt-4 max-w-sm text-sm leading-relaxed text-white/70">Application libre et gratuite pour télécharger et convertir vos vidéos et vos musiques sur votre ordinateur. Éditée par l'équipe KAYZEN, qui conçoit aussi des sites web et des logiciels sur mesure.</p>
        <div class="mt-5 flex flex-wrap items-center gap-2">
          <a href="${ENTREPRISE.linkedin}"${ONGLET} aria-label="Notre page LinkedIn (nouvel onglet)" class="flex h-11 w-11 items-center justify-center rounded-full border border-white/15 text-white/75 transition-colors duration-200 hover:bg-primary hover:border-primary hover:text-white">${MARQUES.linkedin}</a>
          <a href="${ENTREPRISE.x}"${ONGLET} aria-label="Notre compte X (Twitter) (nouvel onglet)" class="flex h-11 w-11 items-center justify-center rounded-full border border-white/15 text-white/75 transition-colors duration-200 hover:bg-primary hover:border-primary hover:text-white">${MARQUES.x}</a>
        </div>
        <ul class="mt-6 space-y-2 text-sm text-white/70">
          <li class="flex gap-3">${ic('map-pin', 'mt-0.5 w-4 h-4 shrink-0 text-gold-bright')}<span>${ENTREPRISE.adresseCourte}</span></li>
          <li class="flex gap-3">${ic('clock', 'mt-0.5 w-4 h-4 shrink-0 text-gold-bright')}<span>${ENTREPRISE.horaires}</span></li>
        </ul>
        <div class="mt-2 flex flex-wrap items-center gap-x-5"><a href="${ENTREPRISE.fiche}"${ONGLET} class="inline-flex min-h-11 items-center gap-1 text-sm text-gold-bright transition-colors hover:text-white"><span class="link-grow">Voir notre fiche Google</span>${ic('arrow-up-right', 'w-3.5 h-3.5')}<span class="sr-only"> (nouvel onglet)</span></a></div>
      </div>
      <div class="grid grid-cols-2 gap-8 sm:grid-cols-3 lg:col-span-8">
        <nav aria-label="KAYZEN Flux" class="rv-pop"><p class="font-display text-sm font-semibold text-white mb-2">KAYZEN Flux</p><ul>${colFlux}</ul></nav>
        <nav aria-label="KAYZEN" class="rv-pop"><p class="font-display text-sm font-semibold text-white mb-2">KAYZEN</p><ul>${colKayzen}</ul></nav>
        <nav aria-label="Logiciels libres" class="rv-pop"><p class="font-display text-sm font-semibold text-white mb-2">Logiciels libres</p><ul>${colLibre}</ul></nav>
      </div>
    </div>
    <div class="mt-4 flex flex-col gap-2 border-t border-white/10 pt-4 md:flex-row md:items-center md:justify-between">
      <p class="text-xs text-white/75">© <span data-year>2026</span> ${ENTREPRISE.nomLegal}</p>
      <ul class="flex flex-wrap items-center gap-x-5">${legal}</ul>
    </div>
  </div>
  <div aria-hidden="true" class="overflow-hidden select-none pointer-events-none">
    <p class="-mb-[3vw] text-center font-display font-extrabold leading-[0.8] tracking-tighter text-[14vw] text-white/[0.06] after:content-['KAYZEN']"></p>
  </div>
</footer>`;
}

/* ── Boutons flottants : accessibilité, retour en haut, appel à l'action ── */
export function flottants() {
  const option = (cle, icone, libelle, extra = '') =>
    `<button type="button" data-a11y="${cle}" aria-pressed="false" class="a11y-opt w-full min-h-11 flex items-center gap-3 p-3 rounded-xl border border-border hover:bg-muted text-sm font-semibold transition-colors aria-pressed:border-primary aria-pressed:bg-primary/10 aria-pressed:text-primary">${ic(icone, 'h-4 w-4 shrink-0')}${libelle}${extra}</button>`;
  return `<aside aria-label="Outils de confort et raccourcis">
<div class="fixed bottom-[calc(4.25rem+env(safe-area-inset-bottom,0px))] left-[max(0.5rem,env(safe-area-inset-left))] z-50 md:bottom-[calc(8rem+env(safe-area-inset-bottom,0px))] md:left-[max(1.5rem,env(safe-area-inset-left))]" data-a11y>
  <button type="button" data-a11y-btn class="w-11 h-11 rounded-full bg-accent text-accent-foreground shadow-e2 flex items-center justify-center hover:bg-accent/90 transition-colors" aria-label="Accessibilité" aria-expanded="false" aria-controls="a11y-panel">${ic('accessibility', 'h-5 w-5')}</button>
  <div id="a11y-panel" hidden role="group" aria-label="Accessibilité" class="absolute bottom-14 left-0 w-64 bg-card border border-border rounded-2xl shadow-e4 p-5 space-y-4 css-scale-in">
    <p class="font-display font-bold text-sm">Accessibilité</p>
    <div class="space-y-2">
      <p class="text-xs text-muted-foreground font-display font-semibold uppercase tracking-[0.14em]" id="a11y-size-label">Taille du texte</p>
      <div class="flex items-center gap-2" role="group" aria-labelledby="a11y-size-label">
        <button type="button" data-a11y="dec" class="w-11 h-11 rounded-xl border border-border flex items-center justify-center hover:bg-muted disabled:opacity-40 disabled:cursor-not-allowed transition-colors" aria-label="Réduire le texte">${ic('minus')}</button>
        <div class="flex-1 text-center text-sm font-semibold" aria-live="polite" data-a11y-size>Normal</div>
        <button type="button" data-a11y="inc" class="w-11 h-11 rounded-xl border border-border flex items-center justify-center hover:bg-muted disabled:opacity-40 disabled:cursor-not-allowed transition-colors" aria-label="Agrandir le texte">${ic('plus')}</button>
      </div>
    </div>
    ${option('highContrast', 'contrast', 'Contraste élevé')}
    ${option('dyslexicFont', 'type', 'Police lisible')}
    <button type="button" data-a11y="oled" aria-pressed="false" class="a11y-opt w-full min-h-11 flex items-center gap-3 p-3 rounded-xl border border-border text-sm font-semibold transition-colors disabled:opacity-50 disabled:cursor-not-allowed enabled:hover:bg-muted aria-pressed:border-foreground aria-pressed:bg-muted">${ic('moon-star', 'h-4 w-4 shrink-0')}<span class="text-left">Noir intégral (OLED)<span data-oled-hint class="block text-xs font-normal text-muted-foreground">Disponible en thème sombre</span></span></button>
    <button type="button" data-a11y="reset" class="w-full min-h-11 text-xs text-muted-foreground hover:text-foreground text-center transition-colors underline underline-offset-2">Réinitialiser</button>
  </div>
</div>
<button type="button" data-to-top inert class="fixed bottom-[calc(4.5rem+env(safe-area-inset-bottom,0px))] right-[max(1rem,env(safe-area-inset-right))] md:bottom-[calc(5rem+env(safe-area-inset-bottom,0px))] md:right-[max(1.5rem,env(safe-area-inset-right))] z-30 w-11 h-11 rounded-full bg-card text-muted-foreground shadow-e2 flex items-center justify-center transition-[opacity,transform,color] duration-200 hover:text-foreground opacity-0 translate-y-2 pointer-events-none" aria-label="Retour en haut de la page">
  <svg class="absolute inset-0 h-full w-full -rotate-90" viewBox="0 0 44 44" aria-hidden="true" focusable="false"><circle cx="22" cy="22" r="20" fill="none" stroke="currentColor" stroke-opacity="0.15" stroke-width="2.5"/><circle data-ring cx="22" cy="22" r="20" fill="none" stroke="hsl(var(--gold-bright))" stroke-width="2.5" stroke-linecap="round" stroke-dasharray="125.66" stroke-dashoffset="125.66"/></svg>
  ${ic('chevron-up', 'h-5 w-5 relative')}
</button>
<div data-sticky-cta class="fixed z-40 left-1/2 -translate-x-1/2 w-max max-w-[calc(100vw-8.5rem)] md:max-w-[calc(100vw-2rem)] text-center bottom-[max(1rem,env(safe-area-inset-bottom))] md:bottom-[max(1.5rem,env(safe-area-inset-bottom))] transition-[transform,opacity] duration-500 ease-apple opacity-0 translate-y-4 pointer-events-none" inert>
  <a href="/#telecharger" class="inline-flex items-center gap-2 px-5 py-3 md:px-6 md:py-3.5 rounded-full bg-primary text-primary-foreground font-display font-bold text-sm shadow-premium hover:shadow-glow transition-shadow">${ic('download')}Télécharger gratuitement${ic('arrow-right')}</a>
</div>
</aside>`;
}
