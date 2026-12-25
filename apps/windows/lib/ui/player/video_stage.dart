import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../../state/app.dart';
import '../kit/controls.dart';
import '../kit/menu.dart';
import '../kit/theme.dart';
import '../title_bar.dart';
import 'player_bar.dart';

/// Vidéo en grand. En plein écran, les commandes s'effacent quand la souris ne bouge plus.
class VideoStage extends ConsumerStatefulWidget {
  const VideoStage({super.key});
  @override
  ConsumerState<VideoStage> createState() => _VideoStageState();
}

class _VideoStageState extends ConsumerState<VideoStage> {
  bool _visible = true;
  Timer? _hide;

  @override
  void initState() {
    super.initState();
    _arm();
  }

  void _arm() {
    _hide?.cancel();
    _hide = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _visible = false);
    });
  }

  void _wake() {
    if (!_visible) setState(() => _visible = true);
    _arm();
  }

  @override
  void dispose() {
    _hide?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = ref.read(appProvider), player = app.player, item = ref.watch(playingItemProvider), full = player.fullscreen.value;
    if (item == null || player.video == null) return const ColoredBox(color: Colors.black);
    final shown = _visible || !player.playing.value;
    return ColoredBox(
      color: const Color(0xFF05090F),
      child: MouseRegion(
        cursor: shown ? SystemMouseCursors.basic : SystemMouseCursors.none,
        onHover: (_) => _wake(),
        child: Stack(children: [
          Positioned.fill(
            child: GestureDetector(
              onTap: player.toggle,
              onDoubleTap: () => player.setFullscreen(!full),
              onSecondaryTapUp: (d) => showFluxMenu(context, d.globalPosition, [
                MenuAction(player.playing.value ? 'Pause' : 'Lire', player.playing.value ? LucideIcons.pause : LucideIcons.play, player.toggle, shortcut: 'Espace'),
                MenuAction(full ? 'Quitter le plein écran' : 'Plein écran', full ? LucideIcons.minimize : LucideIcons.maximize, () => player.setFullscreen(!full), shortcut: 'F'),
                if (!full) MenuAction('Réduire dans la barre', LucideIcons.pictureInPicture2, () => player.expanded.value = false, shortcut: 'Échap'),
                const MenuSeparator(),
                MenuAction('Ouvrir le dossier', LucideIcons.folderOpen, () async {
                  await player.setFullscreen(false);
                  await app.reveal(item.filePath);
                }),
                MenuAction('Fermer la vidéo', LucideIcons.x, player.stop, danger: true),
              ]),
              child: Video(controller: player.video!, controls: NoVideoControls, fill: Colors.transparent, pauseUponEnteringBackgroundMode: false),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: _Fade(
              shown: shown || !full,
              child: DecoratedBox(
                decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xB3000000), Color(0x00000000)])),
                child: full
                    ? Padding(padding: const EdgeInsets.fromLTRB(24, 18, 24, 34), child: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.t.h3.copyWith(color: Colors.white)))
                    : TitleBar(
                        shell: app.shell,
                        dark: true,
                        leading: Row(children: [
                          const SizedBox(width: 10),
                          FluxIconButton(LucideIcons.chevronDown, tooltip: 'Réduire dans la barre (Échap)', color: Colors.white, onPressed: () => player.expanded.value = false),
                          const SizedBox(width: 8),
                          Expanded(child: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.t.strong.copyWith(color: Colors.white))),
                        ]),
                      ),
              ),
            ),
          ),
          if (full)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: _Fade(
                shown: shown,
                child: DecoratedBox(
                  decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: [Color(0xCC000000), Color(0x00000000)])),
                  child: Padding(padding: const EdgeInsets.fromLTRB(24, 46, 24, 20), child: PlayerControls(player: player, item: item, onVideo: true)),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

class _Fade extends StatelessWidget {
  const _Fade({required this.shown, required this.child});
  final bool shown;
  final Widget child;
  @override
  Widget build(BuildContext context) => IgnorePointer(ignoring: !shown, child: AnimatedOpacity(opacity: shown ? 1 : 0, duration: context.motion(Motion.slow), child: child));
}
