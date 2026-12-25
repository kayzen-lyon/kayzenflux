import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flux_core/flux_core.dart';

import 'native/native.dart';

typedef RunResult = ({int code, bool cancelled});

/// Programme lancé, avec tout son groupe.
final class RunHandle {
  RunHandle._();
  late final Future<RunResult> done;
  bool _cancelled = false;
  void Function()? _kill;

  void cancel() {
    _cancelled = true;
    _kill?.call();
  }
}

const _env = {'PYTHONIOENCODING': 'utf-8', 'PYTHONUTF8': '1'};

/// Lance un programme sans interpréteur de commandes et remonte chaque ligne de ses deux sorties.
RunHandle runProcess(String exe, List<String> args, void Function(String line) onLine, {String? workingDirectory, Map<String, String> environment = const {}, String missing = 'Programme introuvable'}) {
  final handle = RunHandle._();
  Future<RunResult> run() async {
    final Process p;
    try {
      p = await Process.start(exe, args, environment: {..._env, ...environment}, workingDirectory: workingDirectory);
    } on ProcessException {
      onLine('ERROR: $missing');
      return (code: -1, cancelled: handle._cancelled);
    }
    final group = ProcessGroup.attach(p.pid);
    handle._kill = () => group != null ? group.kill() : p.kill();
    if (handle._cancelled) handle.cancel();
    Future<void> pipe(Stream<List<int>> s) => s.transform(const Utf8Decoder(allowMalformed: true)).transform(const LineSplitter()).forEach((l) {
          if (l.isNotEmpty) onLine(l);
        });
    final pipes = Future.wait([pipe(p.stdout), pipe(p.stderr)]);
    final code = await p.exitCode;
    // Ferme le groupe : un enfant oublié ne garde pas la sortie ouverte.
    group?.close();
    await pipes.timeout(const Duration(seconds: 5), onTimeout: () => <void>[]);
    return (code: code, cancelled: handle._cancelled);
  }

  handle.done = run();
  return handle;
}

typedef Captured = ({int code, String out, String err});

/// Commande courte dont on lit toute la sortie. Le délai et la taille sont bornés.
Future<Captured> capture(String exe, List<String> args, {Map<String, String> environment = const {}, Duration timeout = const Duration(seconds: 30), int maxBytes = 64 * 1024 * 1024}) async {
  final Process p;
  try {
    p = await Process.start(exe, args, environment: {..._env, ...environment});
  } on ProcessException {
    return (code: -1, out: '', err: 'ERROR: Programme introuvable');
  }
  final group = ProcessGroup.attach(p.pid);
  void kill() => group != null ? group.kill() : p.kill();
  final timer = Timer(timeout, kill);
  Future<String> read(Stream<List<int>> s) async {
    final b = BytesBuilder(copy: false);
    await for (final c in s) {
      b.add(c);
      if (b.length > maxBytes) {
        kill();
        break;
      }
    }
    return utf8.decode(b.takeBytes(), allowMalformed: true);
  }

  final both = await Future.wait([read(p.stdout), read(p.stderr)]);
  final code = await p.exitCode;
  timer.cancel();
  group?.close();
  return (code: code, out: both[0], err: both[1]);
}

/// Lance ffmpeg et renvoie la première erreur utile, ou null si tout s'est bien passé.
Future<String?> runFfmpeg(String ffmpeg, List<String> args, {void Function(double seconds)? onTime, void Function(RunHandle)? onStart}) async {
  final errors = <String>[];
  final h = runProcess(ffmpeg, args, (l) {
    final t = parseFfmpegTime(l);
    if (t != null) {
      onTime?.call(t);
    } else if (!RegExp(r'^\w+=').hasMatch(l) && errors.length < 20) {
      errors.add(l);
    }
  }, missing: 'ffmpeg introuvable');
  onStart?.call(h);
  final r = await h.done;
  if (r.cancelled) return 'cancelled';
  return r.code == 0 ? null : (errors.isEmpty ? 'ffmpeg' : errors.join('\n'));
}
