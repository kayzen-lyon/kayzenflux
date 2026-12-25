import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flux_core/flux_core.dart';
import 'package:path/path.dart' as p;

import 'appimage.dart';
import 'paths.dart';
import 'system.dart';

/// Mise à jour de l'application. Rien n'est contacté sans l'accord de l'utilisateur.
final class UpdateService {
  UpdateService(this.paths, {this.feed = updateFeedUrl, this.clientFactory = HttpClient.new, bool? installs})
      : installs = installs ?? (Sys.windows || appImage != null),
        state = ValueNotifier(UpdateState(currentVersion: paths.version, status: paths.updatesDisabled ? UpdateStatus.unavailable : UpdateStatus.idle));

  final AppPaths paths;
  final String feed;
  final HttpClient Function() clientFactory;
  final ValueNotifier<UpdateState> state;

  /// Vrai si l'application se remplace elle-même. Sinon (macOS sans signature, paquet .deb), elle
  /// annonce la version et mène à la page de téléchargement.
  final bool installs;

  /// Annonce de version et type de fichier propres au système.
  static final release = Sys.windows ? (feed: 'latest.yml', extension: '.exe') : Sys.mac ? (feed: 'macos.yml', extension: '.dmg') : (feed: 'latest-linux.yml', extension: '.AppImage');
  Timer? _timer;
  bool _busy = false;
  String? _installer;
  String? _sha512;

  /// Suit le choix de l'utilisateur : vérification maintenant, puis toutes les 6 heures.
  void setConsent(bool? consent) {
    if (consent != true || state.value.status == UpdateStatus.unavailable) {
      _timer?.cancel();
      _timer = null;
    } else if (_timer == null) {
      _timer = Timer.periodic(updateInterval, (_) => unawaited(check()));
      unawaited(check());
    }
  }

  Future<void> check() async {
    if (_busy || const {UpdateStatus.unavailable, UpdateStatus.downloaded}.contains(state.value.status)) return;
    _busy = true;
    state.value = state.value.next(UpdateStatus.checking);
    final client = clientFactory()..connectionTimeout = const Duration(seconds: 20);
    try {
      final m = parseManifest(await _text(client, Uri.parse(feed).resolve(release.feed)), base: feed, extension: release.extension);
      if (!isNewer(m.version, paths.version)) {
        state.value = state.value.next(UpdateStatus.upToDate, at: DateTime.now());
        return;
      }
      if (!installs) {
        state.value = state.value.next(UpdateStatus.available, version: m.version, at: DateTime.now());
        return;
      }
      state.value = state.value.next(UpdateStatus.downloading, version: m.version, percent: 0, at: DateTime.now());
      _installer = await _download(client, m);
      _sha512 = m.sha512;
      state.value = state.value.next(UpdateStatus.downloaded, version: m.version);
    } catch (_) {
      state.value = state.value.next(UpdateStatus.error, at: DateTime.now(), message: 'La vérification a échoué. Nouvel essai plus tard.');
    } finally {
      client.close(force: true);
      _busy = false;
    }
  }

  Future<String> _text(HttpClient client, Uri uri) async {
    final res = await (await client.getUrl(uri)).close().timeout(const Duration(seconds: 30));
    if (res.statusCode != 200) throw const HttpException('latest.yml');
    final b = BytesBuilder();
    await for (final c in res) {
      b.add(c);
      if (b.length > 64 * 1024) throw const HttpException('latest.yml');
    }
    return utf8.decode(b.takeBytes());
  }

  Future<String> _download(HttpClient client, UpdateManifest m) async {
    final dir = Directory(paths.updates);
    if (await dir.exists()) await dir.delete(recursive: true);
    await dir.create(recursive: true);
    final file = File(p.join(dir.path, 'kayzen-flux-${m.version}${release.extension}')), part = File('${file.path}.part');
    final req = await client.getUrl(m.url);
    final res = await req.close();
    // Une redirection vers l'hébergeur reste acceptée si elle est en https ; l'empreinte décide de toute façon.
    if (res.statusCode != 200 || res.redirects.any((r) => r.location.hasScheme && !r.location.isScheme('https'))) throw const HttpException('installeur');
    final max = m.size ?? 600 * 1024 * 1024;
    final digest = _Sink(), hash = sha512.startChunkedConversion(digest);
    final out = part.openWrite();
    var received = 0, shown = 0;
    try {
      await for (final c in res.timeout(const Duration(seconds: 60))) {
        received += c.length;
        if (received > max) throw const HttpException('taille');
        hash.add(c);
        out.add(c);
        if (received - shown > 2 << 20) {
          shown = received;
          await out.flush();
          state.value = state.value.next(UpdateStatus.downloading, percent: (received * 100 / max).round());
        }
      }
    } finally {
      await out.close();
    }
    hash.close();
    if ((m.size != null && received != m.size) || base64Encode(digest.value!.bytes) != m.sha512) {
      await part.delete();
      throw const HttpException('empreinte');
    }
    await part.rename(file.path);
    return file.path;
  }

  /// Contrôle à nouveau l'installeur : il a pu attendre des jours, ou être retiré par un antivirus.
  /// À appeler avant d'arrêter la file.
  Future<bool> verify() async {
    final exe = _installer;
    if (exe == null || state.value.status != UpdateStatus.downloaded) return false;
    try {
      if (base64Encode((await sha512.bind(File(exe).openRead()).first).bytes) == _sha512) return true;
    } on FileSystemException {
      // Traité comme un installeur absent.
    }
    _installer = null;
    state.value = UpdateState(status: UpdateStatus.error, currentVersion: paths.version, lastCheck: DateTime.now(), message: 'L’installeur téléchargé a disparu ou a changé. Relancez la vérification.');
    return false;
  }

  /// Lance l'installeur ; l'application doit se fermer juste après. `restart` la rouvre à la fin.
  Future<bool> install({required bool restart}) async {
    final exe = _installer;
    if (exe == null || !await verify()) return false;
    if (appImage case final current? when Sys.linux) return _replaceAppImage(exe, current, restart);
    await Process.start(exe, ['--updated', if (restart) '--force-run' else '/S'], mode: ProcessStartMode.detached);
    return true;
  }

  /// Remplace le fichier AppImage. L'ancien reste utilisable jusqu'au renommage, qui est immédiat.
  Future<bool> _replaceAppImage(String fresh, String current, bool restart) async {
    final part = File('$current.nouveau');
    try {
      await File(fresh).copy(part.path);
      if ((await Process.run('/bin/chmod', ['755', part.path])).exitCode != 0) throw FileSystemException('chmod', part.path);
      await part.rename(current);
    } on FileSystemException {
      if (await part.exists()) await part.delete();
      return false;
    }
    await Directory(paths.updates).delete(recursive: true).catchError((_) => Directory(paths.updates));
    // La nouvelle version attend la fin de celle-ci : une seule fenêtre peut être ouverte.
    if (restart) await Process.start('/bin/sh', ['-c', r'while kill -0 "$1" 2>/dev/null; do sleep 0.2; done; exec "$0"', current, '$pid'], mode: ProcessStartMode.detached);
    return true;
  }

  void dispose() => _timer?.cancel();
}

final class _Sink implements Sink<Digest> {
  Digest? value;
  @override
  void add(Digest data) => value = data;
  @override
  void close() {}
}
