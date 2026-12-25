import 'dart:async';
import 'dart:convert';
import 'dart:ffi' show Abi;
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flux_core/flux_core.dart';
import 'package:path/path.dart' as p;

import 'json_files.dart';
import 'process_runner.dart';
import 'system.dart';

/// Annulation partagée entre les étapes d'une tâche locale.
final class Cancellation {
  bool _done = false;
  final _actions = <void Function()>[];
  bool get isCancelled => _done;

  void cancel() {
    if (_done) return;
    _done = true;
    for (final a in _actions.toList()) {
      a();
    }
  }

  void onCancel(void Function() action) => _done ? action() : _actions.add(action);
}

typedef InstallProgress = ({String target, String step, int received, int total});

final class WhisperStatus {
  const WhisperStatus({this.engine = false, this.models = const {}, this.installing, this.error});
  final bool engine;
  final Set<WhisperModel> models;
  final InstallProgress? installing;
  final String? error;
  bool get ready => engine && models.isNotEmpty;
}

/// Transcription sur cet ordinateur avec whisper.cpp. Le moteur et les modèles viennent de leurs
/// sources officielles, à la demande, et leur empreinte SHA-256 est contrôlée.
final class WhisperService {
  WhisperService({required String dataDir, required this.ffmpeg, WhisperAsset? engineAsset, this.shippedEngine}) : engineAsset = engineAsset ?? whisperEngines[_platform], root = p.join(dataDir, 'whisper');

  static final _platform = '${Platform.operatingSystem}-${Abi.current().toString().split('_').last}';
  static const engineTarget = 'engine';
  final String root;
  final String ffmpeg;

  /// Moteur à télécharger, ou null si ce système n'en a pas d'officiel.
  final WhisperAsset? engineAsset;

  /// Moteur livré avec l'application.
  final String? shippedEngine;
  late final bool shipped = shippedEngine != null && File(shippedEngine!).existsSync();
  final ValueNotifier<WhisperStatus> status = ValueNotifier(const WhisperStatus());
  Map<String, Object?> _state = const {};
  Cancellation? _install;
  Future<void> _chain = Future.value();

  Future<void> load() async {
    try {
      final raw = jsonDecode(await File(p.join(root, 'state.json')).readAsString());
      if (raw is Map) _state = raw.cast();
    } catch (_) {
      _state = const {};
    }
    // Restes d'une transcription interrompue.
    final tmp = Directory(p.join(root, 'tmp'));
    if (await tmp.exists()) await tmp.delete(recursive: true).catchError((_) => tmp);
    await _refresh();
  }

  /// Sous Linux, le moteur officiel cherche ses bibliothèques à côté de lui.
  static Map<String, String> _libraries(String binary) => Sys.linux ? {'LD_LIBRARY_PATH': p.dirname(binary)} : const {};

  String _modelPath(WhisperModel m) => p.join(root, 'models', m.asset.file);

  String? get _binary {
    if (shipped) return shippedEngine;
    final e = _state['engine'], engineAsset = this.engineAsset;
    if (engineAsset == null || e is! Map || e['sha256'] != engineAsset.sha256 || e['binary'] is! String) return null;
    final path = p.normalize(p.join(root, 'engine', e['binary'] as String));
    return p.isWithin(p.join(root, 'engine'), path) && File(path).existsSync() ? path : null;
  }

  Future<void> _refresh({InstallProgress? installing, String? error}) async {
    final models = <WhisperModel>{
      for (final m in WhisperModel.values)
        if (File(_modelPath(m)) case final f when f.existsSync() && f.lengthSync() == m.asset.bytes) m,
    };
    status.value = WhisperStatus(engine: _binary != null, models: models, installing: installing, error: error);
  }

  void _progress(String target, String step, int received, int total) =>
      status.value = WhisperStatus(engine: status.value.engine, models: status.value.models, installing: (target: target, step: step, received: received, total: total));

