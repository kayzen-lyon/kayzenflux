/* Pages du site KAYZEN Flux : méta, contenu et données structurées.
 * L'enveloppe (bandeau, en-tête, pied de page…) vient de gabarit.mjs ;
 * scripts/generer-pages.mjs assemble le tout dans public/. */
import { ic } from './icones.mjs';
import { DATE_MAJ, DATE_MAJ_ISO, ENTREPRISE, GITHUB, HEBERGEUR, LIENS_WWW, REGISTRAR, SITE, VERSION, VERSION_ANDROID, VERSION_MAC_LINUX, VERSION_WINDOWS, WWW } from './donnees.mjs';

const esc = (s) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/"/g, '&quot;');
const texte = (html) => html.replace(/<[^>]+>/g, '').replace(/&amp;/g, '&').replace(/&nbsp;/g, ' ').replace(/\s+/g, ' ').trim();

/* ── Boutons : mêmes classes que le héros de www ── */
const BTN = 'group inline-flex h-12 items-center justify-center gap-2 rounded-full px-7 font-display text-sm font-bold transition-colors';
export const btnPrincipal = (href, libelle, attrs = '') =>
  `<a href="${href}" class="${BTN} bg-primary text-primary-foreground hover:bg-primary/90 aria-disabled:pointer-events-none aria-disabled:opacity-60"${attrs}>${libelle}${ic('arrow-right', 'h-4 w-4 transition-transform duration-200 group-hover:translate-x-0.5')}</a>`;
export const btnSecondaire = (href, libelle, sombre = false) =>
  `<a href="${href}" class="${BTN} border ${sombre ? 'border-white/35 text-white hover:border-white hover:bg-white/10' : 'border-border-strong hover:border-primary hover:text-primary'}">${libelle}</a>`;
const PILULE = 'rv-pop inline-block py-1 px-3 rounded-full border border-primary/50 text-xs font-display font-bold uppercase tracking-widest text-primary mb-4';
const H2 = 'rv-clip text-3xl md:text-5xl font-display font-bold tracking-tight text-balance max-w-2xl';
const LEAD = 'rv-clip text-lg text-muted-foreground mt-4 max-w-2xl';

/* ── Tête de page ── */
function tete({ titre, description, chemin, ogImage = '/assets/capture-convertisseur.webp', jsonld = [], precharge = '' }) {
  const url = `${SITE}${chemin}`;
  const ld = jsonld.map((j) => `<script type="application/ld+json">${JSON.stringify(j)}</script>`).join('\n');
  return `<!doctype html>
<html lang="fr">
<head>
<meta charset="utf-8" />
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover" />
<title>${esc(titre)}</title>
<meta name="description" content="${esc(description)}" />
<link rel="canonical" href="${url}" />
<link rel="alternate" hreflang="fr" href="${url}" />
<link rel="alternate" hreflang="x-default" href="${url}" />
<meta name="robots" content="index,follow,max-image-preview:large,max-snippet:-1" />
<meta name="theme-color" content="#ffffff" />
<script src="/assets/theme-init.js"></script>
<link rel="preload" href="/assets/outfit.woff2" as="font" type="font/woff2" crossorigin />
<link rel="preload" href="/assets/jakarta.woff2" as="font" type="font/woff2" crossorigin />
<link rel="stylesheet" href="/assets/site.css" />
<link rel="icon" href="/favicon.png" type="image/png" />
<link rel="apple-touch-icon" href="/apple-touch-icon.png" />
<meta name="application-name" content="KAYZEN Flux" />
<meta name="author" content="KAYZEN" />
<meta property="og:type" content="website" />
<meta property="og:site_name" content="KAYZEN Flux" />
<meta property="og:locale" content="fr_FR" />
<meta property="og:url" content="${url}" />
<meta property="og:title" content="${esc(titre)}" />
<meta property="og:description" content="${esc(description)}" />
<meta property="og:image" content="${SITE}${ogImage}" />
<meta name="twitter:card" content="summary_large_image" />
<meta name="twitter:site" content="@KayzenLyon" />
${precharge}${ld}
<script src="/assets/config.js" defer></script>
<script src="/assets/site.js" defer></script>
</head>`;
}

/* ── Données structurées ── */
const EDITEUR = {
  '@type': 'Organization',
  '@id': `${WWW}/#org`,
  name: 'KAYZEN',
  url: WWW,
  email: ENTREPRISE.mail,
  telephone: ENTREPRISE.telIntl,
  address: { '@type': 'PostalAddress', streetAddress: '6 rue Pierre Termier', postalCode: '69009', addressLocality: 'Lyon', addressCountry: 'FR' },
  sameAs: [ENTREPRISE.linkedin, ENTREPRISE.x],
};

/* ── FAQ : une seule source pour le texte affiché et pour FAQPage ── */
const FAQ = [
  {
    q: 'Est-ce légal ?',
    a: 'KAYZEN Flux est un outil : vous êtes responsable de l\'usage que vous en faites. Utilisez-le pour des contenus que vous avez le droit de copier (vos propres vidéos, contenus sous licence libre comme Creative Commons, copie privée lorsqu\'elle s\'applique). Les contenus protégés par des mesures techniques (DRM) ne sont jamais pris en charge. Le téléchargement peut aussi être contraire aux conditions d\'utilisation de certaines plateformes : lisez-les avant d\'utiliser l\'outil.',
  },
  {
    q: 'Sur quels appareils fonctionne KAYZEN Flux ?',
    a: 'Sur Windows 10 et 11 (64 bits), macOS 12 ou plus récent (Apple Silicon et Intel), Linux x86_64 (AppImage ou paquet .deb) et Android (fichier APK). L\'extension fonctionne dans les navigateurs Chromium 111 ou plus récents (Chrome, Edge, Brave) et dans Firefox 128 ou plus récent.',
  },
  {
    q: 'J\'ai la version 1.0 sous Windows : comment passer à la 2.0 ?',
    a: 'Si vous avez accepté les mises à jour automatiques, l\'application vous la propose d\'elle-même. Sinon, téléchargez l\'installeur 2.0 et lancez-le : il remplace l\'ancienne version. Votre bibliothèque, vos réglages et vos abonnements sont repris, et une copie des anciens fichiers est conservée.',
  },
  {
    q: 'L\'application est-elle la même sur Windows, macOS et Linux ?',
    a: 'Oui, les trois ont la version 2.0, avec les mêmes fonctions. Seule différence : sur Mac et avec le paquet .deb de Linux, l\'application vous prévient d\'une nouvelle version et vous la téléchargez ici. Sur Android, l\'application reste en version 1.0, avec le téléchargement, la conversion et la bibliothèque.',
  },
  {
    q: 'Faut-il installer une application pour télécharger ?',
    a: 'Oui, une seule fois. Le champ de cette page passe votre lien à KAYZEN Flux, qui télécharge le fichier sur votre ordinateur. Un site qui télécharge à votre place doit faire passer la vidéo par ses propres serveurs, et vit souvent de la publicité. Ici, rien ne transite par KAYZEN : ni la vidéo, ni l\'adresse que vous collez.',
  },
  {
    q: 'Comment enregistrer une vidéo en MP3 ?',
    a: 'Collez son adresse en haut de cette page et cliquez sur « Télécharger ». KAYZEN Flux s\'ouvre et affiche la vidéo : choisissez « Audio », puis MP3, et lancez le téléchargement. Le fichier arrive dans votre dossier avec son titre et sa pochette.',
  },
  {
    q: 'Quels sites sont compatibles ?',
    a: 'Plus de 1 000 sites sont reconnus par yt-dlp, le moteur libre utilisé par KAYZEN Flux : YouTube, Vimeo, Dailymotion, SoundCloud, Twitch, TikTok, Facebook et bien d\'autres. Sous Windows, vous pouvez aussi coller l\'adresse d\'une page web ordinaire : l\'application liste les vidéos et les sons publics qu\'elle y trouve. Un site peut changer du jour au lendemain ou refuser les programmes de téléchargement : aucune compatibilité n\'est garantie.',
  },
  {
    q: 'Le FLAC donne-t-il une meilleure qualité ?',
    a: 'Non. FLAC est un conteneur sans perte : il conserve exactement la qualité de la source, sans en ajouter. Il est utile pour les logiciels de montage ou de mixage. Pour l\'écoute, MP3, M4A ou Opus suffisent.',
  },
  {
    q: 'C\'est vraiment gratuit ? Où est le piège ?',
    a: 'Il n\'y en a pas : KAYZEN Flux est un logiciel libre sous licence MIT, sans version payante, sans publicité et sans collecte de données. Le code source est public sur <a href="https://github.com/kayzen-lyon/kayzenflux" class="text-primary underline underline-offset-2">GitHub</a>, chacun peut le vérifier.',
  },
  {
    q: 'L\'extension collecte-t-elle mes données ?',
    a: 'Non, elle ne transmet rien à KAYZEN. Pour sauter les segments sponsorisés, elle interroge la base communautaire SponsorBlock avec seulement 4 caractères d\'un hachage de l\'identifiant de la vidéo, ce qui ne permet pas de savoir ce que vous regardez.',
  },
  {
    q: 'Pourquoi Windows affiche-t-il un avertissement à l\'installation ?',
    a: 'L\'installeur Windows n\'est pas encore signé numériquement, et Windows SmartScreen peut afficher « Windows a protégé votre ordinateur ». Cliquez sur « Informations complémentaires », vérifiez le nom du fichier, puis sur « Exécuter quand même ». Les étapes détaillées sont dans le <a href="/installer-extension" class="text-primary underline underline-offset-2">guide d\'installation</a>.',
  },
];

