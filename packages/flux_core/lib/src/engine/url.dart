/// Validation des adresses avant tout appel au moteur : http(s) seulement, sans
/// identifiants, et jamais vers une adresse locale ou privée (sauf mode test).
sealed class UrlCheck {
  const UrlCheck();
}

final class UrlOk extends UrlCheck {
  const UrlOk(this.url, this.host);
  final String url;
  final String host;
}

final class UrlRefused extends UrlCheck {
  const UrlRefused(this.reason);
  final String reason;
}

const _maxUrlLength = 2048;

final _privateHosts = <RegExp>[
  RegExp(r'^localhost$', caseSensitive: false),
  RegExp(r'\.localhost$', caseSensitive: false),
  RegExp(r'^127\.'),
  RegExp(r'^10\.'),
  RegExp(r'^192\.168\.'),
  RegExp(r'^172\.(1[6-9]|2\d|3[01])\.'),
  RegExp(r'^169\.254\.'),
  RegExp(r'^0\.'),
  RegExp(r'^\[?::1?\]?$'),
  RegExp(r'^\[?f[cd][0-9a-f]{2}:', caseSensitive: false),
  RegExp(r'^\[?fe80:', caseSensitive: false),
];

bool isPrivateHost(String host) {
  final h = host.endsWith('.') ? host.substring(0, host.length - 1) : host;
  if (_privateHosts.any((re) => re.hasMatch(h))) return true;
  // IPv4 déguisée en IPv6 (::ffff:127.0.0.1 ou ::ffff:7f00:1).
  final mapped = RegExp(r'^\[?::ffff:(.+?)\]?$', caseSensitive: false).firstMatch(h)?.group(1);
  if (mapped == null) return false;
  final hex = RegExp(r'^([0-9a-f]{1,4}):([0-9a-f]{1,4})$', caseSensitive: false).firstMatch(mapped);
  if (hex == null) return isPrivateHost(mapped);
  final hi = int.parse(hex.group(1)!, radix: 16), lo = int.parse(hex.group(2)!, radix: 16);
  return isPrivateHost('${hi >> 8}.${hi & 255}.${lo >> 8}.${lo & 255}');
}

/// Écritures détournées d'une IPv4 (2130706433, 0x7f.1, 0177.0.0.1), comme les lit un navigateur.
/// Renvoie la forme a.b.c.d, `host` tel quel si ce n'est pas un nombre, ou null si elle est invalide.
String? normalizeIpv4(String host) {
  final parts = (host.endsWith('.') ? host.substring(0, host.length - 1) : host).split('.');
  final numeric = RegExp(r'^(0x[0-9a-f]*|\d+)$', caseSensitive: false);
  if (parts.isEmpty || !numeric.hasMatch(parts.last)) return host;
  if (parts.length > 4) return null;
  final values = <int>[];
  for (final p in parts) {
    if (!numeric.hasMatch(p)) return null;
    final lower = p.toLowerCase();
    final v = lower.startsWith('0x')
        ? (lower.length == 2 ? 0 : int.tryParse(lower.substring(2), radix: 16))
        : (p.length > 1 && p.startsWith('0') ? int.tryParse(p, radix: 8) : int.tryParse(p));
    if (v == null) return null;
    values.add(v);
  }
  final last = values.removeLast();
  if (values.any((v) => v > 255)) return null;
  var max = 1;
  for (var i = 0; i < 4 - values.length; i++) {
    max *= 256;
  }
  if (last >= max) return null;
  var address = last;
  for (var i = 0; i < values.length; i++) {
    address += values[i] << (8 * (3 - i));
  }
  return [24, 16, 8, 0].map((s) => (address >> s) & 255).join('.');
}

UrlCheck validateUrl(String? input, {bool allowLocal = false}) {
  final raw = (input ?? '').trim();
  if (raw.isEmpty) return const UrlRefused('URL vide.');
  if (raw.length > _maxUrlLength) return const UrlRefused('URL trop longue.');
  if (raw.startsWith('-')) return const UrlRefused('URL invalide.');
  final uri = Uri.tryParse(raw);
  if (uri == null || !uri.hasScheme) return const UrlRefused("Ce texte n'est pas une URL valide.");
  if (!uri.isScheme('http') && !uri.isScheme('https')) {
    return const UrlRefused('Seules les adresses http et https sont acceptées.');
  }
  if (uri.userInfo.isNotEmpty || uri.authority.contains('@')) {
    return const UrlRefused('Les URL contenant des identifiants sont refusées.');
  }
  if (uri.host.isEmpty) return const UrlRefused('Hôte manquant.');
  final host = normalizeIpv4(uri.host);
  if (host == null || host.contains('%') || RegExp(r'[\s\\<>"|^]').hasMatch(host)) {
    return const UrlRefused("Ce texte n'est pas une URL valide.");
  }
  if (!allowLocal && isPrivateHost(host)) {
    return const UrlRefused('Les adresses locales ou privées sont refusées.');
  }
  final normalized = uri.replace(host: host, path: uri.path.isEmpty ? '/' : uri.path);
  return UrlOk(normalized.toString(), host);
}

/// Premier lien http(s) d'un texte collé, ou null.
String? firstUrlIn(String text) {
  final m = RegExp(r'https?://[^\s<>"]+', caseSensitive: false).firstMatch(text);
  return m?.group(0)?.replaceFirst(RegExp(r'[),.;!\]]+$'), '');
}

/// Nom de site affichable : l'adresse remplace le « Generic » de yt-dlp pour les fichiers directs.
String siteName(String site, String? url) {
  if (site.isNotEmpty && site.toLowerCase() != 'generic') return site;
  final host = Uri.tryParse((url ?? '').trim())?.host ?? '';
  return host.replaceFirst(RegExp(r'^www\.'), '');
}
