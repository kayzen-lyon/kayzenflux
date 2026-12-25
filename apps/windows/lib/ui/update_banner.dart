import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flux_core/flux_core.dart';

import '../state/app.dart';
import 'kit/controls.dart';
import 'kit/theme.dart';

/// Demande d'accord au premier lancement, puis annonce d'une version prête.
class UpdateBanner extends ConsumerStatefulWidget {
  const UpdateBanner({super.key});
  @override
  ConsumerState<UpdateBanner> createState() => _UpdateBannerState();
}

class _UpdateBannerState extends ConsumerState<UpdateBanner> {
  static bool _later = false;

  @override
  Widget build(BuildContext context) {
    final u = ref.watch(updateProvider), app = ref.read(appProvider);
    final consent = ref.watch(settingsProvider.select((s) => s.autoUpdate));
    Widget? content;
    if (u.status == UpdateStatus.downloaded && !_later) {
      content = _Line(
        icon: LucideIcons.gift,
        title: 'La version ${u.version ?? ''} est prête à installer',
        text: 'Sinon, elle s’installera à la prochaine fermeture de KAYZEN Flux.',
        actions: [
          FluxButton.ghost('Plus tard', small: true, onPressed: () => setState(() => _later = true)),
          FluxButton.primary('Redémarrer et installer', small: true, onPressed: () => unawaited(app.installUpdate())),
        ],
      );
    } else if (consent == null && u.status != UpdateStatus.unavailable) {
      content = _Line(
        icon: LucideIcons.refreshCw,
        title: 'Rechercher automatiquement les mises à jour ?',
        text: 'Au démarrage puis toutes les 6 heures, sans identifiant envoyé. Vous choisissez quand installer.',
        actions: [
          FluxButton.ghost('Non merci', small: true, onPressed: () => app.settings.patch({'autoUpdate': false})),
          FluxButton.primary('Oui, activer', small: true, onPressed: () => app.settings.patch({'autoUpdate': true})),
        ],
      );
    }
    return AnimatedSize(duration: context.motion(Motion.slow), curve: Motion.curve, alignment: Alignment.topCenter, child: content ?? const SizedBox(width: double.infinity));
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.icon, required this.title, required this.text, required this.actions});
  final IconData icon;
  final String title, text;
  final List<Widget> actions;
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(18, 4, 18, 8),
        padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
        decoration: BoxDecoration(color: context.c.primarySoft, borderRadius: BorderRadius.circular(14)),
        child: Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 16, runSpacing: 8, children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 19, color: context.c.primary),
            const SizedBox(width: 13),
            Flexible(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: context.t.strong.copyWith(fontSize: 14.5)),
                Text(text, style: context.t.small.copyWith(color: Color.lerp(context.c.body, context.c.ink, 0.4))),
              ]),
            ),
          ]),
          Wrap(spacing: 6, children: actions),
        ]),
      );
}
