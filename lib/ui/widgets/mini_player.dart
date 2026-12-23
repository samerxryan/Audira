import 'package:flutter/material.dart';

import '../../core/models.dart';
import '../../core/theme.dart';
import '../../state/app_state.dart';
import '../navigation.dart';
import 'audira_ui.dart';
import 'artwork.dart';

/// The desktop-style player bar: a thin progress line, artwork, title and
/// artist, like, white-circle play/pause and next. Tapping it opens Now
/// Playing. Used both by the main shell and by pushed pages that don't show
/// the shell (playlists, albums, artists, liked songs).
class AudiraMiniPlayerBar extends StatelessWidget {
  const AudiraMiniPlayerBar({super.key, required this.track});

  final Track track;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final player = state.player;
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final accent = scheme.primary;
    final liked = player.isLiked(track.id);
    return Material(
      color: dark ? const Color(0xFF0E0C11) : AudiraColors.lightSurface,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _MiniProgress(track: track),
            InkWell(
              onTap: () => openNowPlaying(context),
              child: SizedBox(
                height: 62,
                child: Row(
                  children: [
                    const SizedBox(width: 10),
                    Artwork(thumbs: track.thumbs, size: 44, borderRadius: 8),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  track.title.isEmpty
                                      ? 'Unknown title'
                                      : track.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: scheme.onSurface,
                                    fontFamily: 'Inter',
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.1,
                                    height: 1.2,
                                  ),
                                ),
                              ),
                              if (track.explicit) ...[
                                const SizedBox(width: 5),
                                const ExplicitBadge(size: 12.5),
                              ],
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            track.artists.isEmpty
                                ? 'Unknown artist'
                                : track.artistLine,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: scheme.onSurfaceVariant,
                              fontFamily: 'Inter',
                              fontSize: 12.2,
                              height: 1.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(
                        liked
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        size: 21,
                      ),
                      color: liked ? accent : scheme.onSurfaceVariant,
                      onPressed: () => player.toggleLike(track),
                      tooltip: liked ? 'Remove like' : 'Like',
                    ),
                    AudiraCirclePlayButton(
                      playing: player.playing,
                      busy: player.resolving,
                      size: 40,
                      onPressed: player.togglePlayPause,
                      tooltip: player.playing ? 'Pause' : 'Play',
                    ),
                    IconButton(
                      icon: const Icon(Icons.skip_next_rounded, size: 28),
                      color: scheme.onSurface.withValues(alpha: 0.92),
                      onPressed: player.next,
                      tooltip: 'Next',
                    ),
                    const SizedBox(width: 2),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniProgress extends StatelessWidget {
  const _MiniProgress({required this.track});

  final Track track;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final player = state.player;
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return StreamBuilder<Duration>(
      stream: player.positionStream,
      builder: (context, snapshot) {
        final position = snapshot.data ?? player.player.position;
        final duration =
            player.player.duration ??
            (track.duration != null
                ? Duration(seconds: track.duration!)
                : Duration.zero);
        final value = duration.inMilliseconds <= 0
            ? 0.0
            : (position.inMilliseconds / duration.inMilliseconds)
                  .clamp(0.0, 1.0)
                  .toDouble();
        return SizedBox(
          height: 2,
          child: LinearProgressIndicator(
            value: value,
            minHeight: 2,
            backgroundColor: dark
                ? const Color(0x14FFFFFF)
                : const Color(0x14000000),
            color: scheme.primary,
            semanticsLabel: 'Playback progress',
          ),
        );
      },
    );
  }
}

/// Bottom bar holder for pushed pages: shows [AudiraMiniPlayerBar] whenever a
/// track is loaded, and nothing otherwise.
class AudiraMiniPlayerHost extends StatelessWidget {
  const AudiraMiniPlayerHost({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return AnimatedBuilder(
      animation: state.player,
      builder: (context, _) {
        final track = state.player.current;
        if (track == null) return const SizedBox.shrink();
        return AudiraMiniPlayerBar(track: track);
      },
    );
  }
}
