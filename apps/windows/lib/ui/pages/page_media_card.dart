import 'package:flux_core/flux_core.dart';

import '../../state/app.dart';
import '../../state/home_controller.dart';
import '../format.dart';
import '../kit/controls.dart';
import '../kit/menu.dart';
import '../kit/theme.dart';
import '../widgets.dart';

/// Médias trouvés dans une page quelconque : en régler un, ou en télécharger plusieurs d'un coup.
class PageMediaCard extends StatelessWidget {
  const PageMediaCard({super.key, required this.home, required this.app});
  final HomeController home;
  final FluxApp app;

  @override
  Widget build(BuildContext context) {
    final page = home.page!, picked = home.picked, all = picked.length == page.media.length;
    return FluxCard(
      padding: const EdgeInsets.all(18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('${plural(page.media.length, 'média trouvé', 'médias trouvés')} dans cette page', style: context.t.h3),
        if (page.title != null) Padding(padding: const EdgeInsets.only(top: 3), child: Text(page.title!, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.t.small)),
        if (page.reserved > 0)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Notice('${plural(page.reserved, 'autre média est réservé', 'autres médias sont réservés')} aux abonnés du site : KAYZEN Flux ne les télécharge pas.', icon: LucideIcons.lock),
          ),
        const SizedBox(height: 14),
        Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 12, runSpacing: 10, children: [
          FluxButton.ghost(all ? 'Tout désélectionner' : 'Tout sélectionner', small: true, icon: all ? LucideIcons.squareMinus : LucideIcons.squareCheck, onPressed: () => home.edit(() => all ? picked.clear() : picked.addAll([for (final m in page.media) m.url]))),
          Wrap(spacing: 10, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Select<Preset>(width: 190, value: home.pagePreset, options: [for (final p in Preset.values) (p, p.isAudio || p == Preset.montage ? p.short : 'Vidéo ${p.short}')], onChanged: (p) => home.edit(() => home.pagePreset = p)),
            FluxButton.primary(
              picked.isEmpty ? 'Télécharger' : 'Télécharger (${picked.length})',
              icon: LucideIcons.download,
              onPressed: picked.isEmpty
                  ? null
                  : () => app.guard(() async {
                        final n = home.downloadPicked();
                        app.toasts.success(n == 1 ? 'Ajouté à la file de téléchargement.' : '$n médias ajoutés à la file de téléchargement.');
                      }),
            ),
          ]),
        ]),
        const SizedBox(height: 10),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 460),
          child: ListView.builder(shrinkWrap: true, itemCount: page.media.length, itemBuilder: (context, i) => _Row(media: page.media[i], home: home)),
        ),
      ]),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.media, required this.home});
  final PageMedia media;
  final HomeController home;

  @override
  Widget build(BuildContext context) {
    final c = context.c, on = home.picked.contains(media.url);
    final line = Semantics(
      checked: on,
      child: Pressable(
        button: false,
        label: mediaTitle(media),
        onPressed: () => home.edit(() => on ? home.picked.remove(media.url) : home.picked.add(media.url)),
        builder: (context, s) => AnimatedContainer(
          duration: context.motion(Motion.fast),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(borderRadius: Radii.control, color: on ? c.primarySoft.withValues(alpha: 0.6) : (s.hover ? c.surface.withValues(alpha: 0.7) : c.surface.withValues(alpha: 0))),
          child: Row(children: [
            Icon(on ? LucideIcons.squareCheck : LucideIcons.square, size: 18, color: on ? c.primary : c.body),
            const SizedBox(width: 12),
            Thumb(url: media.thumbnail, audio: media.audio, width: 92, height: 52, radius: 8),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(mediaTitle(media), maxLines: 1, overflow: TextOverflow.ellipsis, style: context.t.strong),
                Text(siteName('', media.url), maxLines: 1, overflow: TextOverflow.ellipsis, style: context.t.meta),
              ]),
            ),
          ]),
        ),
      ),
    );
    return Row(children: [
      Expanded(child: line),
      const SizedBox(width: 10),
      FluxButton('Régler', small: true, tooltip: 'Choisir le format, un extrait ou les options', onPressed: () => home.openMedia(media)),
      const SizedBox(width: 6),
    ]);
  }
}
