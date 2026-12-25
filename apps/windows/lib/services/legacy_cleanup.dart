import 'dart:io';

import 'package:path/path.dart' as p;

/// Restes de l'ancienne application : programmes désormais livrés à côté de l'exécutable et caches
/// du navigateur intégré. La liste est fermée ; les données de l'utilisateur n'y figurent pas.
const legacyFiles = ['bin/ffmpeg.exe', 'bin/ffprobe.exe', 'bin/deno.exe', 'bin/ffmpeg', 'bin/ffprobe', 'bin/deno', 'SingletonLock', 'SingletonCookie', 'SingletonSocket', 'Cookies', 'Cookies-journal', 'Local State', 'Preferences', 'DevToolsActivePort', 'DIPS', 'DIPS-wal', 'SharedStorage', 'SharedStorage-wal', 'Trust Tokens', 'Trust Tokens-journal'];
const legacyDirs = [
  'Cache', 'Code Cache', 'GPUCache', 'DawnCache', 'DawnGraphiteCache', 'DawnWebGPUCache', 'blob_storage', 'Session Storage', 'Shared Dictionary', 'Network', 'Crashpad', 'Local Storage',
];

/// À appeler après un premier démarrage réussi. Un fichier occupé sera retiré la fois suivante.
Future<void> cleanUpElectron(String dataDir) async {
  final root = p.normalize(dataDir);
  if (!await File(p.join(root, 'settings.json')).exists()) return;
  for (final f in legacyFiles) {
    try {
      final file = File(p.join(root, p.normalize(f)));
      if (await file.exists()) await file.delete();
    } on FileSystemException {
      continue;
    }
  }
  for (final d in legacyDirs) {
    try {
      final path = p.join(root, d);
      if (await FileSystemEntity.type(path, followLinks: false) == FileSystemEntityType.directory) await Directory(path).delete(recursive: true);
    } on FileSystemException {
      continue;
    }
  }
}
