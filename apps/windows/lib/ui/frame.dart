import 'dart:async';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flux_core/flux_core.dart';

import '../services/engine_service.dart';
import '../services/system.dart';
import '../state/app.dart';
import 'dialogs/help.dart';
import 'kit/controls.dart';
import 'kit/dialog.dart';
import 'kit/menu.dart';
import 'kit/theme.dart';
import 'pages/about_page.dart';
import 'pages/convert_page.dart';
import 'pages/downloads_page.dart';
import 'pages/home_page.dart';
import 'pages/library_page.dart';
import 'pages/settings_page.dart';
import 'pages/subscriptions_page.dart';
import 'player/player_bar.dart';
import 'player/video_stage.dart';
import 'title_bar.dart';
import 'toast_stack.dart';
import 'update_banner.dart';

const pageIcons = {
  AppPage.home: LucideIcons.house,
  AppPage.downloads: LucideIcons.arrowDownToLine,
  AppPage.library: LucideIcons.libraryBig,
  AppPage.convert: LucideIcons.arrowLeftRight,
  AppPage.subscriptions: LucideIcons.rss,
  AppPage.settings: LucideIcons.slidersHorizontal,
  AppPage.about: LucideIcons.info,
};
final _pageKeys = {
  LogicalKeyboardKey.keyH: AppPage.home,
  LogicalKeyboardKey.keyD: AppPage.downloads,
  LogicalKeyboardKey.keyB: AppPage.library,
  LogicalKeyboardKey.keyC: AppPage.convert,
  LogicalKeyboardKey.keyA: AppPage.subscriptions,
  LogicalKeyboardKey.keyS: AppPage.settings,
  LogicalKeyboardKey.keyI: AppPage.about,
};
const pageShortcuts = {
  AppPage.home: 'G puis H', AppPage.downloads: 'G puis D', AppPage.library: 'G puis B', AppPage.convert: 'G puis C', AppPage.subscriptions: 'G puis A', AppPage.settings: 'G puis S', AppPage.about: 'G puis I',
};

/// Cadre de l'application : barre latérale, page, lecteur, messages et raccourcis.
class AppFrame extends ConsumerStatefulWidget {
  const AppFrame({super.key});
  @override
  ConsumerState<AppFrame> createState() => _AppFrameState();
}

