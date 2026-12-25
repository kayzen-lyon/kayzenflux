import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flux_core/flux_core.dart';

import 'whisper_service.dart' show Cancellation;

typedef OllamaStatus = ({bool available, String? version, List<OllamaModel> models});

/// Client d'un serveur Ollama installé par l'utilisateur sur CET ordinateur. Aucune autre adresse n'est acceptée.
final class OllamaClient {
  OllamaClient([String base = ollamaDefaultUrl]) : _base = Uri.parse(base) {
    if (!isLoopbackUrl(base)) throw const FluxException('unavailable', 'Seul un serveur Ollama local (127.0.0.1) est autorisé.');
  }

  final Uri _base;
  static const _maxBody = 8 * 1024 * 1024;

  Future<OllamaStatus> status() async {
    try {
      final v = await _call('GET', '/api/version', timeout: const Duration(milliseconds: 1500));
      final t = await _call('GET', '/api/tags', timeout: const Duration(seconds: 3));
      return (available: true, version: v.json is Map ? (v.json as Map)['version'] as String? : null, models: parseOllamaTags(t.json));
    } catch (_) {
      return (available: false, version: null, models: const <OllamaModel>[]);
    }
  }

  Future<String> generate(String model, String prompt, {Cancellation? cancel}) async {
    if (!isOllamaModelName(model)) throw summaryError('model_missing');
    final r = await _call('POST', '/api/generate',
        payload: {'model': model, 'prompt': prompt, 'stream': false, 'options': {'temperature': 0.2, 'num_ctx': 8192}}, timeout: const Duration(minutes: 15), cancel: cancel);
    final body = r.json is Map ? r.json as Map : const {};
    if (r.status == 404 || '${body['error']}'.contains('not found')) throw summaryError('model_missing');
    if (r.status != 200 || body['response'] is! String) throw summaryError('bad_response');
    return body['response'] as String;
  }

  Future<({int status, Object? json})> _call(String method, String path, {Object? payload, required Duration timeout, Cancellation? cancel}) async {
    if (cancel?.isCancelled ?? false) throw summaryError('cancelled');
    // Jamais de serveur mandataire : la demande ne doit pas quitter l'ordinateur.
    final client = HttpClient()..findProxy = (_) => 'DIRECT';
    cancel?.onCancel(() => client.close(force: true));
    try {
      return await () async {
        final req = await client.openUrl(method, _base.resolve(path));
        req.followRedirects = false;
        if (payload != null) {
          req.headers.contentType = ContentType.json;
          req.add(utf8.encode(jsonEncode(payload)));
        }
        final res = await req.close();
        final b = BytesBuilder(copy: false);
        await for (final c in res) {
          b.add(c);
          if (b.length > _maxBody) throw summaryError('bad_response');
        }
        Object? json;
        try {
          json = jsonDecode(utf8.decode(b.takeBytes()));
        } on FormatException {
          json = null;
        }
        return (status: res.statusCode, json: json);
      }()
          .timeout(timeout);
    } on TimeoutException {
      throw summaryError('timeout');
    } on FluxException {
      rethrow;
    } catch (_) {
      throw summaryError(cancel?.isCancelled ?? false ? 'cancelled' : 'unavailable');
    } finally {
      client.close(force: true);
    }
  }
}
