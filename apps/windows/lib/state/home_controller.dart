import 'package:flutter/widgets.dart';
import 'package:flux_core/flux_core.dart';

import '../services/engine_service.dart';
import '../services/queue_service.dart';
import '../services/settings_service.dart';

enum MediaTab { video, audio, montage }

/// Analyse d'un lien et choix du format. Survit aux changements de page.
final class HomeController extends ChangeNotifier {
  HomeController(this._engine, this._queue, this._settings);
  final EngineService _engine;
  final QueueService _queue;
  final SettingsService _settings;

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

  Future<void> analyze({String? link, bool playlist = false}) async {
    if (link != null) url.text = link;
    final text = url.text.trim();
    final target = firstUrlIn(text) ?? text;
    if (target.isEmpty) return focus.requestFocus();
    final run = ++_run;
    edit(() {
      loading = true;
      error = errorCode = null;
      info = null;
    });
    try {
      final found = await _engine.fetchInfo(target, playlist: playlist);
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

  /// Abandonne l'analyse en cours ou le résultat affiché.
  void reset({bool clearUrl = true}) => edit(() {
        _run++;
        loading = false;
        error = errorCode = null;
        info = null;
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
    );
  }

  Job download() {
    final i = info!;
    final job = _queue.enqueue(spec,
        title: i.title, author: i.author, thumbnail: i.thumbnail, durationSec: i.durationSec, site: i.site, entryCount: i.isPlaylist && wholePlaylist ? i.entryCount : 1);
    reset();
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
