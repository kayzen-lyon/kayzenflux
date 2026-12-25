import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flux_core/flux_core.dart';

import '../../services/native/native.dart';
import '../../services/system.dart';
import '../../state/app.dart';
import '../../state/home_controller.dart';
import '../format.dart';
import '../job_card.dart';
import '../kit/controls.dart';
import '../kit/field.dart';
import '../kit/menu.dart';
import '../kit/theme.dart';
import '../widgets.dart';
import 'page_media_card.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final app = ref.read(appProvider), home = app.home;
    final active = ref.watch(jobsProvider.select((l) => l.where((j) => !j.phase.isFinished).map((j) => j.id).take(3).join(',')));
    return ListenableBuilder(
      listenable: home,
      builder: (context, _) {
        final idle = home.info == null && home.page == null && !home.loading && home.error == null;
        return LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(box.maxWidth < 560 ? 18 : 36, idle ? (box.maxHeight * 0.09).clamp(10, 90) : 10, box.maxWidth < 560 ? 18 : 36, 40),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 860),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  AnimatedSize(
                    duration: context.motion(Motion.slow),
                    curve: Motion.curve,
                    child: idle
                        ? Padding(
                            padding: const EdgeInsets.only(bottom: 28),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Semantics(header: true, child: Text('Collez un lien, récupérez le fichier.', style: box.maxWidth < 640 ? context.t.h1 : context.t.hero)),
                              const SizedBox(height: 12),
                              Text('Vidéo, musique ou playlist : KAYZEN Flux télécharge et convertit directement sur cet ordinateur, au format de votre choix.', style: context.t.lead),
                            ]),
                          )
                        : const SizedBox(width: double.infinity),
                  ),
                  _UrlField(home: home, narrow: box.maxWidth < 560),
                  if (home.page != null && !home.showsPage)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Align(alignment: Alignment.centerLeft, child: FluxButton.ghost('Retour à la liste de la page', small: true, icon: LucideIcons.arrowLeft, onPressed: home.backToPage)),
                    ),
                  const SizedBox(height: 18),
                  AnimatedSwitcher(
                    duration: context.motion(Motion.slow),
                    switchInCurve: Motion.curve,
                    transitionBuilder: (child, a) => FadeTransition(opacity: a, child: SlideTransition(position: Tween(begin: const Offset(0, 0.03), end: Offset.zero).animate(a), child: child)),
                    child: home.loading
                        ? const _LoadingCard(key: ValueKey('attente'))
                        : home.error != null
                            ? _ErrorCard(home: home, app: app, key: const ValueKey('erreur'))
                            : home.info != null
                                ? _ResultCard(home: home, app: app, key: ValueKey(home.info))
                                : home.page != null
                                    ? PageMediaCard(home: home, app: app, key: ValueKey(home.page))
                                    : const SizedBox.shrink(),
                  ),
                  if (active.isNotEmpty) ...[
                    const SizedBox(height: 30),
                    SectionTitle('En cours', trailing: FluxButton.ghost('Tout voir', small: true, icon: LucideIcons.arrowRight, onPressed: () => app.go(AppPage.downloads))),
                    for (final id in active.split(',')) Padding(padding: const EdgeInsets.only(bottom: 10), child: JobCard(key: ValueKey(id), id: id)),
                  ],
                  if (idle) const _Promises(),
                ]),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _UrlField extends StatelessWidget {
  const _UrlField({required this.home, required this.narrow});
  final HomeController home;
  final bool narrow;

  @override
  Widget build(BuildContext context) {
    final field = FluxField(
      controller: home.url,
      focusNode: home.focus,
      big: true,
      icon: LucideIcons.link,
      placeholder: 'Adresse d’une vidéo, d’un son, d’une playlist ou d’une page web',
      keyboard: TextInputType.url,
      onSubmitted: (_) => home.analyze(),
      suffix: Padding(
        padding: const EdgeInsets.only(right: 7),
        child: ValueListenableBuilder(
          valueListenable: home.url,
          builder: (_, v, _) => v.text.isEmpty
              ? const Padding(padding: EdgeInsets.only(right: 7), child: Kbd('Ctrl + V'))
              : FluxIconButton(LucideIcons.x, tooltip: 'Effacer', size: 16, box: 32, onPressed: () {
                  home.reset();
                  home.focus.requestFocus();
                }),
        ),
      ),
    );
    final button = SizedBox(
      height: 50,
      child: home.loading
          ? FluxButton('Annuler', onPressed: home.cancel)
          : FluxButton.primary('Analyser', icon: LucideIcons.search, onPressed: () => home.analyze()),
    );
    return narrow
        ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [field, const SizedBox(height: 10), button])
        : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: field), const SizedBox(width: 10), button]);
  }
}

