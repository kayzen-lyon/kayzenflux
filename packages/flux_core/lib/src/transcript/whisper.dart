import 'dart:math';

import '../convert/probe.dart';
import '../engine/errors.dart';
import 'subtitles.dart';

/// Transcription locale avec whisper.cpp : logique pure. Sources officielles et
/// empreintes identiques à packages/core/src/whisper.ts (contrôlées par les cas communs).
const whisperRelease = 'b5454';

final class WhisperAsset {
  const WhisperAsset({required this.file, required this.url, required this.sha256, required this.bytes, this.exactSize = true});
  final String file;
  final String url;
  final String sha256;
  final int bytes;

  /// Taille exacte, ou seulement approchée (page de publication GitHub).
  final bool exactSize;
}

/// Moteur officiel par système et processeur. macOS n'en a pas : il est livré avec l'application.
const whisperEngines = {
  'windows-x64': WhisperAsset(
    file: 'whisper-bin-x64.zip',
    url: 'https://github.com/ggml-org/whisper.cpp/releases/download/$whisperRelease/whisper-bin-x64.zip',
    sha256: '6ba69e3482d7826214f90a6a9c84ca07782aec1e1d0c6a7c30c994fd5d816ccb',
    bytes: 8520000,
    exactSize: false,
  ),
  'linux-x64': WhisperAsset(
    file: 'whisper-bin-ubuntu-x64.tar.gz',
    url: 'https://github.com/ggml-org/whisper.cpp/releases/download/$whisperRelease/whisper-bin-ubuntu-x64.tar.gz',
    sha256: 'a72becf15d7917f990f6313867a52638b82b7f9ef237fb0c980dac56a135781c',
    bytes: 9880000,
    exactSize: false,
  ),
};

enum WhisperModel {
  base('Base (multilingue)', 'Rapide, précision correcte. Recommandé pour la plupart des ordinateurs.',
      WhisperAsset(file: 'ggml-base.bin', url: 'https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.bin', sha256: '60ed5bc3dd14eea856493d334349b405782ddcaf0028d4b5df4088345fba2efe', bytes: 147951465)),
  small('Small (multilingue)', 'Plus précis, environ 3 fois plus lent que Base.',
      WhisperAsset(file: 'ggml-small.bin', url: 'https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-small.bin', sha256: '1be3a9b2063867b937e64e2ec7483364a79917e157fa98c5d94b5c1fffea987b', bytes: 487601967));

  const WhisperModel(this.label, this.hint, this.asset);
  final String label;
  final String hint;
  final WhisperAsset asset;

  static WhisperModel? tryParse(Object? v) => values.asNameMap()[v];
}

const whisperLanguages = {
  'auto': 'Détection automatique',
  'fr': 'Français',
  'en': 'Anglais',
  'es': 'Espagnol',
  'de': 'Allemand',
  'it': 'Italien',
  'pt': 'Portugais',
  'ar': 'Arabe',
};

bool sha256Matches(String actual, String? expected) {
  final hex = RegExp(r'^[a-f0-9]{64}$', caseSensitive: false);
  return expected != null && hex.hasMatch(actual) && hex.hasMatch(expected) && actual.toLowerCase() == expected.toLowerCase();
}

/// Modèle préféré s'il est installé, sinon le plus léger installé, sinon null.
WhisperModel? selectWhisperModel(WhisperModel preferred, Iterable<WhisperModel> installed) {
  if (installed.contains(preferred)) return preferred;
  return WhisperModel.values.where(installed.contains).firstOrNull;
}

/// Tous les cœurs sauf un, entre 1 et 8.
int whisperThreads(int cpuCount) => max(1, min(8, cpuCount - 1));

/// WAV PCM 16 bits, 16 kHz, mono : format attendu par whisper.cpp.
List<String> buildAudioExtractArgs(String input, String output) => [
      '-hide_banner', '-nostdin', '-loglevel', 'error', '-y', '-i', requireAbsolute(input, 'le fichier source'),
      '-vn', '-ac', '1', '-ar', '16000', '-c:a', 'pcm_s16le', '-f', 'wav', requireAbsolute(output, 'le fichier audio temporaire'),
    ];

List<String> buildWhisperArgs({required String modelPath, required String wavPath, required String outputBase, required String language, required int threads}) {
  if (!whisperLanguages.containsKey(language)) throw const FluxException('language', 'Langue de transcription non prise en charge.');
  return [
    '-m', requireAbsolute(modelPath, 'le modèle'),
    '-f', requireAbsolute(wavPath, 'le fichier audio'),
    '-l', language,
    '-t', '${threads >= 1 && threads <= 64 ? threads : 1}',
    '-osrt', '-of', requireAbsolute(outputBase, 'la sortie'), '-pp',
  ];
}

int? parseWhisperProgress(String line) {
  final n = int.tryParse(RegExp(r'progress\s*=\s*(\d{1,3})\s*%').firstMatch(line)?.group(1) ?? '');
  return n != null && n <= 100 ? n : null;
}

String? parseWhisperLanguage(String line) =>
    RegExp(r'auto-detected language:\s*([a-z]{2,3})\b', caseSensitive: false).firstMatch(line)?.group(1)?.toLowerCase();

final _token = RegExp(r'^\s*[\[(]\s*(?:BLANK_AUDIO|_[A-Z]+_?\d*|SILENCE|NO_SPEECH)\s*[\])]\s*$', caseSensitive: false);

List<Cue> parseWhisperSrt(String content) => [
      for (final c in parseSubtitles(content))
        if (c.text.replaceAll(RegExp(r'\[BLANK_AUDIO\]', caseSensitive: false), '').replaceAll(RegExp(r'\s+'), ' ').trim() case final t
            when t.isNotEmpty && !_token.hasMatch(t))
          Cue(c.start, t),
    ];

String whisperNote(WhisperModel m) => 'Transcription automatique générée sur cet ordinateur par whisper.cpp (modèle ${m.name}) : elle peut contenir des erreurs.';

/// Messages d'erreur de la transcription, par code.
const transcriptionMessages = {
  'not_installed': 'Le moteur ou le modèle de transcription n’est pas installé (Paramètres > Transcription locale).',
  'busy': 'Un téléchargement de composant est déjà en cours.',
  'download_failed': 'Le téléchargement du composant a échoué. Vérifiez votre connexion puis réessayez.',
  'size_mismatch': 'Le fichier téléchargé n’a pas la taille attendue : il a été supprimé.',
  'checksum_mismatch': 'Empreinte SHA-256 invalide : le fichier téléchargé a été supprimé par sécurité.',
  'extract_failed': 'L’archive du moteur n’a pas pu être décompressée.',
  'engine_broken': 'Le moteur officiel ne démarre pas sur ce système (bibliothèques manquantes ou système trop ancien).',
  'audio_failed': 'L’extraction de l’audio a échoué (ffmpeg).',
  'whisper_failed': 'La reconnaissance vocale a échoué.',
  'empty': 'Aucune parole n’a été détectée dans ce fichier.',
  'cancelled': 'Transcription annulée.',
  'missing_file': 'Fichier introuvable : il a été déplacé ou supprimé.',
};

FluxException transcriptionError(String code) => FluxException(code, transcriptionMessages[code]!);
