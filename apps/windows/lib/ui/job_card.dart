import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flux_core/flux_core.dart';

import '../state/app.dart';
import 'format.dart';
import 'kit/controls.dart';
import 'kit/menu.dart';
import 'kit/theme.dart';
import 'widgets.dart';

IconData jobIcon(Job j) => switch (j.kind) {
      JobKind.summary => LucideIcons.sparkles,
      JobKind.transcription => LucideIcons.fileText,
      JobKind.conversion => LucideIcons.arrowLeftRight,
      JobKind.download => (j.spec?.preset.isAudio ?? false) ? LucideIcons.music : LucideIcons.film,
    };

/// Carte d'une tâche. Chaque carte ne se redessine que si sa propre tâche change.
class JobCard extends ConsumerWidget {
  const JobCard({super.key, required this.id, this.handle});
  final String id;
  final Widget? handle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final job = ref.watch(jobsProvider.select((l) => l.where((j) => j.id == id).firstOrNull));
    if (job == null) return const SizedBox.shrink();
    final app = ref.read(appProvider), c = context.c;
    final item = job.libraryIds.map(app.library.byId).nonNulls.firstOrNull;
    final (color, status) = switch (job.phase) {
      JobPhase.done => (c.ok, 'Terminé'),
      JobPhase.error => (c.danger, 'Échec'),
      JobPhase.cancelled => (c.body, 'Annulé'),
      JobPhase.paused => (c.gold, 'En pause'),
      _ => (c.body, job.label.isEmpty ? job.phase.label : job.label),
    };
    final details = [
      if (job.phase == JobPhase.downloading && !job.isLive) ...[
        if (job.downloaded != null && job.total != null) '${bytes(job.downloaded)} sur ${bytes(job.total)}' else if (job.downloaded != null) bytes(job.downloaded),
        if ((job.speed ?? 0) > 0) speed(job.speed!),
        if (job.eta != null) remaining(job.eta!),
      ] else if (job.isLive && job.downloaded != null && !job.phase.isFinished)
        bytes(job.downloaded),
      if (job.phase.isFinished && job.finishedAt != null) relative(job.finishedAt!),
    ];
    final running = job.phase.isActive || job.phase == JobPhase.paused || job.phase == JobPhase.queued;
    return ContextMenuRegion(
      entries: () => jobMenu(app, job, item),
      child: FluxCard(
        padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
        child: Row(children: [
          ?handle,
          LayoutBuilder(
            builder: (_, _) => Thumb(
              url: job.thumbnail,
              audio: job.spec?.preset.isAudio ?? false,
              width: MediaQuery.sizeOf(context).width < 700 ? 64 : 104,
              height: MediaQuery.sizeOf(context).width < 700 ? 44 : 60,
              child: job.thumbnail == null ? ColoredBox(color: c.surface, child: Icon(jobIcon(job), color: c.body, size: 22)) : null,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(job.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.t.strong),
              const SizedBox(height: 4),
              Wrap(spacing: 5, runSpacing: 4, children: [
                Tag(job.formatLabel, icon: jobIcon(job)),
                if (job.entryCount > 1) Tag('Playlist ${job.playlistIndex ?? 0}/${job.entryCount}'),
                if (job.subscriptionId != null) const Tag('Abonnement', icon: LucideIcons.rss),
                for (final o in job.options) Tag(o),
              ]),
              const SizedBox(height: 8),
              if (running) ...[
                ProgressLine(
                  value: job.phase == JobPhase.queued ? 0 : (job.percent == null ? (job.phase == JobPhase.paused ? 0 : null) : job.percent! / 100),
                  color: job.phase == JobPhase.paused ? c.gold : null,
                  label: 'Progression : ${job.title}',
                ),
                const SizedBox(height: 6),
              ],
              if (job.phase == JobPhase.error)
                SelectableText(job.error ?? 'La tâche a échoué.', style: context.t.small.copyWith(color: c.danger))
              else
                Row(children: [
                  Flexible(child: Text([status, ...details].join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: context.t.meta.copyWith(color: color == c.gold ? c.body : color).tabular)),
                  if (running && job.percent != null) ...[const SizedBox(width: 8), Text('${job.percent!.floor()} %', style: context.t.label.copyWith(fontSize: 12.5).tabular)],
                ]),
            ]),
          ),
          const SizedBox(width: 8),
          ..._buttons(app, job, item),
          MenuButton(entries: () => jobMenu(app, job, item)),
        ]),
      ),
    );
  }

  List<Widget> _buttons(FluxApp app, Job job, LibraryItem? item) => [
        if (job.isLive && job.phase.isActive) FluxIconButton(LucideIcons.circleStop, tooltip: 'Arrêter et garder', onPressed: () => app.queue.stopLive(job.id)),
        if (job.canPause) FluxIconButton(LucideIcons.pause, tooltip: 'Mettre en pause', onPressed: () => app.queue.pause(job.id)),
        if (job.phase == JobPhase.paused) FluxIconButton(LucideIcons.play, tooltip: 'Reprendre', onPressed: () => app.queue.resume(job.id)),
        if (!job.phase.isFinished) FluxIconButton(LucideIcons.x, tooltip: 'Annuler', danger: true, onPressed: () => app.queue.cancel(job.id)),
        if (job.phase == JobPhase.done && item != null) ...[
          if (job.kind == JobKind.download || job.kind == JobKind.conversion) FluxIconButton(LucideIcons.play, tooltip: 'Lire', onPressed: () => app.play(item)),
          FluxIconButton(LucideIcons.folderOpen, tooltip: 'Ouvrir le dossier', onPressed: () => app.reveal(item.filePath)),
        ],
        if (job.phase == JobPhase.error || job.phase == JobPhase.cancelled) FluxIconButton(LucideIcons.rotateCw, tooltip: 'Réessayer', onPressed: () => app.guard(() async => app.queue.retry(job.id))),
      ];
}

