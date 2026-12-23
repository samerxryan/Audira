import 'models.dart';

// ---------------------------------------------------------------------------
// Low-level JSON helpers (port of ytm.rs parsing helpers)

List<dynamic> arr(dynamic v) => v is List ? v : const [];

Map<String, dynamic> map(dynamic v) => v is Map<String, dynamic>
    ? v
    : v is Map
    ? Map<String, dynamic>.from(v)
    : const <String, dynamic>{};

dynamic at(dynamic v, List<Object> path) {
  dynamic cur = v;
  for (final key in path) {
    if (key is int) {
      final list = cur is List ? cur : null;
      if (list == null || key < 0 || key >= list.length) return null;
      cur = list[key];
    } else {
      final m = cur is Map ? cur : null;
      if (m == null) return null;
      cur = m[key];
    }
  }
  return cur;
}

String? text(dynamic v) {
  final runsList = arr(map(v)['runs']);
  if (runsList.isEmpty) return null;
  final buf = StringBuffer();
  for (final r in runsList) {
    final t = map(r)['text'];
    if (t is String) buf.write(t);
  }
  final s = buf.toString();
  return s.isEmpty ? null : s;
}

Iterable<Map<String, dynamic>> runs(dynamic v) sync* {
  for (final r in arr(map(v)['runs'])) {
    yield map(r);
  }
}

List<Thumb> thumbs(dynamic rendererOrThumbContainer) {
  final r = map(rendererOrThumbContainer);
  final containers = [
    at(r, ['thumbnail', 'thumbnails']),
    at(r, ['thumbnail', 'musicThumbnailRenderer', 'thumbnail', 'thumbnails']),
    at(r, ['thumbnails']),
  ];
  for (final c in containers) {
    final list = arr(c);
    if (list.isEmpty) continue;
    final out = <Thumb>[];
    for (final t in list) {
      final m = map(t);
      final url = m['url'];
      if (url is! String || url.isEmpty) continue;
      out.add(
        Thumb(
          url: url,
          width: (m['width'] as num?)?.toInt() ?? 0,
          height: (m['height'] as num?)?.toInt() ?? 0,
        ),
      );
    }
    if (out.isNotEmpty) return out;
  }
  // Also handle direct thumbnail renderer shape.
  final direct = arr(at(r, ['thumbnail', 'thumbnails']));
  if (direct.isNotEmpty) {
    return direct
        .map(map)
        .where((m) => m['url'] is String)
        .map(
          (m) => Thumb(
            url: m['url'] as String,
            width: (m['width'] as num?)?.toInt() ?? 0,
            height: (m['height'] as num?)?.toInt() ?? 0,
          ),
        )
        .toList();
  }
  return const [];
}

String? pageType(dynamic navOrRenderer) {
  final n = _nav(map(navOrRenderer));
  final pt = at(n, [
    'browseEndpoint',
    'browseEndpointContextSupportedConfigs',
    'browseEndpointContextMusicConfig',
    'pageType',
  ]);
  return pt is String ? pt : null;
}

Map<String, dynamic> _nav(Map<String, dynamic> v) {
  final nav = v['navigationEndpoint'];
  if (nav is Map) return map(nav);
  return v;
}

String? browseId(dynamic runOrRenderer) {
  final n = _nav(map(runOrRenderer));
  final id = at(n, ['browseEndpoint', 'browseId']);
  return id is String ? id : null;
}

String? watchVideoId(dynamic nav) {
  final n = _nav(map(nav));
  final id = at(n, ['watchEndpoint', 'videoId']);
  return id is String && id.isNotEmpty ? id : null;
}

String? watchPlaylistId(dynamic nav) {
  final n = _nav(map(nav));
  final id = at(n, ['watchPlaylistEndpoint', 'playlistId']);
  return id is String && id.isNotEmpty ? id : null;
}

bool _looksLikeDuration(String s) {
  if (!s.contains(':')) return false;
  final parts = s.split(':');
  if (parts.isEmpty) return false;
  for (final p in parts) {
    final t = p.trim();
    if (t.isEmpty || !RegExp(r'^[0-9]+$').hasMatch(t)) return false;
  }
  return true;
}

int? parseDuration(String s) {
  final parts = s.trim().split(':');
  if (parts.isEmpty) return null;
  var acc = 0;
  for (final p in parts) {
    final n = int.tryParse(p.trim());
    if (n == null) return null;
    acc = acc * 60 + n;
  }
  return acc;
}

bool _endsWithPlays(String s) {
  final t = s.trimRight();
  return t.toLowerCase().endsWith('plays') ||
      t.endsWith('再生') ||
      t.endsWith('회') ||
      t.contains('просмотр') ||
      t.contains('reproducciones') ||
      t.contains('vues') ||
      t.contains('visualizzazioni') ||
      t.contains('Aufrufe') ||
      t.contains('exibi') ||
      t.contains('відтвор') ||
      t.contains('wyświetl') ||
      t.contains('views');
}

int? _count(String s) {
  final pair = _countAndRest(s);
  return pair?.$1;
}

int? _loneCount(String s) {
  final pair = _countAndRest(s);
  if (pair == null) return null;
  if (RegExp(r'[0-9]').hasMatch(pair.$2)) return null;
  return pair.$1;
}

(int, String)? _countAndRest(String orig) {
  final start = RegExp(r'[0-9]').firstMatch(orig)?.start;
  if (start == null) return null;
  final s = orig.substring(start);
  final numBuf = StringBuffer();
  var fraction = false;
  var i = 0;
  while (i < s.length) {
    final ch = s[i];
    final code = ch.codeUnitAt(0);
    final next = i + ch.length;
    final after = s.substring(next);
    final digitsAfter = RegExp(r'^[0-9]*').firstMatch(after)!.group(0)!.length;
    if (code >= 48 && code <= 57) {
      numBuf.write(ch);
    } else if ((ch == ',' || ch == '.' || ch == '\u00A0' || ch == '\u202F') &&
        !fraction &&
        digitsAfter == 3) {
      // thousands separator
    } else if ((ch == ',' || ch == '.') && !fraction && digitsAfter > 0) {
      fraction = true;
      numBuf.write('.');
    } else {
      break;
    }
    i = next;
  }
  final numStr = numBuf.toString();
  if (numStr.isEmpty) return null;
  final unitRaw = s.substring(i).trimLeft();
  final unit = unitRaw.replaceAll(
    RegExp(r'^[\s\u200E\u200F\u202A-\u202E\u2066-\u2069]+'),
    '',
  );
  final words = unit
      .split(RegExp(r'[\s\u200E\u200F\u202A-\u202E\u2066-\u2069]+'))
      .where((w) => w.isNotEmpty)
      .toList();
  final rawWord = words.isEmpty ? '' : words[0];
  final nextWord = words.length > 1 ? words[1] : null;
  final word = rawWord.replaceAll(RegExp(r'[.॰]+$'), '');
  double mult;
  final first = unit.isEmpty ? null : unit.substring(0, 1);
  const billionNext = {
    'pemutaran',
    'ditonton',
    'kali',
    'x',
    'pendengar',
    'subscriber',
    'audiens',
  };
  const turkishBinNext = {'dinlenme', 'görüntüleme', 'abone', 'izleyici'};
  if (first == '万' || first == '萬' || first == '만') {
    mult = 1e4;
  } else if (first == '億' || first == '亿' || first == '억') {
    mult = 1e8;
  } else if (rawWord == 'mil.') {
    mult = 1e6;
  } else if (rawWord == 't.') {
    mult = 1e3;
  } else {
    const kWords = {
      'K',
      'k',
      'Tsd',
      'mil',
      'mila',
      'tys',
      'тыс',
      'тис',
      'rb',
      'Rb',
      'tis',
      'hilj',
      'хил',
      'хиљ',
      'илј',
      'tuh',
      'χιλ',
      'E',
      'հզր',
      'þ',
      'ათ',
      'м',
      'миң',
      'tūkst',
      'мян',
      'mijë',
      'ming',
      'N',
      'ሺ',
      'ألف',
      'هزار',
      'ہزار',
      'हज़ार',
      'हजार',
      'ह',
      'হাজাৰ',
      'হা',
      'હજાર',
      'ਹਜ਼ਾਰ',
      'ពាន់',
      'ພັນ',
      'พัน',
      'ହ',
    };
    const mWords = {
      'M',
      'm',
      'Mio',
      'mio',
      'mi',
      'Mln',
      'mln',
      'млн',
      'jt',
      'Jt',
      'milj',
      'mill',
      'mn',
      'Mn',
      'мил',
      'εκ',
      'մլն',
      'მლն',
      'сая',
      'J',
      'Tr',
      'ሚ',
      'مليون',
      'میلیون',
      'নিযুত',
      'លាន',
      'ລ້ານ',
      'ล้าน',
      'ନି',
    };
    const bWords = {
      'B',
      'bn',
      'Mrd',
      'mrd',
      'Md',
      'md',
      'bi',
      'Mld',
      'mld',
      'млрд',
      'mlr',
      'Mlr',
      'mjd',
      'mlrd',
      'mia',
      'δισ',
      'G',
      'մլրդ',
      'ma',
      'მლრდ',
      'млд',
      'mljrd',
      'милј',
      'тэрбум',
      'mM',
      'Mr',
      'T',
      'ቢ',
      'مليار',
      'میلیارد',
      'अ',
      'અબજ',
      'अब्ज',
      'अरब',
      'ਅਰਬ',
      'ارب',
      'ប៊ីលាន',
      'ຕື້',
      'พันล้าน',
      'ବି',
    };
    if (word == 'mil' && nextWord == 'M') {
      mult = 1e9;
    } else if (word == 'شঃ' && nextWord == 'কোঃ') {
      mult = 1e9;
    } else if (word == 'M' && billionNext.contains(nextWord)) {
      mult = 1e9;
    } else if (word == 'B' &&
        (turkishBinNext.contains(nextWord) ||
            orig.toLowerCase().contains('kitle') ||
            s.substring(0, i).contains(','))) {
      mult = 1e3;
    } else if (kWords.contains(word)) {
      mult = 1e3;
    } else if (word == 'หมื่น' || word == 'သောင်း') {
      mult = 1e4;
    } else if ({
      'lakh',
      'लाख',
      'লাখ',
      'লা',
      'લાખ',
      'ಲಕ್ಷ',
      'ലക്ഷം',
      'ਲੱਖ',
      'லட்சம்',
      'లక్షలు',
      'لاکھ',
      'แสน',
      'သိန်း',
    }.contains(word)) {
      mult = 1e5;
    } else if (mWords.contains(word)) {
      mult = 1e6;
    } else if ({
      'crore',
      'क',
      'करोड',
      'कोटी',
      'কো',
      'કરોડ',
      'ಕೋಟಿ',
      'കോടി',
      'ਕਰੋੜ',
      'கோடி',
      'కోట్లు',
      'کروڑ',
      'ကုဋေ',
      'ဋေ',
    }.contains(word)) {
      mult = 1e7;
    } else if (bWords.contains(word)) {
      mult = 1e9;
    } else {
      final prefix = orig.substring(0, start).trimRight();
      if (prefix.endsWith('elfu') || prefix.endsWith('ද')) {
        mult = 1e3;
      } else if (prefix.endsWith('මි')) {
        mult = 1e6;
      } else if (prefix.endsWith('බි')) {
        mult = 1e9;
      } else if (fraction) {
        return null;
      } else {
        mult = 1.0;
      }
    }
  }
  final n = double.tryParse(numStr);
  if (n == null) return null;
  return ((n * mult).round(), s.substring(i));
}

