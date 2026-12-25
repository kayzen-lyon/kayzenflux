import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flux_core/flux_core.dart';
import 'package:path/path.dart' as p;

import 'engine_service.dart';
import 'json_files.dart';
import 'library_service.dart';
import 'native/native.dart';
import 'ollama_client.dart';
import 'process_runner.dart';
import 'settings_service.dart';
import 'whisper_service.dart';

/// Ce que l'utilisateur a demandé pendant qu'une tâche tournait.
enum _Stop { pause, cancel, keep }

final class _Running {
  final cancel = Cancellation();
  final done = Completer<void>();
  _Stop? stop;
  void ask(_Stop s) {
    stop ??= s;
    cancel.cancel();
  }
}

/// File commune : téléchargements, conversions, transcriptions et résumés, exécutés sur cet ordinateur.
final class QueueService {
  QueueService({
    required this.files,
    required this.engine,
    required this.settings,
    required this.library,
    required this.whisper,
    required this.ollama,
    this.log,
    DateTime Function()? clock,
  }) : _now = clock ?? DateTime.now;

  final JsonFiles files;
  final EngineService engine;
  final SettingsService settings;
  final LibraryService library;
  final WhisperService whisper;
  final OllamaClient ollama;
  final FluxLog? log;
  final DateTime Function() _now;

  final ValueNotifier<List<Job>> jobs = ValueNotifier(const []);

  /// Tâches qui viennent de se terminer ou d'échouer : notifications et messages.
  final _finished = StreamController<Job>.broadcast();
  Stream<Job> get finished => _finished.stream;
  final _running = <String, _Running>{};
  final _recovering = <String>{};
  List<String> _interrupted = const [];
  bool _closing = false;

  bool get hasActive => jobs.value.any((j) => j.phase.isActive || j.phase == JobPhase.queued);
  Job? byId(String id) => jobs.value.where((j) => j.id == id).firstOrNull;

  // ---------- Chargement et enregistrement ----------

  Future<void> load() async {
    final raw = await files.read('jobs.json');
    final resume = settings.value.resumeOnStart;
    jobs.value = [for (final e in raw is List ? raw : const []) ?Job.fromJson(e)?.afterRestart(resume: resume)];
    _persist();
  }

  void start() {
    unawaited(_pruneThumbs());
    _pump();
  }

  void _persist() {
    if (_closing) return;
    final done = jobs.value.where((j) => j.phase.isFinished).take(200).toSet();
    unawaited(files.write('jobs.json', [for (final j in jobs.value) if (!j.phase.isFinished || done.contains(j)) j.toJson()]).catchError((Object e) => log?.call(e)));
  }

  void _set(String id, Job Function(Job) change, {bool persist = false}) {
    jobs.value = List.unmodifiable([for (final j in jobs.value) j.id == id ? change(j) : j]);
    if (persist) _persist();
  }

  void _add(Job j) {
    jobs.value = List.unmodifiable([...jobs.value, j]);
    _persist();
    _pump();
  }

  // ---------- Ajouts ----------

  /// Contrôle la demande (erreur claire si elle est refusée), puis l'ajoute à la file.
  Job enqueue(DownloadSpec request, {String? title, String? author, String? thumbnail, double? durationSec, String site = '', int entryCount = 1, String? subscriptionId}) {
    final spec = request;
    final dir = settings.value.downloadDir;
    buildDownloadArgs(spec, EngineContext(outputDir: dir, allowLocal: engine.paths.allowLocal));
    final job = Job(
      id: newId(),
      kind: JobKind.download,
      title: title ?? spec.url,
      createdAt: _now(),
      spec: spec,
      author: author,
      thumbnail: thumbnail,
      site: site,
      formatLabel: spec.profileLabel,
      options: spec.optionLabels,
      entryCount: entryCount,
      durationSec: durationSec,
      outputDir: dir,
      subscriptionId: subscriptionId,
    );
    _add(job);
    return job;
  }

  Job enqueueConversion(String input, ConvertTarget target, {double? durationSec, String? title}) {
    requireAbsolute(input, 'le fichier source');
    final job = Job(
      id: newId(),
      kind: JobKind.conversion,
      title: title ?? p.basenameWithoutExtension(input),
      createdAt: _now(),
      input: input,
      target: target.name,
      site: 'Fichier local',
      formatLabel: target.label,
      options: const ['Conversion'],
      durationSec: durationSec,
      outputDir: settings.value.downloadDir,
    );
    _add(job);
    return job;
  }

  Job transcribe(LibraryItem item) {
    if (!whisper.status.value.ready) throw transcriptionError('not_installed');
    return _local(JobKind.transcription, item, 'Transcription locale');
  }

  Job summarize(LibraryItem item, String model) {
    if (item.transcriptPath == null) throw summaryError('no_transcript');
    return _local(JobKind.summary, item, 'Résumé · $model', target: model);
  }

