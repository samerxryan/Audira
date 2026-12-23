// Core data types for Audira Mobile, ported from the desktop app's `src/model.rs` and
// `src/backend.rs`. They are parsed from YouTube Music responses in `ytm_parser.dart`.

class Thumb {
  const Thumb({required this.url, required this.width, required this.height});

  final String url;
  final int width;
  final int height;

  Map<String, dynamic> toJson() => {
    'url': url,
    'width': width,
    'height': height,
  };

  factory Thumb.fromJson(Map<String, dynamic> json) => Thumb(
    url: json['url'] as String? ?? '',
    width: (json['width'] as num?)?.toInt() ?? 0,
    height: (json['height'] as num?)?.toInt() ?? 0,
  );
}

/// Smallest thumbnail at least [minPx] wide (falls back to the largest one).
Thumb? pickThumb(List<Thumb> thumbs, int minPx) {
  int squareSide(Thumb t) {
    final ratio = t.height > 0 ? t.width / t.height : 1.0;
    if (ratio > 1.6) return t.height;
    if (ratio > 1.2) return (t.height * 0.75).round();
    return t.width;
  }

  Thumb? best;
  int? bestSide;
  for (final t in thumbs) {
    final side = squareSide(t);
    if (side >= minPx && (bestSide == null || side < bestSide)) {
      best = t;
      bestSide = side;
    }
  }
  if (best != null) return best;
  for (final t in thumbs) {
    final side = squareSide(t);
    if (bestSide == null || side > bestSide) {
      best = t;
      bestSide = side;
    }
  }
  return best;
}

/// Asks Google's image CDN for a specific size so thumbnails stay sharp without
/// downloading huge originals (port of `model::sized`).
String sizedUrl(String url, int px, {bool wide = false}) {
  if (url.contains('googleusercontent.com') || url.contains('ggpht.com')) {
    final i = url.lastIndexOf('=');
    if (i >= 0) {
      final crop = !wide && _squareCrop(url.substring(i + 1));
      return '${url.substring(0, i)}=w$px-h$px${crop ? '-p' : ''}-l90-rj';
    }
  }
  return url;
}

bool _squareCrop(String opts) {
  final parts = opts.split('-');
  if (!parts.any((p) => p == 'p' || p == 'c')) return false;
  int? number(String prefix) {
    for (final p in parts) {
      if (p.startsWith(prefix)) {
        final n = int.tryParse(p.substring(prefix.length));
        if (n != null) return n;
      }
    }
    return null;
  }

  if (parts.any(
    (p) => p.startsWith('s') && int.tryParse(p.substring(1)) != null,
  )) {
    return true;
  }
  final w = number('w');
  final h = number('h');
  return w != null && h != null && w == h;
}

/// The best image URL for artwork drawn at [px], sized for Google's CDN.
String? artworkUrl(List<Thumb> thumbs, int px) {
  final t = pickThumb(thumbs, px);
  if (t == null || t.url.isEmpty) return null;
  return sizedUrl(t.url, px);
}

class Link {
  const Link({required this.name, this.id});

  final String name;
  final String? id;

  Map<String, dynamic> toJson() => {'name': name, 'id': id};
  factory Link.fromJson(Map<String, dynamic> json) =>
      Link(name: json['name'] as String? ?? '', id: json['id'] as String?);

  @override
  bool operator ==(Object other) =>
      other is Link && other.name == name && other.id == id;
  @override
  int get hashCode => Object.hash(name, id);
}

class Track {
  const Track({
    required this.id,
    required this.title,
    this.artists = const [],
    this.album,
    this.duration,
    this.thumbs = const [],
    this.trackNr,
    this.plays,
    this.musicVideo = false,
    this.video = false,
    this.explicit = false,
    this.standsFor,
  });

  final String id;
  final String title;
  final List<Link> artists;
  final Link? album;

  /// Seconds; unknown for some feed items until playback reports it.
  final int? duration;
  final List<Thumb> thumbs;
  final int? trackNr;

