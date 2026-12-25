import '../engine/presets.dart';

enum SponsorMode {
  off('Désactivé'),
  mark('Marquer en chapitres'),
  remove('Couper');

  const SponsorMode(this.label);
  final String label;
}

enum SponsorCategory {
  sponsor('Publicité intégrée', 'Promotion payée par une marque.'),
  selfpromo('Autopromotion', 'Produits, dons ou réseaux de l’auteur.'),
  interaction('Rappel d’abonnement', '« Abonnez-vous », « likez la vidéo ».'),
  intro('Introduction', 'Générique ou animation sans contenu.'),
  outro('Générique de fin', 'Crédits et cartes de fin.'),
  preview('Aperçu ou résumé', 'Extraits de ce qui va suivre ou précéder.'),
  filler('Digression', 'Passage hors sujet. Catégorie très large.'),
  // ignore: constant_identifier_names
  music_offtopic('Hors musique', 'Partie sans musique d’un clip.');

  const SponsorCategory(this.label, this.hint);
  final String label;
  final String hint;

  /// Catégories coupées par la version 1.0.
  static const defaults = [sponsor, selfpromo, interaction];
}

/// Tout ce que l'utilisateur a choisi pour un téléchargement. Enregistré dans la file.
final class DownloadSpec {
  const DownloadSpec({
    required this.url,
    required this.preset,
    this.container = VideoContainer.mp4,
    this.codec = VideoCodec.auto,
    this.sponsorMode = SponsorMode.off,
    this.sponsorCategories = SponsorCategory.defaults,
    this.embedMetadata = false,
    this.subtitles = false,
    this.subLangs = const ['fr', 'en'],
    this.autoSubs = false,
    this.subsAsFile = false,
    this.splitChapters = false,
    this.normalizeAudio = false,
    this.transcript = false,
    this.playlist = false,
    this.redoAll = false,
    this.clipStart,
    this.clipEnd,
    this.clipPrecise = false,
    this.live = false,
    this.liveFromStart = false,
    this.waitForLive = false,
    this.maxDurationSec,
    this.referer,
  });

  final String url;
  final Preset preset;
  final VideoContainer container;
  final VideoCodec codec;
  final SponsorMode sponsorMode;
  final List<SponsorCategory> sponsorCategories;
  final bool embedMetadata;
  final bool subtitles;
  final List<String> subLangs;
  final bool autoSubs;
  final bool subsAsFile;
  final bool splitChapters;
  final bool normalizeAudio;
  final bool transcript;
  final bool playlist;

  /// Ignore l'archive et reprend toute la playlist.
  final bool redoAll;
  final double? clipStart;
  final double? clipEnd;
  final bool clipPrecise;
  final bool live;
  final bool liveFromStart;
  final bool waitForLive;
  final int? maxDurationSec;

  /// Origine de la page où le média a été trouvé.
  final String? referer;

  bool get isClip => clipStart != null || clipEnd != null;

  /// Un extrait ou un direct relancé repart de zéro : la pause n'aurait pas de sens.
  bool get canPause => !isClip && !live;

  /// Conteneur réellement produit.
  VideoContainer get effectiveContainer => preset == Preset.montage ? VideoContainer.mp4 : container;

  /// Texte court du format réel, conservé dans la bibliothèque.
  String get profileLabel {
    if (preset.isAudio || preset == Preset.montage) return preset.short;
    final parts = [
      container.label,
      preset == Preset.mp42160 ? '4K' : '${preset.height}p',
      if (codec != VideoCodec.auto) codec.label,
    ];
    return parts.join(' · ');
  }

  /// Étiquettes affichées sur la carte de téléchargement.
  List<String> get optionLabels => [
        if (live) liveFromStart ? 'Direct depuis le début' : 'Direct',
        if (isClip) clipPrecise ? 'Extrait précis' : 'Extrait',
        if (sponsorMode == SponsorMode.remove && !isClip) 'SponsorBlock',
        if (sponsorMode == SponsorMode.mark && !isClip) 'SponsorBlock (chapitres)',
        if (normalizeAudio && preset.isAudio) 'Volume normalisé',
        if (splitChapters && !isClip) 'Chapitres',
        if (transcript) 'Transcription',
        if (subtitles) 'Sous-titres',
      ];

  Map<String, Object?> toJson() => {
        'url': url,
        'preset': preset.id,
        'container': container.name,
        'codec': codec.name,
        'sponsorMode': sponsorMode.name,
        'sponsorCategories': [for (final c in sponsorCategories) c.name],
        'embedMetadata': embedMetadata,
        'subtitles': subtitles,
        'subLangs': subLangs,
        'autoSubs': autoSubs,
        'subsAsFile': subsAsFile,
        'splitChapters': splitChapters,
        'normalizeAudio': normalizeAudio,
        'transcript': transcript,
        'playlist': playlist,
        'redoAll': redoAll,
        'clipStart': clipStart,
        'clipEnd': clipEnd,
        'clipPrecise': clipPrecise,
        'live': live,
        'liveFromStart': liveFromStart,
        'waitForLive': waitForLive,
        'maxDurationSec': maxDurationSec,
        if (referer != null) 'referer': referer,
      };

  static DownloadSpec? fromJson(Object? json) {
    if (json is! Map) return null;
    final url = json['url'], preset = Preset.tryParse(json['preset']);
    if (url is! String || preset == null) return null;
    bool b(String k) => json[k] == true;
    double? d(String k) => switch (json[k]) { final num n => n.toDouble(), _ => null };
    return DownloadSpec(
      url: url,
      preset: preset,
      container: VideoContainer.values.asNameMap()[json['container']] ?? VideoContainer.mp4,
      codec: VideoCodec.values.asNameMap()[json['codec']] ?? VideoCodec.auto,
      sponsorMode: SponsorMode.values.asNameMap()[json['sponsorMode']] ?? SponsorMode.off,
      sponsorCategories: parseSponsorCategories(json['sponsorCategories']) ?? SponsorCategory.defaults,
      embedMetadata: b('embedMetadata'),
      subtitles: b('subtitles'),
      subLangs: parseLangs(json['subLangs']) ?? const ['fr', 'en'],
      autoSubs: b('autoSubs'),
      subsAsFile: b('subsAsFile'),
      splitChapters: b('splitChapters'),
      normalizeAudio: b('normalizeAudio'),
      transcript: b('transcript'),
      playlist: b('playlist'),
      redoAll: b('redoAll'),
      clipStart: d('clipStart'),
      clipEnd: d('clipEnd'),
      clipPrecise: b('clipPrecise'),
      live: b('live'),
      liveFromStart: b('liveFromStart'),
      waitForLive: b('waitForLive'),
      maxDurationSec: d('maxDurationSec')?.round(),
      referer: json['referer'] is String ? json['referer'] as String : null,
    );
  }
}

List<SponsorCategory>? parseSponsorCategories(Object? v) {
  if (v is! List) return null;
  final out = [for (final c in SponsorCategory.values) if (v.contains(c.name)) c];
  return out.isEmpty ? null : out;
}

final _lang = RegExp(r'^[a-z]{2,3}(-[A-Za-z0-9]{2,8})?$');

/// Codes de langue valides, sans doublon ; null si la valeur est inutilisable.
List<String>? parseLangs(Object? v) {
  if (v is! List) return null;
  final out = <String>{for (final l in v) if (l is String && _lang.hasMatch(l)) l}.take(12).toList();
  return out.isEmpty ? null : out;
}
