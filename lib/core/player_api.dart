import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'models.dart';
import 'ytm_api.dart';

/// A player client profile, mirroring the desktop app's Rust `innertube::Client` table
/// (which in turn mirrors yt-dlp's client definitions).
class _PlayerClient {
  const _PlayerClient({
    required this.name,
    required this.id,
    required this.version,
    required this.ua,
    required this.model,
    required this.os,
    required this.osVersion,
  });

  final String name;
  final String id;
  final String version;
  final String ua;
  final String model;
  final String os;
  final String osVersion;
}

/// A playable audio stream resolved from the player endpoint.
class PlayerApi {
  PlayerApi({http.Client? client, YtmApi? ytm})
    : _client = client ?? http.Client(),
      _ytm = ytm;
  final http.Client _client;
  final YtmApi? _ytm;

  static const _origin = 'https://www.youtube.com';
  static const _webUa =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/136.0.0.0 Safari/537.36';

  /// visionOS player: Safari UA on macOS, matching the desktop app's `innertube::UA`.
  static const _visionOsUa =
      'Mozilla/5.0 (Macintosh; Intel Mac OS X 15_7_3) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.0 Safari/605.1.15';

  /// iOS Producer: plays songs visionOS says are unavailable (Made for Kids).
  static const _iosProducerUa =
      'com.google.ios.youtubeproducer/0.147.945 (iPhone16,2; U; CPU iOS 18_3_2 like Mac OS X;)';

  static const _visionClient = _PlayerClient(
    name: 'VISIONOS',
    id: '101',
    version: '1.02',
    ua: _visionOsUa,
    model: 'RealityDevice17,1',
    os: 'visionOS',
    osVersion: '26.5.23O471',
  );

  static const _iosProducerClient = _PlayerClient(
    name: 'IOS_PRODUCER',
    id: '92',
    version: '0.147.945',
    ua: _iosProducerUa,
    model: 'iPhone16,2',
    os: 'iPhone',
    osVersion: '18.3.2.22D82',
  );

  String _ownVisitor = '';

  /// Resolves a playable audio stream for [videoId]: the visionOS HLS audio
  /// playlist (AAC-LC, itag 234) when available, else a progressive file with
  /// the resolver's own User-Agent attached.
  Future<AudioStream> resolveAudio(
    String videoId, {
    bool highQuality = true,
  }) async {
    final visitor = await _visitor();
    final errors = <String>[];

    final vision = await _playerResponse(videoId, _visionClient, visitor);
    if (vision.response != null) {
      final hls = await _hlsStream(vision.response!, _visionClient);
      if (hls != null) return hls;
      final file = _progressiveStream(
        vision.response!,
        _visionClient,
        highQuality: highQuality,
      );
      if (file != null) return file;
      errors.add('visionOS: no audio format');
    } else {
      errors.add('visionOS: ${vision.error}');
    }

    final producer = await _playerResponse(
      videoId,
      _iosProducerClient,
      visitor,
    );
    if (producer.response != null) {
      final file = _progressiveStream(
        producer.response!,
        _iosProducerClient,
        highQuality: highQuality,
      );
      if (file != null) return file;
      errors.add('iOS producer: no audio format');
    } else {
      errors.add('iOS producer: ${producer.error}');
    }

    debugPrint('Audira player: no stream for $videoId (${errors.join('; ')})');
    throw Exception('No playable audio stream was found for this track.');
  }

