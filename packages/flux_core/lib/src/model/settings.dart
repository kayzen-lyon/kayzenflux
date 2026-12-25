import '../engine/filenames.dart';
import '../engine/presets.dart';
import '../transcript/whisper.dart';
import 'download_spec.dart';

enum AppThemeMode {
  light('Clair'),
  dark('Sombre'),
  system('Comme Windows');

  const AppThemeMode(this.label);
  final String label;
}

/// Que faire quand la fenêtre est fermée alors qu'une tâche est en cours.
enum CloseAction {
  ask('Me demander'),
  background('Continuer en arrière-plan'),
  quit('Quitter');

  const CloseAction(this.label);
  final String label;
}

typedef _Check = Object? Function(Object? value);

Object? _bool(Object? v) => v is bool ? v : null;
_Check _int(int min, int max) => (v) => v is num && v == v.roundToDouble() && v >= min && v <= max ? v.toInt() : null;
_Check _dbl(double min, double max) => (v) => v is num && v >= min && v <= max ? v.toDouble() : null;
_Check _enum(List<Enum> values) => (v) => v is String && values.any((e) => e.name == v) ? v : null;

String? _dir(Object? v) => v is String && v.trim().isNotEmpty && !v.trim().startsWith('-') ? v.trim() : null;

/// Réglages. Une valeur invalide garde la valeur précédente : un consentement donné
/// ou refusé n'est jamais effacé par une donnée mal formée.
///
/// `settings.json` garde la forme exacte de la 1.0, `settings-v2.json` reçoit le reste.
final class Settings {
  const Settings._(this._v);

  factory Settings.defaults({required String downloadDir}) => Settings._({..._defaults, 'downloadDir': downloadDir});

  /// Relit les deux fichiers. Si la 1.0 a modifié un réglage entre-temps, sa valeur l'emporte.
  factory Settings.fromFiles(Object? v1, Object? v2, {required String downloadDir}) {
    final a = v1 is Map ? v1.cast<Object?, Object?>() : const <Object?, Object?>{};
    final b = v2 is Map ? v2.cast<Object?, Object?>() : const <Object?, Object?>{};
    var s = Settings.defaults(downloadDir: downloadDir).patch({for (final k in _v2Keys) if (b.containsKey(k)) k: b[k]});
    s = s.patch({for (final k in _v1Keys) if (a.containsKey(k)) k: a[k]});
    final preset = Preset.tryParse(a['defaultPreset']);
    if (preset != null && preset.id != s.preset.legacyId) s = s.patch({'preset': preset.id});
    final cut = a['sponsorBlock'];
    if (cut is bool && cut != (s.sponsorMode == SponsorMode.remove)) {
      s = s.patch({'sponsorMode': cut ? SponsorMode.remove.name : SponsorMode.off.name});
    }
    return s;
  }

  final Map<String, Object?> _v;

  static const _v1Keys = [
    'downloadDir', 'embedMetadata', 'subtitles', 'maxParallel', 'filenameTemplate', 'normalizeAudio', 'transcript', 'autoUpdate', 'whisperModel', 'whisperLanguage',
  ];
  static final _v2Keys = _defaults.keys.where((k) => !_v1Keys.contains(k)).toList();

  static const _defaults = <String, Object?>{
    'downloadDir': '',
    'embedMetadata': true,
    'subtitles': false,
    'maxParallel': 2,
    'filenameTemplate': 'title-id',
    'normalizeAudio': false,
    'transcript': false,
    'autoUpdate': null,
    'whisperModel': 'base',
    'whisperLanguage': 'auto',
    'preset': 'mp4-1080',
    'container': 'mp4',
    'codec': 'auto',
    'sponsorMode': 'off',
    'sponsorCategories': ['sponsor', 'selfpromo', 'interaction'],
    'subLangs': ['fr', 'en'],
    'autoSubs': false,
    'subsAsFile': false,
    'theme': 'light',
    'fragments': 4,
    'limitRate': 0,
    'scheduleOn': false,
    'scheduleStart': 480,
    'scheduleEnd': 1080,
    'scheduleRate': 1024,
    'closeAction': 'ask',
    'notifyDone': true,
    'notifyError': true,
    'taskbarProgress': true,
    'watchClipboard': false,
    'resumeOnStart': true,
    'ollamaModel': '',
    'volume': 1.0,
    'playbackRate': 1.0,
    'window': null,
  };