  /// Play count, as YouTube Music shows it on artist pages and in search.
  final int? plays;

  /// An official music video (not the song).
  final bool musicVideo;

  /// A video to show, not a song (official music video or any other upload).
  final bool video;
  final bool explicit;

  /// The video this song stands in for in Liked Music.
  final String? standsFor;

  String get artistLine => artists.map((a) => a.name).join(', ');
  String get artistLineOrFallback =>
      artists.isEmpty ? 'Unknown artist' : artistLine;
  bool get hasVideo => video || musicVideo;
  String? get firstArtistId {
    for (final a in artists) {
      if (a.id != null && a.id!.isNotEmpty) return a.id;
    }
    return null;
  }

  Track copyWith({
    String? id,
    String? title,
    List<Link>? artists,
    Link? album,
    int? duration,
    List<Thumb>? thumbs,
    int? trackNr,
    int? plays,
    bool? musicVideo,
    bool? video,
    bool? explicit,
    String? standsFor,
  }) => Track(
    id: id ?? this.id,
    title: title ?? this.title,
    artists: artists ?? this.artists,
    album: album ?? this.album,
    duration: duration ?? this.duration,
    thumbs: thumbs ?? this.thumbs,
    trackNr: trackNr ?? this.trackNr,
    plays: plays ?? this.plays,
    musicVideo: musicVideo ?? this.musicVideo,
    video: video ?? this.video,
    explicit: explicit ?? this.explicit,
    standsFor: standsFor ?? this.standsFor,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'artists': artists.map((a) => a.toJson()).toList(),
    if (album != null) 'album': album!.toJson(),
    'duration': duration,
    'thumbs': thumbs.map((t) => t.toJson()).toList(),
    'trackNr': trackNr,
    'plays': plays,
    'musicVideo': musicVideo,
    'video': video,
    'explicit': explicit,
    if (standsFor != null) 'standsFor': standsFor,
  };

