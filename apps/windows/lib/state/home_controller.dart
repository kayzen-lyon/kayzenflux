import 'package:flutter/widgets.dart';
import 'package:flux_core/flux_core.dart';

import '../services/engine_service.dart';
import '../services/page_service.dart';
import '../services/queue_service.dart';
import '../services/settings_service.dart';

enum MediaTab { video, audio, montage }

/// Titre d'un média trouvé dans une page ; à défaut, son nom de fichier ou son site.
String mediaTitle(PageMedia m) {
  final raw = Uri.parse(m.url).path.split('/').where((s) => s.isNotEmpty).lastOrNull ?? '';
  String last;
  try {
    last = Uri.decodeComponent(raw);
  } catch (_) {
    last = raw;
  }
  return m.title ?? (last.contains('.') ? last : 'Média de ${siteName('', m.url)}');
}

/// Analyse d'un lien et choix du format. Survit aux changements de page.
final class HomeController extends ChangeNotifier {
  HomeController(this._engine, this._queue, this._settings, this._pages);
  final EngineService _engine;
  final QueueService _queue;
  final SettingsService _settings;
  final PageService _pages;

  final url = TextEditingController();
  final focus = FocusNode();
  final clipStart = TextEditingController();
  final clipEnd = TextEditingController();
  final langs = TextEditingController();
  final maxMinutes = TextEditingController();

  bool loading = false;
  String? error;
  String? errorCode;
  MediaInfo? info;
  int _run = 0;

  /// Médias trouvés dans une page que le moteur ne connaît pas, et ceux qui sont cochés.
  PageScan? page;
  String? _pageUrl;
  final picked = <String>{};
  Preset pagePreset = Preset.mp41080;
  ({String url, String? referer})? _embedded;

  /// La liste de la page est affichée, plutôt qu'un de ses médias.
  bool get showsPage => page != null && info == null && !loading && error == null;
  String? get _referer => _embedded?.url == url.text.trim() ? _embedded?.referer : null;

  MediaTab tab = MediaTab.video;
  Preset video = Preset.mp41080;
  Preset audio = Preset.mp3;
  VideoContainer container = VideoContainer.mp4;
  VideoCodec codec = VideoCodec.auto;
  SponsorMode sponsorMode = SponsorMode.off;
  Set<SponsorCategory> sponsorCategories = SponsorCategory.defaults.toSet();
  bool metadata = true, subtitles = false, autoSubs = false, subsAsFile = false, chapters = false, normalize = false, transcript = false;
  bool wholePlaylist = true, redoAll = false;
  bool clip = false, clipPrecise = false, custom = false;
  bool liveFromStart = false, waitForLive = true;

  Preset get preset => switch (tab) { MediaTab.video => video, MediaTab.audio => audio, MediaTab.montage => Preset.montage };
  bool get isLive => info != null && (info!.isLive || info!.isUpcoming);

  /// Le lien d'une vidéo peut aussi désigner la playlist qui la contient.
  bool get mayBePlaylist => info != null && !info!.isPlaylist && RegExp(r'[?&]list=[\w-]+').hasMatch(url.text);

  void edit(VoidCallback change) {
    change();
    notifyListeners();
  }

  void _defaults(MediaInfo i) {
    final s = _settings.value;
    tab = !i.hasVideo ? MediaTab.audio : (s.preset.isAudio ? MediaTab.audio : s.preset == Preset.montage ? MediaTab.montage : MediaTab.video);
    if (s.preset.isAudio) audio = s.preset;
    if (!s.preset.isAudio && s.preset != Preset.montage) video = s.preset;
    container = s.container;
    codec = s.codec;
    sponsorMode = s.sponsorMode;
    sponsorCategories = s.sponsorCategories.toSet();
    metadata = s.embedMetadata;
    subtitles = s.subtitles;
    autoSubs = s.autoSubs;
    subsAsFile = s.subsAsFile;
    langs.text = s.subLangs.join(', ');
    normalize = s.normalizeAudio;
    transcript = s.transcript;
    chapters = redoAll = clip = clipPrecise = liveFromStart = false;
    wholePlaylist = waitForLive = true;
    clipStart.clear();
    clipEnd.clear();
    maxMinutes.clear();
  }

