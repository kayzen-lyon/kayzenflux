import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flux_core/flux_core.dart';

import '../../services/system.dart';
import '../../state/app.dart';
import '../dialogs/tag_editor.dart';
import '../dialogs/transcript.dart';
import '../format.dart';
import '../kit/controls.dart';
import '../kit/dialog.dart';
import '../kit/field.dart';
import '../kit/menu.dart';
import '../kit/theme.dart';
import '../widgets.dart';

enum _Filter { all, video, audio, favorites }

class LibraryPage extends ConsumerStatefulWidget {
  const LibraryPage({super.key});
  @override
  ConsumerState<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends ConsumerState<LibraryPage> {
  // Conservés quand on change de page.
  static _Filter _filter = _Filter.all;
  static LibrarySort _sort = LibrarySort.newest;
  static final _query = TextEditingController();
  final _selected = <String>{};

  List<LibraryItem> _visible(List<LibraryItem> all) => filterLibrary(all,
      query: _query.text, audio: switch (_filter) { _Filter.audio => true, _Filter.video => false, _ => null }, favorites: _filter == _Filter.favorites, sort: _sort);

  Future<void> _export(FluxApp app) => app.guard(() async {
        final now = DateTime.now().toIso8601String().substring(0, 10);
        final to = await getSaveLocation(suggestedName: 'kayzen-flux-bibliotheque-$now.json', acceptedTypeGroups: const [XTypeGroup(label: 'JSON', extensions: ['json'])]);
        if (to == null) return;
        await File(to.path).writeAsString(const JsonEncoder.withIndent('  ').convert(app.library.export()));
        app.toasts.success('Bibliothèque exportée.', action: 'Ouvrir le dossier', onAction: () => app.reveal(to.path));
      });

  void _toggle(LibraryItem i) => setState(() => _selected.contains(i.id) ? _selected.remove(i.id) : _selected.add(i.id));

  @override
  Widget build(BuildContext context) {
    final app = ref.read(appProvider), all = ref.watch(libraryProvider);
    final items = _visible(all), total = all.fold<int>(0, (s, i) => s + i.sizeBytes);
    _selected.retainAll(all.map((i) => i.id));
    final picked = [for (final i in items) if (_selected.contains(i.id)) i];
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () => setState(_selected.clear),
        if (picked.isNotEmpty) const SingleActivator(LogicalKeyboardKey.delete): () => unawaited(app.removeItems(picked)),
        // Les claviers de Mac n'ont souvent que cette touche.
        if (Sys.mac && picked.isNotEmpty) const SingleActivator(LogicalKeyboardKey.backspace): () => unawaited(app.removeItems(picked)),
      },
      child: Stack(children: [
        PageBody(
          title: 'Bibliothèque',
          lead: all.isEmpty ? 'Vos fichiers, sur cet ordinateur.' : '${plural(all.length, 'fichier', 'fichiers')} · ${bytes(total)}',
          actions: [
            if (all.isNotEmpty)
              MenuButton(
                entries: () => [
                  MenuAction('Ouvrir le dossier', LucideIcons.folderOpen, () => unawaited(app.openDownloads())),
                  MenuAction('Exporter la liste (JSON)…', LucideIcons.fileJson, () => unawaited(_export(app))),
                  MenuAction('Tout sélectionner', LucideIcons.listChecks, () => setState(() => _selected.addAll(items.map((i) => i.id)))),
                  const MenuSeparator(),
                  MenuAction('Vider la bibliothèque…', LucideIcons.trash2, () async {
                    final before = app.library.items.value;
                    if (await confirm(context, title: 'Vider la bibliothèque ?', text: 'La liste sera vidée. Les fichiers restent sur le disque.', yes: 'Vider la liste', danger: true) == true) {
                      await app.library.clear();
                      app.toasts.show('Bibliothèque vidée.', action: 'Annuler', onAction: () => unawaited(app.library.restore(before)));
                    }
                  }, danger: true),
                ],
              ),
          ],
          slivers: [
            if (all.isEmpty)
              SliverToBoxAdapter(
                child: EmptyState(
                  icon: LucideIcons.libraryBig,
                  title: 'Votre bibliothèque est vide',
                  text: 'Les fichiers téléchargés apparaîtront ici, prêts à être lus hors connexion.',
                  action: FluxButton.primary('Télécharger un premier fichier', icon: LucideIcons.download, onPressed: () => app.go(AppPage.home)),
                ),
              )
            else ...[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 20),
                  child: Wrap(spacing: 12, runSpacing: 10, alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    Segmented<_Filter>(
                      label: 'Filtrer la bibliothèque',
                      value: _filter,
                      options: const [(_Filter.all, 'Tout', null), (_Filter.video, 'Vidéo', LucideIcons.film), (_Filter.audio, 'Audio', LucideIcons.music), (_Filter.favorites, 'Favoris', LucideIcons.heart)],
                      onChanged: (f) => setState(() => _filter = f),
                    ),
                    Wrap(spacing: 10, runSpacing: 10, children: [
                      SizedBox(
                        width: 270,
                        child: FluxField(
                          controller: _query,
                          icon: LucideIcons.search,
                          placeholder: 'Titre, auteur, site…',
                          onChanged: (_) => setState(() {}),
                          suffix: _query.text.isEmpty ? null : FluxIconButton(LucideIcons.x, tooltip: 'Effacer', size: 14, box: 30, onPressed: () => setState(_query.clear)),
                        ),
                      ),
                      Select<LibrarySort>(value: _sort, options: [for (final s in LibrarySort.values) (s, s.label)], onChanged: (s) => setState(() => _sort = s)),
                    ]),
                  ]),
                ),
              ),
              if (items.isEmpty)
                SliverToBoxAdapter(
                  child: EmptyState(
                    icon: LucideIcons.searchX,
                    title: 'Aucun résultat',
                    text: 'Aucun fichier ne correspond à ce filtre ou à cette recherche.',
                    action: FluxButton('Tout afficher', onPressed: () => setState(() {
                          _query.clear();
                          _filter = _Filter.all;
                        })),
                  ),
                )
              else
                SliverLayoutBuilder(
                  builder: (context, box) {
                    final columns = (box.crossAxisExtent / 250).floor().clamp(1, 5);
                    final width = (box.crossAxisExtent - 18.0 * (columns - 1)) / columns;
                    final text = MediaQuery.textScalerOf(context).scale(74);
                    return SliverGrid.builder(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: columns, crossAxisSpacing: 18, mainAxisSpacing: 20, mainAxisExtent: width * 9 / 16 + text + 8),
                      itemCount: items.length,
                      findChildIndexCallback: (key) {
                        final i = items.indexWhere((x) => x.id == (key as ValueKey<String>).value);
                        return i < 0 ? null : i;
                      },
                      itemBuilder: (_, i) => _LibraryCard(
                        key: ValueKey(items[i].id),
                        item: items[i],
                        selected: _selected.contains(items[i].id),
                        selecting: _selected.isNotEmpty,
                        onOpen: () {
                          final keys = HardwareKeyboard.instance;
                          if ((Sys.mac ? keys.isMetaPressed : keys.isControlPressed) || _selected.isNotEmpty) return _toggle(items[i]);
                          final list = items[i].isAudio ? [for (final x in items) if (x.isAudio) x] : [items[i]];
                          app.play(items[i], list: list);
                        },
                        onSelect: () => _toggle(items[i]),
                        menu: () => _selected.contains(items[i].id) && picked.length > 1 ? _groupMenu(app, picked) : itemMenu(context, app, items[i], onSelect: () => _toggle(items[i])),
                      ),
                    );
                  },
                ),
            ],
          ],
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 16,
          child: AnimatedSwitcher(duration: context.motion(Motion.base), child: picked.isEmpty ? const SizedBox.shrink() : Center(child: _selection(app, picked))),
        ),
      ]),
    );
  }

  List<MenuEntry> _groupMenu(FluxApp app, List<LibraryItem> picked) {
    final audio = picked.every((i) => canEditTags(i.filePath));
    return [
      MenuTitle('${picked.length} fichiers sélectionnés'),
      MenuAction('Lire', LucideIcons.play, () => app.play(picked.first, list: picked)),
      MenuAction('Ajouter à la file d’écoute', LucideIcons.listPlus, () => _toQueue(app, picked)),
      MenuAction('Modifier les étiquettes…', LucideIcons.tags, audio ? () => unawaited(editTags(context, app, [for (final i in picked) i.filePath])) : null),
      const MenuSeparator(),
      MenuAction('Retirer de la bibliothèque', LucideIcons.eraser, () => unawaited(app.removeItems(picked)), shortcut: 'Suppr'),
      MenuAction('Supprimer les fichiers…', LucideIcons.trash2, () => unawaited(confirmDelete(context, app, picked)), danger: true),
    ];
  }

  Widget _selection(FluxApp app, List<LibraryItem> picked) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        padding: const EdgeInsets.fromLTRB(18, 7, 7, 7),
        decoration: BoxDecoration(color: context.c.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: context.c.hairline), boxShadow: [BoxShadow(color: context.c.shadow, blurRadius: 28, offset: const Offset(0, 10))]),
        child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 6, children: [
          Text(plural(picked.length, 'sélectionné', 'sélectionnés'), style: context.t.label),
          const SizedBox(width: 8),
          MenuButton(icon: LucideIcons.zap, tooltip: 'Actions sur la sélection', entries: () => _groupMenu(app, picked)),
          FluxIconButton(LucideIcons.tags, tooltip: 'Modifier les étiquettes', onPressed: picked.every((i) => canEditTags(i.filePath)) ? () => editTags(context, app, [for (final i in picked) i.filePath]) : null),
          FluxIconButton(LucideIcons.trash2, tooltip: 'Supprimer les fichiers', danger: true, onPressed: () => confirmDelete(context, app, picked)),
          FluxIconButton(LucideIcons.x, tooltip: 'Désélectionner (Échap)', onPressed: () => setState(_selected.clear)),
        ]),
      );
}

