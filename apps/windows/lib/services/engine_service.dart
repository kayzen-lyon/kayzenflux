import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flux_core/flux_core.dart';
import 'package:path/path.dart' as p;

import 'json_files.dart';
import 'system.dart';
import 'paths.dart';
import 'process_runner.dart';

enum EngineState { checking, ready, missing, modified, failed }

final class EngineStatus {
  const EngineStatus({this.state = EngineState.checking, this.ytdlp, this.ffmpeg, this.updating = false});
  final EngineState state;
  final String? ytdlp;
  final String? ffmpeg;
  final bool updating;

  EngineStatus copyWith({EngineState? state, String? ytdlp, String? ffmpeg, bool? updating}) =>
      EngineStatus(state: state ?? this.state, ytdlp: ytdlp ?? this.ytdlp, ffmpeg: ffmpeg ?? this.ffmpeg, updating: updating ?? this.updating);
}

const _failed = FluxException('engine_busy', 'Le moteur n’a pas pu être préparé : un antivirus ou un autre programme retient peut-être un fichier. Réessayez dans un instant.');
const _damaged = FluxException('engine', 'Les composants intégrés sont absents ou ont été modifiés. Réinstallez KAYZEN Flux depuis le site officiel.');

/// Contrôle les empreintes à part, sans bloquer l'affichage. Fonction séparée : le calcul isolé
/// emporte tout ce qui l'entoure, et le service lui-même ne peut pas être transmis.
Future<bool> _intact(String dir, Map<String, String> files) => Isolate.run(() async {
      for (final MapEntry(key: name, value: hash) in files.entries) {
        final f = File(p.join(dir, name));
        if (!await f.exists() || '${await sha256.bind(f.openRead()).first}' != hash) return false;
      }
      return true;
    });

/// Hors de Windows, seul le contenu est copié, puis le droit d'exécution est donné.
Future<File> _copyProgram(File from, String to) async {
  if (Sys.windows) return from.copy(to);
  await from.openRead().pipe(File(to).openWrite());
  if ((await Process.run('/bin/chmod', ['755', to])).exitCode != 0) throw FileSystemException('chmod', to);
  return File(to);
}

/// Outils livrés : contrôle, copie de yt-dlp, informations sur un lien et mise à jour du moteur.
final class EngineService {
  EngineService(this.paths, {this.log});
  final AppPaths paths;
  final void Function(Object?)? log;
  final ValueNotifier<EngineStatus> status = ValueNotifier(const EngineStatus());
  Future<void>? _ready;

  /// Prépare les outils sans retarder l'affichage. Les tâches attendent la fin du contrôle.
  /// Un échec passager (fichier retenu) n'est pas mémorisé : l'appel suivant recommence.
  Future<void> prepare() => _ready ??= _prepare().catchError((Object e) {
        log?.call(e);
        _ready = null;
        status.value = status.value.copyWith(state: EngineState.failed);
      });

  Future<void> ensureReady() async {
    await prepare();
    if (status.value.state == EngineState.failed) throw _failed;
    if (status.value.state != EngineState.ready) throw _damaged;
  }

  Future<void> _prepare() async {
    if (status.value.state == EngineState.failed) status.value = status.value.copyWith(state: EngineState.checking);
    final manifest = File(p.join(paths.shippedBin, 'manifest.json'));
    if (!await manifest.exists()) {
      status.value = status.value.copyWith(state: EngineState.missing);
      return;
    }
    final Map<String, Object?> data;
    try {
      data = (jsonDecode(await manifest.readAsString()) as Map).cast();
    } catch (_) {
      status.value = status.value.copyWith(state: EngineState.modified);
      return;
    }
    final files = (data['files'] as Map).cast<String, String>();
    final dir = paths.shippedBin;
    if (!await _intact(dir, files)) {
      status.value = status.value.copyWith(state: EngineState.modified);
      return;
    }
    final shipped = File(p.join(dir, Sys.exe('yt-dlp'))), mine = File(paths.ytdlp);
    var version = await mine.exists() ? await _version() : null;
    final shippedVersion = data['ytdlpVersion'] as String?;
    if (version == null || (shippedVersion != null && shippedVersion.compareTo(version) > 0)) {
      try {
        await mine.parent.create(recursive: true);
        final tmp = await insist(() => _copyProgram(shipped, '${mine.path}.tmp'));
        await insist(() => tmp.rename(mine.path));
        version = await _version();
      } on FileSystemException {
        // L'ancienne version est retenue mais fonctionne : on la garde, le remplacement attendra.
        if (version == null) rethrow;
      }
    }
    status.value = EngineStatus(state: version == null ? EngineState.modified : EngineState.ready, ytdlp: version, ffmpeg: data['ffmpegVersion'] as String?);
  }

