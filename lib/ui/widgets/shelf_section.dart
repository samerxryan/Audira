import 'package:flutter/material.dart';

import '../../core/models.dart';
import '../../state/app_state.dart';
import '../navigation.dart';
import 'audira_ui.dart';
import 'media_card.dart';
import 'track_tile.dart';

/// A home-style shelf: bold title with an optional strapline, a dark "Play
/// all" pill, scroll arrows for card rows, a kebab menu, and either a row of
/// cards or desktop-style track rows.
class AudiraShelfSection extends StatefulWidget {
  const AudiraShelfSection({
    super.key,
    required this.shelf,
    this.topPadding = 24,
  });

  final Shelf shelf;
  final double topPadding;

  @override
  State<AudiraShelfSection> createState() => _AudiraShelfSectionState();
}

class _AudiraShelfSectionState extends State<AudiraShelfSection> {
  final _scroll = ScrollController();
  bool _canBack = false;
  bool _canForward = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_updateArrows);
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateArrows());
  }

  @override
  void didUpdateWidget(covariant AudiraShelfSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.shelf != widget.shelf) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _updateArrows());
    }
  }

  void _updateArrows() {
    if (!mounted) return;
    final has = _scroll.hasClients;
    final back = has && _scroll.offset > 4;
    final forward =
        has &&
        _scroll.position.maxScrollExtent > 4 &&
        _scroll.offset < _scroll.position.maxScrollExtent - 4;
    if (back != _canBack || forward != _canForward) {
      setState(() {
        _canBack = back;
        _canForward = forward;
      });
    }
  }

  void _nudge(double direction) {
    if (!_scroll.hasClients) return;
    final max = _scroll.position.maxScrollExtent;
    final target = (_scroll.offset + direction * 300)
        .clamp(0.0, max)
        .toDouble();
    _scroll.animateTo(
      target,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shelf = widget.shelf;
    final state = AppScope.read(context);
    final scheme = Theme.of(context).colorScheme;
    final tracks = shelfTracks(shelf);
    final isSongs = shelf.layout == ShelfLayout.songs;
    final strapline = shelf.strapline?.trim();
    final title = shelf.title.trim().isEmpty
        ? (isSongs ? 'Songs' : 'Playlist')
        : shelf.title.trim();
    return Padding(
      padding: EdgeInsets.only(top: widget.topPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 4, 6),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (strapline != null && strapline.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 3),
                          child: Text(
                            strapline.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: scheme.onSurfaceVariant,
                              fontFamily: 'Inter',
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ),
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: scheme.onSurface,
                          fontFamily: 'Inter',
                          fontSize: 21.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.5,
                          height: 1.16,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                if (tracks.isNotEmpty) ...[
                  AudiraPillButton(
                    label: 'Play all',
                    style: AudiraPillStyle.dark,
                    dense: true,
                    onPressed: () => state.player.playTracks(tracks),
                    tooltip: 'Play all of $title',
                  ),
                  const SizedBox(width: 2),
                ],
                if (!isSongs) ...[
                  _ShelfArrow(
                    icon: Icons.chevron_left_rounded,
                    enabled: _canBack,
                    onTap: () => _nudge(-1),
                    tooltip: 'Scroll left',
                  ),
                  _ShelfArrow(
                    icon: Icons.chevron_right_rounded,
                    enabled: _canForward,
                    onTap: () => _nudge(1),
                    tooltip: 'Scroll right',
                  ),
                ],
                IconButton(
                  icon: const Icon(Icons.more_vert_rounded, size: 21),
                  color: scheme.onSurfaceVariant,
                  onPressed: () => showShelfActions(context, shelf),
                  tooltip: 'More options for $title',
                  padding: EdgeInsets.zero,
                ),
              ],
            ),
          ),
          if (isSongs)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Column(
                children: [
                  for (final entry in shelf.tracks.asMap().entries)
                    TrackTile(
                      track: entry.value,
                      onTap: () => state.player.playTracks(
                        shelf.tracks,
                        startIndex: entry.key,
                      ),
                      onMore: () => showTrackActions(context, entry.value),
                    ),
                ],
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final cardWidth = constraints.maxWidth < 360 ? 134.0 : 148.0;
                return SizedBox(
                  height: 244,
                  child: ListView.separated(
                    controller: _scroll,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    scrollDirection: Axis.horizontal,
                    itemCount: shelf.cards.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (context, i) {
                      final c = shelf.cards[i];
                      return MediaCard(
                        title: c.title,
                        subtitle: c.subtitle,
                        thumbs: c.thumbs,
                        round: c.round,
                        width: cardWidth,
                        onTap: () {
                          if (c.target.kind == TargetKind.song &&
                              c.target.track != null) {
                            state.player.playTrack(c.target.track!);
                          } else {
                            openTarget(context, c.target);
                          }
                        },
                      );
                    },
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _ShelfArrow extends StatelessWidget {
  const _ShelfArrow({
    required this.icon,
    required this.enabled,
    required this.onTap,
    required this.tooltip,
  });

  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return IconButton(
      icon: Icon(icon, size: 24),
      onPressed: enabled ? onTap : null,
      tooltip: tooltip,
      color: scheme.onSurfaceVariant,
      disabledColor: scheme.onSurfaceVariant.withValues(alpha: 0.28),
      padding: EdgeInsets.zero,
    );
  }
}
