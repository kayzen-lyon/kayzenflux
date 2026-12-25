import 'package:flutter/services.dart';

import '../../services/system.dart';
import 'theme.dart';

typedef PressState = ({bool hover, bool focus, bool down, bool enabled});

/// Base de tout ce qui se clique : survol, appui, focus clavier visible, Entrée et Espace.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.builder, this.onPressed, this.label, this.tooltip, this.selected, this.radius = Radii.control, this.autofocus = false, this.focusColor, this.focusNode, this.radio = false, this.button = true});
  final Widget Function(BuildContext, PressState) builder;
  final VoidCallback? onPressed;
  final String? label;
  final String? tooltip;
  final bool? selected;
  final BorderRadius radius;
  final bool autofocus;
  final Color? focusColor;
  final FocusNode? focusNode;
  final bool radio;
  final bool button;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _hover = false, _focus = false, _down = false;

  @override
  Widget build(BuildContext context) {
    final on = widget.onPressed != null;
    Widget child = FocusableActionDetector(
      enabled: on,
      autofocus: widget.autofocus,
      focusNode: widget.focusNode,
      mouseCursor: on ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onShowHoverHighlight: (v) => setState(() => _hover = v),
      onShowFocusHighlight: (v) => setState(() => _focus = v),
      shortcuts: const {SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(), SingleActivator(LogicalKeyboardKey.space): ActivateIntent()},
      actions: {ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => widget.onPressed?.call())},
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onPressed,
        onTapDown: on ? (_) => setState(() => _down = true) : null,
        onTapUp: on ? (_) => setState(() => _down = false) : null,
        onTapCancel: on ? () => setState(() => _down = false) : null,
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: widget.radius,
            border: _focus ? Border.all(color: widget.focusColor ?? context.c.primary, width: 2, strokeAlign: BorderSide.strokeAlignOutside) : null,
          ),
          child: widget.builder(context, (hover: _hover && on, focus: _focus, down: _down && on, enabled: on)),
        ),
      ),
    );
    child = Semantics(
      button: widget.button && !widget.radio,
      enabled: on,
      label: widget.label ?? widget.tooltip,
      selected: widget.radio ? null : widget.selected,
      inMutuallyExclusiveGroup: widget.radio ? true : null,
      checked: widget.radio ? widget.selected ?? false : null,
      excludeSemantics: widget.label != null,
      onTap: widget.label != null ? widget.onPressed : null,
      child: child,
    );
    return widget.tooltip == null ? child : Tooltip(message: widget.tooltip!, excludeFromSemantics: true, child: child);
  }
}

enum ButtonKind { primary, secondary, ghost, danger }

class FluxButton extends StatelessWidget {
  const FluxButton(this.text, {super.key, this.icon, this.onPressed, this.kind = ButtonKind.secondary, this.busy = false, this.small = false, this.autofocus = false, this.tooltip});
  const FluxButton.primary(this.text, {super.key, this.icon, this.onPressed, this.busy = false, this.small = false, this.autofocus = false, this.tooltip}) : kind = ButtonKind.primary;
  const FluxButton.ghost(this.text, {super.key, this.icon, this.onPressed, this.busy = false, this.small = false, this.autofocus = false, this.tooltip}) : kind = ButtonKind.ghost;
  final String text;
  final IconData? icon;
  final VoidCallback? onPressed;
  final ButtonKind kind;
  final bool busy, small, autofocus;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Pressable(
      onPressed: busy ? null : onPressed,
      autofocus: autofocus,
      tooltip: tooltip,
      builder: (context, s) {
        final (bg, fg, line) = switch (kind) {
          ButtonKind.primary => (s.hover ? c.primaryHover : c.primary, c.onPrimary, Colors.transparent),
          ButtonKind.danger => (s.hover ? Color.lerp(c.danger, Colors.black, 0.12)! : c.danger, Theme.of(context).brightness == Brightness.light ? Colors.white : const Color(0xFF1A1008), Colors.transparent),
          ButtonKind.secondary => (s.hover ? c.surface : c.card, c.ink, s.hover ? c.body.withValues(alpha: 0.4) : c.hairline),
          ButtonKind.ghost => (s.hover ? c.surface : c.surface.withValues(alpha: 0), c.ink, Colors.transparent),
        };
        return AnimatedOpacity(
          duration: context.motion(Motion.fast),
          opacity: s.enabled || busy ? 1 : 0.45,
          child: AnimatedScale(
            scale: s.down ? 0.98 : 1,
            duration: context.motion(Motion.fast),
            child: AnimatedContainer(
              duration: context.motion(Motion.fast),
              padding: EdgeInsets.symmetric(horizontal: small ? 12 : 18, vertical: small ? 7 : 11),
              decoration: BoxDecoration(color: bg, borderRadius: Radii.control, border: Border.all(color: line)),
              child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                if (busy) ...[Spinner(color: fg, size: small ? 14 : 16), const SizedBox(width: 9)] else if (icon != null) ...[Icon(icon, size: small ? 15 : 17, color: fg), SizedBox(width: small ? 7 : 9)],
                Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: (small ? context.t.label : context.t.strong).copyWith(color: fg))),
              ]),
            ),
          ),
        );
      },
    );
  }
}

