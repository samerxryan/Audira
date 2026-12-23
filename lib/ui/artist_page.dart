import 'package:flutter/material.dart';

import '../core/models.dart';
import '../state/app_state.dart';
import 'navigation.dart';
import 'widgets/audira_ui.dart';
import 'widgets/artwork.dart';
import 'widgets/media_card.dart';
import 'widgets/mini_player.dart';
import 'widgets/states.dart';
import 'widgets/track_tile.dart';

class ArtistPageView extends StatefulWidget {
  const ArtistPageView({super.key, required this.browseId});
  final String browseId;

  @override
  State<ArtistPageView> createState() => _ArtistPageViewState();
}

class _ArtistPageViewState extends State<ArtistPageView> {
  ArtistPage? _page;
  Object? _error;
  bool _loading = true;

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
      final page = await AppScope.read(context).api.artist(widget.browseId);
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
              'Could not load artist.',
          onRetry: _load,
        ),
      );
    }
    final p = _page!;
    final state = AppScope.of(context);
    final scheme = Theme.of(context).colorScheme;
    final bg = Theme.of(context).scaffoldBackgroundColor;
    final topInset = MediaQuery.paddingOf(context).top;
    return _shell(
      Stack(
        children: [
          CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 220 + topInset,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (p.banner.isNotEmpty)
                        Artwork(
                          thumbs: p.banner,
                          size: 220 + topInset,
                          borderRadius: 0,
                          icon: Icons.person_rounded,
                        )
                      else
                        ColoredBox(color: scheme.surfaceContainerHigh),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withValues(alpha: 0.35),
                              Colors.transparent,
                              bg.withValues(alpha: 0.2),
                              bg,
                            ],
                            stops: const [0.0, 0.32, 0.82, 1.0],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.name.trim().isEmpty ? 'Artist' : p.name.trim(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: scheme.onSurface,
                          fontFamily: 'Inter',
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.5,
                          height: 1.15,
                        ),
                      ),
                      if (p.monthlyAudience != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          '${_fmtAudience(p.monthlyAudience!)} monthly audience',
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontFamily: 'Inter',
                            fontSize: 12.8,
                          ),
                        ),
                      ],
                      if (p.top.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            AudiraPillButton(
                              label: 'Play',
                              icon: Icons.play_arrow_rounded,
                              style: AudiraPillStyle.light,
                              onPressed: () => state.player.playTracks(p.top),
                            ),
                            const SizedBox(width: 10),
                            AudiraPillButton(
                              label: 'Shuffle',
                              icon: Icons.shuffle_rounded,
                              style: AudiraPillStyle.dark,
                              onPressed: () => state.player.playTracks(
                                p.top,
                                shuffleList: true,
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (p.description != null &&
                          p.description!.trim().isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Text(
                          p.description!.trim(),
                          maxLines: 5,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontFamily: 'Inter',
                            fontSize: 13,
                            height: 1.42,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (p.top.isNotEmpty) ...[
                const SliverToBoxAdapter(child: _SectionTitle('Top songs')),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  sliver: SliverList.builder(
                    itemCount: p.top.length > 5 ? 5 : p.top.length,
                    itemBuilder: (context, i) {
                      final t = p.top[i];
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
                        onTap: () =>
                            state.player.playTracks(p.top, startIndex: i),
                        onMore: () => showTrackActions(context, t),
                      );
                    },
                  ),
                ),
              ],
              for (final shelf in p.releases) ...[
                SliverToBoxAdapter(child: _SectionTitle(shelf.title)),
                SliverToBoxAdapter(child: AudiraCardRow(cards: shelf.cards)),
              ],
              if (p.videos.isNotEmpty) ...[
                const SliverToBoxAdapter(child: _SectionTitle('Videos')),
                SliverToBoxAdapter(child: AudiraCardRow(cards: p.videos)),
              ],
              if (p.playlists.isNotEmpty) ...[
                const SliverToBoxAdapter(child: _SectionTitle('Playlists')),
                SliverToBoxAdapter(child: AudiraCardRow(cards: p.playlists)),
              ],
              if (p.similar.isNotEmpty) ...[
                const SliverToBoxAdapter(
                  child: _SectionTitle('Fans might also like'),
                ),
                SliverToBoxAdapter(child: AudiraCardRow(cards: p.similar)),
              ],
              const SliverToBoxAdapter(child: SizedBox(height: 32)),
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

  String _fmtAudience(int n) {
    if (n >= 1000000) {
      return '${(n / 1000000).toStringAsFixed(n >= 10000000 ? 0 : 1)}M';
    }
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
    return '$n';
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 10),
      child: Text(
        text,
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSurface,
          fontFamily: 'Inter',
          fontSize: 21.5,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.5,
        ),
      ),
    );
  }
}
