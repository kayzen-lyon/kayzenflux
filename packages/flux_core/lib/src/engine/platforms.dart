/// Plateformes reconnues dans une page : l'adresse du lecteur intégré devient celle de la vidéo.
library;

final _youtubeId = RegExp(r'^[\w-]{11}$');
final _digits = RegExp(r'^\d+$');
final _slug = RegExp(r'^[\w-]+$');

String? platformUrlFromId(String platform, String id) => switch (platform) {
      'youtube' when _youtubeId.hasMatch(id) => 'https://www.youtube.com/watch?v=$id',
      'vimeo' when _digits.hasMatch(id) => 'https://player.vimeo.com/video/$id',
      'dailymotion' when _slug.hasMatch(id) => 'https://www.dailymotion.com/video/$id',
      _ => null,
    };

/// Adresse de lecture, ou null si le lien ne désigne pas une vidéo précise (chaîne, accueil, autre site).
String? platformUrl(Uri u) {
  try {
    return _platformUrl(u);
  } on FormatException {
    // Ancien encodage dans l'adresse (« %E9 ») : illisible en UTF-8, donc pas une plateforme connue.
    return null;
  }
}

String? _platformUrl(Uri u) {
  final host = u.host.toLowerCase().replaceFirst(RegExp(r'^(www|m)\.'), '');
  final s = [for (final x in u.pathSegments) if (x.isNotEmpty) x];
  String? at(int i) => i < s.length ? s[i] : null;
  final q = u.queryParameters;
  String? nested(String? target) {
    final uri = Uri.tryParse(target ?? '');
    return uri != null && (uri.isScheme('https') || uri.isScheme('http')) && uri.host.isNotEmpty && uri.host != u.host ? '$uri' : null;
  }

  switch (host) {
    case 'youtube.com' || 'youtube-nocookie.com' || 'music.youtube.com':
      if (at(0) == 'embed' && (at(1) == 'videoseries' || at(1) == null)) return _slug.hasMatch(q['list'] ?? '') ? 'https://www.youtube.com/playlist?list=${q['list']}' : null;
      return platformUrlFromId('youtube', at(0) == 'watch' ? q['v'] ?? '' : const {'embed', 'shorts', 'live', 'v'}.contains(at(0)) ? at(1) ?? '' : '');
    case 'youtu.be':
      return platformUrlFromId('youtube', at(0) ?? '');
    case 'player.vimeo.com':
      return at(0) == 'video' && _digits.hasMatch(at(1) ?? '') ? 'https://player.vimeo.com/video/${at(1)}${_slug.hasMatch(q['h'] ?? '') ? '?h=${q['h']}' : ''}' : null;
    case 'vimeo.com':
      return _digits.hasMatch(at(0) ?? '') ? '$u' : null;
    case 'dailymotion.com' || 'geo.dailymotion.com':
      final id = at(0) == 'embed' ? at(2) : at(0) == 'video' ? at(1) : (at(0) ?? '').startsWith('player') ? q['video'] : null;
      return platformUrlFromId('dailymotion', id ?? '');
    case 'dai.ly':
      return platformUrlFromId('dailymotion', at(0) ?? '');
    case 'w.soundcloud.com':
      return nested(q['url']);
    case 'soundcloud.com':
      return s.length >= 2 && !const {'discover', 'pages', 'search', 'you'}.contains(s[0]) ? '$u' : null;
    case 'facebook.com':
      if (at(0) == 'plugins') return nested(q['href']) ?? ((q['href'] ?? '').startsWith('https://www.facebook.com/') ? q['href'] : null);
      return s.contains('videos') || at(0) == 'reel' || (at(0) == 'watch' && q['v'] != null) ? '$u' : null;
    case 'rumble.com':
      return at(0) == 'embed' || RegExp(r'^v\w+-.*\.html$').hasMatch(at(0) ?? '') ? '$u' : null;
    case 'odysee.com':
      return s.length >= 2 && ((at(0)!.startsWith('@')) || (at(0) == r'$' && at(1) == 'embed')) ? '$u' : null;
    case 'bitchute.com' || 'streamable.com' || 'crowdbunker.com':
      return host == 'streamable.com' ? (_slug.hasMatch(at(0) ?? '') ? '$u' : null) : (const {'video', 'embed', 'v'}.contains(at(0)) && s.length > 1 ? '$u' : null);
    case 'player.twitch.tv':
      return q['video'] != null ? 'https://www.twitch.tv/videos/${q['video']!.replaceFirst('v', '')}' : q['channel'] != null && _slug.hasMatch(q['channel']!) ? 'https://www.twitch.tv/${q['channel']}' : null;
    case 'twitch.tv':
      return at(0) == 'videos' && s.length > 1 || at(1) == 'clip' ? '$u' : null;
    case 'tiktok.com':
      return at(1) == 'video' ? '$u' : at(0) == 'embed' && _digits.hasMatch(s.last) ? 'https://www.tiktok.com/@_/video/${s.last}' : null;
    case 'instagram.com':
      return const {'reel', 'tv'}.contains(at(0)) && s.length > 1 ? '$u' : null;
    case 'ok.ru':
      return const {'videoembed', 'video'}.contains(at(0)) ? '$u' : null;
    case 'vk.com' || 'vkvideo.ru':
      return at(0) == 'video_ext.php' || RegExp(r'^video-?\d').hasMatch(at(0) ?? '') ? '$u' : null;
    case 'archive.org':
      return at(0) == 'embed' && s.length > 1 ? 'https://archive.org/details/${s[1]}' : null;
  }
  // PeerTube : un même logiciel sur des centaines de sites.
  if (at(0) == 'videos' && at(1) == 'embed' && RegExp(r'^[0-9a-f-]{36}$|^\w{22}$').hasMatch(at(2) ?? '')) return '$u';
  return null;
}

String? platformThumbnail(String url) {
  final id = RegExp(r'^https://www\.youtube\.com/watch\?v=([\w-]{11})$').firstMatch(url)?.group(1);
  return id == null ? null : 'https://i.ytimg.com/vi/$id/mqdefault.jpg';
}
