import '../model/download_spec.dart';
import 'errors.dart';
import 'filenames.dart';
import 'presets.dart';
import 'url.dart';

/// Préfixes des lignes machine émises par yt-dlp et relues par l'application.
const progressPrefix = 'KZP|';
const filePrefix = 'KZF|';
const metaPrefix = 'KZM|';

const progressTemplate = 'download:$progressPrefix'
    '%(progress.status)s|%(progress.downloaded_bytes)s|%(progress.total_bytes)s|%(progress.total_bytes_estimate)s|%(progress.speed)s|%(progress.eta)s|%(info.playlist_index)s';

/// Normalisation EBU R128 (environ -16 LUFS, niveau des plateformes de podcast).
const loudnormFilter = 'loudnorm=I=-16:TP=-1.5:LRA=11';

/// Normaliser oblige à réencoder. yt-dlp recopie le son quand il a déjà le bon format, et ffmpeg refuse
/// alors le filtre : l'encodeur est donc toujours imposé. loudnorm sort en 192 kHz, d'où le retour à 48 kHz.
const _loudnormEncoders = {
  Preset.mp3: '-c:a libmp3lame -b:a 320k',
  Preset.m4a: '-c:a aac -b:a 256k',
  Preset.opus: '-c:a libopus -b:a 160k',
  Preset.flac: '-c:a flac',
  Preset.wav: '-c:a pcm_s16le',
};

class ArgsException extends FluxException {
  const ArgsException(String message) : super('invalid_request', message);
}

/// Contexte d'exécution : tout ce qui ne dépend pas du choix de l'utilisateur pour ce média.
final class EngineContext {
  const EngineContext({
    required this.outputDir,
    this.tempDir,
    this.filenameTemplate = FilenameTemplate.titleId,
    this.ffmpegLocation,
    this.denoPath,
    this.archiveFile,
    this.fragments = 1,
    this.limitRateBytes,
    this.playlistLimit,
    this.allowLocal = false,
  });

  final String outputDir;
  final String? tempDir;
  final FilenameTemplate filenameTemplate;
  final String? ffmpegLocation;
  final String? denoPath;
  final String? archiveFile;
  final int fragments;

  /// Limite par téléchargement, en octets par seconde.
  final int? limitRateBytes;
  final int? playlistLimit;
  final bool allowLocal;
}

String _checkedUrl(String url, bool allowLocal) => switch (validateUrl(url, allowLocal: allowLocal)) {
      UrlOk(:final url) => url,
      UrlRefused(:final reason) => throw ArgsException(reason),
    };

List<String> _formatArgs(DownloadSpec s) {
  final audio = switch (s.preset) {
    Preset.mp3 => ['-f', 'ba/b', '-x', '--audio-format', 'mp3', '--audio-quality', '320K'],
    Preset.m4a => ['-f', 'ba[ext=m4a]/ba/b', '-x', '--audio-format', 'm4a'],
    Preset.opus => ['-f', 'ba[acodec^=opus]/ba/b', '-x', '--audio-format', 'opus'],
    Preset.flac => ['-f', 'ba/b', '-x', '--audio-format', 'flac'],
    Preset.wav => ['-f', 'ba/b', '-x', '--audio-format', 'wav'],
    _ => null,
  };
  if (audio != null) return audio;
  final h = s.preset.height!;
  if (s.preset == Preset.montage) {
    // Une source SDR est préférée ; le fichier est ensuite contrôlé, puis réencodé si nécessaire.
    return [
      '-f', 'bv*[height<=?$h][dynamic_range=?SDR]+ba/bv*[height<=?$h]+ba/b[height<=?$h]/b',
      '-S', 'res,fps,vcodec:h264,acodec:m4a', '--merge-output-format', 'mkv',
    ];
  }
  if (s.container == VideoContainer.webm) {
    final v = switch (s.codec) {
      VideoCodec.av1 => '[vcodec^=av01]',
      VideoCodec.vp9 => '[vcodec~=\'^vp0?9\']',
      VideoCodec.auto => '[vcodec~=\'^(vp0?9|av01)\']',
      _ => throw const ArgsException('Le format WebM accepte seulement les codecs VP9 et AV1.'),
    };
    return ['-f', 'bv*[height<=?$h]$v+ba[acodec^=opus]/b[ext=webm][height<=?$h]$v', '-S', 'res,fps', '--merge-output-format', 'webm'];
  }
  final sort = s.codec == VideoCodec.auto
      ? (s.preset == Preset.mp42160 ? 'res,fps' : 'vcodec:h264,res,acodec:m4a')
      : 'vcodec:${s.codec.sortKey},res,fps';
  return [
    '-f', s.preset == Preset.mp42160 ? 'bv*[height<=?$h]+ba/b' : 'bv*[height<=?$h]+ba/b[height<=?$h]',
    '-S', sort, '--merge-output-format', s.container.name,
  ];
}