class _LoadingCard extends StatelessWidget {
  const _LoadingCard({super.key});
  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Analyse du lien en cours',
        child: const FluxCard(
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Skeleton(width: 220, height: 124, radius: 12),
            SizedBox(width: 20),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(height: 6),
                Skeleton(height: 20),
                SizedBox(height: 11),
                Skeleton(width: 190),
                SizedBox(height: 30),
                Skeleton(width: 260, height: 36, radius: 11),
              ]),
            ),
          ]),
        ),
      );
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({super.key, required this.home, required this.app});
  final HomeController home;
  final FluxApp app;
  @override
  Widget build(BuildContext context) {
    final update = home.errorCode == 'unknown' || home.errorCode == 'rateLimited';
    final retry = !const {'drm', 'private', 'age', 'login', 'geo', 'blocked', 'unsupported', 'invalid_url'}.contains(home.errorCode);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Notice(home.error!, danger: true, icon: home.errorCode == 'drm' ? LucideIcons.lock : LucideIcons.triangleAlert),
      if (retry)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Wrap(spacing: 8, children: [
            FluxButton('Réessayer', small: true, icon: LucideIcons.rotateCw, onPressed: () => home.analyze()),
            if (update) FluxButton('Mettre le moteur à jour', small: true, icon: LucideIcons.refreshCw, onPressed: () => app.guard(() async => app.toasts.success(await app.engine.update()))),
          ]),
        ),
    ]);
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({super.key, required this.home, required this.app});
  final HomeController home;
  final FluxApp app;

  @override
  Widget build(BuildContext context) {
    final i = home.info!, c = context.c;
    final size = estimateBytes(i, home.spec);
    final free = freeDiskBytes(app.settings.value.downloadDir);
    // Vidéo et son sont d'abord écrits séparément : il faut environ le double.
    final tight = size != null && free != null && size * 2.1 > free;
    final header = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SelectableText(i.title, maxLines: 3, style: context.t.h3),
      const SizedBox(height: 5),
      Text([i.author, if (i.durationSec != null && !home.isLive) clock(i.durationSec!), siteName(i.site, home.url.text)].nonNulls.where((s) => s.isNotEmpty).join(' · '), style: context.t.small),
      const SizedBox(height: 10),
      Wrap(spacing: 6, runSpacing: 6, children: [
        if (i.isLive) Tag('En direct', icon: LucideIcons.radio, color: c.danger, soft: c.dangerSoft),
        if (i.isUpcoming) const Tag('Direct programmé', icon: LucideIcons.calendarClock),
        if (i.isPlaylist) Tag(plural(i.entryCount, 'élément', 'éléments'), icon: LucideIcons.listVideo),
        if (i.maxHeight != null) Tag('Jusqu’à ${i.maxHeight}p', icon: LucideIcons.film),
        if (i.bestAudioKbps != null) Tag('Audio source ≈ ${i.bestAudioKbps} kbit/s', icon: LucideIcons.audioLines),
        if (i.chapterCount > 0) Tag(plural(i.chapterCount, 'chapitre', 'chapitres'), icon: LucideIcons.bookMarked),
        if (i.isCreativeCommons) Tag('Creative Commons', icon: LucideIcons.badgeCheck, color: c.ok),
      ]),
    ]);
    return FluxCard(
      padding: const EdgeInsets.all(18),
      child: LayoutBuilder(
        builder: (context, box) {
          final row = box.maxWidth > 560;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (row)
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Thumb(url: i.thumbnail, audio: !i.hasVideo, width: 228, height: 128, radius: 12), const SizedBox(width: 20), Expanded(child: header)])
            else ...[
              AspectRatio(aspectRatio: 16 / 9, child: Thumb(url: i.thumbnail, audio: !i.hasVideo, radius: 12)),
              const SizedBox(height: 14),
              header,
            ],
            if (home.mayBePlaylist) ...[
              const SizedBox(height: 14),
              Notice('Cette vidéo fait partie d’une playlist.', icon: LucideIcons.listVideo, action: FluxButton('Analyser la playlist', small: true, onPressed: () => home.analyze(playlist: true))),
            ],
            const SizedBox(height: 18),
            Segmented<MediaTab>(
              label: 'Type de fichier',
              value: home.tab,
              options: [
                if (i.hasVideo || home.isLive) (MediaTab.video, 'Vidéo', LucideIcons.film),
                (MediaTab.audio, 'Audio', LucideIcons.music),
                if (i.hasVideo && !home.isLive) (MediaTab.montage, 'Montage', LucideIcons.clapperboard),
              ],
              onChanged: (t) => home.edit(() => home.tab = t),
            ),
            const SizedBox(height: 12),
            _Formats(home: home),
            if (home.isLive) ...[const SizedBox(height: 14), _LiveOptions(home: home)],
            const SizedBox(height: 10),
            if (!home.isLive && !i.isPlaylist)
              Disclosure(
                title: 'Extrait',
                summary: home.hasClip ? 'Une partie seulement' : 'Tout le média',
                open: home.clip,
                onToggle: () => home.edit(() => home.clip = !home.clip),
                child: _Clip(home: home),
              ),
            Disclosure(
              title: 'Personnaliser',
              summary: home.spec.optionLabels.join(' · '),
              open: home.custom,
              onToggle: () => home.edit(() => home.custom = !home.custom),
              child: _Custom(home: home, app: app),
            ),
            const SizedBox(height: 14),
            if (tight)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Notice('Il reste ${bytes(free)} sur ce disque : l’espace risque de manquer.', icon: LucideIcons.hardDrive, danger: true),
              ),
            Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 16, runSpacing: 12, children: [
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text([home.spec.profileLabel, if (!i.isPlaylist && !home.isLive) size == null ? 'Taille inconnue' : 'environ ${bytes(size)}'].join(' · '), style: context.t.strong),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Text('Dans ${shortPath(app.settings.value.downloadDir)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: context.t.meta),
                ),
              ]),
              FluxButton.primary(
                home.isLive ? (i.isUpcoming ? 'Attendre et enregistrer' : 'Enregistrer le direct') : i.isPlaylist && home.wholePlaylist ? 'Télécharger la playlist' : 'Télécharger',
                icon: home.isLive ? LucideIcons.radio : LucideIcons.download,
                onPressed: home.clipError != null
                    ? null
                    : () => app.guard(() async {
                          home.download();
                          app.toasts.success('Ajouté à la file de téléchargement.');
                        }),
              ),
            ]),
          ]);
        },
      ),
    );
  }
}

