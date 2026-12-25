import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flux_core/flux_core.dart';
import 'package:path/path.dart' as p;

/// Fichiers JSON du dossier de données : écriture par renommage, une seule à la fois par fichier.
final class JsonFiles {
  JsonFiles(this.dir);
  final String dir;

  /// Fichiers illisibles mis de côté au démarrage ; l'interface les signale.
  final ValueNotifier<List<String>> damaged = ValueNotifier(const []);
  final _next = <String, Object?>{};
  final _running = <String, Future<void>>{};

  /// Copie les fichiers de la 1.0 avant toute écriture, une seule fois.
  Future<void> backupV1() async {
    await Directory(dir).create(recursive: true);
    final backup = Directory(p.join(dir, 'backup-v1'));
    if (await backup.exists() || await File(p.join(dir, 'settings-v2.json')).exists()) return;
    for (final name in ['settings.json', 'library.json', 'subscriptions.json']) {
      final f = File(p.join(dir, name));
      if (!await f.exists()) continue;
      await backup.create();
      await f.copy(p.join(backup.path, name));
    }
  }

  /// Contenu du fichier, ou null s'il n'existe pas ou n'est pas lisible (il est alors mis de côté).
  /// Un fichier tenu par un autre programme n'est jamais pris pour un fichier vide : l'erreur remonte.
  Future<Object?> read(String name) async {
    final f = File(p.join(dir, name));
    if (!await f.exists()) return null;
    final bytes = await insist(f.readAsBytes);
    try {
      return jsonDecode(utf8.decode(bytes));
    } on FormatException {
      final stamp = DateTime.now().toIso8601String().substring(0, 19).replaceAll(':', '-');
      await insist(() => f.rename(p.join(dir, '$name.corrompu-$stamp')));
      damaged.value = [...damaged.value, name];
      return null;
    }
  }

  /// Enregistre `data`. Plusieurs demandes rapprochées ne donnent qu'une écriture, la dernière.
  Future<void> write(String name, Object? data) {
    _next[name] = data;
    // Accolades voulues : renvoyer le résultat de remove() ferait attendre l'écriture par elle-même.
    return _running[name] ??= _drain(name).whenComplete(() {
      _running.remove(name);
    });
  }

  Future<void> _drain(String name) async {
    await null;
    while (_next.containsKey(name)) {
      final text = const JsonEncoder.withIndent('  ').convert(_next.remove(name));
      final target = p.join(dir, name), tmp = File('$target.$pid.tmp');
      await tmp.parent.create(recursive: true);
      await tmp.writeAsString(text, flush: true);
      await _replace(tmp, target);
    }
  }

  Future<void> flush() async => Future.wait(_running.values.toList());
}

/// Un antivirus peut tenir un fichier ouvert un instant : on insiste un peu avant d'abandonner.
Future<T> insist<T>(FutureOr<T> Function() action) async {
  for (var i = 0;; i++) {
    try {
      return await action();
    } on FileSystemException {
      if (i == 5) rethrow;
      await Future<void>.delayed(Duration(milliseconds: 40 * (i + 1)));
    }
  }
}

Future<void> _replace(File tmp, String target) => insist(() => tmp.rename(target));

/// Remplace `target` par `tmp`, avec les mêmes précautions.
Future<void> replaceFile(File tmp, String target) => _replace(tmp, target);

/// Journal local, sans adresse, chemin ni identifiant.
class FluxLog {
  FluxLog(this.path);
  final String path;
  Future<void> _tail = Future.value();

  void call(Object? message) {
    // Le texte de ces exceptions cite un chemin ou une commande : seuls le type et le code sont gardés.
    final safe = switch (message) {
      final FileSystemException e => 'fichier : code ${e.osError?.errorCode ?? '?'}',
      final ProcessException e => 'programme : code ${e.errorCode}',
      _ => redact(message),
    };
    final line = '${DateTime.now().toIso8601String()} $safe\n';
    _tail = _tail.then((_) async {
      final f = File(path);
      await f.parent.create(recursive: true);
      if (await f.exists() && await f.length() > 512 * 1024) await f.rename('$path.1');
      await File(path).writeAsString(line, mode: FileMode.append);
    }).catchError((_) {});
  }
}

int _counter = 0;

/// Identifiant court et unique, utilisable comme nom de dossier.
String newId() => '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}-${(_counter++).toRadixString(36)}';

/// Chemin libre : « nom (2).mp4 » si « nom.mp4 » existe déjà.
String freePath(String wanted) {
  if (!FileSystemEntity.isFileSync(wanted) && !FileSystemEntity.isDirectorySync(wanted)) return wanted;
  final base = p.withoutExtension(wanted), ext = p.extension(wanted);
  for (var i = 2;; i++) {
    final candidate = '$base ($i)$ext';
    if (FileSystemEntity.typeSync(candidate) == FileSystemEntityType.notFound) return candidate;
  }
}

/// Déplace un fichier vers `wanted`, ou vers le premier nom libre. Le choix du nom et le
/// déplacement se suivent sans pause : deux tâches ne peuvent pas prendre le même nom.
Future<String> moveFree(File file, String wanted) async {
  await Directory(p.dirname(wanted)).create(recursive: true);
  return insist(() => file.renameSync(freePath(wanted)).path);
}
