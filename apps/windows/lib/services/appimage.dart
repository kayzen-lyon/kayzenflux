import 'dart:io';

import 'package:path/path.dart' as p;

/// Fichier AppImage en cours d'exécution, ou null (autre système, paquet .deb).
final String? appImage = () {
  if (!Platform.isLinux) return null;
  final path = Platform.environment['APPIMAGE'], dir = Platform.environment['APPDIR'];
  // Un paquet .deb lancé depuis une autre AppImage hérite des variables de celle-ci : ce n'est pas notre fichier.
  if (path == null || dir == null || !p.isAbsolute(path) || !p.isWithin(dir, Platform.resolvedExecutable)) return null;
  return File(path).existsSync() ? path : null;
}();

/// Ajoute l'AppImage au menu des applications. Sans cette fiche, le bureau ne connaît ni son icône
/// ni les liens kayzenflux:// envoyés par l'extension. Le paquet .deb, lui, l'installe pour tous.
Future<void> registerAppImage(String version) async {
  final path = appImage, home = Platform.environment['HOME'];
  if (path == null || home == null || Platform.environment['KAYZEN_DATA_DIR'] != null) return;
  final custom = Platform.environment['XDG_DATA_HOME'] ?? '';
  final share = p.isAbsolute(custom) ? custom : p.join(home, '.local', 'share');
  final entry = File(p.join(share, 'applications', 'kayzen-flux.desktop'));
  final text = desktopEntry(path);
  if (await entry.exists() && await entry.readAsString() == text) return;
  final icon = File(p.join(share, 'icons', 'hicolor', '512x512', 'apps', 'kayzen-flux.png'));
  await icon.parent.create(recursive: true);
  await File(p.join(p.dirname(Platform.resolvedExecutable), 'kayzen-flux.png')).copy(icon.path);
  await entry.parent.create(recursive: true);
  await entry.writeAsString(text, flush: true);
  try {
    await Process.run('update-desktop-database', [entry.parent.path]);
  } on ProcessException {
    // Absent de certains bureaux, qui relisent alors le dossier eux-mêmes.
  }
}

/// Fiche de menu (norme freedesktop). Le chemin y est entre guillemets, caractères spéciaux protégés.
String desktopEntry(String exe) {
  final quoted = exe.replaceAllMapped(RegExp(r'["`$\\]'), (m) => '\\\\${m[0]}').replaceAll('%', '%%');
  return '''
[Desktop Entry]
Type=Application
Name=KAYZEN Flux
GenericName=Téléchargeur et convertisseur
Comment=Téléchargeur et convertisseur multimédia local, sans publicité
Exec="$quoted" %u
Icon=kayzen-flux
Terminal=false
Categories=AudioVideo;
MimeType=x-scheme-handler/kayzenflux;
StartupWMClass=kayzen-flux
''';
}