  Future<void> analyze({String? link, bool playlist = false, bool keepPage = false}) async {
    if (link != null) url.text = link;
    final text = url.text.trim();
    final target = firstUrlIn(text) ?? text;
    if (target.isEmpty) return focus.requestFocus();
    // Réessayer ou élargir à la playlist garde la liste de la page.
    final keep = keepPage || (page != null && link == null && _embedded?.url == target);
    final run = ++_run;
    edit(() {
      loading = true;
      error = errorCode = null;
      info = null;
      if (!keep) page = null;
    });
    try {
      final MediaInfo found;
      try {
        found = await _engine.fetchInfo(target, playlist: playlist, referer: _referer);
      } on FluxException catch (e) {
        if (e.code != 'unsupported' || keep || run != _run) rethrow;
        return await _searchPage(target, run);
      }
      if (run != _run) return;
      url.text = target;
      _defaults(found);
      info = found;
    } on FluxException catch (e) {
      if (run != _run) return;
      error = e.message;
      errorCode = e.code;
    } catch (_) {
      if (run != _run) return;
      error = 'Analyse impossible.';
      errorCode = 'unknown';
    }
    if (run == _run) edit(() => loading = false);
  }

  /// Le moteur ne connaît pas ce site : on cherche les médias publics dans la page elle-même.
  Future<void> _searchPage(String target, int run) async {
    final found = await _pages.scan(target);
    if (run != _run) return;
    if (found.media.isEmpty) {
      throw found.reserved > 0
          ? const FluxException('login', 'Les médias de cette page sont réservés aux abonnés du site : KAYZEN Flux ne les télécharge pas.')
          : const FluxException('unsupported', 'Aucune vidéo ni aucun son trouvé dans cette page. Ouvrez la page précise de la vidéo, puis collez son adresse ici. Certains lecteurs restent invisibles pour KAYZEN Flux.');
    }
    url.text = target;
    _pageUrl = target;
    page = found;
    picked.clear();
    final usual = _settings.value.preset;
    // Une page qui ne contient que du son n'a pas de vidéo à proposer.
    pagePreset = found.media.every((m) => m.audio) && !usual.isAudio ? Preset.mp3 : usual;
    if (found.media.length == 1 && found.reserved == 0) return openMedia(found.media.first);
    edit(() => loading = false);
  }

  /// Ouvre un média de la page avec tous ses réglages.
  Future<void> openMedia(PageMedia m) {
    _embedded = (url: m.url, referer: m.referer);
    return analyze(link: m.url, keepPage: true);
  }

  /// Arrête l'analyse ; depuis la liste d'une page, y revient.
  void cancel() => page != null ? backToPage() : reset(clearUrl: false);

  void backToPage() => edit(() {
        _run++;
        loading = false;
        error = errorCode = null;
        info = null;
        url.text = _pageUrl ?? '';
      });

  /// Met en file les médias cochés, avec les options par défaut. Renvoie leur nombre.
  int downloadPicked() {
    final s = _settings.value, chosen = [for (final m in page!.media) if (picked.contains(m.url)) m];
    for (final m in chosen) {
      _queue.enqueue(
        DownloadSpec(
          url: m.url,
          preset: pagePreset,
          container: s.container,
          codec: s.codec,
          sponsorMode: s.sponsorMode,
          sponsorCategories: s.sponsorCategories,
          embedMetadata: s.embedMetadata,
          subtitles: s.subtitles,
          subLangs: s.subLangs,
          autoSubs: s.autoSubs,
          subsAsFile: s.subsAsFile,
          normalizeAudio: s.normalizeAudio && pagePreset.isAudio,
          transcript: s.transcript,
          referer: m.referer,
        ),
        title: mediaTitle(m),
        thumbnail: m.thumbnail,
        site: siteName('', m.url),
      );
      picked.remove(m.url);
    }
    notifyListeners();
    return chosen.length;
  }