String? _firstVideoType(dynamic v) {
  if (v is Map) {
    final m = map(v);
    final vt = m['musicVideoType'];
    if (vt is String) return vt;
    for (final value in m.values) {
      final found = _firstVideoType(value);
      if (found != null) return found;
    }
  } else if (v is List) {
    for (final value in v) {
      final found = _firstVideoType(value);
      if (found != null) return found;
    }
  }
  return null;
}

String? _videoType(List<dynamic> parts) {
  for (final p in parts) {
    final found = _firstVideoType(p);
    if (found != null) return found;
  }
  return null;
}

bool _hasVideo(List<dynamic> parts) {
  final vt = _videoType(parts);
  return vt == 'MUSIC_VIDEO_TYPE_OMV' ||
      vt == 'MUSIC_VIDEO_TYPE_UGC' ||
      vt == 'MUSIC_VIDEO_TYPE_OFFICIAL_SOURCE_MUSIC';
}

bool _musicVideo(List<dynamic> parts) =>
    _videoType(parts) == 'MUSIC_VIDEO_TYPE_OMV';

bool _explicitBadges(dynamic badges) {
  for (final b in arr(badges)) {
    final icon = at(b, ['musicInlineBadgeRenderer', 'icon', 'iconType']);
    if (icon == 'MUSIC_EXPLICIT_BADGE') return true;
  }
  return false;
}

bool _joinsNames(List<dynamic> all, int i) {
  bool linked(int j) =>
      j >= 0 && j < all.length && map(all[j])['navigationEndpoint'] is Map;
  final t = map(all[i])['text'];
  final textValue = t is String ? t : '';
  final italian =
      textValue.trim() == 'e' &&
      textValue.startsWith(' ') &&
      textValue.endsWith(' ');
  if (linked(i)) return false;
  final hasAlnum = RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(textValue);
  if (!hasAlnum) return true;
  if (i > 0 && linked(i - 1) && linked(i + 1)) return true;
  if (italian && i + 1 < all.length) return true;
  return false;
}

List<Link> artistLinks(dynamic v) {
  final out = <Link>[];
  for (final run in runs(v)) {
    final pt = pageType(run);
    if (pt == 'MUSIC_PAGE_TYPE_ARTIST' ||
        pt == 'MUSIC_PAGE_TYPE_USER_CHANNEL') {
      out.add(
        Link(name: (run['text'] as String? ?? '').trim(), id: browseId(run)),
      );
    }
  }
  return out;
}

List<Link> _links(dynamic v) {
  final all = arr(map(v)['runs']);
  final out = <Link>[];
  for (var i = 0; i < all.length; i++) {
    if (_joinsNames(all, i)) continue;
    final name = (map(all[i])['text'] as String?)?.trim();
    if (name == null || name.isEmpty) continue;
    out.add(Link(name: name, id: browseId(all[i])));
  }
  return out;
}

String? _browseIdFromMenuAlbum(dynamic menu) {
  for (final item in arr(at(menu, ['menuRenderer', 'items']))) {
    final nav = map(item)['menuNavigationItemRenderer'];
    if (pageType(nav) == 'MUSIC_PAGE_TYPE_ALBUM') {
      final id = browseId(nav);
      if (id != null && id.isNotEmpty) return id;
    }
  }
  return null;
}

// ---------------------------------------------------------------------------
// Track / card / shelf parsing

Track? listItem(dynamic renderer) {
  final r = map(renderer);
  final cols = arr(r['flexColumns']);
  if (cols.isEmpty) return null;
  Map<String, dynamic>? col(int i) {
    if (i < 0 || i >= cols.length) return null;
    final c = at(cols[i], [
      'musicResponsiveListItemFlexColumnRenderer',
      'text',
    ]);
    return c is Map ? map(c) : (c == null ? null : null);
  }

  final col0 = col(0);
  if (col0 == null) return null;
  final title = text(col0);
  if (title == null || title.isEmpty) return null;

  String? videoId = map(r['playlistItemData'])['videoId'] as String?;
  videoId ??= runs(col0)
      .map((run) => watchVideoId(run))
      .firstWhere((id) => id != null && id.isNotEmpty, orElse: () => null);
  // Some rows put the id on the overlay/play button.
  videoId ??= watchVideoId(
    at(r, [
      'overlay',
      'musicItemThumbnailOverlayRenderer',
      'content',
      'musicPlayButtonRenderer',
      'playNavigationEndpoint',
    ]),
  );
  videoId ??= watchVideoId(at(r, ['navigationEndpoint']));
  if (videoId == null || videoId.isEmpty) return null;

  final artists = <Link>[];
  Link? album;
  int? duration;
  int? plays;
  var inArtists = true;
  final isVideoRow = _hasVideo([r['overlay'], r['flexColumns'][0]]);

  for (var c = 1; c < cols.length; c++) {
    final column = col(c);
    if (column == null) continue;
    final columnRuns = arr(column['runs']);
    for (var i = 0; i < columnRuns.length; i++) {
      final run = map(columnRuns[i]);
      final name = (run['text'] as String? ?? '');
      final kind = pageType(run);
      final id = browseId(run);
      if (c == 1 && inArtists) {
        final trimmed = name.trim();
        if (trimmed == '•') {
          inArtists = false;
        } else if (_joinsNames(columnRuns, i)) {
          // separator
        } else if ((trimmed == 'Song' ||
                trimmed == 'Video' ||
                trimmed == 'Episode') &&
            i == 0) {
          // type label
        } else if ((kind == null ||
                kind == 'MUSIC_PAGE_TYPE_ARTIST' ||
                kind == 'MUSIC_PAGE_TYPE_USER_CHANNEL') &&
            !_looksLikeDuration(trimmed) &&
            !_endsWithPlays(trimmed)) {
          artists.add(Link(name: trimmed, id: id));
        } else {
          // fallthrough
          inArtists = false;
          // but still process this run below
          if (kind == 'MUSIC_PAGE_TYPE_ARTIST' ||
              kind == 'MUSIC_PAGE_TYPE_USER_CHANNEL') {
            _addArtist(artists, trimmed, id);
            continue;
          }
          if (kind == 'MUSIC_PAGE_TYPE_ALBUM') {
            album = Link(name: trimmed, id: id);
            continue;
          }
          if (duration == null && _looksLikeDuration(trimmed)) {
            duration = parseDuration(trimmed);
            continue;
          }
          if (_endsWithPlays(trimmed)) {
            plays = _count(trimmed);
            continue;
          }
          if (plays == null && id == null && (!isVideoRow)) {
            plays = _loneCount(trimmed);
          }
          continue;
        }
        if (inArtists) continue;
      }
      final trimmed = name.trim();
      if (kind == 'MUSIC_PAGE_TYPE_ARTIST' ||
          kind == 'MUSIC_PAGE_TYPE_USER_CHANNEL') {
        _addArtist(artists, trimmed, id);
      } else if (kind == 'MUSIC_PAGE_TYPE_ALBUM') {
        album = Link(name: trimmed, id: id);
      } else if (duration == null && _looksLikeDuration(trimmed)) {
        duration = parseDuration(trimmed);
      } else if (_endsWithPlays(trimmed)) {
        plays ??= _count(trimmed);
      } else if (plays == null && id == null && (c >= 2 || !isVideoRow)) {
        plays ??= _loneCount(trimmed);
      }
    }
    inArtists = false;
  }

  // Fixed columns (duration on playlist rows).
  final fixed = arr(r['fixedColumns']);
  if (fixed.isNotEmpty) {
    final fixedText = at(fixed[0], [
      'musicResponsiveListItemFixedColumnRenderer',
      'text',
      'runs',
      0,
      'text',
    ]);
    if (fixedText is String) {
      duration ??= parseDuration(fixedText);
    }
  }

  final thumbsList = thumbs(at(r, ['thumbnail', 'musicThumbnailRenderer']));
  final badges = r['badges'];
  final parts = [
    r['overlay'],
    r['flexColumns'].isNotEmpty ? (r['flexColumns'] as List)[0] : null,
  ];

  return Track(
    id: videoId,
    title: title,
    artists: artists,
    album: album,
    duration: duration,
    thumbs: thumbsList,
    plays: plays,
    musicVideo: _musicVideo(parts),
    video: _hasVideo(parts),
    explicit: _explicitBadges(badges),
  );
}