  Job _local(JobKind kind, LibraryItem item, String option, {String? target}) {
    final running = jobs.value.where((j) => j.kind == kind && !j.phase.isFinished && j.libraryIds.contains(item.id)).firstOrNull;
    if (running != null) return running;
    final job = Job(
      id: newId(),
      kind: kind,
      title: item.title,
      createdAt: _now(),
      input: kind == JobKind.summary ? item.transcriptPath : item.filePath,
      target: target,
      author: item.author,
      thumbnail: item.thumbnail,
      site: item.site,
      formatLabel: item.formatLabel,
      options: [option],
      durationSec: item.durationSec,
      libraryIds: [item.id],
    );
    _add(job);
    return job;
  }

  // ---------- Commandes ----------

  void pause(String id) {
    final j = byId(id);
    if (j == null || !j.canPause) return;
    if (_running[id] case final r?) {
      r.ask(_Stop.pause);
    } else {
      _set(id, (j) => j.copyWith(phase: JobPhase.paused, label: 'En pause'), persist: true);
    }
  }

  void resume(String id) {
    if (byId(id)?.phase != JobPhase.paused) return;
    _set(id, (j) => j.copyWith(phase: JobPhase.queued, label: 'En attente'), persist: true);
    _pump();
  }

  void pauseAll() {
    // Les tâches en attente d'abord : sinon elles prendraient la place libérée.
    final list = jobs.value.where((j) => j.canPause).toList()..sort((a, b) => (a.phase == JobPhase.queued ? 0 : 1) - (b.phase == JobPhase.queued ? 0 : 1));
    for (final j in list) {
      pause(j.id);
    }
  }

  void resumeAll() {
    for (final j in jobs.value.where((j) => j.phase == JobPhase.paused).toList()) {
      resume(j.id);
    }
  }

  void cancel(String id) {
    final j = byId(id);
    if (j == null || j.phase.isFinished) return;
    if (_running[id] case final r?) {
      r.ask(_Stop.cancel);
    } else {
      _finish(id, JobPhase.cancelled, 'Annulé');
      unawaited(_cleanTemp(j));
    }
  }

  /// Termine un direct et garde ce qui a été enregistré.
  void stopLive(String id) {
    if (byId(id)?.isLive ?? false) _running[id]?.ask(_Stop.keep);
  }

  void retry(String id) {
    final j = byId(id);
    if (j == null || !const {JobPhase.error, JobPhase.cancelled}.contains(j.phase)) return;
    _set(
      id,
      (j) => j.copyWith(
          phase: JobPhase.queued, label: 'En attente', percent: () => null, error: () => null, errorAction: ErrorAction.none, finishedAt: () => null, files: const [], transcripts: const [],
          libraryIds: j.kind == JobKind.download || j.kind == JobKind.conversion ? const [] : null),
      persist: true,
    );
    _pump();
  }

  /// Direct interrompu (coupure, plantage) dont des morceaux sont encore sur le disque.
  bool canRecover(Job j) => j.isLive && j.phase == JobPhase.error && _folderSize(_temp(j)) > 64 * 1024;

  /// Assemble ce qui reste d'un direct interrompu.
  void recover(String id) {
    final j = byId(id);
    if (j == null || !canRecover(j)) return;
    _recovering.add(id);
    retry(id);
  }

  /// Retire une ligne terminée. Les fichiers obtenus ne sont pas touchés.
  void remove(String id) {
    final j = byId(id);
    if (j == null || !(j.phase.isFinished || j.phase == JobPhase.paused)) return;
    jobs.value = List.unmodifiable(jobs.value.where((x) => x.id != id));
    _persist();
    if (j.phase != JobPhase.done) unawaited(_cleanTemp(j));
  }

  /// Vide la liste, sauf les directs interrompus dont l'enregistrement peut encore être récupéré.
  void clearFinished() {
    for (final j in jobs.value.where((j) => j.phase.isFinished && !canRecover(j)).toList()) {
      remove(j.id);
    }
  }

  /// Déplace une tâche en attente avant une autre (ou en dernier si `before` est null).
  void moveBefore(String id, String? before) {
    final j = byId(id);
    if (j == null || id == before) return;
    final rest = [for (final x in jobs.value) if (x.id != id) x];
    final at = before == null ? rest.length : rest.indexWhere((x) => x.id == before);
    jobs.value = List.unmodifiable([...rest]..insert(at < 0 ? rest.length : at, j));
    _persist();
  }

  /// Arrêt de l'application : tout s'interrompt, la file est enregistrée pour reprendre plus tard.
  Future<void> shutdown() async {
    // Un direct ne se reprend pas : ce qui est déjà enregistré est finalisé avant de quitter.
    final live = [for (final e in _running.entries) if (byId(e.key)?.isLive ?? false) e];
    for (final e in live) {
      e.value.ask(_Stop.keep);
    }
    await Future.wait([for (final e in live) e.value.done.future]).timeout(const Duration(seconds: 60), onTimeout: () => <void>[]);
    _persist();
    _closing = true;
    _interrupted = [..._running.keys];
    for (final r in _running.values.toList()) {
      r.ask(_Stop.pause);
    }
    await files.flush().timeout(const Duration(seconds: 5), onTimeout: () {});
  }

