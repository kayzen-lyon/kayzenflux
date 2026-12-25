import '../model/download_spec.dart';
import 'info.dart';
import 'presets.dart';

double? _sizeOf(MediaFormat f, double? duration) {
  if (f.bytes != null) return f.bytes;
  final rate = f.tbr ?? f.abr;
  return rate != null && duration != null ? rate * 1000 / 8 * duration : null;
}

bool _codec(MediaFormat f, VideoCodec c) => switch (c) {
      VideoCodec.auto => true,
      VideoCodec.h264 => RegExp('^(avc|h264)').hasMatch(f.vcodec ?? ''),
      VideoCodec.h265 => RegExp('^(hev|hvc|h265)').hasMatch(f.vcodec ?? ''),
      VideoCodec.vp9 => RegExp('^vp0?9').hasMatch(f.vcodec ?? ''),
      VideoCodec.av1 => RegExp('^av01').hasMatch(f.vcodec ?? ''),
    };

/// Taille approximative du fichier final en octets, ou null si une donnée manque.
/// Le site annonce parfois des tailles approchées : l'interface écrit toujours « environ ».
double? estimateBytes(MediaInfo info, DownloadSpec spec) {
  if (info.isPlaylist || info.isLive || info.isUpcoming || spec.live) return null;
  final full = info.durationSec;
  if (spec.isClip && (full == null || full <= 0)) return null;
  final ratio = spec.isClip ? (((spec.clipEnd ?? full!) - (spec.clipStart ?? 0)) / full!).clamp(0.0, 1.0) : 1.0;

  if (spec.preset.isAudio) {
    // Réencodage à débit connu : la durée suffit. FLAC dépend du contenu, donc inconnu.
    if (spec.preset == Preset.mp3) return full == null ? null : 320000 / 8 * full * ratio;
    if (spec.preset == Preset.wav) return full == null ? null : 48000 * 2 * 2 * full * ratio;
    if (spec.preset == Preset.flac) return null;
  }
  final audios = [for (final f in info.formats) if (f.hasAudio && !f.hasVideo) f];
  bool preferred(MediaFormat f) => switch (spec.preset) {
        Preset.m4a => f.ext == 'm4a',
        Preset.opus => (f.acodec ?? '').startsWith('opus'),
        _ => spec.effectiveContainer == VideoContainer.webm ? (f.acodec ?? '').startsWith('opus') : true,
      };
  final pool = audios.where(preferred).isNotEmpty ? audios.where(preferred).toList() : audios;
  pool.sort((a, b) => (b.abr ?? b.tbr ?? 0).compareTo(a.abr ?? a.tbr ?? 0));
  final audio = pool.isEmpty ? null : _sizeOf(pool.first, full);
  if (spec.preset.isAudio) return audio == null ? null : audio * ratio;
  if (spec.preset == Preset.montage) return null;

  final max = spec.preset.height!;
  var videos = [for (final f in info.formats) if (f.hasVideo && (f.height ?? 0) <= max) f];
  final wanted = spec.codec != VideoCodec.auto
      ? spec.codec
      : (spec.preset == Preset.mp42160 || spec.container == VideoContainer.webm ? VideoCodec.auto : VideoCodec.h264);
  if (spec.container == VideoContainer.webm) videos = [for (final f in videos) if (_codec(f, VideoCodec.vp9) || _codec(f, VideoCodec.av1)) f];
  if (videos.any((f) => _codec(f, wanted))) videos = videos.where((f) => _codec(f, wanted)).toList();
  if (videos.isEmpty) return null;
  videos.sort((a, b) {
    final h = (b.height ?? 0).compareTo(a.height ?? 0);
    return h != 0 ? h : (b.tbr ?? 0).compareTo(a.tbr ?? 0);
  });
  final best = videos.first, size = _sizeOf(best, full);
  if (size == null) return null;
  if (best.hasAudio && audios.isEmpty) return size * ratio;
  return audio == null ? null : (size + audio) * ratio;
}