const faqHtml = FAQ.map(
  (f) => `<details class="group rounded-2xl border border-border bg-card px-5 py-4 transition-colors open:border-border-strong"><summary class="flex min-h-11 cursor-pointer select-none items-center justify-between gap-4 font-display text-base font-semibold text-foreground">${f.q}${ic('chevron-down', 'h-4 w-4 shrink-0 text-muted-foreground transition-transform duration-200 group-open:rotate-180')}</summary><p class="mt-3 text-muted-foreground leading-relaxed">${f.a}</p></details>`,
).join('\n        ');

/* ── Champ de lien : le navigateur passe l'adresse à l'application installée (kayzenflux://), rien n'est envoyé au site ── */
const champLien = `<form id="ouvrir-flux" class="rv-pop max-w-xl" data-lien novalidate>
        <label for="lien" class="block font-display text-sm font-bold text-foreground">Adresse de la vidéo, du son ou de la playlist</label>
        <div class="mt-2 flex flex-col gap-3 sm:flex-row">
          <input id="lien" name="lien" type="url" inputmode="url" autocomplete="off" autocapitalize="none" spellcheck="false" placeholder="https://…" aria-describedby="lien-aide lien-erreur" class="h-14 w-full min-w-0 flex-1 rounded-xl border border-border-strong bg-card px-4 text-base text-foreground placeholder:text-muted-foreground focus:border-primary focus:outline-none focus:ring-2 focus:ring-primary/40" />
          <button type="submit" class="inline-flex h-14 shrink-0 items-center justify-center gap-2 rounded-full bg-primary px-7 font-display text-base font-bold text-primary-foreground transition-colors hover:bg-primary/90">${ic('download', 'h-5 w-5')}Télécharger</button>
        </div>
        <p id="lien-erreur" role="alert" class="mt-2 text-sm font-semibold text-destructive empty:hidden" data-lien-erreur></p>
        <p id="lien-aide" class="mt-2 text-sm text-muted-foreground">Votre navigateur ouvre l'application avec ce lien. Il n'est envoyé à aucun serveur KAYZEN.</p>
        <div role="status" data-lien-etat><div class="mt-4 rounded-2xl border border-border bg-muted/40 p-4 text-sm text-foreground" hidden data-lien-suite><p class="font-display text-base font-bold" data-lien-titre></p><p class="mt-1 text-muted-foreground" data-lien-texte></p><a href="/#telecharger" class="mt-2 inline-flex min-h-11 items-center gap-1.5 font-semibold text-primary underline underline-offset-2">Installer KAYZEN Flux</a></div></div>
        <noscript><p class="mt-2 text-sm text-foreground">JavaScript est désactivé : collez votre lien directement dans l'application.</p></noscript>
      </form>`;

/* ── Accueil ── */
const PUCES = ['Windows, macOS, Linux et Android', 'Extension Chrome, Edge et Firefox', 'Code source public', 'Sans compte, sans publicité'];
const puces = PUCES.map(
  (p) => `<li class="inline-flex items-center gap-1.5 rounded-full border border-border bg-card px-3.5 py-1.5 text-sm text-foreground">${ic('check', 'h-4 w-4 text-primary')}${p}</li>`,
).join('');

const CHIFFRES = [
  ['0 €', 'pour tous, sans version payante'],
  ['0', 'donnée envoyée à KAYZEN par l\'application'],
  ['5', 'formats : MP3, M4A, Opus, FLAC et MP4'],
  ['4', 'systèmes : Windows, macOS, Linux et Android'],
];
const chiffres = CHIFFRES.map(
  ([n, l]) => `<div class="rv-pop flex flex-col"><dt class="text-sm text-white/80">${l}</dt><dd class="order-first font-display text-4xl font-extrabold tracking-tight text-gold-bright md:text-5xl">${n}</dd></div>`,
).join('');

const ETAPES = [
  ['Collez le lien', 'En haut de cette page, dans l\'application, ou avec le bouton de l\'extension. L\'adresse d\'une vidéo, d\'un son ou d\'une playlist.'],
  ['Choisissez le format', 'MP3, M4A, Opus ou FLAC pour le son, MP4 jusqu\'en 4K pour la vidéo, selon ce que propose la source.'],
  ['Récupérez le fichier', 'Votre ordinateur télécharge et convertit. Le fichier arrive dans votre dossier, avec titre, artiste et pochette.'],
];

/* Sites reconnus par yt-dlp, cités à titre d'information. */
const SITES = ['YouTube', 'Vimeo', 'Dailymotion', 'SoundCloud', 'Twitch', 'TikTok', 'Facebook', 'X', 'Bandcamp', 'Rumble', 'Odysee', 'PeerTube'];
const sites = SITES.map((s) => `<li class="rounded-full border border-border bg-card px-4 py-2 font-display text-sm font-semibold text-foreground">${s}</li>`).join('');
const LIMITES = [
  'Les contenus protégés par DRM, comme les films des services de streaming.',
  'Les contenus payants ou réservés aux abonnés d\'un site.',
  'Les sites qui refusent les programmes de téléchargement.',
];
const etapes = ETAPES.map(
  ([t, d], i) => `<li class="rv-pop rounded-2xl border border-border bg-card p-6 shadow-e1"><span class="flex h-9 w-9 items-center justify-center rounded-full bg-primary/10 font-display text-sm font-bold text-primary" aria-hidden="true">${i + 1}</span><p class="mt-4 font-display text-lg font-bold text-foreground">${t}</p><p class="mt-2 text-muted-foreground">${d}</p></li>`,
).join('');

const IMG_CONVERTIR = 'Accueil de KAYZEN Flux sous Windows : un lien analysé, la vidéo trouvée avec son image et sa durée, et le choix entre 720p, 1080p et 4K';
const IMG_BIBLIO = 'Bibliothèque de KAYZEN Flux sous Windows : courts-métrages enregistrés affichés avec leur image, filtres vidéo, audio et favoris, et lecteur en bas de l\'écran';
const IMG_ABOS = 'Écran Abonnements de KAYZEN Flux sous Windows : les nouvelles vidéos d\'une chaîne suivie, chacune avec son bouton Télécharger';
const IMG_TELE = 'Écran Téléchargements de KAYZEN Flux sous Windows : un téléchargement en cours avec sa progression, un bouton pause, et la liste des fichiers terminés';

/* Nouveautés de la 2.0 : Windows, macOS et Linux (pas Android). */
const NOUVEAUTES = [
  ['Pause et reprise', 'Un téléchargement interrompu repart au même endroit, même après un redémarrage.'],
  ['Un extrait seulement', 'Indiquez un début et une fin : seul ce passage est récupéré.'],
  ['Vos propres fichiers', 'Déposez une vidéo ou une musique pour la convertir en MP4, MKV, MP3, M4A, Opus, FLAC ou WAV.'],
  ['Prêt pour le montage', 'Un MP4 H.264 à cadence constante, le format qu\'attendent les logiciels de montage.'],
  ['Étiquettes et pochettes', 'Corrigez titre, artiste, album et image d\'un ou de plusieurs fichiers audio, sans toucher au son.'],
  ['Directs', 'Enregistrez un direct et gardez ce qui est déjà reçu quand vous l\'arrêtez.'],
  ['Débit maîtrisé', 'Limitez la vitesse, tout le temps ou à certaines heures.'],
  ['Une page entière', 'Collez l\'adresse d\'une page web : l\'application liste les vidéos et les sons publics qu\'elle y trouve.'],
];
const nouveautes = NOUVEAUTES.map(
  ([t, d]) => `<div class="rv-pop rounded-2xl border border-border bg-card p-5"><dt class="font-display text-base font-bold text-foreground">${t}</dt><dd class="mt-1 text-sm text-muted-foreground">${d}</dd></div>`,
).join('');

