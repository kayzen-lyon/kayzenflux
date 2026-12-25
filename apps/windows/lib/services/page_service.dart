import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:flux_core/flux_core.dart';

import 'engine_service.dart';

const _scanLimit = Duration(seconds: 15);

/// Cherche les médias publics d'une page que le moteur a pu ouvrir sans la reconnaître.
final class PageService {
  PageService(this._engine);
  final EngineService _engine;

  Future<PageScan> scan(String url) async {
    final page = await _engine.fetchPage(url);
    if (page.html.isEmpty) return const PageScan();
    final first = await _scan(page.html, page.url);
    if (first.paidPage) return first;
    final all = <String, PageMedia>{for (final m in first.media) m.url: m};
    final reserved = {...first.reservedUrls};
    // Un lecteur intégré inconnu est une page à part entière : un seul niveau est suivi.
    final origin = refererOf(page.url);
    for (final s in await Future.wait([for (final f in first.frames) _frame(f, origin)])) {
      reserved.addAll(s.reservedUrls);
      for (final m in s.media) {
        all.putIfAbsent(m.url, () => m);
      }
    }
    return PageScan(title: first.title, media: [for (final m in all.values) if (!reserved.contains(m.url)) m].take(maxPageMedia).toList(), reservedUrls: reserved);
  }

  Future<PageScan> _frame(String url, String origin) async {
    try {
      if (!await _isPublic(url)) return const PageScan();
      final page = await _engine.fetchPage(url, referer: origin);
      if (page.supported) return PageScan(media: [PageMedia(url: url, referer: origin)]);
      return page.html.isEmpty ? const PageScan() : await _scan(page.html, page.url);
    } on Exception {
      // Publicité, lecteur en panne ou page vide : le reste de la page garde son intérêt.
      return const PageScan();
    }
  }

  /// Un lecteur est ouvert sans que l'utilisateur l'ait demandé : son nom ne doit pas mener au réseau local.
  Future<bool> _isPublic(String url) async {
    if (_engine.paths.allowLocal) return true;
    final found = await InternetAddress.lookup(Uri.parse(url).host).timeout(const Duration(seconds: 5));
    return found.isNotEmpty && !found.any((a) => isPrivateHost(a.address));
  }

  /// Analyse à part, avec un délai : une page piégée ne bloque ni l'interface ni le processeur.
  Future<PageScan> _scan(String html, String url) async {
    final port = ReceivePort();
    final isolate = await Isolate.spawn(_work, (port.sendPort, html, url, _engine.paths.allowLocal), onError: port.sendPort, onExit: port.sendPort);
    try {
      final result = await port.first.timeout(_scanLimit);
      if (result is PageScan) return result;
      throw const FluxException('page', 'Le contenu de cette page n’a pas pu être lu.');
    } on TimeoutException {
      throw const FluxException('page', 'Cette page est trop complexe pour être analysée.');
    } finally {
      isolate.kill(priority: Isolate.immediate);
      port.close();
    }
  }
}

void _work((SendPort, String, String, bool) job) => job.$1.send(scanPage(job.$2, job.$3, allowLocal: job.$4));