/// Construit la commande yt-dlp sous forme de tableau (aucune injection possible).
/// L'URL est toujours placée après « -- » pour ne jamais être lue comme une option.
List<String> buildDownloadArgs(DownloadSpec s, EngineContext c) {
  final url = _checkedUrl(s.url, c.allowLocal);
  if (c.outputDir.isEmpty || c.outputDir.startsWith('-')) throw const ArgsException('Dossier de sortie invalide.');
  if (s.isClip && s.playlist) throw const ArgsException('Un extrait ne peut pas être pris sur une playlist.');
  if (s.isClip && s.live) throw const ArgsException('Un extrait ne peut pas être pris sur un direct.');
  final audio = s.preset.isAudio;
  final webm = !audio && s.effectiveContainer == VideoContainer.webm;

  var name = c.filenameTemplate.template;
  if (s.isClip) name = name.replaceFirst('.%(ext)s', ' (${clipSuffix(s.clipStart ?? 0, s.clipEnd)}).%(ext)s');

  final args = <String>[
    
    // --print rend yt-dlp muet : sans cette option, aucune progression n'est affichée.
    '--no-quiet',
    '--newline', '--no-colors', '--ignore-config', '--no-simulate',
    '--progress-template', progressTemplate,
    '--print', 'video:$metaPrefix%(.{title,uploader,channel,thumbnail,duration,extractor_key})j',
    '--print', 'after_move:$filePrefix%(filepath)s',
    '-P', c.outputDir,
    if (c.tempDir != null) ...['-P', 'temp:${c.tempDir}'],
    '-o', name,
    '--windows-filenames',
    ..._formatArgs(s),
  ];

  if (s.playlist) {
    final limit = (c.playlistLimit ?? Limits.maxPlaylistItems).clamp(1, Limits.maxPlaylistItems);
    args.addAll([
      '--yes-playlist', '--playlist-items', '1:$limit',
      '-o', '%(playlist_title).80B/%(playlist_index)03d - %(title).120B [%(id)s].%(ext)s',
      if (c.archiveFile != null) ...['--download-archive', c.archiveFile!],
    ]);
  } else {
    args.add('--no-playlist');
  }

  if (!s.isClip && !s.live && s.sponsorMode != SponsorMode.off) {
    args.addAll([
      s.sponsorMode == SponsorMode.remove ? '--sponsorblock-remove' : '--sponsorblock-mark',
      s.sponsorCategories.map((x) => x.name).join(','),
    ]);
  }
  if (s.embedMetadata) {
    args.add('--embed-metadata');
    // WAV et WebM n'acceptent pas de pochette : le moteur échouerait.
    if (s.preset != Preset.wav && !webm) args.addAll(['--embed-thumbnail', '--convert-thumbnails', 'jpg']);
  }
  if (!s.live && (s.subtitles || s.transcript)) {
    args.addAll([
      '--write-subs', '--sub-langs', [for (final l in s.subLangs) '$l.*', '-live_chat'].join(','), '--convert-subs', 'srt',
      if (s.transcript || s.autoSubs) '--write-auto-subs',
      // Les sous-titres intégrés sont retirés du disque : on les garde si une transcription est demandée.
      if (!audio && !webm && s.subtitles && !s.subsAsFile && !s.transcript) '--embed-subs',
    ]);
  }
  if (s.normalizeAudio && audio) args.addAll(['--postprocessor-args', 'ExtractAudio:-af $loudnormFilter -ar 48000 ${_loudnormEncoders[s.preset]}']);
  if (s.splitChapters && !s.isClip && !s.live) {
    args.addAll(['--split-chapters', '-o', 'chapter:%(title).80B - chapitres/%(section_number)02d - %(section_title).100B.%(ext)s']);
  }
  if (s.isClip) {
    final end = s.clipEnd == null ? 'inf' : _seconds(s.clipEnd!);
    args.addAll(['--download-sections', '*${_seconds(s.clipStart ?? 0)}-$end', if (s.clipPrecise) '--force-keyframes-at-cuts']);
  }
  if (s.live) {
    // MPEG-TS : le fichier reste lisible même si l'enregistrement est interrompu.
    args.addAll([
      '--hls-use-mpegts',
      s.liveFromStart ? '--live-from-start' : '--no-live-from-start',
      if (s.waitForLive) ...['--wait-for-video', '30-120'],
    ]);
  }
  if (c.fragments > 1 && !s.live) args.addAll(['-N', '${c.fragments.clamp(1, Limits.maxFragments)}']);
  if (c.limitRateBytes case final rate? when rate > 0) args.addAll(['--limit-rate', '$rate']);
  if (c.ffmpegLocation != null) args.addAll(['--ffmpeg-location', c.ffmpegLocation!]);
  args.addAll([..._refererArgs(s.referer, c.allowLocal), ..._common(c.denoPath), '--', url]);
  return args;
}

