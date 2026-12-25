import '../engine/errors.dart';
import 'probe.dart';

enum ConvertTarget {
  mp3('mp3', 'MP3', '320 kbit/s, lu partout'),
  m4a('m4a', 'M4A', 'AAC 256 kbit/s, idéal iPhone'),
  opus('opus', 'Opus', '160 kbit/s, léger et de bonne qualité'),
  flac('flac', 'FLAC', 'Sans perte depuis une source sans perte'),
  wav('wav', 'WAV', 'Non compressé, volumineux'),
  mp4('mp4', 'MP4', 'H.264 et AAC, lu partout'),
  mkv('mkv', 'MKV', 'Change le conteneur sans réencoder'),
  montage('mp4', 'Montage', 'H.264 et cadence constante pour le montage');

  const ConvertTarget(this.extension, this.label, this.hint);
  final String extension;
  final String label;
  final String hint;

  bool get isAudio => index <= ConvertTarget.wav.index;

  /// Identifiant de préréglage le plus proche pour la bibliothèque partagée avec la 1.0.
  String get libraryPreset => switch (this) {
        mp3 => 'mp3-320',
        m4a => 'm4a',
        opus => 'opus',
        flac || wav => 'flac',
        mp4 || mkv => 'mp4-1080',
        montage => 'mp4-2160',
      };
}

/// Avertissement honnête : un conteneur sans perte n'améliore pas une source compressée.
String? qualityWarning(ConvertTarget t, MediaProbe p) =>
    (t == ConvertTarget.flac || t == ConvertTarget.wav) && !p.isLosslessAudio
        ? 'La source est déjà compressée : le fichier ${t.label} sera plus lourd, sans gain de qualité.'
        : null;

const _base = ['-hide_banner', '-nostdin', '-loglevel', 'error', '-progress', 'pipe:1', '-n', '-i'];

/// Commande ffmpeg de conversion. L'original n'est jamais écrit : la sortie est un autre fichier.
List<String> buildConvertArgs({required String input, required String output, required ConvertTarget target, required MediaProbe probe}) {
  if (probe.encrypted) throw const FluxException('drm', 'Ce fichier est protégé (DRM). KAYZEN Flux ne convertit jamais de contenu chiffré.');
  requireAbsolute(input, 'le fichier source');
  requireAbsolute(output, 'le fichier converti');
  if (input.toLowerCase() == output.toLowerCase()) throw const FluxException('same_file', 'La conversion ne peut pas écraser l’original.');
  if (target.isAudio) {
    if (!probe.hasAudio) throw const FluxException('no_audio', 'Ce fichier ne contient pas de son.');
    final cover = probe.coverIndex != null && const {ConvertTarget.mp3, ConvertTarget.m4a, ConvertTarget.flac}.contains(target);
    return [
      ..._base, input, '-map', '0:a:0',
      if (cover) ...['-map', '0:${probe.coverIndex}', '-c:v', 'copy', '-disposition:v:0', 'attached_pic'],
      '-map_metadata', '0',
      ...switch (target) {
        ConvertTarget.mp3 => ['-c:a', 'libmp3lame', '-b:a', '320k', '-id3v2_version', '3'],
        ConvertTarget.m4a => ['-c:a', 'aac', '-b:a', '256k', '-movflags', '+faststart'],
        ConvertTarget.opus => ['-c:a', 'libopus', '-b:a', '160k'],
        ConvertTarget.flac => ['-c:a', 'flac'],
        _ => ['-c:a', 'pcm_s16le'],
      },
      output,
    ];
  }
  if (!probe.hasVideo) throw const FluxException('no_video', 'Ce fichier ne contient pas de vidéo.');
  if (target == ConvertTarget.mkv) {
    return [
      ..._base, input, '-map', '0:v?', '-map', '0:a?', '-map', '0:s?', '-map_metadata', '0', '-c', 'copy',
      if (probe.subtitleStreams > 0 && probe.textSubtitles) ...['-c:s', 'srt'],
      output,
    ];
  }
  final montage = target == ConvertTarget.montage;
  if (montage && probe.isEditReady) {
    return [..._base, input, '-map', '0:v:0', '-map', '0:a:0', '-map_metadata', '0', '-c', 'copy', '-movflags', '+faststart', output];
  }
  final fps = parseFraction(probe.avgFps) != null ? probe.avgFps! : probe.fps;
  return [
    ..._base, input, '-map', '0:v:0', '-map', '0:a:0?', '-map_metadata', '0',
    '-vf', 'scale=trunc(iw/2)*2:trunc(ih/2)*2,format=yuv420p',
    '-c:v', 'libx264', '-preset', 'medium', '-crf', montage ? '18' : '20', '-profile:v', 'high',
    if (montage && parseFraction(fps) != null) ...['-fps_mode', 'cfr', '-r', fps!],
    '-c:a', 'aac', '-b:a', montage ? '320k' : '192k', if (montage) ...['-ar', '48000'],
    '-movflags', '+faststart', output,
  ];
}

/// Remise en ordre d'un direct arrêté : assemble les morceaux sans réencoder.
List<String> buildAssembleArgs(List<String> parts, String output, {bool audioOnly = false}) {
  if (parts.isEmpty) throw const FluxException('empty', 'Rien n’a été enregistré.');
  return [
    '-hide_banner', '-nostdin', '-loglevel', 'error', '-y', '-fflags', '+genpts+discardcorrupt',
    for (final p in parts) ...['-i', requireAbsolute(p, 'l’enregistrement')],
    if (!audioOnly) for (var i = 0; i < parts.length; i++) ...['-map', '$i:v?'],
    for (var i = 0; i < parts.length; i++) ...['-map', '$i:a?'],
    '-c', 'copy', requireAbsolute(output, 'le fichier final'),
  ];
}

/// Position lue dans la sortie de `-progress`, en secondes.
double? parseFfmpegTime(String line) {
  final m = RegExp(r'^out_time_(?:us|ms)=(\d+)').firstMatch(line);
  return m == null ? null : int.parse(m.group(1)!) / 1000000;
}
