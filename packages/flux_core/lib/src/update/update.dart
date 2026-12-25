import 'package:yaml/yaml.dart';

import '../engine/errors.dart';

const updateFeedUrl = 'https://flux.kayzen-lyon.com/updates/';
const updateInterval = Duration(hours: 6);

enum UpdateStatus { unavailable, idle, checking, upToDate, available, downloading, downloaded, error }

final class UpdateState {
  const UpdateState({this.status = UpdateStatus.idle, required this.currentVersion, this.version, this.percent, this.lastCheck, this.message});
  final UpdateStatus status;
  final String currentVersion;
  final String? version;
  final int? percent;
  final DateTime? lastCheck;
  final String? message;

  /// Une mise à jour prête n'est jamais oubliée par une vérification suivante.
  UpdateState next(UpdateStatus s, {String? version, int? percent, DateTime? at, String? message}) {
    if (status == UpdateStatus.unavailable || (status == UpdateStatus.downloaded && s != UpdateStatus.downloaded)) return this;
    return UpdateState(
      status: s,
      currentVersion: currentVersion,
      version: version ?? this.version,
      percent: percent?.clamp(0, 100),
      lastCheck: at ?? lastCheck,
      message: message,
    );
  }
}

/// Contenu utile de `latest.yml`.
final class UpdateManifest {
  const UpdateManifest({required this.version, required this.url, required this.sha512, required this.size});
  final String version;
  final Uri url;
  final String sha512;
  final int? size;
}

final _version = RegExp(r'^(\d+)\.(\d+)\.(\d+)(-[\w.]+)?$');

/// Lit `latest.yml` (Windows), `macos.yml` ou `latest-linux.yml`. Tout écart (version, https, hôte, empreinte) fait échouer la mise à jour.
UpdateManifest parseManifest(String text, {String base = updateFeedUrl, String extension = '.exe'}) {
  Never bad() => throw const FluxException('update', 'Fichier de mise à jour invalide.');
  final Object? doc;
  try {
    doc = loadYaml(text);
  } catch (_) {
    bad();
  }
  if (doc is! Map) bad();
  final files = doc['files'];
  final file = files is List && files.isNotEmpty && files.first is Map ? files.first as Map : null;
  final version = doc['version'], path = file?['url'] ?? doc['path'], sha = file?['sha512'] ?? doc['sha512'], size = file?['size'];
  if (version is! String || !_version.hasMatch(version) || path is! String || sha is! String) bad();
  if (!RegExp(r'^[A-Za-z0-9+/]{86}==$').hasMatch(sha)) bad();
  final root = Uri.parse(base), url = Uri.tryParse(path);
  if (url == null) bad();
  final full = root.resolveUri(url);
  if (!full.isScheme('https') || full.host != root.host || full.userInfo.isNotEmpty || !full.path.toLowerCase().endsWith(extension.toLowerCase())) bad();
  return UpdateManifest(version: version, url: full, sha512: sha, size: size is int && size > 0 ? size : null);
}

/// Vrai si `candidate` est une version stable plus récente. Une préversion n'est jamais proposée.
bool isNewer(String candidate, String current) {
  final a = _version.firstMatch(candidate), b = _version.firstMatch(current);
  if (a == null || b == null || a.group(4) != null) return false;
  for (var i = 1; i <= 3; i++) {
    final d = int.parse(a.group(i)!) - int.parse(b.group(i)!);
    if (d != 0) return d > 0;
  }
  return b.group(4) != null;
}
