final class Cue {
  const Cue(this.start, this.text);
  final double start;
  final String text;
}

double _toSeconds(String ts) {
  final m = RegExp(r'(?:(\d+):)?(\d{1,2}):(\d{2})[.,](\d{1,3})').firstMatch(ts);
  if (m == null) return 0;
  return int.parse(m.group(1) ?? '0') * 3600 + int.parse(m.group(2)!) * 60 + int.parse(m.group(3)!) + int.parse(m.group(4)!.padRight(3, '0')) / 1000;
}

/// Lit un fichier SRT ou WebVTT : répliques nettoyées et dédoublonnées.
List<Cue> parseSubtitles(String content) {
  final text = content.replaceAll('\r', '').replaceFirst(RegExp('^\uFEFF'), '');
  final cues = <Cue>[];
  var last = '';
  for (final block in text.split(RegExp(r'\n{2,}'))) {
    final lines = block.split('\n').where((l) => l.isNotEmpty).toList();
    final at = lines.indexWhere((l) => l.contains('-->'));
    if (at == -1) continue;
    final start = _toSeconds(lines[at].split('-->').first.trim());
    final body = lines
        .skip(at + 1)
        .join(' ')
        .replaceAll(RegExp('<[^>]+>'), '')
        .replaceAll(RegExp(r'\{[^}]+\}'), '')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (body.isEmpty) continue;
    // Les sous-titres automatiques répètent la ligne précédente : on ne garde que le nouveau texte.
    final fresh = last.isNotEmpty && body.startsWith(last) ? body.substring(last.length).trim() : body;
    if (fresh.isNotEmpty && fresh != last) cues.add(Cue(start, fresh));
    last = body;
  }
  return cues;
}

String transcriptStamp(double sec) {
  final s = sec.floor(), h = s ~/ 3600;
  final mm = '${s % 3600 ~/ 60}'.padLeft(2, '0'), ss = '${s % 60}'.padLeft(2, '0');
  return h > 0 ? '$h:$mm:$ss' : '$mm:$ss';
}

/// Transcription Markdown lisible, en paragraphes horodatés d'environ 30 secondes.
String buildTranscript(List<Cue> cues, {required String title, required String source, required String lang, String? note}) {
  final out = <String>['# $title', '', 'Source : $source  ', 'Langue : $lang', '', if (note != null) ...['> $note', '']];
  var para = <String>[];
  var start = cues.isEmpty ? 0.0 : cues.first.start;
  for (final cue in cues) {
    if (para.isNotEmpty && cue.start - start >= 30) {
      out.addAll(['**[${transcriptStamp(start)}]** ${para.join(' ')}', '']);
      para = [];
      start = cue.start;
    }
    para.add(cue.text);
  }
  if (para.isNotEmpty) out.addAll(['**[${transcriptStamp(start)}]** ${para.join(' ')}', '']);
  return out.join('\n');
}