void _addArtist(List<Link> artists, String name, String? id) {
  if (name.isEmpty || name == '•') return;
  final existing = artists.indexWhere((a) => a.name == name);
  if (existing >= 0) {
    if (artists[existing].id == null && id != null) {
      artists[existing] = Link(name: name, id: id);
    }
    return;
  }
  artists.add(Link(name: name, id: id));
}

Track? panelItem(dynamic renderer) {
  final r = map(renderer);
  final videoId = r['videoId'] as String?;
  final title = text(r['title']);
  if (videoId == null || videoId.isEmpty || title == null || title.isEmpty) {
    return null;
  }
  final byline = r['longBylineText'] ?? r['shortBylineText'];
  final artists = artistLinks(byline);
  if (artists.isEmpty) {
    final first = runs(byline)
        .map((run) => run['text'] as String? ?? '')
        .firstWhere(
          (s) => s.trim().isNotEmpty && s.trim() != '•' && s.trim() != '&',
          orElse: () => '',
        );
    if (first.trim().isNotEmpty) artists.add(Link(name: first.trim()));
  }
  Link? album;
  for (final run in runs(byline)) {
    if (pageType(run) == 'MUSIC_PAGE_TYPE_ALBUM') {
      album = Link(
        name: (run['text'] as String? ?? '').trim(),
        id: browseId(run),
      );
      break;
    }
  }
  return Track(
    id: videoId,
    title: title,
    artists: artists,
    album: album,
    duration: parseDuration(text(r['lengthText']) ?? ''),
    thumbs: thumbs(r),
    musicVideo: _musicVideo([r['navigationEndpoint']]),
    video: _hasVideo([r['navigationEndpoint']]),
    explicit: _explicitBadges(r['badges']),
  );
}

Target? _targetFromNav(dynamic nav) {
  final id = browseId(nav);
  if (id == null || id.isEmpty) return null;
  switch (pageType(nav)) {
    case 'MUSIC_PAGE_TYPE_ALBUM':
    case 'MUSIC_PAGE_TYPE_AUDIOBOOK':
      return Target.album(id);
    case 'MUSIC_PAGE_TYPE_ARTIST':
    case 'MUSIC_PAGE_TYPE_USER_CHANNEL':
      return Target.artist(id);
    case 'MUSIC_PAGE_TYPE_LIBRARY_ARTIST':
      return Target.artist(id.startsWith('MPLA') ? id.substring(4) : id);
    case 'MUSIC_PAGE_TYPE_PLAYLIST':
    case 'MUSIC_PAGE_TYPE_NON_MUSIC_AUDIO_TRACK_PAGE':
      final pl = id.startsWith('VL') ? id.substring(2) : id;
      return Target.playlist(pl);
    case 'MUSIC_PAGE_TYPE_PODCAST_SHOW_DETAIL_PAGE':
      return Target.playlist(id);
    default:
      return null;
  }
}

BrowseCard? twoRow(dynamic renderer) {
  final r = map(renderer);
  final title = text(r['title']);
  if (title == null || title.isEmpty) return null;
  final subtitle = text(r['subtitle']) ?? '';
  final thumbList = thumbs(
    at(r, ['thumbnailRenderer', 'musicThumbnailRenderer']),
  );
  final nav = r['navigationEndpoint'];

  Target? target;
  final videoId = watchVideoId(nav);
  final watchPl = watchPlaylistId(nav);
  if (videoId != null) {
    target = Target.song(
      Track(
        id: videoId,
        title: title,
        artists: artistLinks(r['subtitle']),
        duration: null,
        thumbs: thumbList,
        musicVideo: _musicVideo([nav]),
        video: _hasVideo([nav]),
        explicit: _explicitBadges(r['subtitleBadges']),
      ),
    );
  } else if (watchPl != null) {
    target = Target.playlist(watchPl);
  } else {
    target = _targetFromNav(nav);
  }
  if (target == null) return null;
  final round = target.kind == TargetKind.artist;
  final album = target.kind == TargetKind.song
      ? _browseIdFromMenuAlbum(r['menu'])
      : null;
  return BrowseCard(
    title: title,
    subtitle: subtitle,
    thumbs: thumbList,
    target: target,
    round: round,
    links: artistLinks(r['subtitle']),
    album: album,
  );
}

BrowseCard? listCard(dynamic renderer) {
  final r = map(renderer);
  final target = _targetFromNav(r['navigationEndpoint']);
  if (target == null) return null;
  final cols = arr(r['flexColumns']);
  Map<String, dynamic>? col(int i) => i < cols.length
      ? map(at(cols[i], ['musicResponsiveListItemFlexColumnRenderer', 'text']))
      : null;
  final title = text(col(0));
  if (title == null || title.isEmpty) return null;
  final detail = col(1);
  final line = runs(detail).map((run) => run['text'] as String? ?? '').join();
  final parts = line
      .split(' • ')
      .where((p) => p.trim().isNotEmpty)
      .map((p) => p.trim())
      .toList();
  final unlinkedFirst =
      runs(detail).isNotEmpty &&
      map(runs(detail).first)['navigationEndpoint'] == null;
  if (target.kind == TargetKind.artist && parts.length >= 2 && unlinkedFirst) {
    parts.removeAt(0);
  }
  String subtitle;
  if (target.kind == TargetKind.playlist) {
    subtitle = ['Playlist', ...parts.where((p) => p != 'Playlist')].join(' • ');
  } else if (target.kind == TargetKind.artist && parts.isEmpty) {
    subtitle = 'Artist';
  } else {
    subtitle = parts.join(' • ');
  }
  return BrowseCard(
    title: title,
    subtitle: subtitle,
    thumbs: thumbs(at(r, ['thumbnail', 'musicThumbnailRenderer'])),
    target: target,
    round: target.kind == TargetKind.artist,
    links: artistLinks(detail),
  );
}

Shelf? _shelfFromCarousel(dynamic s, {required bool includeVideos}) {
  final r = map(s)['musicCarouselShelfRenderer'];
  if (r == null) return null;
  final rm = map(r);
  final h = map(at(rm, ['header', 'musicCarouselShelfBasicHeaderRenderer']));
  final title = text(h['title']);
  if (title == null || title.isEmpty) return null;
  final strapline = text(h['strapline']);
  final strapThumb = thumbs(at(h, ['thumbnail', 'musicThumbnailRenderer']));
  final own =
      pageType(at(h, ['thumbnail', 'musicThumbnailRenderer', 'onTap'])) ==
      'MUSIC_PAGE_TYPE_USER_CHANNEL';

  bool listenAgainEp(dynamic ep) =>
      at(ep, ['browseEndpoint', 'browseId']) == 'FEmusic_listen_again';
  final moreEp = at(h, [
    'moreContentButton',
    'buttonRenderer',
    'navigationEndpoint',
  ]);
  final titleEp = at(h, ['title', 'runs', 0, 'navigationEndpoint']);
  final speedDialCandidate =
      own || listenAgainEp(moreEp) || listenAgainEp(titleEp);

  final raw = arr(rm['contents']);
  var items = raw.where((i) {
    if (includeVideos) return true;
    if (map(i)['musicResponsiveListItemRenderer'] != null) return true;
    return !_isVideoItem(i);
  }).toList();
  if (items.isEmpty && speedDialCandidate) items = raw.toList();

  final hasRows = items.any(
    (i) => map(i)['musicResponsiveListItemRenderer'] != null,
  );
  if (hasRows) {
    final tracks = <Track>[];
    for (final i in items) {
      final t = listItem(map(i)['musicResponsiveListItemRenderer']);
      if (t != null) tracks.add(t);
    }
    if (tracks.isEmpty) return null;
    final rows = int.tryParse(rm['numItemsPerColumn']?.toString() ?? '') ?? 4;
    return Shelf.songs(
      title: title,
      strapline: strapline,
      strapThumb: strapThumb.isNotEmpty ? strapThumb.first.url : null,
      own: own,
      tracks: tracks,
      rows: rows,
    );
  }

  final cards = <BrowseCard>[];
  for (final i in items) {
    final c = twoRow(map(i)['musicTwoRowItemRenderer']);
    if (c != null) cards.add(c);
  }
  if (cards.isEmpty) return null;
  return Shelf.cards(
    title: title,
    strapline: strapline,
    strapThumb: strapThumb.isNotEmpty ? strapThumb.first.url : null,
    own: own,
    speedDial: speedDialCandidate,
    cards: cards,
  );
}

