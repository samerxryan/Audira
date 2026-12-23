import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;

import 'auth.dart';
import 'models.dart';
import 'ytm_parser.dart' as p;

class YtmApi {
  YtmApi({http.Client? client, AuthSession? session})
    : _client = client ?? http.Client(),
      _session = session;

  final http.Client _client;
  AuthSession? _session;
  String? _visitorData;
  String _clientVersion = '1.20251201.01.00';
  String hl = 'en';
  String gl = 'US';
  bool showVideosOnHome = false;

  AuthSession? get session => _session;
  bool get signedIn => _session != null && _session!.hasAuthCookie;

  void setSession(AuthSession? session) {
    _session = session;
  }

  void dispose() {
    _client.close();
  }

  static const _ua =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/136.0.0.0 Safari/537.36';
  static const _origin = 'https://music.youtube.com';

  Future<void> ensureWeb() async {
    if (_visitorData != null && _visitorData!.isNotEmpty) return;
    await refreshWeb();
  }

  /// The web session's visitor id, fetched on first use. The player endpoint
  /// expects the same visitor as the browse/search calls.
  Future<String> visitorData() async {
    await ensureWeb();
    return _visitorData ?? '';
  }

  Future<void> refreshWeb() async {
    final resp = await _client
        .get(
          Uri.parse('$_origin/?hl=$hl'),
          headers: {
            'user-agent': _ua,
            'accept':
                'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
            'accept-language': 'en-US,en;q=0.9',
            'cookie': 'SOCS=CAISAiAD',
          },
        )
        .timeout(const Duration(seconds: 20));
    if (resp.statusCode >= 400) {
      throw Exception(
        'Could not load YouTube Music (HTTP ${resp.statusCode}).',
      );
    }
    final body = resp.body;
    _visitorData = _extract(body, 'VISITOR_DATA') ?? _visitorData;
    _clientVersion =
        _extract(body, 'INNERTUBE_CLIENT_VERSION') ?? _clientVersion;
    if (_visitorData == null || _visitorData!.isEmpty) {
      // fallback: a known-ish empty state is still usable sometimes, but better throw
      _visitorData = _visitorData ?? '';
    }
  }

  static String? _extract(String body, String key) {
    final m = RegExp('"$key"\\s*:\\s*"([^"]+)"').firstMatch(body);
    return m?.group(1);
  }

  Future<Map<String, dynamic>> call(
    String endpoint,
    Map<String, dynamic> body, {
    bool auth = false,
  }) async {
    await ensureWeb();
    final authSession = auth ? _session : null;
    if (auth && (authSession == null || !authSession.hasAuthCookie)) {
      throw Exception('Sign in to use this feature.');
    }
    final payload = <String, dynamic>{
      'context': {
        'client': {
          'clientName': 'WEB_REMIX',
          'clientVersion': _clientVersion,
          'hl': hl,
          'gl': gl,
          'visitorData': authSession?.visitorData ?? _visitorData ?? '',
        },
        'user': {'lockedSafetyMode': false},
      },
      ...body,
    };

    Object? lastError;
    for (var attempt = 0; attempt < 4; attempt++) {
      try {
        final uri = Uri.parse(
          '$_origin/youtubei/v1/$endpoint?prettyPrint=false',
        );
        final headers = <String, String>{
          'content-type': 'application/json',
          'accept': '*/*',
          'user-agent': _ua,
          'origin': _origin,
          'x-origin': _origin,
          'x-youtube-client-name': '67',
          'x-youtube-client-version': _clientVersion,
        };
        final visitor = authSession?.visitorData ?? _visitorData;
        if (visitor != null && visitor.isNotEmpty) {
          headers['x-goog-visitor-id'] = visitor;
        }
        if (authSession != null) {
          headers.addAll(authSession.signedHeaders(origin: _origin));
        } else {
          headers['cookie'] = 'SOCS=CAISAiAD';
        }

        final resp = await _client
            .post(uri, headers: headers, body: jsonEncode(payload))
            .timeout(const Duration(seconds: 20));
        if (resp.statusCode == 200) {
          final decoded = jsonDecode(
            utf8.decode(resp.bodyBytes, allowMalformed: true),
          );
          if (decoded is Map<String, dynamic>) return decoded;
          if (decoded is Map) return Map<String, dynamic>.from(decoded);
          throw Exception('Unexpected response from YouTube Music.');
        }

        final retryable =
            resp.statusCode == 400 ||
            resp.statusCode == 403 ||
            resp.statusCode == 429 ||
            resp.statusCode >= 500;
        if (resp.statusCode == 400 && attempt == 0) {
          // Visitor/session can go stale.
          _visitorData = null;
          await refreshWeb();
          final newVisitor = _visitorData;
          ((payload['context'] as Map)['client'] as Map)['visitorData'] =
              authSession?.visitorData ?? newVisitor ?? '';
        }
        if (!retryable || attempt == 3) {
          throw Exception(_friendlyHttpError(resp.statusCode, resp.body));
        }
        lastError = Exception('HTTP ${resp.statusCode}');
      } on TimeoutException catch (e) {
        lastError = e;
        if (attempt == 3) rethrow;
      } on http.ClientException catch (e) {
        lastError = e;
        if (attempt == 3) rethrow;
      } catch (e) {
        lastError = e;
        final msg = e.toString();
        final retryable = msg.contains('HTTP 429') || msg.contains('HTTP 5');
        if (!retryable || attempt == 3) rethrow;
      }
      await Future<void>.delayed(_backoff(attempt));
    }
    throw lastError ?? Exception('Could not reach YouTube Music.');
  }

