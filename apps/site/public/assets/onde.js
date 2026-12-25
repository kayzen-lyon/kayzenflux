/* Héros de l'accueil : un ruban sonore traverse le convertisseur et ressort dans le format choisi.
 * Dessin seulement (canvas 2D) : aucun son n'est lu ni joué. Chaque format a sa texture :
 *   MP3  : marches larges, brins rares, aigus coupés tôt
 *   M4A  : marches fines, davantage de brins, aigus coupés plus haut
 *   Opus : paquets courts de longueur variable
 *   FLAC : exactement le ruban d'entrée
 *   MP4  : images découpées en petits carrés, et la piste son dessous */
(() => {
  const bloc = document.querySelector('[data-onde]');
  const toile = bloc && bloc.querySelector('canvas');
  const g = toile && toile.getContext('2d');
  if (!g) return;

  const FORMATS = {
    mp3: { nom: 'MP3', coupe: 0.72, texte: 'Lu presque partout. Le son est simplifié par blocs et les aigus les plus fins disparaissent.' },
    m4a: { nom: 'M4A', coupe: 0.86, texte: 'Souvent plus fin que le MP3 à poids égal : plus de détail, plus d’aigus gardés.' },
    opus: { nom: 'Opus', coupe: 0.94, texte: 'Très léger. Le son voyage en courts paquets dont la durée s’adapte.' },
    flac: { nom: 'FLAC', coupe: 1, texte: 'Copie exacte de ce qui arrive. Il ne rend pas le détail qu’une source compressée a déjà perdu.' },
    mp4: { nom: 'MP4', coupe: 0.86, texte: 'L’image et le son ensemble : des images découpées en petits carrés, et la piste son dessous.' },
  };
  const BRINS = 72, TEINTES = 9, BARRES = 56;
  const CLAIR = { entree: ['#1F3B61', '#5E7FA8'], sortie: ['#9C3412', '#D9622B', '#E8A02E'], anneau: ['#132C48', '#4C6E99'], fond: '#C9D3DF' };
  const SOMBRE = { entree: ['#6E93C4', '#C9DAF0'], sortie: ['#E8683A', '#F5A04A', '#FFDD8C'], anneau: ['#8FB0DA', '#EAF2FC'], fond: '#33496A' };

  const pause = bloc.querySelector('[data-onde-pause]'), nom = bloc.querySelector('[data-onde-nom]'), texte = bloc.querySelector('[data-onde-texte]');
  const fixe = matchMedia('(prefers-reduced-motion: reduce)').matches;
  let W = 0, H = 0, R = 0, C = 0, porte = 0, defile = 900, elan = 0, coupe = FORMATS.mp3.coupe;
  let actif = 'mp3', passages = [{ u: Infinity, f: 'mp3' }];
  let teintes, enPause = fixe, visible = false, image = 0, avant = 0;

  /* ── Couleurs ── */
  const rvb = (h) => [1, 3, 5].map((i) => parseInt(h.slice(i, i + 2), 16));
  const degrade = (liste, t) => {
    const p = t * (liste.length - 1), i = Math.min(liste.length - 2, Math.floor(p)), a = rvb(liste[i]), b = rvb(liste[i + 1]);
    return `rgb(${a.map((v, k) => Math.round(v + (b[k] - v) * (p - i))).join(',')})`;
  };
  const colorer = () => {
    const base = document.documentElement.classList.contains('dark') ? SOMBRE : CLAIR;
    const gamme = (l) => Array.from({ length: TEINTES }, (_, i) => degrade(l, i / (TEINTES - 1)));
    teintes = { entree: gamme(base.entree), sortie: gamme(base.sortie), anneau: base.anneau, fond: base.fond };
  };

  /* ── La matière : hauteur du brin v (−1 à 1) au point u du son, qui avance avec lui ── */
  const ampleur = (u) => 0.3 + 0.7 * Math.abs(0.56 * Math.sin(u * 0.0127) + 0.3 * Math.sin(u * 0.0291 + 1) + 0.22 * Math.sin(u * 0.0061 + 2));
  const brin = (u, v, fin) => {
    const a = ampleur(u);
    return a * Math.sin(v * 1.35 + u * 0.0098 + 0.9 * Math.sin(u * 0.0043)) + 0.1 * Math.sin(u * 0.0083) + (fin ? 0.035 * a * Math.sin(u * 0.83 + v * 9) * Math.sin(u * 0.27 + v * 5) : 0);
  };
  const pince = (x) => 1 - 0.76 * Math.exp(-(((x - porte) / Math.max(48, W * 0.09)) ** 2));
  const y = (x, u, v, fin) => C + R * pince(x) * brin(u, v, fin);
  const valeur = (i) => (i / (BRINS - 1)) * 2 - 1;

  /** Trace les brins i = 0, pas, 2·pas… ; « tracer » ajoute un brin au chemin de sa teinte. */
  const brins = (gamme, pas, epaisseur, alpha, tracer) => {
    const chemins = gamme.map(() => new Path2D());
    for (let i = 0; i < BRINS; i += pas) tracer(chemins[Math.floor((i / BRINS) * TEINTES)], valeur(i));
    g.lineWidth = epaisseur; g.globalAlpha = alpha;
    chemins.forEach((c, i) => { g.strokeStyle = gamme[i]; g.stroke(c); });
    g.globalAlpha = 1;
  };
  const lisse = (gamme, x0, x1) => brins(gamme, 1, 0.9, 0.62, (c, v) => {
    for (let x = x0; x <= x1 + 2; x += 2.5) c[x === x0 ? 'moveTo' : 'lineTo'](x, y(x, x - defile, v, true));
  });
  const marches = (x0, x1, large, pas, epaisseur) => brins(teintes.sortie, pas, epaisseur, 0.85, (c, v) => {
    for (let k = Math.floor((x0 - defile) / large), debut = true; k * large + defile < x1; k++, debut = false) {
      const x = k * large + defile, h = y(x + large / 2, (k + 0.5) * large, v, false);
      c[debut ? 'moveTo' : 'lineTo'](x, h); c.lineTo(x + large, h);
    }
  });
  const PAQUETS = [38, 20, 30, 14, 26], CYCLE = 128;
  const paquets = (x0, x1) => brins(teintes.sortie, 2, 1.3, 0.8, (c, v) => {
    for (let k = Math.floor((x0 - defile) / CYCLE); k * CYCLE + defile < x1; k++) {
      let x = k * CYCLE + defile;
      for (const l of PAQUETS) {
        for (let d = 0; d <= l - 6; d += (l - 6) / 4) c[d === 0 ? 'moveTo' : 'lineTo'](x + d, y(x + d, x + d - defile, v, false));
        x += l;
      }
    }
  });
  const images = (x0, x1) => {
    const cote = W < 420 ? 7 : 9, n = 8, pas = cote * n + 10, haut = Math.ceil((R * 1.12) / cote);
    for (let k = Math.floor((x0 - defile) / pas); k * pas + defile < x1; k++) {
      const x = k * pas + defile;
      for (let i = 0; i < n; i++) {
        const cases = new Map();
        for (let j = 0; j < BRINS; j += 1) {
          const xm = x + (i + 0.5) * cote, l = Math.max(-haut, Math.min(haut - 1, Math.floor((y(xm, xm - defile, valeur(j), false) - C) / cote)));
          const c = cases.get(l) || [0, 0]; c[0] += 1; c[1] += j; cases.set(l, c);
        }
        cases.forEach(([nb, somme], l) => {
          g.globalAlpha = Math.min(1, 0.22 + nb * 0.13); g.fillStyle = teintes.sortie[Math.floor((somme / nb / BRINS) * TEINTES)];
          g.fillRect(x + i * cote, C + l * cote, cote - 1, cote - 1);
        });
      }
      g.globalAlpha = 0.75; g.strokeStyle = teintes.sortie[2]; g.lineWidth = 1.5;
      g.beginPath(); g.roundRect(x - 3, C - haut * cote - 3, n * cote + 5, haut * cote * 2 + 5, 6); g.stroke();
    }
    g.globalAlpha = 0.9; g.lineWidth = 1.6; g.strokeStyle = teintes.sortie[5]; g.beginPath();
    for (let x = x0; x < x1; x += 4) { const a = 7 * ampleur(x - defile); g.moveTo(x, C + R * 1.12 + 20 - a); g.lineTo(x, C + R * 1.12 + 20 + a); }
    g.stroke(); g.globalAlpha = 1;
  };
  const TEXTURES = {
    mp3: (a, b) => marches(a, b, 17, 4, 2.4),
    m4a: (a, b) => marches(a, b, 6, 2, 1.2),
    opus: paquets,
    flac: (a, b) => lisse(teintes.sortie, a, b),
    mp4: images,
  };

  /* ── Une image ── */
  const anneau = (face) => {
    const ry = R * 0.46, rx = ry * 0.2, d = g.createLinearGradient(0, C - ry, 0, C + ry);
    d.addColorStop(0, teintes.anneau[1]); d.addColorStop(1, teintes.anneau[0]);
    g.strokeStyle = d; g.lineWidth = face ? 8 : 5; g.globalAlpha = face ? 1 : 0.55; g.lineCap = 'round';
    g.beginPath(); g.ellipse(porte, C, rx, ry, 0, face ? -Math.PI / 2 : Math.PI / 2, face ? Math.PI / 2 : Math.PI * 1.5); g.stroke();
    g.globalAlpha = 1; g.lineCap = 'butt';
  };
  const spectre = () => {
    const bas = H - 2, haut = H * 0.13, large = W * 0.9 / BARRES, u = porte - defile;
    for (let i = 0; i < BARRES; i++) {
      const t = i / (BARRES - 1), x = W * 0.05 + i * large;
      const e = Math.max(0.1, (1 - 0.72 * t) * (0.5 + 0.5 * ampleur(u + i * 23)) * (0.72 + 0.28 * Math.sin(i * 1.7 + u * 0.021)));
      g.fillStyle = teintes.fond; g.fillRect(x, bas - haut * e, large - 2, haut * e);
      const garde = Math.max(0, Math.min(1, (coupe - t) * BARRES + 1));
      g.fillStyle = teintes.sortie[Math.min(TEINTES - 1, Math.floor(t * TEINTES))]; g.fillRect(x, bas - haut * e * garde, large - 2, haut * e * garde);
    }
  };
  const dessiner = () => {
    g.clearRect(0, 0, W, H);
    anneau(false);
    lisse(teintes.entree, 0, porte);
    // La sortie garde la trace des choix passés : chaque portion a la texture du format actif à son passage.
    let droite = W;
    passages.forEach((p, i) => {
      const suivant = passages[i + 1], gauche = suivant ? Math.max(porte, suivant.u + defile) : porte;
      if (gauche < droite) {
        g.save(); g.beginPath(); g.rect(gauche, 0, droite - gauche, H); g.clip();
        TEXTURES[p.f](gauche, droite);
        g.restore();
      }
      droite = Math.min(droite, gauche);
    });
    while (passages.length > 1 && passages[1].u + defile > W) passages.shift();
    anneau(true);
    spectre();
  };
  const boucle = (t) => {
    const dt = Math.min(0.05, (t - avant) / 1000 || 0); avant = t;
    elan = Math.max(0, elan - dt / 1.5);
    defile += dt * (38 + 300 * elan);
    coupe += (FORMATS[actif].coupe - coupe) * Math.min(1, dt * 5);
    dessiner();
    image = requestAnimationFrame(boucle);
  };
  const regler = () => {
    cancelAnimationFrame(image);
    if (visible && !enPause) { avant = performance.now(); image = requestAnimationFrame(boucle); }
  };

  /* ── Réglages du visiteur ── */
  bloc.querySelectorAll('input').forEach((champ) => champ.addEventListener('change', () => {
    actif = champ.value;
    nom.textContent = FORMATS[actif].nom; texte.textContent = FORMATS[actif].texte;
    if (enPause) { passages = [{ u: Infinity, f: actif }]; coupe = FORMATS[actif].coupe; dessiner(); } else { passages.push({ u: porte - defile, f: actif }); elan = 1; }
  }));
  if (fixe) pause.hidden = true;
  pause.addEventListener('click', () => { enPause = !enPause; pause.textContent = enPause ? 'Reprendre' : 'Mettre en pause'; regler(); });
  bloc.querySelector('input').checked = true; // le navigateur peut restaurer un ancien choix

  const mesurer = () => {
    const l = toile.clientWidth, h = toile.clientHeight, dpr = Math.min(2, devicePixelRatio || 1);
    if (!l || (l === W && h === H)) return;
    W = l; H = h; R = H * 0.33; C = H * 0.4; porte = W * 0.4;
    toile.width = W * dpr; toile.height = H * dpr; g.setTransform(dpr, 0, 0, dpr, 0, 0);
    dessiner();
  };
  colorer();
  new ResizeObserver(mesurer).observe(toile);
  new MutationObserver(() => { colorer(); if (W) dessiner(); }).observe(document.documentElement, { attributes: true, attributeFilter: ['class'] });
  new IntersectionObserver((v) => { visible = v[0].isIntersecting; regler(); }).observe(toile);
})();
