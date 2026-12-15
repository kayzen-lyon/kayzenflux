/*
 * Applique le thème et les réglages d'accessibilité AVANT le premier rendu
 * (script synchrone dans <head>, compatible avec la CSP « script-src 'self' »,
 * sans flash). Thème clair par défaut, jamais celui du système : seul un choix
 * explicite du visiteur est mémorisé. Clés partagées avec assets/site.js.
 */
(function () {
  var root = document.documentElement;
  var theme = 'light';
  try {
    var saved = localStorage.getItem('kayzen-flux-theme');
    if (saved === 'dark' || saved === 'light') theme = saved;
  } catch (e) { /* stockage indisponible (navigation privée) */ }
  root.classList.add(theme);
  root.style.colorScheme = theme;

  try {
    var a = JSON.parse(localStorage.getItem('kayzen-flux-a11y') || 'null');
    if (a && typeof a === 'object') {
      var tailles = ['100%', '112%', '125%'];
      if (a.fontSize === 1 || a.fontSize === 2) root.style.fontSize = tailles[a.fontSize];
      if (a.highContrast === true) root.classList.add('high-contrast');
      if (a.dyslexicFont === true) root.classList.add('dyslexic-font');
      if (a.oled === true) root.classList.add('oled');
    }
  } catch (e) { /* réglages illisibles : valeurs par défaut */ }
})();
