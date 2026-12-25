import { describe, expect, it } from 'vitest';
import {
  buildAudioExtractArgs, buildDownloadArgs, buildFeedArgs, buildInfoArgs, buildMergePrompt, buildSummaryMarkdown, buildSummaryPrompt,
  buildTranscript, buildWhisperArgs, classifyEngineError, cleanModelOutput, isLoopbackUrl, isOllamaModelName, LIMITS, parseEngineLine, parseFeed,
  parseInfoJson, parseOllamaTags, parseSubtitles, parseWhisperDetectedLanguage, parseWhisperProgress, parseWhisperSrt, PRESET_IDS, PRESETS,
  selectWhisperModel, sha256Matches, splitForSummary, summaryPathFor, transcriptToPlainText, validateUrl, WHISPER_ENGINE_ASSETS, WHISPER_LANGUAGES,
  WHISPER_MODELS, whisperThreads, whisperTranscriptNote, type DownloadOptions,
} from '../src/index.js';

/**
 * Cas communs au cœur TypeScript (Mac, Linux) et au cœur Dart (Windows).
 * Les attendus viennent de ce code ; packages/flux_core/test/shared_test.dart doit donner les mêmes.
 * Après une évolution voulue : `pnpm --filter @kayzen-flux/core exec vitest run -u`.
 */
type Fn = (input: never) => unknown;
function cases<T>(fn: (input: T) => unknown, inputs: T[]) {
  return inputs.map((input) => {
    try {
      return { input, output: fn(input) ?? null };
    } catch {
      return { input, throws: true };
    }
  });
}
const table: Record<string, { fn: Fn; inputs: unknown[] }> = {};
function add<T>(name: string, inputs: T[], fn: (input: T) => unknown) {
  table[name] = { fn: fn as Fn, inputs };
}

add('validateUrl', [
  '', '   ', 'https://example.com/watch?v=1', ' https://Example.COM ', 'https://example.com', 'http://example.com:8080/a?b=c#d', 'ftp://example.com/a',
  'file:///etc/passwd', 'https://user:pass@example.com', 'https://user@example.com/a', 'http://127.0.0.1:8080/a.mp4', 'http://192.168.1.10/a',
  'http://10.0.0.1/x', 'http://172.16.0.1/', 'http://172.32.0.1/', 'http://169.254.1.1/', 'http://0.0.0.0/', 'http://localhost/a', 'http://a.localhost/',
  'http://[::1]/a', 'http://[fe80::1]/', 'http://[fd00::1]/', 'http://2130706433/', 'http://0x7f.1/', 'http://0177.0.0.1/', 'http://256.1.1.1/',
  '--exec rm', 'pas une url', 'javascript:alert(1)', 'https://', `https://example.com/${'a'.repeat(2100)}`, 'https://example.com/été vidéo?q=a b',
  'https://example.com/a%20b/%C3%A9', 'https://youtu.be/abc_DEF-123?t=10',
], (u: string) => {
  const r = validateUrl(u);
  return r.ok ? { ok: true, url: r.url, host: r.host } : { ok: false };
});

const base = { url: 'https://example.com/v/1', outputDir: 'C:\\Videos' };
const options: Partial<DownloadOptions>[] = [
  ...PRESET_IDS.map((preset) => ({ preset })),
  ...PRESET_IDS.map((preset) => ({ preset, sponsorBlock: true, embedMetadata: true, subtitles: true, normalizeAudio: true, splitChapters: true })),
  { preset: 'mp4-1080', transcript: true },
  { preset: 'mp4-1080', transcript: true, subtitles: true },
  { preset: 'm4a', playlist: true, archiveFile: 'C:\\data\\archive.txt' },
  { preset: 'm4a', playlist: true, playlistLimit: 100000 },
  { preset: 'm4a', playlist: true, playlistLimit: 500 },
  { preset: 'm4a', playlist: true, playlistLimit: 0 },
  { preset: 'opus', ffmpegLocation: 'C:\\bin' },
  { preset: 'opus', filenameTemplate: 'title' },
  { preset: 'opus', filenameTemplate: 'author-title' },
  { preset: 'opus', filenameTemplate: 'date-title' },
  { preset: 'opus', outputDir: '--exec' },
  { preset: 'opus', outputDir: '' },
  { preset: 'opus', url: 'http://10.0.0.1/x' },
];
add('buildDownloadArgs', options, (o) => buildDownloadArgs({ ...base, ...o } as DownloadOptions));
add('buildInfoArgs', [{ url: base.url, playlist: false }, { url: base.url, playlist: true }, { url: '-x', playlist: false }], (o) => buildInfoArgs(o.url, o));
add('buildFeedArgs', [1, 15, 0, 80], (n) => buildFeedArgs(base.url, n));
add('presets', [...PRESET_IDS], (id) => ({ kind: PRESETS[id].kind, label: PRESETS[id].label, hint: PRESETS[id].hint }));
add('limits', [0], () => LIMITS);