bool _isVideoItem(dynamic item) {
  final m = map(item);
  final two = m['musicTwoRowItemRenderer'];
  final row = m['musicResponsiveListItemRenderer'];
  final parts = [
    at(two, ['navigationEndpoint']),
    at(row, ['overlay']),
    at(row, ['flexColumns', 0]),
    m['navigationEndpoint'],
  ];
  return _hasVideo(parts);
}

List<Thumb> _lockupThumbs(Map<String, dynamic> r) {
  final image = map(r['contentImage']);
  final sources =
      at(image, ['thumbnailViewModel', 'image', 'sources']) ??
      at(image, [
        'collectionThumbnailViewModel',
        'primaryThumbnail',
        'thumbnailViewModel',
        'image',
        'sources',
      ]);
  final out = <Thumb>[];
  for (final t in arr(sources)) {
    final m = map(t);
    final url = m['url'];
    if (url is! String || url.isEmpty) continue;
    out.add(
      Thumb(
        url: url,
        width: (m['width'] as num?)?.toInt() ?? 0,
        height: (m['height'] as num?)?.toInt() ?? 0,
      ),
    );
  }
  return out;
}

String? _runText(String content, dynamic run) {
  final m = map(run);
  final start = (m['startIndex'] as num?)?.toInt();
  final len = (m['length'] as num?)?.toInt();
  if (start == null || len == null) return null;
  final end = start + len;
  final units = content.codeUnits;
  if (start < 0 || end < start || end > units.length) return null;
  final s = String.fromCharCodes(units.sublist(start, end));
  return s.isEmpty ? null : s;
}

List<Link> _lockupLinks(dynamic textObj) {
  final m = map(textObj);
  final content = m['content'];
  if (content is! String) return const [];
  final runsList = arr(m['commandRuns']);
  final out = <Link>[];
  for (final run in runsList) {
    final rm = map(run);
    final be = at(rm, ['onTap', 'innertubeCommand', 'browseEndpoint']);
    final pt = pageType({
      'navigationEndpoint': {'browseEndpoint': be},
    });
    if (pt != 'MUSIC_PAGE_TYPE_ARTIST' &&
        pt != 'MUSIC_PAGE_TYPE_USER_CHANNEL') {
      continue;
    }
    final name =
        _runText(content, rm) ?? (runsList.length == 1 ? content : null);
    if (name == null || name.isEmpty) continue;
    out.add(Link(name: name, id: map(be)['browseId'] as String?));
  }
  return out;
}

bool _lockupExplicit(dynamic v) {
  if (v is String) return v == 'MUSIC_EXPLICIT_BADGE';
  if (v is Map) return v.values.any(_lockupExplicit);
  if (v is List) return v.any(_lockupExplicit);
  return false;
}

BrowseCard? _lockupCard(dynamic viewModel) {
  final r = map(viewModel);
  final title = at(r, [
    'metadata',
    'lockupMetadataViewModel',
    'title',
    'content',
  ]);
  if (title is! String || title.isEmpty) return null;
  final tap = at(r, [
    'rendererContext',
    'commandContext',
    'onTap',
    'innertubeCommand',
  ]);
  if (tap == null) return null;
  final metaRows = arr(
    at(r, [
      'metadata',
      'lockupMetadataViewModel',
      'metadata',
      'contentMetadataViewModel',
      'metadataRows',
    ]),
  );
  final parts = <Map<String, dynamic>>[];
  for (final row in metaRows) {
    for (final p in arr(map(row)['metadataParts'])) {
      parts.add(map(p));
    }
  }
  final subtitle = parts
      .map((p) => at(p, ['text', 'content']))
      .whereType<String>()
      .where((s) => s.isNotEmpty)
      .join(' • ');
  final links = <Link>[];
  for (final p in parts) {
    links.addAll(_lockupLinks(p['text']));
  }
  final thumbList = _lockupThumbs(r);
  Target? target;
  final vid = watchVideoId({'navigationEndpoint': tap});
  final wpl = watchPlaylistId({'navigationEndpoint': tap});
  if (vid != null) {
    target = Target.song(
      Track(
        id: vid,
        title: title,
        artists: links,
        thumbs: thumbList,
        musicVideo: _musicVideo([tap]),
        video: _hasVideo([tap]),
        explicit: _lockupExplicit(r['metadata']),
      ),
    );
  } else if (wpl != null) {
    target = Target.playlist(wpl);
  } else {
    target = _targetFromNav({'navigationEndpoint': tap});
  }
  if (target == null) return null;
  return BrowseCard(
    title: title,
    subtitle: subtitle,
    thumbs: thumbList,
    target: target,
    round: target.kind == TargetKind.artist,
    links: links,
  );
}

bool _gridIsSpeedDial(Map<String, dynamic> g) {
  final headline = at(g, [
    'header',
    'sectionHeaderViewModel',
    'headline',
    'content',
  ]);
  if (headline is String && headline.toLowerCase() == 'speed dial') return true;
  for (final i in arr(g['contents'])) {
    if (map(i)['lockupViewModel'] is Map &&
        map(map(i)['lockupViewModel'])['contentType'] ==
            'LOCKUP_CONTENT_TYPE_SPEED_DIAL') {
      return true;
    }
  }
  return false;
}

Shelf? _gridShelf(dynamic gridVm, {required bool includeVideos}) {
  final g = map(gridVm);
  if (g.isEmpty) return null;
  final speedDial = _gridIsSpeedDial(g);
  final headline = at(g, [
    'header',
    'sectionHeaderViewModel',
    'headline',
    'content',
  ]);
  final title = (headline is String && headline.isNotEmpty)
      ? headline
      : (speedDial ? 'Speed dial' : null);
  if (title == null) return null;
  final cards = <BrowseCard>[];
  for (final i in arr(g['contents'])) {
    final c = _lockupCard(map(i)['lockupViewModel']);
    if (c != null) cards.add(c);
  }
  var filtered = includeVideos
      ? cards
      : cards
            .where(
              (c) =>
                  !(c.target.kind == TargetKind.song &&
                      (c.target.track?.hasVideo ?? false)),
            )
            .toList();
  if (filtered.isEmpty && speedDial) filtered = cards;
  if (filtered.isEmpty) return null;
  return Shelf.cards(title: title, speedDial: speedDial, cards: filtered);
}

List<Shelf> parseShelves(dynamic contents, {required bool includeVideos}) {
  final parsed = <({bool grid, Shelf shelf})>[];
  for (final s in arr(contents)) {
    final sm = map(s);
    final g = sm['musicGridCarouselShelfViewModel'];
    if (g is Map) {
      final shelf = _gridShelf(g, includeVideos: includeVideos);
      if (shelf != null) parsed.add((grid: true, shelf: shelf));
      continue;
    }
    final shelf = _shelfFromCarousel(sm, includeVideos: includeVideos);
    if (shelf != null) parsed.add((grid: false, shelf: shelf));
  }
  final gridSpeedDial = parsed.any((e) => e.grid && e.shelf.speedDial);
  return [
    for (final e in parsed)
      if (e.grid || !(gridSpeedDial && e.shelf.speedDial)) e.shelf,
  ];
}

String? _continuation(dynamic sectionOrShelf) {
  final cont = at(sectionOrShelf, [
    'continuations',
    0,
    'nextContinuationData',
    'continuation',
  ]);
  if (cont is String && cont.isNotEmpty) return cont;
  // also check nextRadioContinuationData
  final radio = at(sectionOrShelf, [
    'continuations',
    0,
    'nextRadioContinuationData',
    'continuation',
  ]);
  if (radio is String && radio.isNotEmpty) return radio;
  return null;
}

// ---------------------------------------------------------------------------
// Home / moods / explore

HomePage parseHome(dynamic v, {bool videos = false}) {
  final sec = at(v, [
    'contents',
    'singleColumnBrowseResultsRenderer',
    'tabs',
    0,
    'tabRenderer',
    'content',
    'sectionListRenderer',
  ]);
  final chips = <Chip>[];
  for (final c in arr(at(sec, ['header', 'chipCloudRenderer', 'chips']))) {
    final chip = map(c)['chipCloudChipRenderer'];
    final cm = map(chip);
    final title = text(cm['text']);
    if (title == null || title.isEmpty) continue;
    final selected = cm['isSelected'] == true;
    final ep = selected ? cm['onDeselectedCommand'] : cm['navigationEndpoint'];
    final params = at(ep, ['browseEndpoint', 'params']);
    chips.add(
      Chip(
        title: title,
        params: params is String ? params : null,
        selected: selected,
      ),
    );
  }
  return HomePage(
    chips: chips,
    shelves: parseShelves(at(sec, ['contents']), includeVideos: videos),
    continuation: _continuation(sec),
  );
}

HomePage parseHomeMore(dynamic v, {bool videos = false}) {
  final sec = at(v, ['continuationContents', 'sectionListContinuation']);
  return HomePage(
    chips: const [],
    shelves: parseShelves(at(sec, ['contents']), includeVideos: videos),
    continuation: _continuation(sec),
  );
}

List<MoodGroup> parseMoods(dynamic v) {
  final sec = at(v, [
    'contents',
    'singleColumnBrowseResultsRenderer',
    'tabs',
    0,
    'tabRenderer',
    'content',
    'sectionListRenderer',
  ]);
  final out = <MoodGroup>[];
  for (final s in arr(at(sec, ['contents']))) {
    final g = map(map(s)['gridRenderer']);
    if (g.isEmpty) continue;
    final title = text(at(g, ['header', 'gridHeaderRenderer', 'title']));
    if (title == null) continue;
    final moods = <Mood>[];
    for (final i in arr(g['items'])) {
      final b = map(map(i)['musicNavigationButtonRenderer']);
      final params = at(b, ['clickCommand', 'browseEndpoint', 'params']);
      final name = text(b['buttonText']);
      if (params is! String || name == null) continue;
      final color =
          (b['solid'] is Map
              ? (map(b['solid'])['leftStripeColor'] as num?)?.toInt()
              : null) ??
          0;
      moods.add(Mood(title: name, params: params, color: color));
    }
    if (moods.isNotEmpty) out.add(MoodGroup(title: title, moods: moods));
  }
  return out;
}

