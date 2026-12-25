import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flux_core/flux_core.dart';
import 'package:media_kit/media_kit.dart' show AudioTrack, SubtitleTrack;
import 'package:media_kit_video/media_kit_video.dart';

import '../../state/app.dart';
import '../../state/player_controller.dart';
import '../format.dart';
import '../kit/controls.dart';
import '../kit/dialog.dart';
import '../kit/menu.dart';
import '../kit/theme.dart';
import '../widgets.dart';

/// Lecteur ancré en bas, visible dès qu'un média est ouvert.
class PlayerBar extends ConsumerWidget {
  const PlayerBar({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = ref.watch(playingItemProvider), c = context.c;
    return AnimatedSize(
      duration: context.motion(Motion.slow),
      curve: Motion.curve,
      alignment: Alignment.topCenter,
      child: item == null
          ? const SizedBox(width: double.infinity)
          : Container(
              decoration: BoxDecoration(color: c.card, border: Border(top: BorderSide(color: c.hairline))),
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              child: PlayerControls(player: ref.read(appProvider).player, item: item),
            ),
    );
  }
}

/// Commandes communes à la barre et à la vidéo en grand.
class PlayerControls extends StatelessWidget {
  const PlayerControls({super.key, required this.player, required this.item, this.onVideo = false});
  final PlayerController player;
  final LibraryItem item;
  final bool onVideo;

  @override
  Widget build(BuildContext context) {
    final fg = onVideo ? Colors.white : null;
    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth > 760, tiny = box.maxWidth < 460;
        final main = Row(mainAxisSize: MainAxisSize.min, children: [
          if (!tiny) ValueListenableBuilder(valueListenable: player.queue, builder: (_, _, _) => FluxIconButton(LucideIcons.skipBack, tooltip: 'Précédent', color: fg, onPressed: player.previous)),
          FluxIconButton(LucideIcons.rotateCcw, tooltip: 'Reculer de 10 s (J)', color: fg, onPressed: () => player.skip(-10)),
          const SizedBox(width: 5),
          _PlayButton(player: player),
          const SizedBox(width: 5),
          FluxIconButton(LucideIcons.rotateCw, tooltip: 'Avancer de 10 s (L)', color: fg, onPressed: () => player.skip(10)),
          if (!tiny) ValueListenableBuilder(valueListenable: player.queue, builder: (_, _, _) => FluxIconButton(LucideIcons.skipForward, tooltip: 'Suivant (N)', color: fg, onPressed: player.hasNext ? player.next : null)),
        ]);
        final tools = Row(mainAxisSize: MainAxisSize.min, children: [
          if (wide) _Volume(player: player, color: fg),
          MenuButton(icon: LucideIcons.settings2, tooltip: 'Vitesse et pistes', color: fg, entries: () => [
            if (!onVideo && box.maxWidth <= 420) ...[MenuAction('File d’écoute', LucideIcons.listMusic, () => showQueue(context, player)), const MenuSeparator()],
            ..._options(player),
          ]),
          if (!onVideo && box.maxWidth > 420) FluxIconButton(LucideIcons.listMusic, tooltip: 'File d’écoute', onPressed: () => showQueue(context, player)),
          if (!item.isAudio && (onVideo || box.maxWidth > 420))
            ValueListenableBuilder(
              valueListenable: player.fullscreen,
              builder: (_, full, _) => FluxIconButton(full ? LucideIcons.minimize : LucideIcons.maximize, tooltip: full ? 'Quitter le plein écran (Échap)' : 'Plein écran (F)', color: fg, onPressed: () {
                player.expanded.value = true;
                unawaited(player.setFullscreen(!full));
              }),
            ),
          if (!onVideo) FluxIconButton(LucideIcons.x, tooltip: 'Fermer le lecteur', onPressed: player.stop),
        ]);
        return Column(mainAxisSize: MainAxisSize.min, children: [
          SeekBar(player: player, color: fg),
          Row(children: [
            Expanded(child: onVideo ? const SizedBox() : _NowPlaying(player: player, item: item)),
            main,
            Expanded(child: Align(alignment: Alignment.centerRight, child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight, child: tools))),
          ]),
        ]);
      },
    );
  }

  static List<MenuEntry> _options(PlayerController p) {
    final subs = p.tracks.value.subtitle.where((t) => t.id != 'auto' && t.id != 'no').toList();
    final audios = p.tracks.value.audio.where((t) => t.id != 'auto' && t.id != 'no').toList();
    String name(String? title, String? lang, int i) => [languages[lang?.split('-').first] ?? lang, title].nonNulls.where((s) => s.isNotEmpty).firstOrNull ?? 'Piste ${i + 1}';
    return [
      const MenuTitle('Vitesse'),
      for (final r in const [0.5, 0.75, 1.0, 1.25, 1.5, 2.0])
        MenuAction(r == 1 ? 'Normale' : '× ${'$r'.replaceFirst('.', ',').replaceFirst(RegExp(r',0$'), '')}', null, () => p.setRate(r), checked: p.rate.value == r),
      if (subs.isNotEmpty) ...[
        const MenuSeparator(),
        const MenuTitle('Sous-titres'),
        MenuAction('Désactivés', null, () => p.setSubtitle(SubtitleTrack.no()), checked: !subs.any((t) => t.id == p.track.value.subtitle.id)),
        for (final (i, t) in subs.indexed) MenuAction(name(t.title, t.language, i), null, () => p.setSubtitle(t), checked: t.id == p.track.value.subtitle.id),
      ],
      if (audios.length > 1) ...[
        const MenuSeparator(),
        const MenuTitle('Piste audio'),
        for (final (i, t) in audios.indexed) MenuAction(name(t.title, t.language, i), null, () => p.setAudio(AudioTrack(t.id, t.title, t.language)), checked: t.id == p.track.value.audio.id),
      ],
    ];
  }
}