  /// Saves a complete HLS audio rendition and its referenced segments locally.
  /// The returned playlist can be played by the mobile audio player offline.
  Future<String> downloadAudio(
    String videoId,
    Directory directory, {
    void Function(double)? onProgress,
  }) async {
    final stream = await resolveAudio(videoId);
    await directory.create(recursive: true);
    if (!stream.hls) {
      final response = await _client
          .get(Uri.parse(stream.url), headers: stream.headers)
          .timeout(const Duration(minutes: 3));
      if (response.statusCode != 200 || response.bodyBytes.isEmpty) {
        throw Exception(
          'Could not download the audio file (HTTP ${response.statusCode}).',
        );
      }
      if (stream.size > 0 && response.bodyBytes.length != stream.size) {
        throw Exception('The audio download was incomplete.');
      }
      final extension = stream.opus ? 'webm' : 'm4a';
      final path =
          '${directory.path}${Platform.pathSeparator}download.$extension';
      await File(path).writeAsBytes(response.bodyBytes, flush: true);
      onProgress?.call(1);
      return path;
    }
    final playlistResponse = await _client
        .get(Uri.parse(stream.url), headers: stream.headers)
        .timeout(const Duration(seconds: 30));
    if (playlistResponse.statusCode != 200) {
      throw Exception(
        'Could not download the audio playlist (HTTP ${playlistResponse.statusCode}).',
      );
    }
    final lines = const LineSplitter().convert(
      utf8.decode(playlistResponse.bodyBytes, allowMalformed: true),
    );
    if (!lines.contains('#EXT-X-ENDLIST')) {
      throw Exception('The audio stream did not provide a complete download.');
    }
    for (final line in lines) {
      if (line.startsWith('#EXT-X-KEY:') && !line.contains('METHOD=NONE')) {
        throw Exception(
          'This audio stream uses encryption that offline playback does not support yet.',
        );
      }
    }

    final playlistUri = Uri.parse(stream.url);
    final rewritten = <String>[];
    final assets = <({String name, Uri uri, bool map})>[];
    var segmentIndex = 0;
    for (final line in lines) {
      if (line.startsWith('#EXT-X-MAP:')) {
        final uriMatch = RegExp(r'URI="([^"]+)"').firstMatch(line);
        if (uriMatch == null) {
          throw Exception(
            'The audio playlist has an invalid initialization segment.',
          );
        }
        final name = 'init_${assets.length}.bin';
        assets.add((
          name: name,
          uri: playlistUri.resolve(uriMatch.group(1)!),
          map: true,
        ));
        rewritten.add(line.replaceFirst(uriMatch.group(0)!, 'URI="$name"'));
      } else if (line.isNotEmpty && !line.startsWith('#')) {
        final name = 'segment_${segmentIndex.toString().padLeft(5, '0')}.bin';
        segmentIndex++;
        assets.add((name: name, uri: playlistUri.resolve(line), map: false));
        rewritten.add(name);
      } else {
        rewritten.add(line);
      }
    }
    final segmentCount = assets.where((a) => !a.map).length;
    if (segmentCount == 0) {
      throw Exception('The audio playlist has no downloadable segments.');
    }

    try {
      var completed = 0;
      for (final asset in assets) {
        final response = await _client
            .get(asset.uri, headers: stream.headers)
            .timeout(const Duration(seconds: 45));
        if (response.statusCode != 200) {
          throw Exception(
            'Could not download an audio segment (HTTP ${response.statusCode}).',
          );
        }
        if (response.bodyBytes.isEmpty) {
          throw Exception('An audio segment was empty.');
        }
        await File(
          '${directory.path}${Platform.pathSeparator}${asset.name}',
        ).writeAsBytes(response.bodyBytes, flush: true);
        if (!asset.map) {
          completed++;
          onProgress?.call(completed / segmentCount);
        }
      }
      final playlistPath =
          '${directory.path}${Platform.pathSeparator}download.m3u8';
      await File(playlistPath).writeAsString(rewritten.join('\n'), flush: true);
      return playlistPath;
    } catch (_) {
      if (await directory.exists()) await directory.delete(recursive: true);
      rethrow;
    }
  }

  Future<String> _visitor() async {
    final api = _ytm;
    if (api != null) {
      try {
        final v = await api.visitorData();
        if (v.isNotEmpty) return v;
      } catch (_) {}
    }
    if (_ownVisitor.isNotEmpty) return _ownVisitor;
    try {
      final resp = await _client
          .get(
            Uri.parse('https://music.youtube.com/?hl=en'),
            headers: {
              'user-agent': _webUa,
              'accept':
                  'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
              'cookie': 'SOCS=CAISAiAD',
            },
          )
          .timeout(const Duration(seconds: 15));
      final m = RegExp(r'"VISITOR_DATA"\s*:\s*"([^"]+)"').firstMatch(resp.body);
      _ownVisitor = m?.group(1) ?? '';
    } catch (_) {}
    return _ownVisitor;
  }

