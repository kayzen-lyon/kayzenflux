import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flux_core/flux_core.dart';

import '../../state/app.dart';
import '../format.dart';
import '../kit/controls.dart';
import '../kit/dialog.dart';
import '../kit/field.dart';
import '../kit/menu.dart';
import '../kit/theme.dart';
import '../widgets.dart';

Future<void> checkAll(FluxApp app) async {
  var found = 0, failed = 0;
  for (final s in app.subscriptions.items.value.where((s) => s.isActive).toList()) {
    try {
      found += await app.subscriptions.check(s.id);
    } catch (_) {
      failed++;
    }
  }
  app.toasts.show([found == 0 ? 'Aucune nouveauté.' : '${plural(found, 'nouveauté trouvée', 'nouveautés trouvées')}.', if (failed > 0) '${plural(failed, 'chaîne n’a pas répondu', 'chaînes n’ont pas répondu')}.'].join(' '));
}

class SubscriptionsPage extends ConsumerStatefulWidget {
  const SubscriptionsPage({super.key});
  @override
  ConsumerState<SubscriptionsPage> createState() => _SubscriptionsPageState();
}

class _SubscriptionsPageState extends ConsumerState<SubscriptionsPage> {
  static bool _news = true;
  static String _channel = '';
  static bool _hidden = false;
  late final FluxApp app = ref.read(appProvider);
  final _filter = TextEditingController();

  @override
  void initState() {
    super.initState();
    app.pendingImport.addListener(_pending);
    WidgetsBinding.instance.addPostFrameCallback((_) => _pending());
  }

  @override
  void dispose() {
    app.pendingImport.removeListener(_pending);
    _filter.dispose();
    super.dispose();
  }

  void _pending() {
    final path = app.pendingImport.value;
    if (path == null || !mounted) return;
    app.pendingImport.value = null;
    unawaited(_import(path));
  }

  Future<void> _pickImport() async {
    final f = await openFile(acceptedTypeGroups: const [XTypeGroup(label: 'Listes d’abonnements', extensions: ['csv', 'json', 'opml', 'xml'])]);
    if (f != null) await _import(f.path);
  }