class _Formats extends StatelessWidget {
  const _Formats({required this.home});
  final HomeController home;
  @override
  Widget build(BuildContext context) {
    if (home.tab == MediaTab.montage) return Notice(Preset.montage.hint, icon: LucideIcons.clapperboard);
    final audio = home.tab == MediaTab.audio, max = home.info?.maxHeight;
    final list = [for (final p in Preset.values) if (p != Preset.montage && p.isAudio == audio) p];
    return LayoutBuilder(
      builder: (context, box) {
        final columns = box.maxWidth < 420 ? 1 : box.maxWidth < 620 ? 2 : 3;
        return ChoiceGrid(columns: columns, children: [
          for (final p in list)
            ChoiceCard(
              width: null,
              title: p.short,
              // Ne promet jamais une définition que la source n'a pas.
              hint: !audio && max != null && max < p.height! ? 'La source s’arrête à ${max}p.' : p.hint,
              selected: home.preset == p,
              onPressed: () => home.edit(() => audio ? home.audio = p : home.video = p),
            ),
        ]);
      },
    );
  }
}

class _Clip extends StatelessWidget {
  const _Clip({required this.home});
  final HomeController home;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 12, runSpacing: 10, children: [
          SizedBox(width: 150, child: FluxField(controller: home.clipStart, label: 'Début', placeholder: '0:00', onChanged: (_) => home.edit(() {}))),
          SizedBox(width: 150, child: FluxField(controller: home.clipEnd, label: 'Fin', placeholder: home.info?.durationSec == null ? '1:20' : clock(home.info!.durationSec!), onChanged: (_) => home.edit(() {}))),
        ]),
        const SizedBox(height: 7),
        Text(
          home.clipStart.text.isEmpty && home.clipEnd.text.isEmpty ? 'Exemples : 45, 1:20 ou 1:02:03.' : home.clipError ?? 'Extrait valide.',
          style: context.t.small.copyWith(color: home.clipError != null && (home.clipStart.text.isNotEmpty || home.clipEnd.text.isNotEmpty) ? context.c.danger : null),
        ),
        ToggleRow(label: 'Coupe précise', hint: 'Coupe à l’image près en réencodant les bords : plus long. Sinon, le début peut être décalé de quelques secondes.', value: home.clipPrecise, inset: 0, onChanged: (v) => home.edit(() => home.clipPrecise = v)),
        Text('Un extrait ne peut pas être mis en pause.', style: context.t.meta),
      ]);
}

