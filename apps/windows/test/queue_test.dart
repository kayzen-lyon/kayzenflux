@Timeout(Duration(minutes: 6))
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flux_core/flux_core.dart';
import 'package:kayzen_flux/services/engine_service.dart';
import 'package:kayzen_flux/services/json_files.dart';
import 'package:kayzen_flux/services/library_service.dart';
import 'package:kayzen_flux/services/ollama_client.dart';
import 'package:kayzen_flux/services/paths.dart';
import 'package:kayzen_flux/services/queue_service.dart';
import 'package:kayzen_flux/services/settings_service.dart';
import 'package:kayzen_flux/services/subscription_service.dart';
import 'package:kayzen_flux/services/system.dart';
import 'package:kayzen_flux/services/tag_service.dart';
import 'package:kayzen_flux/services/update_service.dart';
import 'package:kayzen_flux/services/whisper_service.dart';
import 'package:path/path.dart' as p;

/// Essais avec les vrais outils, contre un serveur de cet ordinateur.
/// KAYZEN_BIN_DIR : outils et manifest.json ; KAYZEN_MEDIA_DIR : médias d'essai.
final _bin = Platform.environment['KAYZEN_BIN_DIR'], _media = Platform.environment['KAYZEN_MEDIA_DIR'];

class World {
  late Directory root;
  late AppPaths paths;
  late JsonFiles files;
  late EngineService engine;
  late SettingsService settings;
  late LibraryService library;
  late QueueService queue;
  late HttpServer server;
  late WhisperService whisper;
  final starts = <String, List<int>>{};
  Map<String, String> pages = {};
  /// Adresse -> numéros des demandes refusées (403).
  final refused = <String, Set<int>>{};
  int delayMs = 0;
  final _liveStart = DateTime.now();

  String url(String path) => 'http://127.0.0.1:${server.port}/$path';
  String get out => p.join(root.path, 'Sortie été');

  Future<void> open({Directory? reuse}) async {
    root = reuse ?? await Directory.systemTemp.createTemp('kzflux');
    paths = AppPaths(dataDir: p.join(root.path, 'données'), shippedBin: _bin!, defaultDownloadDir: out, allowLocal: true);
    files = JsonFiles(paths.dataDir);
    await files.backupV1();
    engine = EngineService(paths);
    settings = SettingsService(files, out);
    library = LibraryService(files);
    whisper = WhisperService(dataDir: paths.dataDir, ffmpeg: paths.ffmpeg);
    await settings.load();
    await library.load();
    await whisper.load();
    queue = QueueService(files: files, engine: engine, settings: settings, library: library, whisper: whisper, ollama: OllamaClient(), log: _StderrLog());
    await queue.load();
    server = await HttpServer.bind('127.0.0.1', 0);
    server.listen(_serve, onError: (_) {});
  }

  Future<void> _serve(HttpRequest q) async {
    final path = Uri.decodeComponent(q.uri.path.substring(1)), res = q.response;
    try {
      if (path == 'direct.m3u8') {
        // Direct simulé : la liste avance avec l'horloge et n'est jamais close.
        final n = DateTime.now().difference(_liveStart).inSeconds + 4;
        res.headers.contentType = ContentType('application', 'vnd.apple.mpegurl');
        res.write('#EXTM3U\n#EXT-X-VERSION:3\n#EXT-X-TARGETDURATION:1\n#EXT-X-MEDIA-SEQUENCE:${n - 3}\n');
        for (var i = n - 3; i < n; i++) {
          res.write('#EXTINF:1.0,\nlive${i % 118}.ts\n');
        }
        return;
      }
      if (pages[path] case final body?) {
        res.headers.contentType = ContentType('application', 'xml', charset: 'utf-8');
        res.write(body);
        return;
      }
      final f = File(p.join(_media!, path));
      if (!f.existsSync()) {
        res.statusCode = 404;
        return;
      }
      final bytes = f.readAsBytesSync();
      final m = RegExp(r'bytes=(\d+)-(\d*)').firstMatch(q.headers.value('range') ?? '');
      final from = m == null ? 0 : int.parse(m[1]!), to = m == null || m[2]!.isEmpty ? bytes.length : int.parse(m[2]!) + 1;
      if (q.method == 'GET') (starts[path] ??= []).add(from);
      if (q.method == 'GET' && (refused[path]?.contains(starts[path]!.length) ?? false)) {
        res.statusCode = 403;
        return;
      }
      const types = {'.mp4': 'video/mp4', '.webm': 'video/webm', '.mp3': 'audio/mpeg', '.ts': 'video/mp2t'};
      res.headers.set('content-type', types[p.extension(path)] ?? 'application/octet-stream');
      res.headers.set('accept-ranges', 'bytes');
      if (m != null) {
        res.statusCode = 206;
        res.headers.set('content-range', 'bytes $from-${to - 1}/${bytes.length}');
      }
      res.contentLength = to - from;
      if (q.method == 'HEAD') return;
      for (var i = from; i < to; i += 65536) {
        res.add(bytes.sublist(i, i + 65536 > to ? to : i + 65536));
        await res.flush();
        if (delayMs > 0) await Future<void>.delayed(Duration(milliseconds: delayMs));
      }
    } catch (_) {
    } finally {
      unawaited(res.close().then((_) {}, onError: (_) {}));
    }
  }

