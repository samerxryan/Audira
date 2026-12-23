import 'dart:convert';

import 'package:http/http.dart' as http;

import 'format.dart';
import 'models.dart';
import 'ytm_api.dart';

class LyricsApi {
  LyricsApi({http.Client? client, required YtmApi ytm})
    : _client = client ?? http.Client(),
      _ytm = ytm;
  final http.Client _client;
  final YtmApi _ytm;

  static const _proxy = 'https://lyrics.aerimusic.app/v2/lyrics';
  static const _lrclib = 'https://lrclib.net/api/search';

  Future<LyricsDoc?> fetch(Track track) async {
    final names = lyricsNames(
      title: track.title,
      artists: track.artists.map((a) => a.name).toList(),
    );
    final duration = track.duration ?? 0;
    // 1) Better Lyrics proxy
    try {
      final doc = await _fromProxy(
        videoId: track.id,
        song: names.song,
        artist: names.artist,
        duration: duration,
      );
      if (doc != null && doc.isUsable) return doc;
    } catch (_) {
      // fall through
    }
    // 2) Direct LRCLib
    try {
      final doc = await _fromLrclib(
        song: names.song,
        artist: names.artist,
        duration: duration,
      );
      if (doc != null && doc.isUsable) return doc;
    } catch (_) {}
    // 3) YouTube Music plain lyrics
    try {
      final text = await _ytm.lyricsBrowseText(track.id);
      if (text != null && text.trim().isNotEmpty) {
        final lines = text.split('\n').map((l) => l.trimRight()).toList();
        return LyricsDoc(source: 'YouTube Music', synced: false, plain: lines);
      }
    } catch (_) {}
    return null;
  }

  Future<LyricsDoc?> _fromProxy({
    required String videoId,
    required String song,
    required String artist,
    required int duration,
  }) async {
    final resp = await _client
        .post(
          Uri.parse(_proxy),
          headers: const {
            'content-type': 'application/x-www-form-urlencoded',
            'user-agent': 'Audira-Mobile/1.0',
            'accept': 'text/event-stream, text/plain, */*',
          },
          body: {
            'videoId': videoId,
            'song': song,
            'artist': artist,
            'duration': duration.toString(),
            'album': '',
            'alwaysFetchMetadata': 'false',
          },
        )
        .timeout(const Duration(seconds: 20));
    if (resp.statusCode != 200) return null;
    // Lyrics are UTF-8; do not rely on the response's charset header.
    final body = utf8.decode(resp.bodyBytes, allowMalformed: true);
    LyricsDoc? best;
    String? currentEvent;
    final dataLines = <String>[];

    void flushEvent() {
      if (currentEvent == null) {
        dataLines.clear();
        return;
      }
      final data = dataLines.join('\n').trim();
      final event = currentEvent;
      currentEvent = null;
      dataLines.clear();
      if (event != 'provider' || data.isEmpty) return;
      try {
        final decoded = jsonDecode(data);
        if (decoded is! Map) return;
        final provider = (decoded['provider'] as String? ?? '').toLowerCase();
        final results = decoded['results'];
        final doc = _docFromProvider(provider, results);
        if (doc == null || !doc.isUsable) return;
        best = _pickBetter(best, doc);
      } catch (_) {}
    }

    for (final rawLine in const LineSplitter().convert(body)) {
      final line = rawLine.replaceAll('\r', '');
      if (line.isEmpty) {
        flushEvent();
        continue;
      }
      if (line.startsWith('event:')) {
        currentEvent = line.substring(6).trim();
      } else if (line.startsWith('data:')) {
        dataLines.add(line.substring(5).trimLeft());
      }
    }
    flushEvent();
    return best;
  }

  LyricsDoc? _pickBetter(LyricsDoc? current, LyricsDoc candidate) {
    if (current == null) return candidate;
    int score(LyricsDoc d) {
      var s = 0;
      if (d.synced && d.lines.isNotEmpty) s += 100;
      if (d.plain.isNotEmpty) s += 10;
      // Prefer word-synced sources slightly? we don't detect words; prefer lrclib/golyrics/spicy
      switch (d.source.toLowerCase()) {
        case 'lrclib':
          s += 8;
          break;
        case 'better lyrics':
        case 'spicy':
          s += 7;
          break;
        case 'kugou':
          s += 5;
          break;
      }
      s += (d.lines.length).clamp(0, 20);
      return s;
    }

    return score(candidate) >= score(current) ? candidate : current;
  }