class _LiveOptions extends StatelessWidget {
  const _LiveOptions({required this.home});
  final HomeController home;
  @override
  Widget build(BuildContext context) {
    final upcoming = home.info!.isUpcoming;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (upcoming)
        ToggleRow(label: 'Attendre le début', hint: 'KAYZEN Flux doit rester ouvert ; il peut patienter ${Sys.background}.', value: home.waitForLive, onChanged: (v) => home.edit(() => home.waitForLive = v)),
      Segmented<bool>(label: 'Début de l’enregistrement', value: home.liveFromStart, options: const [(false, 'À partir de maintenant', null), (true, 'Depuis le début (expérimental)', null)], onChanged: (v) => home.edit(() => home.liveFromStart = v)),
      const SizedBox(height: 12),
      SizedBox(width: 240, child: FluxField(controller: home.maxMinutes, label: 'Durée maximale (minutes)', placeholder: 'Sans limite', keyboard: TextInputType.number, onChanged: (_) => home.edit(() {}))),
      const SizedBox(height: 8),
      Text('« Arrêter et garder » conserve ce qui est déjà enregistré.', style: context.t.meta),
    ]);
  }
}

class _Custom extends StatelessWidget {
  const _Custom({required this.home, required this.app});
  final HomeController home;
  final FluxApp app;

