import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flux_core/flux_core.dart';

import 'engine_service.dart';
import 'json_files.dart';
import 'settings_service.dart';

typedef EnqueueNew = void Function(Subscription sub, FeedEntry entry);

/// Abonnements : téléchargement automatique, ou simple suivi dans le fil « Nouveautés ».
final class SubscriptionService {
  SubscriptionService(this._files, this._engine, this._settings, {required this.onNew, this.tick = const Duration(minutes: 5)});

  final JsonFiles _files;
  final EngineService _engine;
  final SettingsService _settings;
  final EnqueueNew onNew;
  final Duration tick;
  final ValueNotifier<List<Subscription>> items = ValueNotifier(const []);
  final ValueNotifier<List<FeedItem>> feed = ValueNotifier(const []);
  final ValueNotifier<Set<String>> checking = ValueNotifier(const {});
  Timer? _timer;
  bool _ticking = false;

  Future<void> load() async {
    final subs = await _files.read('subscriptions.json'), news = await _files.read('feed.json');
    items.value = [for (final s in subs is List ? subs : const []) ?Subscription.fromJson(s)];
    feed.value = mergeFeed([for (final f in news is List ? news : const []) ?FeedItem.fromJson(f)], const [], DateTime.now());
  }

  void start() {
    _timer ??= Timer.periodic(tick, (_) => unawaited(runDue()));
    unawaited(runDue());
  }

  void dispose() => _timer?.cancel();

  Subscription _byId(String id) => items.value.firstWhere((s) => s.id == id, orElse: () => throw const FluxException('not_found', 'Abonnement introuvable.'));

  Future<Subscription> add(String input, {Preset? preset, int intervalHours = 6, int latest = 0, bool follow = false}) async {
    final url = switch (validateUrl(input, allowLocal: _engine.paths.allowLocal)) { UrlOk(:final url) => url, UrlRefused(:final reason) => throw FluxException('invalid_url', reason) };
    if (items.value.any((s) => s.url == url)) throw const FluxException('exists', 'Vous êtes déjà abonné à cette adresse.');
    if (items.value.length >= Limits.maxSubscriptions) throw const FluxException('limit', 'Limite de ${Limits.maxSubscriptions} abonnements atteinte.');
    final found = await _engine.fetchFeed(url);
    final now = DateTime.now();
    final sub = Subscription(
      id: newId(),
      url: url,
      title: found.title,
      preset: preset ?? _settings.value.preset,
      createdAt: now,
      intervalHours: subscriptionIntervals.contains(intervalHours) ? intervalHours : 6,
      enabled: !follow,
      follow: follow,
      seen: [for (final e in found.entries) e.id],
      lastCheck: now,
      lastNew: 0,
      channelId: found.channelId,
    );
    await _saveSubs([...items.value, sub]);
    if (follow) {
      await _addToFeed(sub, found.entries, now);
    } else {
      for (final e in found.entries.take(latest.clamp(0, 10)).toList().reversed) {
        onNew(sub, e);
      }
    }
    return sub;
  }

  /// Ajoute des abonnements importés, tous en « Suivre seulement ».
  Future<int> import(List<ImportedSubscription> list) async {
    final room = Limits.maxSubscriptions - items.value.length, now = DateTime.now();
    final added = [
      for (final i in list.take(room < 0 ? 0 : room))
        Subscription(id: newId(), url: i.url, title: i.title, preset: _settings.value.preset, createdAt: now, intervalHours: 12, enabled: false, follow: true),
    ];
    await _saveSubs([...items.value, ...added]);
    unawaited(runDue());
    return added.length;
  }

  Future<void> update(String id, {Preset? preset, int? intervalHours, bool? enabled, bool? follow}) => _change(
      id, (s) => s.copyWith(preset: preset, intervalHours: subscriptionIntervals.contains(intervalHours) ? intervalHours : null, enabled: enabled, follow: follow));

