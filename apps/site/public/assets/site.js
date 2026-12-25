/* KAYZEN Flux — comportements du gabarit, repris de kayzen-lyon.com
   (Header.tsx, MegaMenu.tsx, MobileMenuPanel.tsx, ThemeProvider.tsx,
   AccessibilityToggle.tsx, ScrollToTop.tsx, SmartStickyCta.tsx, Reveal). */
(() => {
  const root = document.documentElement;
  const reduce = matchMedia('(prefers-reduced-motion: reduce)').matches;
  const $ = (s, c = document) => c.querySelector(s);
  const $$ = (s, c = document) => [...c.querySelectorAll(s)];
  const store = {
    get(k) { try { return localStorage.getItem(k); } catch { return null; } },
    set(k, v) { try { localStorage.setItem(k, v); } catch { /* stockage indisponible */ } },
  };

  /* ── Thème clair / sombre (clair par défaut, jamais celui du système) ── */
  const themeBtn = $('[data-theme-toggle]');
  const syncTheme = () => {
    const dark = root.classList.contains('dark');
    themeBtn && themeBtn.setAttribute('aria-pressed', String(dark));
    const m = $('meta[name="theme-color"]');
    m && m.setAttribute('content', dark ? '#0d1621' : '#ffffff');
    root.style.colorScheme = dark ? 'dark' : 'light';
    syncOled();
  };
  themeBtn && themeBtn.addEventListener('click', () => {
    root.classList.add('theme-transition');
    const dark = !root.classList.contains('dark');
    root.classList.toggle('dark', dark);
    store.set('kayzen-flux-theme', dark ? 'dark' : 'light');
    syncTheme();
    setTimeout(() => root.classList.remove('theme-transition'), 400);
  });

  /* ── En-tête « intelligent » : se replie à la descente, revient à la remontée ── */
  const header = $('#site-header');
  const mega = $('[data-mega-menu]');
  const panel = $('#mobile-menu-panel');
  let lastY = scrollY, down = 0, ticking = false;
  const isOpen = () => (mega && !mega.hidden) || (panel && !panel.hidden);
  const setHidden = (h) => header && header.classList.toggle('-translate-y-[calc(100%+var(--topbanner-h))]', h && !isOpen());
  const onScrollHeader = () => {
    const y = scrollY, d = y - lastY;
    header && (y > 8 ? header.setAttribute('data-scrolled', 'true') : header.removeAttribute('data-scrolled'));
    if (y <= 96) { down = 0; setHidden(false); }
    else if (d > 8) { down += 1; if (down >= 2) setHidden(true); }
    else if (d < -8) { down = 0; setHidden(false); }
    lastY = y;
  };
  header && header.addEventListener('focusin', () => setHidden(false));

  /* ── Méga-menu ── */
  const trigger = $('[data-mega-trigger]');
  const wrap = $('[data-mega-wrap]');
  let closeT, hoverT;
  const openMega = (focus) => {
    if (!mega) return;
    clearTimeout(closeT);
    mega.hidden = false;
    trigger.setAttribute('aria-expanded', 'true');
    $('svg', trigger).classList.add('rotate-180');
    trigger.classList.add('text-primary');
    if (focus) $('a', mega).focus();
  };
  const closeMega = (refocus) => {
    if (!mega || mega.hidden) return;
    mega.hidden = true;
    trigger.setAttribute('aria-expanded', 'false');
    $('svg', trigger).classList.remove('rotate-180');
    trigger.classList.remove('text-primary');
    if (refocus) trigger.focus();
  };
  const leave = () => { closeT = setTimeout(() => closeMega(false), 200); };
  if (mega && trigger) {
    wrap.addEventListener('mouseenter', () => openMega(false));
    wrap.addEventListener('mouseleave', leave);
    mega.addEventListener('mouseenter', () => clearTimeout(closeT));
    mega.addEventListener('mouseleave', leave);
    trigger.addEventListener('keydown', (e) => {
      if (e.key === 'ArrowDown' || (e.key === 'Enter' && mega.hidden)) { e.preventDefault(); openMega(true); }
    });
    header.addEventListener('focusout', (e) => { if (e.relatedTarget && !header.contains(e.relatedTarget)) closeMega(false); });
    document.addEventListener('keydown', (e) => { if (e.key === 'Escape' && !mega.hidden) closeMega(mega.contains(document.activeElement)); });
    // Aperçu : capture réelle de l'application pour l'entrée survolée.
    const pImg = $('[data-mega-preview] img', mega), pT = $('[data-mp-title]', mega), pD = $('[data-mp-desc]', mega), pBox = $('[data-mega-preview]', mega);
    const show = (a) => {
      $$('a[data-img]', mega).forEach((x) => x.classList.toggle('text-foreground', x === a));
      const src = a.dataset.img;
      if (src && !pImg.src.endsWith(src)) pImg.src = src;
      pT.textContent = a.textContent; pD.textContent = a.dataset.desc;
      pBox.classList.remove('mega-preview'); void pBox.offsetWidth; pBox.classList.add('mega-preview');
    };
    $$('a[data-img]', mega).forEach((a) => {
      a.addEventListener('mouseenter', () => { clearTimeout(hoverT); hoverT = setTimeout(() => show(a), 90); });
      a.addEventListener('focus', () => { clearTimeout(hoverT); show(a); });
      a.addEventListener('click', () => closeMega(false));
    });
  }

  /* ── Menu mobile ── */
  const mBtn = $('[data-menu-toggle]');
  const setMenu = (open) => {
    if (!panel) return;
    panel.hidden = !open;
    mBtn.setAttribute('aria-expanded', String(open));
    mBtn.setAttribute('aria-label', open ? 'Fermer le menu de navigation' : 'Ouvrir le menu de navigation');
    mBtn.innerHTML = open
      ? '<svg class="h-6 w-6" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M18 6 6 18"/><path d="m6 6 12 12"/></svg>'
      : '<svg class="h-6 w-6" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M4 12h16"/><path d="M4 18h16"/><path d="M4 6h16"/></svg>';
    document.body.style.overflow = open ? 'hidden' : '';
    if (open) { setHidden(false); $('a, button', panel).focus(); } else mBtn.focus();
  };
  mBtn && mBtn.addEventListener('click', () => setMenu(panel.hidden));
  $('[data-menu-close]') && $('[data-menu-close]').addEventListener('click', () => setMenu(false));
  panel && $$('a', panel).forEach((a) => a.addEventListener('click', () => { panel.hidden = true; document.body.style.overflow = ''; mBtn.setAttribute('aria-expanded', 'false'); }));
  document.addEventListener('keydown', (e) => { if (e.key === 'Escape' && panel && !panel.hidden) setMenu(false); });
  addEventListener('resize', () => { if (innerWidth >= 1024 && panel && !panel.hidden) setMenu(false); });

  /* ── Panneau d'accessibilité (clé « kayzen-flux-a11y ») ── */
  const A = $('[data-a11y]'), aBtn = $('[data-a11y-btn]'), aPanel = $('#a11y-panel');
  const sizes = ['100%', '112%', '125%'], names = ['Normal', 'Grand', 'Très grand'];
  let s = { fontSize: 0, highContrast: false, dyslexicFont: false, oled: false };
  try { s = { ...s, ...JSON.parse(store.get('kayzen-flux-a11y') || '{}') }; } catch { /* ignoré */ }
  function syncOled() {
    const b = $('[data-a11y="oled"]'); if (!b) return;
    const ok = root.classList.contains('dark');
    b.disabled = !ok; $('[data-oled-hint]').hidden = ok;
  }
  const applyA11y = (save) => {
    // Enregistré seulement quand le visiteur change un réglage (préférence qu'il a demandée).
    if (save) store.set('kayzen-flux-a11y', JSON.stringify(s));
    root.style.fontSize = sizes[s.fontSize] || '100%';
    ['highContrast', 'dyslexicFont', 'oled'].forEach((k) => {
      root.classList.toggle({ highContrast: 'high-contrast', dyslexicFont: 'dyslexic-font', oled: 'oled' }[k], !!s[k]);
      const b = $(`[data-a11y="${k}"]`); b && b.setAttribute('aria-pressed', String(!!s[k]));
    });
    $('[data-a11y-size]').textContent = names[s.fontSize];
    $('[data-a11y="dec"]').disabled = s.fontSize === 0;
    $('[data-a11y="inc"]').disabled = s.fontSize === 2;
    syncOled();
  };
  if (A) {
    applyA11y();
    aBtn.addEventListener('click', () => { const o = aPanel.hidden; aPanel.hidden = !o; aBtn.setAttribute('aria-expanded', String(o)); });
    $$('[data-a11y]', aPanel).forEach((b) => b.addEventListener('click', () => {
      const k = b.dataset.a11y;
      if (k === 'dec') s.fontSize = Math.max(0, s.fontSize - 1);
      else if (k === 'inc') s.fontSize = Math.min(2, s.fontSize + 1);
      else if (k === 'reset') s = { fontSize: 0, highContrast: false, dyslexicFont: false, oled: false };
      else s[k] = !s[k];
      applyA11y(true);
    }));
    document.addEventListener('keydown', (e) => { if (e.key === 'Escape' && !aPanel.hidden) { aPanel.hidden = true; aBtn.setAttribute('aria-expanded', 'false'); aBtn.focus(); } });
    document.addEventListener('mousedown', (e) => { if (!aPanel.hidden && !A.contains(e.target)) { aPanel.hidden = true; aBtn.setAttribute('aria-expanded', 'false'); } });
  }
  syncTheme();

  /* ── Retour en haut : anneau or qui se remplit au défilement ── */
  const top = $('[data-to-top]'), ring = $('[data-ring]'), C = 2 * Math.PI * 20;
  const sticky = $('[data-sticky-cta]'), dlZone = $('#telecharger');
  const toggleVis = (el, on, hiddenCls) => {
    el.classList.toggle('opacity-0', !on); el.classList.toggle('pointer-events-none', !on);
    el.classList.toggle(hiddenCls, !on); el.inert = !on;
  };
  const onScrollFloat = () => {
    const max = root.scrollHeight - innerHeight, p = max > 0 ? Math.min(1, Math.max(0, scrollY / max)) : 0;
    ring && ring.style.setProperty('stroke-dashoffset', String(C * (1 - p)));
    top && toggleVis(top, scrollY > 600, 'translate-y-2');
    if (sticky) {
      const r = dlZone && dlZone.getBoundingClientRect();
      const over = r && r.top < innerHeight && r.bottom > 0;
      toggleVis(sticky, p > 0.3 && p < 0.95 && !over, 'translate-y-4');
    }
  };
  top && top.addEventListener('click', () => {
    scrollTo({ top: 0, behavior: reduce ? 'auto' : 'smooth' });
    const m = $('#main-content'); m && m.focus({ preventScroll: true });
  });

  addEventListener('scroll', () => {
    if (ticking) return; ticking = true;
    requestAnimationFrame(() => { onScrollHeader(); onScrollFloat(); ticking = false; });
  }, { passive: true });
  addEventListener('resize', onScrollFloat, { passive: true });
  onScrollHeader(); onScrollFloat();

  /* ── Apparitions au défilement (Reveal : data-inview false → true) ── */
  if (!reduce && 'IntersectionObserver' in window) {
    const io = new IntersectionObserver((es) => es.forEach((e) => {
      if (!e.isIntersecting) return;
      const el = e.target;
      $$('.rv-clip, .rv-pop', el).forEach((x, i) => x.style.setProperty('--d', `${Math.min(i, 8) * 0.06}s`));
      el.setAttribute('data-inview', 'true'); io.unobserve(el);
    }), { rootMargin: '0px 0px -8% 0px' });
    $$('[data-reveal]').forEach((el) => {
      const r = el.getBoundingClientRect();
      if (r.top < innerHeight * 0.92) return; // déjà à l'écran : rien à animer
      el.setAttribute('data-inview', 'false'); io.observe(el);
    });
  }

})();
/* Carte de contact numérique (dialog natif : focus piégé, Échap) */
(() => {
  const dlg = document.querySelector('[data-vcard]');
  if (!dlg || typeof dlg.showModal !== 'function') return;
  const root = document.documentElement;
  const closeBtn = dlg.querySelector('[data-vcard-close]');
  let opener = null;
  document.querySelectorAll('[data-vcard-open]').forEach((b) => b.addEventListener('click', () => {
    opener = b; dlg.showModal(); root.classList.add('vcard-lock'); closeBtn.focus();
  }));
  closeBtn.addEventListener('click', () => dlg.close());
  dlg.addEventListener('click', (e) => { if (e.target === dlg) dlg.close(); });
  dlg.addEventListener('close', () => { root.classList.remove('vcard-lock'); if (opener) opener.focus(); });
})();

