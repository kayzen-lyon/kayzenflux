import 'dart:convert';

import 'package:flux_core/flux_core.dart';
import 'package:test/test.dart';

const _page = 'https://www.exemple.fr/article/1';
PageScan _scan(String body) => scanPage('<html><head><title>Ma page</title></head><body>$body</body></html>', _page);
List<String> _urls(String body) => [for (final m in _scan(body).media) m.url];

/// Page Next.js : les données arrivent en morceaux, dans des chaînes JSON.
String _flight(Object? data, {String text = ''}) {
  final rows = '${text.isEmpty ? '' : '1f:T${utf8.encode(text).length.toRadixString(16)},$text'}5:${jsonEncode(data)}\n';
  final cut = rows.length ~/ 2;
  return [for (final part in [rows.substring(0, cut), rows.substring(cut)]) '<script>self.__next_f.push([1,${jsonEncode(part)}])</script>'].join();
}

void main() {
  test('lecteurs de la page : adresses relatives, sources multiples, titre', () {
    final s = _scan('<video title="Clip" poster="/p.jpg"><source src="/m/a.mp4?x=1&amp;y=2"></video><audio src="son.mp3"></audio>');
    expect(s.title, 'Ma page');
    expect(s.media.first.url, 'https://www.exemple.fr/m/a.mp4?x=1&y=2');
    expect(s.media.first.thumbnail, 'https://www.exemple.fr/p.jpg');
    expect(s.media.last.url, 'https://www.exemple.fr/article/son.mp3');
    expect(s.media.last.audio, isTrue);
  });

  test('lecteurs intégrés connus, y compris chargés plus tard', () {
    expect(
      _urls('<iframe src="https://www.youtube-nocookie.com/embed/aqz-KE-bpKQ?rel=0"></iframe>'
          '<iframe data-src="//player.vimeo.com/video/76979871?h=abc"></iframe>'
          '<iframe src="https://www.dailymotion.com/embed/video/x7tgad0"></iframe>'
          '<iframe src="https://w.soundcloud.com/player/?url=https%3A//soundcloud.com/a/b&color=red"></iframe>'),
      ['https://www.youtube.com/watch?v=aqz-KE-bpKQ', 'https://player.vimeo.com/video/76979871?h=abc', 'https://www.dailymotion.com/video/x7tgad0', 'https://soundcloud.com/a/b'],
    );
  });

  test('un lecteur inconnu est rendu à part, pour être examiné ensuite', () {
    final s = _scan('<iframe src="https://lecteur.exemple.net/e/42"></iframe><iframe src="about:blank"></iframe><iframe src="http://127.0.0.1/x"></iframe>');
    expect(s.media, isEmpty);
    expect(s.frames, ['https://lecteur.exemple.net/e/42']);
  });

  test('liens de la page : le texte sert de titre, les doublons sont réunis, les chaînes sont ignorées', () {
    final s = _scan('<a href="https://youtu.be/aqz-KE-bpKQ"><img></a><a href="https://www.youtube.com/watch?v=aqz-KE-bpKQ&t=3">Grand lapin</a>'
        '<a href="https://www.youtube.com/@chaine">Chaîne</a><a href="/f/episode.mp3">Épisode 1</a><a href="https://x.com/a/status/1">message</a>');
    expect([for (final m in s.media) (m.url, m.title)], [('https://www.youtube.com/watch?v=aqz-KE-bpKQ', 'Grand lapin'), ('https://www.exemple.fr/f/episode.mp3', 'Épisode 1')]);
  });

  test('données structurées et adresses écrites dans les scripts', () {
    expect(_urls('<script type="application/ld+json">{"@type":"VideoObject","name":"Reportage","contentUrl":"https://cdn.exemple.fr/r.mp4"}</script>'), ['https://cdn.exemple.fr/r.mp4']);
    expect(_urls(r'<script>player({file:"https:\/\/cdn.exemple.fr\/live\/index.m3u8?t=1\u0026k=2"})</script>'), ['https://cdn.exemple.fr/live/index.m3u8?t=1&k=2']);
  });

  test('données d’une application web : vidéos publiques proposées, vidéos payantes comptées mais jamais proposées', () {
    final s = _scan(_flight({
      'medias': [
        {'title': 'Publique', 'type': 'youtube', 'videoIdentifier': 'aqz-KE-bpKQ', 'items': <Object>[]},
        {'title': 'Payante', 'type': 'vimeo', 'videoIdentifier': '76979871', 'items': [{'title': 'Abonnement', 'price': 2000, 'period': 'month', 'tier': 1}]},
        {'title': 'Verrouillée', 'isPremium': true, 'file': 'https://cdn.exemple.fr/secret.mp4'},
      ],
    }, text: 'Un texte "libre" avec des {accolades\net é accents'));
    expect([for (final m in s.media) (m.url, m.title)], [('https://www.youtube.com/watch?v=aqz-KE-bpKQ', 'Publique')]);
    expect(s.reserved, 2);
  });

  test('article réservé aux abonnés : rien n’est tiré des scripts', () {
    final s = _scan('<script type="application/ld+json">{"@type":"NewsArticle","isAccessibleForFree":"False"}</script><script>var v="https://cdn.exemple.fr/a.mp4"</script>');
    expect(s.media, isEmpty);
    expect(s.paidPage, isTrue);
    expect(s.reserved, greaterThan(0));
    // Une page qui cite un article payant reste lisible.
    expect(_urls('<script type="application/ld+json">{"@type":"ItemList","itemListElement":[{"isAccessibleForFree":false}]}</script><audio src="/a.mp3"></audio>'), hasLength(1));
  });

  test('un média marqué payant est écarté même s’il apparaît aussi dans un lecteur, un lien ou une autre donnée', () {
    const v = 'https://cdn.exemple.fr/secret.mp4';
    final s = _scan('<video src="$v"></video><a href="$v">voir</a><script type="application/json">[{"file":"$v"},{"isPremium":true,"file":"$v"}]</script>');
    expect(s.media, isEmpty);
    expect(s.reservedUrls, {v});
  });

  test('page piégée : ancien encodage, taille négative, adresse locale imbriquée, texte répété', () {
    expect(_urls('<a href="/caf%E9">x</a><a href="https://www.youtube.com/watch?v=%E9">y</a><video src="/vid%E9o.mp4"></video>'), ['https://www.exemple.fr/vid%E9o.mp4']);
    expect(_urls('<script>self.__next_f.push([1,"1:T-5,"])</script><audio src="/a.mp3"></audio>'), hasLength(1));
    expect(_urls('<iframe src="https://w.soundcloud.com/player/?url=http://127.0.0.1/x"></iframe><iframe src="https://www.facebook.com/plugins/video.php?href=http://["></iframe>'), isEmpty);
    final w = Stopwatch()..start();
    _scan('<script>a={}${' ' * 400000}x</script><script>${'http://' * 20000}</script>');
    expect(w.elapsed, lessThan(const Duration(seconds: 8)));
  });

  test('un lien au nom creux laisse la place au nom du fichier', () {
    final s = _scan('<a href="/1.mp3">▶ Play</a><a href="/2.mp3">(MP3)</a><a href="/3.mp3">Télécharger</a><a href="/4.mp3">L’albatros</a><a href="/5.mp3">1984</a>');
    expect([for (final m in s.media) m.title], [null, null, null, 'L’albatros', '1984']);
  });

  test('chaque média garde l’origine de sa page, même avec une balise base', () {
    final m = _scan('<base href="https://cdn.exemple.net/f/"><audio src="a.mp3"></audio>').media.single;
    expect((m.url, m.referer), ('https://cdn.exemple.net/f/a.mp3', 'https://www.exemple.fr/'));
  });

  test('adresses locales, trop nombreuses ou illisibles', () {
    expect(_urls('<video src="http://192.168.1.4/a.mp4"></video><video src="blob:https://x/1"></video><script type="application/json">{abîmé</script>'), isEmpty);
    expect(_scan([for (var i = 0; i < 400; i++) '<a href="/$i.mp3">$i</a>'].join()).media, hasLength(maxPageMedia));
  });

  test('page rendue par le moteur : adresse finale, accents, sortie abîmée', () {
    final body = base64Encode(utf8.encode('<p>été</p>'));
    final page = parseDumpedPage('[generic] a: Downloading webpage\n[generic] Dumping request to https://exemple.fr/b\n$body\n[generic] a: Extracting');
    expect((page!.url, page.html), ('https://exemple.fr/b', '<p>été</p>'));
    expect(parseDumpedPage('[generic] Dumping request to https://exemple.fr/b\n$body\r\n')!.html, '<p>été</p>');
    expect(parseDumpedPage('[generic] Dumping request to https://exemple.fr/b\nabc'), isNull);
    expect(parseDumpedPage(''), isNull);
    expect(buildPageArgs('https://exemple.fr/'), containsAllInOrder(['--ignore-config', '--simulate', '--dump-pages', '--', 'https://exemple.fr/']));
  });

  test('site qui refuse les programmes : dit clairement, sans contournement', () {
    expect(classifyEngineError('ERROR: [generic] Got HTTP Error 403 caused by Cloudflare anti-bot challenge; try again with --extractor-args "generic:impersonate"').code, EngineErrorCode.blocked);
    expect(classifyEngineError('ERROR: unable to download video data: HTTP Error 403: Forbidden').code, EngineErrorCode.refused);
  });

  test('l’origine de la page est transmise au moteur, sans l’adresse complète', () {
    expect(refererOf(_page), 'https://www.exemple.fr/');
    final args = buildInfoArgs('https://player.vimeo.com/video/1', referer: refererOf(_page));
    expect(args, containsAllInOrder(['--add-headers', 'Referer:https://www.exemple.fr/', '--']));
    const spec = DownloadSpec(url: 'https://a.fr/a.mp4', preset: Preset.mp3, referer: 'https://www.exemple.fr/');
    expect(DownloadSpec.fromJson(jsonDecode(jsonEncode(spec.toJson())))!.referer, 'https://www.exemple.fr/');
    expect(buildDownloadArgs(spec, const EngineContext(outputDir: r'C:\x')), contains('Referer:https://www.exemple.fr/'));
    expect(() => buildInfoArgs('https://a.fr/', referer: 'x\r\nCookie: a'), throwsA(isA<ArgsException>()));
  });
}
