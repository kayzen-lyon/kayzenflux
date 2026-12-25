import 'dart:async';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flux_core/flux_core.dart';

import '../../state/app.dart';
import '../../state/convert_controller.dart';
import '../dialogs/tag_editor.dart';
import '../format.dart';
import '../kit/controls.dart';
import '../kit/menu.dart';
import '../kit/theme.dart';
import '../widgets.dart';

Future<void> pickFiles(FluxApp app) async {
  final files = await openFiles(acceptedTypeGroups: const [
    XTypeGroup(label: 'Vidéo et audio', extensions: ['mp4', 'mkv', 'webm', 'mov', 'avi', 'm4v', 'ts', 'flv', 'wmv', 'mp3', 'm4a', 'aac', 'opus', 'ogg', 'flac', 'wav', 'wma', 'aiff']),
    XTypeGroup(label: 'Tous les fichiers'),
  ]);
  if (files.isEmpty) return;
  app.go(AppPage.convert);
  await app.convert.add([for (final f in files) f.path]);
}

class ConvertPage extends ConsumerWidget {
  const ConvertPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final app = ref.read(appProvider), ctl = app.convert, c = context.c;
    return ListenableBuilder(
      listenable: ctl,
      builder: (context, _) {
        final files = ctl.files, ready = ctl.ready.length;
        final warning = [for (final f in ctl.ready) ?qualityWarning(ctl.target, f.probe!)].firstOrNull;
        return PageBody(
          title: 'Convertir',
          lead: 'Changez le format de vos propres fichiers. L’original n’est jamais modifié.',
          actions: [if (files.isNotEmpty) FluxButton('Ajouter des fichiers', small: true, icon: LucideIcons.filePlus, onPressed: () => pickFiles(app))],
          slivers: [
            SliverToBoxAdapter(
              child: files.isEmpty
                  ? Pressable(
                      onPressed: () => pickFiles(app),
                      label: 'Choisir des fichiers à convertir',
                      radius: BorderRadius.circular(18),
                      builder: (context, s) => AnimatedContainer(
                        duration: context.motion(Motion.base),
                        padding: const EdgeInsets.symmetric(vertical: 74, horizontal: 24),
                        decoration: BoxDecoration(color: s.hover ? c.primarySoft.withValues(alpha: 0.5) : c.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: s.hover ? c.primary : c.hairline, width: 1.5)),
                        child: Column(children: [
                          Icon(LucideIcons.fileDown, size: 40, color: c.primary),
                          const SizedBox(height: 16),
                          Text('Déposez vos fichiers ici', style: context.t.h3, textAlign: TextAlign.center),
                          const SizedBox(height: 4),
                          Text('ou cliquez pour les choisir : MP4, MKV, WebM, MOV, MP3, M4A, FLAC, WAV…', style: context.t.small, textAlign: TextAlign.center),
                        ]),
                      ),
                    )
                  : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      const SectionTitle('Format de sortie'),
                      LayoutBuilder(
                        builder: (context, box) {
                          return ChoiceGrid(columns: (box.maxWidth / 235).floor().clamp(1, 4), children: [
                            for (final t in ConvertTarget.values) ChoiceCard(width: null, title: t.label, hint: t.hint, icon: t.isAudio ? LucideIcons.music : LucideIcons.film, selected: t == ctl.target, onPressed: () => ctl.choose(t)),
                          ]);
                        },
                      ),
                      if (warning != null) Padding(padding: const EdgeInsets.only(top: 12), child: Notice(warning, icon: LucideIcons.triangleAlert)),
                      if (ctl.target == ConvertTarget.montage) const Padding(padding: EdgeInsets.only(top: 12), child: Notice('Le réencodage pour le montage peut être long, surtout en 4K.', icon: LucideIcons.clock)),
                      const SizedBox(height: 26),
                      SectionTitle('Fichiers', count: files.length, trailing: FluxButton.ghost('Tout retirer', small: true, onPressed: ctl.clear)),
                      for (final f in files) Padding(key: ValueKey(f.path), padding: const EdgeInsets.only(bottom: 8), child: _FileRow(app, f)),
                      const SizedBox(height: 14),
                      Align(
                        alignment: Alignment.centerRight,
                        child: FluxButton.primary(
                          ready < 2 ? 'Convertir en ${ctl.target.label}' : 'Convertir $ready fichiers en ${ctl.target.label}',
                          icon: LucideIcons.arrowLeftRight,
                          onPressed: ready == 0
                              ? null
                              : () => app.guard(() async {
                                    final n = ctl.start();
                                    app.toasts.success(plural(n, 'conversion ajoutée à la file.', 'conversions ajoutées à la file.'), action: 'Voir', onAction: () => app.go(AppPage.downloads));
                                  }),
                        ),
                      ),
                    ]),
            ),
          ],
        );
      },
    );
  }
}

class _FileRow extends StatelessWidget {
  const _FileRow(this.app, this.file);
  final FluxApp app;
  final ConvertFile file;

  List<MenuEntry> _menu(BuildContext context) => [
        MenuAction('Modifier les étiquettes…', LucideIcons.tags, canEditTags(file.path) && file.probe != null ? () => unawaited(editTags(context, app, [file.path])) : null),
        MenuAction('Ouvrir le dossier', LucideIcons.folderOpen, () => unawaited(app.reveal(file.path))),
        const MenuSeparator(),
        MenuAction('Retirer de la liste', LucideIcons.x, () => app.convert.remove(file)),
      ];

  @override
  Widget build(BuildContext context) {
    final p = file.probe, refusal = app.convert.refusal(file);
    final info = p == null
        ? null
        : [
            if (p.durationSec != null) clock(p.durationSec!),
            if (p.hasVideo) [p.videoCodec!.toUpperCase(), if (p.height != null) '${p.height}p'].join(' '),
            if (p.hasAudio) p.audioCodec!.toUpperCase(),
            bytes(file.bytes),
          ].join(' · ');
    return ContextMenuRegion(
      entries: () => _menu(context),
      child: FluxCard(
        padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
        child: Row(children: [
          Icon(refusal != null ? LucideIcons.triangleAlert : (p?.hasVideo ?? false) ? LucideIcons.film : LucideIcons.music, size: 19, color: refusal != null ? context.c.danger : context.c.body),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(file.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.t.strong.copyWith(fontSize: 14.5)),
              if (refusal != null) Text(refusal, style: context.t.small.copyWith(color: context.c.danger)) else if (info != null) Text(info, style: context.t.meta) else const Padding(padding: EdgeInsets.only(top: 5), child: Skeleton(width: 180, height: 11)),
            ]),
          ),
          MenuButton(entries: () => _menu(context)),
          FluxIconButton(LucideIcons.x, tooltip: 'Retirer de la liste', onPressed: () => app.convert.remove(file)),
        ]),
      ),
    );
  }
}
