import 'dart:async';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flux_core/flux_core.dart';

import '../../services/engine_service.dart';
import '../../state/app.dart';
import '../dialogs/help.dart';
import '../format.dart';
import '../kit/controls.dart';
import '../kit/dialog.dart';
import '../kit/field.dart';
import '../kit/menu.dart';
import '../kit/theme.dart';
import '../widgets.dart';

enum _Section {
  downloads('Téléchargement', LucideIcons.download),
  speed('Débit et file', LucideIcons.gauge),
  subtitles('Sous-titres', LucideIcons.captions),
  sponsor('SponsorBlock', LucideIcons.scissors),
  behaviour('Windows', LucideIcons.appWindow),
  transcription('Transcription', LucideIcons.fileText),
  engine('Moteur', LucideIcons.cpu),
  updates('Mises à jour', LucideIcons.refreshCw),
  about('Confidentialité et aide', LucideIcons.shieldCheck);

  const _Section(this.label, this.icon);
  final String label;
  final IconData icon;
}

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});
  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  static _Section _section = _Section.downloads;
  late final FluxApp app = ref.read(appProvider);
  late final _langs = TextEditingController(text: app.settings.value.subLangs.join(', '));

  @override
  void dispose() {
    _langs.dispose();
    super.dispose();
  }

  void _set(String key, Object? value) => unawaited(app.settings.patch({key: value}));

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsProvider);
    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth > 860;
        final body = AnimatedSwitcher(
          duration: context.motion(Motion.base),
          layoutBuilder: (current, previous) => Stack(alignment: Alignment.topLeft, children: [...previous, ?current]),
          child: FluxCard(
            key: ValueKey(_section),
            padding: const EdgeInsets.fromLTRB(14, 20, 14, 18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(padding: const EdgeInsets.fromLTRB(10, 0, 10, 14), child: Semantics(header: true, child: Text(_section.label, style: context.t.h2))),
              ..._content(s),
            ]),
          ),
        );
        return PageBody(
          title: 'Paramètres',
          lead: 'Appliqués aussitôt et enregistrés sur cet ordinateur.',
          slivers: [
            SliverToBoxAdapter(
              child: wide
                  ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      SizedBox(width: 226, child: Column(children: [for (final x in _Section.values) _tab(x)])),
                      const SizedBox(width: 26),
                      Expanded(child: body),
                    ])
                  : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Select<_Section>(value: _section, width: double.infinity, options: [for (final x in _Section.values) (x, x.label)], onChanged: (x) => setState(() => _section = x)),
                      const SizedBox(height: 16),
                      body,
                    ]),
            ),
          ],
        );
      },
    );
  }

  Widget _tab(_Section x) => Padding(
        padding: const EdgeInsets.only(bottom: 3),
        child: Pressable(
          onPressed: () => setState(() => _section = x),
          selected: x == _section,
          builder: (context, st) => AnimatedContainer(
            duration: context.motion(Motion.base),
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
            decoration: BoxDecoration(borderRadius: Radii.control, color: x == _section ? context.c.primarySoft : (st.hover ? context.c.surface : context.c.surface.withValues(alpha: 0))),
            child: Row(children: [
              Icon(x.icon, size: 17, color: x == _section ? context.c.primary : context.c.body),
              const SizedBox(width: 12),
              Expanded(child: Text(x.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.t.nav.copyWith(fontSize: 14.5))),
            ]),
          ),
        ),
      );

  Widget _pad(Widget child, {double top = 8, double bottom = 8}) => Padding(padding: EdgeInsets.fromLTRB(10, top, 10, bottom), child: child);
  Widget _note(String text) => _pad(Text(text, style: context.t.small), top: 2);
  Widget get _line => Container(height: 1, margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 10), color: context.c.hairline);
  Widget _toggle(String key, bool value, String label, [String? hint]) => ToggleRow(label: label, hint: hint, value: value, onChanged: (v) => _set(key, v));

  List<Widget> _content(Settings s) => switch (_section) {
        _Section.downloads => [
            _pad(Text('Dossier de destination', style: context.t.label), top: 0, bottom: 5),
            _pad(
              Container(
                padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
                decoration: BoxDecoration(borderRadius: Radii.control, border: Border.all(color: context.c.hairline)),
                child: Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 10, runSpacing: 6, children: [
                  ConstrainedBox(constraints: const BoxConstraints(maxWidth: 400), child: Tooltip(message: s.downloadDir, child: Text(shortPath(s.downloadDir), maxLines: 1, overflow: TextOverflow.ellipsis, style: context.t.base.copyWith(fontSize: 14)))),
                  Wrap(spacing: 6, children: [
                    FluxButton('Changer…', small: true, onPressed: () => app.guard(() async {
                          final dir = await getDirectoryPath(initialDirectory: s.downloadDir, confirmButtonText: 'Choisir ce dossier');
                          if (dir != null) await app.settings.patch({'downloadDir': dir});
                        })),
                    FluxIconButton(LucideIcons.folderOpen, tooltip: 'Ouvrir', box: 34, onPressed: app.openDownloads),
                  ]),
                ]),
              ),
              top: 0,
            ),
            _pad(
              Wrap(spacing: 16, runSpacing: 14, children: [
                Select<Preset>(label: 'Format proposé', width: 230, value: s.preset, options: [for (final p in Preset.values) (p, p.label)], onChanged: (v) => _set('preset', v.id)),
                Select<FilenameTemplate>(label: 'Nom des fichiers', width: 230, value: s.filenameTemplate, options: [for (final t in FilenameTemplate.values) (t, t.label)], onChanged: (v) => _set('filenameTemplate', v.id)),
                Select<VideoContainer>(label: 'Conteneur vidéo', width: 230, value: s.container, options: [for (final c in VideoContainer.values) (c, c.label)], onChanged: (v) => _set('container', v.name)),
                Select<VideoCodec>(label: 'Codec vidéo', width: 230, value: s.codec, options: [for (final c in VideoCodec.values) (c, c.label)], onChanged: (v) => _set('codec', v.name)),
              ]),
              top: 14,
            ),
            _line,
            _toggle('embedMetadata', s.embedMetadata, 'Métadonnées et pochette', 'Titre, artiste et vignette intégrés au fichier.'),
            _toggle('normalizeAudio', s.normalizeAudio, 'Normaliser le volume', 'Pour les formats audio : niveau homogène entre les morceaux (EBU R128, environ −16 LUFS).'),
            _toggle('transcript', s.transcript, 'Transcription automatique', 'Texte horodaté à partir des sous-titres, ou du son si la transcription locale est installée.'),
          ],
        _Section.speed => [
            _pad(
              Wrap(spacing: 16, runSpacing: 14, children: [
                Select<int>(label: 'Tâches en parallèle', width: 230, value: s.maxParallel, options: [for (var i = 1; i <= Limits.maxParallelJobs; i++) (i, '$i')], onChanged: (v) => _set('maxParallel', v)),
                Select<int>(label: 'Connexions par fichier', width: 230, value: s.fragments, options: [for (var i = 1; i <= Limits.maxFragments; i++) (i, i == 4 ? '4 (conseillé)' : '$i')], onChanged: (v) => _set('fragments', v)),
                Select<int>(label: 'Débit maximal', width: 230, value: s.limitRate, options: _rates(s.limitRate, none: true), onChanged: (v) => _set('limitRate', v)),
              ]),
              top: 0,
            ),
            _line,
            _toggle('scheduleOn', s.scheduleOn, 'Autre débit à certaines heures', 'Par exemple pour laisser la connexion libre en journée.'),
            if (s.scheduleOn)
              _pad(
                Wrap(spacing: 16, runSpacing: 14, children: [
                  Select<int>(label: 'De', width: 120, value: s.scheduleStart, options: _hours(s.scheduleStart), onChanged: (v) => _set('scheduleStart', v)),
                  Select<int>(label: 'À', width: 120, value: s.scheduleEnd, options: _hours(s.scheduleEnd), onChanged: (v) => _set('scheduleEnd', v)),
                  Select<int>(label: 'Débit pendant ces heures', width: 230, value: s.scheduleRate, options: _rates(s.scheduleRate), onChanged: (v) => _set('scheduleRate', v)),
                ]),
              ),
            _note('Un changement de débit s’applique aux tâches lancées ou reprises ensuite. Mettez en pause puis reprenez pour l’appliquer à une tâche en cours.'),
            _line,
            _toggle('resumeOnStart', s.resumeOnStart, 'Reprendre au démarrage', 'Relance les téléchargements interrompus par la fermeture.'),
          ],
        _Section.subtitles => [
            _toggle('subtitles', s.subtitles, 'Télécharger les sous-titres', 'Intégrés à la vidéo quand le format le permet.'),
            _pad(SizedBox(
              width: 360,
              child: FluxField(
                controller: _langs,
                label: 'Langues, par ordre de préférence',
                placeholder: 'fr, en',
                onChanged: (v) {
                  final list = parseLangs(v.split(RegExp(r'[,;\s]+')).where((l) => l.isNotEmpty).toList());
                  if (list != null) _set('subLangs', list);
                },
              ),
            )),
            _note('Codes courts : fr, en, es, de, it, pt, ar, ja…'),
            _toggle('autoSubs', s.autoSubs, 'Accepter les sous-titres automatiques', 'Générés par le site, parfois approximatifs.'),
            _toggle('subsAsFile', s.subsAsFile, 'Garder un fichier .srt à part'),
          ],
        _Section.sponsor => [
            _pad(SponsorChoice(
              mode: s.sponsorMode,
              categories: s.sponsorCategories.toSet(),
              onMode: (m) => _set('sponsorMode', m.name),
              onCategories: (v) => _set('sponsorCategories', [for (final c in SponsorCategory.values) if (v.contains(c)) c.name]),
            ), top: 0),
          ],
        _Section.behaviour => [
            _pad(
              Wrap(spacing: 16, runSpacing: 14, children: [
                Select<AppThemeMode>(label: 'Thème', width: 230, value: s.theme, options: [for (final t in AppThemeMode.values) (t, t.label)], onChanged: (v) => _set('theme', v.name)),
                Select<CloseAction>(label: 'Fermeture pendant une tâche', width: 250, value: s.closeAction, options: [for (final a in CloseAction.values) (a, a.label)], onChanged: (v) => _set('closeAction', v.name)),
              ]),
              top: 0,
            ),
            _note('« Continuer en arrière-plan » garde KAYZEN Flux près de l’horloge à chaque fermeture.'),
            _line,
            _toggle('notifyDone', s.notifyDone, 'Notification quand c’est terminé', 'Seulement si la fenêtre n’est pas au premier plan. Les fins rapprochées sont regroupées.'),
            _toggle('notifyError', s.notifyError, 'Notification en cas d’échec'),
            _toggle('taskbarProgress', s.taskbarProgress, 'Progression dans la barre des tâches'),
            _toggle('watchClipboard', s.watchClipboard, 'Proposer d’analyser les liens copiés', 'Lit le presse-papiers sur cet ordinateur uniquement. Rien n’est lancé sans votre clic.'),
          ],
        _Section.transcription => [_WhisperSettings(app: app)],
        _Section.engine => [_engine()],
        _Section.updates => [_updates(s)],
        _Section.about => [
            _note('KAYZEN Flux n’a ni compte, ni publicité, ni mesure d’audience. Vos fichiers et vos listes restent sur cet ordinateur.'),
            _pad(
              Wrap(spacing: 8, runSpacing: 8, children: [
                FluxButton('Effacer l’historique de lecture', small: true, icon: LucideIcons.history, onPressed: () async {
                  if (await confirm(context, title: 'Effacer l’historique de lecture ?', text: 'Les positions de reprise et les marques « Vu » seront effacées. Vos fichiers restent en place.', yes: 'Effacer', danger: true) == true) {
                    await app.playback.clear();
                    app.toasts.success('Historique de lecture effacé.');
                  }
                }),
                FluxButton('Copier le rapport technique', small: true, icon: LucideIcons.clipboardList, onPressed: () => app.copy(app.report(), 'Rapport copié, sans adresse ni nom de fichier.')),
              ]),
            ),
            _line,
            _pad(Text('Extension de navigateur', style: context.t.strong), bottom: 2),
            _note('Elle envoie la page ouverte vers KAYZEN Flux, qui prépare le téléchargement et attend votre accord.'),
            _pad(Align(alignment: Alignment.centerLeft, child: FluxButton('Installer l’extension', small: true, icon: LucideIcons.puzzle, onPressed: () => app.shell.open('$siteUrl/installer-extension/')))),
            _line,
            _pad(Wrap(spacing: 8, runSpacing: 8, children: [
              FluxButton('Raccourcis clavier', small: true, icon: LucideIcons.keyboard, onPressed: () => showShortcuts(context)),
              FluxButton('Licences', small: true, icon: LucideIcons.scale, onPressed: () => showLicences(context)),
              FluxButton('Code source', small: true, icon: LucideIcons.codeXml, onPressed: () => app.shell.open(repoUrl)),
              FluxButton('Écrire à KAYZEN', small: true, icon: LucideIcons.mail, onPressed: () => app.shell.open(contactUrl)),
            ])),
          ],
      };

  static List<(int, String)> _rates(int current, {bool none = false}) {
    const steps = [256, 512, 1024, 2048, 5120, 10240, 20480, 51200];
    return [if (none) (0, 'Sans limite'), for (final r in ({...steps, if (current > 0) current}.toList()..sort())) (r, speed(r * 1024.0))];
  }

  static List<(int, String)> _hours(int current) => [for (final m in ({for (var h = 0; h < 24; h++) h * 60, current}.toList()..sort())) (m, minutes(m))];

  Widget _engine() {
    final e = ref.watch(engineProvider);
    Widget fact(String name, String use, String? version) => _pad(
          Row(children: [
            Icon(version == null ? LucideIcons.circleX : LucideIcons.circleCheck, size: 18, color: version == null ? context.c.danger : context.c.ok),
            const SizedBox(width: 13),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(name, style: context.t.strong), Text(use, style: context.t.small)])),
            SelectableText(version ?? 'Absent', style: context.t.meta.tabular),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (e.state == EngineState.modified) _pad(const Notice('Un composant ne correspond pas à la version livrée. Réinstallez KAYZEN Flux.', danger: true, icon: LucideIcons.triangleAlert)),
      if (e.state == EngineState.missing) _pad(const Notice('Un composant est absent, peut-être retiré par un antivirus. Réinstallez KAYZEN Flux.', danger: true, icon: LucideIcons.triangleAlert)),
      if (e.state == EngineState.failed) ...[
        _pad(const Notice('Le moteur n’a pas pu être préparé. Un antivirus ou un autre programme retient peut-être un fichier.', danger: true, icon: LucideIcons.triangleAlert)),
        _pad(Align(alignment: Alignment.centerLeft, child: FluxButton.primary('Réessayer', icon: LucideIcons.rotateCw, onPressed: () => app.guard(app.startEngine)))),
      ],
      fact('yt-dlp', 'Télécharge. Se met à jour séparément de l’application.', e.ytdlp),
      fact('ffmpeg', 'Convertit, assemble et découpe.', e.ffmpeg),
      _pad(Align(
        alignment: Alignment.centerLeft,
        child: FluxButton('Mettre yt-dlp à jour', icon: LucideIcons.refreshCw, busy: e.updating, onPressed: () => app.guard(() async => app.toasts.success(await app.engine.update()))),
      )),
      _note('À essayer en premier quand un site ne répond plus : les sites changent souvent.'),
    ]);
  }

  Widget _updates(Settings s) {
    final u = ref.watch(updateProvider);
    final text = switch (u.status) {
      UpdateStatus.unavailable => 'Mises à jour désactivées dans cette version.',
      UpdateStatus.idle => 'Aucune vérification pour l’instant.',
      UpdateStatus.checking => 'Recherche en cours…',
      UpdateStatus.upToDate => 'KAYZEN Flux est à jour.',
      UpdateStatus.downloading => 'Téléchargement de la version ${u.version ?? ''}${u.percent == null ? '…' : ' : ${u.percent} %'}',
      UpdateStatus.downloaded => 'Version ${u.version ?? ''} prête à installer.',
      UpdateStatus.error => u.message ?? 'La recherche de mise à jour a échoué.',
    };
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _pad(Text('Version installée : $appVersion', style: context.t.strong), top: 0, bottom: 2),
      _note('$text${u.lastCheck == null ? '' : ' Dernière vérification : ${dateTime(u.lastCheck!)}.'}'),
      if (u.status == UpdateStatus.downloading) _pad(ProgressLine(value: u.percent == null ? null : u.percent! / 100)),
      _toggle('autoUpdate', s.autoUpdate ?? false, 'Rechercher automatiquement', 'Au démarrage puis toutes les 6 heures. Installation quand vous le décidez, aucun identifiant envoyé.'),
      _pad(Wrap(spacing: 8, runSpacing: 8, children: [
        if (u.status == UpdateStatus.downloaded)
          FluxButton.primary('Redémarrer et installer', icon: LucideIcons.refreshCw, onPressed: app.installUpdate)
        else
          FluxButton('Rechercher maintenant', icon: LucideIcons.refreshCw, busy: u.status == UpdateStatus.checking, onPressed: u.status == UpdateStatus.downloading || u.status == UpdateStatus.unavailable ? null : app.updates.check),
        FluxButton.ghost('Page de téléchargement', icon: LucideIcons.externalLink, onPressed: () => app.shell.open('$siteUrl/#telecharger')),
      ])),
    ]);
  }
}