MoodPage parseMood(dynamic v, String params) {
  final sec = at(v, [
    'contents',
    'singleColumnBrowseResultsRenderer',
    'tabs',
    0,
    'tabRenderer',
    'content',
    'sectionListRenderer',
  ]);
  final title = text(at(v, ['header', 'musicHeaderRenderer', 'title'])) ?? '';
  return MoodPage(
    params: params,
    title: title,
    shelves: parseShelves(at(sec, ['contents']), includeVideos: false),
  );
}

Charts parseCharts(dynamic v) {
  final sections = arr(
    at(v, [
      'contents',
      'singleColumnBrowseResultsRenderer',
      'tabs',
      0,
      'tabRenderer',
      'content',
      'sectionListRenderer',
      'contents',
    ]),
  );
  final top = <Track>[];
  final playlists = <BrowseCard>[];
  final artists = <String>[];
  for (final s in sections) {
    for (final i in arr(at(s, ['musicCarouselShelfRenderer', 'contents']))) {
      if (_isVideoItem(i)) continue;
      final card = twoRow(map(i)['musicTwoRowItemRenderer']);
      if (card != null) {
        if (card.target.kind == TargetKind.playlist) playlists.add(card);
        continue;
      }
      final row = map(i)['musicResponsiveListItemRenderer'];
      if (row.isEmpty) continue;
      final lc = listCard(row);
      if (lc != null &&
          lc.target.kind == TargetKind.artist &&
          lc.target.id != null) {
        artists.add(lc.target.id!);
        continue;
      }
      final t = listItem(row);
      if (t != null && top.length < 100) top.add(t);
    }
  }
  return Charts(top: top, playlists: playlists, artistIds: artists);
}

List<BrowseCard> parseNewAlbums(dynamic v) {
  final sections = arr(
    at(v, [
      'contents',
      'singleColumnBrowseResultsRenderer',
      'tabs',
      0,
      'tabRenderer',
      'content',
      'sectionListRenderer',
      'contents',
    ]),
  );
  return gridCards(sections);
}

List<BrowseCard> gridCards(List<dynamic> sections) {
  final out = <BrowseCard>[];
  for (final s in sections) {
    for (final i in arr(at(s, ['gridRenderer', 'items']))) {
      final c = twoRow(map(i)['musicTwoRowItemRenderer']);
      if (c != null) out.add(c);
    }
  }
  return out;
}

// ---------------------------------------------------------------------------
// Search

(List<dynamic> rows, String? continuation) searchPageRows(dynamic v) {
  final rows = <dynamic>[];
  String? token;
  final sections = arr(
    at(v, [
      'contents',
      'tabbedSearchResultsRenderer',
      'tabs',
      0,
      'tabRenderer',
      'content',
      'sectionListRenderer',
      'contents',
    ]),
  );
  if (sections.isNotEmpty) {
    for (final s in sections) {
      final shelf = map(s)['musicShelfRenderer'];
      if (shelf == null) continue;
      final items = arr(map(shelf)['contents']);
      rows.addAll(items);
      token ??= _continuation(shelf) ?? _itemToken(items);
    }
    return (rows, token);
  }
  final appended = arr(
    at(v, [
      'onResponseReceivedActions',
      0,
      'appendContinuationItemsAction',
      'continuationItems',
    ]),
  );
  if (appended.isNotEmpty) {
    return (appended.toList(), _itemToken(appended));
  }
  final contShelf = at(v, ['continuationContents', 'musicShelfContinuation']);
  if (contShelf != null) {
    final items = arr(map(contShelf)['contents']);
    return (items.toList(), _continuation(contShelf) ?? _itemToken(items));
  }
  final sec = at(v, ['continuationContents', 'sectionListContinuation']);
  if (sec != null) {
    for (final s in arr(map(sec)['contents'])) {
      final shelf = map(s)['musicShelfRenderer'];
      if (shelf == null) continue;
      final items = arr(map(shelf)['contents']);
      rows.addAll(items);
      token ??= _continuation(shelf) ?? _itemToken(items);
    }
    return (rows, token ?? _continuation(sec));
  }
  return (rows, token);
}

String? _itemToken(List<dynamic> items) {
  for (final i in items) {
    final more = at(i, ['continuationItemRenderer', 'continuationEndpoint']);
    if (more == null) continue;
    final direct = at(more, ['continuationCommand', 'token']);
    if (direct is String && direct.isNotEmpty) return direct;
    for (final c in arr(at(more, ['commandExecutorCommand', 'commands']))) {
      final t = at(c, ['continuationCommand', 'token']);
      if (t is String && t.isNotEmpty) return t;
    }
  }
  return null;
}

SearchTracksPage parseSearchTracksPage(dynamic v) {
  final (rows, token) = searchPageRows(v);
  final tracks = <Track>[];
  for (final i in rows) {
    final t = listItem(map(i)['musicResponsiveListItemRenderer']);
    if (t != null) tracks.add(t);
  }
  return SearchTracksPage(tracks: tracks, continuation: token);
}

SearchCardsPage parseSearchCardsPage(dynamic v) {
  final (rows, token) = searchPageRows(v);
  final cards = <BrowseCard>[];
  for (final i in rows) {
    final c = listCard(map(i)['musicResponsiveListItemRenderer']);
    if (c != null) cards.add(c);
  }
  // token not used by UI currently but keep available through cards? no field; ignore.
  return SearchCardsPage(cards: cards);
}

SearchLead parseSearchLead(dynamic v) {
  BrowseCard? top;
  Spelling? spelling;
  final artists = <BrowseCard>[];
  final albums = <BrowseCard>[];
  final playlists = <BrowseCard>[];

  final tabs = arr(at(v, ['contents', 'tabbedSearchResultsRenderer', 'tabs']));
  Map<String, dynamic>? tab;
  for (final t in tabs) {
    final tr = map(map(t)['tabRenderer']);
    if (tr['selected'] == true) {
      tab = tr;
      break;
    }
  }
  tab ??= tabs.isNotEmpty ? map(map(tabs.first)['tabRenderer']) : null;
  if (tab == null) return const SearchLead();

  for (final s in arr(
    at(tab, ['content', 'sectionListRenderer', 'contents']),
  )) {
    top ??= _topCard(map(s)['musicCardShelfRenderer']);
    for (final i in arr(at(s, ['itemSectionRenderer', 'contents']))) {
      final im = map(i);
      final showing = text(
        at(im, ['showingResultsForRenderer', 'correctedQuery']),
      );
      if (showing != null) {
        spelling = Spelling(SpellingKind.showingFor, showing);
      }
      final did = text(at(im, ['didYouMeanRenderer', 'correctedQuery']));
      if (did != null) spelling = Spelling(SpellingKind.didYouMean, did);

      final row = map(im['musicResponsiveListItemRenderer']);
      if (row.isEmpty) continue;
      final pt = pageType(row);
      final shelf = switch (pt) {
        'MUSIC_PAGE_TYPE_ARTIST' => artists,
        'MUSIC_PAGE_TYPE_ALBUM' || 'MUSIC_PAGE_TYPE_AUDIOBOOK' => albums,
        'MUSIC_PAGE_TYPE_PLAYLIST' => playlists,
        _ => null,
      };
      if (shelf == null) continue;
      final c = listCard(row);
      if (c != null) shelf.add(c);
    }
  }
  return SearchLead(
    top: top,
    spelling: spelling,
    artists: artists,
    albums: albums,
    playlists: playlists,
  );
}

BrowseCard? _topCard(dynamic renderer) {
  final r = map(renderer);
  if (r.isEmpty) return null;
  final title = text(r['title']);
  if (title == null || title.isEmpty) return null;
  final nav = at(r, ['title', 'runs', 0, 'navigationEndpoint']) ?? r['onTap'];
  final sub = r['subtitle'];
  final thumbList = thumbs(at(r, ['thumbnail', 'musicThumbnailRenderer']));
  Target? target;
  final vid = watchVideoId({'navigationEndpoint': nav});
  if (vid != null) {
    final duration = runs(sub)
        .map((run) => run['text'] as String? ?? '')
        .where(_looksLikeDuration)
        .map(parseDuration)
        .whereType<int>()
        .firstOrNull;
    target = Target.song(
      Track(
        id: vid,
        title: title,
        artists: artistLinks(sub),
        duration: duration,
        thumbs: thumbList,
        musicVideo: _musicVideo([nav]),
        video: _hasVideo([nav]),
        explicit: _explicitBadges(r['subtitleBadges']),
      ),
    );
  } else {
    target = _targetFromNav({'navigationEndpoint': nav});
  }
  if (target == null) return null;
  return BrowseCard(
    title: title,
    subtitle: text(sub) ?? '',
    thumbs: thumbList,
    target: target,
    round: target.kind == TargetKind.artist,
    links: artistLinks(sub),
    album: target.kind == TargetKind.song
        ? _browseIdFromMenuAlbum(r['menu'])
        : null,
  );
}