void _toQueue(FluxApp app, List<LibraryItem> items, {bool next = false}) {
  if (app.player.current.value == null) return app.play(items.first, list: items);
  app.player.enqueue(items, next: next);
  app.toasts.show(next ? 'Sera lu ensuite.' : 'Ajouté à la file d’écoute.');
}

Future<void> confirmDelete(BuildContext context, FluxApp app, List<LibraryItem> items) async {
  final ok = await confirm(
    context,
    title: items.length == 1 ? 'Supprimer ce fichier ?' : 'Supprimer ${items.length} fichiers ?',
    text: '${items.length == 1 ? '« ${items.single.fileName} » sera effacé' : 'Ils seront effacés'} définitivement du disque, sans passer par la corbeille.',
    yes: 'Supprimer définitivement',
    danger: true,
  );
  if (ok == true) await app.deleteFiles(items);
}

List<MenuEntry> itemMenu(BuildContext context, FluxApp app, LibraryItem item, {VoidCallback? onSelect}) {
  final seen = app.playback.marks.value.containsKey(item.id);
  return [
    MenuAction('Lire', LucideIcons.play, () => app.play(item)),
    MenuAction('Lire ensuite', LucideIcons.listStart, () => _toQueue(app, [item], next: true)),
    MenuAction('Ajouter à la file d’écoute', LucideIcons.listPlus, () => _toQueue(app, [item])),
    const MenuSeparator(),
    MenuAction(item.favorite ? 'Retirer des favoris' : 'Ajouter aux favoris', item.favorite ? LucideIcons.heartOff : LucideIcons.heart, () => app.library.update(item.id, (i) => i.copyWith(favorite: !i.favorite))),
    if (onSelect != null) MenuAction('Sélectionner', LucideIcons.squareCheck, onSelect, shortcut: 'Ctrl + clic'),
    if (seen) MenuAction('Oublier la position de lecture', LucideIcons.history, () => app.playback.forget(item.id)),
    const MenuSeparator(),
    if (canEditTags(item.filePath)) MenuAction('Modifier les étiquettes…', LucideIcons.tags, () => unawaited(editTags(context, app, [item.filePath]))),
    MenuAction('Convertir…', LucideIcons.arrowLeftRight, () {
      app.go(AppPage.convert);
      unawaited(app.convert.add([item.filePath]));
    }),
    if (item.transcriptPath != null)
      MenuAction('Lire la transcription', LucideIcons.fileText, () => unawaited(openTranscript(context, app, item)))
    else
      MenuAction('Transcrire sur cet ordinateur', LucideIcons.fileText, () => transcribe(app, item)),
    if (item.summaryPath != null)
      MenuAction('Lire le résumé', LucideIcons.sparkles, () => unawaited(openTranscript(context, app, item, summary: true)))
    else if (item.transcriptPath != null)
      MenuAction('Résumer…', LucideIcons.sparkles, () => unawaited(openTranscript(context, app, item))),
    const MenuSeparator(),
    MenuAction('Ouvrir avec le lecteur habituel', LucideIcons.externalLink, () => unawaited(app.openFile(item.filePath))),
    MenuAction('Ouvrir le dossier', LucideIcons.folderOpen, () => unawaited(app.reveal(item.filePath))),
    if (item.sourceUrl.startsWith('http')) MenuAction('Copier l’adresse d’origine', LucideIcons.link, () => unawaited(app.copy(item.sourceUrl, 'Adresse copiée.'))),
    const MenuSeparator(),
    MenuAction('Retirer de la bibliothèque', LucideIcons.eraser, () => unawaited(app.removeItems([item])), shortcut: 'Suppr'),
    MenuAction('Supprimer le fichier…', LucideIcons.trash2, () => unawaited(confirmDelete(context, app, [item])), danger: true),
  ];
}