const carte = (id, image, alt, genre, titre, corps, liste = '') =>
  `<article id="${id}" class="spot-card rv-pop group flex scroll-mt-[calc(var(--topbanner-h)+var(--header-h)+16px)] flex-col overflow-hidden rounded-2xl border border-border bg-card shadow-e1 transition-shadow duration-300 hover:shadow-e3">
        <div class="aspect-[16/10] overflow-hidden bg-muted"><img src="/assets/${image}.webp" alt="${esc(alt)}" width="1400" height="875" loading="lazy" decoding="async" class="h-full w-full object-cover object-left-top" /></div>
        <div class="flex flex-1 flex-col p-6"><p class="text-xs font-display font-bold uppercase tracking-widest text-primary">${genre}</p><h3 class="mt-2 font-display text-xl font-bold tracking-tight text-foreground">${titre}</h3><p class="mt-2 text-muted-foreground">${corps}</p>${liste}</div>
      </article>`;
const coches = (items) =>
  `<ul class="mt-4 space-y-2 text-sm text-foreground">${items.map((i) => `<li class="flex gap-2">${ic('check', 'mt-0.5 h-4 w-4 shrink-0 text-primary')}<span>${i}</span></li>`).join('')}</ul>`;

const AVANTAGES = [
  ['', 'Aucune publicité', 'Ni bannière, ni pop-up, ni redirection. Le logiciel est libre et gratuit, il n\'a rien à vous vendre.'],
  ['', 'Rien ne sort de chez vous', 'Téléchargement et conversion se font sur votre ordinateur. Votre historique est un fichier local. Pas de compte, pas de cookie de suivi.'],
  ['', 'Segments sponsorisés coupés', 'Activez SponsorBlock à l\'export : les passages sponsorisés signalés par la communauté sont retirés du fichier.'],
  ['transcription', 'Transcription et résumé locaux', 'Un texte horodaté créé à partir des sous-titres, ou par reconnaissance vocale sur votre ordinateur (Whisper) quand il n\'y en a pas. Résumé local avec Ollama, s\'il est installé.'],
];
const avantages = AVANTAGES.map(
  ([id, t, d]) => `<li${id ? ` id="${id}"` : ''} class="rv-pop scroll-mt-[calc(var(--topbanner-h)+var(--header-h)+16px)] rounded-2xl border border-border bg-card p-6"><h3 class="font-display text-lg font-bold text-foreground">${t}</h3><p class="mt-2 text-sm text-muted-foreground leading-relaxed">${d}</p></li>`,
).join('');

const POINTS_EXT = [
  ['Lecture sans pub', 'Les publicités sont bloquées pendant la lecture.'],
  ['SponsorBlock', 'Les segments sponsorisés sont sautés automatiquement.'],
  ['Envoi direct', 'Le bouton « Envoyer vers KAYZEN Flux » ouvre l\'application avec le lien déjà rempli.'],
];
const pointsExt = POINTS_EXT.map(
  ([t, d]) => `<li class="rv-pop flex gap-3">${ic('check', 'mt-1 h-5 w-5 shrink-0 text-gold-bright')}<span><strong class="block font-display text-base font-bold text-white">${t}</strong><span class="text-white/75">${d}</span></span></li>`,
).join('');

const COMPARATIF = [
  ['Publicités, pop-ups', 'Fréquents', 'Aucune'],
  ['Où le fichier est traité', 'Sur leurs serveurs', 'Sur votre ordinateur'],
  ['Prix', 'Souvent gratuits, avec publicité', 'Gratuit et libre (licence MIT)'],
  ['File d\'attente', 'Selon l\'affluence', 'Aucune'],
  ['Playlists', 'Souvent limitées', 'Jusqu\'à 5 000 éléments'],
  ['Bibliothèque et lecteur hors ligne', 'Non', 'Oui'],
  ['Abonnements automatiques', 'Non', 'Oui'],
  ['Transcription texte', 'Outil externe', 'Intégrée, sur votre ordinateur'],
];
const comparatif = COMPARATIF.map(
  ([c, a, b]) => `<tr class="border-t border-border"><th scope="row" class="py-3 pr-4 text-start font-semibold text-foreground">${c}</th><td class="px-4 py-3 text-muted-foreground">${a}</td><td class="px-4 py-3 font-semibold text-foreground">${b}</td></tr>`,
).join('');

const LIBRE = [
  ['Licence MIT', 'Utilisez, étudiez, modifiez et redistribuez le logiciel librement.'],
  ['Code source public', 'Sur <a href="https://github.com/kayzen-lyon/kayzenflux" class="text-primary underline underline-offset-2">github.com/kayzen-lyon/kayzenflux</a> : chacun peut vérifier ce que fait l\'application.'],
  ['Sans publicité', 'Ni bannière, ni pop-up, ni redirection.'],
  ['Sans télémétrie', 'L\'application n\'envoie rien à KAYZEN. Aucun cookie sur ce site.'],
  ['Sans compte', 'Installez et utilisez, rien à créer ni à activer.'],
];
const libre = LIBRE.map(
  ([t, d]) => `<div class="rv-pop rounded-2xl border border-border bg-card p-5"><dt class="font-display text-base font-bold text-foreground">${t}</dt><dd class="mt-1 text-sm text-muted-foreground">${d}</dd></div>`,
).join('');

const lienTel = (cle, libelle, primaire = true) =>
  `<a data-link="downloads.${cle}" href="#" class="inline-flex h-11 items-center justify-center gap-2 rounded-full px-5 font-display text-sm font-bold transition-colors ${primaire ? 'bg-primary text-primary-foreground hover:bg-primary/90' : 'border border-border-strong text-foreground hover:border-primary hover:text-primary'} aria-disabled:pointer-events-none aria-disabled:border-dashed aria-disabled:bg-transparent aria-disabled:text-muted-foreground aria-disabled:opacity-80">${libelle}</a>`;
const ligneTel = (titre, req, info, fichiers, boutons) =>
  `<li class="rv-pop grid gap-4 rounded-2xl border border-border bg-card p-6 md:grid-cols-[14rem_minmax(0,1fr)_auto] md:items-center">
          <div><h3 class="font-display text-lg font-bold text-foreground">${titre}</h3><p class="text-sm text-muted-foreground">${req}</p></div>
          <p class="text-sm text-muted-foreground">${info}<span class="mt-1 block break-all font-mono text-xs text-foreground/70">${fichiers}</span></p>
          <div class="flex flex-wrap gap-2">${boutons}</div>
        </li>`;
const telechargements = [
  ligneTel('Windows', 'Windows 10 et 11, 64 bits', `Version ${VERSION_WINDOWS}, 151 Mo. S'installe aussi par-dessus la version 1.0, en gardant vos données. <a href="${GITHUB.versions}" class="text-primary underline underline-offset-2">Nouveautés et empreinte du fichier</a>.`, `kayzen-flux-${VERSION_WINDOWS}-win-x64.exe`, lienTel('windows', 'Télécharger (.exe)')),
  ligneTel('macOS', 'macOS 12 ou plus récent', `Version ${VERSION_MAC_LINUX}. Image disque pour Apple Silicon (M1 et suivants) ou Intel. Application non signée : voir la note ci-dessous pour le premier lancement.`, `kayzen-flux-${VERSION_MAC_LINUX}-mac-arm64.dmg, kayzen-flux-${VERSION_MAC_LINUX}-mac-x64.dmg`, lienTel('macArm', 'Apple Silicon') + lienTel('macIntel', 'Intel', false)),
  ligneTel('Linux', 'x86_64', `Version ${VERSION_MAC_LINUX}. AppImage pour les distributions récentes, paquet .deb pour Debian 12, Ubuntu 22.04 ou plus récents.`, `kayzen-flux-${VERSION_MAC_LINUX}-linux-x86_64.AppImage, kayzen-flux-${VERSION_MAC_LINUX}-linux-amd64.deb`, lienTel('linuxAppImage', 'AppImage') + lienTel('linuxDeb', '.deb', false)),
  ligneTel('Android', 'Android 8 ou plus récent, ARM 64 bits', `Version ${VERSION_ANDROID}, 52 Mo. Installation hors Play Store, voir la note ci-dessous.`, `kayzen-flux-${VERSION_ANDROID}-android.apk`, lienTel('android', 'Télécharger (.apk)')),
  ligneTel('Extension Chrome, Edge, Brave', 'Navigateurs Chromium 111 ou plus récents', 'Installation manuelle en mode développeur, en attendant la publication sur les boutiques.', 'kayzen-flux-extension-chromium-1.0.0.zip', lienTel('chromium', 'Télécharger (.zip)')),
  ligneTel('Extension Firefox', 'Firefox 128 ou plus récent', 'Chargement manuel via about:debugging, en attendant la publication sur la boutique.', 'kayzen-flux-extension-firefox-1.0.0.zip', lienTel('firefox', 'Télécharger (.zip)')),
].join('\n        ');