  factory Track.fromJson(Map<String, dynamic> json) => Track(
    id: json['id'] as String? ?? '',
    title: json['title'] as String? ?? '',
    artists: (json['artists'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Link.fromJson(Map<String, dynamic>.from(e)))
        .toList(),
    album: json['album'] is Map
        ? Link.fromJson(Map<String, dynamic>.from(json['album'] as Map))
        : null,
    duration: (json['duration'] as num?)?.toInt(),
    thumbs: (json['thumbs'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Thumb.fromJson(Map<String, dynamic>.from(e)))
        .toList(),
    trackNr: (json['trackNr'] as num?)?.toInt(),
    plays: (json['plays'] as num?)?.toInt(),
    musicVideo: json['musicVideo'] as bool? ?? false,
    video: json['video'] as bool? ?? false,
    explicit: json['explicit'] as bool? ?? false,
    standsFor: json['standsFor'] as String?,
  );

  @override
  bool operator ==(Object other) =>
      other is Track && other.id == id && other.title == title;
  @override
  int get hashCode => Object.hash(id, title);

  @override
  String toString() => 'Track($id, $title)';
}

/// What a card or shelf item opens.
enum TargetKind { song, album, playlist, artist }

class Target {
  Target.song(Track this.track) : kind = TargetKind.song, id = track.id;
  const Target.album(this.id) : kind = TargetKind.album, track = null;
  const Target.playlist(this.id) : kind = TargetKind.playlist, track = null;
  const Target.artist(this.id) : kind = TargetKind.artist, track = null;

  final TargetKind kind;
  final String? id;
  final Track? track;

  String get key => '${kind.name}:$id';

  Map<String, dynamic> toJson() => {
    'kind': kind.name,
    if (id != null) 'id': id,
    if (track != null) 'track': track!.toJson(),
  };

  factory Target.fromJson(Map<String, dynamic> json) {
    switch (json['kind']) {
      case 'song':
        return Target.song(
          Track.fromJson(
            Map<String, dynamic>.from(json['track'] as Map? ?? const {}),
          ),
        );
      case 'album':
        return Target.album(json['id'] as String? ?? '');
      case 'playlist':
        return Target.playlist(json['id'] as String? ?? '');
      default:
        return Target.artist(json['id'] as String? ?? '');
    }
  }
}

class BrowseCard {
  const BrowseCard({
    required this.title,
    required this.subtitle,
    required this.thumbs,
    required this.target,
    this.round = false,
    this.links = const [],
    this.album,
  });

  final String title;
  final String subtitle;
  final List<Thumb> thumbs;
  final Target target;

  /// Artists are shown as circles.
  final bool round;

  /// Artists named in the subtitle; clicking one opens their page.
  final List<Link> links;

  /// A song card's album, from its menu.
  final String? album;

  Map<String, dynamic> toJson() => {
    'title': title,
    'subtitle': subtitle,
    'thumbs': thumbs.map((t) => t.toJson()).toList(),
    'target': target.toJson(),
    'round': round,
    'links': links.map((l) => l.toJson()).toList(),
    if (album != null) 'album': album,
  };

  factory BrowseCard.fromJson(Map<String, dynamic> json) => BrowseCard(
    title: json['title'] as String? ?? '',
    subtitle: json['subtitle'] as String? ?? '',
    thumbs: (json['thumbs'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Thumb.fromJson(Map<String, dynamic>.from(e)))
        .toList(),
    target: Target.fromJson(
      Map<String, dynamic>.from(json['target'] as Map? ?? const {}),
    ),
    round: json['round'] as bool? ?? false,
    links: (json['links'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Link.fromJson(Map<String, dynamic>.from(e)))
        .toList(),
    album: json['album'] as String?,
  );
}

class Chip {
  const Chip({required this.title, this.params, this.selected = false});

  final String title;

  /// Browse params selecting this mood; `null` clears the filter.
  final String? params;
  final bool selected;

  Map<String, dynamic> toJson() => {
    'title': title,
    'params': params,
    'selected': selected,
  };
  factory Chip.fromJson(Map<String, dynamic> json) => Chip(
    title: json['title'] as String? ?? '',
    params: json['params'] as String?,
    selected: json['selected'] as bool? ?? false,
  );
}

enum ShelfLayout { cards, songs }

class Shelf {
  const Shelf.cards({
    required this.title,
    this.strapline,
    this.strapThumb,
    this.own = false,
    this.speedDial = false,
    required this.cards,
  }) : layout = ShelfLayout.cards,
       tracks = const [],
       rows = 0,
       episodes = false;

  const Shelf.songs({
    required this.title,
    this.strapline,
    this.strapThumb,
    this.own = false,
    required this.tracks,
    required this.rows,
    this.episodes = false,
  }) : layout = ShelfLayout.songs,
       cards = const [],
       speedDial = false;

  final String title;
  final String? strapline;
  final String? strapThumb;
  final bool own;
  final bool speedDial;
  final ShelfLayout layout;
  final List<BrowseCard> cards;
  final List<Track> tracks;
  final int rows;
  final bool episodes;

  Map<String, dynamic> toJson() => {
    'title': title,
    'strapline': strapline,
    'strapThumb': strapThumb,
    'own': own,
    'speedDial': speedDial,
    'layout': layout.name,
    if (layout == ShelfLayout.cards)
      'cards': cards.map((c) => c.toJson()).toList(),
    if (layout == ShelfLayout.songs) ...{
      'tracks': tracks.map((t) => t.toJson()).toList(),
      'rows': rows,
      'episodes': episodes,
    },
  };

  factory Shelf.fromJson(Map<String, dynamic> json) {
    if (json['layout'] == 'songs') {
      return Shelf.songs(
        title: json['title'] as String? ?? '',
        strapline: json['strapline'] as String?,
        strapThumb: json['strapThumb'] as String?,
        own: json['own'] as bool? ?? false,
        tracks: (json['tracks'] as List? ?? const [])
            .whereType<Map>()
            .map((e) => Track.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        rows: (json['rows'] as num?)?.toInt() ?? 4,
        episodes: json['episodes'] as bool? ?? false,
      );
    }
    return Shelf.cards(
      title: json['title'] as String? ?? '',
      strapline: json['strapline'] as String?,
      strapThumb: json['strapThumb'] as String?,
      own: json['own'] as bool? ?? false,
      speedDial: json['speedDial'] as bool? ?? false,
      cards: (json['cards'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => BrowseCard.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }
}

class HomePage {
  const HomePage({
    this.chips = const [],
    this.shelves = const [],
    this.continuation,
  });

  final List<Chip> chips;
  final List<Shelf> shelves;
  final String? continuation;

  HomePage copyWith({
    List<Chip>? chips,
    List<Shelf>? shelves,
    String? continuation,
    bool clearContinuation = false,
  }) => HomePage(
    chips: chips ?? this.chips,
    shelves: shelves ?? this.shelves,
    continuation: clearContinuation
        ? null
        : (continuation ?? this.continuation),
  );

  Map<String, dynamic> toJson() => {
    'chips': chips.map((c) => c.toJson()).toList(),
    'shelves': shelves.map((s) => s.toJson()).toList(),
    'continuation': continuation,
  };

  factory HomePage.fromJson(Map<String, dynamic> json) => HomePage(
    chips: (json['chips'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Chip.fromJson(Map<String, dynamic>.from(e)))
        .toList(),
    shelves: (json['shelves'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Shelf.fromJson(Map<String, dynamic>.from(e)))
        .toList(),
    continuation: json['continuation'] as String?,
  );
}

class Mood {
  const Mood({required this.title, required this.params, this.color = 0});

  final String title;
  final String params;
  final int color;

  Map<String, dynamic> toJson() => {
    'title': title,
    'params': params,
    'color': color,
  };
  factory Mood.fromJson(Map<String, dynamic> json) => Mood(
    title: json['title'] as String? ?? '',
    params: json['params'] as String? ?? '',
    color: (json['color'] as num?)?.toInt() ?? 0,
  );
}

class MoodGroup {
  const MoodGroup({required this.title, required this.moods});

  final String title;
  final List<Mood> moods;

  Map<String, dynamic> toJson() => {
    'title': title,
    'moods': moods.map((m) => m.toJson()).toList(),
  };
  factory MoodGroup.fromJson(Map<String, dynamic> json) => MoodGroup(
    title: json['title'] as String? ?? '',
    moods: (json['moods'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Mood.fromJson(Map<String, dynamic>.from(e)))
        .toList(),
  );
}

class MoodPage {
  const MoodPage({
    required this.params,
    required this.title,
    required this.shelves,
  });

  final String params;
  final String title;
  final List<Shelf> shelves;

  Map<String, dynamic> toJson() => {
    'params': params,
    'title': title,
    'shelves': shelves.map((s) => s.toJson()).toList(),
  };

  factory MoodPage.fromJson(Map<String, dynamic> json) => MoodPage(
    params: json['params'] as String? ?? '',
    title: json['title'] as String? ?? '',
    shelves: (json['shelves'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Shelf.fromJson(Map<String, dynamic>.from(e)))
        .toList(),
  );
}

/// An album or playlist page (port of `backend::Collection`).
class Collection {
  const Collection({
    required this.id,
    required this.isAlbum,
    required this.title,
    this.subtitle = '',
    this.saveId,
    this.mix,
    this.artists = const [],
    this.description,
    this.thumbs = const [],
    this.tracks = const [],
    this.setIds = const [],
    this.count,
    this.owned = false,
  });

  final String id;
  final bool isAlbum;

  /// Album's playlist ID for saving it to the account library.
  final String? saveId;

  /// The list's own mix (`RDAMPL…`), for its Radio button.
  final String? mix;
  final String title;
  final String subtitle;

  /// Album artists / playlist owner named in the subtitle.
  final List<Link> artists;
  final String? description;
  final List<Thumb> thumbs;
  final List<Track> tracks;

  /// Each track's playlist entry id (`setVideoId`); empty for albums.
  final List<String?> setIds;

  /// How many songs the header counts.
  final int? count;

  /// The account's own playlist (editable), not one saved from someone else.
  final bool owned;

  String get byline {
    final n = count;
    if (n == null) return subtitle;
    final items = n == 1 ? '1 song' : '$n songs';
    return subtitle.isEmpty ? items : '$subtitle • $items';
  }

  int get totalSeconds => tracks.fold(0, (sum, t) => sum + (t.duration ?? 0));

  Collection copyWith({
    List<Track>? tracks,
    List<String?>? setIds,
    int? count,
    String? continuation,
  }) => Collection(
    id: id,
    isAlbum: isAlbum,
    title: title,
    subtitle: subtitle,
    saveId: saveId,
    mix: mix,
    artists: artists,
    description: description,
    thumbs: thumbs,
    tracks: tracks ?? this.tracks,
    setIds: setIds ?? this.setIds,
    count: count ?? this.count,
    owned: owned,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'isAlbum': isAlbum,
    'title': title,
    'subtitle': subtitle,
    'saveId': saveId,
    'mix': mix,
    'artists': artists.map((a) => a.toJson()).toList(),
    'description': description,
    'thumbs': thumbs.map((t) => t.toJson()).toList(),
    'tracks': tracks.map((t) => t.toJson()).toList(),
    'setIds': setIds,
    'count': count,
    'owned': owned,
  };

  factory Collection.fromJson(Map<String, dynamic> json) => Collection(
    id: json['id'] as String? ?? '',
    isAlbum: json['isAlbum'] as bool? ?? false,
    title: json['title'] as String? ?? '',
    subtitle: json['subtitle'] as String? ?? '',
    saveId: json['saveId'] as String?,
    mix: json['mix'] as String?,
    artists: (json['artists'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Link.fromJson(Map<String, dynamic>.from(e)))
        .toList(),
    description: json['description'] as String?,
    thumbs: (json['thumbs'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Thumb.fromJson(Map<String, dynamic>.from(e)))
        .toList(),
    tracks: (json['tracks'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Track.fromJson(Map<String, dynamic>.from(e)))
        .toList(),
    setIds:
        (json['setIds'] as List?)?.map((e) => e as String?).toList() ??
        const [],
    count: (json['count'] as num?)?.toInt(),
    owned: json['owned'] as bool? ?? false,
  );
}

class CollectionPage {
  const CollectionPage({required this.collection, this.continuation});

  final Collection collection;
  final String? continuation;
}

class ArtistReleaseSource {
  const ArtistReleaseSource({
    required this.browseId,
    required this.params,
    this.continuation,
    required this.single,
  });

  final String browseId;
  final String params;
  final String? continuation;
  final bool single;
}

class ArtistReleaseShelf {
  const ArtistReleaseShelf({
    required this.title,
    required this.cards,
    this.source,
  });

  final String title;
  final List<BrowseCard> cards;
  final ArtistReleaseSource? source;
}

class ArtistPage {
  const ArtistPage({
    required this.id,
    required this.name,
    this.banner = const [],
    this.subscribers,
    this.monthlyAudience,
    this.subscribed = false,
    this.channelId,
    this.mix,
    this.description,
    this.top = const [],
    this.topPlaylist,
    this.releases = const [],
    this.videos = const [],
    this.similar = const [],
    this.playlists = const [],
    this.library = const [],
    this.libraryList,
  });

  final String id;
  final String name;
  final List<Thumb> banner;
  final int? subscribers;
  final int? monthlyAudience;
  final bool subscribed;
  final String? channelId;
  final String? mix;
  final String? description;
  final List<Track> top;
  final String? topPlaylist;
  final List<ArtistReleaseShelf> releases;
  final List<BrowseCard> videos;
  final List<BrowseCard> similar;
  final List<BrowseCard> playlists;
  final List<BrowseCard> library;
  final String? libraryList;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'banner': banner.map((t) => t.toJson()).toList(),
    'subscribers': subscribers,
    'monthlyAudience': monthlyAudience,
    'subscribed': subscribed,
    'channelId': channelId,
    'mix': mix,
    'description': description,
    'top': top.map((t) => t.toJson()).toList(),
    'topPlaylist': topPlaylist,
    'releases': [
      for (final r in releases)
        {'title': r.title, 'cards': r.cards.map((c) => c.toJson()).toList()},
    ],
    'videos': videos.map((c) => c.toJson()).toList(),
    'similar': similar.map((c) => c.toJson()).toList(),
    'playlists': playlists.map((c) => c.toJson()).toList(),
    'library': library.map((c) => c.toJson()).toList(),
    'libraryList': libraryList,
  };

  factory ArtistPage.fromJson(Map<String, dynamic> json) => ArtistPage(
    id: json['id'] as String? ?? '',
    name: json['name'] as String? ?? '',
    banner: (json['banner'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Thumb.fromJson(Map<String, dynamic>.from(e)))
        .toList(),
    subscribers: (json['subscribers'] as num?)?.toInt(),
    monthlyAudience: (json['monthlyAudience'] as num?)?.toInt(),
    subscribed: json['subscribed'] as bool? ?? false,
    channelId: json['channelId'] as String?,
    mix: json['mix'] as String?,
    description: json['description'] as String?,
    top: (json['top'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Track.fromJson(Map<String, dynamic>.from(e)))
        .toList(),
    topPlaylist: json['topPlaylist'] as String?,
    releases: [
      for (final r in (json['releases'] as List? ?? const []).whereType<Map>())
        ArtistReleaseShelf(
          title: r['title'] as String? ?? '',
          cards: (r['cards'] as List? ?? const [])
              .whereType<Map>()
              .map((e) => BrowseCard.fromJson(Map<String, dynamic>.from(e)))
              .toList(),
        ),
    ],
    videos: (json['videos'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => BrowseCard.fromJson(Map<String, dynamic>.from(e)))
        .toList(),
    similar: (json['similar'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => BrowseCard.fromJson(Map<String, dynamic>.from(e)))
        .toList(),
    playlists: (json['playlists'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => BrowseCard.fromJson(Map<String, dynamic>.from(e)))
        .toList(),
    library: (json['library'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => BrowseCard.fromJson(Map<String, dynamic>.from(e)))
        .toList(),
    libraryList: json['libraryList'] as String?,
  );
}

class Charts {
  const Charts({
    this.top = const [],
    this.playlists = const [],
    this.artistIds = const [],
  });

  final List<Track> top;
  final List<BrowseCard> playlists;
  final List<String> artistIds;

  bool get isEmpty => top.isEmpty && playlists.isEmpty && artistIds.isEmpty;
}

class ExploreData {
  const ExploreData({
    this.moods = const [],
    this.newAlbums = const [],
    this.charts = const Charts(),
  });

  final List<MoodGroup> moods;
  final List<BrowseCard> newAlbums;
  final Charts charts;

  bool get hasAnything =>
      moods.isNotEmpty || newAlbums.isNotEmpty || !charts.isEmpty;
}

/// Name and avatar from YouTube Music's account menu.
class AccountInfo {
  const AccountInfo({this.name, this.photo});

  final String? name;
  final String? photo;
}

class LibraryData {
  const LibraryData({
    this.playlists = const [],
    this.albums = const [],
    this.artists = const [],
    this.history = const [],
    this.playlistsFailed = false,
    this.albumsFailed = false,
    this.artistsFailed = false,
  });

  final List<BrowseCard> playlists;
  final List<BrowseCard> albums;
  final List<BrowseCard> artists;
  final List<Track> history;
  final bool playlistsFailed;
  final bool albumsFailed;
  final bool artistsFailed;
}

enum SearchFilter { songs, albums, artists, playlists, community, videos }

extension SearchFilterParams on SearchFilter {
  /// Search filters, as the chips on music.youtube.com's results set them
  /// (mirrors `ytm::Filter::params`).
  String get params => switch (this) {
    SearchFilter.songs => 'EgWKAQIIAWoQEAMQBBAJEAoQBRAREBAQFQ%3D%3D',
    SearchFilter.albums => 'EgWKAQIYAWoQEAMQBBAJEAoQBRAREBAQFQ%3D%3D',
    SearchFilter.artists => 'EgWKAQIgAWoQEAMQBBAJEAoQBRAREBAQFQ%3D%3D',
    SearchFilter.playlists => 'EgeKAQQoADgBahIQAxAEEAkQDhAKEAUQERAQEBU%3D',
    SearchFilter.community => 'EgeKAQQoAEABahIQAxAEEAkQDhAKEAUQERAQEBU%3D',
    SearchFilter.videos => 'EgWKAQIQAWoQEAMQBBAJEAoQBRAREBAQFQ%3D%3D',
  };

  String get label => switch (this) {
    SearchFilter.songs => 'Songs',
    SearchFilter.albums => 'Albums',
    SearchFilter.artists => 'Artists',
    SearchFilter.playlists => 'Playlists',
    SearchFilter.community => 'Community playlists',
    SearchFilter.videos => 'Videos',
  };
}

enum SpellingKind { showingFor, didYouMean }

class Spelling {
  const Spelling(this.kind, this.query);

  final SpellingKind kind;
  final String query;
}

class SearchLead {
  const SearchLead({
    this.top,
    this.spelling,
    this.artists = const [],
    this.albums = const [],
    this.playlists = const [],
  });

  final BrowseCard? top;
  final Spelling? spelling;
  final List<BrowseCard> artists;
  final List<BrowseCard> albums;
  final List<BrowseCard> playlists;
}

class SearchTracksPage {
  const SearchTracksPage({required this.tracks, this.continuation});

  final List<Track> tracks;
  final String? continuation;
}

class SearchCardsPage {
  const SearchCardsPage({required this.cards, this.title});

  final List<BrowseCard> cards;
  final String? title;
}

class LyricsLine {
  const LyricsLine({
    required this.time,
    required this.text,
    this.background = false,
  });

  final Duration time;
  final String text;
  final bool background;
}

/// A set of lyrics: time-synced lines, plain lines, or both.
class LyricsDoc {
  const LyricsDoc({
    required this.source,
    required this.synced,
    this.lines = const [],
    this.plain = const [],
  });

  /// Human-readable source name ("LRCLib", "Better Lyrics", "YouTube Music").
  final String source;
  final bool synced;
  final List<LyricsLine> lines;
  final List<String> plain;

  bool get isEmpty => lines.isEmpty && plain.isEmpty;
  bool get isUsable => synced ? lines.isNotEmpty : plain.isNotEmpty;
}

/// A playable audio stream resolved from the player endpoint.
class AudioStream {
  const AudioStream({
    required this.url,
    required this.itag,
    required this.bitrate,
    this.durationMs = 0,
    this.size = 0,
    this.opus = false,
    this.hls = false,
    this.headers = const {},
  });

  final String url;
  final int itag;
  final int bitrate;
  final int durationMs;
  final int size;
  final bool opus;

  /// True when [url] is an HLS media playlist rather than a progressive file.
  final bool hls;

  /// Request headers the CDN expects (notably the resolver's User-Agent).
  final Map<String, String> headers;
}

/// One page of a list's songs plus the token for the next page.
class TracksPage {
  const TracksPage({
    required this.tracks,
    this.setIds = const [],
    this.continuation,
  });

  final List<Track> tracks;
  final List<String?> setIds;
  final String? continuation;
}
