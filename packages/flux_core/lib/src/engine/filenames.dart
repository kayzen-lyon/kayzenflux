import '../transcript/subtitles.dart';

/// Modèles de nom : liste fermée, donc aucun chemin arbitraire possible.
enum FilenameTemplate {
  titleId('title-id', 'Titre [identifiant]', '%(title).150B [%(id)s].%(ext)s'),
  title('title', 'Titre', '%(title).150B.%(ext)s'),
  authorTitle('author-title', 'Auteur - Titre', '%(uploader,channel,creator|Inconnu).60B - %(title).120B.%(ext)s'),
  dateTitle('date-title', 'Date - Titre', '%(upload_date>%Y-%m-%d,release_date>%Y-%m-%d|sans-date)s - %(title).130B.%(ext)s');

  const FilenameTemplate(this.id, this.label, this.template);
  final String id;
  final String label;
  final String template;

  static FilenameTemplate? tryParse(Object? id) {
    for (final t in values) {
      if (t.id == id) return t;
    }
    return null;
  }
}

final _reserved = RegExp(r'^(con|prn|aux|nul|com[1-9]|lpt[1-9])(\..*)?$', caseSensitive: false);

/// Rend un nom acceptable par Windows (caractères interdits, noms réservés, longueur).
String safeFileName(String name, {int maxLength = 150}) {
  var s = name.replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1f]'), '_').replaceAll(RegExp(r'\s+'), ' ').trim();
  if (s.length > maxLength) {
    var cut = maxLength;
    // Ne coupe jamais un emoji en deux.
    final unit = s.codeUnitAt(cut - 1);
    if (unit >= 0xD800 && unit <= 0xDBFF) cut--;
    s = s.substring(0, cut);
  }
  s = s.replaceAll(RegExp(r'[. ]+$'), '');
  if (s.isEmpty) return 'Sans titre';
  return _reserved.hasMatch(s) ? '_$s' : s;
}

/// « 1m20s-3m45s », ajouté au nom d'un extrait pour ne pas écraser la vidéo complète.
String clipSuffix(double start, double? end) {
  String part(double s) {
    final t = s.floor(), h = t ~/ 3600, m = t % 3600 ~/ 60, r = t % 60;
    return '${h > 0 ? '${h}h' : ''}${h > 0 || m > 0 ? '${m}m' : ''}${r}s';
  }

  return end == null ? '${part(start)}-fin' : '${part(start)}-${part(end)}';
}

/// Ordre de préférence des sous-titres à transcrire : français, puis anglais.
int subtitleRank(String fileName) {
  final n = fileName.toLowerCase();
  if (RegExp(r'\.fr[.-]').hasMatch(n)) return n.contains('orig') ? 0 : 1;
  if (RegExp(r'\.en[.-]').hasMatch(n)) return 2;
  return 3;
}

/// Horodatage court réutilisé dans l'interface.
String clock(double seconds) => transcriptStamp(seconds);
