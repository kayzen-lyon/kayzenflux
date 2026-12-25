import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flux_core/flux_core.dart';

import 'json_files.dart';

final class LibraryService {
  LibraryService(this._files);
  final JsonFiles _files;
  final ValueNotifier<List<LibraryItem>> items = ValueNotifier(const []);

  Future<void> load() async {
    final raw = await _files.read('library.json');
    items.value = [for (final e in raw is List ? raw : const []) ?LibraryItem.fromJson(e)];
  }

  LibraryItem? byPath(String path) => items.value.where((i) => i.filePath.toLowerCase() == path.toLowerCase()).firstOrNull;

  LibraryItem? byId(String id) => items.value.where((i) => i.id == id).firstOrNull;

  /// Ajoute un élément ; une nouvelle version du même fichier remplace l'ancienne.
  Future<LibraryItem> add(LibraryItem item) async {
    await _save([item, ...items.value.where((i) => i.filePath.toLowerCase() != item.filePath.toLowerCase())]);
    return item;
  }

  Future<LibraryItem?> update(String id, LibraryItem Function(LibraryItem) change) async {
    LibraryItem? changed;
    final next = [
      for (final i in items.value)
        if (i.id == id) changed = change(i) else i,
    ];
    if (changed != null) await _save(next);
    return changed;
  }

  Future<void> remove(Iterable<String> ids) {
    final set = ids.toSet();
    return _save([for (final i in items.value) if (!set.contains(i.id)) i]);
  }

  /// Remet des éléments retirés par erreur, à leur date d'origine.
  Future<void> restore(Iterable<LibraryItem> removed) {
    final known = {for (final i in items.value) i.id};
    final all = [...items.value, for (final i in removed) if (known.add(i.id)) i]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return _save(all);
  }

  /// Supprime le fichier du disque, puis l'élément. Lève une erreur claire si Windows refuse.
  Future<void> deleteFile(LibraryItem item) async {
    try {
      final f = File(item.filePath);
      if (await f.exists()) await f.delete();
    } on FileSystemException {
      throw const FluxException('delete', 'Le système refuse de supprimer ce fichier. Fermez les programmes qui l’utilisent, puis réessayez.');
    }
    await remove([item.id]);
  }

  Future<void> clear() => _save(const []);

  List<Object?> export() => [for (final i in items.value) i.toJson()];

  Future<void> _save(List<LibraryItem> next) {
    items.value = List.unmodifiable(next);
    return _files.write('library.json', [for (final i in next) i.toJson()]);
  }
}

/// Position de lecture d'un média.
typedef PlaybackMark = ({double position, double duration, DateTime at});

final class PlaybackService {
  PlaybackService(this._files);
  static const _max = 500;
  final JsonFiles _files;
  final ValueNotifier<Map<String, PlaybackMark>> marks = ValueNotifier(const {});

  Future<void> load() async {
    final raw = await _files.read('playback.json');
    if (raw is! Map) return;
    marks.value = {
      for (final e in raw.entries)
        if (e.value case {'position': final num p, 'duration': final num d, 'at': final String at}) '${e.key}': (position: p.toDouble(), duration: d.toDouble(), at: DateTime.tryParse(at) ?? DateTime(1970)),
    };
  }

  /// Vu à 95 % : la lecture suivante repart du début.
  bool isSeen(String id) => switch (marks.value[id]) { final m? when m.duration > 0 => m.position >= m.duration * 0.95, _ => false };

  double progress(String id) => switch (marks.value[id]) { final m? when m.duration > 0 => (m.position / m.duration).clamp(0, 1), _ => 0 };

  double resumeAt(String id) => isSeen(id) ? 0 : (marks.value[id]?.position ?? 0);

  Future<void> save(String id, double position, double duration) {
    if (position < 5 || duration <= 0) return Future.value();
    final next = {...marks.value, id: (position: position, duration: duration, at: DateTime.now())};
    if (next.length > _max) {
      final oldest = next.entries.toList()..sort((a, b) => a.value.at.compareTo(b.value.at));
      for (final e in oldest.take(next.length - _max)) {
        next.remove(e.key);
      }
    }
    return _store(next);
  }

  Future<void> forget(String id) => _store({...marks.value}..remove(id));
  Future<void> clear() => _store(const {});

  Future<void> _store(Map<String, PlaybackMark> next) {
    marks.value = Map.unmodifiable(next);
    return _files.write('playback.json', {
      for (final e in next.entries) e.key: {'position': e.value.position, 'duration': e.value.duration, 'at': e.value.at.toIso8601String()},
    });
  }
}
