import 'dart:convert';
import 'dart:typed_data';

import 'package:flux_core/flux_core.dart';
import 'package:test/test.dart';

MediaProbe _probe(List<Map<String, Object?>> streams, [Map<String, Object?> format = const {}]) => parseProbe(jsonEncode({'streams': streams, 'format': format}));

final _h264 = {'index': 0, 'codec_type': 'video', 'codec_name': 'h264', 'profile': 'High', 'pix_fmt': 'yuv420p', 'width': 1920, 'height': 1080, 'r_frame_rate': '30/1', 'avg_frame_rate': '30/1'};
final _aac = {'index': 1, 'codec_type': 'audio', 'codec_name': 'aac'};
final _cover = {'index': 2, 'codec_type': 'video', 'codec_name': 'mjpeg', 'disposition': {'attached_pic': 1}};
final _video = _probe([_h264, _aac, {'index': 3, 'codec_type': 'subtitle', 'codec_name': 'mov_text'}], {'duration': '12.5', 'format_name': 'mov', 'tags': {'Title': 'T'}});
final _mp3 = _probe([{'index': 0, 'codec_type': 'audio', 'codec_name': 'mp3', 'duration': '3'}, _cover]);

List<String> _conv(ConvertTarget t, MediaProbe p, {String i = r'C:\a.mov', String o = r'C:\b.x'}) => buildConvertArgs(input: i, output: o, target: t, probe: p);