  Future<void> remove(String id) async {
    await _saveSubs([for (final s in items.value) if (s.id != id) s]);
    await _saveFeed([for (final f in feed.value) if (f.subscriptionId != id) f]);
  }

  Future<void> restore(Subscription s) async {
    if (items.value.every((x) => x.id != s.id)) await _saveSubs([...items.value, s]);
  }

  Future<void> markFeed(FeedItem item, {bool? hidden, bool? queued}) => _saveFeed([
        for (final f in feed.value) f.subscriptionId == item.subscriptionId && f.entry.id == item.entry.id ? f.copyWith(hidden: hidden, queued: queued) : f,
      ]);

  /// Vérifie les abonnements arrivés à échéance, un par un, avec une courte pause entre deux.
  Future<void> runDue() async {
    if (_ticking) return;
    _ticking = true;
    try {
      final due = items.value.where((s) => s.isDue(DateTime.now())).map((s) => s.id).toList();
      for (final id in due.take(40)) {
        await check(id).catchError((_) => 0);
        await Future<void>.delayed(const Duration(milliseconds: 600));
      }
    } finally {
      _ticking = false;
    }
  }

  /// Vérifie maintenant. Renvoie le nombre de nouveautés.
  Future<int> check(String id) async {
    if (checking.value.contains(id)) return 0;
    checking.value = {...checking.value, id};
    try {
      final sub = _byId(id);
      final first = sub.lastCheck == null;
      final found = await _fetch(sub);
      final now = DateTime.now();
      final (fresh, next) = _byId(id).merge(found.entries, now);
      await _change(id, (_) => next.copyWith(channelId: found.channelId));
      if (sub.enabled && !first) {
        for (final e in fresh.reversed) {
          onNew(sub, e);
        }
      }
      if (sub.follow) await _addToFeed(sub, first ? found.entries : fresh, now);
      return fresh.length;
    } on FluxException catch (e) {
      if (items.value.any((s) => s.id == id)) await _change(id, (s) => s.copyWith(lastCheck: DateTime.now(), lastError: () => e.message));
      rethrow;
    } finally {
      checking.value = {...checking.value}..remove(id);
    }
  }

  /// Le flux public suffit pour suivre une chaîne : plus rapide, et il donne la date de publication.
  /// Les téléchargements automatiques gardent la lecture de la 1.0, qui trie les vidéos de la même façon.
  Future<Feed> _fetch(Subscription sub) async {
    final rss = sub.enabled ? null : publicFeedUrl(sub.url, channelId: sub.channelId);
    if (rss != null) {
      final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
      try {
        final res = await (await client.getUrl(Uri.parse(rss))).close().timeout(const Duration(seconds: 20));
        if (res.statusCode == 200) {
          final b = BytesBuilder();
          await for (final c in res) {
            b.add(c);
            if (b.length > 5 * 1024 * 1024) throw const FormatException();
          }
          return _engine.safeFeed(parseAtom(utf8.decode(b.takeBytes())));
        }
      } catch (_) {
        // Flux absent ou illisible : on passe par le moteur.
      } finally {
        client.close(force: true);
      }
    }
    return _engine.fetchFeed(sub.url);
  }

  Future<void> _addToFeed(Subscription sub, Iterable<FeedEntry> entries, DateTime now) => _saveFeed(
      mergeFeed(feed.value, [for (final e in entries) FeedItem(entry: e, subscriptionId: sub.id, channel: sub.title, foundAt: now)], now));

  Future<void> _change(String id, Subscription Function(Subscription) f) {
    _byId(id);
    return _saveSubs([for (final s in items.value) s.id == id ? f(s) : s]);
  }

  Future<void> _saveSubs(List<Subscription> next) {
    items.value = List.unmodifiable(next);
    return _files.write('subscriptions.json', [for (final s in next) s.toJson()]);
  }

  Future<void> _saveFeed(List<FeedItem> next) {
    feed.value = List.unmodifiable(next);
    return _files.write('feed.json', [for (final f in next) f.toJson()]);
  }
}
