import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

class AuthSession {
  const AuthSession({
    required this.cookie,
    required this.sessionIndex,
    this.pageId,
    this.visitorData,
  });

  final String cookie;
  final int sessionIndex;
  final String? pageId;
  final String? visitorData;

  bool get hasAuthCookie =>
      cookieValue(cookie, 'SAPISID') != null ||
      cookieValue(cookie, '__Secure-3PAPISID') != null;

  String? get accountUser => sessionIndex.toString();

  Map<String, String> signedHeaders({
    String origin = 'https://music.youtube.com',
  }) {
    final ts = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final parts = <String>[];
    void add(String scheme, String name) {
      final sid = cookieValue(cookie, name);
      if (sid == null || sid.isEmpty) return;
      final hash = sha1.convert(utf8.encode('$ts $sid $origin')).toString();
      parts.add('${scheme} ${ts}_$hash');
    }

    add('SAPISIDHASH', 'SAPISID');
    add('SAPISID1PHASH', '__Secure-1PAPISID');
    add('SAPISID3PHASH', '__Secure-3PAPISID');
    final headers = <String, String>{
      'cookie': cookie,
      'x-origin': origin,
      'origin': origin,
      'authorization': parts.join(' '),
      'x-goog-authuser': sessionIndex.toString(),
    };
    if (pageId != null && pageId!.isNotEmpty) {
      headers['x-goog-pageid'] = pageId!;
    }
    return headers;
  }

  AuthSession copyWith({
    String? cookie,
    int? sessionIndex,
    String? pageId,
    String? visitorData,
  }) {
    return AuthSession(
      cookie: cookie ?? this.cookie,
      sessionIndex: sessionIndex ?? this.sessionIndex,
      pageId: pageId ?? this.pageId,
      visitorData: visitorData ?? this.visitorData,
    );
  }

  Map<String, dynamic> toJson() => {
    'cookie': cookie,
    'sessionIndex': sessionIndex,
    'pageId': pageId,
    'visitorData': visitorData,
  };

  factory AuthSession.fromJson(Map<String, dynamic> json) => AuthSession(
    cookie: json['cookie'] as String? ?? '',
    sessionIndex: (json['sessionIndex'] as num?)?.toInt() ?? 0,
    pageId: json['pageId'] as String?,
    visitorData: json['visitorData'] as String?,
  );
}

String? cookieValue(String cookie, String name) {
  for (final part in cookie.split(';')) {
    final trimmed = part.trim();
    if (trimmed.isEmpty) continue;
    final eq = trimmed.indexOf('=');
    if (eq <= 0) continue;
    final key = trimmed.substring(0, eq).trim();
    if (key == name) return trimmed.substring(eq + 1).trim();
  }
  return null;
}

/// Removes a pair of outer quotes (a lone quote stays), like the desktop app's
/// `normalize_cookie_header`.
String _unquote(String s) {
  final t = s.trim();
  if (t.length >= 2 && t.startsWith('"') && t.endsWith('"')) {
    return t.substring(1, t.length - 1).trim();
  }
  return t;
}

/// The Cookie header as pasted from browser DevTools, without an optional
/// `Cookie:` prefix or outer quotes. Cookies hold no spaces, so a header copied
/// over several lines is put back together at each space: with `; ` where a new
/// cookie (`name=...`) starts, and as is where it broke inside one.
String normalizeCookie(String raw) {
  var header = _unquote(raw);
  final colon = header.indexOf(':');
  if (colon > 0 &&
      header.substring(0, colon).trim().toLowerCase() == 'cookie') {
    header = _unquote(header.substring(colon + 1));
  }
  final cookieName = RegExp(r'^[A-Za-z0-9_\-\.]+$');
  final out = StringBuffer();
  for (final part in header.split(RegExp(r'\s+')).where((p) => p.isNotEmpty)) {
    final eq = part.indexOf('=');
    final newCookie = eq > 0 && cookieName.hasMatch(part.substring(0, eq));
    final text = out.toString();
    if (newCookie && text.isNotEmpty && !text.endsWith(';')) out.write(';');
    if (out.toString().endsWith(';')) out.write(' ');
    out.write(part);
  }
  return out.toString();
}

bool hasAuthCookie(String cookie) {
  return cookieValue(cookie, 'SAPISID') != null ||
      cookieValue(cookie, '__Secure-3PAPISID') != null;
}

/// Validates a pasted cookie by loading YouTube Music and checking that the response
/// contains an active session. Returns a session with extracted visitor/session data.
Future<AuthSession> validateCookie(String rawCookie) async {
  final cookie = normalizeCookie(rawCookie);
  if (!hasAuthCookie(cookie)) {
    throw const FormatException(
      'The cookie is missing SAPISID / __Secure-3PAPISID.',
    );
  }
  final client = http.Client();
  try {
    final response = await client
        .get(
          Uri.parse('https://music.youtube.com/?hl=en'),
          headers: {
            'cookie': cookie,
            'user-agent': _ua,
            'accept':
                'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
            'accept-language': 'en-US,en;q=0.9',
          },
        )
        .timeout(const Duration(seconds: 20));
    if (response.statusCode >= 400) {
      throw Exception('YouTube Music returned HTTP ${response.statusCode}.');
    }
    final body = utf8.decode(response.bodyBytes, allowMalformed: true);
    if (!body.contains('"USER_SESSION_ID":"') &&
        !body.contains('"LOGGED_IN":true')) {
      throw const FormatException(
        'This cookie does not appear to be signed in.',
      );
    }
    final visitor = _extractString(body, 'VISITOR_DATA');
    final sessionIndex = _extractInt(body, 'SESSION_INDEX') ?? 0;
    final pageId = _extractPageId(body);
    return AuthSession(
      cookie: cookie,
      sessionIndex: sessionIndex,
      pageId: pageId,
      visitorData: visitor,
    );
  } finally {
    client.close();
  }
}

String? _extractString(String body, String key) {
  final patterns = [
    RegExp('"$key"\\s*:\\s*"([^"]+)"'),
    RegExp('$key"\\s*:\\s*"([^"]+)"'),
  ];
  for (final p in patterns) {
    final m = p.firstMatch(body);
    if (m != null && m.group(1)!.isNotEmpty) return m.group(1);
  }
  return null;
}

int? _extractInt(String body, String key) {
  final m = RegExp('"$key"\\s*:\\s*"?([0-9]+)"?').firstMatch(body);
  if (m == null) return null;
  return int.tryParse(m.group(1)!);
}

String? _extractPageId(String body) {
  // "DATASYNC_ID":"....||1234567890" or similar
  final ds =
      _extractString(body, 'DATASYNC_ID') ??
      _extractString(body, 'DELEGATED_SESSION_ID');
  if (ds == null) return null;
  final parts = ds.split('||');
  if (parts.length == 2 && parts[1].isNotEmpty) return parts[1];
  final parts2 = ds.split('|');
  if (parts2.length >= 3 && parts2.last.isNotEmpty) return parts2.last;
  return null;
}

const String _ua =
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/136.0.0.0 Safari/537.36';