class FluxIconButton extends StatelessWidget {
  const FluxIconButton(this.icon, {super.key, required this.tooltip, this.onPressed, this.active = false, this.danger = false, this.size = 18, this.box = 36, this.color});
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool active, danger;
  final double size, box;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Pressable(
      onPressed: onPressed,
      tooltip: tooltip,
      builder: (context, s) {
        final base = color ?? c.body;
        final fg = !s.enabled ? base.withValues(alpha: 0.4) : s.hover ? (danger ? c.danger : color ?? c.ink) : (active ? c.primary : base);
        return AnimatedContainer(
          duration: context.motion(Motion.fast),
          width: box,
          height: box,
          decoration: BoxDecoration(borderRadius: Radii.control, color: s.hover ? (danger ? c.dangerSoft : (color ?? c.ink).withValues(alpha: 0.08)) : Colors.transparent),
          child: Icon(icon, size: size, color: fg),
        );
      },
    );
  }
}

class Spinner extends StatelessWidget {
  const Spinner({super.key, this.size = 18, this.color});
  final double size;
  final Color? color;
  @override
  Widget build(BuildContext context) => SizedBox.square(dimension: size, child: CircularProgressIndicator(strokeWidth: 2, color: color ?? context.c.primary, strokeCap: StrokeCap.round));
}

class FluxSwitch extends StatelessWidget {
  const FluxSwitch({super.key, required this.value});
  final bool value;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return AnimatedContainer(
      duration: context.motion(Motion.base),
      curve: Motion.curve,
      width: 42,
      height: 24,
      padding: const EdgeInsets.all(3),
      alignment: value ? Alignment.centerRight : Alignment.centerLeft,
      decoration: BoxDecoration(color: value ? c.primary : c.body.withValues(alpha: 0.42), borderRadius: BorderRadius.circular(12)),
      child: Container(width: 18, height: 18, decoration: BoxDecoration(color: value ? c.onPrimary : Colors.white, shape: BoxShape.circle, boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 3, offset: Offset(0, 1))])),
    );
  }
}

/// Ligne « libellé, explication, interrupteur », entièrement cliquable.
class ToggleRow extends StatelessWidget {
  const ToggleRow({super.key, required this.label, this.hint, required this.value, required this.onChanged, this.inset = 10});

  /// Marge intérieure de la zone survolée ; 0 pour s'aligner sur le texte voisin.
  final double inset;
  final String label;
  final String? hint;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: Semantics(
          toggled: value,
          child: Pressable(
            button: false,
            onPressed: onChanged == null ? null : () => onChanged!(!value),
            builder: (context, s) => AnimatedContainer(
              duration: context.motion(Motion.fast),
              padding: EdgeInsets.symmetric(horizontal: inset, vertical: 9),
              decoration: BoxDecoration(borderRadius: Radii.control, color: s.hover && inset > 0 ? context.c.surface.withValues(alpha: 0.6) : Colors.transparent),
              child: Opacity(
                opacity: onChanged == null ? 0.5 : 1,
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(label, style: context.t.strong.copyWith(fontSize: 14.5)),
                      if (hint != null) Text(hint!, style: context.t.small),
                    ]),
                  ),
                  const SizedBox(width: 16),
                  FluxSwitch(value: value),
                ]),
              ),
            ),
          ),
        ),
      );
}

