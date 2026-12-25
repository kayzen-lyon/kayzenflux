import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flux_core/flux_core.dart';

import '../../state/app.dart';
import '../format.dart';
import '../job_card.dart';
import '../kit/controls.dart';
import '../kit/theme.dart';
import '../widgets.dart';

class DownloadsPage extends ConsumerWidget {
  const DownloadsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // La page ne suit que la composition des listes ; chaque carte suit sa tâche.
    final key = ref.watch(jobsProvider.select((l) => l.map((j) => '${j.id}:${j.phase.name}').join('|')));
    final app = ref.read(appProvider), q = app.queue, s = ref.watch(settingsProvider);
    final jobs = key.isEmpty ? const <Job>[] : q.jobs.value;
    final open = [for (final j in jobs) if (!j.phase.isFinished) j], done = [for (final j in jobs) if (j.phase.isFinished) j]..sort((a, b) => (b.finishedAt ?? b.createdAt).compareTo(a.finishedAt ?? a.createdAt));
    final limit = q.rateLimit();
    return PageBody(
      title: 'Téléchargements',
      lead: open.isEmpty ? 'Tout ce que KAYZEN Flux télécharge, convertit ou transcrit.' : '${plural(open.length, 'tâche en cours ou en attente', 'tâches en cours ou en attente')} · ${s.maxParallel} en parallèle',
      actions: [
        if (open.any((j) => j.canPause)) FluxButton('Tout mettre en pause', small: true, icon: LucideIcons.pause, onPressed: q.pauseAll),
        if (open.any((j) => j.phase == JobPhase.paused)) FluxButton('Tout reprendre', small: true, icon: LucideIcons.play, onPressed: q.resumeAll),
        FluxButton('Ouvrir le dossier', small: true, icon: LucideIcons.folderOpen, onPressed: app.openDownloads),
      ],
      slivers: [
        if (jobs.isEmpty)
          SliverToBoxAdapter(
            child: EmptyState(
              icon: LucideIcons.arrowDownToLine,
              title: 'Aucun téléchargement',
              text: 'Collez un lien sur l’accueil : sa progression s’affichera ici, avec pause et reprise.',
              action: FluxButton.primary('Coller un lien', icon: LucideIcons.clipboardPaste, onPressed: () => unawaited(app.pasteAndAnalyze())),
            ),
          ),
        if (limit != null && open.isNotEmpty)
          SliverToBoxAdapter(
            child: Padding(padding: const EdgeInsets.only(bottom: 14), child: Notice('Débit limité à ${speed(limit.toDouble() * s.maxParallel)} au total, partagé entre les tâches lancées ou reprises.', icon: LucideIcons.gauge)),
          ),
        if (open.isNotEmpty) ...[
          SliverToBoxAdapter(child: SectionTitle('En cours', count: open.length)),
          SliverReorderableList(
            itemCount: open.length,
            onReorderItem: (from, to) {
              final rest = [...open]..removeAt(from);
              q.moveBefore(open[from].id, to < rest.length ? rest[to].id : null);
            },
            proxyDecorator: (child, _, _) => Material(type: MaterialType.transparency, child: Container(decoration: BoxDecoration(borderRadius: Radii.card, boxShadow: [BoxShadow(color: context.c.shadow, blurRadius: 24, offset: const Offset(0, 8))]), child: child)),
            itemBuilder: (context, i) => Padding(
              key: ValueKey(open[i].id),
              padding: const EdgeInsets.only(bottom: 10),
              child: JobCard(
                id: open[i].id,
                handle: open.length < 2
                    ? null
                    : ReorderableDragStartListener(
                        index: i,
                        child: Tooltip(
                          message: 'Glisser pour changer l’ordre',
                          child: MouseRegion(cursor: SystemMouseCursors.grab, child: Padding(padding: const EdgeInsets.only(right: 8), child: Icon(LucideIcons.gripVertical, size: 17, color: context.c.body.withValues(alpha: 0.6)))),
                        ),
                      ),
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 22)),
        ],
        if (done.isNotEmpty) ...[
          SliverToBoxAdapter(child: SectionTitle('Terminés', count: done.length, trailing: FluxButton.ghost('Effacer la liste', small: true, icon: LucideIcons.eraser, onPressed: q.clearFinished))),
          SliverList.builder(itemCount: done.length, itemBuilder: (_, i) => Padding(key: ValueKey(done[i].id), padding: const EdgeInsets.only(bottom: 10), child: JobCard(id: done[i].id))),
        ],
      ],
    );
  }
}
