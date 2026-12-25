import 'dart:async';
import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

import 'native.dart';

/// Descendance d'un programme sous macOS et Linux. L'arrêt est d'abord demandé, pour laisser
/// yt-dlp effacer ses fichiers temporaires, puis imposé.
final class PosixGroup implements ProcessGroup {
  PosixGroup(this._pid);
  final int _pid;
  Timer? _force;
  List<int> _asked = const [];

  @override
  void kill() {
    if (_force != null) return;
    _asked = descendants(_pid, _parents());
    for (final pid in _asked) {
      Process.killPid(pid);
    }
    _force = Timer(const Duration(seconds: 2), _finish);
  }

  void _finish() {
    for (final pid in _asked) {
      Process.killPid(pid, ProcessSignal.sigkill);
    }
    _asked = const [];
  }

  @override
  void close() {
    _force?.cancel();
    _finish();
  }
}

/// `root` et tous ses descendants, les plus profonds d'abord.
List<int> descendants(int root, Map<int, int> parents) => [
      for (final MapEntry(key: pid, value: parent) in parents.entries)
        if (parent == root && pid != root) ...descendants(pid, parents),
      root,
    ];

/// Processus -> processus parent.
Map<int, int> _parents() {
  final out = <int, int>{};
  try {
    if (Platform.isLinux) {
      for (final d in Directory('/proc').listSync(followLinks: false)) {
        final pid = int.tryParse(d.path.substring(6));
        if (pid == null) continue;
        try {
          // « pid (nom, qui peut contenir des espaces) état parent … »
          final stat = File('${d.path}/stat').readAsStringSync();
          out[pid] = int.parse(stat.substring(stat.lastIndexOf(')') + 2).split(' ')[1]);
        } on Exception {
          continue; // Terminé entre-temps.
        }
      }
    } else {
      for (final l in '${Process.runSync('/bin/ps', ['-Ao', 'pid=,ppid=']).stdout}'.split('\n')) {
        final v = l.trim().split(RegExp(r'\s+'));
        if (v.length == 2) out[int.parse(v[0])] = int.parse(v[1]);
      }
    }
  } on Exception {
    return const {};
  }
  return out;
}

final _statvfs = DynamicLibrary.process().lookupFunction<Int32 Function(Pointer<Utf8>, Pointer<Uint8>), int Function(Pointer<Utf8>, Pointer<Uint8>)>('statvfs');

int? freeDiskBytes(String path) {
  final p = path.toNativeUtf8(), out = calloc<Uint8>(256);
  try {
    if (_statvfs(p, out) != 0) return null;
    // struct statvfs, 64 bits : f_frsize à 8 ; f_bavail à 32 (Linux, 64 bits) ou 24 (macOS, 32 bits).
    final block = (out + 8).cast<Uint64>().value;
    return block * (Platform.isLinux ? (out + 32).cast<Uint64>().value : (out + 24).cast<Uint32>().value);
  } finally {
    calloc.free(p);
    calloc.free(out);
  }
}
