import '../engine/errors.dart';
import 'download_spec.dart';

enum JobKind { download, conversion, transcription, summary }

enum JobPhase {
  queued('En attente'),
  fetching('Connexion'),
  downloading('Téléchargement'),
  processing('Traitement'),
  paused('En pause'),
  done('Terminé'),
  error('Échec'),
  cancelled('Annulé');

  const JobPhase(this.label);
  final String label;

  bool get isActive => this == fetching || this == downloading || this == processing;
  bool get isFinished => this == done || this == error || this == cancelled;
}

/// Une ligne de la file, telle qu'affichée et enregistrée.
final class Job {
  const Job({
    required this.id,
    required this.kind,
    required this.title,
    required this.createdAt,
    this.spec,
    this.input,
    this.target,
    this.author,
    this.thumbnail,
    this.site = '',
    this.formatLabel = '',
    this.options = const [],
    this.phase = JobPhase.queued,
    this.label = 'En attente',
    this.percent,
    this.speed,
    this.eta,
    this.downloaded,
    this.total,
    this.playlistIndex,
    this.entryCount = 1,
    this.durationSec,
    this.files = const [],
    this.libraryIds = const [],
    this.transcripts = const [],
    this.error,
    this.errorCode,
    this.errorAction = ErrorAction.none,
    this.finishedAt,
    this.subscriptionId,
    this.outputDir,
  });

  final String id;
  final JobKind kind;
  final String title;
  final DateTime createdAt;

  /// Choix du téléchargement ; null pour une conversion ou une tâche locale.
  final DownloadSpec? spec;

  /// Fichier source d'une tâche locale, et format visé d'une conversion.
  final String? input;
  final String? target;
  final String? author;
  final String? thumbnail;
  final String site;
  final String formatLabel;
  final List<String> options;
  final JobPhase phase;
  final String label;
  final double? percent;
  final double? speed;
  final double? eta;
  final double? downloaded;
  final double? total;
  final int? playlistIndex;
  final int entryCount;
  final double? durationSec;
  final List<String> files;
  final List<String> libraryIds;
  final List<String> transcripts;
  final String? error;
  final EngineErrorCode? errorCode;
  final ErrorAction errorAction;
  final DateTime? finishedAt;
  final String? subscriptionId;

  /// Dossier choisi au lancement : une reprise continue au même endroit.
  final String? outputDir;

  bool get isLive => spec?.live ?? false;
  bool get canPause => kind == JobKind.download && (phase == JobPhase.downloading || phase == JobPhase.fetching || phase == JobPhase.queued) && (spec?.canPause ?? false);

  Job copyWith({
    String? title,
    String? author,
    String? thumbnail,
    String? site,
    JobPhase? phase,
    String? label,
    double? Function()? percent,
    double? Function()? speed,
    double? Function()? eta,
    double? downloaded,
    double? total,
    int? playlistIndex,
    double? durationSec,
    List<String>? files,
    List<String>? libraryIds,
    List<String>? transcripts,
    String? Function()? error,
    EngineErrorCode? errorCode,
    ErrorAction? errorAction,
    DateTime? Function()? finishedAt,
    String? outputDir,
  }) =>
      Job(
        id: id,
        kind: kind,
        createdAt: createdAt,
        spec: spec,
        input: input,
        target: target,
        formatLabel: formatLabel,
        options: options,
        entryCount: entryCount,
        subscriptionId: subscriptionId,
        outputDir: outputDir ?? this.outputDir,
        title: title ?? this.title,
        author: author ?? this.author,
        thumbnail: thumbnail ?? this.thumbnail,
        site: site ?? this.site,
        phase: phase ?? this.phase,
        label: label ?? this.label,
        percent: percent == null ? this.percent : percent(),
        speed: speed == null ? this.speed : speed(),
        eta: eta == null ? this.eta : eta(),
        downloaded: downloaded ?? this.downloaded,
        total: total ?? this.total,
        playlistIndex: playlistIndex ?? this.playlistIndex,
        durationSec: durationSec ?? this.durationSec,
        files: files ?? this.files,
        libraryIds: libraryIds ?? this.libraryIds,
        transcripts: transcripts ?? this.transcripts,
        error: error == null ? this.error : error(),
        errorCode: errorCode ?? this.errorCode,
        errorAction: errorAction ?? this.errorAction,
        finishedAt: finishedAt == null ? this.finishedAt : finishedAt(),
      );