/// Choix parmi quelques valeurs courtes.
class Segmented<T> extends StatelessWidget {
  const Segmented({super.key, required this.value, required this.options, required this.onChanged, this.label});
  final T value;
  final List<(T, String, IconData?)> options;
  final ValueChanged<T> onChanged;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      label: label,
      container: true,
      child: Align(
        alignment: Alignment.centerLeft,
        widthFactor: 1,
        heightFactor: 1,
        child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(12)),
        child: Wrap(children: [
          for (final (v, text, icon) in options)
            Pressable(
              radio: true,
              selected: v == value,
              onPressed: () => onChanged(v),
              radius: BorderRadius.circular(9),
              builder: (context, s) => AnimatedContainer(
                duration: context.motion(Motion.base),
                curve: Motion.curve,
                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                decoration: BoxDecoration(
                  color: v == value ? c.card : c.card.withValues(alpha: s.hover ? 0.5 : 0),
                  borderRadius: BorderRadius.circular(9),
                  boxShadow: v == value ? [BoxShadow(color: c.shadow.withValues(alpha: 0.12), blurRadius: 6, offset: const Offset(0, 1))] : const [],
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (icon != null) ...[Icon(icon, size: 15, color: v == value ? c.primary : c.body), const SizedBox(width: 7)],
                  Text(text, style: context.t.label.copyWith(color: v == value ? c.ink : c.body)),
                ]),
              ),
            ),
        ]),
      ),
      ),
    );
  }
}

/// Grille de cartes de même hauteur sur chaque rangée.
class ChoiceGrid extends StatelessWidget {
  const ChoiceGrid({super.key, required this.columns, required this.children});
  final int columns;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
        for (var row = 0; row < children.length; row += columns)
          IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
              for (var i = row; i < row + columns; i++) Expanded(child: i < children.length ? children[i] : const SizedBox.shrink()),
            ]),
          ),
      ]);
}

/// Carte de choix : format, préréglage.
class ChoiceCard extends StatelessWidget {
  const ChoiceCard({super.key, required this.title, this.hint, required this.selected, required this.onPressed, this.width = 190, this.icon});
  final String title;
  final String? hint;
  final bool selected;
  final VoidCallback? onPressed;
  final double? width;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return SizedBox(
      width: width,
      child: Pressable(
        radio: true,
        selected: selected,
        onPressed: onPressed,
        radius: BorderRadius.circular(12),
        builder: (context, s) => AnimatedContainer(
          duration: context.motion(Motion.base),
          curve: Motion.curve,
          padding: const EdgeInsets.fromLTRB(14, 11, 12, 12),
          decoration: BoxDecoration(
            color: selected ? c.primarySoft : (s.hover ? c.surface.withValues(alpha: 0.7) : c.card),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: selected ? c.primary : c.hairline, width: selected ? 1.5 : 1),
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (icon != null) Padding(padding: const EdgeInsets.only(right: 9, top: 2), child: Icon(icon, size: 17, color: selected ? c.primary : c.body)),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: context.t.strong.copyWith(fontSize: 14.5)),
                if (hint != null) Padding(padding: const EdgeInsets.only(top: 1), child: Text(hint!, style: context.t.meta.copyWith(color: selected ? Color.lerp(c.body, c.ink, 0.35) : c.body))),
              ]),
            ),
            AnimatedOpacity(opacity: selected ? 1 : 0, duration: context.motion(Motion.fast), child: Icon(LucideIcons.circleCheck, size: 17, color: c.primary)),
          ]),
        ),
      ),
    );
  }
}

class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, this.icon, this.color, this.soft});
  final String text;
  final IconData? icon;
  final Color? color, soft;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
        decoration: BoxDecoration(color: soft ?? context.c.surface, borderRadius: BorderRadius.circular(7)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 12, color: color ?? context.c.body), const SizedBox(width: 5)],
          Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.t.meta.copyWith(fontSize: 12, color: color ?? context.c.body))),
        ]),
      );
}

