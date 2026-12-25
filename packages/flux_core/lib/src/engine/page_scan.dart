import 'dart:convert';

import 'package:html/dom.dart';
import 'package:html/parser.dart' as html;

import 'platforms.dart';
import 'url.dart';

const maxPageMedia = 200;
const _maxFrames = 8;

/// Vidéo ou son trouvé dans une page que le moteur ne connaît pas.
final class PageMedia {
  const PageMedia({required this.url, this.title, this.thumbnail, this.audio = false, this.referer});
  final String url;
  final String? title;
  final String? thumbnail;
  final bool audio;

  /// Origine de la page, ou du lecteur intégré, qui contient ce média.
  final String? referer;

  PageMedia mergedWith(PageMedia o) => PageMedia(url: url, title: title ?? o.title, thumbnail: thumbnail ?? o.thumbnail, audio: audio, referer: referer);
}

final class PageScan {
  const PageScan({this.title, this.media = const [], this.frames = const [], this.reservedUrls = const {}, this.paidPage = false});
  final String? title;
  final List<PageMedia> media;

  /// Lecteurs intégrés inconnus : leur propre page reste à examiner.
  final List<String> frames;

  /// Médias que la page réserve à ses abonnés : comptés, jamais proposés.
  final Set<String> reservedUrls;

  /// Page entière réservée aux abonnés : rien n'en est tiré.
  final bool paidPage;

  int get reserved => paidPage && reservedUrls.isEmpty ? 1 : reservedUrls.length;
}

final _dump = RegExp(r'^\[[^\]]+\] Dumping request to (\S+)\s*\n([A-Za-z0-9+/=]+)\s*$', multiLine: true);

/// Première page rendue par le moteur, avec son adresse après redirection ; null si aucune n'est lisible.
({String url, String html})? parseDumpedPage(String output) {
  final m = _dump.firstMatch(output);
  if (m == null || validateUrl(m.group(1), allowLocal: true) is! UrlOk) return null;
  try {
    final bytes = base64Decode(m.group(2)!);
    final head = latin1.decode(bytes.take(2048).toList());
    final old = RegExp(r'charset=["\x27]?(iso-8859|windows-125)', caseSensitive: false).hasMatch(head);
    return (url: m.group(1)!, html: old ? latin1.decode(bytes) : utf8.decode(bytes, allowMalformed: true));
  } on FormatException {
    return null;
  }
}

/// Cherche les médias publics d'une page. Rien n'est tiré de ce que le site signale comme payant.
PageScan scanPage(String source, String pageUrl, {bool allowLocal = false}) => _Scanner(Uri.parse(pageUrl), allowLocal).run(source);

/// Origine d'une page, telle qu'un navigateur la transmet au lecteur intégré. Jamais l'adresse complète.
String refererOf(String url) => '${Uri.parse(url).origin}/';

final _mediaPath = RegExp(r'\.(mp4|m4v|webm|mov|mkv|m3u8|mpd|mp3|m4a|aac|ogg|oga|opus|wav|flac)$', caseSensitive: false);
final _audioPath = RegExp(r'\.(mp3|m4a|aac|ogg|oga|opus|wav|flac)$', caseSensitive: false);
final _scriptUrl = RegExp(r'''https?://[^\s"'<>\\()]{1,2048}?\.(?:mp4|m4v|webm|m3u8|mpd|mp3|m4a|ogg|opus|wav|flac)(?:\?[^\s"'<>\\()]{0,2048})?(?=["'\s<>\\)]|$)''', caseSensitive: false);
final _flight = RegExp(r'self\.__next_f\.push\(\[1,\s*("(?:[^"\\]|\\.)*")\]\)');
final _state = RegExp(r'^(?:window\.|var |let |const )?[\w.$]{1,80} ?= ?(?=\{)');
final _plainLink = RegExp(r'^[^\p{L}\p{N}]*(play|pause|listen|watch|download|here|link|audio|video|lire|lecture|écouter|regarder|voir|vidéo|télécharger|ici|lien|mp[34]|m4a|ogg|opus|flac|wav|webm)?[^\p{L}\p{N}]*$', caseSensitive: false, unicode: true);
final _hex = RegExp(r'^[0-9a-f]{1,8}$');

const _providerKeys = ['type', 'provider', 'platform', 'source', 'host', 'service', 'kind'];
const _idKeys = ['videoIdentifier', 'videoId', 'video_id', 'videoID', 'embedId', 'externalId', 'external_id', 'identifier', 'mediaId'];
const _paidFlags = ['isPremium', 'premium', 'isPaid', 'paid', 'isLocked', 'locked', 'subscribersOnly', 'subscriberOnly', 'membersOnly', 'requiresSubscription', 'requiresPurchase', 'paywalled'];
const _planKeys = ['items', 'plans', 'subscriptions', 'tiers', 'requiredPlans', 'subscriptionPlans'];

class _Scanner {
  _Scanner(this.base, this.allowLocal);
  Uri base;
  late final String origin = refererOf('$base');
  final bool allowLocal;
  final _found = <String, PageMedia>{};
  final _paid = <String>{};
  final _frames = <String>{};
  bool _paidPage = false;

