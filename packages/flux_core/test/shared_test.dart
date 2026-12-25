import 'dart:convert';
import 'dart:io';

import 'package:flux_core/flux_core.dart';
import 'package:test/test.dart';

/// Rejoue en Dart les cas dont l'attendu est produit par le cœur TypeScript
/// (packages/core/test/shared.test.ts) : les deux applications se comportent pareil.
typedef J = Map<String, Object?>;

EngineContext _ctx(J o) => EngineContext(
      outputDir: o['outputDir'] as String? ?? r'C:\Videos',
      filenameTemplate: FilenameTemplate.tryParse(o['filenameTemplate']) ?? FilenameTemplate.titleId,
      ffmpegLocation: o['ffmpegLocation'] as String?,
      archiveFile: o['archiveFile'] as String?,
      playlistLimit: o['playlistLimit'] as int?,
    );

DownloadSpec _spec(J o) => DownloadSpec(
      url: o['url'] as String? ?? 'https://example.com/v/1',
      preset: Preset.tryParse(o['preset'])!,
      sponsorMode: o['sponsorBlock'] == true ? SponsorMode.remove : SponsorMode.off,
      embedMetadata: o['embedMetadata'] == true,
      subtitles: o['subtitles'] == true,
      transcript: o['transcript'] == true,
      normalizeAudio: o['normalizeAudio'] == true,
      splitChapters: o['splitChapters'] == true,
      playlist: o['playlist'] == true,
    );

J _event(EngineEvent e) => switch (e) {
      ProgressEvent() => {
          'type': 'progress',
          'status': e.status,
          'downloaded': e.downloaded,
          'total': e.total,
          'speed': e.speed,
          'eta': e.eta,
          'playlistIndex': e.playlistIndex,
          'percent': e.percent,
        },
      PhaseEvent() => {'type': 'phase', 'phase': 'processing', 'label': e.label},
      FileEvent() => {'type': 'file', 'path': e.path},
      MetaEvent() => {'type': 'meta', 'title': e.title, 'author': e.author, 'thumbnail': e.thumbnail, 'durationSec': e.durationSec, 'site': e.site},
      ErrorEvent() => {'type': 'error', 'message': e.message},
      LogEvent() => {'type': 'log', 'line': e.line},
    };

J _info(MediaInfo i) => {
      'id': i.id,
      'title': i.title,
      'author': i.author,
      'durationSec': i.durationSec,
      'thumbnail': i.thumbnail,
      'pageUrl': i.pageUrl,
      'site': i.site,
      'isPlaylist': i.isPlaylist,
      'entryCount': i.entryCount,
      'maxHeight': i.maxHeight,
      'bestAudioKbps': i.bestAudioKbps,
      'hasAudio': i.hasAudio,
      'hasVideo': i.hasVideo,
      'drm': i.drm,
      'license': i.license,
      'isCreativeCommons': i.isCreativeCommons,
    };

List<J> _cues(List<Cue> c) => [for (final x in c) {'start': x.start, 'text': x.text}];
const _codes = {'rateLimited': 'rate_limited'};

