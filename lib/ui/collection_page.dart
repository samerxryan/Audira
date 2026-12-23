import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/models.dart';
import '../state/app_state.dart';
import 'navigation.dart';
import 'widgets/audira_ui.dart';
import 'widgets/artwork.dart';
import 'widgets/mini_player.dart';
import 'widgets/states.dart';
import 'widgets/track_tile.dart';

class CollectionPageView extends StatefulWidget {
  const CollectionPageView({
    super.key,
    required this.id,
    required this.isAlbum,
  });
  final String id;
  final bool isAlbum;

  @override
  State<CollectionPageView> createState() => _CollectionPageViewState();
}

class _CollectionPageViewState extends State<CollectionPageView> {
  CollectionPage? _page;
  Object? _error;
  bool _loading = true;
  bool _loadingMore = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = AppScope.read(context).api;
      final page = widget.isAlbum
          ? await api.album(widget.id)
          : await api.playlist(widget.id);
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

  Future<void> _loadMore() async {
    final page = _page;
    if (page == null || page.continuation == null || _loadingMore) return;
    setState(() => _loadingMore = true);
    try {
      final more = await AppScope.read(
        context,
      ).api.playlistMore(page.continuation!);
      if (!mounted) return;
      setState(() {
        _page = CollectionPage(
          collection: page.collection.copyWith(
            tracks: [...page.collection.tracks, ...more.tracks],
            setIds: [...page.collection.setIds, ...more.setIds],
          ),
          continuation: more.continuation,
        );
        _loadingMore = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingMore = false);
    }
  }

  Widget _shell(Widget body) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AudiraBackground(child: body),
      bottomNavigationBar: const AudiraMiniPlayerHost(),
    );
  }

  Widget _simpleState(Widget child) {
    return _shell(
      SafeArea(
        child: Column(
          children: [
            const AudiraPageHeader(title: '', showBack: true, showClose: false),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return _simpleState(const LoadingState());
    }
    if (_error != null || _page == null) {
      return _simpleState(
        ErrorState(
          message:
              _error?.toString().replaceFirst('Exception: ', '') ??
              'Could not load this page.',
          onRetry: _load,
        ),
      );
    }
    final page = _page!;
    final c = page.collection;
    final state = AppScope.of(context);
    final scheme = Theme.of(context).colorScheme;
    final meta = _meta(c);
    return _shell(
      Stack(
        children: [
          CustomScrollView(
            slivers: [
              SliverToBoxAdapter(child: _Header(collection: c)),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 10, 8),
                  child: Row(
                    children: [
                      AudiraPillButton(
                        label: 'Play',
                        icon: Icons.play_arrow_rounded,
                        style: AudiraPillStyle.light,
                        onPressed: c.tracks.isEmpty
                            ? null
                            : () => state.player.playTracks(c.tracks),
                      ),
                      const SizedBox(width: 10),
                      AudiraPillButton(
                        label: 'Shuffle',
                        icon: Icons.shuffle_rounded,
                        style: AudiraPillStyle.dark,
                        onPressed: c.tracks.isEmpty
                            ? null
                            : () => state.player.playTracks(
                                c.tracks,
                                shuffleList: true,
                              ),
                      ),
                      const Spacer(),
                      IconButton(
                        icon: const Icon(Icons.radio_rounded, size: 23),
                        tooltip: 'Start radio',
                        color: scheme.onSurfaceVariant,
                        onPressed: c.tracks.isEmpty
                            ? null
                            : () => state.player.startRadioFromTrack(
                                c.tracks.first,
                              ),
                      ),
                    ],
                  ),
                ),
              ),
              if (c.description != null && c.description!.trim().isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
                    child: Text(
                      c.description!.trim(),
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontFamily: 'Inter',
                        fontSize: 13,
                        height: 1.42,
                      ),
                    ),
                  ),
                ),
              if (c.tracks.isEmpty)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 36),
                    child: EmptyState(
                      icon: Icons.music_off_outlined,
                      title: 'No songs here yet',
                      subtitle: 'Songs added to this list will show up here.',
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  sliver: SliverList.builder(
                    itemCount: c.tracks.length,
                    itemBuilder: (context, i) {
                      final t = c.tracks[i];
                      return TrackTile(
                        track: t,
                        leading: Text(
                          '${t.trackNr ?? (i + 1)}',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontFamily: 'Inter',
                            fontSize: 12.5,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        onTap: () =>
                            state.player.playTracks(c.tracks, startIndex: i),
                        onMore: () => showTrackActions(context, t),
                      );
                    },
                  ),
                ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
                  child: Column(
                    children: [
                      if (page.continuation != null) ...[
                        AudiraPillButton(
                          label: 'Load more',
                          style: AudiraPillStyle.dark,
                          busy: _loadingMore,
                          onPressed: _loadingMore ? null : _loadMore,
                        ),
                        const SizedBox(height: 14),
                      ],
                      if (meta.isNotEmpty)
                        Text(
                          meta,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontFamily: 'Inter',
                            fontSize: 12.5,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const Positioned(
            left: 10,
            top: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: EdgeInsets.only(top: 4),
                child: AudiraCircleBackButton(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _meta(Collection c) {
    final parts = <String>[];
    final count = c.count ?? c.tracks.length;
    if (count > 0) parts.add(count == 1 ? '1 song' : '$count songs');
    final total = c.totalSeconds;
    if (total > 0) parts.add(formatTotalDuration(total));
    return parts.join(' • ');
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.collection});
  final Collection collection;

  @override
  Widget build(BuildContext context) {
    final c = collection;
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final accent = scheme.primary;
    return Stack(
      children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  accent.withValues(alpha: dark ? 0.26 : 0.09),
                  accent.withValues(alpha: 0.0),
                ],
              ),
            ),
          ),
        ),
        SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 62, 20, 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: dark ? 0.5 : 0.16,
                        ),
                        blurRadius: 24,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Artwork(
                    thumbs: c.thumbs,
                    size: 132,
                    borderRadius: 14,
                    icon: c.isAlbum
                        ? Icons.album_rounded
                        : Icons.queue_music_rounded,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        c.isAlbum ? 'ALBUM' : 'PLAYLIST',
                        style: TextStyle(
                          color: accent,
                          fontFamily: 'Inter',
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.9,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        c.title.trim().isEmpty ? 'Untitled' : c.title.trim(),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: scheme.onSurface,
                          fontFamily: 'Inter',
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.5,
                          height: 1.16,
                        ),
                      ),
                      if (c.subtitle.trim().isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          c.subtitle.trim(),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontFamily: 'Inter',
                            fontSize: 12.8,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
