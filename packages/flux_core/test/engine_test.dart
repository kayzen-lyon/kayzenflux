import 'package:flux_core/flux_core.dart';
import 'package:test/test.dart';

const _url = 'https://example.com/v/1';
const _ctx = EngineContext(outputDir: r'C:\Videos');

List<String> _args(DownloadSpec s, [EngineContext c = _ctx]) => buildDownloadArgs(s, c);
String _after(List<String> a, String k) => a[a.indexOf(k) + 1];

void main() {
  group('adresses', () {
    for (final u in ['http://[::ffff:127.0.0.1]/', 'http://[::ffff:7f00:1]/', 'http://127.0.0.1./', 'http://017700000001/', 'http://[0:0:0:0:0:0:0:1]:8080/', 'http://[0:0:0:0:0:ffff:127.0.0.1]/', 'http://[::]/', 'http://[fd12::1]/', 'http://[febf::1]/', 'http://[2002:7f00:1::]/', 'http://[64:ff9b::192.168.1.1]/']) {
      test('refuse $u', () => expect(validateUrl(u), isA<UrlRefused>()));
    }
    test('IPv6 publique acceptée', () => expect(validateUrl('https://[2001:4860:4860::8888]/a'), isA<UrlOk>()));
    test('mode test', () => expect(validateUrl('http://127.0.0.1:80/a', allowLocal: true), isA<UrlOk>()));
    test('null et texte collé', () {
      expect(validateUrl(null), isA<UrlRefused>());
      expect(firstUrlIn('regarde (https://x.test/a), super'), 'https://x.test/a');
      expect(firstUrlIn('rien'), isNull);
    });
  });

  group('arguments', () {
    test('jamais d’option de contournement', () {
      for (final p in Preset.values) {
        final a = _args(DownloadSpec(url: _url, preset: p, embedMetadata: true, subtitles: true, playlist: true)).join(' ');
        expect(a, isNot(matches(RegExp('--cookies|--allow-unplayable|--exec|--username|--password|--netrc'))));
      }
    });
    test('extrait : section, suffixe, pas de coupe ni de chapitres', () {
      final a = _args(const DownloadSpec(url: _url, preset: Preset.mp41080, clipStart: 80, clipEnd: 225.5, clipPrecise: true, sponsorMode: SponsorMode.remove, splitChapters: true));
      expect(_after(a, '--download-sections'), '*80-225.500');
      expect(_after(a, '-o'), contains('(1m20s-3m45s).%(ext)s'));
      expect(a, contains('--force-keyframes-at-cuts'));
      expect(a, isNot(contains('--split-chapters')));
      expect(a.join(' '), isNot(contains('sponsorblock')));
      final open = _args(const DownloadSpec(url: _url, preset: Preset.mp3, clipStart: 5));
      expect(_after(open, '--download-sections'), '*5-inf');
      expect(open, isNot(contains('--force-keyframes-at-cuts')));
    });
    test('combinaisons impossibles', () {
      expect(() => _args(const DownloadSpec(url: _url, preset: Preset.mp3, clipStart: 1, playlist: true)), throwsA(isA<ArgsException>()));
      expect(() => _args(const DownloadSpec(url: _url, preset: Preset.mp3, clipStart: 1, live: true)), throwsA(isA<ArgsException>()));
      expect(() => _args(const DownloadSpec(url: _url, preset: Preset.mp41080, container: VideoContainer.webm, codec: VideoCodec.h264)), throwsA(isA<ArgsException>()));
    });
    test('conteneurs et codecs', () {
      final webm = _args(const DownloadSpec(url: _url, preset: Preset.mp41080, container: VideoContainer.webm, embedMetadata: true, subtitles: true));
      expect(_after(webm, '--merge-output-format'), 'webm');
      expect(webm, isNot(contains('--embed-thumbnail')));
      expect(webm, isNot(contains('--embed-subs')));
      expect(_after(_args(const DownloadSpec(url: _url, preset: Preset.mp41080, container: VideoContainer.webm, codec: VideoCodec.av1)), '-f'), contains('av01'));
      expect(_after(_args(const DownloadSpec(url: _url, preset: Preset.mp41080, container: VideoContainer.webm, codec: VideoCodec.vp9)), '-f'), contains('vp0?9'));
      final mkv = _args(const DownloadSpec(url: _url, preset: Preset.mp42160, container: VideoContainer.mkv, codec: VideoCodec.av1));
      expect(_after(mkv, '-S'), startsWith('vcodec:av01'));
      expect(_after(mkv, '--merge-output-format'), 'mkv');
      expect(_after(_args(const DownloadSpec(url: _url, preset: Preset.montage)), '--merge-output-format'), 'mkv');
    });
    test('WAV sans pochette', () => expect(_args(const DownloadSpec(url: _url, preset: Preset.wav, embedMetadata: true)), isNot(contains('--embed-thumbnail'))));
    test('SponsorBlock choisi', () {
      final a = _args(const DownloadSpec(url: _url, preset: Preset.mp3, sponsorMode: SponsorMode.mark, sponsorCategories: [SponsorCategory.intro, SponsorCategory.music_offtopic]));
      expect(_after(a, '--sponsorblock-mark'), 'intro,music_offtopic');
    });
    test('sous-titres choisis', () {
      final a = _args(const DownloadSpec(url: _url, preset: Preset.mp41080, subtitles: true, subLangs: ['es'], autoSubs: true, subsAsFile: true));
      expect(_after(a, '--sub-langs'), 'es.*,-live_chat');
      expect(a, contains('--write-auto-subs'));
      expect(a, isNot(contains('--embed-subs')));
    });
    test('direct', () {
      final a = _args(const DownloadSpec(url: _url, preset: Preset.mp41080, live: true, liveFromStart: true, waitForLive: true, sponsorMode: SponsorMode.remove, subtitles: true),
          const EngineContext(outputDir: r'C:\V', fragments: 8));
      expect(a, containsAll(['--hls-use-mpegts', '--live-from-start', '--wait-for-video']));
      expect(a, isNot(contains('-N')));
      expect(a, isNot(contains('--write-subs')));
      expect(_args(const DownloadSpec(url: _url, preset: Preset.mp41080, live: true)), contains('--no-live-from-start'));
    });
    test('contexte : temporaire, moteur JS, fragments, débit, archive', () {
      const c = EngineContext(outputDir: r'C:\V', tempDir: r'C:\T', denoPath: r'C:\d.exe', fragments: 99, limitRateBytes: 1000, archiveFile: r'C:\a');
      final a = _args(const DownloadSpec(url: _url, preset: Preset.mp3, playlist: true), c);
      expect(a, containsAll([r'temp:C:\T', r'deno:C:\d.exe', '--limit-rate', '--download-archive']));
      expect(_after(a, '-N'), '8');
      expect(_args(const DownloadSpec(url: _url, preset: Preset.mp3, playlist: true, redoAll: true), c), contains('--download-archive'));
      expect(buildInfoArgs(_url, denoPath: r'C:\d.exe'), contains(r'deno:C:\d.exe'));
      expect(buildFeedArgs(_url, 5, denoPath: r'C:\d.exe'), contains(r'deno:C:\d.exe'));
    });
  });

  group('nouveaux messages', () {
    test('disque, format, direct', () {
      expect(classifyEngineError('[Errno 28] No space left on device').code, EngineErrorCode.disk);
      expect(classifyEngineError('Requested format is not available').code, EngineErrorCode.format);
      expect(classifyEngineError('This live event will begin in 3 hours').code, EngineErrorCode.live);
      expect(const FluxException('a', 'b').toString(), 'b');
    });
    test('attente du direct', () => expect(parseEngineLine('[wait] Waiting for 00:30'), isA<PhaseEvent>()));
    // Libellés différents de la 1.0 : les segments peuvent maintenant être marqués sans être coupés.
    test('segments et chapitres', () {
      expect((parseEngineLine('[ModifyChapters] a') as PhaseEvent).label, 'Traitement des segments sponsorisés');
      expect((parseEngineLine('[SplitChapters] a') as PhaseEvent).label, 'Découpage en chapitres');
    });
  });

  test('informations : direct, chapitres, langues', () {
    final i = parseInfoJson('{"id":"a","live_status":"is_live","chapters":[{},{}],"subtitles":{"fr":[],"live_chat":[]},"formats":[{"height":720,"dynamic_range":"HDR10"}]}');
    expect(i.isLive, isTrue);
    expect(i.chapterCount, 2);
    expect(i.subtitleLangs, ['fr']);
    expect(i.formats.single.hdr, isTrue);
    expect(parseInfoJson('{"id":"a","live_status":"is_upcoming"}').isUpcoming, isTrue);
    expect(parseInfoJson('{"id":"a","is_live":true}').isLive, isTrue);
  });

  group('taille estimée', () {
    final info = parseInfoJson('{"id":"a","duration":100,"formats":['
        '{"ext":"m4a","vcodec":"none","acodec":"mp4a","abr":128,"filesize":1600000},{"ext":"webm","vcodec":"none","acodec":"opus","abr":130,"filesize":1625000},'
        '{"height":1080,"vcodec":"avc1","acodec":"none","tbr":4000,"filesize":50000000},{"height":1080,"vcodec":"vp9","acodec":"none","tbr":3000},'
        '{"height":2160,"vcodec":"av01","acodec":"none","tbr":12000,"filesize_approx":150000000}]}');
    double? est(Preset p, {VideoContainer c = VideoContainer.mp4, VideoCodec k = VideoCodec.auto, double? s, double? e}) =>
        estimateBytes(info, DownloadSpec(url: _url, preset: p, container: c, codec: k, clipStart: s, clipEnd: e));
    test('audio', () {
      expect(est(Preset.mp3), 4000000);
      expect(est(Preset.wav), 19200000);
      expect(est(Preset.flac), isNull);
      expect(est(Preset.m4a), 1600000);
      expect(est(Preset.opus), 1625000);
    });
    test('vidéo', () {
      expect(est(Preset.mp41080), 51625000);
      expect(est(Preset.mp42160), 151625000);
      expect(est(Preset.mp41080, c: VideoContainer.webm), 37500000 + 1625000);
      expect(est(Preset.mp41080, k: VideoCodec.vp9), 37500000 + 1625000);
      expect(est(Preset.mp4720), isNull);
      expect(est(Preset.montage), isNull);
    });
    test('extrait au prorata', () => expect(est(Preset.mp3, s: 10, e: 35), 1000000));
    test('inconnue', () {
      expect(estimateBytes(parseInfoJson('{"id":"p","entries":[]}'), const DownloadSpec(url: _url, preset: Preset.mp3)), isNull);
      expect(estimateBytes(parseInfoJson('{"id":"p"}'), const DownloadSpec(url: _url, preset: Preset.mp3, clipEnd: 3)), isNull);
      final direct = parseInfoJson('{"id":"d","duration":10,"formats":[{"ext":"mp4","height":480,"filesize":900}]}');
      expect(estimateBytes(direct, const DownloadSpec(url: _url, preset: Preset.mp41080)), 900);
    });
  });

  group('noms et temps', () {
    test('noms Windows', () {
      expect(safeFileName('a<b>:c/d?'), 'a_b__c_d_');
      expect(safeFileName('CON'), '_CON');
      expect(safeFileName('nul.txt'), '_nul.txt');
      expect(safeFileName(' ... '), 'Sans titre');
      expect(safeFileName('fin. '), 'fin');
      expect(safeFileName('abc🎵', maxLength: 4), 'abc');
      expect(clipSuffix(3661, null), '1h1m1s-fin');
      expect(clipSuffix(3600, 3605), '1h0m0s-1h0m5s');
      expect([subtitleRank('a.fr-orig.srt'), subtitleRank('a.fr.srt'), subtitleRank('a.en.srt'), subtitleRank('a.es.srt')], [0, 1, 2, 3]);
      expect(FilenameTemplate.tryParse('x'), isNull);
      expect(clock(3725), '1:02:05');
    });
    test('minutage', () {
      expect(parseTimecode('80'), 80);
      expect(parseTimecode('1:20'), 80);
      expect(parseTimecode('1:02:03,5'), 3723.5);
      for (final bad in ['', 'a', '1:75', '1:80:00', '-3', '1:2:3:4']) {
        expect(parseTimecode(bad), isNull, reason: bad);
      }
      expect(checkClip(null, null, 10), isNotNull);
      expect(checkClip(5, 5, 10), isNotNull);
      expect(checkClip(11, null, 10), isNotNull);
      expect(checkClip(1, 20, 10), isNotNull);
      expect(checkClip(1, 9, 10), isNull);
    });
    test('plage horaire à cheval sur minuit', () {
      expect(inTimeWindow(23 * 60, 22 * 60, 6 * 60), isTrue);
      expect(inTimeWindow(5 * 60, 22 * 60, 6 * 60), isTrue);
      expect(inTimeWindow(12 * 60, 22 * 60, 6 * 60), isFalse);
      expect(inTimeWindow(9 * 60, 8 * 60, 18 * 60), isTrue);
      expect(inTimeWindow(9 * 60, 8 * 60, 8 * 60), isFalse);
    });
  });

  group('flux', () {
    const atom = '<?xml version="1.0"?><feed xmlns:yt="http://y" xmlns:media="http://m" xmlns="http://www.w3.org/2005/Atom"><title>Chaîne</title>'
        '<entry><id>yt:video:abc</id><yt:videoId>abc</yt:videoId><title>A &amp; B</title><link rel="alternate" href="https://x.test/abc"/><published>2026-12-20T10:00:00+00:00</published>'
        '<media:group><media:thumbnail url="https://i.test/a.jpg"/></media:group></entry><entry><title>sans lien</title></entry></feed>';
    test('Atom', () {
      final f = parseAtom(atom);
      expect(f.title, 'Chaîne');
      expect(f.entries.single.id, 'abc');
      expect(f.entries.single.title, 'A & B');
      expect(f.entries.single.published, DateTime.utc(2026, 12, 20, 10));
      expect(f.entries.single.thumbnail, 'https://i.test/a.jpg');
    });
    test('refuse les entités', () => expect(() => parseAtom('<!DOCTYPE x [<!ENTITY a "b">]><feed/>'), throwsFormatException));
    test('adresse publique', () {
      final id = 'UC${'a' * 22}';
      expect(publicFeedUrl('https://www.youtube.com/channel/$id'), endsWith('channel_id=$id'));
      expect(publicFeedUrl('https://www.youtube.com/@nom', channelId: id), endsWith('channel_id=$id'));
      expect(publicFeedUrl('https://www.youtube.com/@nom'), isNull);
      expect(publicFeedUrl('https://www.youtube.com/playlist?list=PL1234567890'), endsWith('playlist_id=PL1234567890'));
      expect(publicFeedUrl('https://vimeo.com/a'), isNull);
      expect(publicFeedUrl('https://www.youtube.com/feeds/videos.xml?channel_id=$id'), endsWith(id));
    });
    test('vignettes et dates du moteur', () {
      final f = parseFeed({'channel_id': 'UCx', 'entries': [{'id': 'a', 'url': 'https://x.test/a', 'timestamp': 1000, 'thumbnails': [{'url': 'https://i.test/1.jpg'}]}]});
      expect(f.channelId, 'UCx');
      expect(f.entries.single.thumbnail, 'https://i.test/1.jpg');
      expect(f.entries.single.published!.millisecondsSinceEpoch, 1000000);
    });
  });

  test('lien de l’extension', () {
    expect(parseDeepLink('kayzenflux://add?url=https%3A%2F%2Fx.test%2Fa%3Fb%3Dc'), 'https://x.test/a?b=c');
    expect(parseDeepLink('kayzenflux:add?url=https%3A%2F%2Fx.test%2F'), 'https://x.test/');
    expect(parseDeepLink('KAYZENFLUX://add/?url=https%3A%2F%2Fx.test%2F'), 'https://x.test/');
    for (final bad in ['kayzenflux://run?url=https%3A%2F%2Fx.test', 'https://x.test', 'kayzenflux://add', 'kayzenflux://add?url=file%3A%2F%2F%2Fc', 'kayzenflux://add?url=%', 'kayzenflux://add?url=https%3A%2F%2Fu%3Ap%40x.test', 'kayzenflux://add?url=${'a' * 5000}']) {
      expect(parseDeepLink(bad), isNull, reason: bad);
    }
  });

  test('journal sans donnée personnelle', () {
    final s = redact(r'Échec https://x.test/a?b=1 dans C:\Users\Moi\Vidéos\a b.mp4: erreur et \\srv\part\f puis /home/moi/x 00000000-0000-4000-8000-000000000000');
    expect(s, isNot(matches(RegExp(r'x\.test|Users|Moi|srv|/home|0000-4000'))));
    expect(redact('a' * 900).length, 300);
    expect(redact(r"Cannot open file, path = 'C:\Vidéos\L'été d'Anna.mp4' (OS Error 2)"), "Cannot open file, path = '[chemin]' (OS Error 2)");
    expect(redact('ERROR: [youtube] dQw4w9WgXcQ: Video unavailable'), 'ERROR: [youtube] [id]: Video unavailable');
  });
}
