import 'dart:convert';
import 'dart:typed_data';

import '../engine/errors.dart';
import 'probe.dart';

enum TagField {
  title('title', 'Titre'),
  artist('artist', 'Artiste'),
  album('album', 'Album'),
  albumArtist('album_artist', 'Artiste de l’album'),
  track('track', 'Piste'),
  year('date', 'Année'),
  genre('genre', 'Genre'),
  comment('comment', 'Commentaire');

  const TagField(this.key, this.label);
  final String key;
  final String label;
}

/// Formats dont les étiquettes sont prises en charge.
bool canEditTags(String path) => RegExp(r'\.(mp3|m4a|flac|opus)$', caseSensitive: false).hasMatch(path);

Map<TagField, String> readTags(MediaProbe p) => {
      for (final f in TagField.values)
        f: switch (f) {
          TagField.albumArtist => p.tags['album_artist'] ?? p.tags['albumartist'] ?? '',
          TagField.track => p.tags['track'] ?? p.tags['tracknumber'] ?? '',
          TagField.year => p.tags['date'] ?? p.tags['year'] ?? '',
          TagField.comment => p.tags['comment'] ?? p.tags['description'] ?? '',
          _ => p.tags[f.key] ?? '',
        },
    };

String? checkTag(TagField f, String value) {
  final v = value.trim();
  if (v.length > 2000) return '${f.label} : texte trop long.';
  if (v.isEmpty) return null;
  if (f == TagField.year && !RegExp(r'^\d{4}(-\d{2}(-\d{2})?)?$').hasMatch(v)) return 'Année : écrivez par exemple 2026.';
  if (f == TagField.track && !RegExp(r'^\d{1,4}(/\d{1,4})?$').hasMatch(v)) return 'Piste : écrivez par exemple 3 ou 3/12.';
  return null;
}

sealed class CoverChange {
  const CoverChange();
}

final class KeepCover extends CoverChange {
  const KeepCover();
}

final class RemoveCover extends CoverChange {
  const RemoveCover();
}

final class SetCover extends CoverChange {
  const SetCover(this.path);
  final String path;
}

/// Écrit les étiquettes dans une copie, sans réencoder le son.
/// Pour Opus, la pochette passe par `metadataFile` (voir [opusMetadataFile]).
List<String> buildTagArgs({
  required String input,
  required String output,
  required MediaProbe probe,
  required Map<TagField, String> changes,
  CoverChange cover = const KeepCover(),
  String? metadataFile,
}) {
  final ext = input.split('.').last.toLowerCase();
  if (!canEditTags(input)) throw const FluxException('tags', 'Ce format n’accepte pas d’étiquettes dans KAYZEN Flux.');
  for (final e in changes.entries) {
    final error = checkTag(e.key, e.value);
    if (error != null) throw FluxException('tags', error);
  }
  final opus = ext == 'opus';
  final newCover = cover is SetCover && !opus ? cover.path : null;
  final keep = cover is KeepCover && probe.coverIndex != null && !opus;
  return [
    '-hide_banner', '-nostdin', '-loglevel', 'error', '-y',
    '-i', requireAbsolute(input, 'le fichier audio'),
    if (newCover != null) ...['-i', requireAbsolute(newCover, 'la pochette')],
    if (metadataFile != null) ...['-f', 'ffmetadata', '-i', requireAbsolute(metadataFile, 'les étiquettes')],
    '-map', '0:a:0',
    if (keep) ...['-map', '0:${probe.coverIndex}'],
    if (newCover != null) ...['-map', '1:v:0'],
    '-c', 'copy',
    if (keep || newCover != null) ...['-disposition:v:0', 'attached_pic', '-metadata:s:v:0', 'comment=Cover (front)'],
    if (metadataFile != null) ...['-map_metadata', '-1', '-map_metadata:s:a:0', '1'] else ...['-map_metadata', '0'],
    if (metadataFile == null)
      for (final e in changes.entries) ...[opus ? '-metadata:s:a:0' : '-metadata', '${e.key.key}=${e.value.trim()}'],
    if (ext == 'mp3') ...['-id3v2_version', '3'],
    requireAbsolute(output, 'le fichier temporaire'),
  ];
}

/// Bloc image FLAC, encodé en base64 pour le champ METADATA_BLOCK_PICTURE des fichiers Opus.
String pictureBlock(Uint8List image, {required String mime, int width = 0, int height = 0}) {
  final b = BytesBuilder();
  void u32(int v) => b.add([(v >> 24) & 255, (v >> 16) & 255, (v >> 8) & 255, v & 255]);
  final type = ascii.encode(mime);
  u32(3); // pochette avant
  u32(type.length);
  b.add(type);
  u32(0); // sans description
  u32(width);
  u32(height);
  u32(24);
  u32(0);
  u32(image.length);
  b.add(image);
  return base64Encode(b.toBytes());
}

String _escape(String v) => v.replaceAllMapped(RegExp(r'[=;#\\\n]'), (m) => '\\${m[0]}');

/// Fichier d'étiquettes complet d'un Opus (toutes les étiquettes, y compris la pochette).
String opusMetadataFile(Map<String, String> tags, {String? picture}) => [
      ';FFMETADATA1',
      for (final e in tags.entries)
        if (e.value.trim().isNotEmpty && e.key.toLowerCase() != 'metadata_block_picture') '${_escape(e.key)}=${_escape(e.value.trim())}',
      if (picture != null) 'METADATA_BLOCK_PICTURE=${_escape(picture)}',
      '',
    ].join('\n');

/// Type réel d'une image d'après ses premiers octets ; null si ce n'est ni un JPEG ni un PNG.
String? imageMime(List<int> bytes) {
  if (bytes.length > 3 && bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) return 'image/jpeg';
  if (bytes.length > 8 && bytes[0] == 0x89 && bytes[1] == 0x50 && bytes[2] == 0x4E && bytes[3] == 0x47) return 'image/png';
  return null;
}
