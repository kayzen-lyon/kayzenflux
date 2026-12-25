import 'package:flux_core/flux_core.dart';
import 'package:test/test.dart';

final _now = DateTime.utc(2026, 12, 25, 12);
Settings _files(Object? a, Object? b) => Settings.fromFiles(a, b, downloadDir: r'C:\D');
Job _job({JobPhase phase = JobPhase.downloading, bool live = false, JobKind kind = JobKind.download}) => Job(
    id: 'a1', kind: kind, title: 'T', createdAt: _now, phase: phase, percent: 40, spec: DownloadSpec(url: 'https://x.test/', preset: Preset.mp3, live: live));

void main() {
  group('réglages', () {
    test('valeurs par défaut et aller-retour', () {
      final s = Settings.defaults(downloadDir: r'C:\D');
      expect([s.preset, s.maxParallel, s.autoUpdate, s.sponsorMode], [Preset.mp41080, 2, null, SponsorMode.off]);
      expect(s.toV1Json(), {
        'downloadDir': r'C:\D', 'defaultPreset': 'mp4-1080', 'sponsorBlock': false, 'embedMetadata': true, 'subtitles': false, 'maxParallel': 2, 'filenameTemplate': 'title-id',
        'normalizeAudio': false, 'transcript': false, 'autoUpdate': null, 'whisperModel': 'base', 'whisperLanguage': 'auto',
      });
      final t = s.patch({'preset': 'wav', 'theme': 'dark', 'sponsorMode': 'mark', 'subLangs': ['es', 'es', '!'], 'window': [1, 2, 3, 4], 'volume': 0.4});
      final r = _files(t.toV1Json(), t.toV2Json());
      expect(r.toV2Json(), t.toV2Json());
      expect([r.preset, r.theme, r.sponsorMode, r.subLangs, r.window], [Preset.wav, AppThemeMode.dark, SponsorMode.mark, ['es'], [1.0, 2.0, 3.0, 4.0]]);
    });
    test('reprend les réglages de la 1.0', () {
      final s = _files({'downloadDir': r'E:\V', 'defaultPreset': 'flac', 'sponsorBlock': true, 'autoUpdate': false, 'maxParallel': 10}, null);
      expect([s.downloadDir, s.preset, s.sponsorMode, s.autoUpdate, s.maxParallel], [r'E:\V', Preset.flac, SponsorMode.remove, false, 6]);
    });
    test('un changement fait dans la 1.0 l’emporte', () {
      final s = _files({'defaultPreset': 'opus', 'sponsorBlock': false}, {'preset': 'wav', 'sponsorMode': 'remove'});
      expect([s.preset, s.sponsorMode], [Preset.opus, SponsorMode.off]);
      expect(_files({'defaultPreset': 'flac'}, {'preset': 'wav'}).preset, Preset.wav);
    });
    test('valeur invalide ignorée, consentement gardé', () {
      final s = Settings.defaults(downloadDir: r'C:\D').patch({'autoUpdate': true});
      final t = s.patch({'autoUpdate': 'oui', 'maxParallel': 99, 'downloadDir': '--exec', 'theme': 3, 'inconnu': 1, 'container': 'avi', 'window': 'x', 'volume': 8});
      expect(t.toV1Json(), s.toV1Json());
      expect(t.toV2Json(), s.toV2Json());
      expect(t.patch({'autoUpdate': null}).autoUpdate, isNull);
      expect(_files('x', [1]).preset, Preset.mp41080);
    });
    test('accès typés', () {
      final s = Settings.defaults(downloadDir: 'x');
      expect([s.embedMetadata, s.subtitles, s.normalizeAudio, s.transcript, s.autoSubs, s.subsAsFile, s.scheduleOn, s.notifyDone, s.notifyError, s.taskbarProgress, s.watchClipboard, s.resumeOnStart],
          [true, false, false, false, false, false, false, true, true, true, false, true]);
      expect([s.fragments, s.limitRate, s.scheduleStart, s.scheduleEnd, s.scheduleRate, s.volume, s.playbackRate], [4, 0, 480, 1080, 1024, 1.0, 1.0]);
      expect([s.closeAction, s.container, s.codec, s.whisperModel, s.whisperLanguage, s.ollamaModel, s.filenameTemplate, s.sponsorCategories.length, s.window],
          [CloseAction.ask, VideoContainer.mp4, VideoCodec.auto, WhisperModel.base, 'auto', '', FilenameTemplate.titleId, 3, null]);
    });
  });

  group('téléchargement enregistré', () {
    test('aller-retour', () {
      const s = DownloadSpec(url: 'https://x.test/', preset: Preset.mp42160, container: VideoContainer.mkv, codec: VideoCodec.av1, clipStart: 1.5, clipPrecise: true, sponsorCategories: [SponsorCategory.intro], maxDurationSec: 60);
      expect(DownloadSpec.fromJson(s.toJson())!.toJson(), s.toJson());
      expect(DownloadSpec.fromJson({'url': 'x'}), isNull);
      expect(DownloadSpec.fromJson(3), isNull);
    });
    test('définition réelle du fichier', () {
      expect(actualLabel('MP4 · 1080p', 1280, 720), 'MP4 · 720p');
      expect(actualLabel('MP4 · 1080p', 1920, 804), 'MP4 · 1080p');
      expect(actualLabel('MP4 · 4K · AV1', 1080, 1920), 'MP4 · 1080p · AV1');
      expect(actualLabel('MP4 · 4K', 3840, 1600), 'MP4 · 4K');
      expect([actualLabel('MP3', 1280, 720), actualLabel('MP4 · 720p', null, null)], ['MP3', 'MP4 · 720p']);
    });
    test('libellés', () {
      const s = DownloadSpec(url: 'u', preset: Preset.mp42160, codec: VideoCodec.av1, sponsorMode: SponsorMode.remove, subtitles: true, transcript: true, splitChapters: true);
      expect(s.profileLabel, 'MP4 · 4K · AV1');
      expect(s.optionLabels, ['SponsorBlock', 'Chapitres', 'Transcription', 'Sous-titres']);
      expect(const DownloadSpec(url: 'u', preset: Preset.mp3, normalizeAudio: true, clipEnd: 3).optionLabels, ['Extrait', 'Volume normalisé']);
      expect(const DownloadSpec(url: 'u', preset: Preset.wav).profileLabel, 'WAV');
      expect(const DownloadSpec(url: 'u', preset: Preset.montage, container: VideoContainer.webm).effectiveContainer, VideoContainer.mp4);
    });
  });

  group('file', () {
    test('aller-retour et données abîmées', () {
      final j = _job().copyWith(files: ['a'], error: () => 'e', errorCode: EngineErrorCode.geo, errorAction: ErrorAction.retry, finishedAt: () => _now);
      expect(Job.fromJson(j.toJson())!.toJson(), j.toJson());
      expect(Job.fromJson({...j.toJson(), 'id': r'..\x'}), isNull);
      expect(Job.fromJson({...j.toJson(), 'spec': null}), isNull);
      expect(Job.fromJson(null), isNull);
    });
    test('redémarrage', () {
      expect(_job().afterRestart(resume: true).phase, JobPhase.queued);
      expect(_job().afterRestart(resume: false).phase, JobPhase.paused);
      expect(_job(phase: JobPhase.paused).afterRestart(resume: true).phase, JobPhase.paused);
      expect(_job(phase: JobPhase.done).afterRestart(resume: true).phase, JobPhase.done);
      expect(_job(live: true).afterRestart(resume: true).phase, JobPhase.error);
      expect(_job(kind: JobKind.summary).afterRestart(resume: true).phase, JobPhase.error);
    });
    test('pause possible', () {
      expect(_job().canPause, isTrue);
      expect(_job(live: true).canPause, isFalse);
      expect(_job(phase: JobPhase.processing).canPause, isFalse);
      expect(_job(phase: JobPhase.fetching).phase.isActive, isTrue);
    });
  });

  group('bibliothèque', () {
    LibraryItem item(String t, {int size = 1, int day = 1, String file = 'a.mp3', String? author}) => LibraryItem.create(
        id: t, title: t, preset: Preset.wav, filePath: 'C:\\$file', fileName: file, sizeBytes: size, createdAt: DateTime.utc(2026, 1, day), author: author, profile: 'WAV');
    test('garde les champs inconnus et reste lisible par la 1.0', () {
      final i = LibraryItem.fromJson({...item('x').toJson(), 'futur': 1})!.copyWith(favorite: true, summaryPath: 's', transcriptPath: 't');
      expect(i.toJson(), containsPair('futur', 1));
      expect(i.toJson(), containsPair('preset', 'flac'));
      expect([i.formatLabel, i.favorite, i.summaryPath, i.transcriptPath, i.isAudio], ['WAV', true, 's', 't', true]);
      expect(LibraryItem.fromJson({'id': 'a'}), isNull);
      final old = LibraryItem.fromJson({'id': 'a', 'filePath': r'C:\v\b.mp4', 'preset': 'mp4-720'})!;
      expect([old.fileName, old.title, old.formatLabel, old.isAudio, old.sizeBytes, old.durationSec, old.thumbnail, old.sourceUrl], ['b.mp4', 'b.mp4', '720p', false, 0, null, null, '']);
    });
    test('recherche et tri', () {
      final l = [item('Été à Lyon', size: 5, day: 1, author: 'Zoé'), item('Hiver', size: 9, day: 3, file: 'b.mp4'), item('Automne', size: 1, day: 2)];
      expect(filterLibrary(l, query: 'ete zoe').single.title, 'Été à Lyon');
      expect([for (final i in filterLibrary(l)) i.title], ['Hiver', 'Automne', 'Été à Lyon']);
      expect(filterLibrary(l, sort: LibrarySort.oldest).first.title, 'Été à Lyon');
      expect(filterLibrary(l, sort: LibrarySort.title).first.title, 'Automne');
      expect(filterLibrary(l, sort: LibrarySort.size).first.title, 'Hiver');
      expect(filterLibrary(l, audio: false).single.title, 'Hiver');
      expect(filterLibrary(l, favorites: true), isEmpty);
    });
  });

  group('abonnements', () {
    final s = Subscription(id: 's', url: 'https://x.test', title: 'C', preset: Preset.wav, createdAt: _now, seen: const ['a']);
    const e = [FeedEntry(id: 'b', title: 'B', url: 'https://x.test/b'), FeedEntry(id: 'a', title: 'A', url: 'https://x.test/a'), FeedEntry(id: 'b', title: 'B', url: 'https://x.test/b')];
    test('aller-retour', () {
      expect(Subscription.fromJson(s.toJson())!.toJson(), s.toJson());
      expect(s.toJson(), containsPair('preset', 'flac'));
      expect(Subscription.fromJson({'id': 'a', 'url': 'u', 'intervalHours': 7, 'preset': 'x'})!.intervalHours, 6);
      expect(Subscription.fromJson(1), isNull);
    });
    test('nouveautés et échéance', () {
      final (fresh, next) = s.merge(e, _now);
      expect([for (final f in fresh) f.id], ['b']);
      expect(next.seen, ['b', 'a']);
      expect(next.isDue(_now.add(const Duration(hours: 5))), isFalse);
      expect(next.isDue(_now.add(const Duration(hours: 6))), isTrue);
      expect(s.copyWith(enabled: false).isDue(_now), isFalse);
      expect(s.copyWith(enabled: false, follow: true).isDue(_now), isTrue);
      final many = [for (var i = 0; i < 600; i++) FeedEntry(id: '$i', title: '', url: '')];
      expect(s.merge(many, _now).$2.seen.length, maxSeen);
    });
    test('fil', () {
      FeedItem f(String id, int daysAgo, {DateTime? pub}) =>
          FeedItem(entry: FeedEntry(id: id, title: id, url: 'https://x.test/$id', published: pub), subscriptionId: 's', channel: 'C', foundAt: _now.subtract(Duration(days: daysAgo)));
      final merged = mergeFeed([f('a', 1).copyWith(hidden: true), f('vieux', 100)], [f('a', 0), f('b', 0)], _now);
      expect([for (final i in merged) i.entry.id], ['b', 'a']);
      expect(merged.last.hidden, isTrue);
      expect(FeedItem.fromJson(merged.last.toJson())!.toJson(), merged.last.toJson());
      expect(FeedItem.fromJson({}), isNull);
      expect(FeedItem.fromJson(0), isNull);
    });
  });

  group('import', () {
    test('CSV Takeout avec guillemets et colonnes traduites', () {
      final p = parseSubscriptionImport('\uFEFFID des chaînes,URL des chaînes,Titres des chaînes\r\nUC1,http://www.youtube.com/channel/UC1,"Nom, ""cité"""\r\nUC1,https://youtube.com/channel/UC1/videos,Double\r\n,http://localhost/x,Mal\r\n');
      expect([p.items.single.url, p.items.single.title], ['https://www.youtube.com/channel/UC1', 'Nom, "cité"']);
      expect([p.duplicates, p.invalid], [1, 1]);
    });
    test('NewPipe, OPML et doublons existants', () {
      expect(parseSubscriptionImport('{"subscriptions":[{"service_id":0,"url":"https://x.test/c","name":"C"}]}').items.single.title, 'C');
      const subs = [ImportedSubscription('https://x.test/a', 'A & B')];
      expect(parseSubscriptionImport(exportOpml(subs)).items.single.title, 'A & B');
      expect(parseSubscriptionImport(exportSubscriptionsJson(subs)).items.single.url, 'https://x.test/a');
      expect(parseSubscriptionImport(exportSubscriptionsJson(subs), existing: ['https://www.x.test/a/']).duplicates, 1);
      final opml = parseSubscriptionImport('<opml><body><outline text="F" xmlUrl="https://www.youtube.com/feeds/videos.xml?channel_id=UC9"/></body></opml>');
      expect(opml.items.single.url, 'https://www.youtube.com/channel/UC9');
    });
    test('refus', () {
      for (final bad in ['', '{', '{"a":1}', '<!DOCTYPE a><opml/>', '<opml/>', 'a,b,c']) {
        expect(() => parseSubscriptionImport(bad), throwsA(isA<FluxException>()), reason: bad);
      }
    });
  });

  group('mise à jour', () {
    final sha = '${'A' * 86}==';
    String yml({String v = '2.0.0', String url = 'kayzen-flux-2.0.0-win-x64.exe', String? s}) => 'version: $v\nfiles:\n  - url: $url\n    sha512: ${s ?? sha}\n    size: 12\npath: $url\nsha512: ${s ?? sha}\n';
    test('manifeste', () {
      final m = parseManifest(yml());
      expect([m.version, '${m.url}', m.size], ['2.0.0', 'https://flux.kayzen-lyon.com/updates/kayzen-flux-2.0.0-win-x64.exe', 12]);
      for (final bad in [yml(url: 'http://flux.kayzen-lyon.com/a.exe'), yml(url: 'https://evil.test/a.exe'), yml(url: 'a.bat'), yml(s: 'court'), yml(v: 'abc'), 'x', '- 1', ': : :']) {
        expect(() => parseManifest(bad), throwsA(isA<FluxException>()), reason: bad);
      }
    });
    test('manifeste : type de fichier selon le système', () {
      final m = parseManifest(yml(url: 'kayzen-flux-2.0.0-linux-x86_64.AppImage'), extension: '.AppImage');
      expect('${m.url}', endsWith('/updates/kayzen-flux-2.0.0-linux-x86_64.AppImage'));
      expect(() => parseManifest(yml(), extension: '.AppImage'), throwsA(isA<FluxException>()));
    });
    test('versions', () {
      expect(isNewer('2.0.0', '1.0.0'), isTrue);
      expect(isNewer('1.10.0', '1.9.9'), isTrue);
      expect(isNewer('2.0.0', '2.0.0'), isFalse);
      expect(isNewer('1.9.0', '2.0.0'), isFalse);
      expect(isNewer('2.1.0-beta', '2.0.0'), isFalse);
      expect(isNewer('2.0.0', '2.0.0-rc1'), isTrue);
      expect(isNewer('x', '2.0.0'), isFalse);
    });
    test('une mise à jour prête reste prête', () {
      const s = UpdateState(currentVersion: '2.0.0');
      final d = s.next(UpdateStatus.downloading, version: '2.1.0', percent: 140);
      expect([d.percent, d.version], [100, '2.1.0']);
      final r = d.next(UpdateStatus.downloaded, at: _now);
      expect(r.next(UpdateStatus.error, message: 'x').status, UpdateStatus.downloaded);
      expect(const UpdateState(currentVersion: '1', status: UpdateStatus.unavailable).next(UpdateStatus.checking).status, UpdateStatus.unavailable);
    });
  });

  test('erreurs locales', () {
    expect(transcriptionError('busy').message, isNotEmpty);
    expect(summaryError('timeout').code, 'timeout');
  });
}