class _AppFrameState extends ConsumerState<AppFrame> {
  late final FluxApp app = ref.read(appProvider);
  DateTime? _g;
  bool _dropping = false;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_key);
    app.askClose = _askClose;
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_key);
    super.dispose();
  }

  Future<CloseAction?> _askClose() async {
    var remember = false;
    final answer = await showFluxDialog<CloseAction>(
      context,
      (context) => StatefulBuilder(
        builder: (context, set) => DialogBody(
          title: 'Des tâches sont en cours',
          icon: LucideIcons.arrowDownToLine,
          actions: [
            FluxButton('Quitter', onPressed: () => Navigator.of(context).pop(CloseAction.quit)),
            FluxButton.primary('Continuer en arrière-plan', autofocus: true, onPressed: () => Navigator.of(context).pop(CloseAction.background)),
          ],
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('KAYZEN Flux peut continuer ${Sys.background}. Si vous quittez, les téléchargements reprendront au prochain démarrage.', style: context.t.base.copyWith(color: context.c.body)),
            const SizedBox(height: 10),
            ToggleRow(label: 'Retenir mon choix', hint: 'Modifiable dans Paramètres.', value: remember, inset: 0, onChanged: (v) => set(() => remember = v)),
          ]),
        ),
      ),
    );
    if (answer != null && remember) await app.settings.patch({'closeAction': answer.name});
    return answer;
  }

  bool get _typing => FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<EditableText>() != null;
  bool get _covered => !(ModalRoute.of(context)?.isCurrent ?? true);

  bool _key(KeyEvent e) {
    if (e is! KeyDownEvent || !mounted || _covered) return false;
    final k = HardwareKeyboard.instance, key = e.logicalKey;
    if ((Sys.mac ? k.isMetaPressed : k.isControlPressed) && !k.isAltPressed) {
      if (key == LogicalKeyboardKey.keyK) {
        app.go(AppPage.home);
        app.home.focus.requestFocus();
        return true;
      }
      if (key == LogicalKeyboardKey.keyV && !_typing) {
        unawaited(app.pasteAndAnalyze());
        return true;
      }
      if (key == LogicalKeyboardKey.comma) {
        app.go(AppPage.settings);
        return true;
      }
      return false;
    }
    if (key == LogicalKeyboardKey.f11 && app.player.expanded.value) {
      unawaited(app.player.setFullscreen(!app.player.fullscreen.value));
      return true;
    }
    if (key == LogicalKeyboardKey.escape && app.player.expanded.value) {
      app.player.fullscreen.value ? unawaited(app.player.setFullscreen(false)) : app.player.expanded.value = false;
      return true;
    }
    if (_typing || k.isAltPressed || k.isMetaPressed) return false;
    final page = _pageKeys[key];
    if (_g != null && DateTime.now().difference(_g!) < const Duration(milliseconds: 1200) && page != null) {
      _g = null;
      app.go(page);
      return true;
    }
    _g = null;
    if (key == LogicalKeyboardKey.keyG) {
      _g = DateTime.now();
      return true;
    }
    if (e.character == '?') {
      showShortcuts(context);
      return true;
    }
    if (app.player.current.value == null) return false;
    // Espace garde son rôle normal quand un bouton a le focus au clavier.
    final onButton = key == LogicalKeyboardKey.space && FocusManager.instance.highlightMode == FocusHighlightMode.traditional && FocusManager.instance.primaryFocus is! FocusScopeNode;
    switch (key) {
      case LogicalKeyboardKey.space when !onButton:
      case LogicalKeyboardKey.keyK:
        unawaited(app.player.toggle());
      case LogicalKeyboardKey.keyJ:
        unawaited(app.player.skip(-10));
      case LogicalKeyboardKey.keyL:
        unawaited(app.player.skip(10));
      case LogicalKeyboardKey.keyM:
        unawaited(app.player.toggleMute());
      case LogicalKeyboardKey.keyN when app.player.hasNext:
        unawaited(app.player.next());
      case LogicalKeyboardKey.keyF when app.player.current.value?.isAudio == false:
        app.player.expanded.value = true;
        unawaited(app.player.setFullscreen(!app.player.fullscreen.value));
      default:
        return false;
    }
    return true;
  }

  Widget _pageOf(AppPage p) => switch (p) {
        AppPage.home => const HomePage(),
        AppPage.downloads => const DownloadsPage(),
        AppPage.library => const LibraryPage(),
        AppPage.convert => const ConvertPage(),
        AppPage.subscriptions => const SubscriptionsPage(),
        AppPage.settings => const SettingsPage(),
        AppPage.about => const AboutPage(),
      };

  @override
  Widget build(BuildContext context) {
    final page = ref.watch(pageProvider), c = context.c;
    return ListenableBuilder(
      listenable: Listenable.merge([app.player.expanded, app.player.fullscreen]),
      builder: (context, _) {
        final stage = app.player.expanded.value, full = app.player.fullscreen.value;
        if (full) return const Scaffold(backgroundColor: Colors.black, body: VideoStage());
        return Scaffold(
          backgroundColor: c.bg,
          body: DropTarget(
            enable: !_covered,
            onDragEntered: (_) => setState(() => _dropping = true),
            onDragExited: (_) => setState(() => _dropping = false),
            onDragDone: (d) {
              setState(() => _dropping = false);
              app.dropFiles([for (final f in d.files) f.path]);
            },
            child: LayoutBuilder(
              builder: (context, box) => Stack(children: [
                Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Sidebar(page: page, compact: box.maxWidth < 960),
                  Expanded(
                    child: Column(children: [
                      Expanded(
                        child: Stack(children: [
                          Column(children: [
                            TitleBar(shell: app.shell, actions: const [_HelpButton(), _ThemeButton()]),
                            const UpdateBanner(),
                            Expanded(
                              child: AnimatedSwitcher(
                                duration: context.motion(Motion.base),
                                switchInCurve: Motion.curve,
                                switchOutCurve: Curves.easeIn,
                                layoutBuilder: (current, previous) => Stack(fit: StackFit.expand, children: [...previous, ?current]),
                                transitionBuilder: (child, a) => FadeTransition(opacity: a, child: SlideTransition(position: Tween(begin: const Offset(0, 0.012), end: Offset.zero).animate(a), child: child)),
                                child: KeyedSubtree(key: ValueKey(page), child: _pageOf(page)),
                              ),
                            ),
                          ]),
                          if (stage) const Positioned.fill(child: VideoStage()),
                          const Positioned(right: 20, bottom: 18, left: 20, child: Align(alignment: Alignment.bottomRight, child: ToastStack())),
                        ]),
                      ),
                      const PlayerBar(),
                    ]),
                  ),
                ]),
                if (Sys.windows) Positioned(top: 0, left: 0, right: 0, child: TopResizeEdge(shell: app.shell)),
                if (_dropping) const Positioned.fill(child: _DropOverlay()),
              ]),
            ),
          ),
        );
      },
    );
  }
}