class _NowPlaying extends StatelessWidget {
  const _NowPlaying({required this.player, required this.item});
  final PlayerController player;
  final LibraryItem item;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) => ValueListenableBuilder(
          valueListenable: player.expanded,
          builder: (context, expanded, _) => Row(children: [
            if (box.maxWidth > 90 && !(expanded && !item.isAudio))
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: item.isAudio
                    ? Thumb(url: item.thumbnail, audio: true, width: 46, height: 46)
                    : Pressable(
                        onPressed: () => player.expanded.value = true,
                        tooltip: 'Agrandir la vidéo',
                        builder: (context, s) => ClipRRect(
                          borderRadius: Radii.control,
                          child: SizedBox(width: 82, height: 46, child: player.video == null ? null : Video(controller: player.video!, controls: NoVideoControls, fit: BoxFit.cover, pauseUponEnteringBackgroundMode: false)),
                        ),
                      ),
              ),
            if (box.maxWidth > 150)
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.t.strong.copyWith(fontSize: 14)),
                  Text([item.author, item.formatLabel].nonNulls.join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: context.t.meta),
                ]),
              ),
          ]),
        ),
      );
}

class _PlayButton extends StatelessWidget {
  const _PlayButton({required this.player});
  final PlayerController player;
  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: player.playing,
        builder: (context, playing, _) => Pressable(
          onPressed: player.toggle,
          tooltip: playing ? 'Pause (Espace)' : 'Lire (Espace)',
          radius: BorderRadius.circular(22),
          builder: (context, s) => AnimatedScale(
            scale: s.down ? 0.93 : 1,
            duration: context.motion(Motion.fast),
            child: AnimatedContainer(
              duration: context.motion(Motion.fast),
              width: 42,
              height: 42,
              decoration: BoxDecoration(shape: BoxShape.circle, color: s.hover ? context.c.primaryHover : context.c.primary),
              child: AnimatedSwitcher(
                duration: context.motion(Motion.fast),
                transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
                child: Icon(playing ? LucideIcons.pause : LucideIcons.play, key: ValueKey(playing), size: 19, color: context.c.onPrimary),
              ),
            ),
          ),
        ),
      );
}

