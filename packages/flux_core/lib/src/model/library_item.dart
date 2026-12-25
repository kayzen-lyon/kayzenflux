import '../engine/presets.dart';

/// Élément de la bibliothèque. Le contenu lu est conservé tel quel : un champ inconnu
/// n'est jamais perdu, et `preset` reste toujours lisible par la version 1.0.
final class LibraryItem {
  const LibraryItem._(this._raw);

  factory LibraryItem.create({
    required String id,
    required String title,
    required Preset preset,
    required String filePath,
    required String fileName,
    required int sizeBytes,
    required DateTime createdAt,
    String? author,
    String site = '',
    double? durationSec,
    String? thumbnail,
    String sourceUrl = '',
    String? profile,
  }) =>
      LibraryItem._({
        'id': id,
        'title': title,
        'author': author,
        'site': site,
        'preset': preset.legacyId,
        'filePath': filePath,
        'fileName': fileName,
        'sizeBytes': sizeBytes,
        'durationSec': durationSec,
        'thumbnail': thumbnail,
        'sourceUrl': sourceUrl,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'favorite': false,
        'profile': ?profile,
      });

  /// null si l'entrée est inutilisable (sans identifiant ni fichier).
  static LibraryItem? fromJson(Object? json) {
    if (json is! Map || json['id'] is! String || json['filePath'] is! String) return null;
    return LibraryItem._({for (final e in json.entries) '${e.key}': e.value});
  }

  final Map<String, Object?> _raw;

  String? _s(String k) => switch (_raw[k]) { final String v when v.isNotEmpty => v, _ => null };

  String get id => _raw['id']! as String;
  String get filePath => _raw['filePath']! as String;
  String get fileName => _s('fileName') ?? filePath.split(RegExp(r'[\\/]')).last;
  String get title => _s('title') ?? fileName;
  String? get author => _s('author');
  String get site => _s('site') ?? '';
  Preset? get preset => Preset.tryParse(_raw['preset']);

  /// Format réel : profil enregistré par la 2.0, sinon libellé du préréglage.
  String get formatLabel => _s('profile') ?? preset?.short ?? extension.toUpperCase();
  String get extension => fileName.contains('.') ? fileName.split('.').last.toLowerCase() : '';
  bool get isAudio => const {'mp3', 'm4a', 'opus', 'flac', 'wav', 'ogg', 'aac'}.contains(extension) || (extension.isEmpty && (preset?.isAudio ?? false));
  int get sizeBytes => switch (_raw['sizeBytes']) { final num n => n.toInt(), _ => 0 };
  double? get durationSec => switch (_raw['durationSec']) { final num n => n.toDouble(), _ => null };
  String? get thumbnail => _s('thumbnail');
  String get sourceUrl => _s('sourceUrl') ?? '';
  DateTime get createdAt => DateTime.tryParse(_s('createdAt') ?? '') ?? DateTime.utc(1970);
  bool get favorite => _raw['favorite'] == true;
  String? get transcriptPath => _s('transcriptPath');
  String? get summaryPath => _s('summaryPath');

  LibraryItem copyWith({String? title, String? author, bool? favorite, String? transcriptPath, String? summaryPath, int? sizeBytes}) => LibraryItem._({
        ..._raw,
        'title': ?title,
        'author': ?author,
        'favorite': ?favorite,
        'transcriptPath': ?transcriptPath,
        'summaryPath': ?summaryPath,
        'sizeBytes': ?sizeBytes,
      });

  Map<String, Object?> toJson() => _raw;
}

enum LibrarySort {
  newest('Plus récents'),
  oldest('Plus anciens'),
  title('Titre'),
  size('Taille');

  const LibrarySort(this.label);
  final String label;
}

String _fold(String s) {
  const from = 'àâäáãåçéèêëíìîïñóòôöõúùûüýÿ', to = 'aaaaaaceeeeiiiinooooouuuuyy';
  final b = StringBuffer();
  for (final c in s.toLowerCase().split('')) {
    final i = from.indexOf(c);
    b.write(i < 0 ? c : to[i]);
  }
  return b.toString().replaceAll('œ', 'oe').replaceAll('æ', 'ae');
}

/// Recherche sans tenir compte des accents ni de la casse ; tous les mots doivent être trouvés.
bool matchesSearch(String query, Iterable<String?> fields) {
  final words = _fold(query).split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
  final text = _fold(fields.nonNulls.join(' '));
  return words.every(text.contains);
}

List<LibraryItem> filterLibrary(Iterable<LibraryItem> items, {String query = '', bool? audio, bool favorites = false, LibrarySort sort = LibrarySort.newest}) {
  final out = items
      .where((i) => (audio == null || i.isAudio == audio) && (!favorites || i.favorite) && matchesSearch(query, [i.title, i.author, i.site, i.formatLabel]))
      .toList();
  return out
    ..sort((a, b) => switch (sort) {
          LibrarySort.newest => b.createdAt.compareTo(a.createdAt),
          LibrarySort.oldest => a.createdAt.compareTo(b.createdAt),
          LibrarySort.title => _fold(a.title).compareTo(_fold(b.title)),
          LibrarySort.size => b.sizeBytes.compareTo(a.sizeBytes),
        });
}