  /// Abandonne l'analyse en cours ou le résultat affiché.
  void reset({bool clearUrl = true}) => edit(() {
        _run++;
        loading = false;
        error = errorCode = null;
        info = null;
        page = null;
        _embedded = null;
        if (clearUrl) url.clear();
      });

  /// Section ouverte sans aucun temps saisi : tout le média.
  bool get hasClip => clip && (clipStart.text.trim().isNotEmpty || clipEnd.text.trim().isNotEmpty);

  String? get clipError {
    if (!hasClip) return null;
    double? read(TextEditingController c) => c.text.trim().isEmpty ? null : parseTimecode(c.text);
    if ((clipStart.text.trim().isNotEmpty && read(clipStart) == null) || (clipEnd.text.trim().isNotEmpty && read(clipEnd) == null)) return 'Écrivez les temps comme 1:20 ou 1:02:03.';
    return checkClip(read(clipStart), read(clipEnd), info?.durationSec);
  }

  DownloadSpec get spec {
    final live = isLive, useClip = hasClip && !live && clipError == null, a = preset.isAudio;
    final minutes = int.tryParse(maxMinutes.text.trim());
    return DownloadSpec(
      url: url.text.trim(),
      preset: preset,
      container: container,
      codec: container == VideoContainer.webm && (codec == VideoCodec.h264 || codec == VideoCodec.h265) ? VideoCodec.auto : codec,
      sponsorMode: live ? SponsorMode.off : sponsorMode,
      sponsorCategories: [for (final c in SponsorCategory.values) if (sponsorCategories.contains(c)) c],
      embedMetadata: metadata,
      subtitles: subtitles && !live,
      subLangs: parseLangs(langs.text.split(RegExp(r'[,;\s]+')).where((l) => l.isNotEmpty).toList()) ?? const ['fr', 'en'],
      autoSubs: autoSubs,
      subsAsFile: subsAsFile,
      splitChapters: chapters && !live && !useClip,
      normalizeAudio: normalize && a,
      transcript: transcript && !live,
      playlist: (info?.isPlaylist ?? false) && wholePlaylist,
      redoAll: redoAll,
      clipStart: useClip ? parseTimecode(clipStart.text) : null,
      clipEnd: useClip ? parseTimecode(clipEnd.text) : null,
      clipPrecise: clipPrecise,
      live: live,
      liveFromStart: live && liveFromStart,
      waitForLive: (info?.isUpcoming ?? false) && waitForLive,
      maxDurationSec: live && minutes != null && minutes > 0 ? minutes * 60 : null,
      referer: _referer,
    );
  }

  Job download() {
    final i = info!;
    final job = _queue.enqueue(spec,
        title: i.title, author: i.author, thumbnail: i.thumbnail, durationSec: i.durationSec, site: i.site, entryCount: i.isPlaylist && wholePlaylist ? i.entryCount : 1);
    // Un média choisi dans une page ramène à la liste, pour en prendre d'autres.
    page == null ? reset() : backToPage();
    return job;
  }

  Future<void> keepAsDefault() => _settings.patch({
        'preset': preset.id,
        'container': container.name,
        'codec': codec.name,
        'sponsorMode': sponsorMode.name,
        'sponsorCategories': [for (final c in sponsorCategories) c.name],
        'embedMetadata': metadata,
        'subtitles': subtitles,
        'autoSubs': autoSubs,
        'subsAsFile': subsAsFile,
        'subLangs': spec.subLangs,
        'normalizeAudio': normalize,
        'transcript': transcript,
      });
}
