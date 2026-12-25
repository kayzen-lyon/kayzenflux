import 'dart:convert';

import 'errors.dart';

/// Piste annoncée par le site.
final class MediaFormat {
  const MediaFormat({this.ext, this.height, this.vcodec, this.acodec, this.abr, this.tbr, this.bytes, this.drm = false, this.hdr = false});
  final String? ext;
  final int? height;
  final String? vcodec;
  final String? acodec;
  final double? abr;
  final double? tbr;
  final double? bytes;
  final bool drm;
  final bool hdr;

  bool get hasVideo => vcodec != null ? vcodec != 'none' : (height ?? 0) > 0;
  bool get hasAudio => acodec != 'none' && (acodec != null || (abr ?? 0) > 0 || hasVideo);
}

final class MediaInfo {
  const MediaInfo({
    required this.id,
    required this.title,
    required this.author,
    required this.durationSec,
    required this.thumbnail,
    required this.pageUrl,
    required this.site,
    required this.isPlaylist,
    required this.entryCount,
    required this.maxHeight,
    required this.bestAudioKbps,
    required this.hasAudio,
    required this.hasVideo,
    required this.drm,
    required this.license,
    required this.isCreativeCommons,
    this.formats = const [],
    this.isLive = false,
    this.isUpcoming = false,
    this.chapterCount = 0,
    this.subtitleLangs = const [],
  });

  final String id;
  final String title;
  final String? author;
  final double? durationSec;
  final String? thumbnail;
  final String? pageUrl;
  final String site;
  final bool isPlaylist;
  final int entryCount;
  final int? maxHeight;
  final int? bestAudioKbps;
  final bool hasAudio;
  final bool hasVideo;
  final bool drm;
  final String? license;
  final bool isCreativeCommons;
  final List<MediaFormat> formats;
  final bool isLive;
  final bool isUpcoming;
  final int chapterCount;
  final List<String> subtitleLangs;
}

class InfoParseException extends FluxException {
  const InfoParseException(String message) : super('bad_info', message);
}

String? _str(Object? v) => v is String && v.isNotEmpty ? v : null;
double? _dbl(Object? v) => v is num && v.isFinite ? v.toDouble() : null;

MediaInfo parseInfoJson(String text) {
  final Object? json;
  try {
    json = jsonDecode(text);
  } on FormatException {
    throw const InfoParseException('Réponse du moteur illisible.');
  }
  if (json is! Map || json['id'] is! String) throw const InfoParseException('Réponse du moteur inattendue.');
  return normalizeInfo(json.cast<String, Object?>());
}

final _videoExt = RegExp(r'^(mp4|webm|mkv|mov|m4v|avi|flv|3gp|ts|m3u8|mpd)$', caseSensitive: false);

MediaInfo normalizeInfo(Map<String, Object?> raw) {
  final rawFormats = [for (final f in raw['formats'] is List ? raw['formats']! as List : const []) if (f is Map) f];
  final entries = raw['entries'];
  final isPlaylist = raw['_type'] == 'playlist' || entries is List;
  final formats = [
    for (final f in rawFormats)
      MediaFormat(
        ext: _str(f['ext']),
        height: _dbl(f['height'])?.round(),
        vcodec: _str(f['vcodec']),
        acodec: _str(f['acodec']),
        abr: _dbl(f['abr']),
        tbr: _dbl(f['tbr']),
        bytes: _dbl(f['filesize']) ?? _dbl(f['filesize_approx']),
        drm: f['has_drm'] == true || f['has_drm'] == 'maybe',
        hdr: _str(f['dynamic_range']) != null && f['dynamic_range'] != 'SDR',
      ),
  ];
  final heights = [for (final f in formats) if ((f.height ?? 0) > 0) f.height!];
  final rates = [for (final f in formats) if ((f.abr ?? 0) > 0) f.abr!];
  // Codec inconnu : on se fie à l'extension du conteneur.
  final hasVideo = heights.isNotEmpty || formats.any((f) => f.vcodec != null ? f.vcodec != 'none' : _videoExt.hasMatch(f.ext ?? ''));
  final hasAudio = formats.any((f) => f.acodec != 'none') || rates.isNotEmpty;
  final license = _str(raw['license']);
  final title = _str(raw['title'])?.trim() ?? '';
  final live = raw['live_status'];
  final thumb = _str(raw['thumbnail']);
  return MediaInfo(
    id: raw['id']! as String,
    title: title.isEmpty ? 'Sans titre' : title,
    author: _str(raw['uploader']) ?? _str(raw['channel']),
    durationSec: _dbl(raw['duration']),
    thumbnail: thumb != null && RegExp('^https?://').hasMatch(thumb) ? thumb : null,
    pageUrl: _str(raw['webpage_url']) ?? _str(raw['original_url']),
    site: _str(raw['extractor_key']) ?? 'Generic',
    isPlaylist: isPlaylist,
    entryCount: isPlaylist
        ? (_dbl(raw['playlist_count'])?.round() ?? (entries is List ? entries.where((e) => e != null).length : 0))
        : 1,
    maxHeight: heights.isEmpty ? null : heights.reduce((a, b) => a > b ? a : b),
    bestAudioKbps: rates.isEmpty ? null : rates.reduce((a, b) => a > b ? a : b).round(),
    hasAudio: isPlaylist || hasAudio || formats.isEmpty,
    hasVideo: isPlaylist || hasVideo,
    drm: detectDrm(raw['has_drm'] == true, formats),
    license: license,
    isCreativeCommons: license != null && RegExp(r'creative\s*commons|\bcc[- ]by', caseSensitive: false).hasMatch(license),
    formats: formats,
    isLive: live == 'is_live' || (live == null && raw['is_live'] == true),
    isUpcoming: live == 'is_upcoming',
    chapterCount: raw['chapters'] is List ? (raw['chapters']! as List).length : 0,
    subtitleLangs: raw['subtitles'] is Map ? [for (final k in (raw['subtitles']! as Map).keys) if (k is String && k != 'live_chat') k] : const [],
  );
}

/// Règle non négociable : un média chiffré est refusé (signalé globalement, ou sur toutes ses pistes).
bool detectDrm(bool global, List<MediaFormat> formats) => global || (formats.isNotEmpty && formats.every((f) => f.drm));