  Future<({Map<String, dynamic>? response, String? error})> _playerResponse(
    String videoId,
    _PlayerClient client,
    String visitor,
  ) async {
    final uri = Uri.parse('$_origin/youtubei/v1/player?prettyPrint=false');
    final headers = <String, String>{
      'content-type': 'application/json',
      'accept': '*/*',
      'user-agent': client.ua,
      'x-youtube-client-name': client.id,
      'x-youtube-client-version': client.version,
      'x-goog-visitor-id': visitor,
      'origin': _origin,
    };
    final body = {
      'context': {
        'client': {
          'clientName': client.name,
          'clientVersion': client.version,
          'deviceMake': 'Apple',
          'deviceModel': client.model,
          'userAgent': client.ua,
          'osName': client.os,
          'osVersion': client.osVersion,
          'hl': _ytm?.hl ?? 'en',
          'gl': _ytm?.gl ?? 'US',
          'visitorData': visitor,
        },
      },
      'videoId': videoId,
      'contentCheckOk': true,
      'racyCheckOk': true,
    };

    try {
      final resp = await _client
          .post(uri, headers: headers, body: jsonEncode(body))
          .timeout(const Duration(seconds: 20));
      if (resp.statusCode != 200) {
        return (response: null, error: 'HTTP ${resp.statusCode}');
      }
      final decoded = jsonDecode(
        utf8.decode(resp.bodyBytes, allowMalformed: true),
      );
      if (decoded is! Map) {
        return (response: null, error: 'unexpected response');
      }
      final map = Map<String, dynamic>.from(decoded);
      final status = (map['playabilityStatus'] as Map?)?['status'];
      if (status != 'OK') {
        final reason = (map['playabilityStatus'] as Map?)?['reason'];
        return (
          response: null,
          error: '${status ?? 'UNPLAYABLE'}: ${reason ?? 'no reason'}',
        );
      }
      return (response: map, error: null);
    } catch (e) {
      return (response: null, error: e.toString());
    }
  }

  static List<Map<String, dynamic>> _formats(Map<String, dynamic> response) {
    final streaming = response['streamingData'];
    if (streaming is! Map) return const [];
    final formats = <Map<String, dynamic>>[];
    for (final key in ['adaptiveFormats', 'formats']) {
      final list = streaming[key];
      if (list is List) {
        for (final f in list) {
          if (f is Map) formats.add(Map<String, dynamic>.from(f));
        }
      }
    }
    return formats;
  }

  static Map<String, dynamic>? _formatByItag(
    List<Map<String, dynamic>> formats,
    int itag,
  ) {
    for (final f in formats) {
      if ((f['itag'] as num?)?.toInt() == itag) return f;
    }
    return null;
  }

  static String? _audioTrackId(Map<String, dynamic>? format) {
    final track = format?['audioTrack'];
    if (track is Map) {
      final id = track['id'];
      if (id is String && id.isNotEmpty) return id;
    }
    return null;
  }

  /// Resolves the itag 234 AAC audio rendition from the visionOS HLS manifest.
  /// Progressive visionOS URLs are cut off by YouTube after ~1 MiB, so HLS is
  /// the reliable route. Mirrors `innertube::hls_audio` in the Rust backend.
  Future<AudioStream?> _hlsStream(
    Map<String, dynamic> response,
    _PlayerClient client,
  ) async {
    final streaming = response['streamingData'];
    if (streaming is! Map) return null;
    final manifest = streaming['hlsManifestUrl'];
    if (manifest is! String || manifest.isEmpty) return null;

    try {
      final masterUri = Uri.parse(manifest);
      final master = await _getText(masterUri, client.ua);
      if (master == null) return null;

      final formats = _formats(response);
      final f140 = _formatByItag(formats, 140);
      final trackId = _audioTrackId(f140);
      final rendition = _hlsAudioPlaylist(master, '234', trackId);
      if (rendition == null || rendition.isEmpty) return null;
      final mediaUri = masterUri.resolve(rendition);
      final media = await _getText(mediaUri, client.ua);
      if (media == null || !media.contains('#EXTM3U')) return null;

      final durationMs =
          int.tryParse(f140?['approxDurationMs']?.toString() ?? '') ?? 0;
      final bitrate =
          (f140?['averageBitrate'] as num?)?.toInt() ??
          (f140?['bitrate'] as num?)?.toInt() ??
          128000;
      final size = int.tryParse(f140?['contentLength']?.toString() ?? '') ?? 0;
      return AudioStream(
        url: mediaUri.toString(),
        itag: 234,
        bitrate: bitrate,
        durationMs: durationMs,
        size: size,
        opus: false,
        hls: true,
        headers: {'User-Agent': client.ua},
      );
    } catch (e) {
      debugPrint('Audira player: HLS resolve failed: $e');
      return null;
    }
  }

