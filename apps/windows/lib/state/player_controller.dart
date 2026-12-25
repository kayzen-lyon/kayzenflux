import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flux_core/flux_core.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../services/library_service.dart';
import '../services/settings_service.dart';
import '../services/shell.dart';
import '../services/system.dart';

/// Lecteur local avec file d'écoute, reprise et choix des pistes.
final class PlayerController {
  PlayerController(this._playback, this._settings, this._shell, {required this.onError});
  final PlaybackService _playback;
  final SettingsService _settings;
  final AppShell _shell;
  final void Function(String message) onError;

  Player? _player;
  VideoController? video;
  final _subs = <StreamSubscription<Object?>>[];
  Timer? _saver;

  final ValueNotifier<List<LibraryItem>> queue = ValueNotifier(const []);
  final ValueNotifier<LibraryItem?> current = ValueNotifier(null);
  final ValueNotifier<bool> playing = ValueNotifier(false);
  final ValueNotifier<Duration> position = ValueNotifier(Duration.zero);
  final ValueNotifier<Duration> duration = ValueNotifier(Duration.zero);
  final ValueNotifier<double> volume = ValueNotifier(1);
  final ValueNotifier<bool> muted = ValueNotifier(false);
  final ValueNotifier<double> rate = ValueNotifier(1);
  final ValueNotifier<Tracks> tracks = ValueNotifier(const Tracks());
  final ValueNotifier<Track> track = ValueNotifier(const Track());

  /// Vidéo en grand dans la fenêtre, puis en plein écran.
  final ValueNotifier<bool> expanded = ValueNotifier(false);
  final ValueNotifier<bool> fullscreen = ValueNotifier(false);
  bool _switching = false;

  static bool get _silent => Platform.environment['KAYZEN_SILENT'] == '1';

  Player _open() {
    if (_player != null) return _player!;
    // Sous Linux, la bibliothèque de lecture est livrée à côté du programme.
    final own = File(p.join(p.dirname(Platform.resolvedExecutable), 'lib', 'libmpv.so.1'));
    MediaKit.ensureInitialized(libmpv: Sys.linux && own.existsSync() ? own.path : null);
    final p = _player = Player(configuration: const PlayerConfiguration(title: 'KAYZEN Flux', logLevel: MPVLogLevel.error));
    video = VideoController(p);
    volume.value = _settings.value.volume;
    rate.value = _settings.value.playbackRate;
    _subs.addAll([
      p.stream.playing.listen((v) {
        playing.value = v;
        if (!v) _save();
      }),
      p.stream.position.listen((v) => _switching ? null : position.value = v),
      p.stream.duration.listen((v) => duration.value = v),
      p.stream.tracks.listen((v) => tracks.value = v),
      p.stream.track.listen((v) => track.value = v),
      p.stream.completed.listen((done) {
        if (!done || _switching) return;
        _save();
        if (hasNext) unawaited(next());
      }),
      p.stream.error.listen((_) => onError('Ce fichier ne peut pas être lu entièrement.')),
    ]);
    _saver = Timer.periodic(const Duration(seconds: 10), (_) {
      if (playing.value) _save();
    });
    return p;
  }

  void _save() {
    final item = current.value;
    if (item == null || _switching) return;
    unawaited(_playback.save(item.id, position.value.inMilliseconds / 1000, duration.value.inMilliseconds / 1000));
  }

  int get _index => queue.value.indexWhere((i) => i.id == current.value?.id);
  bool get hasNext => _index >= 0 && _index < queue.value.length - 1;
  bool get hasPrevious => _index > 0;

  /// Lit un élément ; `list` remplace la file d'écoute.
  Future<void> play(LibraryItem item, {List<LibraryItem>? list}) async {
    if (!await File(item.filePath).exists()) throw const FluxException('missing_file', 'Fichier introuvable : il a été déplacé ou supprimé.');
    _save();
    final p = _open();
    _switching = true;
    queue.value = List.unmodifiable(list ?? (queue.value.any((i) => i.id == item.id) ? queue.value : [item]));
    current.value = item;
    position.value = Duration.zero;
    duration.value = Duration(milliseconds: ((item.durationSec ?? 0) * 1000).round());
    if (item.isAudio) {
      await setFullscreen(false);
      expanded.value = false;
    } else {
      expanded.value = true;
    }
    try {
      if (_silent && p.platform is NativePlayer) await (p.platform! as NativePlayer).setProperty('ao', 'null');
      final at = Duration(milliseconds: (_playback.resumeAt(item.id) * 1000).round());
      await p.open(Media(Uri.file(item.filePath, windows: Sys.windows).toString(), start: at > Duration.zero ? at : null));
      await p.setVolume(muted.value ? 0 : _loudness(volume.value));
      await p.setRate(rate.value);
    } finally {
      _switching = false;
    }
  }