add('parseEngineLine', [
  'KZP|downloading|500|1000|NA|2048.5|3|NA', 'KZP|downloading|250|NA|1000|NA|NA|2', 'KZP|finished|1000|1000|NA|NA|NA|NA', 'KZP|downloading|NA|NA|NA|NA|NA|NA',
  'KZP|downloading|2000|1000|NA|NA|NA|NA', 'KZF|C:\\Vidéos\\été 🎵.mp3',
  'KZM|{"title": "Titre | spécial", "uploader": null, "channel": "Chaîne", "thumbnail": "https://i/x.jpg", "duration": 12.5, "extractor_key": "Vimeo"}',
  'KZM|{"title": "a", "thumbnail": "file:///x"}', 'KZM|{invalide', 'ERROR: [x] Private video', '[Merger] Merging', '[ExtractAudio] Destination: a.mp3',
  '[VideoRemuxer] a', '[Metadata] a', '[EmbedThumbnail] a', '[EmbedSubtitle] a', '[info] autre', '',
], (l: string) => parseEngineLine(l));

add('classifyEngineError', [
  'This video is DRM protected', 'Private video. Sign in if you have been granted access', 'Sign in to confirm your age', 'Unsupported URL: https://x',
  'HTTP Error 429: Too Many Requests', "Sign in to confirm you're not a bot. This helps protect our community",
  'This video is available to members only. Join this channel', 'Video unavailable', 'not available in your country', 'ffmpeg not found',
  'Unable to download webpage: timed out', 'quelque chose d’inconnu',
], (m: string) => {
  const { code, message } = classifyEngineError(m);
  return { code, message };
});

add('parseInfoJson', [
  '{', '{"title":"sans id"}', '[]',
  JSON.stringify({ id: 'abc', title: '  Démo  ', uploader: 'Chaîne', duration: 125, extractor_key: 'Vimeo', webpage_url: 'https://v.test/1', thumbnail: 'https://i.test/a.jpg', license: 'Creative Commons Attribution license (reuse allowed)', formats: [{ format_id: '1', height: 1080, vcodec: 'avc1', acodec: 'none' }, { format_id: '2', vcodec: 'none', acodec: 'opus', abr: 129.5 }] }),
  JSON.stringify({ id: 'd', formats: [{ ext: 'mp4', vcodec: null, acodec: null }] }),
  JSON.stringify({ id: 'a', formats: [{ ext: 'mp3', vcodec: 'none', acodec: 'mp3' }] }),
  JSON.stringify({ id: 'pl', _type: 'playlist', title: 'Ma liste', entries: [{ id: 'a' }, { id: 'b' }, null] }),
  JSON.stringify({ id: 'p2', _type: 'playlist', playlist_count: 40, entries: [] }),
  JSON.stringify({ id: 'x', has_drm: true, formats: [] }),
  JSON.stringify({ id: 'x', formats: [{ has_drm: true }, { has_drm: true }] }),
  JSON.stringify({ id: 'x', formats: [{ has_drm: true }, { has_drm: false }] }),
  JSON.stringify({ id: 'v', formats: [] }),
], (t: string) => parseInfoJson(t));

const vtt = 'WEBVTT\n\n00:00:01.000 --> 00:00:03.000\n<c>Bonjour</c> &amp; bienvenue\n\n00:00:03.000 --> 00:00:05.000\nBonjour & bienvenue à tous\n\n00:00:40.500 --> 00:00:42.000\nLa suite\n';
const srt = '\uFEFF1\r\n00:00:01,000 --> 00:00:02,500\r\n{\\an8}Un\r\n\r\n2\r\n01:02:03,250 --> 01:02:05,000\r\nDeux\r\nlignes\r\n';
add('parseSubtitles', [vtt, srt, '', 'texte sans horaire'], (t: string) => parseSubtitles(t));
add('buildTranscript', [vtt, srt, ''], (t: string) => buildTranscript(parseSubtitles(t), { title: 'Titre', source: 'https://example.com', lang: 'fr', note: t ? undefined : 'note' }));
add('parseFeed', [
  null, {}, { title: 'Chaîne', entries: [{ id: 'a', title: 'A', url: 'https://x.test/a' }, { id: 'b', url: 'https://x.test/b' }, { id: 'c', url: 'relatif' }, null, { url: 'https://x.test/d', title: 'D' }] },
  { id: 'v', title: 'Seule', webpage_url: 'https://x.test/v' },
], (j: unknown) => parseFeed(j));