const AIDE = [
  ['Avertissement Windows', 'L\'installeur n\'est pas encore signé : Windows SmartScreen peut afficher « Windows a protégé votre ordinateur ». Cliquez sur « Informations complémentaires », puis « Exécuter quand même ».'],
  ['Premier lancement sur Mac', 'L\'application n\'est pas encore signée auprès d\'Apple : macOS la bloque la première fois. Ouvrez Réglages Système, puis « Confidentialité et sécurité », descendez et cliquez sur « Ouvrir quand même ».'],
  ['APK Android', 'L\'application n\'est pas sur le Play Store. Android vous demandera d\'autoriser l\'installation d\'applications depuis votre navigateur ; vous pourrez retirer cette autorisation ensuite.'],
  ['Extension', 'Les étapes pour Chrome, Edge et Firefox sont détaillées dans le <a href="/installer-extension" class="text-primary underline underline-offset-2">guide d\'installation de l\'extension</a>.'],
];
const aide = AIDE.map(([t, d]) => `<div class="rv-pop rounded-2xl border border-border bg-card p-5"><p class="font-display text-sm font-bold text-foreground">${t}</p><p class="mt-1 text-sm text-muted-foreground">${d}</p></div>`).join('');

function accueil() {
  const titre = 'KAYZEN Flux : télécharger et convertir vidéos et musiques';
  const description = 'Application libre et gratuite pour télécharger et convertir vos vidéos et musiques en MP3, M4A, Opus, FLAC ou MP4 sur votre ordinateur, sans pub ni compte.';
  const jsonld = [
    {
      '@context': 'https://schema.org',
      '@graph': [
        {
          '@type': 'SoftwareApplication',
          '@id': `${SITE}/#app`,
          name: 'KAYZEN Flux',
          url: `${SITE}/`,
          description,
          operatingSystem: 'Windows 10, Windows 11, macOS 12, Linux, Android',
          applicationCategory: 'MultimediaApplication',
          softwareVersion: VERSION_WINDOWS,
          dateModified: DATE_MAJ_ISO,
          inLanguage: 'fr',
          offers: { '@type': 'Offer', price: '0', priceCurrency: 'EUR' },
          license: 'https://opensource.org/licenses/MIT',
          isAccessibleForFree: true,
          codeRepository: 'https://github.com/kayzen-lyon/kayzenflux',
          image: `${SITE}/assets/capture-convertisseur.webp`,
          publisher: EDITEUR,
        },
        {
          '@type': 'FAQPage',
          mainEntity: FAQ.map((f) => ({ '@type': 'Question', name: f.q, acceptedAnswer: { '@type': 'Answer', text: texte(f.a) } })),
        },
      ],
    },
  ];
  const precharge = '<link rel="stylesheet" href="/assets/onde.css" />\n<script src="/assets/onde.js" defer></script>\n';
  const formats = ['MP3', 'M4A', 'Opus', 'FLAC', 'MP4'].map((f, i) => `<label><input type="radio" name="onde" value="${f.toLowerCase()}"${i ? '' : ' checked'} />${f}</label>`).join('');
  const main = `<main id="main-content" tabindex="-1" class="min-h-svh pt-[calc(var(--topbanner-h)+var(--header-h))] focus:outline-none">
<section class="relative overflow-hidden" aria-labelledby="hero-title">
  <div class="max-w-7xl mx-auto px-6 pt-12 pb-14 md:pt-16 md:pb-20 grid gap-12 lg:grid-cols-[minmax(0,0.95fr)_minmax(0,1.1fr)] lg:items-center" data-reveal>
    <div>
      <div class="mb-6"><span class="${PILULE}">Gratuit · Libre · Sans compte</span><h1 id="hero-title" class="rv-clip text-4xl md:text-5xl font-display font-bold tracking-tight text-balance max-w-2xl">Téléchargez une vidéo ou un son <span class="text-primary">à partir d'un lien</span></h1><p class="rv-clip text-lg text-muted-foreground mt-4 max-w-xl">Collez l'adresse : KAYZEN Flux récupère le fichier et le convertit en MP3, M4A, Opus, FLAC ou MP4, sur votre ordinateur. Sans publicité et sans compte.</p></div>
      ${champLien}
      <p class="rv-pop mt-5 text-sm text-foreground">Première visite ? <a href="/#telecharger" class="font-semibold text-primary underline underline-offset-2">Installez KAYZEN Flux gratuitement</a>, une seule fois.</p>
      <ul class="rv-pop mt-8 flex flex-wrap gap-2">${puces}</ul>
      <p class="rv-pop mt-4 max-w-xl text-sm text-muted-foreground">À utiliser pour les contenus que vous avez le droit de copier : voir <a href="/#faq" class="text-primary underline underline-offset-2">la question sur la légalité</a>.</p>
    </div>
    <noscript><img src="/assets/capture-convertisseur.webp" alt="${esc(IMG_CONVERTIR)}" width="1400" height="875" class="block w-full bg-card" /></noscript>
    <div class="onde" data-onde>
      <div class="onde-tetes"><span>Ce qui arrive</span><span>Ce qui sort : <strong data-onde-nom>MP3</strong></span></div>
      <canvas aria-hidden="true"></canvas>
      <div class="onde-axe" aria-hidden="true"><span>Graves</span><span>Aigus</span></div>
      <fieldset><legend>Format de sortie</legend>${formats}</fieldset>
      <div class="onde-pied"><p aria-live="polite"><span data-onde-texte>Lu presque partout. Le son est simplifié par blocs et les aigus les plus fins disparaissent.</span><small>Illustration animée : aucun son n’est joué.</small></p><button type="button" class="onde-pause" data-onde-pause>Mettre en pause</button></div>
    </div>
  </div>
</section>
<section aria-label="KAYZEN Flux en chiffres" class="bg-navy-deep text-white" data-reveal>
  <dl class="max-w-7xl mx-auto px-6 py-10 grid grid-cols-2 gap-8 md:grid-cols-4">${chiffres}</dl>
</section>
<section id="principe" class="section-y scroll-mt-[calc(var(--topbanner-h)+var(--header-h)+16px)]" aria-labelledby="principe-title" data-reveal>
  <div class="max-w-7xl mx-auto px-6">
    <div class="mb-12"><span class="${PILULE}">Comment ça marche</span><h2 id="principe-title" class="${H2}">Trois étapes, et le fichier est chez vous</h2><p class="${LEAD}">Les convertisseurs en ligne font passer vos fichiers par leurs serveurs et vivent souvent de la publicité. KAYZEN Flux est une application : tout le travail se fait chez vous.</p></div>
    <ol class="grid gap-5 md:grid-cols-3">${etapes}</ol>
    <p class="rv-pop mt-6 rounded-2xl border border-border bg-muted/40 p-5 text-sm text-muted-foreground"><strong class="text-foreground">Serveurs KAYZEN.</strong> Aucun média n'y transite, n'y est stocké ni mis en cache. Ce site transmet seulement votre lien à l'application, dans votre navigateur.</p>
  </div>
</section>
<section id="sites" class="section-y surface-sunken scroll-mt-[calc(var(--topbanner-h)+var(--header-h)+16px)]" aria-labelledby="sites-title" data-reveal>
  <div class="max-w-7xl mx-auto px-6 grid gap-10 lg:grid-cols-[minmax(0,1.2fr)_minmax(0,0.8fr)]">
    <div>
      <span class="${PILULE}">Sites compatibles</span>
      <h2 id="sites-title" class="${H2}">Plus de 1 000 sites reconnus</h2>
      <p class="${LEAD}">KAYZEN Flux s'appuie sur yt-dlp, un moteur libre mis à jour en continu. Sous Windows, collez aussi l'adresse d'une page web ordinaire : l'application liste les vidéos et les sons publics qu'elle y trouve.</p>
      <ul class="rv-pop mt-8 flex flex-wrap gap-2">${sites}</ul>
      <p class="mt-4 text-sm text-muted-foreground"><a href="https://github.com/yt-dlp/yt-dlp/blob/master/supportedsites.md" class="text-primary underline underline-offset-2">Voir la liste complète de yt-dlp</a> (en anglais). Noms cités à titre d'information : KAYZEN n'a aucun lien avec ces sites.</p>
    </div>
    <div class="rv-pop self-start rounded-2xl border border-border bg-card p-6">
      <h3 class="font-display text-lg font-bold text-foreground">Ce que KAYZEN Flux ne télécharge pas</h3>
      <ul class="mt-4 space-y-3 text-muted-foreground">${LIMITES.map((l) => `<li class="flex gap-3">${ic('x', 'mt-1 h-4 w-4 shrink-0 text-muted-foreground')}<span>${l}</span></li>`).join('')}</ul>
      <p class="mt-4 text-sm text-muted-foreground">Un site peut changer du jour au lendemain. Si un lien ne passe plus, mettez à jour le moteur dans les paramètres de l'application.</p>
    </div>
  </div>
</section>
<section id="telecharger" class="section-y scroll-mt-[calc(var(--topbanner-h)+var(--header-h)+16px)]" aria-labelledby="telecharger-title" data-reveal>
  <div class="max-w-7xl mx-auto px-6">
    <div class="mb-10"><span class="${PILULE}">Télécharger</span><h2 id="telecharger-title" class="${H2}">Installer KAYZEN Flux</h2><p class="${LEAD}">Windows : version ${VERSION_WINDOWS}. macOS et Linux : version ${VERSION_MAC_LINUX}. Android : version ${VERSION_ANDROID}. Extension : version ${VERSION}. Page vérifiée le ${DATE_MAJ}. Tous les fichiers se téléchargent depuis ce site. Le téléchargement et la conversion de vos médias se font ensuite dans l'application.</p></div>
    <ul class="space-y-4">
        ${telechargements}
    </ul>
    <div class="mt-6 grid gap-4 sm:grid-cols-2">${aide}</div>
  </div>
</section>
<section id="fonctions" class="section-y surface-sunken scroll-mt-[calc(var(--topbanner-h)+var(--header-h)+16px)]" aria-labelledby="fonctions-title" data-reveal>
  <div class="max-w-7xl mx-auto px-6">
    <div class="mb-12"><span class="${PILULE}">Fonctions</span><h2 id="fonctions-title" class="${H2}">Le geste simple d'un convertisseur, sans ses défauts</h2><p class="${LEAD}">Toutes les fonctions sont gratuites, pour tout le monde. Une seule règle : vos médias ne quittent pas votre appareil.</p></div>
    <div class="grid gap-5 md:grid-cols-3">
      ${carte('convertir', 'capture-convertisseur', IMG_CONVERTIR, '01 · Convertir', 'Des formats propres', 'MP3, M4A, Opus, FLAC et MP4 jusqu\'en 4K, et WAV sur ordinateur. Titre, artiste, pochette et chapitres intégrés, volume normalisé si vous le souhaitez.')}
      ${carte('bibliotheque', 'capture-bibliotheque', IMG_BIBLIO, '02 · Bibliothèque', 'Tout ce que vous avez récupéré, au même endroit', 'La bibliothèque est stockée sur cet ordinateur uniquement et se lit hors connexion.', coches(['Recherche, favoris, filtres audio ou vidéo', 'Lecteur intégré avec vitesse de lecture et mini-fenêtre', 'Export de l\'historique en un clic, suppression quand vous voulez']))}
      ${carte('abonnements', 'capture-abonnements', IMG_ABOS, '03 · Abonnements', 'Playlists et abonnements', 'Playlists jusqu\'à 5 000 éléments. Suivez une chaîne ou un podcast : les nouveautés arrivent toutes seules dans votre dossier, tant que l\'application est ouverte.')}
    </div>
    <ul class="mt-5 grid gap-5 sm:grid-cols-2 lg:grid-cols-4">${avantages}</ul>
  </div>
</section>
<section id="windows" class="section-y scroll-mt-[calc(var(--topbanner-h)+var(--header-h)+16px)]" aria-labelledby="windows-title" data-reveal>
  <div class="max-w-7xl mx-auto px-6 grid gap-10 lg:grid-cols-[minmax(0,0.8fr)_minmax(0,1.2fr)]">
    <div>
      <span class="${PILULE}">Version ${VERSION_WINDOWS} · Windows, macOS, Linux</span>
      <h2 id="windows-title" class="${H2}">L'application pour ordinateur, entièrement réécrite</h2>
      <p class="${LEAD}">Une interface refaite et de nouvelles fonctions, les mêmes sous Windows, macOS et Linux. Vos données de la version 1.0 sont reprises.</p>
      <div class="rv-pop mt-8 flex flex-col sm:flex-row gap-3">${btnPrincipal('/#telecharger', 'Télécharger pour Windows')}</div>
      <img src="/assets/capture-telechargements.webp" alt="${esc(IMG_TELE)}" width="1400" height="875" loading="lazy" decoding="async" class="rv-pop mt-8 w-full rounded-2xl border border-border" />
    </div>
    <dl class="grid gap-4 sm:grid-cols-2">${nouveautes}</dl>
  </div>
</section>
<section id="extension" class="section-y bg-navy-deep text-white scroll-mt-[calc(var(--topbanner-h)+var(--header-h)+16px)]" aria-labelledby="extension-title" data-reveal>
  <div class="max-w-7xl mx-auto px-6 grid gap-12 lg:grid-cols-[minmax(0,1fr)_minmax(0,22rem)] lg:items-center">
    <div>
      <span class="rv-pop inline-block py-1 px-3 rounded-full border border-gold-bright/60 text-xs font-display font-bold uppercase tracking-widest text-gold-bright mb-4">Extension navigateur</span>
      <h2 id="extension-title" class="rv-clip text-3xl md:text-5xl font-display font-bold tracking-tight text-balance max-w-2xl text-white">Regardez sans publicité, envoyez en un clic</h2>
      <p class="rv-clip mt-4 max-w-xl text-lg text-white/80">L'extension KAYZEN Flux accompagne l'application dans votre navigateur.</p>
      <ul class="mt-8 space-y-5">${pointsExt}</ul>
      <p class="rv-pop mt-6 text-sm text-white/75">L'extension ne télécharge rien elle-même et ne transmet aucune donnée à KAYZEN.</p>
      <div class="rv-pop mt-8 flex flex-col sm:flex-row gap-3">${btnPrincipal('/#telecharger', 'Télécharger l\'extension')}${btnSecondaire('/installer-extension', 'Guide d\'installation', true)}</div>
    </div>
    <figure class="rv-pop mx-auto w-full max-w-[16rem] lg:max-w-none">
      <img src="/assets/capture-extension.webp" alt="Fenêtre de l'extension KAYZEN Flux : réglages du blocage des publicités et de SponsorBlock" width="340" height="717" loading="lazy" decoding="async" class="mx-auto w-full rounded-2xl border border-white/15" />
    </figure>
  </div>
</section>
<section id="comparatif" class="section-y scroll-mt-[calc(var(--topbanner-h)+var(--header-h)+16px)]" aria-labelledby="comparatif-title" data-reveal>
  <div class="max-w-7xl mx-auto px-6">
    <div class="mb-10"><h2 id="comparatif-title" class="${H2}">Ce qui change par rapport aux convertisseurs en ligne</h2></div>
    <div class="overflow-x-auto rounded-2xl border border-border" role="region" aria-label="Tableau comparatif, défilement horizontal possible" tabindex="0">
      <table class="w-full min-w-[34rem] border-collapse text-sm md:text-base">
        <thead><tr class="bg-muted/50"><th scope="col" class="px-4 py-3 text-start"><span class="sr-only">Critère</span></th><th scope="col" class="px-4 py-3 text-start font-display font-semibold text-muted-foreground">Convertisseurs en ligne habituels</th><th scope="col" class="px-4 py-3 text-start font-display font-bold text-primary">KAYZEN Flux</th></tr></thead>
        <tbody class="px-4">${comparatif}</tbody>
      </table>
    </div>
  </div>
</section>
<section id="libre" class="section-y surface-sunken scroll-mt-[calc(var(--topbanner-h)+var(--header-h)+16px)]" aria-labelledby="libre-title" data-reveal>
  <div class="max-w-7xl mx-auto px-6 grid gap-10 lg:grid-cols-[minmax(0,0.8fr)_minmax(0,1.2fr)]">
    <div>
      <span class="${PILULE}">Logiciel libre</span>
      <h2 id="libre-title" class="${H2}">Libre et gratuit</h2>
      <p class="${LEAD}">KAYZEN Flux est un logiciel libre. Toutes les fonctions sont gratuites pour tout le monde, sans version payante.</p>
      <div class="rv-pop mt-8 flex flex-col sm:flex-row gap-3">${btnPrincipal('https://github.com/kayzen-lyon/kayzenflux', 'Voir le code sur GitHub')}${btnSecondaire('/#telecharger', 'Télécharger')}</div>
    </div>
    <dl class="grid gap-4 sm:grid-cols-2">${libre}</dl>
  </div>
</section>
<section id="faq" class="section-y scroll-mt-[calc(var(--topbanner-h)+var(--header-h)+16px)]" aria-labelledby="faq-title" data-reveal>
  <div class="max-w-4xl mx-auto px-6">
    <h2 id="faq-title" class="${H2}">Questions fréquentes</h2>
    <div class="rv-pop mt-8 space-y-3">
        ${faqHtml}
    </div>
  </div>
</section>
<section id="kayzen" class="section-y" aria-labelledby="kayzen-title" data-reveal>
  <div class="max-w-7xl mx-auto px-6">
    <div class="rv-pop rounded-3xl bg-navy-deep p-8 text-white md:p-12">
      <span class="inline-block py-1 px-3 rounded-full border border-gold-bright/60 text-xs font-display font-bold uppercase tracking-widest text-gold-bright mb-4">Édité par KAYZEN</span>
      <h2 id="kayzen-title" class="text-3xl md:text-4xl font-display font-bold tracking-tight text-balance max-w-3xl text-white">Un logiciel ou un site sur mesure ? Parlons de votre projet.</h2>
      <p class="mt-4 max-w-2xl text-lg text-white/80">KAYZEN Flux est conçu et maintenu par KAYZEN. L'équipe crée aussi des sites web, des applications et des logiciels sur mesure pour les entreprises, partout en France et en Europe, avec un seul interlocuteur.</p>
      <p class="mt-3 text-white/80">KAYZEN Flux vous est utile ? <a href="${ENTREPRISE.avis}" class="font-semibold text-white underline underline-offset-2">Laissez un avis sur Google</a>, c'est la meilleure façon de soutenir le projet.</p>
      <div class="mt-8 flex flex-col sm:flex-row gap-3">${btnPrincipal(LIENS_WWW.rdv, 'Réserver un échange de 30 min')}${btnSecondaire(LIENS_WWW.devis, 'Obtenir mon devis', true)}</div>
    </div>
  </div>
</section>
</main>`;
  return { chemin: '/', fichier: 'index.html', titre, description, tete: tete({ titre, description, chemin: '/', jsonld, precharge }), main };
}

