import 'package:flutter/services.dart';

import 'controls.dart';
import 'theme.dart';

sealed class MenuEntry {
  const MenuEntry();
}

final class MenuAction extends MenuEntry {
  const MenuAction(this.label, this.icon, this.onTap, {this.shortcut, this.danger = false, this.checked = false, this.hint});
  final String label;
  final IconData? icon;

  /// null : ligne grisée.
  final VoidCallback? onTap;
  final String? shortcut;
  final String? hint;
  final bool danger, checked;
}

final class MenuSeparator extends MenuEntry {
  const MenuSeparator();
}

final class MenuTitle extends MenuEntry {
  const MenuTitle(this.text);
  final String text;
}

/// Ouvre un menu à la position donnée (coordonnées de la fenêtre).
Future<void> showFluxMenu(BuildContext context, Offset at, List<MenuEntry> entries, {double? width, Rect? anchor}) async {
  if (!entries.any((e) => e is MenuAction)) return;
  final action = await Navigator.of(context, rootNavigator: true).push(_MenuRoute(at, entries, width, anchor, MediaQuery.disableAnimationsOf(context)));
  action?.onTap?.call();
}

class _MenuRoute extends PopupRoute<MenuAction> {
  _MenuRoute(this.at, this.entries, this.width, this.anchor, this.still);
  final Offset at;
  final List<MenuEntry> entries;
  final double? width;
  final Rect? anchor;
  final bool still;

  @override
  Color? get barrierColor => null;
  @override
  bool get barrierDismissible => true;
  @override
  String? get barrierLabel => 'Fermer le menu';
  @override
  Duration get transitionDuration => still ? Duration.zero : const Duration(milliseconds: 130);
  @override
  Duration get reverseTransitionDuration => still ? Duration.zero : const Duration(milliseconds: 80);

  @override
  Widget buildPage(BuildContext context, Animation<double> animation, Animation<double> secondary) => GestureDetector(
        behavior: HitTestBehavior.translucent,
        onSecondaryTapDown: (_) => Navigator.of(context).pop(),
        child: CustomSingleChildLayout(
          delegate: _MenuLayout(at, anchor),
          child: FadeTransition(
            opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
            child: ScaleTransition(alignment: Alignment.topLeft, scale: Tween(begin: 0.96, end: 1.0).animate(CurvedAnimation(parent: animation, curve: Motion.curve)), child: _MenuPanel(entries, width)),
          ),
        ),
      );
}

class _MenuLayout extends SingleChildLayoutDelegate {
  const _MenuLayout(this.at, this.anchor);
  final Offset at;
  final Rect? anchor;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints c) => BoxConstraints(maxWidth: c.maxWidth - 16, maxHeight: c.maxHeight - 16);

  @override
  Offset getPositionForChild(Size size, Size child) {
    var dx = at.dx, dy = at.dy;
    if (dx + child.width > size.width - 8) dx = anchor == null ? dx - child.width : size.width - child.width - 8;
    // Sous un bouton, le menu passe au-dessus s'il manque de place.
    if (dy + child.height > size.height - 8) dy = anchor != null && anchor!.top - child.height - 4 > 8 ? anchor!.top - child.height - 4 : size.height - child.height - 8;
    return Offset(dx.clamp(8, size.width), dy.clamp(8, size.height));
  }

  @override
  bool shouldRelayout(_MenuLayout old) => old.at != at;
}

class _MenuPanel extends StatefulWidget {
  const _MenuPanel(this.entries, this.width);
  final List<MenuEntry> entries;
  final double? width;
  @override
  State<_MenuPanel> createState() => _MenuPanelState();
}