  Future<Job> until(String id, bool Function(Job) ok, {int seconds = 150}) async {
    final end = DateTime.now().add(Duration(seconds: seconds));
    while (DateTime.now().isBefore(end)) {
      final j = queue.byId(id);
      if (j != null && ok(j)) return j;
      if (j != null && j.phase == JobPhase.error) fail('${j.title} : ${j.error}');
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    fail('délai dépassé : ${jsonEncode(queue.byId(id)?.toJson())}');
  }

  Future<Job> done(String id, {int seconds = 150}) => until(id, (j) => j.phase == JobPhase.done, seconds: seconds);
  bool get tempGone => !Directory(p.join(out, '.flux-temp')).existsSync();
  Future<void> close({bool keep = false}) async {
    await queue.shutdown();
    await files.flush();
    await server.close(force: true);
    if (!keep) await root.delete(recursive: true).catchError((_) => root);
  }
}

void main() {
  final skip = _bin == null || _media == null ? 'KAYZEN_BIN_DIR et KAYZEN_MEDIA_DIR absents' : null;
  late World w;
  setUp(() async {
    if (skip != null) return;
    HttpOverrides.global = null;
    w = World();
    await w.open();
  });
  tearDown(() async => skip == null ? w.close() : null);

  test('télécharge, range dans la bibliothèque et nettoie', () async {
    final info = await w.engine.fetchInfo(w.url('court.mp4'));
    expect(info.hasVideo, isTrue);
    final j = w.queue.enqueue(DownloadSpec(url: w.url('court.mp4'), preset: Preset.mp41080), title: 'Essai été 🎵', durationSec: 12);
    final d = await w.done(j.id);
    expect(File(d.files.single).existsSync(), isTrue);
    final item = w.library.items.value.single;
    expect([item.title, item.preset, item.formatLabel, item.sizeBytes > 1000], ['Essai été 🎵', Preset.mp41080, 'MP4 · 360p', true]);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(w.tempGone, isTrue);
  }, skip: skip);

  test('fichier refusé une fois : repris seul ; refusé deux fois : message juste', () async {
    w.refused['court.mp4'] = {2};
    final j = w.queue.enqueue(DownloadSpec(url: w.url('court.mp4'), preset: Preset.mp41080));
    await w.done(j.id);
    expect(w.starts['court.mp4'], hasLength(4));
    w.starts.clear();
    w.refused['court.mp4'] = {2, 4};
    final k = w.queue.enqueue(DownloadSpec(url: w.url('court.mp4'), preset: Preset.mp41080));
    final end = DateTime.now().add(const Duration(seconds: 60));
    while (w.queue.byId(k.id)!.phase != JobPhase.error && DateTime.now().isBefore(end)) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    expect(w.queue.byId(k.id)!.error, contains('refusé'));
    expect(w.starts['court.mp4'], hasLength(4));
  }, skip: skip);

  test('pause, fermeture, reprise au même endroit', () async {
    w.delayMs = 12;
    final j = w.queue.enqueue(DownloadSpec(url: w.url('court.mp4'), preset: Preset.mp41080));
    final other = w.queue.enqueue(DownloadSpec(url: w.url('court.mp4'), preset: Preset.mp3));
    await w.until(j.id, (j) => (j.percent ?? 0) > 20);
    w.queue.pause(j.id);
    await w.until(j.id, (j) => j.phase == JobPhase.paused, seconds: 5);
    w.queue.cancel(other.id);
    await w.close(keep: true);
    final again = World();
    await again.open(reuse: w.root);
    w = again;
    expect(w.queue.byId(j.id)!.phase, JobPhase.paused);
    // Même adresse : le port change entre deux serveurs, on vérifie donc le fichier partiel conservé.
    final part = Directory(p.join(w.out, '.flux-temp', j.id)).listSync().whereType<File>().where((f) => f.path.endsWith('.part')).single;
    expect(part.lengthSync(), greaterThan(100000));
    w.queue.remove(j.id);
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(w.tempGone, isTrue);
  }, skip: skip);

  test('reprise : le serveur est rappelé à partir du fichier partiel', () async {
    w.delayMs = 12;
    final j = w.queue.enqueue(DownloadSpec(url: w.url('court.mp4'), preset: Preset.mp41080));
    await w.until(j.id, (j) => (j.percent ?? 0) > 25);
    w.queue.pause(j.id);
    await w.until(j.id, (j) => j.phase == JobPhase.paused, seconds: 5);
    w.delayMs = 0;
    w.queue.resume(j.id);
    final d = await w.done(j.id);
    expect(w.starts['court.mp4']!.any((s) => s > 100000), isTrue);
    expect(File(d.files.single).lengthSync(), File(p.join(_media!, 'court.mp4')).lengthSync());
  }, skip: skip);

  test('annuler supprime les fichiers partiels, réessayer repart', () async {
    w.delayMs = 12;
    final j = w.queue.enqueue(DownloadSpec(url: w.url('court.mp4'), preset: Preset.mp41080));
    await w.until(j.id, (j) => (j.percent ?? 0) > 10);
    w.queue.cancel(j.id);
    await w.until(j.id, (j) => j.phase == JobPhase.cancelled, seconds: 5);
    await Future<void>.delayed(const Duration(milliseconds: 600));
    expect(w.tempGone, isTrue);
    w.delayMs = 0;
    w.queue.retry(j.id);
    await w.done(j.id);
  }, skip: skip);

  test('erreurs lisibles, adresses locales refusées hors essai', () async {
    final j = w.queue.enqueue(DownloadSpec(url: w.url('absent.mp4'), preset: Preset.mp3));
    await expectLater(w.done(j.id), throwsA(isA<TestFailure>()));
    expect(w.queue.byId(j.id)!.error, contains('indisponible'));
    expect(() => w.queue.enqueue(const DownloadSpec(url: 'file:///c:/x', preset: Preset.mp3)), throwsA(isA<FluxException>()));
    final strict = QueueService(files: w.files, engine: EngineService(AppPaths(dataDir: w.paths.dataDir, shippedBin: _bin!, defaultDownloadDir: w.out)), settings: w.settings, library: w.library, whisper: w.whisper, ollama: OllamaClient());
    expect(() => strict.enqueue(DownloadSpec(url: w.url('court.mp4'), preset: Preset.mp3)), throwsA(isA<FluxException>()));
  }, skip: skip);

  test('extrait précis, avec un nom distinct', () async {
    final j = w.queue.enqueue(DownloadSpec(url: w.url('court.mp4'), preset: Preset.mp41080, clipStart: 2, clipEnd: 5, clipPrecise: true), durationSec: 12);
    final d = await w.done(j.id);
    expect(d.files.single, contains('(2s-5s)'));
    expect((await w.engine.probe(d.files.single)).durationSec, closeTo(3, 0.4));
    expect(w.library.items.value.single.durationSec, 3);
  }, skip: skip);

  test('montage : VP9 converti en H.264 à cadence constante, source conforme gardée', () async {
    final a = w.queue.enqueue(DownloadSpec(url: w.url('court.webm'), preset: Preset.montage));
    final b = w.queue.enqueue(DownloadSpec(url: w.url('court.mp4'), preset: Preset.montage));
    final da = await w.done(a.id), db = await w.done(b.id);
    for (final d in [da, db]) {
      final probe = await w.engine.probe(d.files.single);
      expect(probe.isEditReady, isTrue, reason: '${probe.videoCodec} ${probe.pixFmt} ${probe.audioCodec} ${probe.fps} ${probe.avgFps}');
      expect(p.extension(d.files.single), '.mp4');
    }
    expect(w.library.items.value.first.toJson()['preset'], 'mp4-2160');
  }, skip: skip);

  test('formats audio', () async {
    final ids = [for (final f in [Preset.mp3, Preset.m4a, Preset.opus, Preset.flac, Preset.wav]) w.queue.enqueue(DownloadSpec(url: w.url('court.mp4'), preset: f, embedMetadata: true, normalizeAudio: true)).id];
    for (final (i, codec) in ['mp3', 'aac', 'opus', 'flac', 'pcm_s16le'].indexed) {
      final d = await w.done(ids[i]);
      expect((await w.engine.probe(d.files.single)).audioCodec, codec);
    }
  }, skip: skip);

  test('conversion d’un fichier personnel : original intact, nom libre', () async {
    final src = await File(p.join(_media!, 'court.webm')).copy(p.join(w.root.path, 'Mon film.webm'));
    final before = md5.convert(src.readAsBytesSync());
    final jobs = [for (final t in ConvertTarget.values) w.queue.enqueueConversion(src.path, t)];
    for (final j in jobs) {
      await w.done(j.id);
    }
    final names = {for (final i in w.library.items.value) i.fileName};
    expect(names, containsAll(['Mon film.mp3', 'Mon film.mkv', 'Mon film.mp4', 'Mon film (2).mp4']));
    expect(md5.convert(src.readAsBytesSync()), before);
    expect(w.library.items.value.first.site, 'Fichier local');
    expect(Directory(w.out).listSync().where((f) => p.basename(f.path).startsWith('.flux-')), isEmpty);
  }, skip: skip);

  test('playlist : nouveautés seulement, archive par format', () async {
    w.pages = {
      'liste.xml': '<?xml version="1.0"?><rss version="2.0"><channel><title>Ma liste</title>'
          '<item><title>Un</title><link>${w.url('court.mp4')}</link></item><item><title>Deux</title><link>${w.url('ton.mp3')}</link></item></channel></rss>',
    };
    DownloadSpec spec(Preset f, {bool all = false}) => DownloadSpec(url: w.url('liste.xml'), preset: f, playlist: true, redoAll: all);
    final first = await w.done(w.queue.enqueue(spec(Preset.mp3), entryCount: 2).id);
    expect(first.files.length, 2);
    final again = await w.done(w.queue.enqueue(spec(Preset.mp3)).id);
    expect([again.files.length, again.label], [0, 'Aucune nouveauté dans cette playlist']);
    expect((await w.done(w.queue.enqueue(spec(Preset.opus)).id)).files.length, 2);
    expect((await w.done(w.queue.enqueue(spec(Preset.mp3, all: true)).id)).files.length, 2);
  }, skip: skip);

  test('playlist Montage : ni une pause ni une annulation ne font perdre une vidéo', () async {
    w.pages = {
      'liste.xml': '<?xml version="1.0"?><rss version="2.0"><channel><title>Ma liste</title>'
          '<item><title>Un</title><link>${w.url('ton.mp4')}</link></item><item><title>Deux</title><link>${w.url('court.mp4')}</link></item></channel></rss>',
    };
    await File(p.join(_media!, 'court.mp4')).copy(p.join(_media!, 'ton.mp4'));
    final spec = DownloadSpec(url: w.url('liste.xml'), preset: Preset.montage, playlist: true);
    Future<Job> untilSecond() async {
      w.starts.clear();
      w.delayMs = 12;
      final j = w.queue.enqueue(spec);
      await w.until(j.id, (_) => w.starts.containsKey('court.mp4'));
      return j;
    }

    final a = await untilSecond();
    w.queue.cancel(a.id);
    await w.until(a.id, (j) => j.phase == JobPhase.cancelled, seconds: 5);
    await Future<void>.delayed(const Duration(milliseconds: 600));
    final b = await untilSecond();
    w.queue.pause(b.id);
    await w.until(b.id, (j) => j.phase == JobPhase.paused, seconds: 5);
    w.delayMs = 0;
    w.queue.resume(b.id);
    expect((await w.done(b.id)).files.length, 2);
    expect((await w.done(w.queue.enqueue(spec).id)).label, 'Aucune nouveauté dans cette playlist');
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(w.tempGone, isTrue);
  }, skip: skip);

  test('même vidéo redemandée, même nom en parallèle : aucun fichier écrasé', () async {
    final jobs = [
      for (final f in [Preset.mp4720, Preset.mp41080, Preset.montage, Preset.montage]) w.queue.enqueue(DownloadSpec(url: w.url('court.mp4'), preset: f)),
    ];
    final files = [for (final j in jobs) (await w.done(j.id)).files.single];
    expect(files.toSet().length, 4);
    expect(files.every((f) => File(f).existsSync()), isTrue);
    expect(w.library.items.value.length, 4);
  }, skip: skip);

  test('direct coupé par un plantage : récupérable, jamais effacé par « Effacer la liste »', () async {
    final j = w.queue.enqueue(DownloadSpec(url: w.url('direct.m3u8'), preset: Preset.mp41080, live: true), title: 'Mon direct');
    await w.close(keep: true);
    final temp = Directory(p.join(w.out, '.flux-temp', j.id))..createSync(recursive: true);
    for (final f in Directory(w.out).listSync(recursive: true).whereType<File>()) {
      f.deleteSync();
    }
    await Process.run(p.join(_bin!, Sys.exe('ffmpeg')), ['-v', 'error', '-i', p.join(_media!, 'court.mp4'), '-c', 'copy', '-f', 'mpegts', p.join(temp.path, 'direct.mp4.part')]);
    File(p.join(w.paths.dataDir, 'jobs.json')).writeAsStringSync(jsonEncode([j.copyWith(phase: JobPhase.downloading).toJson()]));
    final again = World();
    await again.open(reuse: w.root);
    w = again;
    expect([w.queue.byId(j.id)!.phase, w.queue.canRecover(w.queue.byId(j.id)!)], [JobPhase.error, true]);
    w.queue.clearFinished();
    expect(w.queue.byId(j.id), isNotNull);
    w.queue.recover(j.id);
    final d = await w.done(j.id);
    expect((await w.engine.probe(d.files.single)).durationSec, greaterThan(5));
  }, skip: skip);

  test('arrêt annulé : la file repart', () async {
    w.delayMs = 12;
    final j = w.queue.enqueue(DownloadSpec(url: w.url('court.mp4'), preset: Preset.mp41080));
    await w.until(j.id, (j) => (j.percent ?? 0) > 10);
    await w.queue.shutdown();
    w.delayMs = 0;
    await w.queue.reopen();
    await w.done(j.id);
  }, skip: skip);

  test('moteur retenu : échec signalé, puis nouvel essai réussi', () async {
    final blocked = Directory(p.join(w.paths.ytdlp, 'x'))..createSync(recursive: true);
    await w.engine.prepare();
    expect(w.engine.status.value.state, EngineState.failed);
    blocked.parent.deleteSync(recursive: true);
    await w.engine.ensureReady();
    expect(w.engine.status.value.state, EngineState.ready);
  }, skip: skip);

  test('fichier de données verrouillé ou mal encodé', () async {
    final dir = await Directory.systemTemp.createTemp('kzjson');
    final f = File(p.join(dir.path, 'library.json'))..writeAsStringSync('[1]');
    final files = JsonFiles(dir.path), held = f.openSync(mode: FileMode.append)..lockSync(FileLock.exclusive);
    // Hors de Windows, un verrou n'empêche pas la lecture : on retire le droit de lire.
    void readable(bool yes) => Sys.windows ? null : Process.runSync('/bin/chmod', [yes ? '644' : '000', f.path]);
    readable(false);
    await expectLater(files.read('library.json'), throwsA(isA<FileSystemException>()));
    readable(true);
    held
      ..unlockSync()
      ..closeSync();
    expect(await files.read('library.json'), [1]);
    f.writeAsBytesSync([0x5b, 0xff, 0xfe, 0x5d]);
    expect(await files.read('library.json'), isNull);
    expect(files.damaged.value, ['library.json']);
    await dir.delete(recursive: true);
  }, skip: skip);

  test('direct : arrêter et garder donne un fichier lisible', () async {
    for (final preset in [Preset.mp41080, Preset.mp3]) {
      final j = w.queue.enqueue(DownloadSpec(url: w.url('direct.m3u8'), preset: preset, live: true), title: 'Mon direct');
      await w.until(j.id, (j) => j.phase == JobPhase.downloading, seconds: 40);
      await Future<void>.delayed(const Duration(seconds: 7));
      expect(w.queue.byId(j.id)!.canPause, isFalse);
      w.queue.stopLive(j.id);
      final d = await w.done(j.id, seconds: 20);
      final probe = await w.engine.probe(d.files.single);
      expect(probe.durationSec, greaterThan(3), reason: d.files.single);
      expect(probe.hasVideo, preset == Preset.mp41080);
    }
  }, skip: skip);

  test('étiquettes et pochette : son identique dans les quatre formats', () async {
    final tags = TagService(w.engine, p.join(w.paths.dataDir, 'tmp'));
    Future<String> audio(String f) async => (await Process.run(p.join(_bin!, Sys.exe('ffmpeg')), ['-v', 'error', '-i', f, '-map', '0:a', '-c', 'copy', '-f', 'md5', '-'])).stdout as String;
    for (final ext in ['mp3', 'm4a', 'flac', 'opus']) {
      final f = await File(p.join(_media!, 'ton.$ext')).copy(p.join(w.root.path, 'été $ext.$ext'));
      final before = await audio(f.path);
      await tags.write(await tags.read(f.path), {TagField.title: 'L’été = 🎵; #1', TagField.artist: 'Zoé', TagField.year: '2026', TagField.track: '3/12'}, cover: SetCover(p.join(_media!, 'c.jpg')));
      var t = await tags.read(f.path);
      expect([t.tags[TagField.title], t.tags[TagField.artist], t.tags[TagField.year], t.tags[TagField.track]], ['L’été = 🎵; #1', 'Zoé', '2026', '3/12'], reason: ext);
      expect(t.cover, isNotNull, reason: ext);
      await tags.write(t, {TagField.album: 'Album'});
      t = await tags.read(f.path);
      expect([t.tags[TagField.album], t.tags[TagField.title], t.cover != null], ['Album', 'L’été = 🎵; #1', true], reason: ext);
      await tags.write(t, const {}, cover: const RemoveCover());
      t = await tags.read(f.path);
      expect([t.cover, t.tags[TagField.artist]], [null, 'Zoé'], reason: ext);
      expect(await audio(f.path), before, reason: ext);
    }
  }, skip: skip);

  test('abonnement : rien au départ, puis seulement les nouveautés', () async {
    String rss(List<String> n) => '<?xml version="1.0"?><rss version="2.0"><channel><title>Chaîne</title>${[for (final x in n) '<item><title>$x</title><link>${w.url('$x.mp4')}</link></item>'].join()}</channel></rss>';
    w.pages = {'flux.xml': rss(['a'])};
    final got = <String>[];
    final subs = SubscriptionService(w.files, w.engine, w.settings, onNew: (s, e) => got.add(e.title));
    final s = await subs.add(w.url('flux.xml'), intervalHours: 1);
    expect([s.title, got], ['Chaîne', <String>[]]);
    w.pages = {'flux.xml': rss(['b', 'a'])};
    expect(await subs.check(s.id), 1);
    expect(got, ['b']);
    await subs.update(s.id, enabled: false, follow: true);
    w.pages = {'flux.xml': rss(['c', 'b', 'a'])};
    await subs.check(s.id);
    expect(got, ['b']);
    expect(subs.feed.value.single.entry.title, 'c');
    await expectLater(subs.add(w.url('flux.xml')), throwsA(isA<FluxException>()));
  }, skip: skip);

  test('fichiers de la 1.0 repris et sauvegardés, fichier abîmé mis de côté', () async {
    final dir = await Directory.systemTemp.createTemp('kzv1');
    File(p.join(dir.path, 'settings.json')).writeAsStringSync('{"downloadDir":"E:\\\\V","defaultPreset":"flac","sponsorBlock":true,"autoUpdate":false}');
    File(p.join(dir.path, 'library.json')).writeAsStringSync('[{"id":"a","title":"T","filePath":"C:\\\\x.mp3","preset":"m4a"}]');
    File(p.join(dir.path, 'subscriptions.json')).writeAsStringSync('{abîmé');
    final f = JsonFiles(dir.path);
    await f.backupV1();
    final s = SettingsService(f, 'C:\\D');
    await s.load();
    expect([s.value.downloadDir, s.value.preset, s.value.sponsorMode, s.value.autoUpdate], ['E:\\V', Preset.flac, SponsorMode.remove, false]);
    final l = LibraryService(f);
    await l.load();
    await l.update('a', (i) => i.copyWith(favorite: true));
    expect(await f.read('subscriptions.json'), isNull);
    expect(f.damaged.value, ['subscriptions.json']);
    expect(File(p.join(dir.path, 'backup-v1', 'library.json')).readAsStringSync(), isNot(contains('favorite')));
    expect(dir.listSync().any((x) => x.path.contains('corrompu')), isTrue);
    await dir.delete(recursive: true);
  }, skip: skip);

  test('mise à jour : empreinte vérifiée, rien sans accord', () async {
    final exe = utf8.encode('MZ installeur'), sha = base64Encode(sha512.convert(exe).bytes);
    // Le manifeste exige https : on remplace seulement le transport.
    final name = 'maj${UpdateService.release.extension}', feed = 'updates/${UpdateService.release.feed}';
    UpdateService make(String hash, {bool installs = true}) {
      final proxy = _Rewrite(w.server.port);
      File(p.join(_media!, name)).writeAsBytesSync(exe);
      w.pages = {feed: 'version: 9.0.0\nfiles:\n  - url: $name\n    sha512: $hash\n    size: ${exe.length}\n'};
      return UpdateService(w.paths, clientFactory: () => proxy, installs: installs);
    }

    var u = make(sha);
    u.setConsent(null);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(u.state.value.status, UpdateStatus.idle);
    await u.check();
    expect([u.state.value.status, u.state.value.version], [UpdateStatus.downloaded, '9.0.0']);
    expect(await u.verify(), isTrue);
    Directory(w.paths.updates).listSync().whereType<File>().single.writeAsStringSync('altéré');
    expect([await u.verify(), await u.install(restart: true), u.state.value.status], [false, false, UpdateStatus.error]);
    u = make(base64Encode(sha512.convert([1]).bytes));
    await u.check();
    expect(u.state.value.status, UpdateStatus.error);
    expect(Directory(w.paths.updates).listSync(), isEmpty);
    // Mac et paquet .deb : la version est annoncée, rien n'est téléchargé.
    u = make(sha, installs: false);
    await u.check();
    expect([u.state.value.status, u.state.value.version], [UpdateStatus.available, '9.0.0']);
    expect(Directory(w.paths.updates).listSync(), isEmpty);
    File(p.join(_media!, name)).deleteSync();
  }, skip: skip);
}

class _StderrLog extends FluxLog {
  _StderrLog() : super('');
  @override
  void call(Object? message) => stderr.writeln('JOURNAL $message');
}

/// Redirige https://flux.kayzen-lyon.com vers le serveur d'essai.
class _Rewrite implements HttpClient {
  _Rewrite(this.port);
  final int port;
  final _c = HttpClient();
  @override
  Duration? connectionTimeout;
  @override
  Future<HttpClientRequest> getUrl(Uri url) =>
      _c.getUrl(Uri.parse('http://127.0.0.1:$port${url.path.contains('/maj.') ? '/${url.pathSegments.last}' : url.path}'));
  @override
  void close({bool force = false}) {}
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}