/* ── Pages de texte (guide d'installation, pages légales) ── */
const PROSE = 'prose prose-lg max-w-none prose-headings:font-display prose-headings:tracking-tight prose-h2:mt-10 prose-h2:text-2xl prose-a:text-primary prose-a:underline-offset-2 prose-code:rounded prose-code:bg-muted prose-code:px-1.5 prose-code:py-0.5 prose-code:text-[0.9em] prose-code:font-normal prose-code:before:content-none prose-code:after:content-none';
function pageTexte({ fichier, chemin, titre, description, h1, intro, corps, commentaire = '' }) {
  const main = `<main id="main-content" tabindex="-1" class="min-h-svh pt-[calc(var(--topbanner-h)+var(--header-h))] focus:outline-none">
<article class="max-w-3xl mx-auto px-6 py-12 md:py-16">
  ${commentaire}<h1 class="text-4xl md:text-5xl font-display font-bold tracking-tight text-balance">${h1}</h1>
  <p class="mt-3 text-sm text-muted-foreground">${intro}</p>
  <div class="${PROSE} mt-8">
${corps}
  </div>
</article>
</main>`;
  return { chemin, fichier, titre, description, tete: tete({ titre, description, chemin }), main };
}
const dl = (lignes) =>
  `<dl class="not-prose grid gap-x-6 gap-y-3 sm:grid-cols-[13rem_minmax(0,1fr)] text-base">${lignes.map(([t, d]) => `<dt class="font-semibold text-foreground">${t}</dt><dd class="text-muted-foreground">${d}</dd>`).join('')}</dl>`;