  PageScan run(String source) {
    origin; // Fixée avant qu'une balise <base> ne change l'adresse de référence.
    final doc = html.parse(source);
    final href = doc.querySelector('base[href]')?.attributes['href'];
    if (href != null) base = _resolve(href) ?? base;
    final scripts = [for (final s in doc.querySelectorAll('script')) if (!s.attributes.containsKey('src')) (type: s.attributes['type'] ?? '', text: s.text)];
    // Les données d'abord : elles disent ce qui est payant.
    final data = [for (final s in scripts) ..._json(s.type, s.text), ..._flightRows(scripts.map((s) => s.text).join('\n'))];
    final title = _text(doc.querySelector('meta[property="og:title"]')?.attributes['content']) ?? _text(doc.querySelector('title')?.text);
    _paidPage = data.any(_isPaidPage);
    if (_paidPage) return PageScan(title: title, paidPage: true);
    _players(doc);
    for (final d in data) {
      _walk(d, reserved: false);
    }
    for (final s in scripts) {
      for (final m in _scriptUrl.allMatches(_unescape(s.text))) {
        final url = _media(m.group(0)!);
        if (url != null) _add(url);
      }
    }
    _links(doc);
    return PageScan(
      title: title,
      // Ce que la page signale comme payant est écarté, même s'il apparaît aussi ailleurs.
      media: [for (final m in _found.values) if (!_paid.contains(m.url)) m].take(maxPageMedia).toList(),
      frames: _frames.take(_maxFrames).toList(),
      reservedUrls: _paid,
    );
  }

  // ---------- Balises ----------

  void _players(Document doc) {
    for (final e in doc.querySelectorAll('video, audio')) {
      final urls = [e.attributes['src'], e.attributes['data-src'], for (final s in e.querySelectorAll('source')) s.attributes['src'] ?? s.attributes['data-src']];
      // Plusieurs sources sont le même média en plusieurs formats : la première suffit.
      final url = urls.nonNulls.map((u) => _resolve(u)?.toString()).nonNulls.firstOrNull;
      if (url != null) _add(url, title: _text(e.attributes['title'] ?? e.attributes['aria-label']), thumbnail: _resolve(e.attributes['poster'])?.toString(), audio: e.localName == 'audio');
    }
    for (final e in doc.querySelectorAll('iframe, embed, object')) {
      final raw = ['data-src', 'data-lazy-src', 'data-litespeed-src', 'src', 'data'].map((k) => e.attributes[k]).nonNulls.map(_resolve).nonNulls.firstOrNull;
      if (raw == null) continue;
      final url = _media('$raw');
      if (url != null) {
        _add(url, title: _text(e.attributes['title']));
      } else if (e.localName == 'iframe') {
        _frames.add('$raw');
      }
    }
    for (final e in doc.querySelectorAll('meta')) {
      final name = e.attributes['property'] ?? e.attributes['name'];
      if (!const {'og:video', 'og:video:url', 'og:video:secure_url', 'og:audio', 'twitter:player', 'twitter:player:stream'}.contains(name)) continue;
      final url = _media(e.attributes['content']);
      if (url != null) _add(url);
    }
  }

  void _links(Document doc) {
    for (final e in doc.querySelectorAll('a[href]')) {
      final url = _media(e.attributes['href']);
      if (url != null) _add(url, title: _label(e.text) ?? _label(e.attributes['title'] ?? e.attributes['aria-label']));
    }
  }

  // ---------- Données ----------

  Iterable<Object?> _json(String type, String text) sync* {
    var raw = text.trim();
    if (!type.contains('json')) {
      final start = _state.firstMatch(raw);
      if (start == null) return;
      raw = raw.substring(start.end);
      if (raw.endsWith(';')) raw = raw.substring(0, raw.length - 1);
    }
    try {
      yield jsonDecode(raw);
    } on FormatException {
      // Données abîmées ou script ordinaire : sans importance.
    }
  }

  /// Données que Next.js envoie par morceaux : une ligne « numéro:JSON », ou « numéro:Ttaille,texte ».
  Iterable<Object?> _flightRows(String scripts) sync* {
    final out = StringBuffer();
    for (final m in _flight.allMatches(scripts)) {
      try {
        out.write(jsonDecode(m.group(1)!));
      } on FormatException {
        return;
      }
    }
    final b = utf8.encode(out.toString());
    var i = 0;
    while (i < b.length) {
      final colon = b.indexOf(0x3a, i);
      if (colon < 0) return;
      if (colon + 1 < b.length && b[colon + 1] == 0x54) {
        final comma = b.indexOf(0x2c, colon);
        final size = comma < 0 || comma - colon > 10 ? '' : String.fromCharCodes(b, colon + 2, comma);
        if (_hex.hasMatch(size)) {
          i = comma + 1 + int.parse(size, radix: 16);
          continue;
        }
      }
      var end = b.indexOf(0x0a, colon);
      if (end < 0) end = b.length;
      final row = utf8.decode(b.sublist(colon + 1, end), allowMalformed: true);
      i = end + 1;
      if (!row.startsWith('[') && !row.startsWith('{')) continue;
      try {
        yield jsonDecode(row);
      } on FormatException {
        continue;
      }
    }
  }

