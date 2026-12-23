import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';

/// Publishes the active player to the OS and forwards media commands to the
/// same queue controller used by the app's player UI.
class PlaybackService extends BaseAudioHandler {
  AudioPlayer? _player;
  StreamSubscription<PlaybackEvent>? _events;
  StreamSubscription<bool>? _playing;
  Future<void> Function()? _play;
  Future<void> Function()? _pause;
  Future<void> Function()? _next;
  Future<void> Function()? _previous;
  Future<void> Function()? _stop;
  bool _canPrevious = false;
  bool _canNext = false;

  void bind({
    required AudioPlayer player,
    required Future<void> Function() play,
    required Future<void> Function() pause,
    required Future<void> Function() next,
    required Future<void> Function() previous,
    required Future<void> Function() stop,
  }) {
    _player = player;
    _play = play;
    _pause = pause;
    _next = next;
    _previous = previous;
    _stop = stop;
    _events = player.playbackEventStream.listen((_) => _publish());
    _playing = player.playingStream.listen((_) => _publish());
    _publish();
  }

  void setItem(MediaItem? item, {bool previous = false, bool next = false}) {
    _canPrevious = previous;
    _canNext = next;
    mediaItem.add(item);
    _publish();
  }

  void _publish() {
    final player = _player;
    if (player == null) return;
    final controls = <MediaControl>[
      if (mediaItem.value != null) ...[
        if (_canPrevious) MediaControl.skipToPrevious,
        if (player.playing) MediaControl.pause else MediaControl.play,
        if (_canNext) MediaControl.skipToNext,
      ],
    ];
    playbackState.add(
      PlaybackState(
        controls: controls,
        androidCompactActionIndices: List<int>.generate(
          controls.length,
          (i) => i,
        ),
        systemActions: const {MediaAction.seek},
        processingState: switch (player.processingState) {
          ProcessingState.idle => AudioProcessingState.idle,
          ProcessingState.loading => AudioProcessingState.loading,
          ProcessingState.buffering => AudioProcessingState.buffering,
          ProcessingState.ready => AudioProcessingState.ready,
          ProcessingState.completed => AudioProcessingState.completed,
        },
        playing: player.playing,
        updatePosition: player.position,
        bufferedPosition: player.bufferedPosition,
        speed: player.speed,
      ),
    );
  }

  @override
  Future<void> play() async => _play?.call();

  @override
  Future<void> pause() async => _pause?.call();

  @override
  Future<void> skipToNext() async => _next?.call();

  @override
  Future<void> skipToPrevious() async => _previous?.call();

  @override
  Future<void> seek(Duration position) async => _player?.seek(position);

  @override
  Future<void> stop() async => _stop?.call();

  Future<void> unbind() async {
    await _events?.cancel();
    await _playing?.cancel();
    setItem(null);
    _player = null;
    _play = _pause = _next = _previous = _stop = null;
  }
}
