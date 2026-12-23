import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/models.dart';
import '../state/app_state.dart';
import 'account_page.dart';
import 'artist_page.dart';
import 'collection_page.dart';
import 'liked_songs_page.dart';
import 'now_playing.dart';
import 'settings_page.dart';
import 'widgets/audira_ui.dart';
import 'widgets/artwork.dart';

Future<void> openTarget(
  BuildContext context,
  Target target, {
  List<Track>? queue,
  int? index,
}) async {
  switch (target.kind) {
    case TargetKind.song:
      final track = target.track;
      if (track == null) return;
      final state = AppScope.read(context);
      await state.player.playTrack(track, queue: queue, index: index);
      if (context.mounted) openNowPlaying(context);
      return;
    case TargetKind.album:
      final id = target.id;
      if (id == null || id.isEmpty) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => CollectionPageView(id: id, isAlbum: true),
        ),
      );
      return;
    case TargetKind.playlist:
      final id = target.id;
      if (id == null || id.isEmpty) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => CollectionPageView(id: id, isAlbum: false),
        ),
      );
      return;
    case TargetKind.artist:
      final id = target.id;
      if (id == null || id.isEmpty) return;
      await Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => ArtistPageView(browseId: id)));
      return;
  }
}

Future<void> openArtistById(BuildContext context, String id) async {
  if (id.isEmpty) return;
  await Navigator.of(
    context,
  ).push(MaterialPageRoute(builder: (_) => ArtistPageView(browseId: id)));
}

Future<void> openAlbumById(BuildContext context, String id) async {
  if (id.isEmpty) return;
  await Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => CollectionPageView(id: id, isAlbum: true),
    ),
  );
}

Future<void> openPlaylistById(BuildContext context, String id) async {
  if (id.isEmpty) return;
  await Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => CollectionPageView(id: id, isAlbum: false),
    ),
  );
}

Future<void> openAccount(BuildContext context) async {
  await Navigator.of(
    context,
  ).push(MaterialPageRoute(builder: (_) => const AccountPage()));
}

Future<void> openSettings(BuildContext context) async {
  await Navigator.of(
    context,
  ).push(MaterialPageRoute(builder: (_) => const SettingsPage()));
}

Future<void> openLikedSongs(BuildContext context) async {
  await Navigator.of(
    context,
  ).push(MaterialPageRoute(builder: (_) => const LikedSongsPage()));
}

void openNowPlaying(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const NowPlayingSheet(),
  );
}

/// Small header at the top of action sheets: artwork, title, explicit badge
/// and artist line.
class _SheetTrackHeader extends StatelessWidget {
  const _SheetTrackHeader({required this.track});