extension _FirstOrNull<E> on Iterable<E> {
  E? get firstOrNull => isEmpty ? null : first;
}

// ---------------------------------------------------------------------------
// Album / playlist

Map<String, dynamic>? _header(dynamic twoColumn) {
  final c = at(twoColumn, [
    'tabs',
    0,
    'tabRenderer',
    'content',
    'sectionListRenderer',
    'contents',
    0,
  ]);
  final cm = map(c);
  for (final k in [
    'musicResponsiveHeaderRenderer',
    'musicEditablePlaylistDetailHeaderRenderer',
  ]) {
    final h = cm[k];
    if (h is Map) {
      if (k == 'musicEditablePlaylistDetailHeaderRenderer') {
        final inner = at(h, ['header', 'musicResponsiveHeaderRenderer']);
        if (inner is Map) return map(inner);
      }
      return map(h);
    }
  }
  return null;
}

String? _mixFromHeader(Map<String, dynamic> h) {
  for (final b in arr(h['buttons'])) {
    final items = arr(at(b, ['menuRenderer', 'items']));
    for (final i in items) {
      final id = at(i, [
        'menuNavigationItemRenderer',
        'navigationEndpoint',
        'watchPlaylistEndpoint',
        'playlistId',
      ]);
      if (id is String && id.startsWith('RDAMPL')) return id;
    }
  }
  // Also check play button
  final pb = at(h, ['buttons']);
  for (final b in arr(pb)) {
    final nav = at(b, ['musicPlayButtonRenderer', 'playNavigationEndpoint']);
    final wp = at(nav, ['watchPlaylistEndpoint', 'playlistId']);
    if (wp is String && wp.startsWith('RDAMPL')) return wp;
  }
  return null;
}

CollectionPage? parseAlbum(dynamic v, String id) {
  final two = map(at(v, ['contents', 'twoColumnBrowseResultsRenderer']));
  final h = _header(two);
  if (h == null) return null;
  final title = text(h['title']);
  if (title == null || title.isEmpty) return null;
  final subtitleRuns = runs(h['subtitle'])
      .map((r) => r['text'] as String? ?? '')
      .where((s) => s.trim().isNotEmpty && s.trim() != '•')
      .map((s) => s.trim())
      .toList();
  final kind = subtitleRuns.isNotEmpty ? subtitleRuns.first : 'Album';
  String? year;
  for (final w in subtitleRuns.reversed) {
    if (RegExp(r'^\d{4}$').hasMatch(w)) {
      year = w;
      break;
    }
  }
  final artists = _links(h['straplineTextOne']);
  final names = artists.map((a) => a.name).join(', ');
  final subtitle = [kind, if (names.isNotEmpty) names, ?year].join(' • ');
  final thumbList = thumbs(at(h, ['thumbnail', 'musicThumbnailRenderer']));
  final albumLink = Link(name: title, id: id);
  final rows = <dynamic>[];
  for (final s in arr(
    at(two, ['secondaryContents', 'sectionListRenderer', 'contents']),
  )) {
    final shelf = map(s)['musicShelfRenderer'];
    if (shelf == null) continue;
    rows.addAll(arr(map(shelf)['contents']));
  }
  final tracks = <Track>[];
  for (final i in rows) {
    final t = listItem(map(i)['musicResponsiveListItemRenderer']);
    if (t == null) continue;
    tracks.add(_albumSong(t, thumbList, artists, albumLink));
  }
  // saveId from buttons
  String? saveId;
  for (final b in arr(h['buttons'])) {
    final candidates = [
      at(b, [
        'musicPlayButtonRenderer',
        'playNavigationEndpoint',
        'watchPlaylistEndpoint',
        'playlistId',
      ]),
      at(b, [
        'musicPlayButtonRenderer',
        'playNavigationEndpoint',
        'watchEndpoint',
        'playlistId',
      ]),
      at(b, [
        'toggleButtonRenderer',
        'defaultServiceEndpoint',
        'likeEndpoint',
        'target',
        'playlistId',
      ]),
    ];
    for (final c in candidates) {
      if (c is String && c.isNotEmpty) {
        saveId = c;
        break;
      }
    }
    if (saveId != null) break;
  }
  // Also look for save/like playlist id in menu.
  saveId ??= _playlistIdFromMenu(h['menu']);
  return CollectionPage(
    collection: Collection(
      id: id,
      isAlbum: true,
      title: title,
      subtitle: subtitle,
      saveId: saveId,
      mix: _mixFromHeader(h),
      artists: artists,
      description: text(
        at(h, ['description', 'musicDescriptionShelfRenderer', 'description']),
      ),
      thumbs: thumbList,
      tracks: tracks,
      count: tracks.length,
    ),
  );
}

String? _playlistIdFromMenu(dynamic menu) {
  for (final item in arr(at(menu, ['menuRenderer', 'items']))) {
    final nav = at(item, ['menuNavigationItemRenderer', 'navigationEndpoint']);
    final pl = at(nav, ['watchPlaylistEndpoint', 'playlistId']);
    if (pl is String && pl.startsWith('MPRE')) return pl; // album playlist id
  }
  return null;
}

Track _albumSong(
  Track t,
  List<Thumb> albumThumbs,
  List<Link> albumArtists,
  Link albumLink,
) {
  var artists = t.artists;
  if (artists.isEmpty) {
    artists = albumArtists;
  } else {
    artists = _fillArtistProfiles(artists, albumArtists);
  }
  return t.copyWith(
    thumbs: t.thumbs.isNotEmpty ? t.thumbs : albumThumbs,
    artists: artists,
    album: t.album ?? albumLink,
  );
}

List<Link> _fillArtistProfiles(List<Link> artists, List<Link> profiles) {
  final linked = artists
      .where((a) => a.id != null && a.id!.isNotEmpty)
      .map((a) => _creditName(a.name))
      .toSet();
  return artists.map((a) {
    if (a.id != null && a.id!.isNotEmpty) return a;
    final name = _creditName(a.name);
    if (linked.contains(name)) return a;
    final profile = _artistProfile(a.name, profiles);
    if (profile == null) return a;
    return Link(name: a.name, id: profile);
  }).toList();
}

String? _artistProfile(String name, List<Link> profiles) {
  final target = _creditName(name);
  String? first;
  var saw = false;
  for (final p in profiles) {
    if (_creditName(p.name) != target) continue;
    saw = true;
    if (p.id == null) return null;
    first ??= p.id;
    if (p.id != first) return null;
  }
  return saw ? first : null;
}

String _creditName(String name) => name
    .toLowerCase()
    .split(RegExp(r'\s+'))
    .where((e) => e.isNotEmpty)
    .join(' ');

({List<Track> tracks, List<String?> setIds, String? continuation}) _listPage(
  List<dynamic> items,
) {
  final tracks = <Track>[];
  final setIds = <String?>[];
  for (final i in items) {
    final r = map(i)['musicResponsiveListItemRenderer'];
    if (r == null) {
      // episode row / other - skip for now
      continue;
    }
    final rm = map(r);
    if (_greyedOut(rm)) continue;
    final t = listItem(rm);
    if (t == null) continue;
    tracks.add(t);
    final setId = at(rm, ['playlistItemData', 'playlistSetVideoId']);
    setIds.add(setId is String ? setId : null);
  }
  return (tracks: tracks, setIds: setIds, continuation: _itemToken(items));
}

bool _greyedOut(Map<String, dynamic> row) {
  return row['musicItemRendererDisplayPolicy'] ==
      'MUSIC_ITEM_RENDERER_DISPLAY_POLICY_GREY_OUT';
}

CollectionPage? parsePlaylist(dynamic v, String id) {
  final two = map(at(v, ['contents', 'twoColumnBrowseResultsRenderer']));
  final h = _header(two);
  if (h == null) return null;
  final shelf = at(two, [
    'secondaryContents',
    'sectionListRenderer',
    'contents',
    0,
  ]);
  final shelfRenderer =
      map(shelf)['musicPlaylistShelfRenderer'] ??
      map(shelf)['musicShelfRenderer'];
  final shelfMap = map(shelfRenderer);
  final page = _listPage(arr(shelfMap['contents']));
  final token = page.continuation ?? _continuation(shelfMap);

  final face = at(h, ['facepile', 'avatarStackViewModel']);
  Link? owner;
  final ownerName = at(face, ['text', 'content']);
  if (ownerName is String && ownerName.isNotEmpty) {
    final ownerId = at(face, [
      'rendererContext',
      'commandContext',
      'onTap',
      'innertubeCommand',
      'browseEndpoint',
      'browseId',
    ]);
    owner = Link(name: ownerName, id: ownerId is String ? ownerId : null);
  }
  final owners = <Link>[?owner, ..._links(h['straplineTextOne'])];
  final count = _songCount(h['secondSubtitle']);
  final subtitle = owners.isNotEmpty ? owners.first.name : '';
  final thumbList = thumbs(at(h, ['thumbnail', 'musicThumbnailRenderer']));
  // Also try cropped square
  final thumbList2 = thumbList.isNotEmpty
      ? thumbList
      : thumbs(at(h, ['thumbnail', 'croppedSquareThumbnailRenderer']));

  return CollectionPage(
    collection: Collection(
      id: id,
      isAlbum: false,
      title: text(h['title']) ?? '',
      subtitle: subtitle,
      mix: _mixFromHeader(h),
      artists: owners.where((o) => o.id != null && o.id!.isNotEmpty).toList(),
      description: text(
        at(h, ['description', 'musicDescriptionShelfRenderer', 'description']),
      ),
      thumbs: thumbList2,
      tracks: page.tracks,
      setIds: page.setIds,
      count: count ?? page.tracks.length,
      owned: _isOwned(two),
    ),
    continuation: token,
  );
}