List<MenuEntry> jobMenu(FluxApp app, Job job, LibraryItem? item) {
  final q = app.queue, url = job.spec?.url;
  final waiting = [for (final j in q.jobs.value) if (j.phase == JobPhase.queued) j.id];
  return [
    if (job.phase == JobPhase.paused) MenuAction('Reprendre', LucideIcons.play, () => q.resume(job.id)),
    if (job.canPause) MenuAction('Mettre en pause', LucideIcons.pause, () => q.pause(job.id)),
    if (job.isLive && job.phase.isActive) MenuAction('Arrêter et garder', LucideIcons.circleStop, () => q.stopLive(job.id)),
    if (job.phase == JobPhase.queued) MenuAction('Passer en premier', LucideIcons.arrowUpToLine, waiting.firstOrNull == job.id ? null : () => q.moveBefore(job.id, waiting.first)),
    if (item != null) ...[
      MenuAction('Lire', LucideIcons.play, () => app.play(item)),
      MenuAction('Ouvrir le dossier', LucideIcons.folderOpen, () => unawaited(app.reveal(item.filePath))),
    ],
    if (job.phase == JobPhase.error || job.phase == JobPhase.cancelled) MenuAction('Réessayer', LucideIcons.rotateCw, () => unawaited(app.guard(() async => q.retry(job.id)))),
    if (job.errorAction == ErrorAction.updateEngine && job.phase == JobPhase.error) MenuAction('Mettre le moteur à jour', LucideIcons.refreshCw, () => unawaited(app.guard(() async => app.toasts.success(await app.engine.update())))),
    if (url != null) ...[
      const MenuSeparator(),
      MenuAction('Copier l’adresse', LucideIcons.link, () => unawaited(app.copy(url, 'Adresse copiée.'))),
      MenuAction('Ouvrir la page', LucideIcons.externalLink, () => unawaited(app.shell.open(url))),
      MenuAction('Analyser à nouveau', LucideIcons.search, () => app.openLink(url)),
    ],
    const MenuSeparator(),
    if (job.phase.isFinished) MenuAction('Retirer de la liste', LucideIcons.eraser, () => q.remove(job.id)) else MenuAction('Annuler', LucideIcons.x, () => q.cancel(job.id), danger: true),
  ];
}