  Future<void> _import(String path) => app.guard(() async {
        final file = File(path);
        if (await file.length() > 10 * 1024 * 1024) throw const FluxException('import', 'Ce fichier dépasse 10 Mo : ce n’est sans doute pas une liste d’abonnements.');
        final ImportPreview preview;
        try {
          preview = parseSubscriptionImport(await file.readAsString(), existing: app.subscriptions.items.value.map((s) => s.url));
        } on FluxException {
          rethrow;
        } catch (_) {
          throw const FluxException('import', 'Fichier non reconnu. Formats acceptés : CSV Google Takeout, JSON NewPipe et OPML.');
        }
        if (!mounted) return;
        final n = preview.items.length;
        final ok = await showFluxDialog<bool>(
          context,
          width: 560,
          (context) => DialogBody(
            title: n == 0 ? 'Rien de nouveau à importer' : 'Importer ${plural(n, 'chaîne', 'chaînes')} ?',
            icon: LucideIcons.fileInput,
            actions: [
              FluxButton(n == 0 ? 'Fermer' : 'Annuler', onPressed: () => Navigator.of(context).pop(false)),
              if (n > 0) FluxButton.primary('Importer', autofocus: true, onPressed: () => Navigator.of(context).pop(true)),
            ],
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Les chaînes seront suivies sans téléchargement automatique : vous choisirez dans Nouveautés.', style: context.t.small),
              if (preview.duplicates > 0 || preview.invalid > 0)
                Text([if (preview.duplicates > 0) '${plural(preview.duplicates, 'doublon ignoré', 'doublons ignorés')}.', if (preview.invalid > 0) '${plural(preview.invalid, 'ligne illisible', 'lignes illisibles')}.'].join(' '), style: context.t.small),
              const SizedBox(height: 12),
              if (n > 0)
                Container(
                  constraints: const BoxConstraints(maxHeight: 260),
                  decoration: BoxDecoration(color: context.c.surface.withValues(alpha: 0.5), borderRadius: BorderRadius.circular(12)),
                  child: ListView.builder(shrinkWrap: true, padding: const EdgeInsets.all(12), itemCount: n, itemBuilder: (context, i) => Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Text(preview.items[i].title, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.t.small.copyWith(color: context.c.ink)))),
                ),
            ]),
          ),
        );
        if (ok != true) return;
        final added = await app.subscriptions.import(preview.items);
        app.toasts.success('${plural(added, 'chaîne importée', 'chaînes importées')}. Première vérification en cours.');
      });

  Future<void> _export(bool opml) => app.guard(() async {
        final list = [for (final s in app.subscriptions.items.value) ImportedSubscription(s.url, s.title)];
        final ext = opml ? 'opml' : 'json';
        final to = await getSaveLocation(suggestedName: 'kayzen-flux-abonnements.$ext', acceptedTypeGroups: [XTypeGroup(label: ext.toUpperCase(), extensions: [ext])]);
        if (to == null) return;
        await File(to.path).writeAsString(opml ? exportOpml(list) : exportSubscriptionsJson(list));
        app.toasts.success('Abonnements exportés.', action: 'Ouvrir le dossier', onAction: () => app.reveal(to.path));
      });

  @override
  Widget build(BuildContext context) {
    final subs = ref.watch(subscriptionsProvider), feed = ref.watch(feedProvider), checking = ref.watch(checkingProvider);
    if (!subs.any((s) => s.id == _channel)) _channel = '';
    final news = [for (final f in feed) if ((_channel.isEmpty || f.subscriptionId == _channel) && (_hidden || !f.hidden)) f]..sort((a, b) => b.date.compareTo(a.date));
    return PageBody(
      title: 'Abonnements',
      lead: subs.isEmpty ? 'Suivez une chaîne, une playlist ou un podcast, sans compte.' : '${plural(subs.length, 'abonnement', 'abonnements')} · vérifiés tant que KAYZEN Flux est ouvert',
      actions: [
        if (subs.isNotEmpty) FluxButton('Vérifier', small: true, icon: LucideIcons.refreshCw, busy: checking.isNotEmpty, onPressed: () => checkAll(app)),
        MenuButton(
          entries: () => [
            MenuAction('Importer une liste…', LucideIcons.fileInput, () => unawaited(_pickImport()), hint: 'Google Takeout, NewPipe, OPML'),
            MenuAction('Exporter en OPML…', LucideIcons.fileOutput, subs.isEmpty ? null : () => unawaited(_export(true))),
            MenuAction('Exporter en JSON…', LucideIcons.fileJson, subs.isEmpty ? null : () => unawaited(_export(false))),
          ],
        ),
        FluxButton.primary('S’abonner', small: true, icon: LucideIcons.plus, onPressed: () => showFluxDialog(context, width: 600, (_) => _AddDialog(app))),
      ],
      slivers: [
        if (subs.isEmpty)
          SliverToBoxAdapter(
            child: EmptyState(
              icon: LucideIcons.rss,
              title: 'Aucun abonnement',
              text: 'Ajoutez l’adresse d’une chaîne ou d’un podcast, ou importez votre liste existante (Google Takeout, NewPipe, OPML).',
              action: Wrap(spacing: 10, runSpacing: 8, alignment: WrapAlignment.center, children: [
                FluxButton.primary('Ajouter une adresse', icon: LucideIcons.plus, onPressed: () => showFluxDialog(context, width: 600, (_) => _AddDialog(app))),
                FluxButton('Importer une liste', icon: LucideIcons.fileInput, onPressed: _pickImport),
              ]),
            ),
          )
        else ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Wrap(alignment: WrapAlignment.spaceBetween, spacing: 12, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Segmented<bool>(label: 'Affichage', value: _news, options: const [(true, 'Nouveautés', LucideIcons.sparkle), (false, 'Mes abonnements', LucideIcons.rss)], onChanged: (v) => setState(() => _news = v)),
                if (_news)
                  Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    Select<String>(value: _channel, options: [('', 'Toutes les chaînes'), for (final s in subs.where((s) => s.follow || feed.any((f) => f.subscriptionId == s.id))) (s.id, s.title)], onChanged: (v) => setState(() => _channel = v)),
                    if (feed.any((f) => f.hidden)) FluxIconButton(_hidden ? LucideIcons.eye : LucideIcons.eyeOff, tooltip: _hidden ? 'Cacher les éléments masqués' : 'Montrer les éléments masqués', active: _hidden, onPressed: () => setState(() => _hidden = !_hidden)),
                  ])
                else if (subs.length > 8)
                  SizedBox(width: 260, child: FluxField(controller: _filter, icon: LucideIcons.search, placeholder: 'Rechercher une chaîne', onChanged: (_) => setState(() {}))),
              ]),
            ),
          ),
          if (_news)
            if (news.isEmpty)
              const SliverToBoxAdapter(child: EmptyState(icon: LucideIcons.inbox, title: 'Rien de nouveau', text: 'Les publications des chaînes en « Suivre seulement » apparaîtront ici. Celles en téléchargement automatique vont directement dans la file.'))
            else
              SliverList.builder(itemCount: news.length, itemBuilder: (_, i) => Padding(key: ValueKey('${news[i].subscriptionId}|${news[i].entry.id}'), padding: const EdgeInsets.only(bottom: 8), child: _NewsRow(app, news[i])))
          else
            Builder(
              builder: (context) {
                final list = [for (final s in subs) if (matchesSearch(_filter.text, [s.title, s.url])) s];
                return SliverList.builder(itemCount: list.length, itemBuilder: (_, i) => Padding(key: ValueKey(list[i].id), padding: const EdgeInsets.only(bottom: 10), child: _SubRow(app, list[i], checking.contains(list[i].id))));
              },
            ),
        ],
      ],
    );
  }
}