  LyricsDoc? _docFromProvider(String provider, dynamic results) {
    if (results is! Map) return null;
    final map = Map<String, dynamic>.from(results);
    switch (provider) {
      case 'lrclib':
        final synced = map['synced'] as String?;
        final plain = map['plain'] as String?;
        final lines = synced != null && synced.trim().isNotEmpty
            ? parseLrc(synced)
            : const <LyricsLine>[];
        final plainLines = plain != null && plain.trim().isNotEmpty
            ? const LineSplitter()
                  .convert(plain)
                  .map((e) => e.trimRight())
                  .where((e) => e.trim().isNotEmpty)
                  .toList()
            : const <String>[];
        if (lines.isNotEmpty) {
          return LyricsDoc(
            source: 'LRCLib',
            synced: true,
            lines: lines,
            plain: plainLines,
          );
        }
        if (plainLines.isNotEmpty) {
          return LyricsDoc(source: 'LRCLib', synced: false, plain: plainLines);
        }
        return null;
      case 'kugou':
        final raw = map['lyrics'];
        final lrc =
            _extractJsonStringField(raw, 'lyrics') ??
            (raw is String ? raw : null);
        if (lrc == null) return null;
        final lines = parseLrc(lrc);
        if (lines.isEmpty) return null;
        return LyricsDoc(source: 'Kugou', synced: true, lines: lines);
      case 'golyrics':
      case 'spicy':
        final raw = map['lyrics'];
        String? ttml = _extractJsonStringField(raw, 'ttml');
        ttml ??= raw is String ? raw : null;
        if (ttml == null) return null;
        final lines = parseTtml(ttml);
        if (lines.isNotEmpty) {
          return LyricsDoc(
            source: provider == 'spicy' ? 'Better Lyrics' : 'GoLyrics',
            synced: true,
            lines: lines,
          );
        }
        // Sometimes TTML is wrapped strangely; try LRC.
        final lrcLines = parseLrc(ttml);
        if (lrcLines.isNotEmpty) {
          return LyricsDoc(source: provider, synced: true, lines: lrcLines);
        }
        return null;
      case 'qq':
        // QQ returns QRC XML which is harder to parse reliably; skip for now.
        return null;
      default:
        // Try common shapes.
        final synced = map['synced'] as String?;
        if (synced != null) {
          final lines = parseLrc(synced);
          if (lines.isNotEmpty) {
            return LyricsDoc(source: provider, synced: true, lines: lines);
          }
        }
        return null;
    }
  }

  String? _extractJsonStringField(dynamic raw, String field) {
    if (raw is! String) return null;
    final s = raw.trim();
    if (!s.startsWith('{')) return null;
    try {
      final decoded = jsonDecode(s);
      if (decoded is Map && decoded[field] is String) {
        return decoded[field] as String;
      }
    } catch (_) {}
    return null;
  }

  Future<LyricsDoc?> _fromLrclib({
    required String song,
    required String artist,
    required int duration,
  }) async {
    if (song.isEmpty || artist.isEmpty) return null;
    final uri = Uri.parse(
      _lrclib,
    ).replace(queryParameters: {'track_name': song, 'artist_name': artist});
    final resp = await _client
        .get(
          uri,
          headers: const {
            'user-agent': 'Audira-Mobile/1.0',
            'accept': 'application/json',
          },
        )
        .timeout(const Duration(seconds: 15));
    if (resp.statusCode != 200) return null;
    final decoded = jsonDecode(
      utf8.decode(resp.bodyBytes, allowMalformed: true),
    );
    if (decoded is! List) return null;
    Map<String, dynamic>? best;
    int? bestDelta;
    for (final item in decoded) {
      if (item is! Map) continue;
      final m = Map<String, dynamic>.from(item);
      final synced = m['syncedLyrics'] as String?;
      final plain = m['plainLyrics'] as String?;
      if ((synced == null || synced.trim().isEmpty) &&
          (plain == null || plain.trim().isEmpty)) {
        continue;
      }
      final dur = (m['duration'] as num?)?.round();
      final delta = (dur != null && duration > 0)
          ? (dur - duration).abs()
          : 9999;
      if (duration > 0 && delta > 3) continue;
      if (best == null ||
          delta < (bestDelta ?? 99999) ||
          (delta == bestDelta &&
              (synced?.isNotEmpty ?? false) &&
              !((best['syncedLyrics'] as String?)?.isNotEmpty ?? false))) {
        best = m;
        bestDelta = delta;
      }
    }
    if (best == null) return null;
    final synced = best['syncedLyrics'] as String?;
    final plain = best['plainLyrics'] as String?;
    final lines = synced != null && synced.trim().isNotEmpty
        ? parseLrc(synced)
        : const <LyricsLine>[];
    final plainLines = plain != null && plain.trim().isNotEmpty
        ? const LineSplitter()
              .convert(plain)
              .map((e) => e.trimRight())
              .where((e) => e.trim().isNotEmpty)
              .toList()
        : const <String>[];
    if (lines.isNotEmpty) {
      return LyricsDoc(
        source: 'LRCLib',
        synced: true,
        lines: lines,
        plain: plainLines,
      );
    }
    if (plainLines.isNotEmpty) {
      return LyricsDoc(source: 'LRCLib', synced: false, plain: plainLines);
    }
    return null;
  }
}

