import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../state/app.dart';
import '../kit/controls.dart';
import '../kit/dialog.dart';
import '../kit/menu.dart';
import '../kit/theme.dart';

List<MenuEntry> helpMenu(BuildContext context, FluxApp app) => [
      MenuAction('Raccourcis clavier', LucideIcons.keyboard, () => showShortcuts(context), shortcut: '?'),
      MenuAction('Site de KAYZEN Flux', LucideIcons.globe, () => unawaited(app.shell.open(siteUrl))),
      MenuAction('Code source', LucideIcons.codeXml, () => unawaited(app.shell.open(repoUrl))),
      MenuAction('Écrire à KAYZEN', LucideIcons.mail, () => unawaited(app.shell.open(contactUrl))),
      const MenuSeparator(),
      MenuAction('Copier le rapport technique', LucideIcons.clipboardList, () => unawaited(app.copy(app.report(), 'Rapport copié, sans adresse ni nom de fichier.'))),
      MenuAction('Licences', LucideIcons.scale, () => showLicences(context)),
      const MenuSeparator(),
      MenuAction('À propos', LucideIcons.info, () => showAbout(context, app)),
    ];

Future<void> showShortcuts(BuildContext context) => showFluxDialog(context, width: 660, (context) {
      const groups = {
        'Navigation': [
          ('Aller au champ de lien', ['Ctrl', 'K']), ('Accueil', ['G', 'puis', 'H']), ('Téléchargements', ['G', 'puis', 'D']), ('Bibliothèque', ['G', 'puis', 'B']),
          ('Convertir', ['G', 'puis', 'C']), ('Abonnements', ['G', 'puis', 'A']), ('Paramètres', ['Ctrl', ',']), ('Cette aide', ['?']),
        ],
        'Liens et fichiers': [
          ('Coller un lien n’importe où : analyse', ['Ctrl', 'V']), ('Analyser le lien saisi', ['Entrée']), ('Sélectionner plusieurs fichiers', ['Ctrl', 'clic']), ('Retirer la sélection', ['Suppr']), ('Menu de l’élément', ['Maj', 'F10']),
        ],
        'Lecteur': [
          ('Lecture ou pause', ['Espace']), ('Reculer de 10 s', ['J']), ('Avancer de 10 s', ['L']), ('Suivant', ['N']), ('Couper ou rétablir le son', ['M']), ('Plein écran', ['F']), ('Réduire la vidéo', ['Échap']),
        ],
      };
      return DialogBody(
        title: 'Raccourcis clavier',
        icon: LucideIcons.keyboard,
        child: Wrap(spacing: 34, runSpacing: 22, children: [
          for (final g in groups.entries)
            SizedBox(
              width: 280,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(g.key, style: context.t.label.copyWith(color: context.c.primary)),
                const SizedBox(height: 8),
                for (final (label, keys) in g.value)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(children: [
                      Expanded(child: Text(label, style: context.t.small.copyWith(color: context.c.ink))),
                      const SizedBox(width: 10),
                      for (final k in keys) Padding(padding: const EdgeInsets.only(left: 4), child: k == 'puis' ? Text(k, style: context.t.meta) : Kbd(k)),
                    ]),
                  ),
              ]),
            ),
        ]),
      );
    });

Future<void> showAbout(BuildContext context, FluxApp app) => showFluxDialog(
      context,
      width: 440,
      (context) => DialogBody(
        title: 'À propos',
        actions: [
          FluxButton('Licences', onPressed: () => showLicences(context)),
          FluxButton.primary('Voir le site', onPressed: () => app.shell.open(siteUrl)),
        ],
        child: Column(children: [
          Image.asset('assets/images/icon.png', width: 84, height: 84, filterQuality: FilterQuality.medium, excludeFromSemantics: true),
          const SizedBox(height: 14),
          Text('KAYZEN Flux', style: context.t.h2),
          SelectableText('Version $appVersion', style: context.t.small),
          const SizedBox(height: 14),
          Text('Télécharge et convertit sur votre ordinateur. Gratuit, sans publicité ni compte, code publié sous licence MIT.', textAlign: TextAlign.center, style: context.t.small),
          const SizedBox(height: 6),
          Text('Édité par KAYZEN, Lyon.', style: context.t.small),
        ]),
      ),
    );

const _programs = [
  ('yt-dlp', 'Unlicense', 'Téléchargement. Programme officiel non modifié.', 'https://github.com/yt-dlp/yt-dlp'),
  ('FFmpeg', 'GPL-3.0', 'Conversion. Programme séparé, non modifié. Code source sur la page de publication.', 'https://github.com/yt-dlp/FFmpeg-Builds'),
  ('mpv (libmpv)', 'LGPL-2.1 ou ultérieure', 'Lecture. Bibliothèque séparée et remplaçable.', 'https://github.com/media-kit/libmpv-win32-video-cmake'),
  ('Deno', 'MIT', 'Exécute les scripts nécessaires à yt-dlp.', 'https://github.com/denoland/deno'),
  ('whisper.cpp', 'MIT', 'Transcription, installée à la demande.', 'https://github.com/ggml-org/whisper.cpp'),
  ('SponsorBlock', 'CC BY-NC-SA 4.0', 'Base communautaire des passages sponsorisés.', 'https://sponsor.ajay.app'),
];

Future<void> showLicences(BuildContext context) {
  final packages = _packages();
  return showFluxDialog(
    context,
    width: 700,
    (context) => DialogBody(
      title: 'Licences',
      icon: LucideIcons.scale,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('KAYZEN Flux est publié sous licence MIT. Il s’appuie sur ces logiciels libres.', style: context.t.small),
        const SizedBox(height: 12),
        for (final (name, licence, use, url) in _programs)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(name, style: context.t.strong),
                  Text(use, style: context.t.small),
                  SelectableText(url, style: context.t.meta),
                ]),
              ),
              Tag(licence),
            ]),
          ),
        const SizedBox(height: 10),
        Text('Bibliothèques intégrées', style: context.t.h3),
        const SizedBox(height: 6),
        FutureBuilder(
          future: packages,
          builder: (context, snap) => snap.data == null
              ? const Padding(padding: EdgeInsets.all(24), child: Center(child: Spinner()))
              : Column(children: [
                  for (final e in snap.data!.entries)
                    Pressable(
                      onPressed: () => showFluxDialog(context, width: 700, (context) => DialogBody(title: e.key, child: SelectableText(e.value.join('\n\n———\n\n'), style: context.t.small))),
                      builder: (context, s) => Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(color: s.hover ? context.c.surface : Colors.transparent, borderRadius: Radii.control),
                        child: Row(children: [Expanded(child: Text(e.key, style: context.t.base.copyWith(fontSize: 14))), Icon(LucideIcons.chevronRight, size: 15, color: context.c.body)]),
                      ),
                    ),
                ]),
        ),
      ]),
    ),
  );
}

Future<Map<String, List<String>>> _packages() async {
  final out = <String, List<String>>{};
  await for (final l in LicenseRegistry.licenses) {
    final text = l.paragraphs.map((p) => p.text).join('\n\n');
    for (final name in l.packages) {
      (out[name] ??= []).add(text);
    }
  }
  return {for (final k in out.keys.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()))) k: out[k]!};
}
