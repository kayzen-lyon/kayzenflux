/* Données communes du site KAYZEN Flux : identité, liens du groupe, menus.
 * Les faits légaux sont ceux de www.kayzen-lyon.com (kayzen-cf, src/lib/constants.ts) :
 * en cas d'écart, www a raison. */

export const WWW = 'https://www.kayzen-lyon.com';
export const SITE = 'https://flux.kayzen-lyon.com';
export const DATE_MAJ = '25 décembre 2026';
export const DATE_MAJ_ISO = '2026-12-25';
/** Extension. */
export const VERSION = '1.0.0';
/** Windows, réécrite et publiée à part (voir relais.js). */
export const VERSION_WINDOWS = '2.0.1';
/** macOS et Linux, même application que Windows, publiée à part (voir relais.js). */
export const VERSION_MAC_LINUX = '2.0.1';
/** Android, publiée à part (voir relais.js). */
export const VERSION_ANDROID = '1.0.2';

export const ENTREPRISE = {
  nom: 'KAYZEN',
  nomLegal: 'KAYZEN EI',
  siren: '493 857 262',
  siret: '493 857 262 00098',
  ape: '62.01Z',
  tva: 'TVA non applicable, art. L. 233-3 du CIBS',
  siege: '6 rue Pierre Termier, 69009 Lyon, France',
  mail: 'contact@kayzen-lyon.fr',
  tel: '04 87 77 68 61',
  telHref: 'tel:+33487776861',
  telIntl: '+33 4 87 77 68 61',
  adresseCourte: 'Lyon 9e, Auvergne-Rhône-Alpes',
  horaires: 'Lun — Ven, 9h — 19h',
  fiche: 'https://maps.google.com/?cid=13733496944041442777',
  avis: 'https://search.google.com/local/writereview?placeid=ChIJdbbhUlCV9EcR2b2AGbUul74',
  linkedin: 'https://www.linkedin.com/in/kayzen-lyon/',
  x: 'https://x.com/KayzenLyon',
};

/** Hébergeur réel du site : celui de l'en-tête « Server » (Cloudflare). */
export const HEBERGEUR = {
  nom: 'Cloudflare, Inc.',
  adresse: '101 Townsend St, San Francisco, CA 94107, États-Unis',
  url: 'https://www.cloudflare.com',
};
export const REGISTRAR = {
  nom: 'IONOS SARL',
  adresse: '7 place de la Gare, 57200 Sarreguemines, France',
  tel: '09 70 80 89 11',
  telHref: 'tel:+33970808911',
};
/** Conserve l'installeur Windows, relayé par le site. */
export const GITHUB = {
  nom: 'GitHub, Inc.',
  adresse: '88 Colin P. Kelly Jr. Street, San Francisco, CA 94107, États-Unis',
  url: 'https://github.com',
  versions: 'https://github.com/kayzen-lyon/kayzenflux/releases',
};

export const LIENS_WWW = {
  rdv: `${WWW}/rendez-vous`,
  devis: `${WWW}/#devis`,
  tarifs: `${WWW}/tarifs`,
  produits: `${WWW}/produits`,
  portfolio: `${WWW}/portfolio`,
  methode: `${WWW}/expertise`,
  contact: `${WWW}/contact`,
  logiciels: `${WWW}/services/solutions-metiers-ia`,
};

/** Offre en cours sur www (src/data/promo.ts) : le bandeau la rappelle jusqu'à sa fin. */
export const PROMO = { pourcent: 30, fin: '2026-12-31', finAffichee: '31/12/2026' };

/** Les huit applications phares du pied de page de www (vignettes locales). */
export const APPS = [
  { nom: 'Em@il by KAYZEN', href: 'https://email.kayzen-lyon.com/?ref=kayzen-flux', img: 'email', icone: 'mail' },
  { nom: 'UptoSell', href: 'https://uptosell.kayzen-lyon.com/?ref=kayzen-flux', img: 'uptosell', icone: 'target' },
  { nom: 'JURIS LIMEN', href: 'https://juris.kayzen-lyon.com/?ref=kayzen-flux', img: 'juris', icone: 'scale' },
  { nom: 'KAYZEN CRM', href: 'https://crm.kayzen-lyon.com/?ref=kayzen-flux', img: 'crm', icone: 'refresh-cw' },
  { nom: 'KAYZEN Inbox', href: `${WWW}/portfolio/kayzen-inbox?ref=kayzen-flux`, img: 'inbox', icone: 'mail' },
  { nom: 'Kleaner by KAYZEN', href: 'https://kleaner.kayzen-lyon.com/?ref=kayzen-flux', img: 'kleaner', icone: 'shield' },
  { nom: 'KAYZ', href: 'https://assistant.kayzen-lyon.com/?ref=kayzen-flux', img: 'kayz', icone: 'send' },
  { nom: 'Kayzen Kloud', href: 'https://kloud.kayzen-lyon.com/?ref=kayzen-flux', img: 'kloud', icone: 'hard-drive' },
];