  Map<String, Object?> toJson() => {
        'id': id,
        'kind': kind.name,
        'title': title,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'spec': spec?.toJson(),
        'input': input,
        'target': target,
        'author': author,
        'thumbnail': thumbnail,
        'site': site,
        'formatLabel': formatLabel,
        'options': options,
        'phase': phase.name,
        'label': label,
        'percent': percent,
        'entryCount': entryCount,
        'durationSec': durationSec,
        'files': files,
        'libraryIds': libraryIds,
        'transcripts': transcripts,
        'error': error,
        'errorCode': errorCode?.name,
        'errorAction': errorAction.name,
        'finishedAt': finishedAt?.toUtc().toIso8601String(),
        'subscriptionId': subscriptionId,
        'outputDir': outputDir,
      };

  static Job? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'], kind = JobKind.values.asNameMap()[json['kind']], created = DateTime.tryParse('${json['createdAt']}');
    final spec = DownloadSpec.fromJson(json['spec']);
    if (id is! String || !RegExp(r'^[\w-]{1,64}$').hasMatch(id) || kind == null || created == null) return null;
    if (kind == JobKind.download && spec == null) return null;
    String? s(String k) => switch (json[k]) { final String v => v, _ => null };
    double? d(String k) => switch (json[k]) { final num v => v.toDouble(), _ => null };
    List<String> l(String k) => [for (final v in json[k] is List ? json[k] as List : const []) if (v is String) v];
    return Job(
      id: id,
      kind: kind,
      title: s('title') ?? 'Sans titre',
      createdAt: created,
      spec: spec,
      input: s('input'),
      target: s('target'),
      author: s('author'),
      thumbnail: s('thumbnail'),
      site: s('site') ?? '',
      formatLabel: s('formatLabel') ?? '',
      options: l('options'),
      phase: JobPhase.values.asNameMap()[json['phase']] ?? JobPhase.error,
      label: s('label') ?? '',
      percent: d('percent'),
      entryCount: d('entryCount')?.round() ?? 1,
      durationSec: d('durationSec'),
      files: l('files'),
      libraryIds: l('libraryIds'),
      transcripts: l('transcripts'),
      error: s('error'),
      errorCode: EngineErrorCode.values.asNameMap()[json['errorCode']],
      errorAction: ErrorAction.values.asNameMap()[json['errorAction']] ?? ErrorAction.none,
      finishedAt: DateTime.tryParse(s('finishedAt') ?? ''),
      subscriptionId: s('subscriptionId'),
      outputDir: s('outputDir'),
    );
  }

  /// État d'une tâche au redémarrage. Une tâche interrompue reprend ou reste en pause
  /// selon le réglage ; une pause voulue reste une pause.
  Job afterRestart({required bool resume}) {
    if (phase.isFinished || phase == JobPhase.paused) return this;
    if (kind == JobKind.transcription || kind == JobKind.summary || isLive) {
      return copyWith(
        phase: JobPhase.error,
        label: 'Interrompu',
        percent: () => null,
        error: () => 'L’application s’est fermée pendant cette tâche.',
        errorAction: ErrorAction.retry,
        finishedAt: () => DateTime.now(),
      );
    }
    return resume
        ? copyWith(phase: JobPhase.queued, label: 'Reprise après redémarrage', speed: () => null, eta: () => null)
        : copyWith(phase: JobPhase.paused, label: 'En pause', speed: () => null, eta: () => null);
  }
}