  @override
  Widget build(BuildContext context) {
    final i = home.info!, h = home, video = h.tab == MediaTab.video;
    void set(VoidCallback f) => h.edit(f);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (i.isPlaylist) ...[
        ToggleRow(label: 'Toute la playlist', hint: 'Jusqu’à ${Limits.maxPlaylistItems} éléments.', value: h.wholePlaylist, onChanged: (v) => set(() => h.wholePlaylist = v)),
        ToggleRow(label: 'Retélécharger les éléments déjà pris', hint: 'Sinon, ceux déjà téléchargés dans ce format sont ignorés.', value: h.redoAll, onChanged: (v) => set(() => h.redoAll = v)),
      ],
      if (video) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
          child: Wrap(spacing: 14, runSpacing: 12, children: [
            Select<VideoContainer>(label: 'Conteneur', width: 220, value: h.container, options: [for (final c in VideoContainer.values) (c, c.label)], onChanged: (v) => set(() => h.container = v)),
            Select<VideoCodec>(
              label: 'Codec vidéo',
              width: 220,
              value: h.spec.codec,
              options: [for (final c in VideoCodec.values) if (h.container != VideoContainer.webm || (c != VideoCodec.h264 && c != VideoCodec.h265)) (c, c.label)],
              onChanged: (v) => set(() => h.codec = v),
            ),
          ]),
        ),
        Padding(padding: const EdgeInsets.fromLTRB(10, 0, 10, 8), child: Text('${h.container.label} : ${h.container.hint.toLowerCase().replaceFirst('vp9 ou av1 avec opus', 'VP9 ou AV1 avec Opus')}.', style: context.t.meta)),
      ],
      ToggleRow(label: 'Titre, artiste et pochette', hint: 'Intégrés au fichier.', value: h.metadata, onChanged: (v) => set(() => h.metadata = v)),
      if (h.tab == MediaTab.audio) ToggleRow(label: 'Normaliser le volume', hint: 'Niveau homogène entre les morceaux (EBU R128, environ −16 LUFS).', value: h.normalize, onChanged: (v) => set(() => h.normalize = v)),
      if (!h.isLive) ...[
        ToggleRow(label: 'Un fichier par chapitre', hint: i.chapterCount > 0 ? '${i.chapterCount} chapitres détectés.' : 'Sans effet si le média n’a pas de chapitres.', value: h.chapters, onChanged: h.hasClip ? null : (v) => set(() => h.chapters = v)),
        ToggleRow(label: 'Transcription texte', hint: 'À partir des sous-titres, sinon sur cet ordinateur si la transcription locale est installée.', value: h.transcript, onChanged: (v) => set(() => h.transcript = v)),
        ToggleRow(label: 'Sous-titres', hint: i.subtitleLangs.isEmpty ? 'Ce site n’en annonce pas.' : 'Disponibles : ${i.subtitleLangs.take(8).map((l) => languages[l.split('-').first] ?? l).toSet().join(', ')}', value: h.subtitles, onChanged: (v) => set(() => h.subtitles = v)),
        if (h.subtitles)
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(width: 300, child: FluxField(controller: h.langs, label: 'Langues, par ordre de préférence', placeholder: 'fr, en')),
              ToggleRow(label: 'Accepter les sous-titres automatiques', value: h.autoSubs, onChanged: (v) => set(() => h.autoSubs = v)),
              ToggleRow(label: 'Garder un fichier .srt à part', value: h.subsAsFile, onChanged: (v) => set(() => h.subsAsFile = v)),
            ]),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 12, 10, 4),
          child: SponsorChoice(mode: h.sponsorMode, categories: h.sponsorCategories, onMode: (m) => set(() => h.sponsorMode = m), onCategories: (v) => set(() => h.sponsorCategories = v)),
        ),
      ],
      Align(
        alignment: Alignment.centerLeft,
        child: FluxButton.ghost('Garder ces choix par défaut', small: true, icon: LucideIcons.pin, onPressed: () {
          unawaited(h.keepAsDefault());
          app.toasts.success('Ces choix s’appliqueront aux prochains liens.');
        }),
      ),
    ]);
  }
}

class _Promises extends StatelessWidget {
  const _Promises();
  @override
  Widget build(BuildContext context) {
    const items = [
      (LucideIcons.shieldCheck, 'Sans publicité', 'Ni bannières, ni fenêtres surgissantes, ni redirections.'),
      (LucideIcons.laptop, 'Sur votre ordinateur', 'Téléchargement et conversion se font ici. Rien ne passe par nos serveurs.'),
      (LucideIcons.heartHandshake, 'Gratuit et open source', 'Aucun compte, aucun suivi. Code publié sous licence MIT.'),
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 38),
      child: LayoutBuilder(
        builder: (context, box) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 28, runSpacing: 20, children: [
            for (final (icon, title, text) in items)
              SizedBox(
                width: box.maxWidth > 700 ? (box.maxWidth - 57) / 3 : box.maxWidth,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(icon, size: 21, color: context.c.primary),
                  const SizedBox(height: 9),
                  Text(title, style: context.t.strong),
                  const SizedBox(height: 2),
                  Text(text, style: context.t.small),
                ]),
              ),
          ]),
          const SizedBox(height: 30),
          Text('Usage personnel uniquement, pour des contenus que vous avez le droit de copier (vos propres vidéos, licences libres, copie privée). Les contenus protégés par DRM ne sont jamais pris en charge.', style: context.t.meta),
        ]),
      ),
    );
  }
}
