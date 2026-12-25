import '../engine/feed.dart';
import '../engine/presets.dart';

const subscriptionIntervals = [1, 3, 6, 12, 24];
const maxSeen = 500;

/// Abonnement. « Suivre seulement » est écrit `enabled: false` et `follow: true` :
/// en cas de retour à la 1.0, rien ne se télécharge tout seul.
final class Subscription {
  const Subscription({
    required this.id,
    required this.url,
    required this.title,
    required this.preset,
    required this.createdAt,
    this.intervalHours = 6,
    this.enabled = true,
    this.follow = false,
    this.seen = const [],
    this.lastCheck,
    this.lastError,
    this.lastNew = 0,
    this.channelId,
  });

  final String id;
  final String url;
  final String title;
  final Preset preset;
  final DateTime createdAt;
  final int intervalHours;
  final bool enabled;
  final bool follow;
  final List<String> seen;
  final DateTime? lastCheck;
  final String? lastError;
  final int lastNew;
  final String? channelId;

  bool get isActive => enabled || follow;

  bool isDue(DateTime now) => isActive && (lastCheck == null || now.difference(lastCheck!) >= Duration(hours: intervalHours));

  Subscription copyWith({
    String? title,
    Preset? preset,
    int? intervalHours,
    bool? enabled,
    bool? follow,
    List<String>? seen,
    DateTime? lastCheck,
    String? Function()? lastError,
    int? lastNew,
    String? channelId,
  }) =>
      Subscription(
        id: id,
        url: url,
        createdAt: createdAt,
        title: title ?? this.title,
        preset: preset ?? this.preset,
        intervalHours: intervalHours ?? this.intervalHours,
        enabled: enabled ?? this.enabled,
        follow: follow ?? this.follow,
        seen: seen ?? this.seen,
        lastCheck: lastCheck ?? this.lastCheck,
        lastError: lastError == null ? this.lastError : lastError(),
        lastNew: lastNew ?? this.lastNew,
        channelId: channelId ?? this.channelId,
      );

  /// Entrées jamais vues, et liste « vues » mise à jour.
  (List<FeedEntry>, Subscription) merge(List<FeedEntry> entries, DateTime now) {
    final known = seen.toSet();
    final fresh = [for (final e in entries) if (known.add(e.id)) e];
    return (
      fresh,
      copyWith(seen: [...fresh.map((e) => e.id), ...seen].take(maxSeen).toList(), lastNew: fresh.length, lastCheck: now, lastError: () => null),
    );
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'url': url,
        'title': title,
        'preset': preset.legacyId,
        if (!preset.isLegacy) 'profile': preset.id,
        'intervalHours': intervalHours,
        'enabled': enabled,
        'follow': follow,
        'seen': seen,
        'lastCheck': lastCheck?.toUtc().toIso8601String(),
        'lastError': lastError,
        'lastNew': lastNew,
        'channelId': ?channelId,
        'createdAt': createdAt.toUtc().toIso8601String(),
      };

  static Subscription? fromJson(Object? json) {
    if (json is! Map || json['id'] is! String || json['url'] is! String) return null;
    String? s(String k) => switch (json[k]) { final String v when v.isNotEmpty => v, _ => null };
    final hours = json['intervalHours'], isNew = json['lastNew'];
    final legacy = Preset.tryParse(json['preset']) ?? Preset.mp41080, profile = Preset.tryParse(json['profile']);
    return Subscription(
      id: s('id')!,
      url: s('url') ?? '',
      title: s('title') ?? 'Abonnement',
      preset: profile != null && profile.legacyId == legacy.id ? profile : legacy,
      createdAt: DateTime.tryParse(s('createdAt') ?? '') ?? DateTime.utc(1970),
      intervalHours: subscriptionIntervals.contains(hours) ? hours as int : 6,
      enabled: json['enabled'] == true,
      follow: json['follow'] == true,
      seen: [for (final v in json['seen'] is List ? json['seen'] as List : const []) if (v is String) v],
      lastCheck: DateTime.tryParse(s('lastCheck') ?? ''),
      lastError: s('lastError'),
      lastNew: isNew is num ? isNew.toInt() : 0,
      channelId: s('channelId'),
    );
  }
}

/// Ligne du fil « Nouveautés ».
final class FeedItem {
  const FeedItem({required this.entry, required this.subscriptionId, required this.channel, required this.foundAt, this.hidden = false, this.queued = false});
  final FeedEntry entry;
  final String subscriptionId;
  final String channel;
  final DateTime foundAt;
  final bool hidden;
  final bool queued;

  DateTime get date => entry.published ?? foundAt;

  FeedItem copyWith({bool? hidden, bool? queued}) =>
      FeedItem(entry: entry, subscriptionId: subscriptionId, channel: channel, foundAt: foundAt, hidden: hidden ?? this.hidden, queued: queued ?? this.queued);

  Map<String, Object?> toJson() => {
        'id': entry.id,
        'title': entry.title,
        'url': entry.url,
        'published': entry.published?.toUtc().toIso8601String(),
        'thumbnail': entry.thumbnail,
        'subscriptionId': subscriptionId,
        'channel': channel,
        'foundAt': foundAt.toUtc().toIso8601String(),
        'hidden': hidden,
        'queued': queued,
      };

  static FeedItem? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'], url = json['url'], sub = json['subscriptionId'], found = DateTime.tryParse('${json['foundAt']}');
    if (id is! String || url is! String || sub is! String || found == null) return null;
    return FeedItem(
      entry: FeedEntry(
        id: id,
        title: '${json['title'] ?? url}',
        url: url,
        published: DateTime.tryParse('${json['published']}'),
        thumbnail: json['thumbnail'] is String ? json['thumbnail'] as String : null,
      ),
      subscriptionId: sub,
      channel: '${json['channel'] ?? ''}',
      foundAt: found,
      hidden: json['hidden'] == true,
      queued: json['queued'] == true,
    );
  }
}

/// Le fil garde 90 jours, sans doublon, du plus récent au plus ancien.
List<FeedItem> mergeFeed(List<FeedItem> current, Iterable<FeedItem> added, DateTime now) {
  final byKey = {for (final i in [...added, ...current]) '${i.subscriptionId}|${i.entry.id}': i};
  final limit = now.subtract(const Duration(days: 90));
  return byKey.values.where((i) => i.foundAt.isAfter(limit)).toList()..sort((a, b) => b.date.compareTo(a.date));
}
