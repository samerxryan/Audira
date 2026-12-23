import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart' show LoopMode;
import 'package:url_launcher/url_launcher.dart';

import '../core/format.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../state/app_state.dart';
import 'widgets/audira_ui.dart';
import 'widgets/artwork.dart';

class NowPlayingSheet extends StatefulWidget {
  const NowPlayingSheet({super.key});

  @override
  State<NowPlayingSheet> createState() => _NowPlayingSheetState();
}

class _NowPlayingSheetState extends State<NowPlayingSheet> {
  bool showLyrics = false;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final player = state.player;
    final track = player.current;
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final accent = player.accentColor ?? scheme.primary;

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: _NowPlayingBackground(
        accent: accent,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            leading: IconButton(
              icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 28),
              onPressed: () => Navigator.of(context).maybePop(),
              tooltip: 'Close',
            ),
            title: const Text('Now playing'),
            centerTitle: true,
            actions: [
              IconButton(
                icon: Icon(
                  showLyrics ? Icons.music_note_rounded : Icons.lyrics_rounded,
                ),
                onPressed: () => setState(() => showLyrics = !showLyrics),
                tooltip: showLyrics ? 'Show artwork' : 'Show lyrics',
                color: showLyrics
                    ? accent
                    : (dark ? scheme.onSurface : scheme.onSurfaceVariant),
              ),
              IconButton(
                icon: const Icon(Icons.queue_music_rounded),
                onPressed: () => _openQueue(context),
                tooltip: 'Queue',
              ),
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert_rounded),
                tooltip: 'More options',
                onSelected: (value) async {
                  final t = player.current;
                  if (t == null) return;
                  final url = 'https://music.youtube.com/watch?v=${t.id}';
                  if (value == 'copy') {
                    await Clipboard.setData(ClipboardData(text: url));
                    state.showMessage('Link copied.');
                  } else if (value == 'open') {
                    final ok = await launchUrl(
                      Uri.parse(url),
                      mode: LaunchMode.externalApplication,
                    );
                    if (!ok) state.showError('Could not open YouTube Music.');
                  }
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'copy', child: Text('Copy link')),
                  PopupMenuItem(
                    value: 'open',
                    child: Text('Open in YouTube Music'),
                  ),
                ],
              ),
              const SizedBox(width: 4),
            ],
          ),
          body: track == null
              ? const Center(child: Text('Nothing is playing.'))
              : SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
                    child: Column(
                      children: [
                        Expanded(
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 250),
                            child: showLyrics
                                ? _LyricsView(key: const ValueKey('lyrics'))
                                : _ArtworkView(
                                    track: track,
                                    key: const ValueKey('art'),
                                  ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        _TrackMeta(track: track),
                        const SizedBox(height: 12),
                        const _SeekBar(),
                        const SizedBox(height: 4),
                        _Controls(accent: accent),
                        const SizedBox(height: 2),
                        const _ExtraControls(),
                      ],
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  void _openQueue(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => const _QueueSheet(),
    );
  }
}

/// Dark canvas with the current track's accent color glowing from the top.
class _NowPlayingBackground extends StatelessWidget {
  const _NowPlayingBackground({required this.accent, required this.child});

  final Color accent;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    final bg = dark ? AudiraColors.darkBg : scheme.surface;
    final top = Color.lerp(bg, accent, dark ? 0.28 : 0.07) ?? bg;
    return ColoredBox(
      color: bg,
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [top, bg],
                stops: const [0.0, 0.62],
              ),
            ),
          ),
          if (dark)
            Positioned(
              top: -190,
              right: -130,
              child: IgnorePointer(
                child: Container(
                  width: 460,
                  height: 460,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        accent.withValues(alpha: 0.40),
                        accent.withValues(alpha: 0.14),
                        accent.withValues(alpha: 0.0),
                      ],
                      stops: const [0.0, 0.45, 1.0],
                    ),
                  ),
                ),
              ),
            ),
          child,
        ],
      ),
    );
  }
}

