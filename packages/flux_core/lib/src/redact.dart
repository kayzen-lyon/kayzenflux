/// Retire adresses, chemins et identifiants d'un message avant de le journaliser.
String redact(Object? message) {
  final s = '$message'
      .replaceAll(RegExp(r'\b[a-z][\w+.-]*://\S+', caseSensitive: false), '[url]')
      .replaceAll(RegExp(r'\b[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\b', caseSensitive: false), '[id]')
      // Une apostrophe dans un nom (« L'été.mp4 ») ne termine pas le chemin ; un guillemet fermant, si.
      .replaceAll(RegExp(r'''(?:[A-Za-z]:\\|\\\\)(?:[^"'\n:*?<>|]|'(?=[^\s),;:'"]))+'''), '[chemin]')
      // « [site] identifiant: message » : l'identifiant suffirait à retrouver la vidéo.
      .replaceAllMapped(RegExp(r'(\[[\w:+.-]+\]) \S+:'), (m) => '${m[1]} [id]:')
      .replaceAll(RegExp(r'/(?:[^\s/\\]+/)+[^\s/\\]*'), '[chemin]');
  return s.length > 300 ? s.substring(0, 300) : s;
}