class _NewsRow extends StatelessWidget {
  const _NewsRow(this.app, this.item);
  final FluxApp app;
  final FeedItem item;

  List<MenuEntry> _menu() => [
        MenuAction('Télécharger', LucideIcons.download, () => app.downloadNews(item)),
        MenuAction('Choisir le format…', LucideIcons.slidersHorizontal, () => app.openLink(item.entry.url)),
        const MenuSeparator(),
        MenuAction('Ouvrir la page', LucideIcons.externalLink, () => unawaited(app.shell.open(item.entry.url))),
        MenuAction('Copier l’adresse', LucideIcons.link, () => unawaited(app.copy(item.entry.url, 'Adresse copiée.'))),
        const MenuSeparator(),
        MenuAction(item.hidden ? 'Réafficher' : 'Masquer', item.hidden ? LucideIcons.eye : LucideIcons.eyeOff, _hide),
      ];

  void _hide() {
    unawaited(app.subscriptions.markFeed(item, hidden: !item.hidden));
    if (!item.hidden) app.toasts.show('Masqué.', action: 'Annuler', onAction: () => unawaited(app.subscriptions.markFeed(item, hidden: false)));
  }

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 700;
    return ContextMenuRegion(
      entries: _menu,
      child: Opacity(
        opacity: item.hidden ? 0.55 : 1,
        child: FluxCard(
          padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
          child: Row(children: [
            Thumb(url: item.entry.thumbnail, width: narrow ? 80 : 124, height: narrow ? 46 : 70),
            const SizedBox(width: 15),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(item.entry.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.t.strong),
                const SizedBox(height: 2),
                Text('${item.channel} · ${item.entry.published == null ? 'repéré ${relative(item.foundAt)}' : relative(item.entry.published!)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: context.t.meta),
              ]),
            ),
            const SizedBox(width: 10),
            if (item.queued) const Tag('Ajouté', icon: LucideIcons.check) else narrow ? FluxIconButton(LucideIcons.download, tooltip: 'Télécharger', onPressed: () => app.downloadNews(item)) : FluxButton('Télécharger', small: true, icon: LucideIcons.download, onPressed: () => app.downloadNews(item)),
            if (!narrow) FluxIconButton(item.hidden ? LucideIcons.eye : LucideIcons.eyeOff, tooltip: item.hidden ? 'Réafficher' : 'Masquer', onPressed: _hide),
            MenuButton(entries: _menu),
          ]),
        ),
      ),
    );
  }
}

enum _Mode { auto, follow, paused }

class _SubRow extends StatelessWidget {
  const _SubRow(this.app, this.sub, this.checking);
  final FluxApp app;
  final Subscription sub;
  final bool checking;

  _Mode get _mode => sub.enabled ? _Mode.auto : sub.follow ? _Mode.follow : _Mode.paused;

  Future<void> _check() => app.guard(() async {
        final n = await app.subscriptions.check(sub.id);
        app.toasts.show(n == 0 ? 'Aucune nouveauté.' : '${plural(n, 'nouveauté', 'nouveautés')} pour « ${sub.title} ».');
      });

  Future<void> _remove() async {
    await app.subscriptions.remove(sub.id);
    app.toasts.show('Désabonné de « ${sub.title} ».', action: 'Annuler', onAction: () => unawaited(app.subscriptions.restore(sub)));
  }

  void _set(_Mode m) => unawaited(app.subscriptions.update(sub.id, enabled: m == _Mode.auto, follow: m == _Mode.follow));

  List<MenuEntry> _menu() => [
        MenuAction('Vérifier maintenant', LucideIcons.refreshCw, checking ? null : () => unawaited(_check())),
        MenuAction('Ouvrir la page', LucideIcons.externalLink, () => unawaited(app.shell.open(sub.url))),
        MenuAction('Copier l’adresse', LucideIcons.link, () => unawaited(app.copy(sub.url, 'Adresse copiée.'))),
        const MenuSeparator(),
        MenuAction('Télécharger automatiquement', LucideIcons.download, () => _set(_Mode.auto), checked: _mode == _Mode.auto),
        MenuAction('Suivre seulement', LucideIcons.eye, () => _set(_Mode.follow), checked: _mode == _Mode.follow),
        MenuAction('Suspendre', LucideIcons.pause, () => _set(_Mode.paused), checked: _mode == _Mode.paused),
        const MenuSeparator(),
        MenuAction('Se désabonner', LucideIcons.trash2, () => unawaited(_remove()), danger: true),
      ];

