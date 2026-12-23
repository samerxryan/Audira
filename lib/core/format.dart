String formatDuration(Duration d) {
  final total = d.inSeconds.clamp(0, 1 << 30);
  final h = total ~/ 3600;
  final m = (total % 3600) ~/ 60;
  final s = total % 60;
  if (h > 0) {
    return '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }
  return '$m:${s.toString().padLeft(2, '0')}';
}

String formatSeconds(int? seconds) {
  if (seconds == null || seconds < 0) return '';
  return formatDuration(Duration(seconds: seconds));
}

String formatTotalDuration(int totalSeconds) {
  if (totalSeconds <= 0) return '';
  final h = totalSeconds ~/ 3600;
  final m = (totalSeconds % 3600) ~/ 60;
  if (h > 0) return '${h}h ${m}m';
  return '$m min';
}

String formatCount(int n) {
  if (n >= 1000000000) return _compact(n, 1000000000, 'B');
  if (n >= 1000000) return _compact(n, 1000000, 'M');
  if (n >= 1000) return _compact(n, 1000, 'K');
  return '$n';
}

/// A play count as track rows show it ("1.1M plays").
String formatPlays(int? n) {
  if (n == null || n <= 0) return '';
  return '${formatCount(n)} plays';
}

String _compact(int n, int unit, String suffix) {
  final whole = n ~/ unit;
  final tenth = (n % unit) * 10 ~/ unit;
  if (whole >= 10 || tenth == 0) return '$whole$suffix';
  return '$whole.$tenth$suffix';
}

String _words(String s) {
  final out = StringBuffer();
  var space = false;
  for (final rune in s.runes) {
    final ch = String.fromCharCode(rune);
    final isWord = RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(ch);
    if (isWord) {
      if (space && out.isNotEmpty) out.write(' ');
      space = false;
      out.write(ch.toLowerCase());
    } else {
      space = true;
    }
  }
  return out.toString();
}

List<String> _qualifiers(String title) {
  final out = <String>[];
  var depth = 0;
  final part = StringBuffer();
  for (final ch in title.split('')) {
    if (ch == '(' || ch == '[') {
      if (depth == 0) part.clear();
      depth++;
    } else if ((ch == ')' || ch == ']') && depth > 0) {
      depth--;
      if (depth == 0) out.add(_words(part.toString()));
    } else if (depth > 0) {
      part.write(ch);
    }
  }
  return out;
}

/// Whether [a] and [b] name the same song; brackets that only name a take count as
/// the same recording (port of `ytm::same_song_title`).
bool sameSongTitle(String a, String b) {
  final wa = _words(a);
  final wb = _words(b);
  if (wa == wb) return true;
  final aa = _withoutGuests(a).trim();
  final bb = _withoutGuests(b).trim();
  if (aa.isNotEmpty && bb.isNotEmpty && aa.toLowerCase() == bb.toLowerCase()) {
    return true;
  }
  final wa2 = _words(aa);
  final wb2 = _words(bb);
  if (wa2.isEmpty || wb2.isEmpty || wa2 != wb2) return false;
  bool harmless(String q) {
    final w = q.split(' ').where((e) => e.isNotEmpty).toList();
    if (w.isEmpty) return true;
    const feat = {
      'feat',
      'ft',
      'featuring',
      'with',
      'from',
      'avec',
      'con',
      'mit',
      'com',
    };
    if (feat.contains(w.first)) return true;
    if (w.any((e) => e.startsWith('remaster'))) return true;
    if (w.every((e) => RegExp(r'^[0-9]+$').hasMatch(e))) return true;
    return false;
  }

  final qa = _qualifiers(a);
  final qb = _qualifiers(b);
  final onlyA = qa.where((q) => !qb.contains(q));
  final onlyB = qb.where((q) => !qa.contains(q));
  return [...onlyA, ...onlyB].every(harmless);
}

String _withoutGuests(String s) {
  final t = s.trimRight();
  final openParen = t.lastIndexOf('(');
  final openBracket = t.lastIndexOf('[');
  final open = openParen > openBracket ? openParen : openBracket;
  if (open < 0) return t;
  final close = t.endsWith(')') || t.endsWith(']');
  if (!close) return t;
  final inner = t.substring(open + 1, t.length - 1).toLowerCase();
  if (inner.startsWith('feat') || inner.startsWith('ft.')) {
    return t.substring(0, open).trimRight();
  }
  return t;
}

/// A song title as lyrics services know it (port of `ytm::song_title`).
String songTitle(String title) {
  var t = title.split(' | ').first;
  const videoWords = {
    'official',
    'music',
    'video',
    'lyric',
    'lyrics',
    'lyrical',
    'audio',
    'visualizer',
    'visualiser',
    'mv',
    'hd',
    '4k',
    'full',
    'song',
  };
  // Remove bracketed parts that are only about the video.
  final out = StringBuffer();
  var rest = t;
  while (true) {
    final p = rest.indexOf('(');
    final b = rest.indexOf('[');
    int open;
    String close;
    if (p == -1 && b == -1) break;
    if (p == -1 || (b != -1 && b < p)) {
      open = b;
      close = ']';
    } else {
      open = p;
      close = ')';
    }
    final end = rest.indexOf(close, open + 1);
    if (end == -1) break;
    final inner = rest.substring(open + 1, end);
    out.write(rest.substring(0, open));
    final keep =
        !_words(inner).split(' ').where((e) => e.isNotEmpty).any((_) => true)
        ? true
        : !_words(
            inner,
          ).split(' ').where((e) => e.isNotEmpty).every(videoWords.contains);
    if (keep) out.write(rest.substring(open, end + 1));
    rest = rest.substring(end + 1);
  }
  out.write(rest);
  t = out.toString().trim();

  const trailing = [
    'official music video',
    'official lyric video',
    'official video',
    'official audio',
    'official visualizer',
    'music video',
    'lyric video',
    'lyrical video',
    'video song',
    'full video',
  ];
  bool changed = true;
  while (changed) {
    changed = false;
    for (final p in trailing) {
      final lower = t.toLowerCase();
      final needle = ' $p';
      if (lower.endsWith(needle)) {
        t = t.substring(0, t.length - needle.length).trimRight();
        changed = true;
        break;
      }
      final needle2 = '- $p';
      if (lower.endsWith(needle2)) {
        t = t.substring(0, t.length - needle2.length).trimRight();
        changed = true;
        break;
      }
    }
  }
  // Strip trailing " - something video/audio" loose forms.
  final dash = RegExp(r'\s+[-–—]\s+(.*)$');
  final m = dash.firstMatch(t);
  if (m != null) {
    final tail = _words(m.group(1)!);
    final tailWords = tail.split(' ').where((e) => e.isNotEmpty).toSet();
    if (tailWords.isNotEmpty && tailWords.every(videoWords.contains)) {
      t = t.substring(0, m.start).trimRight();
    }
  }
  t = t.replaceAll(RegExp(r'\s+'), ' ').trim();
  return t.isEmpty ? title : t;
}

/// (song title for lyrics, artist name for lyrics) (port of `ytm::lyrics_names`).
({String song, String artist}) lyricsNames({
  required String title,
  required List<String> artists,
}) {
  final song = songTitle(title);
  final main = artists.isNotEmpty ? artists.first : '';
  return (song: song, artist: main);
}

String creditName(String name) {
  return name
      .split(RegExp(r'\s+'))
      .where((e) => e.isNotEmpty)
      .join(' ')
      .toLowerCase();
}
