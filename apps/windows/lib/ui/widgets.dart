import 'dart:io';

import 'package:flux_core/flux_core.dart';

import 'kit/controls.dart';
import 'kit/theme.dart';

/// Miniature distante, avec repli sur une icône.
class Thumb extends StatelessWidget {
  const Thumb({super.key, this.url, this.audio = false, this.width, this.height, this.radius = 10, this.child});
  final String? url;
  final bool audio;
  final double? width, height;
  final double radius;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final empty = Center(child: Icon(audio ? LucideIcons.music : LucideIcons.film, size: 24, color: c.body.withValues(alpha: 0.7)));
    final link = url;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: width,
        height: height,
        child: ColoredBox(
          color: c.surface,
          child: Stack(fit: StackFit.expand, children: [
            if (link == null || !(link.startsWith('http') || File(link).isAbsolute))
              empty
            else
              Image(
                image: ResizeImage(link.startsWith('http') ? NetworkImage(link) : FileImage(File(link)) as ImageProvider, width: 480, policy: ResizeImagePolicy.fit),
                fit: BoxFit.cover,
                excludeFromSemantics: true,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => empty,
                frameBuilder: (context, child, frame, sync) => sync ? child : AnimatedOpacity(opacity: frame == null ? 0 : 1, duration: context.motion(Motion.slow), child: child),
              ),
            ?child,
          ]),
        ),
      ),
    );
  }
}

/// Corps de page : largeur limitée, titre, défilement.
class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.title, this.lead, this.actions = const [], required this.slivers, this.controller, this.maxWidth = 1088});
  final String title;
  final String? lead;
  final List<Widget> actions;
  final List<Widget> slivers;
  final ScrollController? controller;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) {
          final side = box.maxWidth > maxWidth + 72 ? (box.maxWidth - maxWidth) / 2 : (box.maxWidth < 560 ? 18.0 : 36.0);
          return CustomScrollView(controller: controller, slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(side, 14, side, 22),
              sliver: SliverToBoxAdapter(
                child: Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.end, spacing: 20, runSpacing: 14, children: [
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Semantics(header: true, child: Text(title, style: context.t.h1)),
                    if (lead != null) Padding(padding: const EdgeInsets.only(top: 5), child: Text(lead!, style: context.t.small)),
                  ]),
                  if (actions.isNotEmpty) Wrap(spacing: 9, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: actions),
                ]),
              ),
            ),
            for (final s in slivers) SliverPadding(padding: EdgeInsets.symmetric(horizontal: side), sliver: s),
            const SliverToBoxAdapter(child: SizedBox(height: 40)),
          ]);
        },
      );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.count, this.trailing});
  final String text;
  final int? count;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(children: [
          Semantics(header: true, child: Text(text, style: context.t.h3)),
          if (count != null) Padding(padding: const EdgeInsets.only(left: 9), child: Tag('$count')),
          const Spacer(),
          ?trailing,
        ]),
      );
}

/// Bloc dépliable.
class Disclosure extends StatelessWidget {
  const Disclosure({super.key, required this.title, this.summary, required this.open, required this.onToggle, required this.child});
  final String title;
  final String? summary;
  final bool open;
  final VoidCallback onToggle;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Semantics(
          expanded: open,
          child: Pressable(
            onPressed: onToggle,
            builder: (context, s) => Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
              decoration: BoxDecoration(color: s.hover ? context.c.surface.withValues(alpha: 0.6) : Colors.transparent, borderRadius: Radii.control),
              child: Row(children: [
                AnimatedRotation(turns: open ? 0.25 : 0, duration: context.motion(Motion.base), curve: Motion.curve, child: Icon(LucideIcons.chevronRight, size: 17, color: context.c.body)),
                const SizedBox(width: 9),
                Text(title, style: context.t.strong),
                const SizedBox(width: 12),
                Expanded(child: Text(open ? '' : summary ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: context.t.meta)),
              ]),
            ),
          ),
        ),
        AnimatedSize(
          duration: context.motion(Motion.slow),
          curve: Motion.curve,
          alignment: Alignment.topCenter,
          child: open ? Padding(padding: const EdgeInsets.fromLTRB(8, 10, 8, 8), child: child) : const SizedBox(width: double.infinity),
        ),
      ]);
}

const languages = {
  'fr': 'Français', 'en': 'Anglais', 'es': 'Espagnol', 'de': 'Allemand', 'it': 'Italien', 'pt': 'Portugais', 'ar': 'Arabe', 'nl': 'Néerlandais', 'ja': 'Japonais', 'ko': 'Coréen', 'ru': 'Russe', 'tr': 'Turc',
};

/// Choix SponsorBlock partagé entre l'accueil et les paramètres.
class SponsorChoice extends StatelessWidget {
  const SponsorChoice({super.key, required this.mode, required this.categories, required this.onMode, required this.onCategories});
  final SponsorMode mode;
  final Set<SponsorCategory> categories;
  final ValueChanged<SponsorMode> onMode;
  final ValueChanged<Set<SponsorCategory>> onCategories;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Passages sponsorisés', style: context.t.strong),
        const SizedBox(height: 2),
        Text('« Marquer » ajoute des chapitres sans rien retirer. « Couper » retire les passages du fichier.', style: context.t.small),
        const SizedBox(height: 10),
        Segmented<SponsorMode>(label: 'Passages sponsorisés', value: mode, options: [for (final m in SponsorMode.values) (m, m.label, null)], onChanged: onMode),
        if (mode != SponsorMode.off) ...[
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final cat in SponsorCategory.values)
              _Check(
                label: cat.label,
                hint: cat.hint,
                value: categories.contains(cat),
                onChanged: (v) {
                  final next = v ? {...categories, cat} : ({...categories}..remove(cat));
                  if (next.isNotEmpty) onCategories(next);
                },
              ),
          ]),
          const SizedBox(height: 10),
          Text('Données SponsorBlock (sponsor.ajay.app), base communautaire sous licence CC BY-NC-SA 4.0. Seul un début d’empreinte de l’identifiant est envoyé.', style: context.t.meta),
        ],
      ]);
}

class _Check extends StatelessWidget {
  const _Check({required this.label, required this.hint, required this.value, required this.onChanged});
  final String label, hint;
  final bool value;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      checked: value,
      child: Pressable(
        button: false,
        onPressed: () => onChanged(!value),
        tooltip: hint,
        builder: (context, s) => AnimatedContainer(
          duration: context.motion(Motion.fast),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(color: value ? c.primarySoft : (s.hover ? c.surface : c.card), borderRadius: Radii.control, border: Border.all(color: value ? c.primary : c.hairline)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(value ? LucideIcons.squareCheck : LucideIcons.square, size: 15, color: value ? c.primary : c.body),
            const SizedBox(width: 7),
            Text(label, style: context.t.label),
          ]),
        ),
      ),
    );
  }
}