List<LyricsLine> parseLrc(String text) {
  final out = <LyricsLine>[];
  int? offsetMs;
  for (final raw in const LineSplitter().convert(text)) {
    final line = raw.trimRight();
    if (line.isEmpty) continue;
    final meta = RegExp(r'^\[([a-zA-Z#]+):([^\]]*)\]$').firstMatch(line.trim());
    if (meta != null) {
      final tag = meta.group(1)!.toLowerCase();
      final value = meta.group(2)!.trim();
      if (tag == 'offset') {
        offsetMs = int.tryParse(value);
      }
      continue;
    }
    final stamps = <Duration>[];
    var rest = line;
    final stampRe = RegExp(r'^\[(\d{1,2}):(\d{2})(?:[\.:](\d{1,3}))?\]');
    while (true) {
      final m = stampRe.firstMatch(rest);
      if (m == null) break;
      final min = int.tryParse(m.group(1)!) ?? 0;
      final sec = int.tryParse(m.group(2)!) ?? 0;
      final fracStr = m.group(3) ?? '0';
      var ms = int.tryParse(fracStr.padRight(3, '0').substring(0, 3)) ?? 0;
      if (fracStr.length == 2) ms = (int.tryParse(fracStr) ?? 0) * 10;
      if (fracStr.length == 1) ms = (int.tryParse(fracStr) ?? 0) * 100;
      stamps.add(Duration(minutes: min, seconds: sec, milliseconds: ms));
      rest = rest.substring(m.end);
    }
    if (stamps.isEmpty) continue;
    final textLine = rest.trim();
    if (textLine.isEmpty) continue;
    for (final stamp in stamps) {
      final adjusted = stamp + Duration(milliseconds: offsetMs ?? 0);
      final safe = adjusted.isNegative ? Duration.zero : adjusted;
      out.add(LyricsLine(time: safe, text: textLine));
    }
  }
  out.sort((a, b) => a.time.compareTo(b.time));
  return out;
}

List<LyricsLine> parseTtml(String xml) {
  final out = <LyricsLine>[];
  // Very small TTML parser: capture <p ... begin="..." ...> ... </p>
  final pRe = RegExp(r'<p\b([^>]*)>(.*?)</p>', dotAll: true);
  for (final m in pRe.allMatches(xml)) {
    final attrs = m.group(1) ?? '';
    final body = m.group(2) ?? '';
    final begin = _attr(attrs, 'begin');
    if (begin == null) continue;
    final t = _parseTtmlTime(begin);
    if (t == null) continue;
    var text = body
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<[^>]+>'), '')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .trim();
    // Decode basic numeric entities.
    text = text.replaceAllMapped(RegExp(r'&#(\d+);'), (m) {
      final n = int.tryParse(m.group(1)!);
      if (n == null) return m.group(0)!;
      return String.fromCharCode(n);
    });
    if (text.isEmpty) continue;
    out.add(LyricsLine(time: t, text: text));
  }
  out.sort((a, b) => a.time.compareTo(b.time));
  // Deduplicate identical timestamps+text
  final dedup = <LyricsLine>[];
  for (final l in out) {
    if (dedup.isNotEmpty &&
        dedup.last.time == l.time &&
        dedup.last.text == l.text) {
      continue;
    }
    dedup.add(l);
  }
  return dedup;
}

String? _attr(String attrs, String name) {
  final re = RegExp('''$name\\s*=\\s*["']([^"']+)["']''');
  return re.firstMatch(attrs)?.group(1);
}

Duration? _parseTtmlTime(String v) {
  final s = v.trim();
  // hh:mm:ss.mmm or mm:ss.mmm or seconds
  if (s.endsWith('s') && !s.contains(':')) {
    final n = double.tryParse(s.substring(0, s.length - 1));
    if (n == null) return null;
    return Duration(milliseconds: (n * 1000).round());
  }
  if (s.contains(':')) {
    final parts = s.split(':');
    if (parts.length == 3) {
      final h = int.tryParse(parts[0]) ?? 0;
      final m = int.tryParse(parts[1]) ?? 0;
      final sec = double.tryParse(parts[2]) ?? 0;
      return Duration(
        milliseconds: (h * 3600000 + m * 60000 + sec * 1000).round(),
      );
    }
    if (parts.length == 2) {
      final m = int.tryParse(parts[0]) ?? 0;
      final sec = double.tryParse(parts[1]) ?? 0;
      return Duration(milliseconds: (m * 60000 + sec * 1000).round());
    }
  }
  final n = double.tryParse(s);
  if (n != null) return Duration(milliseconds: (n * 1000).round());
  return null;
}
