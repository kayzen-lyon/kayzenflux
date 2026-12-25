import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

typedef TrayEntry = ({int id, String label, bool enabled, void Function()? onTap});

/// Fenêtre Windows, icône près de l'horloge, barre des tâches et liens reçus.
final class WindowsShell {
  static const _channel = MethodChannel('flux/shell');

  final ValueNotifier<bool> maximized = ValueNotifier(false);
  final ValueNotifier<bool> focused = ValueNotifier(true);
  bool animations = true;
  bool hidden = false;
  String downloads = '';

  void Function()? onCloseRequested;
  void Function()? onMoved;
  void Function()? onClipboard;
  void Function()? onNotificationClick;
  void Function(List<String> args)? onArguments;
  List<TrayEntry> _tray = const [];

  Future<void> start() async {
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'maximized':
          maximized.value = call.arguments as bool;
        case 'focused':
          focused.value = call.arguments as bool;
        case 'moved':
          onMoved?.call();
        case 'closeRequested':
          onCloseRequested?.call();
        case 'clipboard':
          onClipboard?.call();
        case 'notificationClick':
          hidden = false;
          onNotificationClick?.call();
        case 'trayClick':
          await show();
        case 'trayItem':
          _tray.where((t) => t.id == call.arguments).firstOrNull?.onTap?.call();
        case 'arguments':
          hidden = false;
          onArguments?.call([for (final a in (call.arguments as String).split('\n')) if (a.isNotEmpty) a]);
      }
    });
    final info = await _channel.invokeMapMethod<String, Object?>('info') ?? const {};
    animations = info['animations'] as bool? ?? true;
    downloads = info['downloads'] as String? ?? '';
  }

  Future<void> _do(String method, [Object? args]) => _channel.invokeMethod<void>(method, args);

  Future<void> minimize() => _do('minimize');
  Future<void> toggleMaximize() => _do('toggleMaximize');
  Future<void> drag() => _do('drag');
  Future<void> resizeTop() => _do('resizeTop');
  Future<void> setFullscreen(bool on) => _do('fullscreen', on);
  Future<void> quit() => _do('quit');

  Future<void> hide() {
    hidden = true;
    return _do('hide');
  }

  Future<void> show() {
    hidden = false;
    return _do('show');
  }

  Future<List<double>?> placement() async => (await _channel.invokeListMethod<int>('getPlacement'))?.map((v) => v.toDouble()).toList();
  Future<void> setPlacement(List<double>? p) => _do('setPlacement', p?.length == 5 ? [for (final v in p!) v.round()] : null);

  Future<void> setTray(String tooltip, List<TrayEntry> entries) {
    _tray = entries;
    return _do('setTray', {
      'tooltip': tooltip,
      'items': [for (final e in entries) {'id': e.id, 'label': e.label, 'enabled': e.enabled}],
    });
  }

  Future<void> notify(String title, String body) => _do('notify', {'title': title, 'body': body});

  /// `state` : none, normal, paused ou error. `value` entre 0 et 1, ou null si inconnue.
  Future<void> progress(String state, [double? value]) => _do('progress', {'state': state, 'value': value == null ? -1 : (value * 1000).round()});

  Future<void> watchClipboard(bool on) => _do('watchClipboard', on);

  /// Ouvre un fichier, un dossier ou une adresse avec le programme choisi dans Windows.
  Future<bool> open(String target) async => await _channel.invokeMethod<bool>('open', target) ?? false;
}
