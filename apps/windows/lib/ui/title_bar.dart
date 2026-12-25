import 'package:flutter/gestures.dart';

import '../services/shell.dart';
import '../services/system.dart';
import 'kit/controls.dart';
import 'kit/menu.dart';
import 'kit/theme.dart';

const titleBarHeight = 44.0;

/// Barre de titre dessinée : déplacement, double-clic, menu et boutons de fenêtre.
class TitleBar extends StatelessWidget {
  const TitleBar({super.key, required this.shell, this.leading, this.actions = const [], this.dark = false});
  final AppShell shell;
  final Widget? leading;
  final List<Widget> actions;
  final bool dark;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: titleBarHeight,
        child: Row(children: [
          Expanded(child: WindowDragArea(shell: shell, child: Align(alignment: Alignment.centerLeft, child: leading ?? const SizedBox.expand()))),
          ...actions,
          const SizedBox(width: 4),
          // macOS garde ses propres boutons, à gauche.
          if (!Sys.mac) WindowButtons(shell: shell, dark: dark),
          const SizedBox(width: 7),
        ]),
      );
}

class WindowDragArea extends StatelessWidget {
  const WindowDragArea({super.key, required this.shell, required this.child});
  final AppShell shell;
  final Widget child;

  List<MenuEntry> _menu() => [
        MenuAction('Restaurer', LucideIcons.copy, shell.maximized.value ? shell.toggleMaximize : null),
        MenuAction('Agrandir', LucideIcons.square, shell.maximized.value ? null : shell.toggleMaximize),
        MenuAction('Réduire', LucideIcons.minus, shell.minimize),
        const MenuSeparator(),
        MenuAction('Fermer', LucideIcons.x, () => shell.onCloseRequested?.call(), shortcut: 'Alt + F4', danger: true),
      ];

  @override
  Widget build(BuildContext context) => RawGestureDetector(
        behavior: HitTestBehavior.opaque,
        gestures: {
          PanGestureRecognizer: GestureRecognizerFactoryWithHandlers<PanGestureRecognizer>(PanGestureRecognizer.new, (r) => r.onStart = (_) => shell.drag()),
          DoubleTapGestureRecognizer: GestureRecognizerFactoryWithHandlers<DoubleTapGestureRecognizer>(DoubleTapGestureRecognizer.new, (r) => r.onDoubleTap = shell.toggleMaximize),
          TapGestureRecognizer: GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(TapGestureRecognizer.new, (r) => r.onSecondaryTapUp = (d) => showFluxMenu(context, d.globalPosition, _menu())),
        },
        child: child,
      );
}

/// Bandes invisibles du bord haut : la barre dessinée recouvre la zone de redimensionnement de Windows.
class TopResizeEdge extends StatelessWidget {
  const TopResizeEdge({super.key, required this.shell});
  final AppShell shell;
  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: shell.maximized,
        builder: (_, max, _) => max
            ? const SizedBox.shrink()
            : MouseRegion(
                cursor: SystemMouseCursors.resizeUpDown,
                child: GestureDetector(behavior: HitTestBehavior.opaque, onPanDown: (_) => shell.resizeTop(), child: const SizedBox(height: 5, width: double.infinity)),
              ),
      );
}

class WindowButtons extends StatelessWidget {
  const WindowButtons({super.key, required this.shell, this.dark = false});
  final AppShell shell;
  final bool dark;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([shell.maximized, shell.focused]),
        builder: (context, _) => Row(mainAxisSize: MainAxisSize.min, children: [
          _WindowButton(glyph: _Glyph.minimize, tooltip: 'Réduire', onPressed: shell.minimize, dark: dark, faded: !shell.focused.value),
          _WindowButton(glyph: shell.maximized.value ? _Glyph.restore : _Glyph.maximize, tooltip: shell.maximized.value ? 'Restaurer' : 'Agrandir', onPressed: shell.toggleMaximize, dark: dark, faded: !shell.focused.value),
          _WindowButton(glyph: _Glyph.close, tooltip: 'Fermer', onPressed: () => shell.onCloseRequested?.call(), dark: dark, faded: !shell.focused.value),
        ]),
      );
}

enum _Glyph { minimize, maximize, restore, close }

class _WindowButton extends StatelessWidget {
  const _WindowButton({required this.glyph, required this.tooltip, required this.onPressed, required this.dark, required this.faded});
  final _Glyph glyph;
  final String tooltip;
  final VoidCallback onPressed;
  final bool dark, faded;

  @override
  Widget build(BuildContext context) {
    final c = context.c, base = dark ? Colors.white : c.ink, close = glyph == _Glyph.close;
    const radius = BorderRadius.all(Radius.circular(10));
    return ExcludeFocus(
      child: Pressable(
        onPressed: onPressed,
        tooltip: tooltip,
        radius: radius,
        builder: (context, s) => SizedBox(
          width: 42,
          height: titleBarHeight,
          child: Center(
            child: AnimatedContainer(
              duration: context.motion(Motion.fast),
              width: 38,
              height: 30,
              decoration: BoxDecoration(
                borderRadius: radius,
                color: !s.hover ? base.withValues(alpha: 0) : close ? (s.down ? const Color(0xFF9E1B12) : const Color(0xFFC42B1C)) : base.withValues(alpha: s.down ? 0.16 : 0.09),
              ),
              child: TweenAnimationBuilder<Color?>(
                duration: context.motion(Motion.fast),
                tween: ColorTween(end: s.hover ? (close ? Colors.white : base) : base.withValues(alpha: faded ? 0.38 : 0.72)),
                builder: (_, color, _) => CustomPaint(painter: _GlyphPainter(glyph, color ?? base)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.glyph, this.color);
  final _Glyph glyph;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final o = Offset((size.width / 2).roundToDouble(), (size.height / 2).roundToDouble());
    final p = Paint()
      ..color = color
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    switch (glyph) {
      case _Glyph.minimize:
        canvas.drawLine(o + const Offset(-5, 0), o + const Offset(5, 0), p);
      case _Glyph.maximize:
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: o, width: 10, height: 10), const Radius.circular(2.4)), p);
      case _Glyph.restore:
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(o.dx - 5.5, o.dy - 2.5, 8, 8), const Radius.circular(2.2)), p);
        canvas.drawPath(
          Path()
            ..moveTo(o.dx - 2.5, o.dy - 5.5)
            ..lineTo(o.dx + 3.2, o.dy - 5.5)
            ..arcToPoint(o + const Offset(5.5, -3.2), radius: const Radius.circular(2.3))
            ..lineTo(o.dx + 5.5, o.dy + 2.5),
          p,
        );
      case _Glyph.close:
        canvas
          ..drawLine(o + const Offset(-4.6, -4.6), o + const Offset(4.6, 4.6), p)
          ..drawLine(o + const Offset(4.6, -4.6), o + const Offset(-4.6, 4.6), p);
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter old) => old.color != color || old.glyph != glyph;
}
