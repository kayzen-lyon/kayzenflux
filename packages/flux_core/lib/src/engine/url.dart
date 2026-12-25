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
];

bool isPrivateHost(String host) {
  final h = host.endsWith('.') ? host.substring(0, host.length - 1) : host;
  if (_privateHosts.any((re) => re.hasMatch(h))) return true;
  if (h.contains(':')) return _isPrivateIpv6(h.replaceAll(RegExp(r'^\[|\]$'), ''));
  return false;
}

/// Une IPv6 a plusieurs écritures (`::1`, `0:0:0:0:0:0:0:1`) : on compare ses 16 octets.
bool _isPrivateIpv6(String host) {
  final List<int> b;
  try {
    b = Uri.parseIPv6Address(host.split('%').first);
  } on FormatException {
    return true;
  }
  bool zeros(int from, int to) => b.sublist(from, to).every((x) => x == 0);
  bool v4(int at) => isPrivateHost(b.sublist(at, at + 4).join('.'));
  // Adresse nulle, boucle locale et anciennes IPv4 compatibles.
  if (zeros(0, 12)) return zeros(12, 15) || v4(12);
  // IPv4 déguisée : ::ffff:a.b.c.d, NAT64 et 6to4.
  if (zeros(0, 10) && b[10] == 255 && b[11] == 255) return v4(12);
  if (b[0] == 0 && b[1] == 0x64 && b[2] == 0xff && b[3] == 0x9b) return v4(12);
  if (b[0] == 0x20 && b[1] == 0x02) return v4(2);
  // Réseau local (fc00::/7), lien local (fe80::/10) et multidiffusion.
  return (b[0] & 0xfe) == 0xfc || (b[0] == 0xfe && (b[1] & 0xc0) == 0x80) || b[0] == 0xff;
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

/// Adresse à montrer, copier ou enregistrer : sans la note interne que yt-dlp glisse après « # ».
String publicUrl(String url) => url.split('#__youtubedl_smuggle=').first;
