import 'package:flutter/material.dart';

import '../core/models.dart';
import '../state/app_state.dart';
import 'mood_page.dart';
import 'new_releases_page.dart';
import 'navigation.dart';
import 'widgets/audira_ui.dart';
import 'widgets/media_card.dart';
import 'widgets/states.dart';
import 'widgets/track_tile.dart';

class ExplorePage extends StatefulWidget {
  const ExplorePage({super.key});

  @override
  State<ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends State<ExplorePage> {
  ExploreData? _data;
  Object? _error;
  bool _loading = true;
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
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await AppScope.read(context).api.explore();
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
    final scheme = Theme.of(context).colorScheme;
    final data = _data;
    return RefreshIndicator(
      onRefresh: _load,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          if (_loading)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: LoadingState(message: 'Loading explore...'),
            )
          else if (_error != null)
            SliverFillRemaining(
              hasScrollBody: false,
              child: ErrorState(
                message: _error.toString().replaceFirst('Exception: ', ''),
                onRetry: _load,
              ),
            )
          else if (data != null) ...[
            const SliverToBoxAdapter(child: SizedBox(height: 10)),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 16, 2),
                child: Text(
                  'Explore',
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontFamily: 'Inter',
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
            ),
            if (data.moods.isNotEmpty) ...[
              const SliverToBoxAdapter(child: _SectionTitle('Moods & genres')),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final group in data.moods)
                        for (final mood in group.moods.take(24))
                          AudiraChip(
                            label: mood.title,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => MoodPageView(
                                  params: mood.params,
                                  title: mood.title,
                                ),
                              ),
                            ),
                          ),
                    ],
                  ),
                ),
              ),
            ],
            if (data.newAlbums.isNotEmpty) ...[
              SliverToBoxAdapter(
                child: _SectionTitle(
                  'New releases',
                  actionLabel: 'See all',
                  onAction: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const NewReleasesPage()),
                  ),
                ),
              ),
              SliverToBoxAdapter(child: _CardRow(cards: data.newAlbums)),
            ],
            if (data.charts.top.isNotEmpty) ...[
              const SliverToBoxAdapter(child: _SectionTitle('Top songs')),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                sliver: SliverList.builder(
                  itemCount: data.charts.top.length > 30
                      ? 30
                      : data.charts.top.length,
                  itemBuilder: (context, i) {
                    final t = data.charts.top[i];
                    return TrackTile(
                      track: t,
                      leading: Text(
                        '${i + 1}',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontFamily: 'Inter',
                          fontSize: 12.5,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      onTap: () => AppScope.read(
                        context,
                      ).player.playTracks(data.charts.top, startIndex: i),
                      onMore: () => showTrackActions(context, t),
                    );
                  },
                ),
              ),
            ],
            if (data.charts.playlists.isNotEmpty) ...[
              const SliverToBoxAdapter(child: _SectionTitle('Chart playlists')),
              SliverToBoxAdapter(child: _CardRow(cards: data.charts.playlists)),
            ],
            if (data.moods.isEmpty &&
                data.newAlbums.isEmpty &&
                data.charts.top.isEmpty &&
                data.charts.playlists.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyState(
                  icon: Icons.explore_outlined,
                  title: 'Nothing to explore yet',
                  subtitle: 'Pull down to refresh.',
                ),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 28)),
          ],
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text, {this.actionLabel, this.onAction});

  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: scheme.onSurface,
                fontFamily: 'Inter',
                fontSize: 21.5,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.5,
              ),
            ),
          ),
          if (actionLabel != null && onAction != null)
            TextButton(onPressed: onAction, child: Text(actionLabel!)),
        ],
      ),
    );
  }
}

class _CardRow extends StatelessWidget {
  const _CardRow({required this.cards});

  final List<BrowseCard> cards;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = constraints.maxWidth < 360 ? 134.0 : 148.0;
        return SizedBox(
          height: 244,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            itemCount: cards.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, i) {
              final c = cards[i];
              return MediaCard(
                title: c.title,
                subtitle: c.subtitle,
                thumbs: c.thumbs,
                round: c.round,
                width: cardWidth,
                onTap: () => openTarget(context, c.target),
              );
            },
          ),
        );
      },
    );
  }
}
