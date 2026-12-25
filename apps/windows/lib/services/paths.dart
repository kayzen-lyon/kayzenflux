import 'dart:io';

import 'package:path/path.dart' as p;

import 'system.dart';

/// Emplacements de l'application. Le dossier de données est celui de la version 1.0.
final class AppPaths {
  const AppPaths({required this.dataDir, required this.shippedBin, required this.defaultDownloadDir, this.allowLocal = false, this.updatesDisabled = false, this.version = '2.0.1'});

  factory AppPaths.detect({required String version, required String downloadsFolder}) {
    final env = Platform.environment;
    final exeDir = p.dirname(Platform.resolvedExecutable);
    return AppPaths(
      dataDir: env['KAYZEN_DATA_DIR'] ?? p.join(_dataRoot(env), 'KAYZEN Flux'),
      shippedBin: env['KAYZEN_BIN_DIR'] ?? (Sys.mac ? p.join(p.dirname(exeDir), 'Resources', 'bin') : p.join(exeDir, 'resources', 'bin')),
      defaultDownloadDir: env['KAYZEN_DOWNLOAD_DIR'] ?? p.join(downloadsFolder, 'KAYZEN Flux'),
      // Réservé aux essais automatisés : autorise les adresses de cet ordinateur.
      allowLocal: env['KAYZEN_ALLOW_LOCAL'] == '1',
      updatesDisabled: env['KAYZEN_DISABLE_UPDATES'] == '1',
      version: version,
    );
  }

  static String _dataRoot(Map<String, String> env) {
    if (Sys.windows) return env['APPDATA'] ?? p.join(env['USERPROFILE'] ?? r'C:\', 'AppData', 'Roaming');
    final home = env['HOME'] ?? '/';
    if (Sys.mac) return p.join(home, 'Library', 'Application Support');
    final config = env['XDG_CONFIG_HOME'] ?? '';
    return p.isAbsolute(config) ? config : p.join(home, '.config');
  }

  final String dataDir;
  final String shippedBin;
  final String defaultDownloadDir;
  final bool allowLocal;
  final bool updatesDisabled;
  final String version;

  /// Copie personnelle de yt-dlp, la seule à pouvoir se mettre à jour.
  String get ytdlp => p.join(dataDir, 'bin', Sys.exe('yt-dlp'));
  String get ffmpeg => p.join(shippedBin, Sys.exe('ffmpeg'));
  String get ffprobe => p.join(shippedBin, Sys.exe('ffprobe'));
  String get deno => p.join(shippedBin, Sys.exe('deno'));

  /// Moteur de transcription livré avec l'application (macOS), sinon absent : il s'installe à la demande.
  String get whisper => p.join(shippedBin, Sys.exe('whisper-cli'));
  String get archives => p.join(dataDir, 'archives');
  String get thumbs => p.join(dataDir, 'miniatures');
  String get updates => p.join(dataDir, 'updates');
  String get log => p.join(dataDir, 'logs', 'flux.log');
}
