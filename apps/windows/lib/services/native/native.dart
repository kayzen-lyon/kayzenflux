import 'dart:io';

import 'kernel32.dart' as win;
import 'posix.dart' as posix;

/// Programme lancé et tous ceux qu'il a lancés à son tour.
abstract interface class ProcessGroup {
  /// Suit un programme qui vient d'être lancé ; null si le système refuse.
  static ProcessGroup? attach(int pid) => Platform.isWindows ? win.JobGroup.attach(pid) : posix.PosixGroup(pid);

  void kill();
  void close();
}

/// Octets libres sur le disque qui contient `path`, ou null si l'information manque.
int? freeDiskBytes(String path) => Platform.isWindows ? win.freeDiskBytes(path) : posix.freeDiskBytes(path);

/// Masque un dossier de travail. Sous macOS et Linux, le point au début du nom suffit.
void hidePath(String path) {
  if (Platform.isWindows) win.hidePath(path);
}