const wsrt = '1\n00:00:00,000 --> 00:00:02,000\n Bonjour\n\n2\n00:00:02,000 --> 00:00:04,000\n [BLANK_AUDIO]\n\n3\n00:00:04,000 --> 00:00:06,000\n (silence)\n';
add('parseWhisperSrt', [wsrt], (t: string) => parseWhisperSrt(t));
add('parseWhisperProgress', ['whisper_print_progress_callback: progress =  45%', 'progress = 100%', 'progress = 400%', 'rien'], (l: string) => parseWhisperProgress(l));
add('parseWhisperLanguage', ['whisper_full_with_state: auto-detected language: fr (p = 0.98)', 'rien'], (l: string) => parseWhisperDetectedLanguage(l));
add('whisperThreads', [1, 2, 4, 8, 32], (n: number) => whisperThreads(n));
add('selectWhisperModel', [['base', ['small']], ['small', ['base', 'small']], ['base', []]] as const, ([p, l]) => selectWhisperModel(p, l));
add('sha256Matches', [['a'.repeat(64), 'A'.repeat(64)], ['a'.repeat(64), 'b'.repeat(64)], ['a', 'a'], ['a'.repeat(64), null]] as [string, string | null][], ([a, b]) => sha256Matches(a, b));
add('buildAudioExtractArgs', [['C:\\a.mp4', 'C:\\b.wav'], ['-i', 'C:\\b.wav'], ['a.mp4', 'C:\\b.wav']], ([a, b]) => buildAudioExtractArgs(a!, b!));
add('buildWhisperArgs', [
  { modelPath: 'C:\\m.bin', wavPath: 'C:\\a.wav', outputBase: 'C:\\o', language: 'fr', threads: 4 },
  { modelPath: 'C:\\m.bin', wavPath: 'C:\\a.wav', outputBase: 'C:\\o', language: 'xx', threads: 4 },
  { modelPath: 'm.bin', wavPath: 'C:\\a.wav', outputBase: 'C:\\o', language: 'fr', threads: 4 },
], (o) => buildWhisperArgs(o));
add('whisperNote', ['base', 'small'] as const, (m) => whisperTranscriptNote(m));
add('whisperAssets', [0], () => ({
  engine: { url: WHISPER_ENGINE_ASSETS['win32-x64'].url, sha256: WHISPER_ENGINE_ASSETS['win32-x64'].sha256 },
  models: Object.fromEntries(Object.entries(WHISPER_MODELS).map(([k, m]) => [k, { url: m.url, sha256: m.sha256, label: m.label }])),
  languages: WHISPER_LANGUAGES,
}));

add('isLoopbackUrl', ['http://127.0.0.1:11434', 'http://localhost:11434', 'http://[::1]:11434', 'https://127.0.0.1', 'http://127.0.0.1.evil.test', 'http://a:b@127.0.0.1', 'http://192.168.0.2', 'x'], (u: string) => isLoopbackUrl(u));
add('isOllamaModelName', ['mistral:7b', 'hf.co/a/b:Q4', '-x', '', 'a b', 3], (n: unknown) => isOllamaModelName(n));
add('parseOllamaTags', [null, { models: [{ name: 'z:1', size: 5, details: { parameter_size: '7B' } }, { model: 'a:2' }, { name: 'nomic-embed-text' }, { name: '-bad' }] }], (j: unknown) => parseOllamaTags(j));
const md = buildTranscript(parseSubtitles(vtt), { title: 'T', source: 's', lang: 'fr', note: 'n' });
add('transcriptToPlainText', [md], (t: string) => transcriptToPlainText(t));
add('splitForSummary', [['a\nb\nc', 500], [`${'x'.repeat(1200)}\n${'y'.repeat(300)}\nz`, 500], [`${'m '.repeat(200)}\n${'n '.repeat(200)}`, 500], ['', 500]] as [string, number][], ([t, n]) => splitForSummary(t, n));
add('buildSummaryPrompt', [{ title: 'T', text: 'x' }, { title: 'T', text: 'x', part: 2, total: 3 }], (o: { title: string; text: string }) => buildSummaryPrompt(o));
add('buildMergePrompt', [{ title: 'T', partials: [' a ', 'b'] }], (o) => buildMergePrompt(o));
add('cleanModelOutput', ['<think>x</think> Bonjour ', '<think>sans fin', ' ok '], (t: string) => cleanModelOutput(t));
add('buildSummaryMarkdown', [{ title: 'T', model: 'm:1', summary: ' s ', source: 'https://example.com' }], (o) => buildSummaryMarkdown({ ...o, date: new Date('2026-12-25T10:00:00Z') }));
add('summaryPathFor', ['C:\\a.transcription.md', 'C:\\a.md', 'C:\\a'], (p: string) => summaryPathFor(p));

describe('cas communs avec le cœur Dart', () => {
  it.each(Object.keys(table))('%s', async (name) => {
    const { fn, inputs } = table[name]!;
    await expect(`${JSON.stringify(cases(fn as (i: unknown) => unknown, inputs), null, 2)}\n`).toMatchFileSnapshot(`./fixtures/shared/${name}.json`);
  });
});