bool _isOwned(Map<String, dynamic> two) {
  return at(two, [
        'tabs',
        0,
        'tabRenderer',
        'content',
        'sectionListRenderer',
        'contents',
        0,
        'musicEditablePlaylistDetailHeaderRenderer',
      ])
      is Map;
}

int? _songCount(dynamic subtitle) {
  // Look through runs for a count-like number next to "songs"/"tracks" in any form.
  for (final run in runs(subtitle)) {
    final t = (run['text'] as String? ?? '').trim();
    final n = _loneCount(t);
    if (n != null && n > 0 && n < 1000000) {
      // Heuristic: likely a song count if it's a small-ish number. Also accept plain ints.
      final lower = t.toLowerCase();
      if (lower.contains('song') ||
          lower.contains('track') ||
          RegExp(r'^\d[\d,\.\s\u00A0\u202F]*$').hasMatch(t)) {
        return n;
      }
    }
  }
  // fallback: any lone number
  for (final run in runs(subtitle)) {
    final t = (run['text'] as String? ?? '').trim();
    if (RegExp(r'^\d+$').hasMatch(t)) return int.tryParse(t);
  }
  return null;
}

TracksPage parsePlaylistContinuation(dynamic v) {
  // onResponseReceivedActions appendContinuationItemsAction
  final appended = arr(
    at(v, [
      'onResponseReceivedActions',
      0,
      'appendContinuationItemsAction',
      'continuationItems',
    ]),
  );
  if (appended.isNotEmpty) {
    final page = _listPage(appended);
    return TracksPage(
      tracks: page.tracks,
      setIds: page.setIds,
      continuation: page.continuation,
    );
  }
  final cont = at(v, ['continuationContents']);
  final shelf =
      at(cont, ['musicPlaylistShelfContinuation']) ??
      at(cont, ['musicShelfContinuation']);
  if (shelf != null) {
    final page = _listPage(arr(map(shelf)['contents']));
    return TracksPage(
      tracks: page.tracks,
      setIds: page.setIds,
      continuation: page.continuation ?? _continuation(shelf),
    );
  }
  // sectionListContinuation
  final sec = at(cont, ['sectionListContinuation']);
  if (sec != null) {
    final tracks = <Track>[];
    final setIds = <String?>[];
    String? token;
    for (final s in arr(map(sec)['contents'])) {
      final shelf2 = map(s)['musicShelfRenderer'];
      if (shelf2 == null) continue;
      final page = _listPage(arr(map(shelf2)['contents']));
      tracks.addAll(page.tracks);
      setIds.addAll(page.setIds);
      token ??= page.continuation ?? _continuation(shelf2);
    }
    return TracksPage(
      tracks: tracks,
      setIds: setIds,
      continuation: token ?? _continuation(sec),
    );
  }
  return const TracksPage(tracks: []);
}

CollectionPage parseLibrarySongs(dynamic v) {
  final sections = arr(
    at(v, [
      'contents',
      'singleColumnBrowseResultsRenderer',
      'tabs',
      0,
      'tabRenderer',
      'content',
      'sectionListRenderer',
      'contents',
    ]),
  );
  Map<String, dynamic>? shelf;
  for (final s in sections) {
    final ms = map(s)['musicShelfRenderer'];
    if (ms is Map) {
      shelf = map(ms);
      break;
    }
  }
  final page = shelf == null
      ? (tracks: <Track>[], setIds: <String?>[], continuation: null)
      : _listPage(arr(shelf['contents']));
  final token =
      page.continuation ?? (shelf == null ? null : _continuation(shelf));
  return CollectionPage(
    collection: Collection(
      id: 'FEmusic_liked_videos',
      isAlbum: false,
      title: 'Liked songs',
      subtitle: '',
      tracks: page.tracks,
      setIds: page.setIds,
      count: page.tracks.length,
    ),
    continuation: token,
  );
}

List<Track> parseHistory(dynamic v) {
  final sections = arr(
    at(v, [
      'contents',
      'singleColumnBrowseResultsRenderer',
      'tabs',
      0,
      'tabRenderer',
      'content',
      'sectionListRenderer',
      'contents',
    ]),
  );
  final seen = <String>{};
  final out = <Track>[];
  for (final s in sections) {
    for (final i in arr(at(s, ['musicShelfRenderer', 'contents']))) {
      final t = listItem(map(i)['musicResponsiveListItemRenderer']);
      if (t == null) continue;
      if (!seen.add(t.id)) continue;
      out.add(t);
    }
  }
  return out;
}

// ---------------------------------------------------------------------------
// Artist

ArtistPage? parseArtist(dynamic v, String id) {
  final headerObj = at(v, ['header']);
  Map<String, dynamic>? h;
  for (final k in [
    'musicImmersiveHeaderRenderer',
    'musicVisualHeaderRenderer',
    'musicHeaderRenderer',
  ]) {
    final cand = at(headerObj, [k]);
    if (cand is Map) {
      h = map(cand);
      break;
    }
  }
  h ??= map(at(headerObj, ['musicImmersiveHeaderRenderer']));
  if (h.isEmpty) {
    // try first key
    if (headerObj is Map && headerObj.isNotEmpty) {
      h = map(headerObj.values.first);
    }
  }
  final name = text(h['title']) ?? '';
  if (name.isEmpty) return null;
  final sub = map(at(h, ['subscriptionButton', 'subscribeButtonRenderer']));
  final subscribers = _count(
    text(sub['subscriberCountText']) ??
        text(sub['shortSubscriberCountText']) ??
        '',
  );
  final monthly = _count(text(h['monthlyListenerCount']) ?? '');

  final sections = arr(
    at(v, [
      'contents',
      'singleColumnBrowseResultsRenderer',
      'tabs',
      0,
      'tabRenderer',
      'content',
      'sectionListRenderer',
      'contents',
    ]),
  );
  final top = <Track>[];
  String? topPlaylist;
  final releases = <ArtistReleaseShelf>[];
  final videos = <BrowseCard>[];
  final similar = <BrowseCard>[];
  final playlists = <BrowseCard>[];
  final library = <BrowseCard>[];
  String? libraryList;

  for (final s in sections) {
    final shelf = map(s)['musicShelfRenderer'];
    if (shelf.isNotEmpty && top.isEmpty) {
      for (final i in arr(shelf['contents'])) {
        final t = listItem(map(i)['musicResponsiveListItemRenderer']);
        if (t != null) top.add(t);
      }
      final ep =
          shelf['bottomEndpoint'] ??
          at(shelf, ['title', 'runs', 0, 'navigationEndpoint']);
      final bid = at(ep, ['browseEndpoint', 'browseId']);
      if (bid is String && bid.isNotEmpty) {
        topPlaylist = bid.startsWith('VL') ? bid.substring(2) : bid;
      }
      continue;
    }
    final carousel = map(s)['musicCarouselShelfRenderer'];
    if (carousel.isEmpty) continue;
    final header = map(
      at(carousel, ['header', 'musicCarouselShelfBasicHeaderRenderer']),
    );
    final title = text(header['title']) ?? '';
    final titleBrowse = at(header, [
      'title',
      'runs',
      0,
      'navigationEndpoint',
      'browseEndpoint',
      'browseId',
    ]);
    if (titleBrowse is String && titleBrowse.startsWith('MPLA')) {
      libraryList = titleBrowse;
      for (final i in arr(carousel['contents'])) {
        final c = twoRow(map(i)['musicTwoRowItemRenderer']);
        if (c != null) library.add(c);
      }
      continue;
    }
    final cards = <BrowseCard>[];
    for (final i in arr(carousel['contents'])) {
      final c = twoRow(map(i)['musicTwoRowItemRenderer']);
      if (c != null) cards.add(c);
    }
    if (cards.isEmpty) continue;
    final releaseCards = <BrowseCard>[];
    for (final c in cards) {
      switch (c.target.kind) {
        case TargetKind.album:
          releaseCards.add(c);
          break;
        case TargetKind.playlist:
          playlists.add(c);
          break;
        case TargetKind.artist:
          similar.add(c);
          break;
        case TargetKind.song:
          videos.add(c);
          break;
      }
    }
    if (releaseCards.isNotEmpty) {
      releases.add(
        ArtistReleaseShelf(
          title: title.isEmpty ? 'Releases' : title,
          cards: releaseCards,
        ),
      );
    } else if (videos.isEmpty && similar.isEmpty && playlists.isEmpty) {
      // unknown shelf type; ignore
    }
  }

  return ArtistPage(
    id: id,
    name: name,
    banner: thumbs(at(h, ['thumbnail', 'musicThumbnailRenderer'])),
    subscribers: subscribers,
    monthlyAudience: monthly,
    subscribed: sub['subscribed'] == true,
    channelId: sub['channelId'] as String?,
    mix:
        at(h, [
              'startRadioButton',
              'buttonRenderer',
              'navigationEndpoint',
              'watchEndpoint',
              'playlistId',
            ])
            as String?,
    description: text(h['description']),
    top: top,
    topPlaylist: topPlaylist,
    releases: releases,
    videos: videos,
    similar: similar,
    playlists: playlists,
    library: library,
    libraryList: libraryList,
  );
}

// ---------------------------------------------------------------------------
// Account