class _DropOverlay extends StatelessWidget {
  const _DropOverlay();
  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: ColoredBox(
          color: context.c.bg.withValues(alpha: 0.86),
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: DecoratedBox(
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), border: Border.all(color: context.c.primary, width: 2.5), color: context.c.primarySoft.withValues(alpha: 0.5)),
              child: Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(LucideIcons.fileDown, size: 46, color: context.c.primary),
                  const SizedBox(height: 14),
                  Text('Déposez pour convertir', style: context.t.h2),
                  Text('Vidéo, musique, ou liste d’abonnements (CSV, JSON, OPML)', style: context.t.small),
                ]),
              ),
            ),
          ),
        ),
      );
}

class _ThemeButton extends ConsumerWidget {
  const _ThemeButton();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return FluxIconButton(dark ? LucideIcons.sun : LucideIcons.moon, tooltip: dark ? 'Mode clair' : 'Mode sombre', box: 32, size: 16, onPressed: () => ref.read(appProvider).settings.patch({'theme': dark ? 'light' : 'dark'}));
  }
}

class _HelpButton extends ConsumerWidget {
  const _HelpButton();
  @override
  Widget build(BuildContext context, WidgetRef ref) => MenuButton(icon: LucideIcons.circleQuestionMark, tooltip: 'Aide', entries: () => helpMenu(context, ref.read(appProvider)));
}

extension on EngineState {
  String get label => switch (this) {
        EngineState.checking => 'Préparation du moteur…',
        EngineState.ready => 'Moteur local prêt',
        EngineState.missing => 'Moteur absent',
        EngineState.modified => 'Moteur modifié',
        EngineState.failed => 'Moteur indisponible',
      };
  Color color(FluxColors c) => switch (this) { EngineState.checking => c.gold, EngineState.ready => const Color(0xFF5CC98A), _ => const Color(0xFFF2877B) };
}