  final Track track;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 2, 20, 10),
      child: Row(
        children: [
          Artwork(thumbs: track.thumbs, size: 48, borderRadius: 8),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        track.title.isEmpty ? 'Unknown title' : track.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: scheme.onSurface,
                          fontFamily: 'Inter',
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.1,
                        ),
                      ),
                    ),
                    if (track.explicit) ...[
                      const SizedBox(width: 5),
                      const ExplicitBadge(),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  track.artists.isEmpty ? 'Unknown artist' : track.artistLine,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontFamily: 'Inter',
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SheetAction extends StatelessWidget {
  const _SheetAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        highlightColor: dark
            ? const Color(0x12FFFFFF)
            : const Color(0x0D000000),
        splashColor: dark ? const Color(0x1AFFFFFF) : const Color(0x14000000),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 50),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Row(
              children: [
                Icon(icon, size: 21, color: scheme.onSurfaceVariant),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontFamily: 'Inter',
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

void showTrackActions(BuildContext context, Track track) {
  final state = AppScope.read(context);
  final liked = state.player.isLiked(track.id);
  final downloaded = state.downloads.isDownloaded(track.id);
  final downloading = state.downloads.isDownloading(track.id);
  showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetContext) {
      return SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SheetTrackHeader(track: track),
              _SheetAction(
                icon: Icons.play_arrow_rounded,
                label: 'Play now',
                onTap: () {
                  Navigator.pop(sheetContext);
                  state.player.playTrack(track);
                },
              ),
              _SheetAction(
                icon: Icons.queue_play_next_rounded,
                label: 'Play next',
                onTap: () async {
                  Navigator.pop(sheetContext);
                  await state.player.enqueue(track, playNext: true);
                  state.showMessage('Added to queue.');
                },
              ),
              _SheetAction(
                icon: Icons.playlist_add_rounded,
                label: 'Add to queue',
                onTap: () async {
                  Navigator.pop(sheetContext);
                  await state.player.enqueue(track);
                  state.showMessage('Added to queue.');
                },
              ),
              _SheetAction(
                icon: liked
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                label: liked ? 'Remove like' : 'Like',
                onTap: () async {
                  Navigator.pop(sheetContext);
                  await state.player.toggleLike(track);
                },
              ),
              _SheetAction(
                icon: downloaded
                    ? Icons.download_done_rounded
                    : Icons.download_rounded,
                label: downloaded
                    ? 'Remove download'
                    : downloading
                    ? 'Downloading ${((state.downloads.progress(track.id) ?? 0) * 100).round()}%'
                    : 'Download for offline',
                onTap: downloading
                    ? null
                    : () async {
                        Navigator.pop(sheetContext);
                        try {
                          if (downloaded) {
                            await state.downloads.remove(track.id);
                            state.showMessage('Download removed.');
                          } else {
                            await state.downloads.download(track);
                            state.showMessage(
                              'Downloaded for offline listening.',
                            );
                          }
                        } catch (error) {
                          state.showError(
                            error.toString().replaceFirst('Exception: ', ''),
                          );
                        }
                      },
              ),
              if (track.album?.id != null && track.album!.id!.isNotEmpty)
                _SheetAction(
                  icon: Icons.album_rounded,
                  label: 'Go to album',
                  onTap: () {
                    final id = track.album!.id!;
                    Navigator.pop(sheetContext);
                    openAlbumById(context, id);
                  },
                ),
              if (track.firstArtistId != null)
                _SheetAction(
                  icon: Icons.person_rounded,
                  label: 'Go to artist',
                  onTap: () {
                    final id = track.firstArtistId!;
                    Navigator.pop(sheetContext);
                    openArtistById(context, id);
                  },
                ),
              _SheetAction(
                icon: Icons.radio_rounded,
                label: 'Start radio',
                onTap: () {
                  Navigator.pop(sheetContext);
                  state.player.startRadioFromTrack(track);
                },
              ),
              _SheetAction(
                icon: Icons.link_rounded,
                label: 'Copy link',
                onTap: () async {
                  Navigator.pop(sheetContext);
                  await Clipboard.setData(
                    ClipboardData(
                      text: 'https://music.youtube.com/watch?v=${track.id}',
                    ),
                  );
                  state.showMessage('Link copied.');
                },
              ),
              _SheetAction(
                icon: Icons.open_in_new_rounded,
                label: 'Open in YouTube Music',
                onTap: () async {
                  Navigator.pop(sheetContext);
                  final uri = Uri.parse(
                    'https://music.youtube.com/watch?v=${track.id}',
                  );
                  final ok = await launchUrl(
                    uri,
                    mode: LaunchMode.externalApplication,
                  );
                  if (!ok) state.showError('Could not open YouTube Music.');
                },
              ),
              const SizedBox(height: 10),
            ],
          ),
        ),
      );
    },
  );
}

/// Playable songs in a shelf: its track rows, or the song cards a card shelf
/// is made of.
List<Track> shelfTracks(Shelf shelf) {
  if (shelf.layout == ShelfLayout.songs) return shelf.tracks;
  return shelf.cards
      .where((c) => c.target.kind == TargetKind.song && c.target.track != null)
      .map((c) => c.target.track!)
      .toList();
}

void showShelfActions(BuildContext context, Shelf shelf) {
  final state = AppScope.read(context);
  final tracks = shelfTracks(shelf);
  showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    showDragHandle: true,
    builder: (sheetContext) {
      final scheme = Theme.of(sheetContext).colorScheme;
      return SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 2, 20, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (shelf.strapline != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Text(
                        shelf.strapline!.toUpperCase(),
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontFamily: 'Inter',
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.7,
                        ),
                      ),
                    ),
                  Text(
                    shelf.title.isEmpty ? 'Playlist' : shelf.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontFamily: 'Inter',
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                    ),
                  ),
                ],
              ),
            ),
            if (tracks.isNotEmpty) ...[
              _SheetAction(
                icon: Icons.play_arrow_rounded,
                label: 'Play all',
                onTap: () {
                  Navigator.pop(sheetContext);
                  state.player.playTracks(tracks);
                },
              ),
              _SheetAction(
                icon: Icons.shuffle_rounded,
                label: 'Shuffle',
                onTap: () {
                  Navigator.pop(sheetContext);
                  state.player.playTracks(tracks, shuffleList: true);
                },
              ),
              _SheetAction(
                icon: Icons.playlist_add_rounded,
                label: 'Add to queue',
                onTap: () async {
                  Navigator.pop(sheetContext);
                  for (final t in tracks) {
                    await state.player.enqueue(t);
                  }
                  state.showMessage(
                    tracks.length == 1
                        ? 'Added 1 song to the queue.'
                        : 'Added ${tracks.length} songs to the queue.',
                  );
                },
              ),
            ] else
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 18),
                child: Text(
                  'There is nothing to play in this shelf yet.',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontFamily: 'Inter',
                    fontSize: 13.5,
                  ),
                ),
              ),
            const SizedBox(height: 10),
          ],
        ),
      );
    },
  );
}
