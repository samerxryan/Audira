import 'package:flutter/material.dart';

import '../core/models.dart';
import '../state/app_state.dart';
import 'liked_songs_page.dart';
import 'navigation.dart';
import 'widgets/audira_ui.dart';
import 'widgets/media_card.dart';
import 'widgets/states.dart';
import 'widgets/track_tile.dart';

class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key});

  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  LibraryData? _data;
  Object? _error;
  bool _loading = false;
  int _seenVersion = -1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = AppScope.of(context);
    if (_seenVersion != state.dataVersion) {
      _seenVersion = state.dataVersion;
      _load();
    }
  }

  Future<void> _load() async {
    final state = AppScope.read(context);
    if (!state.api.signedIn) {
      setState(() {
        _data = null;
        _loading = false;
        _error = null;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await state.api.library();
      if (!mounted) return;
      setState(() {
        _data = data;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final signedIn = state.api.signedIn;
    final scheme = Theme.of(context).colorScheme;
    return DefaultTabController(
      length: 5,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 16, 6),
            child: Text(
              'Library',
              style: TextStyle(
                color: scheme.onSurface,
                fontFamily: 'Inter',
                fontSize: 24,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.5,
              ),
            ),
          ),
          if (signedIn)
            const TabBar(
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              padding: EdgeInsets.symmetric(horizontal: 8),
              tabs: [
                Tab(text: 'Playlists'),
                Tab(text: 'Albums'),
                Tab(text: 'Artists'),
                Tab(text: 'Liked songs'),
                Tab(text: 'History'),
              ],
            ),
          Expanded(
            child: !signedIn
                ? EmptyState(
                    icon: Icons.library_music_outlined,
                    title: 'Sign in to see your library',
                    subtitle:
                        'Sign in with Google or paste cookies to load your playlists, albums, artists, and history.',
                    action: AudiraPillButton(
                      label: 'Sign in with Google',
                      icon: Icons.account_circle_outlined,
                      style: AudiraPillStyle.light,
                      onPressed: () => openAccount(context),
                    ),
                  )
                : _buildSignedIn(context),
          ),
        ],
      ),
    );
  }

  Widget _buildSignedIn(BuildContext context) {
    final data = _data;
    if (data == null && _loading) {
      return const LoadingState(message: 'Loading your library...');
    }
    if (data == null && _error != null) {
      return ErrorState(
        message: _error.toString().replaceFirst('Exception: ', ''),
        onRetry: _load,
      );
    }
    if (data == null) {
      return const LoadingState(message: 'Loading your library...');
    }
    final tabs = TabBarView(
      children: [
        _CardsTab(
          cards: data.playlists,
          failed: data.playlistsFailed,
          failedTitle: "Couldn't load your playlists",
          empty: 'No playlists yet',
          emptySubtitle:
              'Playlists you save or create on YouTube Music show up here.',
          onRefresh: _load,
        ),
        _CardsTab(
          cards: data.albums,
          failed: data.albumsFailed,
          failedTitle: "Couldn't load your albums",
          empty: 'No albums yet',
          emptySubtitle: 'Albums you save on YouTube Music show up here.',
          onRefresh: _load,
        ),
        _CardsTab(
          cards: data.artists,
          failed: data.artistsFailed,
          failedTitle: "Couldn't load your artists",
          empty: 'No artists yet',
          emptySubtitle:
              'Artists you subscribe to on YouTube Music show up here.',
          onRefresh: _load,
        ),
        const LikedSongsList(),
        _HistoryTab(tracks: data.history, onRefresh: _load),
      ],
    );
    if (!_loading) return tabs;
    return Column(
      children: [
        const LinearProgressIndicator(minHeight: 2),
        Expanded(child: tabs),
      ],
    );
  }
}

class _CardsTab extends StatelessWidget {
  const _CardsTab({
    required this.cards,
    required this.failed,
    required this.failedTitle,
    required this.empty,
    required this.emptySubtitle,
    required this.onRefresh,
  });

  final List<BrowseCard> cards;
  final bool failed;
  final String failedTitle;
  final String empty;
  final String emptySubtitle;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    if (cards.isEmpty) {
      return RefreshIndicator(
        onRefresh: onRefresh,
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: SizedBox(
              height: constraints.maxHeight,
              child: failed
                  ? EmptyState(
                      icon: Icons.cloud_off_rounded,
                      title: failedTitle,
                      subtitle: 'Check your connection, then try again.',
                      action: AudiraPillButton(
                        label: 'Try again',
                        icon: Icons.refresh_rounded,
                        onPressed: onRefresh,
                      ),
                    )
                  : EmptyState(
                      icon: Icons.library_music_outlined,
                      title: empty,
                      subtitle: emptySubtitle,
                    ),
            ),
          ),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: LayoutBuilder(
        builder: (context, constraints) {
          const pad = 16.0;
          const gap = 12.0;
          final cols = constraints.maxWidth >= 700
              ? 4
              : (constraints.maxWidth >= 480 ? 3 : 2);
          final itemWidth =
              (constraints.maxWidth - pad * 2 - gap * (cols - 1)) / cols;
          final extent = itemWidth + 68;
          return GridView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(pad, 14, pad, 24),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: cols,
              mainAxisSpacing: 16,
              crossAxisSpacing: gap,
              mainAxisExtent: extent,
            ),
            itemCount: cards.length,
            itemBuilder: (context, i) {
              final c = cards[i];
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
    );
  }
}

class _HistoryTab extends StatelessWidget {
  const _HistoryTab({required this.tracks, required this.onRefresh});

  final List<Track> tracks;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    if (tracks.isEmpty) {
      return RefreshIndicator(
        onRefresh: onRefresh,
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: SizedBox(
              height: constraints.maxHeight,
              child: const EmptyState(
                icon: Icons.history_rounded,
                title: 'No recently played songs',
                subtitle: 'Songs you play on YouTube Music show up here.',
              ),
            ),
          ),
        ),
      );
    }
    final state = AppScope.read(context);
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(8, 10, 8, 24),
        itemCount: tracks.length,
        itemBuilder: (context, i) {
          final t = tracks[i];
          return TrackTile(
            track: t,
            onTap: () => state.player.playTracks(tracks, startIndex: i),
            onMore: () => showTrackActions(context, t),
          );
        },
      ),
    );
  }
}
