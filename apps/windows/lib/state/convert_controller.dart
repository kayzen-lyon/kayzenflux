import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flux_core/flux_core.dart';
import 'package:path/path.dart' as p;

import '../services/engine_service.dart';
import '../services/queue_service.dart';

final class ConvertFile {
  const ConvertFile(this.path, {this.probe, this.error, this.bytes = 0});
  final String path;
  final MediaProbe? probe;
  final String? error;
  final int bytes;
  String get name => p.basename(path);
}

/// Fichiers locaux à convertir.
final class ConvertController extends ChangeNotifier {
  ConvertController(this._engine, this._queue);
  final EngineService _engine;
  final QueueService _queue;

  List<ConvertFile> files = const [];
  ConvertTarget target = ConvertTarget.mp3;

  Future<void> add(List<String> paths) async {
    final fresh = [for (final f in paths) if (files.every((x) => x.path.toLowerCase() != f.toLowerCase()) && FileSystemEntity.isFileSync(f)) f];
    files = [...files, for (final f in fresh) ConvertFile(f)];
    notifyListeners();
    for (final f in fresh) {
      ConvertFile read;
      try {
        final probe = await _engine.probe(f);
        read = ConvertFile(f, probe: probe, bytes: await File(f).length(), error: probe.encrypted ? 'Ce fichier est protégé (DRM). KAYZEN Flux ne convertit jamais de contenu chiffré.' : null);
      } on FluxException catch (e) {
        read = ConvertFile(f, error: e.message);
      } catch (_) {
        read = ConvertFile(f, error: 'Ce fichier n’est pas lisible.');
      }
      files = [for (final x in files) x.path == f ? read : x];
      if (files.length == 1 && read.probe?.hasVideo == true && target.isAudio && read.probe!.hasAudio == false) target = ConvertTarget.mp4;
      notifyListeners();
    }
  }

  void choose(ConvertTarget t) {
    target = t;
    notifyListeners();
  }

  void remove(ConvertFile f) {
    files = [for (final x in files) if (x.path != f.path) x];
    notifyListeners();
  }

  void clear() {
    files = const [];
    notifyListeners();
  }

  /// Raison pour laquelle un fichier ne peut pas être converti vers le format choisi.
  String? refusal(ConvertFile f) {
    if (f.error != null) return f.error;
    final probe = f.probe;
    if (probe == null) return null;
    if (target.isAudio && !probe.hasAudio) return 'Ce fichier ne contient pas de son.';
    if (!target.isAudio && !probe.hasVideo) return 'Ce fichier ne contient pas de vidéo.';
    return null;
  }

  List<ConvertFile> get ready => [for (final f in files) if (f.probe != null && refusal(f) == null) f];

  int start() {
    final list = ready;
    for (final f in list) {
      _queue.enqueueConversion(f.path, target, durationSec: f.probe!.durationSec);
    }
    files = [for (final f in files) if (!list.contains(f)) f];
    notifyListeners();
    return list.length;
  }
}