/// First value stored under [key] anywhere in [v].
dynamic findKey(dynamic v, String key) {
  if (v is Map) {
    if (v.containsKey(key)) return v[key];
    for (final value in v.values) {
      final found = findKey(value, key);
      if (found != null) return found;
    }
  } else if (v is List) {
    for (final item in v) {
      final found = findKey(item, key);
      if (found != null) return found;
    }
  }
  return null;
}

/// The account's name and photo from an `account/account_menu` answer.
AccountInfo? parseAccountMenu(dynamic v) {
  final header = map(findKey(v, 'activeAccountHeaderRenderer'));
  if (header.isEmpty) return null;
  final name = text(header['accountName']);
  String? photo;
  for (final t in arr(at(header, ['accountPhoto', 'thumbnails']))) {
    final url = map(t)['url'];
    if (url is String && url.isNotEmpty) photo = url;
  }
  if (name == null && photo == null) return null;
  return AccountInfo(name: name, photo: photo);
}

// ---------------------------------------------------------------------------
// Library / grid continuations

({List<BrowseCard> cards, String? continuation}) parseGridContinuation(
  dynamic v,
) {
  final items = arr(
    at(v, [
      'onResponseReceivedActions',
      0,
      'appendContinuationItemsAction',
      'continuationItems',
    ]),
  );
  if (items.isNotEmpty) {
    final cards = <BrowseCard>[];
    for (final i in items) {
      final c = twoRow(map(i)['musicTwoRowItemRenderer']);
      if (c != null) cards.add(c);
    }
    return (cards: cards, continuation: _itemToken(items));
  }
  final grid = at(v, ['continuationContents', 'gridContinuation']);
  if (grid != null) {
    final gItems = arr(map(grid)['items']);
    final cards = <BrowseCard>[];
    for (final i in gItems) {
      final c = twoRow(map(i)['musicTwoRowItemRenderer']);
      if (c != null) cards.add(c);
    }
    return (
      cards: cards,
      continuation: _continuation(grid) ?? _itemToken(gItems),
    );
  }
  return (cards: <BrowseCard>[], continuation: null);
}

List<BrowseCard> parseSavedGrid(dynamic v) {
  // For browse with continuation token, the response comes as continuationContents.sectionListContinuation
  final sec = at(v, ['continuationContents', 'sectionListContinuation']);
  if (sec != null) {
    final sections = arr(map(sec)['contents']);
    final cards = gridCards(sections);
    // Also sometimes gridRenderer is directly in a section
    if (cards.isNotEmpty) return cards;
  }
  // direct browse
  final sections = arr(
    at(v, [
      'contents',
      'singleColumnBrowseResultsRenderer',
      'tabs',
      0,
      'tabRenderer',
      'content',
      'sectionListRenderer',
      'contents',
    ]),
  );
  return gridCards(sections);
}

String? parseGridNextToken(dynamic v) {
  final sec = at(v, ['continuationContents', 'sectionListContinuation']);
  if (sec != null) {
    for (final s in arr(map(sec)['contents'])) {
      final g = map(s)['gridRenderer'];
      if (g.isEmpty) continue;
      final t = _continuation(g) ?? _itemToken(arr(g['items']));
      if (t != null) return t;
    }
    return _continuation(sec);
  }
  final sections = arr(
    at(v, [
      'contents',
      'singleColumnBrowseResultsRenderer',
      'tabs',
      0,
      'tabRenderer',
      'content',
      'sectionListRenderer',
      'contents',
    ]),
  );
  for (final s in sections) {
    final g = map(s)['gridRenderer'];
    if (g.isEmpty) continue;
    final t = _continuation(g) ?? _itemToken(arr(g['items']));
    if (t != null) return t;
  }
  return null;
}

List<BrowseCard> parseListCards(dynamic v) {
  // For subscribed artists browse
  final sections = arr(
    at(v, [
      'contents',
      'singleColumnBrowseResultsRenderer',
      'tabs',
      0,
      'tabRenderer',
      'content',
      'sectionListRenderer',
      'contents',
    ]),
  );
  final out = <BrowseCard>[];
  for (final s in sections) {
    final shelf = map(s)['musicShelfRenderer'];
    if (shelf.isEmpty) continue;
    for (final i in arr(shelf['contents'])) {
      final c = listCard(map(i)['musicResponsiveListItemRenderer']);
      if (c != null) out.add(c);
    }
  }
  return out;
}

String? parseListNextToken(dynamic v) {
  final sections = arr(
    at(v, [
      'contents',
      'singleColumnBrowseResultsRenderer',
      'tabs',
      0,
      'tabRenderer',
      'content',
      'sectionListRenderer',
      'contents',
    ]),
  );
  for (final s in sections) {
    final shelf = map(s)['musicShelfRenderer'];
    if (shelf.isEmpty) continue;
    final t = _continuation(shelf) ?? _itemToken(arr(shelf['contents']));
    if (t != null) return t;
  }
  return null;
}

({List<BrowseCard> cards, String? continuation}) parseShelfListContinuation(
  dynamic v,
) {
  final appended = arr(
    at(v, [
      'onResponseReceivedActions',
      0,
      'appendContinuationItemsAction',
      'continuationItems',
    ]),
  );
  if (appended.isNotEmpty) {
    final cards = <BrowseCard>[];
    for (final i in appended) {
      final c = listCard(map(i)['musicResponsiveListItemRenderer']);
      if (c != null) cards.add(c);
    }
    return (cards: cards, continuation: _itemToken(appended));
  }
  final more = at(v, ['continuationContents', 'musicShelfContinuation']);
  if (more != null) {
    final items = arr(map(more)['contents']);
    final cards = <BrowseCard>[];
    for (final i in items) {
      final c = listCard(map(i)['musicResponsiveListItemRenderer']);
      if (c != null) cards.add(c);
    }
    return (
      cards: cards,
      continuation: _continuation(more) ?? _itemToken(items),
    );
  }
  return (cards: <BrowseCard>[], continuation: null);
}

// ---------------------------------------------------------------------------
// Radio / next

TracksPage parseRadioNext(dynamic v) {
  final panel = at(v, [
    'contents',
    'singleColumnMusicWatchNextResultsRenderer',
    'tabbedRenderer',
    'watchNextTabbedResultsRenderer',
    'tabs',
    0,
    'tabRenderer',
    'content',
    'musicQueueRenderer',
    'content',
    'playlistPanelRenderer',
  ]);
  return _panelPage(panel);
}

TracksPage parseRadioContinuation(dynamic v) {
  final panel = at(v, ['continuationContents', 'playlistPanelContinuation']);
  return _panelPage(panel);
}

TracksPage _panelPage(dynamic panel) {
  final pm = map(panel);
  final items = arr(pm['contents']);
  final tracks = <Track>[];
  for (final i in items) {
    final wrapped = at(i, [
      'playlistPanelVideoWrapperRenderer',
      'primaryRenderer',
      'playlistPanelVideoRenderer',
    ]);
    final r = wrapped is Map
        ? map(wrapped)
        : map(i['playlistPanelVideoRenderer']);
    if (r.isEmpty) continue;
    final t = panelItem(r);
    if (t != null) tracks.add(t);
  }
  final token = _continuation(pm);
  return TracksPage(tracks: tracks, continuation: token);
}

// ---------------------------------------------------------------------------
// Lyrics

/// Extract browse id for lyrics tab from next/watch response.
String? parseLyricsBrowseId(dynamic nextResponse) {
  final tabs = arr(
    at(nextResponse, [
      'contents',
      'singleColumnMusicWatchNextResultsRenderer',
      'tabbedRenderer',
      'watchNextTabbedResultsRenderer',
      'tabs',
    ]),
  );
  for (final t in tabs) {
    final id = at(t, ['tabRenderer', 'endpoint', 'browseEndpoint', 'browseId']);
    if (id is String && id.startsWith('MPLY')) return id;
  }
  // fallback: any browse endpoint
  for (final t in tabs) {
    final id = at(t, ['tabRenderer', 'endpoint', 'browseEndpoint', 'browseId']);
    if (id is String && id.isNotEmpty) return id;
  }
  return null;
}

/// Parse plain lyrics text from browse lyrics response.
String? parseLyricsBrowseText(dynamic browseResponse) {
  // musicDescriptionShelfRenderer
  final contents = arr(
    at(browseResponse, ['contents', 'sectionListRenderer', 'contents']),
  );
  final lines = <String>[];
  for (final s in contents) {
    final desc = at(s, ['musicDescriptionShelfRenderer', 'description']);
    if (desc == null) continue;
    final t = text(desc);
    if (t != null && t.trim().isNotEmpty) {
      lines.add(t.trim());
      continue;
    }
    // sometimes runs are split as lines
    for (final run in runs(desc)) {
      final rt = run['text'] as String?;
      if (rt != null) lines.add(rt);
    }
  }
  if (lines.isNotEmpty) {
    final joined = lines.join('\n').trim();
    return joined.isEmpty ? null : joined;
  }
  // newer structure
  final runsList = arr(
    at(browseResponse, [
      'contents',
      'elementRenderer',
      'newElement',
      'type',
      'componentType',
      'model',
      'timedLyricsModel',
      'lyricsData',
      'timedLyricsData',
    ]),
  );
  if (runsList.isNotEmpty) {
    final out = <String>[];
    for (final l in runsList) {
      final line = map(l)['lyricLine'];
      if (line is String && line.trim().isNotEmpty) out.add(line.trim());
    }
    if (out.isNotEmpty) return out.join('\n');
  }
  return null;
}