const MODELE = '<!-- MODÈLE À FAIRE VALIDER PAR UN AVOCAT AVANT PUBLICATION (voir docs/MISE-EN-PRODUCTION.md). -->\n  ';

function installerExtension() {
  const lien = (cle, t) => `<p><a data-link="downloads.${cle}" href="#">${t}</a></p>`;
  const corps = `<p>L'extension n'est pas encore publiée sur les boutiques des navigateurs. En attendant, elle s'installe à la main à partir du fichier .zip. Elle bloque les publicités pendant la lecture, saute les segments sponsorisés et ouvre KAYZEN Flux avec le lien de la page. Elle ne télécharge rien elle-même.</p>

<h2 id="chrome">Chrome, Edge ou Brave</h2>
${lien('chromium', 'Télécharger l\'extension pour Chrome, Edge et Brave (.zip)')}
<ol>
<li>Décompressez le fichier <code>kayzen-flux-extension-chromium-1.0.0.zip</code> dans un dossier que vous garderez (par exemple Documents). Ne supprimez pas ce dossier après l'installation : le navigateur en a besoin.</li>
<li>Ouvrez la page des extensions : tapez <code>chrome://extensions</code> dans la barre d'adresse (<code>edge://extensions</code> dans Edge, <code>brave://extensions</code> dans Brave).</li>
<li>Activez le <strong>Mode développeur</strong> (interrupteur en haut à droite dans Chrome, dans la colonne de gauche dans Edge).</li>
<li>Cliquez sur <strong>Charger l'extension non empaquetée</strong> et choisissez le dossier décompressé, celui qui contient le fichier <code>manifest.json</code>.</li>
<li>Épinglez l'extension depuis l'icône en forme de pièce de puzzle pour l'avoir sous la main.</li>
</ol>
<p>Au démarrage, le navigateur peut signaler qu'une extension en mode développeur est active : c'est normal pour une installation manuelle.</p>

<h2 id="firefox">Firefox</h2>
${lien('firefox', 'Télécharger l\'extension pour Firefox (.zip)')}
<ol>
<li>Tapez <code>about:debugging#/runtime/this-firefox</code> dans la barre d'adresse.</li>
<li>Cliquez sur <strong>Charger un module complémentaire temporaire…</strong>.</li>
<li>Sélectionnez directement le fichier <code>kayzen-flux-extension-firefox-1.0.0.zip</code> (inutile de le décompresser).</li>
</ol>
<p><strong>Limite de Firefox :</strong> un module chargé de cette façon est retiré à la fermeture du navigateur. Il faut refaire ces étapes à chaque redémarrage, jusqu'à la publication de l'extension sur la boutique de modules Firefox.</p>

<h2 id="android">Application Android (APK)</h2>
${lien('android', 'Télécharger l\'APK Android')}
<p>KAYZEN Flux pour Android n'est pas distribué sur le Play Store. Pour l'installer :</p>
<ol>
<li>Téléchargez le fichier <code>kayzen-flux-${VERSION_ANDROID}-android.apk</code> depuis votre téléphone, puis ouvrez-le.</li>
<li>Android indique que votre navigateur n'est pas autorisé à installer des applications : touchez <strong>Paramètres</strong>, activez <strong>Autoriser cette source</strong>, puis revenez en arrière.</li>
<li>Touchez <strong>Installer</strong>. Vous pouvez ensuite retirer l'autorisation donnée au navigateur.</li>
</ol>
<p><strong>Vous aviez la version 1.0.0 ?</strong> Elle s'arrêtait dès l'ouverture. Désinstallez-la d'abord : la version ${VERSION_ANDROID} est signée avec une autre clé et ne peut pas la remplacer directement.</p>
<p>Les intitulés exacts varient selon la marque du téléphone et la version d'Android.</p>

<h2 id="smartscreen">Avertissement Windows SmartScreen</h2>
<p>L'installeur Windows n'est pas encore signé numériquement. Au lancement, Windows peut afficher « Windows a protégé votre ordinateur ».</p>
<ol>
<li>Cliquez sur <strong>Informations complémentaires</strong>.</li>
<li>Vérifiez que l'éditeur et le nom du fichier correspondent à <code>kayzen-flux-${VERSION_WINDOWS}-win-x64.exe</code>, téléchargé depuis flux.kayzen-lyon.com.</li>
<li>Cliquez sur <strong>Exécuter quand même</strong>.</li>
</ol>

<p>Une difficulté ? Écrivez à <a href="mailto:${ENTREPRISE.mail}">${ENTREPRISE.mail}</a>.</p>`;
  return pageTexte({
    fichier: 'installer-extension.html',
    chemin: '/installer-extension',
    titre: 'Installer l\'extension KAYZEN Flux et l\'application',
    description: 'Installer à la main l\'extension KAYZEN Flux dans Chrome, Edge ou Firefox, l\'APK Android, et passer l\'avertissement Windows SmartScreen.',
    h1: 'Installer l\'extension et l\'application',
    intro: `Extension en version ${VERSION}, APK en version ${VERSION_ANDROID}, Windows en version ${VERSION_WINDOWS}, page vérifiée le ${DATE_MAJ} : extension, APK Android et installeur Windows.`,
    corps,
  });
}

