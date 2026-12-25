import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flux_core/flux_core.dart';
import 'package:path/path.dart' as p;

import '../services/appimage.dart';
import '../services/engine_service.dart';
import '../services/json_files.dart';
import '../services/legacy_cleanup.dart';
import '../services/library_service.dart';
import '../services/ollama_client.dart';
import '../services/page_service.dart';
import '../services/paths.dart';
import '../services/queue_service.dart';
import '../services/settings_service.dart';
import '../services/shell.dart';
import '../services/subscription_service.dart';
import '../services/system.dart';
import '../services/tag_service.dart';
import '../services/update_service.dart';
import '../services/whisper_service.dart';
import 'convert_controller.dart';
import 'home_controller.dart';
import 'player_controller.dart';
import 'toasts.dart';

const appVersion = '2.0.1';
const siteUrl = 'https://flux.kayzen-lyon.com';
const makerUrl = 'https://www.kayzen-lyon.com';

/// Fiche Google de KAYZEN, ouverte sur la rédaction d'un avis.
const reviewUrl = 'https://search.google.com/local/writereview?placeid=ChIJdbbhUlCV9EcR2b2AGbUul74';
const repoUrl = 'https://github.com/kayzen-lyon/kayzenflux';
const contactUrl = 'mailto:contact@kayzen-lyon.fr?subject=KAYZEN%20Flux';

enum AppPage {
  home('Accueil'),
  downloads('Téléchargements'),
  library('Bibliothèque'),
  convert('Convertir'),
  subscriptions('Abonnements'),
  settings('Paramètres'),
  about('À propos');

  const AppPage(this.label);
  final String label;
}

/// Assemble les services et relie l'application au système.
final class FluxApp {
  FluxApp(this.shell, this.paths) {
    log = FluxLog(paths.log);
    files = JsonFiles(paths.dataDir);
    settings = SettingsService(files, paths.defaultDownloadDir);
    engine = EngineService(paths, log: log.call);
    library = LibraryService(files);
    playback = PlaybackService(files);
    whisper = WhisperService(dataDir: paths.dataDir, ffmpeg: paths.ffmpeg, shippedEngine: paths.whisper);
    queue = QueueService(files: files, engine: engine, settings: settings, library: library, whisper: whisper, ollama: ollama, log: log);
    subscriptions = SubscriptionService(files, engine, settings, onNew: _enqueueNew);
    updates = UpdateService(paths);
    tags = TagService(engine, p.join(paths.dataDir, 'work'));
    player = PlayerController(playback, settings, shell, onError: toasts.error);
    home = HomeController(engine, queue, settings, PageService(engine));
    convert = ConvertController(engine, queue);
  }

  final AppShell shell;
  final AppPaths paths;
  late final FluxLog log;
  late final JsonFiles files;
  late final SettingsService settings;
  late final EngineService engine;
  late final LibraryService library;
  late final PlaybackService playback;
  late final WhisperService whisper;
  final OllamaClient ollama = OllamaClient();
  late final QueueService queue;
  late final SubscriptionService subscriptions;
  late final UpdateService updates;
  late final TagService tags;
  late final PlayerController player;
  late final HomeController home;
  late final ConvertController convert;
  final Toasts toasts = Toasts();
  final ValueNotifier<AppPage> page = ValueNotifier(AppPage.home);

  /// Affiche la question de fermeture ; branché par l'interface.
  Future<CloseAction?> Function()? askClose;
  /// Ouvre l'aperçu d'un import d'abonnements ; branché par la page.
  final ValueNotifier<String?> pendingImport = ValueNotifier(null);

  /// Fichiers de données mis de côté au démarrage, à signaler jusqu'à ce que l'utilisateur ferme le message.
  final ValueNotifier<List<String>> damagedFiles = ValueNotifier(const []);

  final _done = <Job>[];
  Timer? _notify;
  Timer? _progress;
  Timer? _placement;
  String _taskbar = '';
  String _trayKey = '';
  String? _lastClip;
  bool _quitting = false;
  bool _started = false;

  Future<void> load() async {
    await files.backupV1();
    await settings.load();
    await Future.wait([library.load(), playback.load(), subscriptions.load(), whisper.load()]);
    await queue.load();
  }

  /// Après le premier affichage : rien ici ne retarde l'ouverture de la fenêtre.
  Future<void> start(List<String> args) async {
    shell
      ..onCloseRequested = (() => unawaited(requestClose()))
      ..onQuitRequested = (() => unawaited(quit()))
      ..onMenu = ((name) => go(AppPage.values.byName(name)))
      ..onArguments = _arguments
      ..onMoved = _moved
      ..onNotificationClick = (() => page.value = AppPage.downloads)
      ..onClipboard = (() => unawaited(_clipboard()));
    shell.maximized.addListener(() => unawaited(_savePlacement()));
    queue.finished.listen(_finished);
    queue.jobs.addListener(_jobsChanged);
    settings.state.addListener(_settingsChanged);
    _settingsChanged();
    _jobsChanged();
    _arguments([...args, ...shell.early]);
    if (files.damaged.value.isNotEmpty) damagedFiles.value = files.damaged.value;
    await startEngine();
  }