  /// Annule l'arrêt : l'application reste finalement ouverte et la file repart.
  Future<void> reopen() async {
    await Future.wait([for (final r in _running.values) r.done.future]).timeout(const Duration(seconds: 10), onTimeout: () => <void>[]);
    _closing = false;
    _interrupted.forEach(resume);
    _interrupted = const [];
    _persist();
    _pump();
  }

  // ---------- Exécution ----------

  static bool _isLocal(Job j) => j.kind == JobKind.transcription || j.kind == JobKind.summary;

  void _pump() {
    if (_closing) return;
    for (final j in jobs.value) {
      if (j.phase != JobPhase.queued || _running.containsKey(j.id)) continue;
      final active = [for (final id in _running.keys) ?byId(id)];
      // Les tâches locales ne prennent pas de place ; elles s'enchaînent d'elles-mêmes.
      if (!_isLocal(j)) {
        if (active.where((a) => !_isLocal(a)).length >= settings.value.maxParallel) continue;
        // Une conversion occupe déjà tout le processeur.
        if (j.kind == JobKind.conversion && active.any((a) => a.kind == JobKind.conversion)) continue;
      }
      final run = _running[j.id] = _Running();
      unawaited(_execute(j, run));
    }
  }

  Future<void> _execute(Job job, _Running run) async {
    _set(job.id, (j) => j.copyWith(phase: JobPhase.fetching, label: _isLocal(j) ? 'Préparation' : 'Connexion à la source', error: () => null), persist: true);
    try {
      await engine.ensureReady();
      if (!run.cancel.isCancelled) {
        switch (job.kind) {
          case JobKind.download:
            _recovering.remove(job.id) ? await _keepLive(job, _temp(job), job.outputDir ?? settings.value.downloadDir) : await _download(job, run);
          case JobKind.conversion:
            await _convert(job, run);
          case JobKind.transcription:
            await _whisper(job.id, job.input!, job.libraryIds.first, run.cancel);
          case JobKind.summary:
            await _summary(job, run.cancel);
        }
      }
      if (run.cancel.isCancelled && run.stop != _Stop.keep) {
        await _stopped(job, run);
      } else {
        _finish(job.id, JobPhase.done, switch (job.kind) {
          JobKind.transcription => 'Transcription terminée',
          JobKind.summary => 'Résumé terminé',
          _ => _note.remove(job.id) ?? 'Terminé',
        });
        await _cleanTemp(job);
      }
    } on _EngineFailure catch (e) {
      run.cancel.isCancelled && run.stop != _Stop.keep ? await _stopped(job, run) : _finish(job.id, JobPhase.error, 'Échec', failure: e.error);
    } on FluxException catch (e) {
      run.cancel.isCancelled && run.stop != _Stop.keep
          ? await _stopped(job, run)
          : _finish(job.id, JobPhase.error, 'Échec', failure: FriendlyError(EngineErrorCode.unknown, e.message, ErrorAction.retry));
    } catch (e) {
      log?.call(e);
      final full = e is FileSystemException && e.osError?.errorCode == 112;
      _finish(job.id, JobPhase.error, 'Échec',
          failure: full
              ? classifyEngineError('disk full')
              : const FriendlyError(EngineErrorCode.unknown, 'Le système a refusé une opération sur un fichier. Vérifiez le dossier de téléchargement, puis réessayez.', ErrorAction.retry));
    } finally {
      _note.remove(job.id);
      _running.remove(job.id);
      run.done.complete();
      _pump();
    }
  }

  final _note = <String, String>{};

  Future<void> _stopped(Job job, _Running run) async {
    if (run.stop == _Stop.pause) {
      _set(job.id, (j) => j.copyWith(phase: JobPhase.paused, label: 'En pause', speed: () => null, eta: () => null), persist: true);
    } else {
      _finish(job.id, JobPhase.cancelled, 'Annulé');
      await _cleanTemp(job);
    }
  }

  void _finish(String id, JobPhase phase, String label, {FriendlyError? failure}) {
    _set(
      id,
      (j) => j.copyWith(
        phase: phase,
        label: label,
        percent: phase == JobPhase.done ? () => 100 : null,
        speed: () => null,
        eta: () => null,
        error: () => failure?.message,
        errorCode: failure?.code,
        errorAction: failure?.action ?? ErrorAction.none,
        finishedAt: _now,
      ),
      persist: true,
    );
    if (byId(id) case final j? when phase != JobPhase.cancelled) _finished.add(j);
  }

  // ---------- Téléchargement ----------

  String _tempRoot(Job j) => p.join(j.outputDir ?? settings.value.downloadDir, '.flux-temp');
  String _temp(Job j) => p.join(_tempRoot(j), j.id);

  /// Supprime le dossier temporaire de cette tâche, et lui seul.
  Future<void> _cleanTemp(Job j) async {
    if (_isLocal(j)) return;
    final dir = Directory(_temp(j)), root = Directory(_tempRoot(j));
    for (var i = 0; i < 5; i++) {
      try {
        if (await dir.exists()) await dir.delete(recursive: true);
        if (await root.exists() && await root.list().isEmpty) await root.delete();
        return;
      } on FileSystemException {
        // Windows libère parfois les fichiers avec un léger retard.
        await Future<void>.delayed(Duration(milliseconds: 200 * (i + 1)));
      }
    }
  }

