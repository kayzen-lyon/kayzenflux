import 'package:xml/xml.dart';

/// Entrée d'une chaîne, d'une playlist ou d'un flux RSS.
final class FeedEntry {
  const FeedEntry({required this.id, required this.title, required this.url, this.published, this.thumbnail});
  final String id;
  final String title;
  final String url;

  /// Date de publication, connue seulement quand le site fournit un flux.
  final DateTime? published;
  final String? thumbnail;
}

final class Feed {
  const Feed(this.title, this.entries, {this.channelId});
  final String title;
  final List<FeedEntry> entries;
  final String? channelId;
}

bool _http(String? u) => u != null && RegExp('^https?://').hasMatch(u);

Feed parseFeed(Object? json) {
  final root = json is Map ? json : const <Object?, Object?>{};
  String? s(Object? v) => v is String && v.isNotEmpty ? v : null;
  final entries = <FeedEntry>[];
  final raw = root['entries'];
  if (raw is List) {
    for (final e in raw) {
      if (e is! Map) continue;
      final url = s(e['webpage_url']) ?? s(e['url']);
      if (!_http(url)) continue;
      final thumbs = e['thumbnails'];
      final last = thumbs is List && thumbs.isNotEmpty && thumbs.last is Map ? s((thumbs.last as Map)['url']) : null;
      final ts = e['timestamp'];
      entries.add(FeedEntry(
        id: '${e['id'] ?? url}',
        title: s(e['title']) ?? url!,
        url: url!,
        thumbnail: _http(last) ? last : null,
        published: ts is num ? DateTime.fromMillisecondsSinceEpoch((ts * 1000).round(), isUtc: true) : null,
      ));
    }
  } else {
    final url = s(root['webpage_url']) ?? s(root['original_url']), id = s(root['id']);
    if (url != null && id != null) entries.add(FeedEntry(id: id, title: s(root['title']) ?? id, url: url));
  }
  return Feed(s(root['title']) ?? 'Abonnement', entries, channelId: s(root['channel_id']));
}

/// Adresse du flux public d'une chaîne quand son identifiant est connu, sinon null.
String? publicFeedUrl(String url, {String? channelId}) {
  final uri = Uri.tryParse(url);
  if (uri == null || !RegExp(r'(^|\.)youtube\.com$').hasMatch(uri.host)) return null;
  final fromPath = RegExp(r'^/channel/(UC[\w-]{22})').firstMatch(uri.path)?.group(1);
  final id = fromPath ?? (RegExp(r'^UC[\w-]{22}$').hasMatch(channelId ?? '') ? channelId : null);
  if (uri.path == '/feeds/videos.xml') return url;
  final list = uri.queryParameters['list'];
  if (list != null && RegExp(r'^[\w-]{10,60}$').hasMatch(list)) return 'https://www.youtube.com/feeds/videos.xml?playlist_id=$list';
  return id == null ? null : 'https://www.youtube.com/feeds/videos.xml?channel_id=$id';
}

/// Refuse tout document qui déclare des entités ou un DOCTYPE (attaques XXE et « billion laughs »).
XmlDocument parseSafeXml(String text) {
  if (RegExp(r'<!\s*(DOCTYPE|ENTITY)', caseSensitive: false).hasMatch(text)) {
    throw const FormatException('Document XML refusé : il déclare des entités.');
  }
  return XmlDocument.parse(text);
}

/// Lit un flux Atom (chaînes) et garde les mêmes identifiants que le moteur.
Feed parseAtom(String text) {
  final root = parseSafeXml(text).rootElement;
  String? child(XmlElement e, String name) {
    for (final c in e.childElements) {
      if (c.name.local == name) return c.innerText.trim();
    }
    return null;
  }

  final entries = <FeedEntry>[];
  for (final e in root.childElements.where((c) => c.name.local == 'entry')) {
    final links = e.childElements.where((c) => c.name.local == 'link');
    final url = links.isEmpty ? null : links.first.getAttribute('href');
    final id = child(e, 'videoId') ?? child(e, 'id');
    if (!_http(url) || id == null) continue;
    final thumbs = e.descendantElements.where((c) => c.name.local == 'thumbnail');
    final thumb = thumbs.isEmpty ? null : thumbs.first.getAttribute('url');
    entries.add(FeedEntry(
      id: id,
      title: child(e, 'title') ?? url!,
      url: url!,
      published: DateTime.tryParse(child(e, 'published') ?? ''),
      thumbnail: _http(thumb) ? thumb : null,
    ));
  }
  return Feed(child(root, 'title') ?? 'Abonnement', entries);
}
