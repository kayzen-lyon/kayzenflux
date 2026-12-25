import 'dart:io';
import 'dart:typed_data';

import 'package:flux_core/flux_core.dart';
import 'package:path/path.dart' as p;

import 'engine_service.dart';
import 'json_files.dart';
import 'process_runner.dart';

final class TagFile {
  const TagFile(this.path, this.probe, this.tags, this.cover);
  final String path;
  final MediaProbe probe;
  final Map<TagField, String> tags;
  final Uint8List? cover;
}

/// Lecture et écriture des étiquettes audio. L'original n'est remplacé qu'après contrôle de la copie.
final class TagService {
  TagService(this._engine, this._workDir);
  final EngineService _engine;
  final String _workDir;

  Future<TagFile> read(String path) async {
    if (!canEditTags(path)) throw const FluxException('tags', 'Formats acceptés : MP3, M4A, FLAC et Opus.');
    final probe = await _engine.probe(path);
    return TagFile(path, probe, readTags(probe), await _cover(path, probe));
  }

  Future<Uint8List?> _cover(String path, MediaProbe probe) async {
    if (probe.coverIndex == null) return null;
    final out = File(p.join(_workDir, '${newId()}.img'));
    await out.parent.create(recursive: true);
    try {
      final error = await runFfmpeg(_engine.paths.ffmpeg,
          ['-hide_banner', '-nostdin', '-loglevel', 'error', '-y', '-i', path, '-map', '0:${probe.coverIndex}', '-c', 'copy', '-f', 'image2', '-update', '1', out.path]);
      return error == null && await out.exists() ? await out.readAsBytes() : null;
    } finally {
      if (await out.exists()) await out.delete();
    }
  }

  /// N'écrit que les champs modifiés, sans toucher au son.
  Future<void> write(TagFile file, Map<TagField, String> changes, {CoverChange cover = const KeepCover()}) async {
    if (changes.isEmpty && cover is KeepCover) return;
    final ext = p.extension(file.path).toLowerCase();
    final tmp = File(p.join(p.dirname(file.path), '.flux-${newId()}$ext'));
    File? meta;
    try {
      if (cover is SetCover) {
        final bytes = await File(cover.path).readAsBytes();
        if (imageMime(bytes) == null) throw const FluxException('cover', 'La pochette doit être une image JPEG ou PNG.');
        if (bytes.length > 10 * 1024 * 1024) throw const FluxException('cover', 'La pochette dépasse 10 Mo.');
      }
      // Ogg range la pochette dans une étiquette : ffmpeg la perdrait si on ne la réécrivait pas.
      if (ext == '.opus') {
        final image = switch (cover) { SetCover(:final path) => await File(path).readAsBytes(), RemoveCover() => null, KeepCover() => file.cover };
        meta = File(p.join(_workDir, '${newId()}.txt'));
        await meta.parent.create(recursive: true);
        await meta.writeAsString(opusMetadataFile(
          {...file.probe.tags, for (final e in changes.entries) e.key.key: e.value},
          picture: image == null ? null : pictureBlock(image, mime: imageMime(image) ?? 'image/jpeg'),
        ));
      }
      final error = await runFfmpeg(
          _engine.paths.ffmpeg, buildTagArgs(input: file.path, output: tmp.path, probe: file.probe, changes: changes, cover: cover, metadataFile: meta?.path));
      if (error != null) throw const FluxException('tags', 'Les étiquettes n’ont pas pu être écrites. Le fichier d’origine est intact.');
      final after = await _engine.probe(tmp.path);
      final before = file.probe;
      final sameLength = before.durationSec == null || after.durationSec == null || (before.durationSec! - after.durationSec!).abs() < 0.6;
      if (after.audioCodec != before.audioCodec || after.audioStreams != 1 || !sameLength) {
        throw const FluxException('tags', 'Le contrôle du fichier a échoué. Le fichier d’origine est intact.');
      }
      try {
        await replaceFile(tmp, file.path);
      } on FileSystemException {
        throw const FluxException('tags', 'Le système refuse de remplacer ce fichier. Arrêtez sa lecture, puis réessayez.');
      }
    } finally {
      if (await tmp.exists()) await tmp.delete();
      if (meta != null && await meta.exists()) await meta.delete();
    }
  }
}
