import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flux_core/flux_core.dart';

import '../state/app.dart';
import 'format.dart';
import 'kit/controls.dart';
import 'kit/theme.dart';

/// Version installée, état de la mise à jour et bouton de recherche.
class UpdatePanel extends ConsumerWidget {
  const UpdatePanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final app = ref.read(appProvider), u = ref.watch(updateProvider);
    final text = switch (u.status) {
      UpdateStatus.unavailable => 'Mises à jour désactivées dans cette version.',
      UpdateStatus.idle => 'Aucune vérification pour l’instant.',
      UpdateStatus.checking => 'Recherche en cours…',
      UpdateStatus.upToDate => 'KAYZEN Flux est à jour.',
      UpdateStatus.available => 'Version ${u.version ?? ''} disponible sur la page de téléchargement.',
      UpdateStatus.downloading => 'Téléchargement de la version ${u.version ?? ''}${u.percent == null ? '…' : ' : ${u.percent} %'}',
      UpdateStatus.downloaded => 'Version ${u.version ?? ''} prête à installer.',
      UpdateStatus.error => u.message ?? 'La recherche de mise à jour a échoué.',
    };
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Version installée : $appVersion', style: context.t.strong),
      const SizedBox(height: 2),
      Semantics(liveRegion: true, child: Text('$text${u.lastCheck == null ? '' : ' Dernière vérification : ${dateTime(u.lastCheck!)}.'}', style: context.t.small)),
      if (u.status == UpdateStatus.downloading) Padding(padding: const EdgeInsets.only(top: 12), child: ProgressLine(value: u.percent == null ? null : u.percent! / 100)),
      const SizedBox(height: 14),
      Wrap(spacing: 8, runSpacing: 8, children: [
        if (u.status == UpdateStatus.downloaded)
          FluxButton.primary('Redémarrer et installer', icon: LucideIcons.refreshCw, onPressed: app.installUpdate)
        else
          FluxButton('Rechercher une mise à jour', icon: LucideIcons.refreshCw, busy: u.status == UpdateStatus.checking, onPressed: u.status == UpdateStatus.downloading || u.status == UpdateStatus.unavailable ? null : app.updates.check),
        FluxButton.ghost('Page de téléchargement', icon: LucideIcons.externalLink, onPressed: () => app.shell.open('$siteUrl/#telecharger')),
      ]),
    ]);
  }
}