  /// The URI of an HLS master playlist's audio rendition in [group]: the one
  /// matching [track] (an `audioTrack` id) when the song has dubs, else the
  /// first one with a URI. Mirrors `innertube::hls_audio_playlist`.
  static String? _hlsAudioPlaylist(String master, String group, String? track) {
    final groupNeedle = 'GROUP-ID="$group"';
    final lines = const LineSplitter().convert(master);
    final renditions = <String>[];
    for (final line in lines) {
      if (line.startsWith('#EXT-X-MEDIA:') &&
          line.contains('TYPE=AUDIO') &&
          line.contains(groupNeedle) &&
          line.contains('URI="')) {
        renditions.add(line);
      }
    }
    String? chosen;
    if (track != null && track.isNotEmpty) {
      final wanted = 'YT-EXT-AUDIO-CONTENT-ID="$track"';
      for (final line in renditions) {
        if (line.contains(wanted)) {
          chosen = line;
          break;
        }
      }
    }
    chosen ??= renditions.isEmpty ? null : renditions.first;
    if (chosen == null) return null;
    final start = chosen.indexOf('URI="');
    if (start < 0) return null;
    final rest = chosen.substring(start + 5);
    final end = rest.indexOf('"');
    if (end < 0) return null;
    return rest.substring(0, end);
  }

  Future<String?> _getText(Uri uri, String userAgent) async {
    try {
      final resp = await _client
          .get(uri, headers: {'user-agent': userAgent})
          .timeout(const Duration(seconds: 12));
      if (resp.statusCode != 200) {
        debugPrint(
          'Audira player: HLS fetch HTTP ${resp.statusCode} for ${uri.path}',
        );
        return null;
      }
      return resp.body;
    } catch (e) {
      debugPrint('Audira player: HLS fetch failed: $e');
      return null;
    }
  }

  AudioStream? _progressiveStream(
    Map<String, dynamic> response,
    _PlayerClient client, {
    required bool highQuality,
  }) {
    final formats = _formats(response);
    final candidates = formats.where((f) {
      final url = f['url'];
      final mime = (f['mimeType'] as String? ?? '').toLowerCase();
      if (url is! String || url.isEmpty) return false;
      if (!mime.startsWith('audio/')) return false;
      return true;
    }).toList();
    if (candidates.isEmpty) return null;

    final isIos = Platform.isIOS || Platform.isMacOS;
    int score(Map<String, dynamic> f) {
      final itag = (f['itag'] as num?)?.toInt() ?? 0;
      final mime = (f['mimeType'] as String? ?? '').toLowerCase();
      final bitrate =
          (f['averageBitrate'] as num?)?.toInt() ??
          (f['bitrate'] as num?)?.toInt() ??
          0;
      var s = 0;
      final isOpus =
          mime.contains('opus') || mime.contains('webm') || itag == 251;
      final isAac =
          mime.contains('mp4a') || mime.contains('mp4') || itag == 140;
      if (isIos) {
        if (isAac) s += 10000;
        if (isOpus) s += 2000;
      } else {
        if (isOpus) s += 10000;
        if (isAac) s += 8000;
      }
      if (itag == 251) s += 500;
      if (itag == 140) s += 400;
      if (itag == 250) s += 300;
      if (itag == 249) s += 200;
      if (highQuality) {
        s += (bitrate ~/ 1000).clamp(0, 500);
      } else {
        if (bitrate > 0 && bitrate <= 160000) s += 300;
        s += (bitrate ~/ 2000).clamp(0, 200);
      }
      return s;
    }

    candidates.sort((a, b) => score(b).compareTo(score(a)));
    final best = candidates.first;
    final itag = (best['itag'] as num?)?.toInt() ?? 0;
    final bitrate =
        (best['averageBitrate'] as num?)?.toInt() ??
        (best['bitrate'] as num?)?.toInt() ??
        0;
    final durMs = int.tryParse(best['approxDurationMs']?.toString() ?? '') ?? 0;
    final size = int.tryParse(best['contentLength']?.toString() ?? '') ?? 0;
    final mime = (best['mimeType'] as String? ?? '').toLowerCase();
    final opus = mime.contains('opus') || mime.contains('webm');
    return AudioStream(
      url: best['url'] as String,
      itag: itag,
      bitrate: bitrate,
      durationMs: durMs,
      size: size,
      opus: opus,
      headers: {'User-Agent': client.ua},
    );
  }
}