final _functions = <String, Object? Function(dynamic)>{
  'validateUrl': (i) => switch (validateUrl(i as String)) { UrlOk(:final url, :final host) => {'ok': true, 'url': url, 'host': host}, UrlRefused() => {'ok': false} },
  'buildDownloadArgs': (i) => buildDownloadArgs(_spec(i as J), _ctx(i)),
  'buildInfoArgs': (i) => buildInfoArgs(i['url'] as String, playlist: i['playlist'] as bool),
  'buildFeedArgs': (i) => buildFeedArgs('https://example.com/v/1', i as int),
  'presets': (i) {
    final p = Preset.tryParse(i)!;
    return {'kind': p.kind.name, 'label': p.label, 'hint': p.hint};
  },
  'limits': (_) => {'maxPlaylistItems': Limits.maxPlaylistItems, 'maxParallelJobs': Limits.maxParallelJobs},
  'parseEngineLine': (i) => _event(parseEngineLine(i as String)),
  'classifyEngineError': (i) {
    final e = classifyEngineError(i as String);
    return {'code': _codes[e.code.name] ?? e.code.name, 'message': e.message};
  },
  'parseInfoJson': (i) => _info(parseInfoJson(i as String)),
  'parseSubtitles': (i) => _cues(parseSubtitles(i as String)),
  'buildTranscript': (i) => buildTranscript(parseSubtitles(i as String), title: 'Titre', source: 'https://example.com', lang: 'fr', note: i.isEmpty ? 'note' : null),
  'parseFeed': (i) {
    final f = parseFeed(i);
    return {'title': f.title, 'entries': [for (final e in f.entries) {'id': e.id, 'title': e.title, 'url': e.url}]};
  },
  'parseWhisperSrt': (i) => _cues(parseWhisperSrt(i as String)),
  'parseWhisperProgress': (i) => parseWhisperProgress(i as String),
  'parseWhisperLanguage': (i) => parseWhisperLanguage(i as String),
  'whisperThreads': (i) => whisperThreads(i as int),
  'selectWhisperModel': (i) => selectWhisperModel(WhisperModel.tryParse(i[0])!, [for (final m in i[1] as List) WhisperModel.tryParse(m)!])?.name,
  'sha256Matches': (i) => sha256Matches(i[0] as String, i[1] as String?),
  'buildAudioExtractArgs': (i) => buildAudioExtractArgs(i[0] as String, i[1] as String),
  'buildWhisperArgs': (i) => buildWhisperArgs(
      modelPath: i['modelPath'] as String, wavPath: i['wavPath'] as String, outputBase: i['outputBase'] as String, language: i['language'] as String, threads: i['threads'] as int),
  'whisperNote': (i) => whisperNote(WhisperModel.tryParse(i)!),
  'whisperAssets': (_) => {
        'engine': {'url': whisperEngines['windows-x64']!.url, 'sha256': whisperEngines['windows-x64']!.sha256},
        'models': {for (final m in WhisperModel.values) m.name: {'url': m.asset.url, 'sha256': m.asset.sha256, 'label': m.label}},
        'languages': [for (final e in whisperLanguages.entries) {'id': e.key, 'label': e.value}],
      },
  'isLoopbackUrl': (i) => isLoopbackUrl(i as String),
  'isOllamaModelName': isOllamaModelName,
  'parseOllamaTags': (i) => [for (final m in parseOllamaTags(i)) {'name': m.name, 'sizeBytes': m.sizeBytes, 'parameterSize': m.parameterSize}],
  'transcriptToPlainText': (i) => transcriptToPlainText(i as String),
  'splitForSummary': (i) => splitForSummary(i[0] as String, i[1] as int),
  'buildSummaryPrompt': (i) => buildSummaryPrompt(title: i['title'] as String, text: i['text'] as String, part: i['part'] as int? ?? 1, total: i['total'] as int? ?? 1),
  'buildMergePrompt': (i) => buildMergePrompt(title: i['title'] as String, partials: (i['partials'] as List).cast()),
  'cleanModelOutput': (i) => cleanModelOutput(i as String),
  'buildSummaryMarkdown': (i) => buildSummaryMarkdown(
      title: i['title'] as String, model: i['model'] as String, summary: i['summary'] as String, source: i['source'] as String, date: DateTime.utc(2026, 12, 25, 10)),
  'summaryPathFor': (i) => summaryPathFor(i as String),
};

void main() {
  final dir = Directory('../core/test/fixtures/shared');
  test('chaque fichier commun a sa fonction Dart', () {
    final files = {for (final f in dir.listSync()) f.uri.pathSegments.last.replaceAll('.json', '')};
    expect(files, _functions.keys.toSet());
  });
  for (final MapEntry(key: name, value: fn) in _functions.entries) {
    group(name, () {
      final cases = jsonDecode(File('${dir.path}/$name.json').readAsStringSync()) as List;
      for (final (n, c) in cases.indexed) {
        test('cas $n', () {
          final input = (c as J)['input'];
          if (c['throws'] == true) {
            expect(() => fn(input), throwsA(isA<FluxException>()), reason: '$input');
          } else {
            expect(fn(input), c['output'], reason: '$input');
          }
        });
      }
    });
  }
}