class Kbd extends StatelessWidget {
  const Kbd(this.text, {super.key, this.color});
  final String text;
  final Color? color;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1.5),
        decoration: BoxDecoration(color: context.c.surface, borderRadius: BorderRadius.circular(6), border: Border.all(color: context.c.hairline)),
        child: Text(Sys.keys(text), style: context.t.meta.copyWith(fontSize: 11.5, color: color ?? context.c.body)),
      );
}

/// Progression lissée ; une valeur inconnue donne un va-et-vient.
class ProgressLine extends StatelessWidget {
  const ProgressLine({super.key, this.value, this.color, this.label, this.height = 6});
  final double? value;
  final Color? color;
  final String? label;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    Widget bar(double? v) => ClipRRect(
          borderRadius: BorderRadius.circular(height),
          child: LinearProgressIndicator(value: v, minHeight: height, color: color ?? c.primary, backgroundColor: c.hairline, semanticsLabel: label, semanticsValue: v == null ? null : '${(v * 100).round()} %'),
        );
    if (value == null) return bar(MediaQuery.disableAnimationsOf(context) ? 0.5 : null);
    return TweenAnimationBuilder<double>(tween: Tween(end: value!.clamp(0, 1)), duration: context.motion(const Duration(milliseconds: 350)), curve: Curves.easeOut, builder: (_, v, _) => bar(v));
  }
}

class FluxCard extends StatelessWidget {
  const FluxCard({super.key, required this.child, this.padding = const EdgeInsets.all(20), this.highlight = false});
  final Widget child;
  final EdgeInsets padding;
  final bool highlight;
  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: context.motion(Motion.base),
        width: double.infinity,
        padding: padding,
        decoration: BoxDecoration(color: context.c.card, borderRadius: Radii.card, border: Border.all(color: highlight ? context.c.primary : context.c.hairline)),
        child: child,
      );
}

/// Bandeau d'information, d'avertissement ou d'erreur.
class Notice extends StatelessWidget {
  const Notice(this.text, {super.key, this.icon = LucideIcons.info, this.danger = false, this.action});
  final String text;
  final IconData icon;
  final bool danger;
  final Widget? action;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      liveRegion: danger,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(color: danger ? c.dangerSoft : c.surface.withValues(alpha: 0.7), borderRadius: BorderRadius.circular(12)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 2), child: Icon(icon, size: 17, color: danger ? c.danger : c.gold)),
          const SizedBox(width: 11),
          Expanded(child: SelectableText(text, style: context.t.small.copyWith(color: c.ink))),
          if (action != null) ...[const SizedBox(width: 12), action!],
        ]),
      ),
    );
  }
}

/// Bloc gris animé affiché pendant une attente.
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, this.width, this.height = 14, this.radius = 7});
  final double? width;
  final double height, radius;
  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MediaQuery.disableAnimationsOf(context) ? _a.stop() : _a.repeat(reverse: true);
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: Tween(begin: 0.55, end: 1.0).animate(CurvedAnimation(parent: _a, curve: Curves.easeInOut)),
        child: Container(width: widget.width, height: widget.height, decoration: BoxDecoration(color: context.c.surface, borderRadius: BorderRadius.circular(widget.radius))),
      );
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, required this.text, this.action});
  final IconData icon;
  final String title, text;
  final Widget? action;
  @override
  Widget build(BuildContext context) => FluxCard(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 52),
        child: Column(children: [
          Container(width: 60, height: 60, decoration: BoxDecoration(color: context.c.primarySoft, borderRadius: BorderRadius.circular(18)), child: Icon(icon, size: 27, color: context.c.primary)),
          const SizedBox(height: 18),
          Text(title, style: context.t.h3, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          ConstrainedBox(constraints: const BoxConstraints(maxWidth: 460), child: Text(text, style: context.t.small, textAlign: TextAlign.center)),
          if (action != null) ...[const SizedBox(height: 20), action!],
        ]),
      );
}
