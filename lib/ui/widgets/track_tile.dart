import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/models.dart';
import '../../state/app_state.dart';
import 'audira_ui.dart';
import 'artwork.dart';

class TrackTile extends StatelessWidget {
  const TrackTile({
    super.key,
    required this.track,
    required this.onTap,
    this.onMore,
    this.leading,
    this.trailing,
    this.showArtwork = true,
    this.subtitle,
    this.selected = false,
  });

  final Track track;
  final VoidCallback onTap;
  final VoidCallback? onMore;
  final Widget? leading;
  final Widget? trailing;
  final bool showArtwork;
  final String? subtitle;

  /// Forces the highlighted state; otherwise the row highlights itself while
  /// [track] is the one in the player.
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return AnimatedBuilder(
      animation: state.player,
      builder: (context, _) {
        final isCurrent = selected || state.player.current?.id == track.id;
        return _buildRow(context, isCurrent, state.player.playing);
      },
    );
  }

  Widget _buildRow(BuildContext context, bool isCurrent, bool playing) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final sub = subtitle ?? _defaultSubtitle(track);
    final accent = scheme.primary;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
      child: Material(
        color: isCurrent ? accent.withValues(alpha: 0.15) : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onLongPress: onMore,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 60),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
              child: Row(
                children: [
                  if (leading != null) ...[
                    SizedBox(width: 26, child: leading),
                    const SizedBox(width: 8),
                  ],
                  if (showArtwork) ...[
                    Artwork(thumbs: track.thumbs, size: 48, borderRadius: 8),
                    const SizedBox(width: 12),
                  ],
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
                                  color: isCurrent ? accent : scheme.onSurface,
                                  fontFamily: 'Inter',
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.1,
                                  height: 1.25,
                                ),
                              ),
                            ),
                            if (track.explicit) ...[
                              const SizedBox(width: 5),
                              const ExplicitBadge(),
                            ],
                          ],
                        ),
                        if (sub.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              if (isCurrent) ...[
                                Icon(
                                  playing
                                      ? Icons.play_arrow_rounded
                                      : Icons.pause_rounded,
                                  size: 13,
                                  color: accent,
                                ),
                                const SizedBox(width: 3),
                              ],
                              Expanded(
                                child: Text(
                                  sub,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: isCurrent
                                        ? scheme.onSurfaceVariant
                                        : scheme.onSurfaceVariant.withValues(
                                            alpha: 0.92,
                                          ),
                                    fontFamily: 'Inter',
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w400,
                                    height: 1.25,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (trailing != null) ...[
                    const SizedBox(width: 8),
                    trailing!,
                  ] else ...[
                    if (track.duration != null)
                      Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: Text(
                          formatSeconds(track.duration),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    if (onMore != null)
                      IconButton(
                        icon: const Icon(Icons.more_vert_rounded, size: 20),
                        onPressed: onMore,
                        tooltip: 'More options for ${track.title}',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 44,
                          minHeight: 44,
                        ),
                        color: scheme.onSurfaceVariant,
                      ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _defaultSubtitle(Track track) {
    final parts = <String>[];
    final albumName = track.album?.name;
    if (track.artists.isNotEmpty) parts.add(track.artistLine);
    final plays = formatPlays(track.plays);
    if (plays.isNotEmpty) {
      parts.add(plays);
    } else if (albumName != null && albumName.isNotEmpty) {
      parts.add(albumName);
    }
    if (parts.isEmpty) return 'Unknown artist';
    return parts.join(' • ');
  }
}