class _ArtworkView extends StatelessWidget {
  const _ArtworkView({super.key, required this.track});
  final Track track;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context).width - 56;
    final art = size.clamp(220.0, 420.0);
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Center(
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: (dark ? Colors.black : scheme.primary).withValues(
                alpha: dark ? 0.55 : 0.18,
              ),
              blurRadius: 36,
              offset: const Offset(0, 16),
            ),
          ],
        ),
        child: Hero(
          tag: 'now-playing-art-${track.id}',
          child: Artwork(
            thumbs: track.thumbs,
            size: art,
            borderRadius: 22,
            icon: Icons.music_note_rounded,
          ),
        ),
      ),
    );
  }
}

class _TrackMeta extends StatelessWidget {
  const _TrackMeta({required this.track});
  final Track track;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final scheme = Theme.of(context).colorScheme;
    return AnimatedBuilder(
      animation: state.player,
      builder: (context, _) {
        final liked = state.player.isLiked(track.id);
        return Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          track.title.isEmpty ? 'Unknown title' : track.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: scheme.onSurface,
                            fontFamily: 'Inter',
                            fontSize: 23,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.5,
                            height: 1.2,
                          ),
                        ),
                      ),
                      if (track.explicit) ...[
                        const SizedBox(width: 7),
                        const ExplicitBadge(size: 15),
                      ],
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    track.artists.isEmpty ? 'Unknown artist' : track.artistLine,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontFamily: 'Inter',
                      fontSize: 15,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              icon: Icon(
                liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                size: 24,
              ),
              color: liked
                  ? (state.player.accentColor ?? scheme.primary)
                  : scheme.onSurfaceVariant,
              onPressed: () => state.player.toggleLike(track),
              tooltip: liked ? 'Remove like' : 'Like',
            ),
          ],
        );
      },
    );
  }
}

class _SeekBar extends StatelessWidget {
  const _SeekBar();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final player = state.player.player;
    final scheme = Theme.of(context).colorScheme;
    return StreamBuilder<Duration>(
      stream: player.positionStream,
      builder: (context, snapshot) {
        final position = snapshot.data ?? player.position;
        final duration =
            player.duration ??
            (state.player.current?.duration != null
                ? Duration(seconds: state.player.current!.duration!)
                : Duration.zero);
        final maxMs = duration.inMilliseconds <= 0
            ? 1.0
            : duration.inMilliseconds.toDouble();
        final value = position.inMilliseconds
            .clamp(0, maxMs.toInt())
            .toDouble();
        return Column(
          children: [
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                activeTrackColor: state.player.accentColor ?? scheme.primary,
              ),
              child: Slider(
                value: value,
                max: maxMs,
                onChanged: duration.inMilliseconds <= 0
                    ? null
                    : (v) => player.seek(Duration(milliseconds: v.round())),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    formatDuration(position),
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontFamily: 'Inter',
                      fontSize: 12,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  Text(
                    formatDuration(duration),
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontFamily: 'Inter',
                      fontSize: 12,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({required this.accent});

  final Color accent;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final controller = state.player;
    final scheme = Theme.of(context).colorScheme;
    final strong = scheme.onSurface.withValues(alpha: 0.92);
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final playing = controller.playing;
        final busy = controller.resolving;
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            IconButton(
              iconSize: 24,
              icon: Icon(
                Icons.shuffle_rounded,
                color: controller.shuffle ? accent : scheme.onSurfaceVariant,
              ),
              onPressed: controller.toggleShuffle,
              tooltip: 'Shuffle',
            ),
            IconButton(
              iconSize: 34,
              icon: Icon(Icons.skip_previous_rounded, color: strong),
              onPressed: controller.previous,
              tooltip: 'Previous',
            ),
            AudiraCirclePlayButton(
              playing: playing,
              busy: busy,
              size: 68,
              onPressed: controller.togglePlayPause,
              tooltip: playing ? 'Pause' : 'Play',
            ),
            IconButton(
              iconSize: 34,
              icon: Icon(Icons.skip_next_rounded, color: strong),
              onPressed: controller.next,
              tooltip: 'Next',
            ),
            IconButton(
              iconSize: 24,
              icon: Icon(
                controller.repeatMode == LoopMode.one
                    ? Icons.repeat_one_rounded
                    : Icons.repeat_rounded,
                color: controller.repeatMode == LoopMode.off
                    ? scheme.onSurfaceVariant
                    : accent,
              ),
              onPressed: controller.cycleRepeat,
              tooltip: 'Repeat',
            ),
          ],
        );
      },
    );
  }
}