class SeekBar extends StatefulWidget {
  const SeekBar({super.key, required this.player, this.color});
  final PlayerController player;
  final Color? color;
  @override
  State<SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends State<SeekBar> {
  double? _drag;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([widget.player.position, widget.player.duration]),
        builder: (context, _) {
          final max = widget.player.duration.value.inMilliseconds.toDouble();
          final value = (_drag ?? widget.player.position.value.inMilliseconds.toDouble()).clamp(0.0, max <= 0 ? 1.0 : max);
          final style = context.t.meta.copyWith(color: widget.color).tabular;
          return Row(children: [
            SizedBox(width: 54, child: Text(clock(value / 1000), style: style)),
            Expanded(
              child: SizedBox(
                height: 24,
                child: ExcludeFocus(
                  child: Slider(
                    value: value,
                    max: max <= 0 ? 1 : max,
                    inactiveColor: widget.color?.withValues(alpha: 0.28),
                    semanticFormatterCallback: (v) => clock(v / 1000),
                    onChanged: max <= 0 ? null : (v) => setState(() => _drag = v),
                    onChangeEnd: (v) {
                      setState(() => _drag = null);
                      unawaited(widget.player.seek(Duration(milliseconds: v.round())));
                    },
                  ),
                ),
              ),
            ),
            SizedBox(width: 54, child: Text(time(widget.player.duration.value), textAlign: TextAlign.right, style: style)),
          ]);
        },
      );
}

class _Volume extends StatelessWidget {
  const _Volume({required this.player, this.color});
  final PlayerController player;
  final Color? color;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([player.volume, player.muted]),
        builder: (context, _) {
          final v = player.muted.value ? 0.0 : player.volume.value;
          return Row(mainAxisSize: MainAxisSize.min, children: [
            FluxIconButton(v == 0 ? LucideIcons.volumeX : v < 0.5 ? LucideIcons.volume1 : LucideIcons.volume2, tooltip: v == 0 ? 'Rétablir le son (M)' : 'Couper le son (M)', color: color, onPressed: player.toggleMute),
            SizedBox(
              width: 92,
              height: 30,
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(trackHeight: 3, thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5.5, elevation: 1), overlayShape: SliderComponentShape.noOverlay, inactiveTrackColor: color?.withValues(alpha: 0.28)),
                child: ExcludeFocus(child: Slider(value: v, onChanged: player.setVolume, semanticFormatterCallback: (v) => 'Volume ${(v * 100).round()} %')),
              ),
            ),
            const SizedBox(width: 4),
          ]);
        },
      );
}

/// File d'écoute réorganisable à la souris ou avec les flèches.
Future<void> showQueue(BuildContext context, PlayerController player) => showFluxDialog(
      context,
      width: 520,
      (context) => DialogBody(
        title: 'File d’écoute',
        icon: LucideIcons.listMusic,
        scroll: false,
        child: ListenableBuilder(
          listenable: Listenable.merge([player.queue, player.current]),
          builder: (context, _) {
            final items = player.queue.value;
            if (items.isEmpty) return Text('La file d’écoute est vide.', style: context.t.small);
            return ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 460),
              child: ReorderableListView.builder(
                shrinkWrap: true,
                buildDefaultDragHandles: false,
                itemCount: items.length,
                onReorderItem: player.reorder,
                proxyDecorator: (child, _, _) => Material(color: context.c.surface, borderRadius: Radii.control, elevation: 4, child: child),
                itemBuilder: (context, i) {
                  final item = items[i], on = item.id == player.current.value?.id;
                  return Padding(
                    key: ValueKey(item.id),
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(children: [
                      ReorderableDragStartListener(index: i, child: MouseRegion(cursor: SystemMouseCursors.grab, child: Padding(padding: const EdgeInsets.all(8), child: Icon(LucideIcons.gripVertical, size: 16, color: context.c.body)))),
                      Expanded(
                        child: Pressable(
                          onPressed: () => player.play(item),
                          selected: on,
                          builder: (context, s) => Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(color: on ? context.c.primarySoft : (s.hover ? context.c.surface : Colors.transparent), borderRadius: Radii.control),
                            child: Row(children: [
                              Icon(on ? LucideIcons.audioLines : (item.isAudio ? LucideIcons.music : LucideIcons.film), size: 16, color: on ? context.c.primary : context.c.body),
                              const SizedBox(width: 11),
                              Expanded(child: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.t.base.copyWith(fontSize: 14))),
                              if (item.durationSec != null) Text(clock(item.durationSec!), style: context.t.meta.tabular),
                            ]),
                          ),
                        ),
                      ),
                      FluxIconButton(LucideIcons.x, tooltip: 'Retirer de la file', size: 15, box: 30, onPressed: () => player.removeFromQueue(item.id)),
                    ]),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