String _seconds(double s) => s == s.roundToDouble() ? '${s.round()}' : s.toStringAsFixed(3);

List<String> _common(String? deno) => deno == null ? const [] : ['--encoding', 'utf-8', '--js-runtimes', 'deno:$deno'];

/// Certains lecteurs intégrés ne répondent que si la page qui les contient est annoncée, comme le fait un navigateur.
List<String> _refererArgs(String? referer, bool allowLocal) => referer == null ? const [] : ['--add-headers', 'Referer:${_checkedUrl(referer, allowLocal)}'];

/// Informations sur un lien, sans rien télécharger.
List<String> buildInfoArgs(String url, {bool playlist = false, bool allowLocal = false, String? denoPath, String? referer}) => [
      '--ignore-config', '--no-colors', '-J', '--no-warnings',
      playlist ? '--flat-playlist' : '--no-playlist',
      ..._refererArgs(referer, allowLocal),
      ..._common(denoPath),
      '--', _checkedUrl(url, allowLocal),
    ];

/// Ouvre une page sans rien télécharger d'autre, et rend son contenu (voir [parseDumpedPage]).
List<String> buildPageArgs(String url, {bool allowLocal = false, String? denoPath, String? referer}) => [
      '--ignore-config', '--no-colors', '--no-warnings', '--simulate', '--no-quiet', '--no-playlist', '--dump-pages',
      ..._refererArgs(referer, allowLocal),
      ..._common(denoPath),
      '--', _checkedUrl(url, allowLocal),
    ];

/// Dernières entrées d'une chaîne, d'une playlist ou d'un flux.
List<String> buildFeedArgs(String url, int limit, {String? denoPath}) => [
      '--ignore-config', '--no-colors', '--no-warnings', '-J', '--flat-playlist',
      '--playlist-items', '1:${limit.clamp(1, 50)}',
      ..._common(denoPath),
      '--', url,
    ];