  /// Installe le moteur ou un modèle. L'interface a déjà affiché la taille et reçu l'accord.
  Future<void> install(String target) async {
    if (_install != null) throw transcriptionError('busy');
    final cancel = _install = Cancellation();
    String? error;
    try {
      final model = WhisperModel.tryParse(target);
      model == null ? await _installEngine(cancel) : await _installModel(model, cancel);
    } on FluxException catch (e) {
      error = cancel.isCancelled ? null : e.message;
    } catch (_) {
      error = cancel.isCancelled ? null : transcriptionMessages['download_failed'];
    } finally {
      _install = null;
      await _refresh(error: error);
    }
  }

  void cancelInstall() => _install?.cancel();

  Future<void> uninstall(String target) async {
    if (_install != null) throw transcriptionError('busy');
    final model = WhisperModel.tryParse(target);
    if (model != null) {
      final f = File(_modelPath(model));
      if (await f.exists()) await f.delete();
    } else {
      final d = Directory(p.join(root, 'engine'));
      if (await d.exists()) await d.delete(recursive: true);
      await _persist({..._state}..remove('engine'));
    }
    await _refresh();
  }

  Future<void> _persist(Map<String, Object?> next) async {
    _state = next;
    final tmp = File(p.join(root, 'state.json.tmp'));
    await tmp.parent.create(recursive: true);
    await tmp.writeAsString(const JsonEncoder.withIndent('  ').convert(next), flush: true);
    await replaceFile(tmp, p.join(root, 'state.json'));
  }