  /// Limite de débit en octets par seconde pour une tâche, ou null.
  int? rateLimit([DateTime? at]) {
    final s = settings.value, t = at ?? _now();
    final scheduled = s.scheduleOn && inTimeWindow(t.hour * 60 + t.minute, s.scheduleStart, s.scheduleEnd);
    final kib = scheduled ? s.scheduleRate : s.limitRate;
    return kib <= 0 ? null : (kib * 1024 / s.maxParallel).ceil();
  }

  /// Archive de cette tâche, copiée depuis celle de la playlist. Un élément ne rejoint l'archive
  /// commune qu'une fois rangé dans le dossier final : une interruption ne fait rien oublier.
  Future<({File own, File shared})> _archive(DownloadSpec spec, String temp) async {
    final name = sha1.convert(utf8.encode('${spec.url}|${spec.preset.id}|${spec.effectiveContainer.name}'));
    final own = File(p.join(temp, 'archive.txt')), shared = File(p.join(engine.paths.archives, '$name.txt'));
    await shared.parent.create(recursive: true);
    if (!await own.exists()) spec.redoAll || !await shared.exists() ? await own.create() : await shared.copy(own.path);
    return (own: own, shared: shared);
  }

  Future<void> _fileAway(String id, ({File own, File shared})? archive, {bool all = false}) async {
    if (archive == null || !await archive.own.exists()) return;
    final known = await archive.shared.exists() ? {...await archive.shared.readAsLines()} : const <String>{};
    final names = [for (final f in byId(id)?.files ?? const <String>[]) p.basename(f)];
    final fresh = [
      for (final l in await archive.own.readAsLines())
        if (l.trim().isNotEmpty && !known.contains(l) && (all || names.any((n) => n.contains('[${l.split(' ').last}]')))) l,
    ];
    if (fresh.isNotEmpty) await archive.shared.writeAsString('${fresh.join('\n')}\n', mode: FileMode.append, flush: true);
  }

  static final _mediaFile = RegExp(r'\.(mp4|m4v|mkv|webm|mov|avi|flv|ts|3gp|mp3|m4a|aac|opus|ogg|flac|wav)$', caseSensitive: false);
  static const _chapters = ' - chapitres';

  /// Fichiers complets restés dans le dossier de réception (yt-dlp n'y dépose que des fichiers finis).
  Future<List<File>> _landed(String dir) async => await Directory(dir).exists()
      ? ([await for (final f in Directory(dir).list(recursive: true)) if (f is File) f]..sort((a, b) => a.path.compareTo(b.path)))
      : const [];

  bool _isItem(File f) => _mediaFile.hasMatch(f.path) && !p.basename(f.parent.path).endsWith(_chapters);

  /// Sous-titres et fichiers joints : ils suivent leur média, avec le même nom.
  Future<void> _moveSiblings(String media, String dest) async {
    final stem = p.basenameWithoutExtension(media), to = p.withoutExtension(dest);
    for (final f in await Directory(p.dirname(media)).list().toList()) {
      final name = p.basename(f.path);
      if (f is File && name.startsWith('$stem.') && !_mediaFile.hasMatch(name)) await moveFree(f, '$to${name.substring(stem.length)}');
    }
  }

  /// Range un fichier reçu dans le dossier final, sans jamais écraser un autre fichier.
  Future<void> _deliver(String id, String file, String from, String out) async {
    if (!await File(file).exists()) return;
    final dest = await moveFree(File(file), p.join(out, p.relative(file, from: from)));
    await _moveSiblings(file, dest);
    await _store(id, dest);
  }

  /// Range le reste : chapitres séparés et fichiers joints.
  Future<void> _deliverRest(String from, String out) async {
    final folders = <String, String>{};
    for (final f in await _landed(from)) {
      var dir = p.join(out, p.dirname(p.relative(f.path, from: from)));
      if (dir.endsWith(_chapters)) dir = folders[dir] ??= freePath(dir);
      await moveFree(f, p.join(dir, p.basename(f.path)));
    }
  }

