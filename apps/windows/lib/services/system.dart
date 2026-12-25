import 'dart:io';

/// Différences de vocabulaire et de fichiers entre Windows, macOS et Linux.
abstract final class Sys {
  static final bool windows = Platform.isWindows, mac = Platform.isMacOS, linux = Platform.isLinux;

  static final name = windows ? 'Windows' : mac ? 'macOS' : 'Linux';

  /// Nom du fichier d'un programme livré : « ffmpeg.exe » ou « ffmpeg ».
  static String exe(String base) => windows ? '$base.exe' : base;

  /// Raccourci écrit pour Windows, avec les touches du système : « Ctrl + V » devient « ⌘ + V » sur Mac.
  static String keys(String text) =>
      mac ? text.replaceAll('Alt + F4', '⌘ + W').replaceAll('Ctrl', '⌘').replaceAll('Suppr', '⌦').replaceAll('Maj', '⇧') : text;

  /// Où retrouver l'application quand sa fenêtre est fermée mais que des tâches continuent.
  static final background = windows ? 'près de l’horloge' : mac ? 'dans la barre des menus' : 'en fenêtre réduite';
}
