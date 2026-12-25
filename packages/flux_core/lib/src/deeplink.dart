/// Lien envoyé par l'extension : `kayzenflux://add?url=…`.
/// Renvoie l'adresse à analyser, ou null. L'application préremplit seulement :
/// l'utilisateur choisit toujours le format et lance lui-même le téléchargement.
String? parseDeepLink(String raw) {
  if (raw.length > 4096) return null;
  final link = Uri.tryParse(raw);
  if (link == null || !link.isScheme('kayzenflux')) return null;
  final action = (link.host.isNotEmpty ? link.host : link.path.replaceFirst(RegExp('^/+'), '')).replaceFirst(RegExp(r'/+$'), '');
  if (action != 'add') return null;
  final String? target;
  try {
    target = link.queryParameters['url'];
  } catch (_) {
    return null; // encodage invalide
  }
  final u = Uri.tryParse(target ?? '');
  if (u == null || u.host.isEmpty || !(u.isScheme('http') || u.isScheme('https')) || u.userInfo.isNotEmpty) return null;
  return u.toString();
}