/// Navigation marine : complète, ou réduite aux icônes dans une fenêtre étroite.
class Sidebar extends ConsumerWidget {
  const Sidebar({super.key, required this.page, required this.compact});
  final AppPage page;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final app = ref.read(appProvider), c = context.c;
    final jobs = ref.watch(jobsProvider.select((l) => l.where((j) => j.phase.isActive || j.phase == JobPhase.queued).length));
    final news = ref.watch(feedProvider.select((l) => l.where((f) => !f.hidden && !f.queued && DateTime.now().difference(f.foundAt).inHours < 24).length));
    final engine = ref.watch(engineProvider);
    return AnimatedContainer(
      duration: context.motion(Motion.base),
      curve: Motion.curve,
      width: compact ? 66 : 246,
      color: c.rail,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        WindowDragArea(
          shell: app.shell,
          child: SizedBox(
            // Sous macOS, les boutons de fenêtre du système occupent le haut de la colonne.
            height: Sys.mac ? 104 : 84,
            child: ClipRect(
              child: OverflowBox(
                alignment: Alignment.centerLeft,
                minWidth: 0,
                maxWidth: 246,
                child: Padding(
                  padding: EdgeInsets.only(left: compact ? 17 : 22, top: Sys.mac ? 32 : 8),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Image.asset('assets/images/flux-mark-light.png', height: 32, width: 32, fit: BoxFit.contain, filterQuality: FilterQuality.medium, excludeFromSemantics: true),
                    if (!compact) ...[
                      const SizedBox(width: 11),
                      Text.rich(
                        TextSpan(children: [const TextSpan(text: 'KAYZEN '), TextSpan(text: 'Flux', style: TextStyle(color: c.gold))]),
                        style: context.t.h3.copyWith(color: c.railInk),
                      ),
                    ],
                  ]),
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: ListView(padding: EdgeInsets.symmetric(horizontal: compact ? 9 : 12), children: [
            for (final p in AppPage.values)
              _NavItem(
                page: p,
                active: p == page,
                compact: compact,
                badge: p == AppPage.downloads ? jobs : p == AppPage.subscriptions ? news : 0,
                onTap: () => app.go(p),
                menu: () => _menu(app, p),
              ),
          ]),
        ),
        if (!compact)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 2),
            child: Pressable(
              onPressed: () => unawaited(app.shell.open(makerUrl)),
              tooltip: 'Ouvrir www.kayzen-lyon.com',
              focusColor: c.railInk,
              builder: (context, s) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                child: Text('Réalisé par KAYZEN, Lyon', style: context.t.meta.copyWith(color: s.hover ? c.railInk : c.railMuted, decoration: s.hover ? TextDecoration.underline : null, decorationColor: c.railInk)),
              ),
            ),
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(compact ? 0 : 22, compact ? 10 : 4, compact ? 0 : 16, 18),
          child: Tooltip(
            message: 'Le téléchargement et la conversion se font sur cet ordinateur.',
            child: Row(mainAxisAlignment: compact ? MainAxisAlignment.center : MainAxisAlignment.start, children: [
              Container(width: 8, height: 8, decoration: BoxDecoration(shape: BoxShape.circle, color: engine.state.color(c))),
              if (!compact) ...[
                const SizedBox(width: 10),
                Expanded(child: Text(engine.state.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.t.meta.copyWith(color: c.railMuted))),
              ],
            ]),
          ),
        ),
      ]),
    );
  }

  List<MenuEntry> _menu(FluxApp app, AppPage p) => [
        MenuAction('Aller à cette page', pageIcons[p], () => app.go(p), shortcut: pageShortcuts[p]),
        ...switch (p) {
          AppPage.home => [const MenuSeparator(), MenuAction('Coller et analyser', LucideIcons.clipboardPaste, () => unawaited(app.pasteAndAnalyze()), shortcut: 'Ctrl + V')],
          AppPage.downloads => [
              const MenuSeparator(),
              MenuAction('Tout mettre en pause', LucideIcons.pause, app.queue.jobs.value.any((j) => j.canPause) ? app.queue.pauseAll : null),
              MenuAction('Tout reprendre', LucideIcons.play, app.queue.jobs.value.any((j) => j.phase == JobPhase.paused) ? app.queue.resumeAll : null),
              MenuAction('Effacer les tâches terminées', LucideIcons.eraser, app.queue.jobs.value.any((j) => j.phase.isFinished) ? app.queue.clearFinished : null),
              const MenuSeparator(),
              MenuAction('Ouvrir le dossier', LucideIcons.folderOpen, () => unawaited(app.openDownloads())),
            ],
          AppPage.library => [const MenuSeparator(), MenuAction('Ouvrir le dossier', LucideIcons.folderOpen, () => unawaited(app.openDownloads()))],
          AppPage.convert => [const MenuSeparator(), MenuAction('Choisir des fichiers…', LucideIcons.filePlus, () => unawaited(pickFiles(app)))],
          AppPage.subscriptions => [
              const MenuSeparator(),
              MenuAction('Vérifier maintenant', LucideIcons.refreshCw, app.subscriptions.items.value.any((s) => s.isActive) ? () => unawaited(checkAll(app)) : null),
            ],
          AppPage.settings => const <MenuEntry>[],
          AppPage.about => [
              const MenuSeparator(),
              MenuAction('Rechercher une mise à jour', LucideIcons.refreshCw, () {
                app.go(p);
                unawaited(app.updates.check());
              }),
              MenuAction('Visiter www.kayzen-lyon.com', LucideIcons.globe, () => unawaited(app.shell.open(makerUrl))),
              MenuAction('Laisser un avis Google', LucideIcons.star, () => unawaited(app.shell.open(reviewUrl))),
            ],
        },
      ];
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.page, required this.active, required this.compact, required this.badge, required this.onTap, required this.menu});
  final AppPage page;
  final bool active, compact;
  final int badge;
  final VoidCallback onTap;
  final List<MenuEntry> Function() menu;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: ContextMenuRegion(
        entries: menu,
        child: Pressable(
          onPressed: onTap,
          selected: active,
          tooltip: compact ? page.label : null,
          label: badge > 0 ? '${page.label}, $badge' : page.label,
          focusColor: c.railInk,
          radius: BorderRadius.circular(11),
          builder: (context, s) => AnimatedContainer(
            duration: context.motion(Motion.base),
            height: 44,
            padding: EdgeInsets.symmetric(horizontal: compact ? 0 : 13),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(11), color: active ? Colors.white.withValues(alpha: 0.11) : Colors.white.withValues(alpha: s.hover ? 0.05 : 0)),
            child: Stack(alignment: Alignment.centerLeft, children: [
              if (!compact)
                Positioned(
                  left: -13,
                  child: AnimatedContainer(
                    duration: context.motion(Motion.slow),
                    curve: Motion.curve,
                    width: 3.5,
                    height: active ? 20 : 0,
                    decoration: BoxDecoration(color: c.gold, borderRadius: const BorderRadius.horizontal(right: Radius.circular(3))),
                  ),
                ),
              Row(mainAxisAlignment: compact ? MainAxisAlignment.center : MainAxisAlignment.start, children: [
                Badge(
                  isLabelVisible: compact && badge > 0,
                  backgroundColor: c.gold,
                  smallSize: 8,
                  child: Icon(pageIcons[page], size: 19, color: active || s.hover ? c.railInk : c.railMuted),
                ),
                if (!compact) ...[
                  const SizedBox(width: 13),
                  Expanded(child: Text(page.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.t.nav.copyWith(color: active || s.hover ? c.railInk : c.railMuted))),
                  if (badge > 0)
                    Container(
                      constraints: const BoxConstraints(minWidth: 22),
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                      decoration: BoxDecoration(color: c.gold, borderRadius: BorderRadius.circular(10)),
                      child: Text('$badge', textAlign: TextAlign.center, style: context.t.meta.copyWith(fontSize: 11.5, color: const Color(0xFF14233A), fontWeight: FontWeight.w700).tabular),
                    ),
                ],
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}