  /// Courbe douce : le réglage paraît régulier à l'oreille.
  static double _loudness(double v) => 100 * pow(v, 0.6).toDouble();

  Future<void> toggle() async {
    final item = current.value;
    if (item == null) return;
    if (_player!.state.completed) await _player!.seek(Duration.zero);
    await _player!.playOrPause();
  }

  Future<void> pause() async => _player?.pause();

  Future<void> seek(Duration to) async {
    final max = duration.value, at = to < Duration.zero ? Duration.zero : (max > Duration.zero && to > max ? max : to);
    position.value = at;
    await _player?.seek(at);
  }

  Future<void> skip(int seconds) => seek(position.value + Duration(seconds: seconds));

  Future<void> setVolume(double v) async {
    volume.value = v.clamp(0, 1).toDouble();
    muted.value = false;
    await _player?.setVolume(_loudness(volume.value));
    unawaited(_settings.patch({'volume': volume.value}));
  }

  Future<void> toggleMute() async {
    muted.value = !muted.value;
    await _player?.setVolume(muted.value ? 0 : _loudness(volume.value));
  }

  Future<void> setRate(double v) async {
    rate.value = v;
    await _player?.setRate(v);
    unawaited(_settings.patch({'playbackRate': v}));
  }

  Future<void> setSubtitle(SubtitleTrack t) async => _player?.setSubtitleTrack(t);
  Future<void> setAudio(AudioTrack t) async => _player?.setAudioTrack(t);

  Future<void> next() async {
    if (hasNext) await _go(queue.value[_index + 1]);
  }

  Future<void> previous() async {
    if (position.value.inSeconds > 5 || !hasPrevious) return seek(Duration.zero);
    await _go(queue.value[_index - 1]);
  }

  Future<void> _go(LibraryItem item) async {
    try {
      await play(item);
    } on FluxException catch (e) {
      onError(e.message);
    }
  }

  void enqueue(Iterable<LibraryItem> items, {bool next = false}) {
    final known = {for (final i in items) i.id}..remove(current.value?.id);
    final fresh = [for (final i in items) if (known.contains(i.id)) i];
    final rest = [for (final i in queue.value) if (!known.contains(i.id)) i];
    final at = next && current.value != null ? rest.indexWhere((i) => i.id == current.value!.id) + 1 : rest.length;
    queue.value = List.unmodifiable([...rest.take(at), ...fresh, ...rest.skip(at)]);
  }

  void reorder(int from, int to) {
    final list = [...queue.value];
    final item = list.removeAt(from);
    list.insert(to.clamp(0, list.length), item);
    queue.value = List.unmodifiable(list);
  }

  Future<void> removeFromQueue(String id) async {
    if (current.value?.id == id) {
      if (hasNext) {
        await next();
      } else {
        await stop();
      }
    }
    queue.value = List.unmodifiable([for (final i in queue.value) if (i.id != id) i]);
  }

  Future<void> setFullscreen(bool on) async {
    if (on == fullscreen.value) return;
    await _shell.setFullscreen(on);
    fullscreen.value = on;
  }

  Future<void> stop() async {
    _save();
    await setFullscreen(false);
    _switching = true;
    current.value = null;
    queue.value = const [];
    expanded.value = false;
    await _player?.stop();
    playing.value = false;
    _switching = false;
  }

  /// Libère le fichier avant de le modifier ou de le supprimer.
  Future<void> release(String path) async {
    if (current.value?.filePath.toLowerCase() == path.toLowerCase()) await stop();
  }

  Future<void> dispose() async {
    _save();
    _saver?.cancel();
    for (final s in _subs) {
      await s.cancel();
    }
    await _player?.dispose();
  }
}