  @override
  Widget build(BuildContext context) => ContextMenuRegion(
        entries: _menu,
        child: FluxCard(
          padding: const EdgeInsets.fromLTRB(18, 13, 10, 13),
          child: Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 14, runSpacing: 10, children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(sub.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.t.strong),
                if (sub.lastError != null)
                  Text(sub.lastError!, style: context.t.small.copyWith(color: context.c.danger))
                else
                  Text(checking ? 'Vérification…' : sub.lastCheck == null ? 'Jamais vérifié' : 'Vérifié ${relative(sub.lastCheck!)}', style: context.t.meta),
              ]),
            ),
            Row(mainAxisSize: MainAxisSize.min, children: [
              Flexible(child: Select<_Mode>(value: _mode, options: const [(_Mode.auto, 'Téléchargement auto'), (_Mode.follow, 'Suivre seulement'), (_Mode.paused, 'Suspendu')], onChanged: _set)),
              const SizedBox(width: 8),
              if (_mode == _Mode.auto) ...[
                Flexible(child: Select<Preset>(value: sub.preset, options: [for (final p in Preset.values) (p, p.short)], onChanged: (p) => app.subscriptions.update(sub.id, preset: p))),
                const SizedBox(width: 8),
              ],
              Flexible(child: Select<int>(value: sub.intervalHours, options: [for (final h in subscriptionIntervals) (h, h == 1 ? 'Chaque heure' : 'Toutes les $h h')], onChanged: (h) => app.subscriptions.update(sub.id, intervalHours: h))),
              MenuButton(entries: _menu),
            ]),
          ]),
        ),
      );
}

class _AddDialog extends StatefulWidget {
  const _AddDialog(this.app);
  final FluxApp app;
  @override
  State<_AddDialog> createState() => _AddDialogState();
}

class _AddDialogState extends State<_AddDialog> {
  final _url = TextEditingController();
  late Preset _preset = widget.app.settings.value.preset;
  int _hours = 6, _latest = 0;
  bool _follow = true, _busy = false;
  String? _error;

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    if (_busy || _url.text.trim().isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final s = await widget.app.subscriptions.add(_url.text, preset: _preset, intervalHours: _hours, latest: _latest, follow: _follow);
      if (mounted) Navigator.of(context).pop();
      widget.app.toasts.success('Abonné à « ${s.title} ».');
    } on FluxException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Impossible de lire cette adresse.');
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => DialogBody(
        title: 'Nouvel abonnement',
        icon: LucideIcons.rss,
        actions: [
          FluxButton('Annuler', onPressed: () => Navigator.of(context).pop()),
          FluxButton.primary(_busy ? 'Lecture de la chaîne…' : 'S’abonner', busy: _busy, onPressed: _add),
        ],
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          FluxField(controller: _url, label: 'Adresse de la chaîne, de la playlist ou du flux RSS', placeholder: 'https://…', autofocus: true, error: _error, onSubmitted: (_) => _add()),
          const SizedBox(height: 18),
          Segmented<bool>(label: 'Mode', value: _follow, options: const [(true, 'Suivre seulement', LucideIcons.eye), (false, 'Télécharger automatiquement', LucideIcons.download)], onChanged: (v) => setState(() => _follow = v)),
          const SizedBox(height: 7),
          Text(_follow ? 'Les publications s’affichent dans Nouveautés ; vous choisissez lesquelles télécharger.' : 'Chaque nouvelle publication est ajoutée à la file.', style: context.t.small),
          const SizedBox(height: 18),
          Wrap(spacing: 14, runSpacing: 14, children: [
            Select<Preset>(label: 'Format', width: 170, value: _preset, options: [for (final p in Preset.values) (p, p.short)], onChanged: (v) => setState(() => _preset = v)),
            Select<int>(label: 'Vérifier', width: 170, value: _hours, options: [for (final h in subscriptionIntervals) (h, h == 1 ? 'Chaque heure' : 'Toutes les $h h')], onChanged: (v) => setState(() => _hours = v)),
            if (!_follow)
              Select<int>(label: 'Télécharger tout de suite', width: 190, value: _latest, options: [for (final n in const [0, 1, 3, 5, 10]) (n, n == 0 ? 'Aucun' : n == 1 ? 'Le dernier' : 'Les $n derniers')], onChanged: (v) => setState(() => _latest = v)),
          ]),
        ]),
      );
}