  Future<void> _download(String target, WhisperAsset asset, File dest, Cancellation cancel) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 30);
    cancel.onCancel(() => client.close(force: true));
    final max = asset.exactSize ? asset.bytes : (asset.bytes * 1.25).ceil();
    try {
      final res = await (await client.getUrl(Uri.parse(asset.url))).close();
      if (res.statusCode != 200) throw transcriptionError('download_failed');
      await dest.parent.create(recursive: true);
      final out = dest.openWrite();
      final digest = _DigestSink();
      final hash = sha256.startChunkedConversion(digest);
      var received = 0, shown = 0;
      try {
        await for (final chunk in res.timeout(const Duration(seconds: 60))) {
          received += chunk.length;
          if (received > max) throw transcriptionError('size_mismatch');
          hash.add(chunk);
          out.add(chunk);
          if (received - shown > 1 << 20) {
            shown = received;
            await out.flush();
            _progress(target, 'Téléchargement', received, asset.bytes);
          }
        }
      } finally {
        await out.close();
      }
      hash.close();
      _progress(target, 'Contrôle', asset.bytes, asset.bytes);
      if (asset.exactSize && received != asset.bytes) throw transcriptionError('size_mismatch');
      if (!sha256Matches('${digest.value}', asset.sha256)) throw transcriptionError('checksum_mismatch');
    } catch (_) {
      if (await dest.exists()) await dest.delete();
      rethrow;
    } finally {
      client.close(force: true);
    }
  }

  Future<void> _installModel(WhisperModel m, Cancellation cancel) async {
    _progress(m.name, 'Téléchargement', 0, m.asset.bytes);
    final part = File('${_modelPath(m)}.part');
    await _download(m.name, m.asset, part, cancel);
    await replaceFile(part, _modelPath(m));
  }

  Future<void> _installEngine(Cancellation cancel) async {
    final engineAsset = this.engineAsset;
    if (engineAsset == null || shipped) throw transcriptionError('not_installed');
    _progress(engineTarget, 'Téléchargement', 0, engineAsset.bytes);
    final work = Directory(p.join(root, '.engine-${newId()}')), out = Directory(p.join(work.path, 'x'));
    await out.create(recursive: true);
    try {
      final zip = File(p.join(work.path, engineAsset.file));
      await _download(engineTarget, engineAsset, zip, cancel);
      _progress(engineTarget, 'Installation', engineAsset.bytes, engineAsset.bytes);
      final tar = !Sys.windows ? 'tar' : p.join(Platform.environment['SystemRoot'] ?? r'C:\Windows', 'System32', 'tar.exe');
      if ((await capture(tar, ['-xf', zip.path, '-C', out.path], timeout: const Duration(minutes: 2))).code != 0) throw transcriptionError('extract_failed');
      final binary = await out.list(recursive: true).where((f) => p.basename(f.path) == Sys.exe('whisper-cli')).firstOrNull;
      if (binary == null) throw transcriptionError('extract_failed');
      final check = await capture(binary.path, ['--help'], environment: _libraries(binary.path));
      if (check.code != 0 && !'${check.out}${check.err}'.toLowerCase().contains('usage')) throw transcriptionError('engine_broken');
      final target = Directory(p.join(root, 'engine'));
      if (await target.exists()) await target.delete(recursive: true);
      final relative = p.relative(binary.path, from: out.path);
      await out.rename(target.path);
      await _persist({
        ..._state,
        'engine': {'release': whisperRelease, 'sha256': engineAsset.sha256, 'binary': relative, 'libDirs': [p.dirname(relative)]},
      });
    } finally {
      if (await work.exists()) await work.delete(recursive: true).catchError((_) => work);
    }
  }

  /// Transcrit un fichier. Une seule transcription à la fois : le calcul est lourd.
  Future<({List<Cue> cues, String lang, WhisperModel model})> transcribe(
    String media, {
    required WhisperModel preferred,
    required String language,
    required Cancellation cancel,
    void Function(double percent, String label)? onProgress,
  }) {
    final run = _chain.then((_) => _transcribe(media, preferred, language, cancel, onProgress));
    _chain = run.then((_) {}, onError: (_) {});
    return run;
  }

  Future<({List<Cue> cues, String lang, WhisperModel model})> _transcribe(
      String media, WhisperModel preferred, String language, Cancellation cancel, void Function(double, String)? onProgress) async {
    final binary = _binary, model = selectWhisperModel(preferred, status.value.models);
    if (cancel.isCancelled) throw transcriptionError('cancelled');
    if (binary == null || model == null) throw transcriptionError('not_installed');
    if (!await File(media).exists()) throw transcriptionError('missing_file');
    final tmp = Directory(p.join(root, 'tmp', newId()));
    await tmp.create(recursive: true);
    try {
      onProgress?.call(0, 'Extraction de l’audio');
      final wav = p.join(tmp.path, 'audio.wav'), base = p.join(tmp.path, 'sortie');
      final error = await runFfmpeg(ffmpeg, buildAudioExtractArgs(media, wav), onStart: (h) => cancel.onCancel(h.cancel));
      if (cancel.isCancelled) throw transcriptionError('cancelled');
      if (error != null) throw transcriptionError('audio_failed');
      onProgress?.call(5, 'Transcription locale');
      var detected = language;
      final h = runProcess(
        binary,
        buildWhisperArgs(modelPath: _modelPath(model), wavPath: wav, outputBase: base, language: language, threads: whisperThreads(Platform.numberOfProcessors)),
        (l) {
          final pct = parseWhisperProgress(l);
          if (pct != null) onProgress?.call(5 + pct * 0.95, 'Transcription locale');
          detected = parseWhisperLanguage(l) ?? detected;
        },
        workingDirectory: p.dirname(binary),
        environment: _libraries(binary),
      );
      cancel.onCancel(h.cancel);
      final r = await h.done;
      if (r.cancelled) throw transcriptionError('cancelled');
      final srt = File('$base.srt');
      if (r.code != 0 || !await srt.exists()) throw transcriptionError('whisper_failed');
      final cues = parseWhisperSrt(utf8.decode(await srt.readAsBytes(), allowMalformed: true));
      if (cues.isEmpty) throw transcriptionError('empty');
      return (cues: cues, lang: detected, model: model);
    } finally {
      await tmp.delete(recursive: true).catchError((_) => tmp);
    }
  }
}

final class _DigestSink implements Sink<Digest> {
  Digest? value;
  @override
  void add(Digest data) => value = data;
  @override
  void close() {}
}

extension<T> on Stream<T> {
  Future<T?> get firstOrNull async {
    await for (final v in this) {
      return v;
    }
    return null;
  }
}
