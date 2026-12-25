/// Traduit les messages du moteur en messages clairs, avec une action proposée.
enum EngineErrorCode {
  drm, private, unavailable, geo, age, login, blocked, refused, unsupported, network, rateLimited, ffmpeg, format, disk, live, unknown
}

/// Action proposée à côté du message d'erreur.
enum ErrorAction { none, retry, updateEngine, openSettings }

final class FriendlyError {
  const FriendlyError(this.code, this.message, this.action);
  final EngineErrorCode code;
  final String message;
  final ErrorAction action;
}

RegExp _r(String s) => RegExp(s, caseSensitive: false);

final _rules = <(RegExp, FriendlyError)>[
  (_r(r'drm|widevine|playready|fairplay'), const FriendlyError(EngineErrorCode.drm, 'Ce contenu est protégé (DRM). KAYZEN Flux ne télécharge jamais de contenu chiffré.', ErrorAction.none)),
  (_r(r'no space left|not enough space|disk full|errno 28'), const FriendlyError(EngineErrorCode.disk, 'Le disque est plein. Libérez de la place, puis réessayez.', ErrorAction.retry)),
  (_r(r'private video|is private'), const FriendlyError(EngineErrorCode.private, 'Cette vidéo est privée.', ErrorAction.none)),
  (_r(r'sign in to confirm your age|age[- ]restricted|inappropriate for some users'), const FriendlyError(EngineErrorCode.age, 'Contenu soumis à une restriction d’âge : non pris en charge.', ErrorAction.none)),
  (_r(r'not available in your country|geo.?restrict|blocked in your country'), const FriendlyError(EngineErrorCode.geo, 'Contenu indisponible dans votre pays.', ErrorAction.none)),
  (_r(r'confirm you.?re not a bot|not a robot|unusual traffic'), const FriendlyError(EngineErrorCode.rateLimited, 'Le site a temporairement bloqué les requêtes automatiques. Réessayez dans quelques minutes ou mettez à jour le moteur.', ErrorAction.updateEngine)),
  (_r(r'members[- ]only|join this channel|login required|requires (a )?login|sign in'), const FriendlyError(EngineErrorCode.login, 'Ce contenu nécessite un compte ou un abonnement : non pris en charge.', ErrorAction.none)),
  (_r(r'cloudflare|anti-?bot|unable to download webpage: http error 403'), const FriendlyError(EngineErrorCode.blocked, 'Ce site refuse les programmes de téléchargement. KAYZEN Flux ne contourne pas ce blocage.', ErrorAction.none)),
  (_r(r'unsupported url|no suitable (info)?extractor'), const FriendlyError(EngineErrorCode.unsupported, 'Ce site n’est pas pris en charge.', ErrorAction.none)),
  (_r(r'requested format is not available'), const FriendlyError(EngineErrorCode.format, 'Aucune piste ne correspond au format choisi. Essayez un autre conteneur ou le codec automatique.', ErrorAction.none)),
  (_r(r'live event will begin|premieres in|this live event has ended'), const FriendlyError(EngineErrorCode.live, 'Ce direct n’est pas en cours pour le moment.', ErrorAction.retry)),
  (_r(r'http error 429|too many requests|rate.?limit'), const FriendlyError(EngineErrorCode.rateLimited, 'Le site limite temporairement les requêtes. Réessayez dans quelques minutes.', ErrorAction.retry)),
  (_r(r'video unavailable|has been removed|does not exist|404'), const FriendlyError(EngineErrorCode.unavailable, 'Ce contenu n’existe plus ou est indisponible.', ErrorAction.none)),
  (_r(r'ffmpeg|ffprobe'), const FriendlyError(EngineErrorCode.ffmpeg, 'Le composant de conversion (ffmpeg) est absent ou a échoué.', ErrorAction.retry)),
  (_r(r'unable to download video data: http error 403'), const FriendlyError(EngineErrorCode.refused, 'Le site a refusé d’envoyer le fichier. Réessayez dans un instant, ou mettez à jour le moteur.', ErrorAction.updateEngine)),
  (_r(r'unable to download|timed out|connection|proxy|resolve host|network'), const FriendlyError(EngineErrorCode.network, 'Problème de connexion. Vérifiez votre accès à Internet.', ErrorAction.retry)),
];

const _unknown = FriendlyError(EngineErrorCode.unknown, 'Le téléchargement a échoué. Mettez le moteur à jour puis réessayez.', ErrorAction.updateEngine);

FriendlyError classifyEngineError(String message) {
  for (final (re, error) in _rules) {
    if (re.hasMatch(message)) return error;
  }
  return _unknown;
}

/// Erreur destinée à l'utilisateur, avec un code stable.
class FluxException implements Exception {
  const FluxException(this.code, this.message);
  final String code;
  final String message;
  @override
  String toString() => message;
}