class _WhisperSettings extends ConsumerWidget {
  const _WhisperSettings({required this.app});
  final FluxApp app;

  Future<void> _install(BuildContext context, String target, String label, WhisperAsset asset) async {
    final ok = await confirm(
      context,
      title: 'Télécharger « $label » ?',
      text: '${asset.exactSize ? '' : 'Environ '}${bytes(asset.bytes)}, depuis ${Uri.parse(asset.url).host}. L’empreinte SHA-256 est vérifiée, puis le fichier reste sur cet ordinateur.',
      yes: 'Télécharger',
      icon: LucideIcons.download,
    );
    if (ok == true) await app.guard(() => app.whisper.install(target));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = ref.watch(whisperProvider), s = ref.watch(settingsProvider), busy = w.installing;
    Widget row(String target, String title, String hint, WhisperAsset asset, bool installed) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: context.t.strong),
                Text('$hint ${asset.exactSize ? '' : 'Environ '}${bytes(asset.bytes)}.', style: context.t.small),
                if (busy?.target == target) ...[
                  const SizedBox(height: 8),
                  ProgressLine(value: busy!.total <= 0 ? null : busy.received / busy.total, label: 'Installation : $title'),
                  const SizedBox(height: 4),
                  Text(busy.step, style: context.t.meta),
                ],
              ]),
            ),
            const SizedBox(width: 14),
            if (busy?.target == target)
              FluxButton('Annuler', small: true, onPressed: app.whisper.cancelInstall)
            else if (installed) ...[
              Tag('Installé', icon: LucideIcons.check, color: context.c.ok),
              FluxIconButton(LucideIcons.trash2, tooltip: 'Désinstaller', danger: true, onPressed: () => app.guard(() => app.whisper.uninstall(target))),
            ] else
              FluxButton('Télécharger', small: true, icon: LucideIcons.download, onPressed: busy != null ? null : () => _install(context, target, title, asset)),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: Text('whisper.cpp transforme la parole en texte sur cet ordinateur. Rien n’est envoyé. Installez le moteur et un modèle.', style: context.t.small)),
      const SizedBox(height: 6),
      if (w.error != null) Padding(padding: const EdgeInsets.all(10), child: Notice(w.error!, danger: true, icon: LucideIcons.triangleAlert)),
      row('engine', 'Moteur whisper.cpp', 'Programme officiel, licence MIT.', whisperEngine, w.engine),
      for (final m in WhisperModel.values) row(m.name, 'Modèle ${m.label}', m.hint, m.asset, w.models.contains(m)),
      const SizedBox(height: 10),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Wrap(spacing: 16, runSpacing: 14, children: [
          Select<WhisperModel>(label: 'Modèle utilisé', width: 270, value: s.whisperModel, options: [for (final m in WhisperModel.values) (m, w.models.contains(m) ? m.label : '${m.label}, non installé')], onChanged: (v) => app.settings.patch({'whisperModel': v.name})),
          Select<String>(label: 'Langue parlée', width: 220, value: s.whisperLanguage, options: [for (final e in whisperLanguages.entries) (e.key, e.value)], onChanged: (v) => app.settings.patch({'whisperLanguage': v})),
        ]),
      ),
    ]);
  }
}