/** Colonnes du méga-menu et du menu mobile. `img` : vignette de l'aperçu. */
export const MENU = [
  {
    titre: 'KAYZEN Flux',
    couleur: 'violet',
    icone: 'download',
    img: '/assets/capture-convertisseur.webp',
    items: [
      { t: 'Convertir en MP3, M4A, Opus, FLAC ou MP4', href: '/#fonctions', d: 'Titre, artiste, pochette et chapitres intégrés au fichier.', img: '/assets/capture-convertisseur.webp' },
      { t: 'Bibliothèque et lecteur', href: '/#bibliotheque', d: 'Tout ce que vous avez récupéré, lisible hors connexion.', img: '/assets/capture-bibliotheque.webp' },
      { t: 'Playlists et abonnements', href: '/#abonnements', d: 'Suivez une chaîne ou un podcast : les nouveautés arrivent seules.', img: '/assets/capture-abonnements.webp' },
      { t: 'Nouveautés de la version Windows 2.0', href: '/#windows', d: 'Pause et reprise, extraits, conversion de vos fichiers, étiquettes.', img: '/assets/capture-telechargements.webp' },
      { t: 'Transcription sur votre ordinateur', href: '/#transcription', d: 'Un texte horodaté, créé localement.', img: '/assets/capture-convertisseur.webp' },
    ],
  },
  {
    titre: 'Extension navigateur',
    couleur: 'cyan',
    icone: 'puzzle',
    img: '/assets/capture-extension.webp',
    items: [
      { t: 'Lecture sans publicité', href: '/#extension', d: 'Les publicités sont bloquées pendant la lecture.', img: '/assets/capture-extension.webp' },
      { t: 'SponsorBlock', href: '/#extension', d: 'Les segments sponsorisés sont sautés automatiquement.', img: '/assets/capture-extension.webp' },
      { t: 'Envoi direct vers l\'application', href: '/#extension', d: 'Le lien de la page arrive déjà rempli dans KAYZEN Flux.', img: '/assets/capture-extension.webp' },
      { t: 'Guide d\'installation', href: '/installer-extension', d: 'Chrome, Edge, Firefox, Android et SmartScreen, pas à pas.', img: '/assets/capture-extension.webp' },
    ],
  },
  {
    titre: 'Applications KAYZEN',
    couleur: 'rose',
    icone: 'film',
    img: '/assets/apps/kloud.webp',
    items: [
      { t: 'Em@il by KAYZEN', href: 'https://email.kayzen-lyon.com/?ref=kayzen-flux', d: 'Messagerie sécurisée pour Windows, version de test.', img: '/assets/apps/email.webp' },
      { t: 'UptoSell', href: 'https://uptosell.kayzen-lyon.com/?ref=kayzen-flux', d: 'Prospection B2B, chaque message validé avant l\'envoi.', img: '/assets/apps/uptosell.webp' },
      { t: 'JURIS LIMEN', href: 'https://juris.kayzen-lyon.com/?ref=kayzen-flux', d: 'Recherche juridique gratuite, à partir des seules sources officielles.', img: '/assets/apps/juris.webp' },
      { t: 'Kayzen Kloud', href: 'https://kloud.kayzen-lyon.com/?ref=kayzen-flux', d: 'Un lecteur dans l\'Explorateur, rangé dans votre compte Telegram.', img: '/assets/apps/kloud.webp' },
      { t: 'Kleaner by KAYZEN', href: 'https://kleaner.kayzen-lyon.com/?ref=kayzen-flux', d: 'Nettoyage de PC gratuit, avec quarantaine de 7 jours pour tout annuler.', img: '/assets/apps/kleaner.webp' },
      { t: 'K. Zip', href: 'https://zip.kayzen-lyon.com/?ref=kayzen-flux', d: 'Compresser, extraire et analyser ses archives. Gratuit, open source.', img: '/assets/apps/kzip.webp' },
      { t: 'Toutes les applications', href: 'https://www.kayzen-lyon.com/produits', d: 'Le catalogue complet des outils conçus par KAYZEN.', img: '/assets/apps/kayz.webp' },
    ],
  },
  {
    titre: 'Avec KAYZEN',
    couleur: 'primary',
    icone: 'file-code',
    img: '/assets/apps/juris.webp',
    items: [
      { t: 'Un logiciel sur mesure', href: LIENS_WWW.logiciels, d: 'Votre application métier, avec un seul interlocuteur.', img: '/assets/apps/juris.webp' },
      { t: 'Tarifs', href: LIENS_WWW.tarifs, d: 'Les prix publiés, sans mauvaise surprise.', img: '/assets/apps/crm.webp' },
      { t: 'Réalisations', href: LIENS_WWW.portfolio, d: 'Des projets documentés, chacun avec son étude de cas.', img: '/assets/apps/inbox.webp' },
      { t: 'Réserver un échange de 30 min', href: LIENS_WWW.rdv, d: 'Un premier échange pour cadrer votre besoin.', img: '/assets/apps/kayz.webp' },
    ],
  },
];

/** Liens de premier niveau de l'en-tête (le premier ouvre le méga-menu). */
export const NAV = [
  { t: 'Flux', href: '/#fonctions', mega: true },
  { t: 'Sites compatibles', href: '/#sites' },
  { t: 'Extension', href: '/#extension' },
  { t: 'Libre et gratuit', href: '/#libre' },
  { t: 'FAQ', href: '/#faq' },
];
