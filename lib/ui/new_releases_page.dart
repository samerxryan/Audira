import 'package:flutter/material.dart';

import '../core/models.dart';
import '../state/app_state.dart';
import 'widgets/audira_ui.dart';
import 'widgets/media_card.dart';
import 'widgets/mini_player.dart';
import 'widgets/states.dart';
import 'navigation.dart';

class NewReleasesPage extends StatefulWidget {
  const NewReleasesPage({super.key});

  @override
  State<NewReleasesPage> createState() => _NewReleasesPageState();
}

class _NewReleasesPageState extends State<NewReleasesPage> {
  List<BrowseCard>? _releases;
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
      final releases = await AppScope.read(context).api.newReleases();
      if (!mounted) return;
      setState(() {
        _releases = releases;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final releases = _releases;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AudiraBackground(
        child: SafeArea(
          child: Column(
            children: [
              const AudiraPageHeader(
                title: 'New releases',
                showBack: true,
                showClose: false,
              ),
              Expanded(
                child: _loading && releases == null
                    ? const LoadingState(message: 'Loading new releases...')
                    : _error != null && releases == null
                    ? ErrorState(
                        message: _error.toString().replaceFirst(
                          'Exception: ',
                          '',
                        ),
                        onRetry: _load,
                      )
                    : releases == null || releases.isEmpty
                    ? const EmptyState(
                        icon: Icons.album_outlined,
                        title: 'No new releases available',
                        subtitle: 'Pull down to refresh.',
                      )
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            const padding = 16.0;
                            const spacing = 12.0;
                            final columns = constraints.maxWidth >= 700
                                ? 4
                                : constraints.maxWidth >= 480
                                ? 3
                                : 2;
                            final width =
                                (constraints.maxWidth -
                                    padding * 2 -
                                    spacing * (columns - 1)) /
                                columns;
                            return GridView.builder(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.fromLTRB(
                                padding,
                                12,
                                padding,
                                28,
                              ),
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: columns,
                                    crossAxisSpacing: spacing,
                                    mainAxisSpacing: 16,
                                    mainAxisExtent: width + 68,
                                  ),
                              itemCount: releases.length,
                              itemBuilder: (context, index) {
                                final release = releases[index];
                                return MediaCard(
                                  title: release.title,
                                  subtitle: release.subtitle,
                                  thumbs: release.thumbs,
                                  round: release.round,
                                  width: width,
                                  onTap: () =>
                                      openTarget(context, release.target),
                                );
                              },
                            );
                          },
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: const AudiraMiniPlayerHost(),
    );
  }
}
