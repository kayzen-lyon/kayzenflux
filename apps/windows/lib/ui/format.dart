import 'package:flux_core/flux_core.dart';

/// Taille lisible : « 214 Mo ».
String bytes(num? v) {
  if (v == null || v < 0) return 'Taille inconnue';
  if (v < 1000) return '${v.round()} o';
  const units = ['ko', 'Mo', 'Go', 'To'];
  var n = v / 1000, i = 0;
  while (n >= 999.5 && i < units.length - 1) {
    n /= 1000;
    i++;
  }
  final digits = n >= 100 || i == 0 ? 0 : (n >= 10 ? 1 : 2);
  return '${n.toStringAsFixed(digits).replaceAll('.', ',').replaceFirst(RegExp(r',0+$'), '')}\u00A0${units[i]}';
}

/// Chemin raccourci au milieu : « C:\\Users\\…\\Musique ».
String shortPath(String path, [int max = 52]) {
  if (path.length <= max) return path;
  final parts = path.split(r'\');
  if (parts.length < 4) return path;
  var tail = parts.last;
  for (var i = parts.length - 2; i > 1; i--) {
    final next = '${parts[i]}\\$tail';
    if (next.length + parts.first.length + 4 > max) break;
    tail = next;
  }
  return '${parts.first}\\…\\$tail';
}

String speed(double v) => '${bytes(v)}/s';

String remaining(double seconds) {
  final s = seconds.round();
  if (s < 60) return '$s s restantes';
  if (s < 3600) return '${s ~/ 60} min ${s % 60 ~/ 1} s restantes';
  return '${s ~/ 3600} h ${s % 3600 ~/ 60} min restantes';
}

String time(Duration d) => clock(d.inMilliseconds / 1000);

const _months = ['janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin', 'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.'];

String date(DateTime d) {
  final l = d.toLocal();
  return '${l.day} ${_months[l.month - 1]} ${l.year}';
}

String dateTime(DateTime d) {
  final l = d.toLocal();
  return '${date(d)} à ${'${l.hour}'.padLeft(2, '0')}:${'${l.minute}'.padLeft(2, '0')}';
}

String relative(DateTime d, [DateTime? at]) {
  final diff = (at ?? DateTime.now()).difference(d);
  if (diff.inMinutes < 1) return 'à l’instant';
  if (diff.inMinutes < 60) return 'il y a ${diff.inMinutes} min';
  if (diff.inHours < 24) return 'il y a ${diff.inHours} h';
  if (diff.inDays == 1) return 'hier';
  if (diff.inDays < 7) return 'il y a ${diff.inDays} jours';
  return 'le ${date(d)}';
}

String plural(int n, String one, String many) => '$n ${n < 2 ? one : many}';
String minutes(int m) => '${'${m ~/ 60}'.padLeft(2, '0')}:${'${m % 60}'.padLeft(2, '0')}';