  Future<void> _download(Job job, _Running run, {bool again = false}) async {
    final spec = job.spec!, s = settings.value, id = job.id;
    final out = job.outputDir ?? s.downloadDir, temp = _temp(job);
    await Directory(temp).create(recursive: true);
    hidePath(_tempRoot(job));
    final montage = spec.preset == Preset.montage;
    final archive = spec.playlist ? await _archive(spec, temp) : null;
    // Tout arrive d'abord ici, puis rejoint le dossier final sous un nom libre (après conversion pour Montage).
    final target = p.join(temp, 'recu');
    final args = buildDownloadArgs(
      spec,
      EngineContext(
        outputDir: target,
        tempDir: temp,
        filenameTemplate: s.filenameTemplate,
        ffmpegLocation: engine.paths.shippedBin,
        denoPath: engine.paths.deno,
        archiveFile: archive?.own.path,
        fragments: s.fragments,
        limitRateBytes: rateLimit(),
        allowLocal: engine.paths.allowLocal,
      ),
    );

    String? lastError;
    var received = 0;
    final pending = <Future<void>>[];
    var lastEmit = DateTime(0), tracks = 0;
    if (run.cancel.isCancelled) return;
    final h = runProcess(engine.paths.ytdlp, args, (line) {
      final ev = parseEngineLine(line);
      switch (ev) {
        case ProgressEvent():
          if (spec.live) return;
          if (ev.status == 'finished') tracks++;
          final now = DateTime.now();
          if (ev.status != 'finished' && now.difference(lastEmit).inMilliseconds < 200) return;
          lastEmit = now;
          final second = !spec.playlist && !spec.preset.isAudio && tracks > 0 && ev.status != 'finished';
          _set(
            id,
            (j) => j.copyWith(
                phase: JobPhase.downloading,
                label: second ? 'Téléchargement du son' : 'Téléchargement',
                percent: () => ev.percent,
                speed: () => ev.speed,
                eta: () => ev.eta,
                downloaded: ev.downloaded,
                total: ev.total,
                playlistIndex: ev.playlistIndex),
          );
        case PhaseEvent(:final label):
          _set(id, (j) => j.copyWith(phase: spec.waitForLive && line.startsWith('[wait]') ? JobPhase.fetching : JobPhase.processing, label: label, speed: () => null, eta: () => null));
        case FileEvent(:final path):
          received++;
          // Rangé au fil de l'eau : une playlist longue est utilisable avant la fin.
          if (!montage) pending.add(_deliver(id, path, target, out).catchError((Object e) => log?.call(e)));
        case MetaEvent():
          if (!spec.playlist) {
            _set(
                id,
                (j) => j.copyWith(
                    title: j.title == spec.url ? ev.title : null, author: j.author == null ? ev.author : null, thumbnail: j.thumbnail == null ? ev.thumbnail : null,
                    site: j.site.isEmpty ? ev.site : null, durationSec: j.durationSec == null ? ev.durationSec : null));
          }
        case ErrorEvent(:final message):
          lastError = message;
        case LogEvent():
          break;
      }
    }, missing: 'Moteur yt-dlp introuvable');
    run.cancel.onCancel(h.cancel);
    final guard = spec.live ? _guardLive(id, spec, out, temp) : null;
    final r = await h.done;
    guard?.cancel();
    await Future.wait(pending);

    if (r.cancelled) {
      if (run.stop == _Stop.keep) await _keepLive(job, temp, out);
      await _fileAway(id, archive);
      return;
    }
    // Y compris ce qu'une interruption précédente avait laissé en attente.
    final waiting = [for (final f in await _landed(target)) if (_isItem(f)) f.path];
    if (waiting.length > received) received = waiting.length;
    if (r.code != 0) {
      // Playlist : les éléments réussis sont gardés, l'échec des autres est signalé.
      if (spec.playlist && received > 0) {
        _note[id] = 'Terminé, sauf certains éléments indisponibles';
      } else {
        final failure = classifyEngineError(lastError ?? '');
        // Le message du moteur cite la vidéo : seul son code est journalisé.
        log?.call('yt-dlp : code ${r.code}, ${failure.code.name}');
        // Un lien de fichier peut être refusé une fois, puis accepté : une seule nouvelle demande, après une pause.
        if (failure.code == EngineErrorCode.refused && !again && !spec.live) {
          _set(id, (j) => j.copyWith(phase: JobPhase.fetching, label: 'Nouvelle tentative', speed: () => null, eta: () => null));
          await Future<void>.delayed(const Duration(seconds: 3));
          return run.cancel.isCancelled ? null : _download(job, run, again: true);
        }
        throw _EngineFailure(failure);
      }
    } else if (spec.playlist && received == 0) {
      _note[id] = 'Aucune nouveauté dans cette playlist';
    }
    for (final f in waiting) {
      montage ? await _montage(job, f, target, out, run) : await _deliver(id, f, target, out);
      await _fileAway(id, archive);
      if (run.cancel.isCancelled) return;
    }
    await _deliverRest(target, out);
    await _fileAway(id, archive, all: true);
    if (spec.transcript) await _transcripts(id, run.cancel);
  }

  Future<void> _store(String id, String path, {String? title}) async {
    final j = byId(id);
    if (j == null) return;
    final many = j.spec?.playlist ?? false;
    var size = 0;
    try {
      size = await File(path).length();
    } on FileSystemException {
      // Fichier déjà déplacé : l'élément est gardé avec une taille nulle.
    }
    final spec = j.spec;
    final span = spec != null && spec.isClip && j.durationSec != null ? (spec.clipEnd ?? j.durationSec!) - (spec.clipStart ?? 0) : j.durationSec;
    final itemId = newId();
    final local = await _describe(path, itemId, picture: many || j.thumbnail == null);
    final item = await library.add(LibraryItem.create(
      id: itemId,
      title: title ?? (many ? p.basenameWithoutExtension(path) : j.title),
      preset: spec?.preset ?? Preset.tryParse(ConvertTarget.values.byName(j.target!).libraryPreset)!,
      filePath: path,
      fileName: p.basename(path),
      sizeBytes: size,
      createdAt: _now(),
      author: j.author,
      site: siteName(j.site, spec?.url),
      durationSec: many ? local.duration : span ?? local.duration,
      thumbnail: many ? local.picture : j.thumbnail ?? local.picture,
      sourceUrl: publicUrl(spec?.url ?? ''),
      // La source s'arrête parfois sous la définition demandée : on affiche celle du fichier.
      profile: actualLabel(j.formatLabel, local.width, local.height),
    ));
    _set(id, (j) => j.copyWith(files: [...j.files, path], libraryIds: [...j.libraryIds, item.id]), persist: true);
  }