  Future<String?> _version() async {
    final r = await capture(paths.ytdlp, ['--ignore-config', '--version'], timeout: const Duration(seconds: 40));
    final v = r.out.trim();
    return r.code == 0 && RegExp(r'^\d{4}\.\d').hasMatch(v) ? v : null;
  }

  Future<MediaInfo> fetchInfo(String url, {bool playlist = false, String? referer}) async {
    final args = buildInfoArgs(url, playlist: playlist, allowLocal: paths.allowLocal, denoPath: paths.deno, referer: referer);
    await ensureReady();
    final r = await capture(paths.ytdlp, args, timeout: const Duration(seconds: 90));
    if (r.code != 0) throw _failure(r.err);
    final info = parseInfoJson(r.out);
    if (info.drm) throw FluxException('drm', classifyEngineError('drm').message);
    return info;
  }

  /// Page reçue par le moteur, telle quelle. `supported` : il y a reconnu un média.
  Future<({String html, String url, bool supported})> fetchPage(String url, {String? referer}) async {
    final args = buildPageArgs(url, allowLocal: paths.allowLocal, denoPath: paths.deno, referer: referer);
    await ensureReady();
    final r = await capture(paths.ytdlp, args, timeout: const Duration(seconds: 60));
    final page = await Isolate.run(() => parseDumpedPage(r.out));
    return (html: page?.html ?? '', url: page?.url ?? url, supported: r.code == 0);
  }

  Future<Feed> fetchFeed(String url, {int limit = 15}) async {
    await ensureReady();
    final r = await capture(paths.ytdlp, buildFeedArgs(url, limit, denoPath: paths.deno), timeout: const Duration(seconds: 120));
    if (r.code != 0) throw const FluxException('feed', 'Impossible de lire cette chaîne ou ce flux.');
    try {
      return safeFeed(parseFeed(jsonDecode(r.out)));
    } on FormatException {
      throw const FluxException('feed', 'Réponse du flux illisible.');
    }
  }

  /// Ne garde que les liens publics d'un flux.
  Feed safeFeed(Feed f) => Feed(f.title, [for (final e in f.entries) if (validateUrl(e.url, allowLocal: paths.allowLocal) is UrlOk) e], channelId: f.channelId);

  FluxException _failure(String stderr) {
    final last = LineSplitter.split(stderr).where((l) => l.startsWith('ERROR')).lastOrNull ?? stderr;
    final e = classifyEngineError(last);
    return FluxException(e.code.name, e.message);
  }

  Future<MediaProbe> probe(String path) async {
    await ensureReady();
    final r = await capture(paths.ffprobe, buildProbeArgs(path), timeout: const Duration(seconds: 40));
    if (r.code != 0) throw const FluxException('bad_media', 'Ce fichier n’est pas un média lisible.');
    return parseProbe(r.out);
  }

  /// Met yt-dlp à jour depuis sa source officielle. Renvoie le message à afficher.
  Future<String> update() async {
    await ensureReady();
    if (status.value.updating) throw const FluxException('busy', 'Une mise à jour du moteur est déjà en cours.');
    final before = status.value.ytdlp;
    status.value = status.value.copyWith(updating: true);
    try {
      final r = await capture(paths.ytdlp, ['--ignore-config', '-U'], timeout: const Duration(minutes: 5));
      final now = await _version();
      if (r.code != 0 || now == null) throw const FluxException('update', 'La mise à jour du moteur a échoué. Vérifiez votre connexion, puis réessayez.');
      status.value = status.value.copyWith(ytdlp: now);
      return now == before ? 'Le moteur est déjà à jour ($now).' : 'Moteur mis à jour : $now.';
    } finally {
      status.value = status.value.copyWith(updating: false);
    }
  }
}