function mentionsLegales() {
  const corps = `<h2>Éditeur</h2>
${dl([
  ['Éditeur', `M. BELHADJ, entrepreneur individuel, nom commercial ${ENTREPRISE.nom}`],
  ['Siège', ENTREPRISE.siege],
  ['SIREN', ENTREPRISE.siren],
  ['SIRET', ENTREPRISE.siret],
  ['Code APE', '62.01Z — Programmation informatique'],
  ['TVA', ENTREPRISE.tva],
  ['Téléphone', `<a href="${ENTREPRISE.telHref}">${ENTREPRISE.telIntl}</a>`],
  ['E-mail', `<a href="mailto:${ENTREPRISE.mail}">${ENTREPRISE.mail}</a>`],
  ['Directeur de la publication', 'M. BELHADJ'],
])}
<h2>Hébergement</h2>
${dl([
  ['Site', `${HEBERGEUR.nom}, ${HEBERGEUR.adresse} — <a href="${HEBERGEUR.url}">cloudflare.com</a>`],
  ['Installeur Windows', `Fichier conservé chez ${GITHUB.nom}, ${GITHUB.adresse} — <a href="${GITHUB.url}">github.com</a>, et relayé par le site`],
  ['Autres installeurs', `Fichiers conservés chez ${REGISTRAR.nom}, ${REGISTRAR.adresse} (téléphone : <a href="${REGISTRAR.telHref}">${REGISTRAR.tel}</a>) et relayés par le site, à l'adresse telechargements.kayzen-lyon.com`],
  ['Nom de domaine', `${REGISTRAR.nom}, ${REGISTRAR.adresse} — téléphone : <a href="${REGISTRAR.telHref}">${REGISTRAR.tel}</a>`],
])}
<h2>Données personnelles</h2>
<p>Le traitement des données personnelles est décrit dans la <a href="/confidentialite">politique de confidentialité</a>. Le site ne dépose aucun cookie. Il mesure ses visites sans enregistrer votre adresse IP ; vous pouvez <a href="/confidentialite#statistiques">refuser cette mesure</a>.</p>
<h2>Propriété intellectuelle</h2>
<p>Le code source de l'application KAYZEN Flux est distribué sous licence MIT (<a href="https://github.com/kayzen-lyon/kayzenflux">github.com/kayzen-lyon/kayzenflux</a>) : vous pouvez le réutiliser dans les conditions de cette licence. Le nom et le logo KAYZEN Flux, ainsi que les textes et visuels du site, restent la propriété de l'éditeur. L'application s'appuie sur des logiciels libres (notamment yt-dlp, FFmpeg, Deno, Flutter et mpv) distribués sous leurs propres licences, listées dans l'application (menu Aide &gt; Licences des composants).</p>
<p>Les noms de plateformes ou de services éventuellement cités appartiennent à leurs propriétaires respectifs. KAYZEN Flux n'est affilié à aucune de ces plateformes, ni approuvé par elles.</p>
<h2>Crédits</h2>
<p>Les images de films visibles dans les captures d'écran viennent de courts-métrages de la Blender Foundation : <cite>Big Buck Bunny</cite>, (c) copyright Blender Foundation | <a href="https://www.bigbuckbunny.org">www.bigbuckbunny.org</a>, <cite>Spring</cite>, <cite>Caminandes 3: Llamigos</cite>, <cite>Glass Half</cite>, <cite>The Daily Dweebs</cite> et <cite>HERO</cite>, publiés sur <a href="https://video.blender.org">video.blender.org</a> sous licence <a href="https://creativecommons.org/licenses/by/4.0/deed.fr">Creative Commons Attribution</a>. Images redimensionnées et intégrées aux captures d'écran.</p>
<h2>Signalement</h2>
<p>Pour signaler un contenu ou un usage illicite lié au site ou à l'application : <a href="mailto:${ENTREPRISE.mail}?subject=Signalement">${ENTREPRISE.mail}</a>. Le site n'héberge aucun contenu audio ou vidéo de tiers, hormis les images sous licence libre citées dans les crédits.</p>`;
  return pageTexte({
    fichier: 'mentions-legales.html',
    chemin: '/mentions-legales',
    titre: 'Mentions légales de KAYZEN Flux',
    description: 'Éditeur, hébergeur, licence et crédits du site KAYZEN Flux : identité de KAYZEN EI, SIRET, hébergement du site et des installeurs.',
    h1: 'Mentions légales',
    intro: `Dernière mise à jour : ${DATE_MAJ}`,
    corps,
    commentaire: MODELE,
  });
}

function accessibilite() {
  const corps = `<h2>État de conformité</h2>
<p>KAYZEN Flux n’a pas encore fait l’objet d’un audit complet selon le RGAA 4.1.2. Aucun taux de conformité ne peut donc être annoncé à ce jour.</p>
<h2>Contrôles</h2>
<p>La page d’accueil est contrôlée automatiquement avec Konforme, l’outil d’audit de KAYZEN. Un contrôle automatique ne couvre qu’une partie des critères : il ne remplace pas un audit humain.</p>
<h2>Signaler un obstacle</h2>
<p>Un contenu ou une fonction vous est inaccessible ? Écrivez-nous en indiquant la page et la difficulté rencontrée. Nous vous répondrons et chercherons une solution ou un autre moyen d’accès. Adresse électronique : <a href="mailto:${ENTREPRISE.mail}">${ENTREPRISE.mail}</a>.</p>
<h2>Voies de recours</h2>
<p>Si notre réponse ne vous convient pas, vous pouvez saisir le Défenseur des droits, en ligne ou par courrier : Défenseur des droits, Libre réponse 71120, 75342 Paris CEDEX 07. <a href="https://formulaire.defenseurdesdroits.fr/">Formulaire en ligne du Défenseur des droits</a>.</p>`;
  return pageTexte({
    fichier: 'accessibilite.html',
    chemin: '/accessibilite',
    titre: 'Déclaration d’accessibilité de KAYZEN Flux',
    description: 'Accessibilité de KAYZEN Flux : état actuel, contrôles réalisés, contact pour signaler un obstacle et voies de recours.',
    h1: 'Déclaration d’accessibilité',
    intro: 'KAYZEN souhaite que KAYZEN Flux soit utilisable par toutes les personnes, y compris celles qui naviguent au clavier, avec un lecteur d’écran ou en agrandissant le texte. Cette déclaration est publiée par bonne pratique.',
    corps,
  });
}

function confidentialite() {
  const corps = `<p><strong>En résumé : l'application et l'extension ne collectent aucune donnée.</strong> Le site mesure ses visites, sans cookie et sans enregistrer votre adresse IP ; vous pouvez le refuser. KAYZEN Flux est gratuit : aucun achat, aucun compte, aucune adresse e-mail n'est demandé.</p>