  /// Prépare le moteur puis lance la file et les abonnements. Rappelée par « Réessayer ».
  Future<void> startEngine() async {
    await engine.prepare();
    log('Démarrage $appVersion, moteur ${engine.status.value.state.name}');
    if (engine.status.value.state != EngineState.ready || _started) return;
    _started = true;
    queue.start();
    subscriptions.start();
    unawaited(registerAppImage(appVersion).catchError(log.call));
    unawaited(cleanUpElectron(paths.dataDir).catchError(log.call));
  }

  void go(AppPage p) {
    player.expanded.value = false;
    page.value = p;
  }

  // ---------- Liens reçus ----------

  void openLink(String url) {
    go(AppPage.home);
    unawaited(home.analyze(link: url));
  }

  void _arguments(List<String> args) {
    final link = args.map(parseDeepLink).nonNulls.firstOrNull;
    if (link != null) openLink(link);
  }

  Future<String?> clipboardUrl() async => firstUrlIn((await Clipboard.getData(Clipboard.kTextPlain))?.text ?? '');

  Future<void> pasteAndAnalyze() async {
    final url = await clipboardUrl();
    if (url == null) {
      go(AppPage.home);
      home.focus.requestFocus();
      toasts.show('Aucun lien dans le presse-papiers.');
    } else {
      openLink(url);
    }
  }

  Future<void> copy(String text, String message) async {
    _lastClip = firstUrlIn(text);
    await Clipboard.setData(ClipboardData(text: text));
    toasts.success(message);
  }

  Future<void> _clipboard() async {
    if (!settings.value.watchClipboard) return;
    final url = await clipboardUrl();
    if (url == null || url == _lastClip || url == home.url.text) return;
    _lastClip = url;
    if (validateUrl(url, allowLocal: paths.allowLocal) case UrlOk(:final host)) {
      toasts.show('Lien copié ($host).', action: 'Analyser', onAction: () => openLink(url));
    }
  }

  /// Fichiers déposés n'importe où dans la fenêtre.
  void dropFiles(List<String> paths) {
    final lists = paths.where((f) => RegExp(r'\.(csv|json|opml|xml)$', caseSensitive: false).hasMatch(f));
    if (lists.isNotEmpty && lists.length == paths.length) {
      go(AppPage.subscriptions);
      pendingImport.value = lists.first;
      return;
    }
    go(AppPage.convert);
    unawaited(convert.add(paths));
  }

  // ---------- Abonnements ----------

  void _enqueueNew(Subscription sub, FeedEntry entry) {
    final s = settings.value;
    try {
      queue.enqueue(
        DownloadSpec(
          url: entry.url,
          preset: sub.preset,
          container: s.container,
          codec: s.codec,
          sponsorMode: s.sponsorMode,
          sponsorCategories: s.sponsorCategories,
          embedMetadata: s.embedMetadata,
          subtitles: s.subtitles,
          subLangs: s.subLangs,
          autoSubs: s.autoSubs,
          subsAsFile: s.subsAsFile,
          normalizeAudio: s.normalizeAudio && sub.preset.isAudio,
          transcript: s.transcript,
        ),
        title: entry.title,
        author: sub.title,
        thumbnail: entry.thumbnail,
        subscriptionId: sub.id,
      );
    } on FluxException catch (e) {
      log(e.code);
    }
  }

  void downloadNews(FeedItem item) {
    final sub = subscriptions.items.value.where((s) => s.id == item.subscriptionId).firstOrNull;
    if (sub == null) return;
    _enqueueNew(sub, item.entry);
    unawaited(subscriptions.markFeed(item, queued: true));
    toasts.success('Ajouté à la file de téléchargement.', action: 'Voir', onAction: () => go(AppPage.downloads));
  }

  // ---------- Actions sur les fichiers ----------

  Future<void> guard(Future<void> Function() action) async {
    try {
      await action();
    } on FluxException catch (e) {
      toasts.error(e.message);
    } catch (e) {
      log(e);
      toasts.error('Une erreur inattendue est survenue.');
    }
  }

  Future<void> reveal(String path) => guard(() async {
        if (await File(path).exists()) {
          await shell.reveal(path);
        } else {
          throw const FluxException('missing_file', 'Fichier introuvable : il a été déplacé ou supprimé.');
        }
      });