  Duration _backoff(int attempt) {
    final base = [500, 1500, 3000][attempt.clamp(0, 2)];
    final jitter = Random().nextInt(250);
    return Duration(milliseconds: base + jitter);
  }

  String _friendlyHttpError(int status, String body) {
    if (status == 401 || status == 403) {
      return 'YouTube Music rejected this request. If you are signed in, your cookie may have expired.';
    }
    if (status == 404) return 'This item could not be found.';
    if (status == 429) {
      return 'Too many requests. Please try again in a moment.';
    }
    if (status >= 500) return 'YouTube Music is having trouble right now.';
    // try to extract message
    try {
      final decoded = jsonDecode(body);
      final msg = p.at(decoded, ['error', 'message']);
      if (msg is String && msg.isNotEmpty) return msg;
    } catch (_) {}
    return 'YouTube Music request failed (HTTP $status).';
  }

  // ---------------------------- Home / Explore -----------------------------

  Future<HomePage> home({String? params}) async {
    final body = <String, dynamic>{'browseId': 'FEmusic_home'};
    if (params != null && params.isNotEmpty) body['params'] = params;
    final v = await call('browse', body, auth: signedIn);
    return p.parseHome(v, videos: showVideosOnHome);
  }

  Future<HomePage> homeMore(String continuation) async {
    final v = await call('browse', {
      'continuation': continuation,
    }, auth: signedIn);
    return p.parseHomeMore(v, videos: showVideosOnHome);
  }

  Future<List<MoodGroup>> moods() async {
    final v = await call('browse', {
      'browseId': 'FEmusic_moods_and_genres',
    }, auth: signedIn);
    return p.parseMoods(v);
  }

  Future<MoodPage> mood(String params) async {
    final v = await call('browse', {
      'browseId': 'FEmusic_moods_and_genres_category',
      'params': params,
    }, auth: signedIn);
    return p.parseMood(v, params);
  }

  Future<ExploreData> explore() async {
    final results = await Future.wait<Object?>([
      _capture(moods),
      _capture(_newAlbums),
      _capture(charts),
    ]);
    return ExploreData(
      moods: (results[0] as List?)?.cast<MoodGroup>() ?? const [],
      newAlbums: (results[1] as List?)?.cast<BrowseCard>() ?? const [],
      charts: results[2] is Charts ? results[2] as Charts : const Charts(),
    );
  }

  Future<List<BrowseCard>> _newAlbums() async {
    final v = await call('browse', {
      'browseId': 'FEmusic_new_releases_albums',
    }, auth: signedIn);
    return p.parseNewAlbums(v);
  }

  /// All new albums and singles shown by YouTube Music Explore.
  Future<List<BrowseCard>> newReleases() => _newAlbums();