<h2>1. Responsable du traitement</h2>
<p>KAYZEN EI, entreprise individuelle, ${ENTREPRISE.siege.replace(', France', '')} — <a href="mailto:${ENTREPRISE.mail}">${ENTREPRISE.mail}</a>.</p>
<h2>2. Le site</h2>
<p>Le site n'utilise ni cookie, ni publicité. L'hébergeur (Cloudflare) conserve des journaux techniques (adresse IP, date, page demandée) pour la sécurité et le bon fonctionnement du service (base légale : intérêt légitime à assurer la sécurité du service, article 6.1.f du RGPD), pendant une durée limitée fixée par l'hébergeur. Les installeurs passent par le site : Cloudflare va chercher le fichier chez GitHub (Windows) ou chez IONOS SARL (autres systèmes) et vous le transmet, sans leur communiquer votre adresse IP.</p>
<p>Le champ de lien de la page d'accueil ouvre l'application installée sur votre ordinateur avec l'adresse que vous collez. Tout se passe dans votre navigateur : cette adresse n'est ni envoyée au site, ni enregistrée.</p>
<h3 id="statistiques">Les statistiques de fréquentation</h3>
<p>Pour savoir combien de personnes viennent et ce qu'elles lisent, nous utilisons Sillage, un outil de mesure créé et exploité par KAYZEN. Pour chaque page vue, il enregistre : la date, la page, la ville approximative et le réseau d'accès à Internet (l'opérateur, par exemple), déduits par Cloudflare, le type d'appareil, le navigateur et le système, le temps passé, la part de page parcourue, le site de provenance et la campagne d'un lien. Il compte aussi les téléchargements, les clics vers un autre site, un e-mail ou un numéro de téléphone, et les formulaires envoyés ou abandonnés, jamais ce que vous y écrivez.</p>
<p><strong>Votre adresse IP n'est pas enregistrée dans ces statistiques et aucun cookie n'est déposé.</strong> Pour relier les pages vues dans une même journée, notre serveur calcule une empreinte à partir de votre adresse IP et de votre navigateur, avec une clé tirée au hasard chaque jour et effacée le lendemain. Cette empreinte ne permet pas de vous suivre d'un jour à l'autre ni d'un site à l'autre.</p>
<p>Base légale : notre intérêt légitime à mesurer la fréquentation du site (article 6.1.f du RGPD). Ces données sont conservées 13 mois, puis effacées ; les totaux par jour, sans empreinte, sont gardés 25 mois. Elles sont hébergées par Cloudflare et ne sont ni vendues ni utilisées pour la publicité.</p>
<p>Vous pouvez refuser cette mesure ici. Votre choix est gardé dans ce navigateur (clé <code>sillage-refus</code> du stockage local), et le signal « Global Privacy Control » est aussi respecté.</p>
<div id="mesure"><p role="status">Pour refuser sans ce bouton, écrivez-nous ou activez Global Privacy Control dans votre navigateur.</p><button type="button" hidden class="mt-4 inline-flex h-12 items-center justify-center rounded-full border border-border-strong px-7 font-display text-sm font-semibold transition-colors hover:border-primary hover:text-primary"></button></div>
<script src="/assets/mesure.js?v=1" defer></script>
<h2>3. L'application de bureau</h2>
<p>Les téléchargements, conversions, réglages, la bibliothèque et l'historique sont enregistrés uniquement sur votre ordinateur. Aucune télémétrie n'est envoyée à KAYZEN. L'application contacte directement les sites que vous lui demandez de traiter, la base communautaire SponsorBlock si l'option est activée, et GitHub lorsque vous demandez une mise à jour du moteur. Si vous acceptez les mises à jour automatiques, elle demande à flux.kayzen-lyon.com, au démarrage puis toutes les 6 heures, si une version plus récente existe, sans envoyer d'identifiant. Si vous installez la transcription, le modèle vocal est téléchargé depuis Hugging Face et GitHub, puis tout se passe hors connexion ; le résumé s'adresse au logiciel Ollama de votre propre ordinateur. Les vignettes d'aperçu sont chargées depuis le site d'origine de la vidéo.</p>
<h2>4. L'extension navigateur</h2>
<p>L'extension ne transmet aucune donnée à KAYZEN. Ses réglages et compteurs sont stockés dans votre navigateur. Pour sauter les segments sponsorisés, elle interroge SponsorBlock avec uniquement les 4 premiers caractères d'un hachage SHA-256 de l'identifiant de la vidéo.</p>
<h2>5. Assistance et sous-traitants</h2>
<p>KAYZEN Flux est gratuit et ne comporte aucun paiement : aucune donnée de paiement ni de facturation n'est traitée. Si vous écrivez à KAYZEN, votre adresse e-mail et votre message sont utilisés uniquement pour vous répondre (base légale : intérêt légitime), puis conservés au plus 3 ans après le dernier échange.</p>
<p>Sous-traitants : Cloudflare, Inc. (hébergement du site), IONOS SARL (conservation de l'extension et des anciens installeurs, nom de domaine), GitHub, Inc. (conservation des installeurs Windows, macOS, Linux et Android, sans donnée de visiteur). Cloudflare, Inc. étant établie aux États-Unis, des données peuvent être transférées hors de l'Union européenne ; garanties applicables : certification de Cloudflare au cadre de protection des données UE–États-Unis (Data Privacy Framework) et clauses contractuelles types de la Commission européenne prévues par son accord de traitement des données (<a href="https://www.cloudflare.com/cloudflare-customer-dpa/">cloudflare.com/cloudflare-customer-dpa</a>).</p>
<h2>6. Vos droits</h2>
<p>Vous disposez d'un droit d'accès, de rectification, d'effacement, de limitation, d'opposition et de portabilité. Écrivez à <a href="mailto:${ENTREPRISE.mail}">${ENTREPRISE.mail}</a>. Vous pouvez aussi saisir la CNIL (<a href="https://www.cnil.fr">www.cnil.fr</a>).</p>`;
  return pageTexte({
    fichier: 'confidentialite.html',
    chemin: '/confidentialite',
    titre: 'Politique de confidentialité de KAYZEN Flux',
    description: 'L\'application et l\'extension KAYZEN Flux ne collectent aucune donnée. Le site mesure ses visites sans cookie. Sous-traitants et vos droits.',
    h1: 'Politique de confidentialité',
    intro: `Dernière mise à jour : ${DATE_MAJ}`,
    corps,
    commentaire: MODELE,
  });
}

function cgu() {
  const corps = `<h2>1. Objet</h2>
<p>Les présentes conditions encadrent l'utilisation de l'application KAYZEN Flux et de l'extension KAYZEN Flux (ensemble, « le Logiciel »), édités par KAYZEN EI, entreprise individuelle.</p>
<h2>2. Licence d'utilisation</h2>
<p>Le Logiciel est gratuit et open source. Son code source est distribué sous licence MIT ; le texte complet de cette licence est fourni avec l'application et publié sur <a href="https://github.com/kayzen-lyon/kayzenflux">github.com/kayzen-lyon/kayzenflux</a>. Aucune fonction n'est payante et aucune activation n'est nécessaire.</p>
<h2>3. Usage autorisé</h2>
<p>Le Logiciel est un outil technique. Vous vous engagez à l'utiliser uniquement pour des contenus que vous avez le droit de reproduire : contenus dont vous êtes l'auteur ou l'ayant droit, contenus sous licence libre, ou copie strictement privée lorsque la loi l'autorise. Il vous appartient de respecter le droit d'auteur et les conditions d'utilisation des sites que vous consultez.</p>
<p>Sont notamment interdits : la diffusion ou la revente de contenus copiés sans autorisation, et toute tentative de contourner une mesure technique de protection. Le Logiciel refuse les contenus protégés par DRM.</p>
<h2>4. Fonctionnement</h2>
<p>Le Logiciel dépend de sites tiers dont le fonctionnement peut changer à tout moment. L'éditeur s'efforce de publier rapidement les mises à jour du moteur, sans pouvoir garantir la compatibilité permanente avec un site donné.</p>
<h2>5. Responsabilité</h2>
<p>Conformément à la licence MIT, le Logiciel est fourni « tel quel », sans garantie d'aucune sorte, dans les limites permises par la loi. Vous êtes seul responsable des contenus que vous choisissez de traiter et de l'usage que vous en faites. La responsabilité de l'éditeur ne saurait être engagée pour un usage contraire aux présentes conditions ou à la loi.</p>
<h2>6. Composants libres</h2>
<p>Le Logiciel intègre des composants distribués sous licence libre (yt-dlp, FFmpeg, Deno…), dont les licences sont fournies avec l'application.</p>
<h2>7. Droit applicable</h2>
<p>Les présentes conditions sont soumises au droit français.</p>`;
  return pageTexte({
    fichier: 'cgu.html',
    chemin: '/cgu',
    titre: 'Conditions générales d\'utilisation de KAYZEN Flux',
    description: 'Conditions d\'utilisation de KAYZEN Flux : logiciel gratuit sous licence MIT, usage limité aux contenus que vous avez le droit de copier.',
    h1: 'Conditions générales d\'utilisation',
    intro: `Dernière mise à jour : ${DATE_MAJ}`,
    corps,
    commentaire: MODELE,
  });
}

/* Page 404 : servie par Cloudflare pour toute adresse inconnue (not_found_handling).
 * Hors de pages() : non indexée, absente du sitemap. */
export function page404() {
  const base = pageTexte({
    fichier: '404.html',
    chemin: '/404',
    titre: 'Page introuvable | KAYZEN Flux',
    description: 'Cette page n\'existe pas ou a été déplacée. Retournez à l\'accueil de KAYZEN Flux.',
    h1: 'Page introuvable',
    intro: 'Erreur 404',
    corps: '<p>L\'adresse demandée n\'existe pas ou a été déplacée.</p>\n<p><a href="/">Retourner à l\'accueil de KAYZEN Flux</a></p>',
  });
  const tete = base.tete
    .replace(/<meta name="robots"[^>]*>/, '<meta name="robots" content="noindex,follow" />')
    .replace(/<link rel="(canonical|alternate)"[^>]*>\n?/g, '');
  return { ...base, tete };
}

export const pages = () => [accueil(), installerExtension(), mentionsLegales(), cgu(), confidentialite(), accessibilite()];
export { texte };