  void _walk(Object? node, {required bool reserved}) {
    if (node is List) {
      for (final x in node) {
        _walk(x, reserved: reserved);
      }
      return;
    }
    if (node is! Map) return;
    final paid = reserved || _isPaid(node);
    final title = _text(node['title'] ?? node['name'] ?? node['headline'], reference: true);
    final thumb = node['thumbnail'] ?? node['poster'] ?? node['thumbnailUrl'] ?? node['image'];
    final thumbnail = thumb is String && thumb.startsWith('http') ? _resolve(thumb)?.toString() : null;
    void found(String url) => paid ? _paid.add(url) : _add(url, title: title, thumbnail: thumbnail);

    final byId = _platformMedia(node);
    if (byId != null) found(byId);
    for (final MapEntry(:key, :value) in node.entries) {
      if (value is String) {
        // Un lien ordinaire est déjà lu dans la page, avec son texte.
        final url = key == 'href' || !(value.startsWith('http') || value.startsWith('//')) ? null : _media(value);
        if (url != null) found(url);
      } else {
        _walk(value, reserved: paid);
      }
    }
  }

  String? _platformMedia(Map<Object?, Object?> node) {
    for (final p in const ['youtube', 'vimeo', 'dailymotion']) {
      final id = node['${p}Id'] ?? node['${p}_id'] ??
          (_providerKeys.any((k) => node[k] is String && (node[k] as String).toLowerCase() == p) ? _idKeys.map((k) => node[k]).nonNulls.firstOrNull : null);
      if (id is String || id is int) return platformUrlFromId(p, '$id');
    }
    return null;
  }

  bool _notFree(Map<Object?, Object?> node) => switch (node['isAccessibleForFree']) { false => true, final String s => s.toLowerCase().endsWith('false'), _ => false };

  /// L'article lui-même est payant, et pas seulement un élément cité dans la page.
  bool _isPaidPage(Object? data) => switch (data) {
        final List<Object?> l => l.any((x) => x is Map && _isPaidPage(x)),
        final Map<Object?, Object?> m => _notFree(m) || (m['@graph'] is List && _isPaidPage(m['@graph'])),
        _ => false,
      };

  bool _isPaid(Map<Object?, Object?> node) {
    if (_notFree(node) || node['isFree'] == false || _paidFlags.any((k) => node[k] == true)) return true;
    // Formules d'abonnement exigées pour ce média : un prix et une période.
    return _planKeys.any((k) => node[k] is List && (node[k] as List).any((x) => x is Map && x['price'] is num && (x['period'] ?? x['interval'] ?? x['tier']) != null));
  }

  // ---------- Outils ----------

  void _add(String url, {String? title, String? thumbnail, bool audio = false}) {
    final m = PageMedia(url: url, title: title, thumbnail: thumbnail ?? platformThumbnail(url), audio: audio || _audioPath.hasMatch(Uri.parse(url).path), referer: origin);
    _found.update(url, (old) => old.mergedWith(m), ifAbsent: () => m);
  }

  Uri? _resolve(String? raw) {
    final s = raw?.trim() ?? '';
    if (s.isEmpty || s.startsWith('#')) return null;
    final uri = Uri.tryParse(s);
    if (uri == null || (uri.hasScheme && !uri.isScheme('http') && !uri.isScheme('https'))) return null;
    return switch (validateUrl('${base.resolveUri(uri)}', allowLocal: allowLocal)) { UrlOk(:final url) => Uri.parse(url), _ => null };
  }

  /// Adresse d'un média : fichier, flux ou page de lecture d'une plateforme connue.
  String? _media(String? raw) {
    final uri = _resolve(raw);
    if (uri == null) return null;
    final known = platformUrl(uri);
    if (known == null) return _mediaPath.hasMatch(uri.path) ? '$uri' : null;
    return switch (validateUrl(known, allowLocal: allowLocal)) { UrlOk(:final url) => url, _ => null };
  }

  String _unescape(String s) => s.replaceAll(r'\/', '/').replaceAll(r'\u0026', '&').replaceAll(r'\u002F', '/').replaceAll('&amp;', '&');

  /// Un lien nommé « Écouter » ou « MP3 » ne dit rien du média : le nom du fichier vaut mieux.
  String? _label(String? v) => switch (_text(v)) { final String t when !_plainLink.hasMatch(t) => t, _ => null };

  String? _text(Object? v, {bool reference = false}) {
    if (v is! String || (reference && v.startsWith(r'$'))) return null;
    final t = v.replaceAll(RegExp(r'\s+'), ' ').trim();
    return t.isEmpty ? null : (t.length > 160 ? '${t.substring(0, 159)}…' : t);
  }
}
