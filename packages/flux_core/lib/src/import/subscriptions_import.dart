import 'dart:convert';

import 'package:xml/xml.dart';

import '../engine/errors.dart';
import '../engine/feed.dart';
import '../engine/url.dart';

const maxImportBytes = 10 * 1024 * 1024;

final class ImportedSubscription {
  const ImportedSubscription(this.url, this.title);
  final String url;
  final String title;
}

final class ImportPreview {
  const ImportPreview({required this.items, required this.duplicates, required this.invalid});
  final List<ImportedSubscription> items;
  final int duplicates;
  final int invalid;
}

/// Reconnaît un CSV Google Takeout, un JSON NewPipe ou un fichier OPML.
ImportPreview parseSubscriptionImport(String text, {Iterable<String> existing = const []}) {
  final body = text.replaceFirst(RegExp('^\uFEFF'), '').trimLeft();
  if (body.isEmpty) throw const FluxException('import', 'Ce fichier est vide.');
  final List<(String, String)> raw;
  try {
    raw = body.startsWith('{') || body.startsWith('[')
        ? _json(body)
        : body.startsWith('<')
            ? _opml(body)
            : _csv(body);
  } on FluxException {
    rethrow;
  } catch (_) {
    throw const FluxException('import', 'Fichier illisible. Formats acceptés : CSV de Google Takeout, JSON de NewPipe, OPML.');
  }
  if (raw.isEmpty) throw const FluxException('import', 'Aucun abonnement trouvé dans ce fichier.');
  final seen = {for (final u in existing) _key(u)};
  final items = <ImportedSubscription>[];
  var duplicates = 0, invalid = 0;
  for (final (url, title) in raw) {
    switch (validateUrl(_channelUrl(url))) {
      case UrlRefused():
        invalid++;
      case UrlOk(:final url):
        if (!seen.add(_key(url))) {
          duplicates++;
        } else {
          final t = title.trim();
          items.add(ImportedSubscription(url, t.isEmpty ? url : (t.length > 200 ? t.substring(0, 200) : t)));
        }
    }
  }
  return ImportPreview(items: items, duplicates: duplicates, invalid: invalid);
}

/// Deux écritures d'une même chaîne comptent pour une seule.
String _key(String url) {
  final u = Uri.tryParse(url);
  if (u == null) return url;
  final host = u.host.toLowerCase().replaceFirst(RegExp(r'^(www|m)\.'), '');
  return '$host${u.path.replaceFirst(RegExp(r'/(videos|featured)?/?$'), '')}?${u.query}';
}

/// Un flux de chaîne est ramené à l'adresse de la chaîne.
String _channelUrl(String url) {
  final u = Uri.tryParse(url.trim());
  if (u == null || !RegExp(r'(^|\.)youtube\.com$').hasMatch(u.host)) return url.trim();
  final id = u.queryParameters['channel_id'];
  return u.path == '/feeds/videos.xml' && id != null ? 'https://www.youtube.com/channel/$id' : url.trim().replaceFirst(RegExp('^http://'), 'https://');
}

List<(String, String)> _json(String text) {
  final root = jsonDecode(text);
  final list = root is Map ? root['subscriptions'] : root;
  if (list is! List) throw const FluxException('import', 'Ce fichier JSON ne contient pas d’abonnements.');
  return [for (final s in list) if (s is Map && s['url'] is String) (s['url'] as String, '${s['name'] ?? s['title'] ?? ''}')];
}

List<(String, String)> _opml(String text) => [
      for (final e in parseSafeXml(text).findAllElements('outline'))
        if ((e.getAttribute('xmlUrl') ?? e.getAttribute('htmlUrl')) case final url?) (url, e.getAttribute('title') ?? e.getAttribute('text') ?? ''),
    ];

/// Les titres de colonnes de Takeout changent selon la langue : on repère la colonne qui contient les adresses.
List<(String, String)> _csv(String text) {
  final out = <(String, String)>[];
  for (final row in parseCsv(text)) {
    final at = row.indexWhere((c) => RegExp('^https?://', caseSensitive: false).hasMatch(c.trim()));
    if (at == -1) continue;
    out.add((row[at], at + 1 < row.length ? row[at + 1] : ''));
  }
  return out;
}

List<List<String>> parseCsv(String text) {
  final rows = <List<String>>[];
  var row = <String>[], cell = StringBuffer(), quoted = false;
  void endRow() {
    row.add(cell.toString());
    cell = StringBuffer();
    if (row.any((c) => c.isNotEmpty)) rows.add(row);
    row = [];
  }

  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    if (quoted) {
      if (c != '"') {
        cell.write(c);
      } else if (i + 1 < text.length && text[i + 1] == '"') {
        cell.write('"');
        i++;
      } else {
        quoted = false;
      }
    } else if (c == '"') {
      quoted = true;
    } else if (c == ',') {
      row.add(cell.toString());
      cell = StringBuffer();
    } else if (c == '\n') {
      endRow();
    } else if (c != '\r') {
      cell.write(c);
    }
  }
  endRow();
  return rows;
}

String exportOpml(Iterable<ImportedSubscription> subs) {
  final b = XmlBuilder()..processing('xml', 'version="1.0" encoding="UTF-8"');
  b.element('opml', attributes: {'version': '2.0'}, nest: () {
    b.element('head', nest: () => b.element('title', nest: 'Abonnements KAYZEN Flux'));
    b.element('body', nest: () {
      for (final s in subs) {
        b.element('outline', attributes: {'type': 'rss', 'text': s.title, 'title': s.title, 'xmlUrl': publicFeedUrl(s.url) ?? s.url, 'htmlUrl': s.url});
      }
    });
  });
  return b.buildDocument().toXmlString(pretty: true);
}

/// Même forme que NewPipe, donc réimportable.
String exportSubscriptionsJson(Iterable<ImportedSubscription> subs) => const JsonEncoder.withIndent('  ').convert({
      'app': 'KAYZEN Flux',
      'subscriptions': [for (final s in subs) {'service_id': 0, 'url': s.url, 'name': s.title}],
    });