  /// Durée et image tirées du fichier quand le site n'en donne pas. Jamais bloquant.
  Future<({double? duration, int? width, int? height, String? picture})> _describe(String path, String itemId, {required bool picture}) async {
    try {
      final probe = await engine.probe(path);
      final (width, height) = probe.hasVideo ? (probe.width, probe.height) : (null, null);
      if (!picture) return (duration: probe.durationSec, width: width, height: height, picture: null);
      final out = p.join(engine.paths.thumbs, '$itemId.jpg');
      await Directory(engine.paths.thumbs).create(recursive: true);
      final at = probe.hasVideo ? ((probe.durationSec ?? 0) * 0.2).clamp(0, 15).toStringAsFixed(2) : '0';
      final error = await runFfmpeg(engine.paths.ffmpeg, ['-hide_banner', '-nostdin', '-v', 'error', '-y', '-ss', at, '-i', path, '-map', '0:v:0', '-frames:v', '1', '-vf', 'scale=640:-2', '-q:v', '4', out]);
      return (duration: probe.durationSec, width: width, height: height, picture: error == null && await File(out).exists() ? out : null);
    } catch (_) {
      return (duration: null, width: null, height: null, picture: null);
    }
  }

  /// Retire les images dont l'élément n'est plus dans la bibliothèque.
  Future<void> _pruneThumbs() async {
    try {
      final dir = Directory(engine.paths.thumbs);
      if (!await dir.exists()) return;
      final known = {for (final i in library.items.value) i.id};
      await for (final f in dir.list()) {
        if (f is File && !known.contains(p.basenameWithoutExtension(f.path))) await f.delete();
      }
    } on FileSystemException {
      // Simple cache : réessayé au prochain démarrage.
    }
  }

  Future<void> _montage(Job job, String file, String from, String out, _Running run) async {
    final probe = await engine.probe(file);
    final relative = p.relative(file, from: from);
    final dest = await _ffmpeg(job.id, file, p.join(out, '${p.withoutExtension(relative)}.mp4'), ConvertTarget.montage, probe, run, probe.isEditReady ? 'Finalisation' : 'Conversion pour le montage');
    if (dest == null) return;
    await _moveSiblings(file, dest);
    await _store(job.id, dest);
    // Converti et rangé : une reprise ne doit pas le refaire.
    await File(file).delete();
  }

  /// Conversion dans un fichier temporaire du même dossier, renommé seulement si tout s'est bien passé.
  /// Renvoie le nom obtenu (« nom (2) » si `wanted` est pris), ou null si la tâche est arrêtée.
  Future<String?> _ffmpeg(String id, String input, String wanted, ConvertTarget target, MediaProbe probe, _Running run, String label) async {
    final part = p.join(p.dirname(wanted), '.flux-$id.${target.extension}');
    await Directory(p.dirname(wanted)).create(recursive: true);
    if (await File(part).exists()) await File(part).delete();
    _set(id, (j) => j.copyWith(phase: JobPhase.processing, label: label, percent: () => 0, speed: () => null, eta: () => null));
    var last = DateTime(0);
    try {
      final error = await runFfmpeg(
        engine.paths.ffmpeg,
        buildConvertArgs(input: input, output: part, target: target, probe: probe),
        onStart: (h) => run.cancel.onCancel(h.cancel),
        onTime: (t) {
          final now = DateTime.now();
          if (probe.durationSec == null || now.difference(last).inMilliseconds < 200) return;
          last = now;
          _set(id, (j) => j.copyWith(percent: () => (t / probe.durationSec! * 100).clamp(0, 99.5).toDouble()));
        },
      );
      if (run.cancel.isCancelled) return null;
      if (error != null) {
        log?.call('ffmpeg : échec vers ${target.name}');
        throw _EngineFailure(RegExp('no space', caseSensitive: false).hasMatch(error)
            ? classifyEngineError('no space left')
            : const FriendlyError(EngineErrorCode.ffmpeg, 'La conversion a échoué. Ce fichier est peut-être incomplet ou dans un format non pris en charge.', ErrorAction.retry));
      }
      return await moveFree(File(part), wanted);
    } finally {
      if (await File(part).exists()) await File(part).delete();
    }
  }

