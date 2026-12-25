/// Préréglages d'export. Un conteneur sans perte (FLAC, WAV) ne restaure jamais
/// la qualité d'une source déjà compressée : les libellés le disent.
enum MediaKind { audio, video }

enum Preset {
  mp3('mp3-320', MediaKind.audio, 'MP3 (320 kbps)', 'MP3', 'Compatible partout. Qualité plafonnée par la source.'),
  m4a('m4a', MediaKind.audio, 'M4A (AAC)', 'M4A', 'Idéal iPhone et Apple Music.'),
  opus('opus', MediaKind.audio, 'Opus (flux d’origine)', 'Opus', 'Souvent le flux audio d’origine, sans réencodage.'),
  flac('flac', MediaKind.audio, 'FLAC (conteneur)', 'FLAC', 'Pour logiciels de montage ou DJ. N’ajoute aucune qualité à la source.'),
  wav('wav', MediaKind.audio, 'WAV (conteneur)', 'WAV', 'Audio non compressé, fichier volumineux. N’ajoute aucune qualité à la source.', legacy: 'flac'),
  mp4720('mp4-720', MediaKind.video, 'MP4 (720p)', '720p', 'Léger, pour téléphone.', height: 720),
  mp41080('mp4-1080', MediaKind.video, 'MP4 (1080p)', '1080p', 'Full HD, compatible partout (H.264 privilégié).', height: 1080),
  mp42160('mp4-2160', MediaKind.video, 'MP4 (4K)', '4K', 'Meilleure définition disponible jusqu’à 2160p.', height: 2160),
  montage('montage', MediaKind.video, 'Montage (MP4 H.264)', 'Montage', 'Adapté aux logiciels de montage. Réencodé sur cet ordinateur si nécessaire : long en 4K.', height: 2160, legacy: 'mp4-2160');

  const Preset(this.id, this.kind, this.label, this.short, this.hint, {this.height, this._legacy});

  final String id;
  final MediaKind kind;
  final String label;
  final String short;
  final String hint;
  final int? height;
  final String? _legacy;

  /// Identifiant compris par la version 1.0, écrit dans les fichiers partagés avec elle.
  String get legacyId => _legacy ?? id;
  bool get isAudio => kind == MediaKind.audio;
  bool get isLegacy => _legacy == null;

  static Preset? tryParse(Object? id) {
    for (final p in values) {
      if (p.id == id) return p;
    }
    return null;
  }
}

enum VideoContainer {
  mp4('MP4', 'Lu partout'),
  mkv('MKV', 'Accepte tous les codecs et sous-titres'),
  webm('WebM', 'VP9 ou AV1 avec Opus uniquement');

  const VideoContainer(this.label, this.hint);
  final String label;
  final String hint;
}

/// Préférence de codec, jamais une garantie : le site décide des pistes proposées.
enum VideoCodec {
  auto('Automatique', null),
  h264('H.264', 'h264'),
  h265('H.265', 'h265'),
  vp9('VP9', 'vp9'),
  av1('AV1', 'av01');

  const VideoCodec(this.label, this.sortKey);
  final String label;
  final String? sortKey;
}

/// Garde-fous techniques, identiques pour tout le monde.
abstract final class Limits {
  static const maxPlaylistItems = 5000;
  static const maxParallelJobs = 6;
  static const maxFragments = 8;
  static const maxSubscriptions = 500;
}

/// Libellé d'un fichier vidéo avec sa définition réelle : « MP4 · 1080p » devient « MP4 · 720p »
/// quand la source ne va pas plus haut. Un film au format cinéma (1920 × 804) reste en 1080p.
String actualLabel(String label, int? width, int? height) {
  final m = RegExp(r'\b(4K|\d{3,4}p)\b').firstMatch(label);
  if (m == null || width == null || height == null || width <= 0 || height <= 0) return label;
  final short = width < height ? width : height, long = width < height ? height : width;
  final wide = (long * 9 / 16).round(), definition = wide > short ? wide : short;
  final wanted = m[1] == '4K' ? 2160 : int.parse(m[1]!.substring(0, m[1]!.length - 1));
  return definition >= wanted * 0.95 ? label : label.replaceRange(m.start, m.end, '${definition}p');
}