void transcribe(FluxApp app, LibraryItem item) => unawaited(app.guard(() async {
      if (!app.whisper.status.value.ready) {
        app.toasts.show('Installez d’abord le moteur et un modèle de transcription.', action: 'Paramètres', onAction: () => app.go(AppPage.settings));
        return;
      }
      app.queue.transcribe(item);
      app.toasts.show('Transcription lancée.', action: 'Voir', onAction: () => app.go(AppPage.downloads));
    }));

class _LibraryCard extends ConsumerWidget {
  const _LibraryCard({super.key, required this.item, required this.selected, required this.selecting, required this.onOpen, required this.onSelect, required this.menu});
  final LibraryItem item;
  final bool selected, selecting;
  final VoidCallback onOpen, onSelect;
  final List<MenuEntry> Function() menu;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c, app = ref.read(appProvider);
    final playing = ref.watch(playingItemProvider.select((p) => p?.id == item.id));
    ref.watch(marksProvider.select((m) => m[item.id]));
    final progress = app.playback.progress(item.id), seen = app.playback.isSeen(item.id);
    return ContextMenuRegion(
      entries: menu,
      child: Pressable(
        onPressed: onOpen,
        label: '${selecting ? 'Sélectionner' : 'Lire'} ${item.title}',
        selected: selected,
        radius: BorderRadius.circular(14),
        builder: (context, s) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: AnimatedContainer(
              duration: context.motion(Motion.base),
              foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: selected || playing ? Border.all(color: c.primary, width: 2.5) : Border.all(color: c.hairline.withValues(alpha: 0.6))),
              child: Thumb(
                url: item.thumbnail,
                audio: item.isAudio,
                radius: 14,
                child: Stack(children: [
                  Positioned.fill(child: AnimatedOpacity(opacity: s.hover ? 1 : 0, duration: context.motion(Motion.fast), child: const ColoredBox(color: Color(0x5C0A121E)))),
                  if (!selecting)
                    Center(
                      child: AnimatedScale(
                        scale: s.hover ? 1 : 0.8,
                        duration: context.motion(Motion.base),
                        curve: Motion.curve,
                        child: AnimatedOpacity(
                          opacity: s.hover ? 1 : 0,
                          duration: context.motion(Motion.fast),
                          child: Container(width: 48, height: 48, decoration: BoxDecoration(color: c.primary, shape: BoxShape.circle), child: Icon(LucideIcons.play, size: 21, color: c.onPrimary)),
                        ),
                      ),
                    ),
                  if (selecting || s.hover)
                    Positioned(
                      left: 8,
                      top: 8,
                      child: GestureDetector(
                        onTap: onSelect,
                        child: Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(color: selected ? c.primary : const Color(0xB30A121E), borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.white.withValues(alpha: 0.8), width: 1.3)),
                          child: selected ? Icon(LucideIcons.check, size: 16, color: c.onPrimary) : null,
                        ),
                      ),
                    ),
                  Positioned(
                    right: 8,
                    bottom: 10,
                    child: Row(children: [
                      if (seen) const _Pill('Vu', icon: LucideIcons.check),
                      if (item.durationSec != null) Padding(padding: const EdgeInsets.only(left: 5), child: _Pill(clock(item.durationSec!))),
                    ]),
                  ),
                  if (item.favorite) Positioned(right: 9, top: 9, child: Icon(Icons.favorite_rounded, size: 18, color: c.gold, shadows: const [Shadow(blurRadius: 6)])),
                  if (progress > 0 && !seen) Positioned(left: 0, right: 0, bottom: 0, child: ProgressLine(value: progress, height: 4)),
                ]),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.t.strong.copyWith(fontSize: 14, color: playing ? c.primary : null)),
                  Text([item.author, item.site].nonNulls.where((v) => v.isNotEmpty).firstOrNull ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: context.t.meta),
                  Text([item.formatLabel, if (item.sizeBytes > 0) bytes(item.sizeBytes), relative(item.createdAt)].join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: context.t.meta),
                ]),
              ),
              MenuButton(entries: menu, icon: LucideIcons.ellipsisVertical),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.text, {this.icon});
  final String text;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(color: const Color(0xCC0A121E), borderRadius: BorderRadius.circular(6)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 11, color: Colors.white), const SizedBox(width: 3)],
          Text(text, style: context.t.meta.copyWith(fontSize: 11.5, color: Colors.white).tabular),
        ]),
      );
}