  Future<void> _convert(Job job, _Running run) async {
    final input = job.input!, target = ConvertTarget.values.byName(job.target!);
    if (!await File(input).exists()) throw transcriptionError('missing_file');
    final probe = await engine.probe(input);
    final out = job.outputDir ?? settings.value.downloadDir;
    final wanted = p.join(out, '${safeFileName(p.basenameWithoutExtension(input))}.${target.extension}');
    if (probe.durationSec != null) _set(job.id, (j) => j.copyWith(durationSec: probe.durationSec));
    final dest = await _ffmpeg(job.id, input, wanted, target, probe, run, 'Conversion');
    if (dest != null) await _store(job.id, dest);
  }

  // ---------- Direct ----------

  /// Suit l'enregistrement : durée, taille, arrêt à la durée choisie ou s'il reste moins de 2 Go.
  /// yt-dlp confie souvent les directs à ffmpeg, sans progression : on mesure donc le fichier lui-même.
  Timer _guardLive(String id, DownloadSpec spec, String out, String temp) {
    DateTime? started;
    return Timer.periodic(const Duration(seconds: 1), (t) {
      final j = byId(id);
      if (j == null || (j.phase != JobPhase.fetching && j.phase != JobPhase.downloading)) return;
      final size = _folderSize(temp);
      if (size == 0) return;
      final elapsed = DateTime.now().difference(started ??= DateTime.now()).inSeconds;
      _set(id, (j) => j.copyWith(phase: JobPhase.downloading, label: 'Enregistrement du direct · ${clock(elapsed.toDouble())}', downloaded: size.toDouble()));
      if (spec.maxDurationSec != null && elapsed >= spec.maxDurationSec!) {
        _note[id] = 'Direct enregistré (durée maximale atteinte)';
        stopLive(id);
      } else if (elapsed % 15 == 0 && (freeDiskBytes(out) ?? 1 << 40) < 2 << 30) {
        _note[id] = 'Direct arrêté : il restait moins de 2 Go sur le disque';
        stopLive(id);
      }
    });
  }

  static int _folderSize(String dir) {
    var total = 0;
    try {
      for (final f in Directory(dir).listSync(recursive: true)) {
        if (f is File) total += f.lengthSync();
      }
    } on FileSystemException {
      // Un fragment peut disparaître pendant la mesure.
    }
    return total;
  }

  /// Assemble ce qui a été enregistré. Le format MPEG-TS reste lisible même coupé net.
  Future<void> _keepLive(Job job, String temp, String out) async {
    final id = job.id, spec = job.spec!;
    _set(id, (j) => j.copyWith(phase: JobPhase.processing, label: 'Finalisation de l’enregistrement', percent: () => null, speed: () => null, eta: () => null));
    final parts = <(String, MediaProbe)>[];
    await for (final f in Directory(temp).list(recursive: true)) {
      if (f is! File || RegExp(r'\.(ytdl|srt|vtt|jpg|png|webp|json)$|Frag\d+').hasMatch(f.path) || p.basename(f.path).startsWith('final.') || p.basename(f.path) == 'archive.txt' || await f.length() < 1024) continue;
      try {
        parts.add((f.path, await engine.probe(f.path)));
      } on FluxException {
        continue;
      }
    }
    if (parts.isEmpty) throw const FluxException('empty', 'Rien n’a été enregistré.');
    parts.sort((a, b) => (b.$2.hasVideo ? 1 : 0) - (a.$2.hasVideo ? 1 : 0));
    final stem = '${safeFileName(byId(id)?.title ?? job.title, maxLength: 120)} (direct ${_now().toIso8601String().substring(0, 16).replaceAll(':', 'h').replaceAll('T', ' ')})';
    await Directory(out).create(recursive: true);
    if (spec.preset.isAudio) {
      final (path, probe) = parts.lastWhere((x) => x.$2.hasAudio, orElse: () => throw const FluxException('empty', 'Rien n’a été enregistré.'));
      final target = ConvertTarget.values.byName(spec.preset.name);
      final dest = await _ffmpeg(id, path, p.join(out, '$stem.${target.extension}'), target, probe, _Running(), 'Finalisation de l’enregistrement');
      await _store(id, dest!);
      return;
    }
    // MKV accepte toutes les pistes : c'est le repli si le conteneur choisi les refuse.
    for (final ext in {spec.effectiveContainer.name, 'mkv'}) {
      final part = p.join(temp, 'final.$ext');
      if (await runFfmpeg(engine.paths.ffmpeg, buildAssembleArgs([for (final x in parts) x.$1], part)) == null) {
        final dest = await moveFree(File(part), p.join(out, '$stem.$ext'));
        _note.putIfAbsent(id, () => 'Direct enregistré');
        await _store(id, dest);
        return;
      }
    }
    throw const FluxException('live', 'L’enregistrement n’a pas pu être finalisé.');
  }

  // ---------- Transcription et résumé ----------