void main() {
  test('sonde', () {
    expect(_video.durationSec, 12.5);
    expect(_video.tags['title'], 'T');
    expect(_video.isEditReady, isTrue);
    expect(_mp3.hasVideo, isFalse);
    expect(_mp3.coverIndex, 2);
    expect(_mp3.durationSec, 3);
    expect(_probe([{..._h264, 'avg_frame_rate': '29/1'}, _aac]).isEditReady, isFalse);
    expect(_probe([{..._h264, 'color_transfer': 'smpte2084'}]).hdr, isTrue);
    expect(() => parseProbe('{'), throwsA(isA<FluxException>()));
    expect(() => parseProbe('{"streams":[]}'), throwsA(isA<FluxException>()));
    expect(() => buildProbeArgs('-x'), throwsA(isA<FluxException>()));
    expect(buildProbeArgs(r'\\srv\a.mp4').last, r'\\srv\a.mp4');
    expect(parseFraction('0/0'), isNull);
  });

  group('conversion', () {
    test('refuse le contenu chiffré', () {
      for (final tag in ['drms', 'enca', 'encv', 'drmi']) {
        final p = _probe([{'codec_type': 'audio', 'codec_name': 'aac', 'codec_tag_string': tag}]);
        expect(() => _conv(ConvertTarget.mp3, p), throwsA(isA<FluxException>().having((e) => e.code, 'code', 'drm')));
      }
    });
    test('ne remplace jamais l’original', () {
      expect(() => _conv(ConvertTarget.mp4, _video, o: r'c:\A.MOV'), throwsA(isA<FluxException>()));
      for (final t in ConvertTarget.values) {
        expect(_conv(t, _video), contains('-n'));
      }
    });
    test('audio', () {
      expect(_conv(ConvertTarget.mp3, _mp3), containsAllInOrder(['-map', '0:a:0', '-map', '0:2', '-c:a', 'libmp3lame', '-b:a', '320k']));
      expect(_conv(ConvertTarget.wav, _mp3), isNot(contains('0:2')));
      expect(_conv(ConvertTarget.opus, _mp3), contains('libopus'));
      expect(() => _conv(ConvertTarget.mp3, _probe([_h264])), throwsA(isA<FluxException>()));
    });
    test('vidéo', () {
      expect(_conv(ConvertTarget.mkv, _video), containsAllInOrder(['-c', 'copy', '-c:s', 'srt']));
      expect(_conv(ConvertTarget.montage, _video), containsAllInOrder(['-c', 'copy']));
      final m = _conv(ConvertTarget.montage, _probe([{..._h264, 'codec_name': 'vp9', 'avg_frame_rate': '30000/1001'}, _aac]));
      expect(m, containsAllInOrder(['-crf', '18', '-fps_mode', 'cfr', '-r', '30000/1001']));
      expect(_conv(ConvertTarget.mp4, _video), contains('libx264'));
      expect(() => _conv(ConvertTarget.mp4, _mp3), throwsA(isA<FluxException>()));
    });
    test('avertissement honnête', () {
      expect(qualityWarning(ConvertTarget.flac, _mp3), contains('sans gain'));
      expect(qualityWarning(ConvertTarget.flac, _probe([{'codec_type': 'audio', 'codec_name': 'pcm_s16le'}])), isNull);
      expect(qualityWarning(ConvertTarget.mp3, _mp3), isNull);
    });
    test('identifiants lisibles par la 1.0', () {
      for (final t in ConvertTarget.values) {
        expect(Preset.tryParse(t.libraryPreset)?.isLegacy, isTrue);
        expect(t.hint, isNotEmpty);
      }
    });
    test('avancement', () {
      expect(parseFfmpegTime('out_time_us=2500000'), 2.5);
      expect(parseFfmpegTime('frame=1'), isNull);
    });
    test('assemblage d’un direct', () {
      expect(buildAssembleArgs([r'C:\v.part', r'C:\a.part'], r'C:\o.mkv'), containsAllInOrder(['-map', '0:v?', '-map', '1:v?', '-map', '0:a?', '-c', 'copy']));
      expect(buildAssembleArgs([r'C:\v.part'], r'C:\o.m4a', audioOnly: true), isNot(contains('0:v?')));
      expect(() => buildAssembleArgs([], r'C:\o'), throwsA(isA<FluxException>()));
    });
  });

  group('étiquettes', () {
    List<String> tag(String f, MediaProbe p, {CoverChange c = const KeepCover(), String? meta}) =>
        buildTagArgs(input: f, output: r'C:\tmp.x', probe: p, changes: {TagField.title: ' Été '}, cover: c, metadataFile: meta);
    test('sans réencodage, pochette gardée, remplacée ou retirée', () {
      expect(tag(r'C:\a.mp3', _mp3), containsAll(['copy', '0:2', 'title=Été', '-id3v2_version']));
      expect(tag(r'C:\a.mp3', _mp3, c: const SetCover(r'C:\c.jpg')), containsAll([r'C:\c.jpg', '1:v:0']));
      expect(tag(r'C:\a.mp3', _mp3, c: const RemoveCover()), isNot(contains('0:2')));
      expect(tag(r'C:\a.opus', _mp3), contains('-metadata:s:a:0'));
      expect(tag(r'C:\a.opus', _mp3, meta: r'C:\m.txt'), containsAllInOrder(['ffmetadata', '-map_metadata:s:a:0', '1']));
    });
    test('validation', () {
      expect(checkTag(TagField.year, '20'), isNotNull);
      expect(checkTag(TagField.year, '2026-12-25'), isNull);
      expect(checkTag(TagField.track, 'x'), isNotNull);
      expect(checkTag(TagField.track, '3/12'), isNull);
      expect(checkTag(TagField.title, 'a' * 2001), isNotNull);
      expect(checkTag(TagField.title, ''), isNull);
      expect(() => tag(r'C:\a.wav', _mp3), throwsA(isA<FluxException>()));
      expect(() => buildTagArgs(input: r'C:\a.mp3', output: r'C:\b', probe: _mp3, changes: {TagField.year: 'x'}), throwsA(isA<FluxException>()));
    });
    test('lecture', () {
      final t = readTags(_probe([{'codec_type': 'audio', 'codec_name': 'opus', 'tags': {'ALBUMARTIST': 'AA', 'TRACKNUMBER': '4', 'YEAR': '2026', 'DESCRIPTION': 'd', 'ARTIST': 'x'}}]));
      expect([t[TagField.albumArtist], t[TagField.track], t[TagField.year], t[TagField.comment], t[TagField.artist], t[TagField.genre]], ['AA', '4', '2026', 'd', 'x', '']);
    });
    test('pochette Opus', () {
      final b = base64Decode(pictureBlock(Uint8List.fromList([1, 2, 3]), mime: 'image/png', width: 5, height: 6));
      expect(b.sublist(0, 8), [0, 0, 0, 3, 0, 0, 0, 9]);
      expect(b.sublist(b.length - 3), [1, 2, 3]);
      final f = opusMetadataFile({'title': 'a=b;c', 'vide': ' ', 'METADATA_BLOCK_PICTURE': 'ancienne'}, picture: 'QQ==');
      expect(f, contains(r'title=a\=b\;c'));
      expect(f, contains(r'METADATA_BLOCK_PICTURE=QQ\=\='));
      expect(f, isNot(contains('ancienne')));
      expect(imageMime([0xFF, 0xD8, 0xFF, 0]), 'image/jpeg');
      expect(imageMime([0x89, 0x50, 0x4E, 0x47, 0, 0, 0, 0, 0]), 'image/png');
      expect(imageMime([1]), isNull);
    });
  });
}
