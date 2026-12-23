import 'package:flutter/material.dart';

import '../state/app_state.dart';
import 'widgets/audira_ui.dart';
import 'widgets/mini_player.dart';
import 'navigation.dart';
import 'widgets/states.dart';
import 'widgets/track_tile.dart';

class DownloadsPage extends StatelessWidget {
  const DownloadsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final tracks = state.downloads.tracks;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AudiraBackground(
        child: SafeArea(
          child: Column(
            children: [
              const AudiraPageHeader(
                title: 'Downloads',
                showBack: true,
                showClose: false,
              ),
              Expanded(
                child: tracks.isEmpty
                    ? const EmptyState(
                        icon: Icons.download_for_offline_outlined,
                        title: 'No downloads yet',
                        subtitle:
                            'Use a song’s menu to download it for offline listening.',
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(8, 8, 8, 24),
                        itemCount: tracks.length,
                        itemBuilder: (context, index) {
                          final track = tracks[index];
                          return TrackTile(
                            track: track,
                            onTap: () => state.player.playTracks(
                              tracks,
                              startIndex: index,
                            ),
                            onMore: () => showTrackActions(context, track),
                          );
                        },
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
