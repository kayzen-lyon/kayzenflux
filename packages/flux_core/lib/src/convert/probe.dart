import 'dart:convert';

import '../engine/errors.dart';

/// Contenu d'un fichier local, lu par ffprobe.
final class MediaProbe {
  const MediaProbe({
    required this.durationSec,
    required this.formatName,
    this.videoCodec,
    this.videoProfile,
    this.pixFmt,
    this.width,
    this.height,
    this.fps,
    this.avgFps,
    this.hdr = false,
    this.audioCodec,
    this.audioStreams = 0,
    this.subtitleStreams = 0,
    this.textSubtitles = true,
    this.coverIndex,
    this.encrypted = false,
    this.tags = const {},
  });

  final double? durationSec;
  final String formatName;
  final String? videoCodec;
  final String? videoProfile;
  final String? pixFmt;
  final int? width;
  final int? height;

  /// Cadence annoncée et cadence moyenne, sous forme de fraction (« 30000/1001 »).
  final String? fps;
  final String? avgFps;
  final bool hdr;
  final String? audioCodec;
  final int audioStreams;
  final int subtitleStreams;
  final bool textSubtitles;

  /// Numéro de la piste image servant de pochette.
  final int? coverIndex;
  final bool encrypted;
  final Map<String, String> tags;

  bool get hasVideo => videoCodec != null;
  bool get hasAudio => audioCodec != null;
  bool get isLosslessAudio => const {'flac', 'alac', 'ape', 'wavpack', 'tta'}.contains(audioCodec) || (audioCodec ?? '').startsWith('pcm_');

  /// Déjà conforme au préréglage « Montage » : aucune perte à le garder tel quel.
  bool get isEditReady =>
      videoCodec == 'h264' &&
      pixFmt == 'yuv420p' &&
      !(videoProfile ?? '').contains('10') &&
      audioCodec == 'aac' &&
      parseFraction(fps) != null &&
      parseFraction(avgFps) != null &&
      (parseFraction(fps)! - parseFraction(avgFps)!).abs() < 0.02;
}

double? parseFraction(String? v) {
  final m = RegExp(r'^(\d+)(?:/(\d+))?$').firstMatch(v ?? '');
  if (m == null) return null;
  final d = int.parse(m.group(2) ?? '1');
  final n = int.parse(m.group(1)!);
  return d == 0 || n == 0 ? null : n / d;
}

List<String> buildProbeArgs(String path) => ['-v', 'error', '-show_format', '-show_streams', '-of', 'json', '-i', requireAbsolute(path, 'le fichier')];

final _encrypted = RegExp(r'^(drms|drmi|enca|encv)$');

MediaProbe parseProbe(String text) {
  final Object? root;
  try {
    root = jsonDecode(text);
  } on FormatException {
    throw const FluxException('bad_media', 'Ce fichier n’est pas un média lisible.');
  }
  if (root is! Map || root['streams'] is! List || (root['streams'] as List).isEmpty) {
    throw const FluxException('bad_media', 'Ce fichier n’est pas un média lisible.');
  }
  final streams = [for (final s in root['streams'] as List) if (s is Map) s];
  final format = root['format'] is Map ? root['format'] as Map : const <Object?, Object?>{};
  bool isCover(Map<Object?, Object?> s) => s['disposition'] is Map && (s['disposition'] as Map)['attached_pic'] == 1;
  Map<Object?, Object?>? first(bool Function(Map<Object?, Object?>) test) => streams.where(test).firstOrNull;
  final video = first((s) => s['codec_type'] == 'video' && !isCover(s));
  final audio = first((s) => s['codec_type'] == 'audio');
  final cover = first((s) => s['codec_type'] == 'video' && isCover(s));
  final subs = streams.where((s) => s['codec_type'] == 'subtitle').toList();
  String? s(Map<Object?, Object?>? m, String k) => switch (m?[k]) { final String v when v.isNotEmpty => v, _ => null };
  int? i(Map<Object?, Object?>? m, String k) => switch (m?[k]) { final num v => v.round(), _ => null };
  Map<String, String> tagsOf(Object? t) => t is Map ? {for (final e in t.entries) '${e.key}'.toLowerCase(): '${e.value}'} : const {};
  final transfer = s(video, 'color_transfer');
  return MediaProbe(
    durationSec: double.tryParse(s(format, 'duration') ?? s(audio, 'duration') ?? s(video, 'duration') ?? ''),
    formatName: s(format, 'format_name') ?? '',
    videoCodec: s(video, 'codec_name') ?? (video == null ? null : 'inconnu'),
    videoProfile: s(video, 'profile'),
    pixFmt: s(video, 'pix_fmt'),
    width: i(video, 'width'),
    height: i(video, 'height'),
    fps: s(video, 'r_frame_rate'),
    avgFps: s(video, 'avg_frame_rate'),
    hdr: transfer == 'smpte2084' || transfer == 'arib-std-b67',
    audioCodec: s(audio, 'codec_name') ?? (audio == null ? null : 'inconnu'),
    audioStreams: streams.where((x) => x['codec_type'] == 'audio').length,
    subtitleStreams: subs.length,
    textSubtitles: !subs.any((x) => const {'hdmv_pgs_subtitle', 'dvd_subtitle', 'dvb_subtitle'}.contains(x['codec_name'])),
    coverIndex: i(cover, 'index'),
    encrypted: streams.any((x) => _encrypted.hasMatch(s(x, 'codec_tag_string') ?? '')),
    // Ogg range ses étiquettes sur la piste audio, les autres sur le conteneur.
    tags: {...tagsOf(audio?['tags']), ...tagsOf(format['tags'])},
  );
}

/// Chemin absolu POSIX ou Windows. Il ne peut donc pas commencer par « - ».
bool isAbsolutePath(String p) => p.startsWith('/') || p.startsWith(r'\\') || RegExp(r'^[a-zA-Z]:[\\/]').hasMatch(p);

String requireAbsolute(String p, String what) {
  if (!isAbsolutePath(p) || RegExp(r'[\x00\n\r]').hasMatch(p)) throw FluxException('bad_path', 'Chemin invalide pour $what.');
  return p;
}