  Future<Charts> charts() async {
    final v = await call('browse', {
      'browseId': 'FEmusic_charts',
      'params': 'sgYPRkVtdXNpY19leHBsb3Jl',
      'formData': {
        'selectedValues': [gl],
      },
    }, auth: false);
    return p.parseCharts(v);
  }

  // ------------------------------- Search ----------------------------------

  Future<SearchLead> searchLead(String query) async {
    final v = await call('search', {'query': query}, auth: signedIn);
    return p.parseSearchLead(v);
  }

  Future<SearchTracksPage> searchSongs(String query) async {
    final v = await call('search', {
      'query': query,
      'params': SearchFilter.songs.params,
    }, auth: signedIn);
    return p.parseSearchTracksPage(v);
  }

  Future<SearchTracksPage> searchVideos(String query) async {
    final v = await call('search', {
      'query': query,
      'params': SearchFilter.videos.params,
    }, auth: signedIn);
    return p.parseSearchTracksPage(v);
  }

  Future<SearchCardsPage> searchCards(String query, SearchFilter filter) async {
    final v = await call('search', {
      'query': query,
      'params': filter.params,
    }, auth: signedIn);
    return p.parseSearchCardsPage(v);
  }

  Future<SearchTracksPage> searchMore(String continuation) async {
    final v = await call('search', {
      'continuation': continuation,
    }, auth: signedIn);
    return p.parseSearchTracksPage(v);
  }

  // ------------------------------ Details ----------------------------------

  Future<CollectionPage?> album(String browseId) async {
    final v = await call('browse', {'browseId': browseId}, auth: signedIn);
    return p.parseAlbum(v, browseId);
  }

  Future<CollectionPage?> playlist(String playlistId) async {
    final browseId = playlistId.startsWith('VL') ? playlistId : 'VL$playlistId';
    final v = await call('browse', {'browseId': browseId}, auth: signedIn);
    return p.parsePlaylist(v, playlistId);
  }

  Future<TracksPage> playlistMore(String continuation) async {
    final v = await call('browse', {
      'continuation': continuation,
    }, auth: signedIn);
    return p.parsePlaylistContinuation(v);
  }

  Future<CollectionPage> likedSongs() async {
    if (!signedIn) {
      throw Exception('Sign in to see liked songs.');
    }
    final v = await call('browse', {
      'browseId': 'FEmusic_liked_videos',
    }, auth: true);
    return p.parseLibrarySongs(v);
  }

  Future<ArtistPage?> artist(String browseId) async {
    final v = await call('browse', {'browseId': browseId}, auth: signedIn);
    return p.parseArtist(v, browseId);
  }

  // ------------------------------- Account ---------------------------------

  /// The signed-in account's display name and avatar.
  Future<AccountInfo?> accountMenu() async {
    if (!signedIn) return null;
    final v = await call(
      'account/account_menu',
      const <String, dynamic>{},
      auth: true,
    );
    return p.parseAccountMenu(v);
  }

  // ------------------------------- Library ---------------------------------

  /// The account's saved playlists, newest activity first (for the sidebar/drawer).
  Future<List<BrowseCard>> savedPlaylists() async {
    if (!signedIn) return const [];
    return _savedPlaylists();
  }

  Future<LibraryData> library() async {
    if (!signedIn) return const LibraryData();
    final results = await Future.wait<Object?>([
      _capture(_savedPlaylists),
      _capture(_savedAlbums),
      _capture(_subscribedArtists),
      _capture(history),
    ]);
    return LibraryData(
      playlists: results[0] is List<BrowseCard>
          ? results[0] as List<BrowseCard>
          : const [],
      playlistsFailed: results[0] is! List<BrowseCard>,
      albums: results[1] is List<BrowseCard>
          ? results[1] as List<BrowseCard>
          : const [],
      albumsFailed: results[1] is! List<BrowseCard>,
      artists: results[2] is List<BrowseCard>
          ? results[2] as List<BrowseCard>
          : const [],
      artistsFailed: results[2] is! List<BrowseCard>,
      history: results[3] is List<Track> ? results[3] as List<Track> : const [],
    );
  }

  Future<Object?> _capture<T>(Future<T> Function() load) async {
    try {
      return await load();
    } catch (error) {
      return error;
    }
  }

