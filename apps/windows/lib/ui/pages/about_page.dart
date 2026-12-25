import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/app.dart';
import '../dialogs/help.dart';
import '../kit/controls.dart';
import '../kit/theme.dart';
import '../update_panel.dart';
import '../widgets.dart';

/// Qui réalise KAYZEN Flux, quelle version est installée et comment soutenir le projet.
class AboutPage extends ConsumerWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final app = ref.read(appProvider);
    void open(String url) => app.shell.open(url);
    return PageBody(
      title: 'À propos',
      lead: 'Qui réalise KAYZEN Flux, votre version, et comment nous joindre.',
      maxWidth: 940,
      slivers: [
        SliverToBoxAdapter(
          child: LayoutBuilder(
            builder: (context, box) {
              final update = _Block(title: 'Mise à jour', icon: LucideIcons.refreshCw, child: const UpdatePanel());
              final review = _Block(
                title: 'Votre avis compte',
                icon: LucideIcons.star,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('KAYZEN Flux est gratuit et sans publicité. Un avis sur Google aide KAYZEN à se faire connaître.', style: context.t.small),
                  const SizedBox(height: 14),
                  FluxButton.primary('Laisser un avis Google', icon: LucideIcons.star, onPressed: () => open(reviewUrl)),
                ]),
              );
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _Maker(open: open, wide: box.maxWidth > 640),
                const SizedBox(height: 16),
                if (box.maxWidth > 700)
                  IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Expanded(child: update), const SizedBox(width: 16), Expanded(child: review)]))
                else ...[update, const SizedBox(height: 16), review],
                const SizedBox(height: 26),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  FluxButton('Écrire à KAYZEN', small: true, icon: LucideIcons.mail, onPressed: () => open(contactUrl)),
                  FluxButton('Copier le lien de KAYZEN Flux', small: true, icon: LucideIcons.share2, onPressed: () => app.copy(siteUrl, 'Lien copié : partagez-le autour de vous.')),
                  FluxButton('Code source', small: true, icon: LucideIcons.codeXml, onPressed: () => open(repoUrl)),
                  FluxButton('Licences', small: true, icon: LucideIcons.scale, onPressed: () => showLicences(context)),
                ]),
                const SizedBox(height: 14),
                Text('Code publié sous licence MIT. Ces boutons ouvrent votre navigateur ; KAYZEN Flux n’envoie aucune information sur vous.', style: context.t.meta),
              ]);
            },
          ),
        ),
      ],
    );
  }
}

/// Carte de signature, aux couleurs de la barre latérale.
class _Maker extends StatelessWidget {
  const _Maker({required this.open, required this.wide});
  final void Function(String) open;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final icon = Image.asset('assets/images/icon.png', width: wide ? 104 : 72, height: wide ? 104 : 72, filterQuality: FilterQuality.medium, excludeFromSemantics: true);
    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text.rich(TextSpan(children: [const TextSpan(text: 'KAYZEN '), TextSpan(text: 'Flux', style: TextStyle(color: c.gold))]), style: context.t.h1.copyWith(color: c.railInk)),
      const SizedBox(height: 4),
      Text('Réalisé par KAYZEN, à Lyon', style: context.t.h3.copyWith(color: c.railInk)),
      const SizedBox(height: 8),
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Text('KAYZEN conçoit des sites web et des applications sur mesure. Un projet, une idée, une question ? Parlons-en.', style: context.t.base.copyWith(color: c.railMuted)),
      ),
      const SizedBox(height: 18),
      Wrap(spacing: 10, runSpacing: 10, children: [
        FluxButton.primary('www.kayzen-lyon.com', icon: LucideIcons.globe, onPressed: () => open(makerUrl)),
        _RailLink('flux.kayzen-lyon.com', onPressed: () => open(siteUrl)),
      ]),
    ]);
    return Container(
      padding: EdgeInsets.all(wide ? 30 : 22),
      decoration: BoxDecoration(color: c.rail, borderRadius: Radii.card),
      child: wide
          ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [icon, const SizedBox(width: 28), Expanded(child: text)])
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [icon, const SizedBox(height: 16), text]),
    );
  }
}

class _RailLink extends StatelessWidget {
  const _RailLink(this.text, {required this.onPressed});
  final String text;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Pressable(
      onPressed: onPressed,
      focusColor: c.railInk,
      builder: (context, s) => AnimatedContainer(
        duration: context.motion(Motion.fast),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
        decoration: BoxDecoration(borderRadius: Radii.control, color: Colors.white.withValues(alpha: s.hover ? 0.1 : 0), border: Border.all(color: Colors.white.withValues(alpha: 0.26))),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(LucideIcons.externalLink, size: 17, color: c.railInk),
          const SizedBox(width: 9),
          Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.t.strong.copyWith(color: c.railInk))),
        ]),
      ),
    );
  }
}

class _Block extends StatelessWidget {
  const _Block({required this.title, required this.icon, required this.child});
  final String title;
  final IconData icon;
  final Widget child;
  @override
  Widget build(BuildContext context) => FluxCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [Icon(icon, size: 18, color: context.c.primary), const SizedBox(width: 10), Expanded(child: Semantics(header: true, child: Text(title, style: context.t.h3)))]),
          const SizedBox(height: 12),
          child,
        ]),
      );
}
