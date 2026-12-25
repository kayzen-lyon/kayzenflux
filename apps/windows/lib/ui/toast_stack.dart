import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/app.dart';
import '../state/toasts.dart';
import 'kit/controls.dart';
import 'kit/theme.dart';

class ToastStack extends ConsumerWidget {
  const ToastStack({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final toasts = ref.watch(toastsProvider), hub = ref.read(appProvider).toasts;
    return AnimatedSize(
      duration: context.motion(Motion.base),
      curve: Motion.curve,
      alignment: Alignment.bottomRight,
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [for (final t in toasts) _ToastCard(t, hub, key: ValueKey(t.id))]),
    );
  }
}

class _ToastCard extends StatelessWidget {
  const _ToastCard(this.toast, this.hub, {super.key});
  final Toast toast;
  final Toasts hub;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final (icon, color) = switch (toast.kind) {
      ToastKind.info => (LucideIcons.info, c.gold),
      ToastKind.success => (LucideIcons.circleCheck, c.ok),
      ToastKind.error => (LucideIcons.triangleAlert, c.danger),
    };
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: context.motion(Motion.slow),
      curve: Motion.curve,
      builder: (_, v, child) => Opacity(opacity: v.clamp(0, 1), child: Transform.translate(offset: Offset(24 * (1 - v), 0), child: child)),
      child: MouseRegion(
        onEnter: (_) => hub.hold(toast.id),
        onExit: (_) => hub.resume(toast.id),
        child: Semantics(
          liveRegion: true,
          container: true,
          child: Container(
            margin: const EdgeInsets.only(top: 10),
            constraints: const BoxConstraints(maxWidth: 400),
            decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: c.hairline), boxShadow: [BoxShadow(color: c.shadow, blurRadius: 24, offset: const Offset(0, 8))]),
            padding: const EdgeInsets.fromLTRB(14, 8, 7, 8),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 11),
              Flexible(child: Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: Text(toast.text, maxLines: 4, overflow: TextOverflow.ellipsis, style: context.t.small.copyWith(color: c.ink)))),
              const SizedBox(width: 6),
              if (toast.actionLabel != null)
                Pressable(
                  onPressed: () {
                    hub.close(toast.id);
                    toast.onAction?.call();
                  },
                  builder: (context, s) => Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(color: s.hover ? c.primarySoft : Colors.transparent, borderRadius: Radii.control),
                    child: Text(toast.actionLabel!, style: context.t.label.copyWith(color: c.primary)),
                  ),
                ),
              FluxIconButton(LucideIcons.x, tooltip: 'Fermer', size: 15, box: 28, onPressed: () => hub.close(toast.id)),
            ]),
          ),
        ),
      ),
    );
  }
}