  Future<List<BrowseCard>> _savedPlaylists() async {
    return _pagedGrid(
      '4qmFsgIrEhdGRW11c2ljX2xpa2VkX3BsYXlsaXN0cxoQZ2dNR0tnUUlBQkFCb0FZQg%3D%3D',
    );
  }

  Future<List<BrowseCard>> _savedAlbums() async {
    return _pagedGrid(
      '4qmFsgIoEhRGRW11c2ljX2xpa2VkX2FsYnVtcxoQZ2dNR0tnUUlBQkFCb0FZQg%3D%3D',
    );
  }

  Future<List<BrowseCard>> _pagedGrid(String initialContinuation) async {
    final first = await call('browse', {
      'continuation': initialContinuation,
    }, auth: true);
    final cards = <BrowseCard>[...p.parseSavedGrid(first)];
    var token = p.parseGridNextToken(first);
    for (var i = 0; i < 40 && token != null && token.isNotEmpty; i++) {
      final v = await call('browse', {'continuation': token}, auth: true);
      final page = p.parseGridContinuation(v);
      if (page.cards.isEmpty) break;
      cards.addAll(page.cards);
      token = page.continuation;
    }
    return cards;
  }

  Future<List<BrowseCard>> _subscribedArtists() async {
    final v = await call('browse', {
      'browseId': 'FEmusic_library_corpus_artists',
    }, auth: true);
    final cards = <BrowseCard>[...p.parseListCards(v)];
    var token = p.parseListNextToken(v);
    for (var i = 0; i < 40 && token != null && token.isNotEmpty; i++) {
      final next = await call('browse', {'continuation': token}, auth: true);
      final page = p.parseShelfListContinuation(next);
      if (page.cards.isEmpty) break;
      cards.addAll(page.cards);
      token = page.continuation;
    }
    return cards;
  }

  Future<List<Track>> history() async {
    if (!signedIn) return const [];
    final v = await call('browse', {
      'browseId': 'FEmusic_history',
      'params': 'oggECgIIAQ%3D%3D',
    }, auth: true);
    return p.parseHistory(v);
  }

  // -------------------------------- Radio ----------------------------------

  Future<List<Track>> radio(
    String videoId, {
    String? playlistId,
    int limit = 25,
  }) async {
    final body = <String, dynamic>{
      'enablePersistentPlaylistPanel': true,
      'isAudioOnly': true,
      'tunerSettingValue': 'AUTOMIX_SETTING_NORMAL',
    };
    if (playlistId != null && playlistId.isNotEmpty) {
      body['playlistId'] = playlistId;
      body['params'] = 'wAEB';
    } else {
      body['playlistId'] = 'RDAMVM$videoId';
      body['params'] = 'wAEB8gECeAE%3D';
    }
    final v = await call('next', body, auth: signedIn);
    var page = p.parseRadioNext(v);
    final out = <Track>[...page.tracks];
    var token = page.continuation;
    final seen = out.map((t) => t.id).toSet();
    for (
      var i = 0;
      i < 5 && out.length < limit && token != null && token.isNotEmpty;
      i++
    ) {
      final next = await call('next', {
        'continuation': token,
        'enablePersistentPlaylistPanel': true,
        'isAudioOnly': true,
      }, auth: signedIn);
      page = p.parseRadioContinuation(next);
      if (page.tracks.isEmpty) break;
      for (final t in page.tracks) {
        if (seen.add(t.id)) out.add(t);
      }
      token = page.continuation;
    }
    return out.take(limit).toList();
  }

  // ------------------------------- Actions ---------------------------------

  Future<void> setLike(String videoId, {required bool like}) async {
    if (!signedIn) throw Exception('Sign in to like songs.');
    await call('like/like', {
      'target': {'videoId': videoId},
      'likeStatus': like ? 'LIKE' : 'INDIFFERENT',
    }, auth: true);
  }

  // ------------------------------- Lyrics ----------------------------------

  Future<String?> lyricsBrowseText(String videoId) async {
    final watch = await call('next', {'videoId': videoId}, auth: false);
    final browseId = p.parseLyricsBrowseId(watch);
    if (browseId == null) return null;
    final page = await call('browse', {'browseId': browseId}, auth: false);
    return p.parseLyricsBrowseText(page);
  }
}
