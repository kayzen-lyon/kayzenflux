/* Page Confidentialité : bouton de refus des statistiques de fréquentation (Sillage). */
document.addEventListener('DOMContentLoaded', () => {
  const zone = document.getElementById('mesure');
  if (!zone) return;
  const etat = zone.querySelector('[role="status"]');
  const bouton = zone.querySelector('button');
  const afficher = () => {
    const s = window.sillage;
    if (navigator.globalPrivacyControl || !s) {
      etat.textContent = s
        ? 'Votre navigateur envoie le signal Global Privacy Control : vos visites ne sont pas mesurées.'
        : 'La mesure n’est pas chargée dans ce navigateur : cette visite n’est pas comptée.';
      bouton.hidden = true;
      return;
    }
    etat.textContent = s.refuse
      ? 'Vous avez refusé les statistiques dans ce navigateur : vos visites ne sont pas mesurées.'
      : 'Les statistiques sont acceptées par défaut dans ce navigateur.';
    bouton.textContent = s.refuse ? 'Accepter de nouveau les statistiques' : 'Refuser les statistiques';
    bouton.hidden = false;
  };
  bouton.addEventListener('click', () => {
    if (window.sillage.refuse) window.sillage.accepter();
    else window.sillage.refuser();
    afficher();
  });
  // Le script de mesure est chargé en différé : on attend la fin du chargement.
  if (document.readyState === 'complete') afficher();
  else window.addEventListener('load', afficher);
});
