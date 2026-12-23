import 'package:flutter/material.dart';

import '../core/models.dart';
import '../core/theme.dart';
import '../state/app_state.dart';
import 'navigation.dart';
import 'widgets/audira_ui.dart';
import 'widgets/artwork.dart';
import 'widgets/media_card.dart';
import 'widgets/states.dart';
import 'widgets/track_tile.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final _controller = TextEditingController();
  String _query = '';
  String _filter = 'songs';
  bool _loading = false;
  Object? _error;
  SearchLead? _lead;
  List<Track> _tracks = const [];
  List<BrowseCard> _cards = const [];
  String? _moreToken;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final q = _controller.text.trim();
    if (q.isEmpty) return;
    setState(() {
      _query = q;
      _loading = true;
      _error = null;
      _lead = null;
      _tracks = const [];
      _cards = const [];
      _moreToken = null;
    });
    try {
      final api = AppScope.read(context).api;
      if (_filter == 'songs') {
        final results = await Future.wait([
          api.searchLead(q),
          api.searchSongs(q),
        ]);
        if (!mounted) return;
        setState(() {
          _lead = results[0] as SearchLead;
          _tracks = (results[1] as SearchTracksPage).tracks;
          _moreToken = (results[1] as SearchTracksPage).continuation;
          _loading = false;
        });
      } else if (_filter == 'videos') {
        final page = await api.searchVideos(q);
        if (!mounted) return;
        setState(() {
          _tracks = page.tracks;
          _moreToken = page.continuation;
          _loading = false;
        });
      } else {
        final filter = switch (_filter) {
          'albums' => SearchFilter.albums,
          'artists' => SearchFilter.artists,
          'playlists' => SearchFilter.playlists,
          _ => SearchFilter.albums,
        };
        final page = await api.searchCards(q, filter);
        if (!mounted) return;
        setState(() {
          _cards = page.cards;
          _loading = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    final token = _moreToken;
    if (token == null || _loading) return;
    setState(() => _loading = true);
    try {
      final page = await AppScope.read(context).api.searchMore(token);
      if (!mounted) return;
      setState(() {
        _tracks = [..._tracks, ...page.tracks];
        _moreToken = page.continuation;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AudiraBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 6, 12, 4),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back_rounded),
                      onPressed: () => Navigator.of(context).maybePop(),
                      tooltip: 'Back',
                    ),
                    const SizedBox(width: 2),
                    Expanded(
                      child: Container(
                        height: 44,
                        decoration: BoxDecoration(
                          color: dark
                              ? const Color(0x14FFFFFF)
                              : const Color(0x0F000000),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          children: [
                            const SizedBox(width: 12),
                            Icon(
                              Icons.search_rounded,
                              size: 20,
                              color: scheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: _controller,
                                autofocus: true,
                                textInputAction: TextInputAction.search,
                                style: TextStyle(
                                  color: scheme.onSurface,
                                  fontFamily: 'Inter',
                                  fontSize: 14.5,
                                ),
                                decoration: InputDecoration(
                                  hintText: 'Search songs, albums, artists',
                                  filled: false,
                                  isDense: true,
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  contentPadding: EdgeInsets.zero,
                                  hintStyle: TextStyle(
                                    color: scheme.onSurfaceVariant.withValues(
                                      alpha: 0.92,
                                    ),
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                                onSubmitted: (_) => _search(),
                                onChanged: (_) => setState(() {}),
                              ),
                            ),
                            if (_controller.text.isNotEmpty)
                              IconButton(
                                icon: const Icon(Icons.close_rounded, size: 19),
                                color: scheme.onSurfaceVariant,
                                padding: EdgeInsets.zero,
                                onPressed: () {
                                  _controller.clear();
                                  setState(() {});
                                },
                                tooltip: 'Clear search',
                              )
                            else
                              const SizedBox(width: 12),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: 50,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 3, 16, 3),
                  children: [
                    for (final entry in const [
                      ('songs', 'Songs'),
                      ('videos', 'Videos'),
                      ('albums', 'Albums'),
                      ('artists', 'Artists'),
                      ('playlists', 'Playlists'),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: AudiraChip(
                          label: entry.$2,
                          selected: _filter == entry.$1,
                          onTap: () {
                            setState(() => _filter = entry.$1);
                            if (_query.isNotEmpty) _search();
                          },
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(child: _buildBody(context)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_loading && _tracks.isEmpty && _cards.isEmpty && _lead == null) {
      return const LoadingState(message: 'Searching...');
    }
    if (_error != null && _tracks.isEmpty && _cards.isEmpty) {
      return ErrorState(
        message: _error.toString().replaceFirst('Exception: ', ''),
        onRetry: _search,
      );
    }
    if (_query.isEmpty) {
      return const EmptyState(
        icon: Icons.search_rounded,
        title: 'Search for music',
        subtitle: 'Find songs, albums, artists, playlists, and videos.',
      );
    }
    if (_tracks.isEmpty && _cards.isEmpty && _lead?.top == null) {
      return const EmptyState(
        icon: Icons.search_off_rounded,
        title: 'No results found',
        subtitle: 'Try a different search.',
      );
    }

    final state = AppScope.read(context);
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        if (_lead?.top != null && _filter == 'songs') ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Text(
              'Top result',
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          _TopResultCard(card: _lead!.top!),
        ],
        if (_tracks.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
            child: Column(
              children: [
                for (final e in _tracks.asMap().entries)
                  TrackTile(
                    track: e.value,
                    onTap: () =>
                        state.player.playTracks(_tracks, startIndex: e.key),
                    onMore: () => showTrackActions(context, e.value),
                  ),
              ],
            ),
          ),
        if (_cards.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: LayoutBuilder(
              builder: (context, constraints) {
                const gap = 12.0;
                final cols = constraints.maxWidth >= 700
                    ? 4
                    : (constraints.maxWidth >= 480 ? 3 : 2);
                final itemWidth =
                    (constraints.maxWidth - gap * (cols - 1)) / cols;
                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: EdgeInsets.zero,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: cols,
                    mainAxisSpacing: 16,
                    crossAxisSpacing: gap,
                    mainAxisExtent: itemWidth + 68,
                  ),
                  itemCount: _cards.length,
                  itemBuilder: (context, i) {
                    final c = _cards[i];
                    return MediaCard(
                      title: c.title,
                      subtitle: c.subtitle,
                      thumbs: c.thumbs,
                      round: c.round,
                      width: itemWidth,
                      onTap: () => openTarget(context, c.target),
                    );
                  },
                );
              },
            ),
          ),
        if (_moreToken != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
            child: Center(
              child: AudiraPillButton(
                label: 'Load more',
                style: AudiraPillStyle.dark,
                busy: _loading,
                onPressed: _loading ? null : _loadMore,
              ),
            ),
          ),
        const SizedBox(height: 28),
      ],
    );
  }
}

class _TopResultCard extends StatelessWidget {
  const _TopResultCard({required this.card});

  final BrowseCard card;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      child: Material(
        color: dark ? AudiraColors.darkCard : AudiraColors.lightCard,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => openTarget(context, card.target),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: dark ? const Color(0x0DFFFFFF) : const Color(0x0F000000),
              ),
            ),
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Artwork(
                  thumbs: card.thumbs,
                  size: 76,
                  borderRadius: card.round ? 76 : 11,
                  round: card.round,
                  icon: card.round ? Icons.person_rounded : Icons.album_rounded,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        card.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 5),
                      Text(
                        card.subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Icons.chevron_right_rounded,
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
