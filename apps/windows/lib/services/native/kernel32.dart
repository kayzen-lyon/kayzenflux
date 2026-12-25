import 'dart:ffi';

import 'package:ffi/ffi.dart';

import 'native.dart';

final _k = DynamicLibrary.open('kernel32.dll');
final _createJob = _k.lookupFunction<IntPtr Function(Pointer, Pointer), int Function(Pointer, Pointer)>('CreateJobObjectW');
final _setInfo = _k.lookupFunction<Int32 Function(IntPtr, Int32, Pointer, Uint32), int Function(int, int, Pointer, int)>('SetInformationJobObject');
final _openProcess = _k.lookupFunction<IntPtr Function(Uint32, Int32, Uint32), int Function(int, int, int)>('OpenProcess');
final _assign = _k.lookupFunction<Int32 Function(IntPtr, IntPtr), int Function(int, int)>('AssignProcessToJobObject');
final _terminate = _k.lookupFunction<Int32 Function(IntPtr, Uint32), int Function(int, int)>('TerminateJobObject');
final _close = _k.lookupFunction<Int32 Function(IntPtr), int Function(int)>('CloseHandle');
final _freeSpace = _k.lookupFunction<Int32 Function(Pointer<Utf16>, Pointer<Uint64>, Pointer, Pointer), int Function(Pointer<Utf16>, Pointer<Uint64>, Pointer, Pointer)>(
    'GetDiskFreeSpaceExW');
final _setAttributes = _k.lookupFunction<Int32 Function(Pointer<Utf16>, Uint32), int Function(Pointer<Utf16>, int)>('SetFileAttributesW');

/// Groupe de processus Windows. yt-dlp lance d'autres programmes : fermer le groupe les arrête
/// tous, y compris si l'application plante (le système referme alors le groupe lui-même).
final class JobGroup implements ProcessGroup {
  JobGroup._(this._job);

  /// Rattache un programme qui vient d'être lancé ; null si Windows refuse (programme déjà terminé).
  static JobGroup? attach(int pid) {
    final job = _createJob(nullptr, nullptr);
    if (job == 0) return null;
    // JOBOBJECT_EXTENDED_LIMIT_INFORMATION (64 bits) : 144 octets, LimitFlags au 16e.
    final info = calloc<Uint8>(144);
    (info + 16).cast<Uint32>().value = 0x2000; // JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE
    final configured = _setInfo(job, 9, info, 144) != 0;
    calloc.free(info);
    final process = _openProcess(0x0101, 0, pid); // PROCESS_SET_QUOTA | PROCESS_TERMINATE
    final assigned = configured && process != 0 && _assign(job, process) != 0;
    if (process != 0) _close(process);
    if (assigned) return JobGroup._(job);
    _close(job);
    return null;
  }

  int _job;

  @override
  void kill() {
    if (_job != 0) _terminate(_job, 1);
  }

  @override
  void close() {
    if (_job != 0) _close(_job);
    _job = 0;
  }
}

/// Octets libres sur le disque qui contient `path`, ou null si l'information manque.
int? freeDiskBytes(String path) {
  final p = path.toNativeUtf16(), out = calloc<Uint64>();
  try {
    return _freeSpace(p, out, nullptr, nullptr) != 0 ? out.value : null;
  } finally {
    calloc.free(p);
    calloc.free(out);
  }
}

/// Masque un dossier de travail dans l'Explorateur.
void hidePath(String path) {
  final p = path.toNativeUtf16();
  _setAttributes(p, 0x2 | 0x10);
  calloc.free(p);
}