class _MenuPanelState extends State<_MenuPanel> {
  late int _at = widget.entries.indexWhere((e) => e is MenuAction && e.checked);
  final _checkedKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_checkedKey.currentContext case final c? when c.mounted) Scrollable.ensureVisible(c, alignment: 0.5);
    });
  }

  void _move(int step) {
    final n = widget.entries.length;
    var i = _at < 0 && step < 0 ? 0 : _at;
    for (var k = 0; k < n; k++) {
      i = (i + step) % n;
      if (widget.entries[i] case MenuAction(onTap: _?)) {
        setState(() => _at = i);
        return;
      }
    }
  }

  void _choose(MenuEntry e) {
    if (e is MenuAction && e.onTap != null) Navigator.of(context).pop(e);
  }

  KeyEventResult _key(FocusNode _, KeyEvent e) {
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    switch (e.logicalKey) {
      case LogicalKeyboardKey.arrowDown || LogicalKeyboardKey.tab:
        _move(1);
      case LogicalKeyboardKey.arrowUp:
        _move(-1);
      case LogicalKeyboardKey.home:
        _at = -1;
        _move(1);
      case LogicalKeyboardKey.end:
        _at = 0;
        _move(-1);
      case LogicalKeyboardKey.enter || LogicalKeyboardKey.space || LogicalKeyboardKey.numpadEnter:
        if (_at >= 0) _choose(widget.entries[_at]);
      case LogicalKeyboardKey.escape:
        Navigator.of(context).pop();
      default:
        // Première lettre : va à la ligne correspondante, comme dans les menus de Windows.
        final ch = e.character?.toLowerCase();
        if (ch == null || ch.trim().isEmpty) return KeyEventResult.ignored;
        final n = widget.entries.length;
        for (var k = 1; k <= n; k++) {
          final i = (_at + k) % n;
          if (widget.entries[i] case MenuAction(:final label, onTap: _?) when label.toLowerCase().startsWith(ch)) {
            setState(() => _at = i);
            break;
          }
        }
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final icons = widget.entries.any((e) => e is MenuAction && (e.icon != null || e.checked));
    return Focus(
      autofocus: true,
      onKeyEvent: _key,
      child: Container(
        constraints: BoxConstraints(minWidth: widget.width ?? 232, maxWidth: widget.width == null ? 380 : (widget.width! < 232 ? 232 : widget.width!)),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: c.hairline),
          boxShadow: [BoxShadow(color: c.shadow, blurRadius: 30, offset: const Offset(0, 12)), BoxShadow(color: c.shadow.withValues(alpha: 0.08), blurRadius: 4, offset: const Offset(0, 1))],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: IntrinsicWidth(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(6),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final (i, e) in widget.entries.indexed)
                  switch (e) {
                    MenuSeparator() => Container(height: 1, margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 6), color: c.hairline),
                    MenuTitle(:final text) => Padding(padding: const EdgeInsets.fromLTRB(11, 8, 11, 5), child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.t.meta)),
                    final MenuAction a => _row(context, i, a, icons),
                  },
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(BuildContext context, int i, MenuAction a, bool icons) {
    final c = context.c, on = a.onTap != null, active = i == _at && on;
    final fg = a.danger ? c.danger : c.ink;
    return Semantics(
      key: a.checked ? _checkedKey : null,
      button: true,
      enabled: on,
      selected: a.checked,
      child: MouseRegion(
        cursor: on ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _at = i),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: on ? () => _choose(a) : null,
          child: AnimatedContainer(
            duration: context.motion(const Duration(milliseconds: 80)),
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
            decoration: BoxDecoration(color: active ? (a.danger ? c.dangerSoft : c.primarySoft) : Colors.transparent, borderRadius: BorderRadius.circular(9)),
            child: Opacity(
              opacity: on ? 1 : 0.42,
              child: Row(children: [
                if (icons) ...[SizedBox(width: 18, child: Icon(a.checked ? LucideIcons.check : a.icon, size: 17, color: a.danger ? c.danger : (active || a.checked ? c.primary : c.body))), const SizedBox(width: 12)],
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(a.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.t.strong.copyWith(fontSize: 14, fontWeight: FontWeight.w500, fontVariations: const [FontVariation('wght', 550)], color: fg)),
                    if (a.hint != null) Text(a.hint!, style: context.t.meta.copyWith(fontSize: 12)),
                  ]),
                ),
                if (a.shortcut != null) ...[const SizedBox(width: 24), Kbd(a.shortcut!)],
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Clic droit, ou touche Menu quand un élément de la zone a le focus.
class ContextMenuRegion extends StatelessWidget {
  const ContextMenuRegion({super.key, required this.entries, required this.child});
  final List<MenuEntry> Function() entries;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    void open() {
      final box = context.findRenderObject()! as RenderBox;
      showFluxMenu(context, box.localToGlobal(Offset(24, box.size.height / 2)), entries());
    }

    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.contextMenu): open, const SingleActivator(LogicalKeyboardKey.f10, shift: true): open},
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onSecondaryTapUp: (d) => showFluxMenu(context, d.globalPosition, entries()),
        child: child,
      ),
    );
  }
}

/// Bouton « … » ouvrant le même menu que le clic droit.
class MenuButton extends StatelessWidget {
  const MenuButton({super.key, required this.entries, this.tooltip = 'Plus d’actions', this.icon = LucideIcons.ellipsis, this.color});
  final List<MenuEntry> Function() entries;
  final String tooltip;
  final IconData icon;
  final Color? color;
  @override
  Widget build(BuildContext context) => Builder(
        builder: (context) => FluxIconButton(icon, tooltip: tooltip, color: color, onPressed: () {
          final box = context.findRenderObject()! as RenderBox;
          final rect = box.localToGlobal(Offset.zero) & box.size;
          showFluxMenu(context, rect.bottomLeft + const Offset(0, 4), entries(), anchor: rect);
        }),
      );
}

/// Liste déroulante dessinée avec le même menu.
class Select<T> extends StatelessWidget {
  const Select({super.key, required this.value, required this.options, required this.onChanged, this.label, this.width});
  final T value;
  final List<(T, String)> options;
  final ValueChanged<T>? onChanged;
  final String? label;
  final double? width;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final current = options.where((o) => o.$1 == value).firstOrNull?.$2 ?? '';
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      if (label != null) Padding(padding: const EdgeInsets.only(bottom: 6), child: ExcludeSemantics(child: Text(label!, style: context.t.label))),
      SizedBox(
        width: width,
        child: Builder(
          builder: (context) => Pressable(
            label: label == null ? current : '$label : $current',
            onPressed: onChanged == null
                ? null
                : () {
                    final box = context.findRenderObject()! as RenderBox;
                    final rect = box.localToGlobal(Offset.zero) & box.size;
                    showFluxMenu(context, rect.bottomLeft + const Offset(0, 4), [for (final (v, text) in options) MenuAction(text, null, () => onChanged!(v), checked: v == value)], width: rect.width, anchor: rect);
                  },
            builder: (context, s) => AnimatedContainer(
              duration: context.motion(Motion.fast),
              padding: const EdgeInsets.fromLTRB(13, 10, 10, 10),
              decoration: BoxDecoration(color: c.card, borderRadius: Radii.control, border: Border.all(color: s.hover ? c.body.withValues(alpha: 0.5) : c.hairline)),
              child: Row(mainAxisSize: width == null ? MainAxisSize.min : MainAxisSize.max, children: [
                Flexible(fit: width == null ? FlexFit.loose : FlexFit.tight, child: Text(current, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.t.base.copyWith(fontSize: 14.5))),
                const SizedBox(width: 10),
                Icon(LucideIcons.chevronsUpDown, size: 15, color: c.body),
              ]),
            ),
          ),
        ),
      ),
    ]);
  }
}
