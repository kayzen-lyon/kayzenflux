import 'dart:async';

import 'package:flutter/foundation.dart';

enum ToastKind { info, success, error }

final class Toast {
  Toast(this.text, this.kind, {this.actionLabel, this.onAction});
  final int id = _next++;
  static int _next = 0;
  final String text;
  final ToastKind kind;
  final String? actionLabel;
  final VoidCallback? onAction;
}

/// Messages discrets empilés en bas à droite.
final class Toasts {
  final ValueNotifier<List<Toast>> items = ValueNotifier(const []);
  final _timers = <int, Timer>{};

  void show(String text, {ToastKind kind = ToastKind.info, String? action, VoidCallback? onAction}) {
    // Le même message répété remplace le précédent au lieu de s'empiler.
    for (final t in items.value.where((t) => t.text == text).toList()) {
      close(t.id);
    }
    final toast = Toast(text, kind, actionLabel: action, onAction: onAction);
    final next = [...items.value, toast];
    for (final old in next.take(next.length > 4 ? next.length - 4 : 0)) {
      _timers.remove(old.id)?.cancel();
    }
    items.value = List.unmodifiable(next.skip(next.length > 4 ? next.length - 4 : 0));
    resume(toast.id);
  }

  void success(String text, {String? action, VoidCallback? onAction}) => show(text, kind: ToastKind.success, action: action, onAction: onAction);
  void error(Object error) => show('$error', kind: ToastKind.error);

  /// Le survol suspend la fermeture.
  void hold(int id) => _timers.remove(id)?.cancel();

  void resume(int id) {
    final t = items.value.where((t) => t.id == id).firstOrNull;
    if (t == null) return;
    _timers[id]?.cancel();
    _timers[id] = Timer(Duration(seconds: t.kind == ToastKind.error || t.actionLabel != null ? 8 : 4), () => close(id));
  }

  void close(int id) {
    _timers.remove(id)?.cancel();
    items.value = [for (final t in items.value) if (t.id != id) t];
  }
}
