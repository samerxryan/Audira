import 'package:flutter/material.dart';

import '../core/models.dart';
import '../state/app_state.dart';
import 'navigation.dart';
import 'widgets/audira_ui.dart';
import 'widgets/mini_player.dart';
import 'widgets/states.dart';
import 'widgets/track_tile.dart';

/// The account's liked songs, shown both in the Library tab and on the
/// Liked Music page opened from the sidebar/drawer.
class LikedSongsList extends StatefulWidget {
  const LikedSongsList({super.key});

  @override
  State<LikedSongsList> createState() => _LikedSongsListState();
}

class _LikedSongsListState extends State<LikedSongsList> {
  CollectionPage? _page;
  bool _loading = true;
  Object? _error;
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
        _page = null;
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
      final page = await state.api.likedSongs();
      if (!mounted) return;
      setState(() {
        _page = page;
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
    if (_loading) return const LoadingState(message: 'Loading liked songs...');
    if (_error != null) {
      return ErrorState(
        message: _error.toString().replaceFirst('Exception: ', ''),
        onRetry: _load,
      );
    }
    final tracks = _page?.collection.tracks ?? const <Track>[];
    if (tracks.isEmpty) {
      return const EmptyState(
        icon: Icons.favorite_border_rounded,
        title: 'No liked songs yet',
        subtitle: 'Songs you like will show up here.',
      );
    }
    final state = AppScope.read(context);
    final scheme = Theme.of(context).colorScheme;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.only(bottom: 28),
        itemCount: tracks.length + 1,
        itemBuilder: (context, i) {
          if (i == 0) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 10),
                    child: Text(
                      tracks.length == 1 ? '1 song' : '${tracks.length} songs',
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontFamily: 'Inter',
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      AudiraPillButton(
                        label: 'Play',
                        icon: Icons.play_arrow_rounded,
                        style: AudiraPillStyle.light,
                        dense: true,
                        onPressed: () => state.player.playTracks(tracks),
                      ),
                      AudiraPillButton(
                        label: 'Shuffle',
                        icon: Icons.shuffle_rounded,
                        style: AudiraPillStyle.dark,
                        dense: true,
                        onPressed: () =>
                            state.player.playTracks(tracks, shuffleList: true),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }
          final t = tracks[i - 1];
          return TrackTile(
            track: t,
            leading: Text(
              '$i',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontFamily: 'Inter',
                fontSize: 12.5,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            onTap: () => state.player.playTracks(tracks, startIndex: i - 1),
            onMore: () => showTrackActions(context, t),
          );
        },
      ),
    );
  }
}

class LikedSongsPage extends StatelessWidget {
  const LikedSongsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AudiraBackground(
        child: SafeArea(
          child: Column(
            children: const [
              AudiraPageHeader(
                title: 'Liked Music',
                showBack: true,
                showClose: false,
              ),
              Expanded(child: LikedSongsList()),
            ],
          ),
        ),
      ),
      bottomNavigationBar: const AudiraMiniPlayerHost(),
    );
  }
}