  Future<void> openFile(String path) => guard(() async {
        if (!await File(path).exists()) throw const FluxException('missing_file', 'Fichier introuvable : il a été déplacé ou supprimé.');
        if (!await shell.open(path)) throw const FluxException('open', 'Aucun programme n’est associé à ce type de fichier.');
      });

  Future<void> openDownloads() => guard(() async {
        await Directory(settings.value.downloadDir).create(recursive: true);
        await shell.open(settings.value.downloadDir);
      });

  void play(LibraryItem item, {List<LibraryItem>? list}) => unawaited(guard(() => player.play(item, list: list)));

  Future<void> removeItems(List<LibraryItem> items) async {
    await library.remove(items.map((i) => i.id));
    toasts.show(items.length == 1 ? 'Retiré de la bibliothèque. Le fichier reste sur le disque.' : '${items.length} éléments retirés. Les fichiers restent sur le disque.',
        action: 'Annuler', onAction: () => unawaited(library.restore(items)));
  }

  Future<void> deleteFiles(List<LibraryItem> items) => guard(() async {
        for (final i in items) {
          await player.release(i.filePath);
          await library.deleteFile(i);
          await playback.forget(i.id);
        }
        toasts.success(items.length == 1 ? 'Fichier supprimé.' : '${items.length} fichiers supprimés.');
      });

  /// Rapport technique sans adresse ni chemin.
  String report() {
    final e = engine.status.value;
    final errors = [for (final j in queue.jobs.value) if (j.phase == JobPhase.error) '- ${j.kind.name} · ${j.formatLabel} · ${(j.errorCode ?? EngineErrorCode.unknown).name}'];
    return [
      'KAYZEN Flux $appVersion',
      'Système : ${Sys.name} · ${redact(Platform.operatingSystemVersion)}',
      'yt-dlp : ${e.ytdlp ?? 'absent'} · ffmpeg : ${e.ffmpeg ?? 'absent'} · moteur : ${e.state.name}',
      'Transcription : ${whisper.status.value.ready ? 'installée' : 'non installée'}',
      errors.isEmpty ? 'Aucune erreur dans la file.' : 'Erreurs récentes :',
      ...errors.take(10),
    ].join('\n');
  }

  // ---------- Système ----------

  void _settingsChanged() {
    final s = settings.value;
    unawaited(shell.watchClipboard(s.watchClipboard));
    updates.setConsent(s.autoUpdate);
    if (!s.taskbarProgress) _setTaskbar('none', null);
  }

  void _finished(Job job) {
    final ok = job.phase == JobPhase.done;
    if (ok || job.phase == JobPhase.error) {
      if (shell.focused.value && !shell.hidden) {
        if (page.value != AppPage.downloads) {
          ok
              ? toasts.success('Terminé : ${job.title}', action: 'Voir', onAction: () => go(AppPage.downloads))
              : toasts.show('Échec : ${job.title}', kind: ToastKind.error, action: 'Voir', onAction: () => go(AppPage.downloads));
        }
      } else if (ok ? settings.value.notifyDone : settings.value.notifyError) {
        _done.add(job);
        _notify ??= Timer(const Duration(seconds: 3), _sendNotification);
      }
    }
  }

  /// Une seule notification pour plusieurs fins rapprochées.
  void _sendNotification() {
    _notify = null;
    final jobs = [..._done];
    _done.clear();
    final failed = jobs.where((j) => j.phase == JobPhase.error).length, ok = jobs.length - failed;
    if (jobs.length == 1) {
      unawaited(shell.notify(failed == 0 ? 'Terminé' : 'Échec', jobs.single.title));
    } else {
      unawaited(shell.notify('KAYZEN Flux', [if (ok > 0) '$ok ${ok == 1 ? 'tâche terminée' : 'tâches terminées'}', if (failed > 0) '$failed en échec'].join(', ')));
    }
  }

  void _setTaskbar(String state, double? value) {
    final key = '$state${value == null ? '' : (value * 200).round()}';
    if (key == _taskbar) return;
    _taskbar = key;
    unawaited(shell.progress(state, value));
  }

  void _jobsChanged() {
    _progress ??= Timer(const Duration(milliseconds: 400), () {
      _progress = null;
      final active = [for (final j in queue.jobs.value) if (j.phase.isActive) j];
      if (settings.value.taskbarProgress) {
        if (active.isEmpty) {
          _setTaskbar('none', null);
        } else {
          final known = [for (final j in active) ?j.percent];
          _setTaskbar('normal', known.isEmpty ? null : known.reduce((a, b) => a + b) / known.length / 100);
        }
      }
      _updateTray(active.length);
    });
  }