  static final _checks = <String, _Check>{
    'downloadDir': _dir,
    'maxParallel': _int(1, 10),
    'filenameTemplate': (v) => FilenameTemplate.tryParse(v)?.id,
    'whisperModel': (v) => WhisperModel.tryParse(v)?.name,
    'whisperLanguage': (v) => whisperLanguages.containsKey(v) ? v : null,
    'preset': (v) => Preset.tryParse(v)?.id,
    'container': _enum(VideoContainer.values),
    'codec': _enum(VideoCodec.values),
    'sponsorMode': _enum(SponsorMode.values),
    'sponsorCategories': (v) => parseSponsorCategories(v)?.map((c) => c.name).toList(),
    'subLangs': parseLangs,
    'theme': _enum(AppThemeMode.values),
    'closeAction': _enum(CloseAction.values),
    'fragments': _int(1, Limits.maxFragments),
    'limitRate': _int(0, 10000000),
    'scheduleStart': _int(0, 1439),
    'scheduleEnd': _int(0, 1439),
    'scheduleRate': _int(1, 10000000),
    'ollamaModel': (v) => v is String && v.length <= 200 ? v : null,
    'volume': _dbl(0, 1),
    'playbackRate': _dbl(0.25, 4),
    'window': (v) => v is List && (v.length == 4 || v.length == 5) && v.every((n) => n is num) ? [for (final n in v) (n as num).toDouble()] : null,
  };

  /// Applique des changements ; toute valeur invalide est ignorée.
  Settings patch(Map<String, Object?> changes) {
    final next = {..._v};
    for (final MapEntry(:key, :value) in changes.entries) {
      if (!_defaults.containsKey(key)) continue;
      if (value == null && const {'autoUpdate', 'window'}.contains(key)) {
        next[key] = null;
        continue;
      }
      final checked = (_checks[key] ?? _bool)(value);
      if (checked != null) next[key] = checked;
    }
    return Settings._(next);
  }

  Map<String, Object?> toV1Json() => {
        'downloadDir': downloadDir,
        'defaultPreset': preset.legacyId,
        'sponsorBlock': sponsorMode == SponsorMode.remove,
        for (final k in _v1Keys.skip(1)) k: _v[k],
      };

  Map<String, Object?> toV2Json() => {'version': 2, for (final k in _v2Keys) k: _v[k]};

  bool _b(String k) => _v[k]! as bool;
  int _i(String k) => _v[k]! as int;

  String get downloadDir => _v['downloadDir']! as String;
  bool get embedMetadata => _b('embedMetadata');
  bool get subtitles => _b('subtitles');
  int get maxParallel => _i('maxParallel').clamp(1, Limits.maxParallelJobs);
  FilenameTemplate get filenameTemplate => FilenameTemplate.tryParse(_v['filenameTemplate'])!;
  bool get normalizeAudio => _b('normalizeAudio');
  bool get transcript => _b('transcript');

  /// null tant que l'utilisateur n'a pas répondu : aucune vérification.
  bool? get autoUpdate => _v['autoUpdate'] as bool?;
  WhisperModel get whisperModel => WhisperModel.tryParse(_v['whisperModel'])!;
  String get whisperLanguage => _v['whisperLanguage']! as String;
  Preset get preset => Preset.tryParse(_v['preset'])!;
  VideoContainer get container => VideoContainer.values.byName(_v['container']! as String);
  VideoCodec get codec => VideoCodec.values.byName(_v['codec']! as String);
  SponsorMode get sponsorMode => SponsorMode.values.byName(_v['sponsorMode']! as String);
  List<SponsorCategory> get sponsorCategories => parseSponsorCategories(_v['sponsorCategories'])!;
  List<String> get subLangs => (_v['subLangs']! as List).cast<String>();
  bool get autoSubs => _b('autoSubs');
  bool get subsAsFile => _b('subsAsFile');
  AppThemeMode get theme => AppThemeMode.values.byName(_v['theme']! as String);
  int get fragments => _i('fragments');

  /// Limites en Kio par seconde ; 0 = aucune.
  int get limitRate => _i('limitRate');
  bool get scheduleOn => _b('scheduleOn');
  int get scheduleStart => _i('scheduleStart');
  int get scheduleEnd => _i('scheduleEnd');
  int get scheduleRate => _i('scheduleRate');
  CloseAction get closeAction => CloseAction.values.byName(_v['closeAction']! as String);
  bool get notifyDone => _b('notifyDone');
  bool get notifyError => _b('notifyError');
  bool get taskbarProgress => _b('taskbarProgress');
  bool get watchClipboard => _b('watchClipboard');
  bool get resumeOnStart => _b('resumeOnStart');
  String get ollamaModel => _v['ollamaModel']! as String;
  double get volume => _v['volume']! as double;
  double get playbackRate => _v['playbackRate']! as double;

  /// Position et taille de la fenêtre (x, y, largeur, hauteur, 1 si agrandie).
  List<double>? get window => (_v['window'] as List?)?.cast<double>();
}