/* Bandeau : l'offre de www disparaît après sa date de fin ; année du pied de page ; langues */
(() => {
  const $ = (q) => document.querySelector(q);
  const promo = $('[data-promo]');
  if (promo && new Date() > new Date(promo.dataset.promo + 'T23:59:59')) {
    promo.remove();
  }
  const an = $('[data-year]');
  if (an) an.textContent = String(new Date().getFullYear());
  const btn = $('[data-lang-btn]'), menu = $('[data-lang-menu]'), fr = $('[data-lang-fr]');
  if (!btn || !menu) return;
  if (fr) fr.setAttribute('href', location.pathname);
  const set = (o) => { menu.hidden = !o; btn.setAttribute('aria-expanded', String(o)); };
  btn.addEventListener('click', () => set(menu.hidden));
  document.addEventListener('keydown', (e) => { if (e.key === 'Escape' && !menu.hidden) { set(false); btn.focus(); } });
  document.addEventListener('mousedown', (e) => { if (!menu.hidden && !menu.contains(e.target) && !btn.contains(e.target)) set(false); });
})();

/* Champ de lien de l'accueil : passe l'adresse à l'application, sans aucun appel au serveur */
(() => {
  const form = document.querySelector('[data-lien]');
  if (!form) return;
  const champ = form.elements.lien, erreur = form.querySelector('[data-lien-erreur]'), suite = form.querySelector('[data-lien-suite]');
  const adresse = (saisie) => {
    const brut = saisie.trim();
    try {
      const u = new URL(/^[a-z][a-z\d+.-]*:/i.test(brut) ? brut : `https://${brut}`);
      return /^https?:$/.test(u.protocol) && u.hostname.includes('.') && !u.username && !u.password ? u.href : null;
    } catch { return null; }
  };
  const refuser = (message) => {
    suite.hidden = true;
    erreur.textContent = message;
    champ.setAttribute('aria-invalid', 'true');
    champ.focus();
  };
  champ.addEventListener('input', () => { erreur.textContent = ''; champ.removeAttribute('aria-invalid'); });
  form.addEventListener('submit', (e) => {
    e.preventDefault();
    if (!champ.value.trim()) return refuser('Collez d\'abord l\'adresse de la vidéo ou du son.');
    const url = adresse(champ.value);
    if (!url) return refuser('Cette adresse n\'est pas valide. Elle doit ressembler à https://exemple.fr/video.');
    const mobile = /Android|iPhone|iPad|iPod/i.test(navigator.userAgent) || (navigator.maxTouchPoints > 1 && /Macintosh/.test(navigator.userAgent));
    form.querySelector('[data-lien-titre]').textContent = mobile ? 'Sur ce téléphone, passez par l\'application' : 'Ouverture de KAYZEN Flux…';
    form.querySelector('[data-lien-texte]').textContent = mobile
      ? 'L\'envoi depuis cette page fonctionne sur ordinateur. Sur Android, partagez la vidéo vers KAYZEN Flux ou collez-y le lien. L\'application n\'existe pas sur iPhone ni iPad.'
      : 'Acceptez l\'ouverture si votre navigateur le demande. Rien ne se passe ? Installez l\'application, puis cliquez de nouveau sur « Télécharger ».';
    suite.hidden = false;
    if (!mobile) location.href = `kayzenflux://add?url=${encodeURIComponent(url)}`;
  });
})();
