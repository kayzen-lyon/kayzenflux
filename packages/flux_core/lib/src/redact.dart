/// Retire adresses, chemins et identifiants d'un message avant de le journaliser.
String redact(Object? message) {
  final s = '$message'
      .replaceAll(RegExp(r'\b[a-z][\w+.-]*://\S+', caseSensitive: false), '[url]')
      .replaceAll(RegExp(r'\b[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\b', caseSensitive: false), '[id]')
      .replaceAll(RegExp(r'''(?:[A-Za-z]:\\|\\\\)[^"'\n:*?<>|]+'''), '[chemin]')
      .replaceAll(RegExp(r'/(?:[^\s/\\]+/)+[^\s/\\]*'), '[chemin]');
  return s.length > 300 ? s.substring(0, 300) : s;
}
