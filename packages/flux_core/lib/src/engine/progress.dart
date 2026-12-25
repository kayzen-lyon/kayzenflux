import 'dart:convert';

import 'args.dart';

sealed class EngineEvent {
  const EngineEvent();
}

final class ProgressEvent extends EngineEvent {
  const ProgressEvent({required this.status, this.downloaded, this.total, this.speed, this.eta, this.playlistIndex, this.percent});
  final String status;
  final double? downloaded;
  final double? total;
  final double? speed;
  final double? eta;
  final int? playlistIndex;
  final double? percent;
}

final class PhaseEvent extends EngineEvent {
  const PhaseEvent(this.label);
  final String label;
}

final class FileEvent extends EngineEvent {
  const FileEvent(this.path);
  final String path;
}

final class MetaEvent extends EngineEvent {
  const MetaEvent({this.title, this.author, this.thumbnail, this.durationSec, this.site});
  final String? title;
  final String? author;
  final String? thumbnail;
  final double? durationSec;
  final String? site;
}

final class ErrorEvent extends EngineEvent {
  const ErrorEvent(this.message);
  final String message;
}

final class LogEvent extends EngineEvent {
  const LogEvent(this.line);
  final String line;
}

double? _num(String? v) {
  if (v == null || v.isEmpty || v == 'NA' || v == 'None') return null;
  final n = double.tryParse(v);
  return n == null || !n.isFinite ? null : n;
}

final _phases = <(RegExp, String)>[
  (RegExp(r'^\[Merger\]'), 'Fusion audio + vidéo'),
  (RegExp(r'^\[ExtractAudio\]'), 'Conversion audio'),
  (RegExp(r'^\[VideoConvertor\]|^\[VideoRemuxer\]'), 'Conversion vidéo'),
  (RegExp(r'^\[SponsorBlock\]|^\[ModifyChapters\]'), 'Traitement des segments sponsorisés'),
  (RegExp(r'^\[SplitChapters\]'), 'Découpage en chapitres'),
  (RegExp(r'^\[Metadata\]'), 'Ajout des métadonnées'),
  (RegExp(r'^\[EmbedThumbnail\]|^\[ThumbnailsConvertor\]'), 'Ajout de la pochette'),
  (RegExp(r'^\[EmbedSubtitle\]|^\[SubtitlesConvertor\]'), 'Ajout des sous-titres'),
  (RegExp(r'^\[wait\]', caseSensitive: false), 'En attente du début du direct'),
];

/// Analyse une ligne de sortie de yt-dlp (sortie standard ou d'erreur).
EngineEvent parseEngineLine(String raw) {
  final line = raw.trimRight();
  if (line.startsWith(progressPrefix)) {
    final f = line.substring(progressPrefix.length).split('|');
    String? at(int i) => i < f.length ? f[i] : null;
    final downloaded = _num(at(1)), total = _num(at(2)) ?? _num(at(3));
    final percent = downloaded != null && total != null && total > 0 ? (downloaded / total * 1000).clamp(0, 1000).round() / 10 : null;
    return ProgressEvent(
      status: f.first,
      downloaded: downloaded,
      total: total,
      speed: _num(at(4)),
      eta: _num(at(5)),
      playlistIndex: _num(at(6))?.round(),
      percent: percent,
    );
  }
  if (line.startsWith(filePrefix)) return FileEvent(line.substring(filePrefix.length));
  if (line.startsWith(metaPrefix)) {
    try {
      final m = jsonDecode(line.substring(metaPrefix.length)) as Map<String, Object?>;
      String? s(String k) => switch (m[k]) { final String v when v.isNotEmpty => v, _ => null };
      final thumb = s('thumbnail');
      return MetaEvent(
        title: s('title'),
        author: s('uploader') ?? s('channel'),
        thumbnail: thumb != null && RegExp('^https?://').hasMatch(thumb) ? thumb : null,
        durationSec: switch (m['duration']) { final num n => n.toDouble(), _ => null },
        site: s('extractor_key'),
      );
    } catch (_) {
      return LogEvent(line);
    }
  }
  if (line.startsWith('ERROR:')) return ErrorEvent(line.substring(6).trim());
  for (final (re, label) in _phases) {
    if (re.hasMatch(line)) return PhaseEvent(label);
  }
  return LogEvent(line);
}