  /// Sous-titres du site d'abord, puis reconnaissance vocale locale si elle est installée.
  Future<void> _transcripts(String id, Cancellation cancel) async {
    _set(id, (j) => j.copyWith(phase: JobPhase.processing, label: 'Création de la transcription', percent: () => null));
    final missing = <int>[];
    final job = byId(id)!;
    for (final (i, file) in job.files.indexed) {
      final stem = p.basenameWithoutExtension(file), dir = Directory(p.dirname(file));
      final subs = [
        await for (final f in dir.list())
          if (p.basename(f.path).startsWith('$stem.') && RegExp(r'\.(srt|vtt)$', caseSensitive: false).hasMatch(f.path)) p.basename(f.path),
      ]..sort((a, b) => subtitleRank(a).compareTo(subtitleRank(b)));
      if (subs.isEmpty) {
        missing.add(i);
        continue;
      }
      final lang = subs.first.substring(stem.length + 1).replaceFirst(RegExp(r'\.(srt|vtt)$', caseSensitive: false), '');
      final cues = parseSubtitles(utf8.decode(await File(p.join(dir.path, subs.first)).readAsBytes(), allowMalformed: true));
      if (cues.isEmpty) {
        missing.add(i);
        continue;
      }
      await _writeTranscript(id, file, job.libraryIds.elementAtOrNull(i), cues, lang);
    }
    if (missing.isEmpty) return;
    if (!whisper.status.value.ready) {
      if (byId(id)!.transcripts.isEmpty) _note[id] = 'Terminé. Aucun sous-titre : installez la transcription locale dans les paramètres pour transcrire le son';
      return;
    }
    for (final i in missing) {
      if (cancel.isCancelled) return;
      try {
        await _whisper(id, job.files[i], job.libraryIds.elementAtOrNull(i), cancel);
      } on FluxException catch (e) {
        // Le média est bien là : l'échec de la transcription ne fait pas échouer la tâche.
        if (e.code != 'cancelled') _note[id] = 'Terminé, sans transcription : ${e.message}';
      }
    }
  }

  Future<void> _whisper(String id, String file, String? libraryId, Cancellation cancel) async {
    final s = settings.value;
    var last = DateTime(0);
    final r = await whisper.transcribe(file, preferred: s.whisperModel, language: s.whisperLanguage, cancel: cancel, onProgress: (pct, label) {
      final now = DateTime.now();
      if (pct > 5 && now.difference(last).inMilliseconds < 200) return;
      last = now;
      _set(id, (j) => j.copyWith(phase: JobPhase.processing, label: label, percent: () => pct));
    });
    await _writeTranscript(id, file, libraryId, r.cues, r.lang, note: whisperNote(r.model));
  }

  Future<void> _writeTranscript(String id, String file, String? libraryId, List<Cue> cues, String lang, {String? note}) async {
    final job = byId(id)!, stem = p.withoutExtension(file), target = '$stem.transcription.md';
    final item = libraryId == null ? null : library.byId(libraryId);
    final title = (job.spec?.playlist ?? false) ? p.basename(stem) : job.title;
    await File(target).writeAsString(buildTranscript(cues, title: title, source: item?.sourceUrl ?? publicUrl(job.spec?.url ?? ''), lang: lang, note: note));
    if (libraryId != null) await library.update(libraryId, (i) => i.copyWith(transcriptPath: target));
    _set(id, (j) => j.copyWith(transcripts: [...j.transcripts, target]));
  }

  Future<void> _summary(Job job, Cancellation cancel) async {
    final model = job.target!, path = job.input!;
    final f = File(path);
    if (!await f.exists()) throw const FluxException('no_transcript', 'La transcription a été déplacée ou supprimée.');
    final markdown = await f.readAsString();
    final status = await ollama.status();
    if (!status.available) throw summaryError('unavailable');
    if (!status.models.any((m) => m.name == model)) throw summaryError('model_missing');
    final parts = splitForSummary(transcriptToPlainText(markdown), summaryChunkChars);
    if (parts.isEmpty) throw summaryError('no_transcript');
    final steps = parts.length > 1 ? parts.length + 1 : 1;
    void progress(int done) => _set(
        job.id,
        (j) => j.copyWith(
            phase: JobPhase.processing, percent: () => steps == 1 ? null : done / steps * 100, label: steps > 1 ? 'Résumé local (étape ${done + 1}/$steps)' : 'Résumé local en cours'));
    progress(0);
    String summary;
    if (parts.length == 1) {
      summary = await ollama.generate(model, buildSummaryPrompt(title: job.title, text: parts.single), cancel: cancel);
    } else {
      final partials = <String>[];
      for (final (i, text) in parts.indexed) {
        partials.add(cleanModelOutput(await ollama.generate(model, buildSummaryPrompt(title: job.title, text: text, part: i + 1, total: parts.length), cancel: cancel)));
        progress(i + 1);
      }
      summary = await ollama.generate(model, buildMergePrompt(title: job.title, partials: partials), cancel: cancel);
    }
    if (cleanModelOutput(summary).isEmpty) throw summaryError('bad_response');
    final target = summaryPathFor(path), id = job.libraryIds.first;
    await File(target).writeAsString(buildSummaryMarkdown(title: job.title, model: model, summary: summary, source: library.byId(id)?.sourceUrl ?? '', date: _now()));
    await library.update(id, (i) => i.copyWith(summaryPath: target));
  }

  void dispose() => unawaited(_finished.close());
}

/// Échec du moteur, déjà traduit.
final class _EngineFailure implements Exception {
  const _EngineFailure(this.error);
  final FriendlyError error;
}