class _ExtraControls extends StatelessWidget {
  const _ExtraControls();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final controller = state.player;
    final scheme = Theme.of(context).colorScheme;
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final speed = controller.speed;
        final sleep = controller.sleepRemaining;
        final sleepLabel = sleep == null
            ? 'Sleep timer'
            : 'Sleep ${_fmtSleep(sleep)}';
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            TextButton.icon(
              onPressed: () => _showSpeedSheet(context),
              icon: Icon(
                Icons.speed_rounded,
                size: 18,
                color: scheme.onSurfaceVariant,
              ),
              label: Text(
                speed == 1.0
                    ? 'Speed'
                    : '${speed.toStringAsFixed(speed % 1 == 0 ? 0 : 2)}x',
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  fontFamily: 'Inter',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: TextButton.styleFrom(
                minimumSize: const Size(44, 40),
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
            ),
            TextButton.icon(
              onPressed: () => _showSleepSheet(context),
              icon: Icon(
                sleep == null ? Icons.bedtime_outlined : Icons.bedtime_rounded,
                size: 18,
                color: sleep == null
                    ? scheme.onSurfaceVariant
                    : (controller.accentColor ?? scheme.primary),
              ),
              label: Text(
                sleepLabel,
                style: TextStyle(
                  color: sleep == null
                      ? scheme.onSurfaceVariant
                      : (controller.accentColor ?? scheme.primary),
                  fontFamily: 'Inter',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: TextButton.styleFrom(
                minimumSize: const Size(44, 40),
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
            ),
          ],
        );
      },
    );
  }