  void _updateTray(int active) {
    final jobs = queue.jobs.value;
    final pausable = jobs.any((j) => j.canPause), paused = jobs.any((j) => j.phase == JobPhase.paused);
    final key = '$active|$pausable|$paused';
    if (key == _trayKey) return;
    _trayKey = key;
    var id = 1;
    TrayEntry item(String label, void Function() tap, {bool enabled = true}) => (id: id++, label: label, enabled: enabled, onTap: tap);
    void open(AppPage p) {
      go(p);
      unawaited(shell.show());
    }

    const line = (id: 0, label: '', enabled: false, onTap: null);
    unawaited(shell.setTray(
      active == 0 ? 'KAYZEN Flux' : 'KAYZEN Flux · $active ${active == 1 ? 'tâche en cours' : 'tâches en cours'}',
      [
        item('Ouvrir KAYZEN Flux', () => unawaited(shell.show())),
        line,
        item('Coller un lien et l’analyser', () => unawaited(shell.show().then((_) => pasteAndAnalyze()))),
        item('Voir les téléchargements', () => open(AppPage.downloads)),
        item('Ouvrir le dossier des téléchargements', () => unawaited(openDownloads())),
        line,
        item('Tout mettre en pause', queue.pauseAll, enabled: pausable),
        item('Tout reprendre', queue.resumeAll, enabled: paused),
        line,
        item('Paramètres', () => open(AppPage.settings)),
        item('Quitter', () => unawaited(quit())),
      ],
    ));
  }

  /// macOS et Linux signalent chaque étape d'un déplacement : on attend la fin.
  void _moved() {
    _placement?.cancel();
    _placement = Timer(const Duration(milliseconds: 500), () => unawaited(_savePlacement()));
  }

  Future<void> _savePlacement() async {
    if (player.fullscreen.value || _quitting) return;
    final w = await shell.placement();
    if (w != null) await settings.patch({'window': w});
  }

  Future<void> requestClose() async {
    var action = settings.value.closeAction;
    if (action == CloseAction.ask) {
      if (!queue.hasActive) return quit();
      await shell.show();
      final answer = await askClose?.call();
      if (answer == null) return;
      action = answer;
    }
    if (action == CloseAction.background) {
      await player.pause();
      await player.setFullscreen(false);
      await shell.background();
    } else {
      await quit();
    }
  }

  Future<void> quit() async {
    if (_quitting) return;
    await player.setFullscreen(false);
    await _savePlacement();
    _quitting = true;
    try {
      await shell.hide();
      await player.dispose();
      subscriptions.dispose();
      await queue.shutdown();
      await files.flush();
      if (settings.value.autoUpdate == true) await updates.install(restart: false);
    } catch (e) {
      log(e);
    } finally {
      await shell.quit();
    }
  }

  Future<void> installUpdate() => guard(() async {
        // Contrôlé avant d'arrêter la file : un installeur absent ne doit rien interrompre.
        if (!await updates.verify()) throw const FluxException('update', 'La mise à jour n’est plus prête. Relancez la vérification dans les paramètres.');
        await player.stop();
        await _savePlacement();
        await queue.shutdown();
        try {
          if (!await updates.install(restart: true)) throw const FluxException('update', 'La mise à jour n’a pas pu démarrer.');
        } catch (_) {
          await queue.reopen();
          rethrow;
        }
        _quitting = true;
        await shell.quit();
      });
}

// ---------- Accès depuis l'interface ----------

final appProvider = Provider<FluxApp>((_) => throw UnimplementedError());

/// Suit une valeur d'un service.
Provider<T> _follow<T>(ValueListenable<T> Function(FluxApp) pick) => Provider((ref) {
      final source = pick(ref.watch(appProvider));
      source.addListener(ref.invalidateSelf);
      ref.onDispose(() => source.removeListener(ref.invalidateSelf));
      return source.value;
    });

final pageProvider = _follow((a) => a.page);
final settingsProvider = _follow((a) => a.settings.state);
final jobsProvider = _follow((a) => a.queue.jobs);
final libraryProvider = _follow((a) => a.library.items);
final marksProvider = _follow((a) => a.playback.marks);
final engineProvider = _follow((a) => a.engine.status);
final whisperProvider = _follow((a) => a.whisper.status);
final subscriptionsProvider = _follow((a) => a.subscriptions.items);
final feedProvider = _follow((a) => a.subscriptions.feed);
final checkingProvider = _follow((a) => a.subscriptions.checking);
final updateProvider = _follow((a) => a.updates.state);
final playingItemProvider = _follow((a) => a.player.current);
final damagedProvider = _follow((a) => a.damagedFiles);
final toastsProvider = _follow((a) => a.toasts.items);
