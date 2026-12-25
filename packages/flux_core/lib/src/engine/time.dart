/// Lit « 80 », « 1:20 » ou « 1:02:03 » (décimales acceptées sur les secondes).
double? parseTimecode(String input) {
  final m = RegExp(r'^(?:(?:(\d{1,3}):)?(\d{1,3}):)?(\d{1,6}(?:[.,]\d{1,3})?)$').firstMatch(input.trim());
  if (m == null) return null;
  final sec = double.parse(m.group(3)!.replaceAll(',', '.'));
  final min = m.group(2), hour = m.group(1);
  if (min != null && sec >= 60) return null;
  if (hour != null && int.parse(min!) >= 60) return null;
  return int.parse(hour ?? '0') * 3600 + int.parse(min ?? '0') * 60 + sec;
}

/// Contrôle un extrait ; renvoie un message d'erreur ou null si tout va bien.
String? checkClip(double? start, double? end, double? duration) {
  final s = start ?? 0;
  if (start == null && end == null) return 'Indiquez au moins un début ou une fin.';
  if (end != null && end <= s) return 'La fin doit être après le début.';
  if (duration != null && duration > 0) {
    if (s >= duration) return 'Le début dépasse la durée du média.';
    if (end != null && end > duration + 1) return 'La fin dépasse la durée du média.';
  }
  return null;
}

/// Limite de débit réglée par plage horaire, y compris à cheval sur minuit (minutes depuis minuit).
bool inTimeWindow(int nowMinutes, int startMinutes, int endMinutes) {
  if (startMinutes == endMinutes) return false;
  return startMinutes < endMinutes
      ? nowMinutes >= startMinutes && nowMinutes < endMinutes
      : nowMinutes >= startMinutes || nowMinutes < endMinutes;
}