  static String _fmtSleep(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds % 60;
    if (m >= 60) {
      final h = d.inHours;
      final mm = m % 60;
      return '${h}h ${mm}m';
    }
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  void _showSpeedSheet(BuildContext context) {
    final state = AppScope.read(context);
    final controller = state.player;
    const options = [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0];
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) {
        return SafeArea(
          top: false,
          child: AnimatedBuilder(
            animation: controller,
            builder: (context, _) {
              final scheme = Theme.of(context).colorScheme;
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                    child: Text(
                      'Playback speed',
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontFamily: 'Inter',
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  for (final v in options)
                    ListTile(
                      dense: true,
                      leading: Icon(
                        (controller.speed - v).abs() < 0.01
                            ? Icons.radio_button_checked_rounded
                            : Icons.radio_button_off_rounded,
                        color: (controller.speed - v).abs() < 0.01
                            ? scheme.primary
                            : scheme.onSurfaceVariant,
                      ),
                      title: Text(
                        v == 1.0
                            ? 'Normal (1x)'
                            : '${v.toStringAsFixed(v % 1 == 0 ? 0 : 2)}x',
                      ),
                      onTap: () {
                        controller.setSpeed(v);
                        Navigator.pop(ctx);
                      },
                    ),
                  const SizedBox(height: 10),
                ],
              );
            },
          ),
        );
      },
    );
  }

  void _showSleepSheet(BuildContext context) {
    final state = AppScope.read(context);
    final controller = state.player;
    const options = <(String, Duration?)>[
      ('Off', null),
      ('5 minutes', Duration(minutes: 5)),
      ('10 minutes', Duration(minutes: 10)),
      ('15 minutes', Duration(minutes: 15)),
      ('30 minutes', Duration(minutes: 30)),
      ('45 minutes', Duration(minutes: 45)),
      ('1 hour', Duration(hours: 1)),
      ('End of track', Duration(days: 365)), // sentinel handled below
    ];
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) {
        return SafeArea(
          top: false,
          child: AnimatedBuilder(
            animation: controller,
            builder: (context, _) {
              final scheme = Theme.of(context).colorScheme;
              final active = controller.sleepEndsAt != null;
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                    child: Text(
                      'Sleep timer',
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontFamily: 'Inter',
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (active)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                      child: Text(
                        'Stops in ${_fmtSleep(controller.sleepRemaining ?? Duration.zero)}',
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontFamily: 'Inter',
                          fontSize: 13,
                        ),
                      ),
                    ),
                  for (final opt in options)
                    ListTile(
                      dense: true,
                      title: Text(opt.$1),
                      onTap: () {
                        if (opt.$2 == null) {
                          controller.cancelSleepTimer();
                        } else if (opt.$1 == 'End of track') {
                          final remaining =
                              (controller.player.duration ?? Duration.zero) -
                              controller.player.position;
                          controller.setSleepTimer(
                            remaining > Duration.zero
                                ? remaining
                                : const Duration(seconds: 1),
                          );
                        } else {
                          controller.setSleepTimer(opt.$2);
                        }
                        Navigator.pop(ctx);
                      },
                    ),
                  const SizedBox(height: 10),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

class _LyricsView extends StatelessWidget {
  const _LyricsView({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final player = state.player;
    final doc = player.lyrics;
    final scheme = Theme.of(context).colorScheme;
    if (player.lyricsLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (doc == null || !doc.isUsable) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.lyrics_outlined,
              size: 40,
              color: scheme.onSurfaceVariant,
            ),
            const SizedBox(height: 12),
            Text(
              'No lyrics available for this song.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),
            AudiraPillButton(
              label: 'Try again',
              icon: Icons.refresh_rounded,
              style: AudiraPillStyle.dark,
              dense: true,
              onPressed: player.retryLyrics,
            ),
          ],
        ),
      );
    }
    if (!doc.synced) {
      return ListView.builder(
        padding: const EdgeInsets.symmetric(vertical: 12),
        itemCount: doc.plain.length + 1,
        itemBuilder: (context, i) {
          if (i == doc.plain.length) {
            return Padding(
              padding: const EdgeInsets.only(top: 20),
              child: Text(
                'Source: ${doc.source}',
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            );
          }
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(
              doc.plain[i],
              style: TextStyle(
                color: scheme.onSurface,
                fontFamily: 'Inter',
                fontSize: 17,
                fontWeight: FontWeight.w600,
                height: 1.45,
              ),
            ),
          );
        },
      );
    }
    return _SyncedLyrics(lines: doc.lines, source: doc.source);
  }
}

class _SyncedLyrics extends StatefulWidget {
  const _SyncedLyrics({required this.lines, required this.source});
  final List<LyricsLine> lines;
  final String source;

  @override
  State<_SyncedLyrics> createState() => _SyncedLyricsState();
}

class _SyncedLyricsState extends State<_SyncedLyrics> {
  final ScrollController _scroll = ScrollController();
  final Map<int, GlobalKey> _keys = {};
  StreamSubscription<Duration>? _sub;
  int _active = -1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _bind());
  }

  void _bind() {
    final state = AppScope.read(context);
    _sub?.cancel();
    _sub = state.player.positionStream.listen((pos) {
      final idx = _indexFor(pos);
      if (idx == _active) return;
      _active = idx;
      if (mounted) setState(() {});
      _scrollTo(idx);
    });
  }

  int _indexFor(Duration pos) {
    var lo = 0;
    var hi = widget.lines.length - 1;
    var ans = -1;
    while (lo <= hi) {
      final mid = (lo + hi) ~/ 2;
      if (widget.lines[mid].time <= pos + const Duration(milliseconds: 250)) {
        ans = mid;
        lo = mid + 1;
      } else {
        hi = mid - 1;
      }
    }
    return ans;
  }

  void _scrollTo(int idx) {
    if (idx < 0) return;
    final key = _keys[idx];
    final ctx = key?.currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(
      ctx,
      alignment: 0.35,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void didUpdateWidget(covariant _SyncedLyrics oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.lines != widget.lines) {
      _keys.clear();
      _active = -1;
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final state = AppScope.read(context);
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.symmetric(vertical: 24),
      itemCount: widget.lines.length + 1,
      itemBuilder: (context, i) {
        if (i == widget.lines.length) {
          return Padding(
            padding: const EdgeInsets.only(top: 20),
            child: Text(
              'Source: ${widget.source}',
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontFamily: 'Inter',
                fontSize: 12,
              ),
            ),
          );
        }
        final line = widget.lines[i];
        final active = i == _active;
        _keys.putIfAbsent(i, () => GlobalKey());
        return Container(
          key: _keys[i],
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => state.player.seek(line.time),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 8),
              child: AnimatedDefaultTextStyle(
                duration: reducedMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 180),
                style: TextStyle(
                  color: active
                      ? scheme.onSurface
                      : scheme.onSurfaceVariant.withValues(alpha: 0.55),
                  fontFamily: 'Inter',
                  fontSize: 19,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                  letterSpacing: -0.2,
                  height: 1.35,
                ),
                child: Text(line.text),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _QueueSheet extends StatelessWidget {
  const _QueueSheet();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final player = state.player;
    final queue = player.queue;
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        return AnimatedBuilder(
          animation: player,
          builder: (context, _) {
            final accent = player.accentColor ?? scheme.primary;
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 12, 8),
                  child: Row(
                    children: [
                      Text(
                        'Queue',
                        style: TextStyle(
                          color: scheme.onSurface,
                          fontFamily: 'Inter',
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.4,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        queue.length == 1 ? '1 song' : '${queue.length} songs',
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontFamily: 'Inter',
                          fontSize: 12.5,
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ),
                ),
                Container(
                  height: 1,
                  color: dark
                      ? const Color(0x14FFFFFF)
                      : const Color(0x14000000),
                ),
                Expanded(
                  child: queue.isEmpty
                      ? Center(
                          child: Text(
                            'Your queue is empty.',
                            style: TextStyle(
                              color: scheme.onSurfaceVariant,
                              fontFamily: 'Inter',
                              fontSize: 13.5,
                            ),
                          ),
                        )
                      : ListView.builder(
                          controller: scrollController,
                          padding: const EdgeInsets.only(top: 6, bottom: 12),
                          itemCount: queue.length,
                          itemBuilder: (context, i) {
                            final t = queue[i];
                            final active = i == player.index;
                            return Material(
                              color: active
                                  ? accent.withValues(alpha: 0.15)
                                  : Colors.transparent,
                              child: InkWell(
                                onTap: () => player.playFromQueue(i),
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    minHeight: 56,
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 6,
                                    ),
                                    child: Row(
                                      children: [
                                        SizedBox(
                                          width: 28,
                                          child: active
                                              ? Icon(
                                                  Icons.graphic_eq_rounded,
                                                  size: 19,
                                                  color: accent,
                                                )
                                              : Text(
                                                  '${i + 1}',
                                                  textAlign: TextAlign.center,
                                                  style: TextStyle(
                                                    color:
                                                        scheme.onSurfaceVariant,
                                                    fontFamily: 'Inter',
                                                    fontSize: 12.5,
                                                    fontFeatures: const [
                                                      FontFeature.tabularFigures(),
                                                    ],
                                                  ),
                                                ),
                                        ),
                                        const SizedBox(width: 6),
                                        Artwork(
                                          thumbs: t.thumbs,
                                          size: 40,
                                          borderRadius: 7,
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Text(
                                                t.title.isEmpty
                                                    ? 'Unknown title'
                                                    : t.title,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: active
                                                      ? accent
                                                      : scheme.onSurface,
                                                  fontFamily: 'Inter',
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                t.artists.isEmpty
                                                    ? 'Unknown artist'
                                                    : t.artistLine,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color:
                                                      scheme.onSurfaceVariant,
                                                  fontFamily: 'Inter',
                                                  fontSize: 12.2,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        IconButton(
                                          icon: const Icon(
                                            Icons.close_rounded,
                                            size: 19,
                                          ),
                                          color: scheme.onSurfaceVariant,
                                          tooltip: 'Remove',
                                          onPressed: () =>
                                              player.removeFromQueue(i),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
