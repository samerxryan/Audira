import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:audio_service/audio_service.dart' show MediaItem;
import 'package:palette_generator/palette_generator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/lyrics_api.dart';
import '../core/models.dart';
import '../core/player_api.dart';
import '../core/ytm_api.dart';
import 'downloads_controller.dart';
import 'playback_service.dart';

class PlayerController extends ChangeNotifier {
  PlayerController({
    required YtmApi api,
    required PlayerApi playerApi,
    required LyricsApi lyricsApi,
    required DownloadsController downloads,
    required SharedPreferences prefs,
    required PlaybackService playbackService,
  }) : _api = api,
       _playerApi = playerApi,
       _lyricsApi = lyricsApi,
       _downloads = downloads,
       _prefs = prefs,
       _playbackService = playbackService {
    _playbackService.bind(
      player: player,
      play: resume,
      pause: pause,
      next: () => next(),
      previous: previous,
      stop: clearQueue,
    );
    _bindPlayer();
  }

  final YtmApi _api;
  final PlayerApi _playerApi;
  final LyricsApi _lyricsApi;
  final DownloadsController _downloads;
  final SharedPreferences _prefs;
  final PlaybackService _playbackService;
  // Headers (User-Agent) must reach ExoPlayer directly: the stream URLs are
  // bound to the player client that resolved them. The local proxy is not
  // needed on Android.
  final AudioPlayer player = AudioPlayer(useProxyForRequestHeaders: false);

  static const _kQueue = 'player_queue';
  static const _kIndex = 'player_index';
  static const _kPosition = 'player_position_ms';
  static const _kRepeat = 'player_repeat';
  static const _kShuffle = 'player_shuffle';
  static const _kLiked = 'liked_video_ids';
  static const _kSpeed = 'player_speed';

  final List<Track> _queue = [];
  int _index = -1;
  bool shuffle = false;
  LoopMode repeatMode = LoopMode.off;
  bool resolving = false;
  String? error;
  LyricsDoc? lyrics;
  bool lyricsLoading = false;
  Color? accentColor;
  final Set<String> likedIds = <String>{};
  final Random _rng = Random();
  Timer? _positionTimer;
  ProcessingState? _lastProcessingState;

  int _playRequest = 0;
  String? _loadedTrackId;
  bool _loadingMoreRadio = false;
  String? _lyricsForVideoId;
  void Function(String message)? onError;

  double speed = 1.0;
  Timer? _sleepTimer;
  Timer? _sleepTick;
  DateTime? sleepEndsAt;

  List<Track> get queue => List.unmodifiable(_queue);
  int get index => _index;
  Track? get current =>
      (_index >= 0 && _index < _queue.length) ? _queue[_index] : null;
  bool get hasCurrent => current != null;
  bool get playing => player.playing;
  Stream<Duration> get positionStream => player.positionStream;
  Stream<Duration?> get durationStream => player.durationStream;
  Stream<PlayerState> get playerStateStream => player.playerStateStream;

  bool isLiked(String videoId) => likedIds.contains(videoId);

  void _bindPlayer() {
    final likedRaw = _prefs.getStringList(_kLiked) ?? const [];
    likedIds.addAll(likedRaw);
    player.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed &&
          _lastProcessingState != ProcessingState.completed) {
        _handleCompleted();
      }
      _lastProcessingState = state.processingState;
      notifyListeners();
    });
    // periodic save
    _positionTimer = Timer.periodic(
      const Duration(seconds: 10),
      (_) => _persistPosition(),
    );
  }

  Future<void> restore() async {
    try {
      final raw = _prefs.getString(_kQueue);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! List) return;
      final tracks = <Track>[];
      for (final item in decoded) {
        if (item is Map) {
          tracks.add(Track.fromJson(Map<String, dynamic>.from(item)));
        }
      }
      if (tracks.isEmpty) return;
      _queue
        ..clear()
        ..addAll(tracks);
      _index = (_prefs.getInt(_kIndex) ?? 0).clamp(0, _queue.length - 1);
      final rep = _prefs.getString(_kRepeat);
      repeatMode = switch (rep) {
        'all' => LoopMode.all,
        'one' => LoopMode.one,
        _ => LoopMode.off,
      };
      shuffle = _prefs.getBool(_kShuffle) ?? false;
      speed = (_prefs.getDouble(_kSpeed) ?? 1.0).clamp(0.5, 2.0);
      // Do not resolve/play automatically; user can press play.
      _lyricsForVideoId = null;
      lyrics = null;
      accentColor = null;
      notifyListeners();
      unawaited(_refreshAccentForCurrent());
    } catch (_) {}
  }

  Future<void> playTrack(Track track, {List<Track>? queue, int? index}) async {
    if (queue != null) {
      _queue
        ..clear()
        ..addAll(queue);
      _index = index ?? _queue.indexWhere((t) => t.id == track.id);
      if (_index < 0) {
        _queue.insert(0, track);
        _index = 0;
      }
    } else {
      final existing = _queue.indexWhere((t) => t.id == track.id);
      if (existing >= 0) {
        _index = existing;
      } else {
        // Play single track and seed queue with it.
        _queue
          ..clear()
          ..add(track);
        _index = 0;
      }
    }
    await _playCurrent();
  }

  Future<void> playTracks(
    List<Track> tracks, {
    int startIndex = 0,
    bool shuffleList = false,
  }) async {
    if (tracks.isEmpty) return;
    _queue
      ..clear()
      ..addAll(tracks);
    _index = startIndex.clamp(0, _queue.length - 1);
    if (shuffleList) {
      final currentTrack = _queue[_index];
      _queue.shuffle(_rng);
      final newIndex = _queue.indexWhere((t) => t.id == currentTrack.id);
      if (newIndex > 0) {
        final t = _queue.removeAt(newIndex);
        _queue.insert(0, t);
        _index = 0;
      } else {
        _index = 0;
      }
      shuffle = true;
    }
    await _playCurrent();
  }

  Future<void> enqueue(Track track, {bool playNext = false}) async {
    final existing = _queue.indexWhere((t) => t.id == track.id);
    if (existing >= 0) {
      if (playNext && _index >= 0 && existing != _index + 1) {
        final t = _queue.removeAt(existing);
        final insertAt = (_index + 1).clamp(0, _queue.length);
        _queue.insert(insertAt > existing ? insertAt - 1 : insertAt, t);
      }
    } else {
      if (playNext && _index >= 0) {
        _queue.insert((_index + 1).clamp(0, _queue.length), track);
      } else {
        _queue.add(track);
      }
    }
    notifyListeners();
    _updateSystemItem();
    await _persistQueue();
  }

  Future<void> playFromQueue(int index) async {
    if (index < 0 || index >= _queue.length) return;
    _index = index;
    await _playCurrent();
  }

  Future<void> removeFromQueue(int index) async {
    if (index < 0 || index >= _queue.length) return;
    if (index == _index) {
      _queue.removeAt(index);
      if (_queue.isEmpty) {
        _index = -1;
        await player.stop();
      } else {
        _index = _index.clamp(0, _queue.length - 1);
        await _playCurrent();
      }
    } else {
      _queue.removeAt(index);
      if (index < _index) _index--;
    }
    notifyListeners();
    _updateSystemItem();
    await _persistQueue();
  }

  Future<void> clearQueue() async {
    ++_playRequest;
    resolving = false;
    _queue.clear();
    _index = -1;
    lyrics = null;
    _lyricsForVideoId = null;
    error = null;
    await player.stop();
    _loadedTrackId = null;
    _playbackService.setItem(null);
    notifyListeners();
    await _persistQueue();
  }

  Future<void> _playCurrent({Duration? initialPosition}) async {
    final track = current;
    if (track == null) return;
    final req = ++_playRequest;
    _loadedTrackId = null;
    resolving = true;
    notifyListeners();
    await _requestNotificationPermission();
    if (req != _playRequest) return;
    if (player.playing) await player.pause();
    if (req != _playRequest) return;
    error = null;
    notifyListeners();
    _persistQueue();
    _refreshAccentForCurrent();
    _loadLyricsForCurrent(track);
    try {
      final currentSource = await _audioSourceFor(track);
      if (req != _playRequest) return;
      await player.setAudioSource(
        currentSource,
        initialPosition: initialPosition,
      );
      if (req != _playRequest) return;
      _loadedTrackId = track.id;
      await player.setLoopMode(
        repeatMode == LoopMode.one ? LoopMode.one : LoopMode.off,
      );
      await player.setSpeed(speed);
      if (req != _playRequest) return;
      resolving = false;
      _updateSystemItem();
      unawaited(_startPlayer());
      _expandRadioIfNeeded();
      notifyListeners();
    } catch (e) {
      if (req != _playRequest) return;
      resolving = false;
      error = e.toString().replaceFirst('Exception: ', '');
      debugPrint('Audira player: could not play ${track.id}: $e');
      notifyListeners();
      onError?.call('Could not play this track. Skipping to the next one.');
      // Auto-skip to next if possible.
      if (_queue.length > 1) {
        await Future<void>.delayed(const Duration(milliseconds: 400));
        if (req == _playRequest) {
          await next(auto: true);
        }
      }
    }
  }

  Future<void> _requestNotificationPermission() async {
    if (!Platform.isAndroid) return;
    final status = await Permission.notification.status;
    if (status.isGranted ||
        _prefs.getBool('notification_permission_asked') == true) {
      return;
    }
    await _prefs.setBool('notification_permission_asked', true);
    final result = await Permission.notification.request();
    if (!result.isGranted) {
      onError?.call('Allow Audira notifications to show playback controls.');
    }
  }

  void _updateSystemItem() {
    final track = current;
    if (track != null && _loadedTrackId != track.id) return;
    _playbackService.setItem(
      track == null
          ? null
          : _mediaItemFor(track, fallbackDuration: player.duration),
      previous: track != null,
      next:
          track != null &&
          (_index < _queue.length - 1 ||
              (_queue.length > 1 && (shuffle || repeatMode == LoopMode.all))),
    );
  }

  Future<void> _startPlayer() async {
    try {
      await player.play();
    } catch (e) {
      debugPrint('Audira player: playback failed: $e');
      onError?.call('Could not start playback.');
    }
  }

  Future<AudioSource> _audioSourceFor(Track track) async {
    final downloadedPath = _downloads.pathFor(track.id);
    if (downloadedPath != null && await File(downloadedPath).exists()) {
      return AudioSource.uri(
        Uri.file(downloadedPath),
        tag: _mediaItemFor(track),
      );
    }
    final stream = await _playerApi.resolveAudio(
      track.id,
      highQuality: _prefs.getBool('high_quality') ?? true,
    );
    debugPrint(
      'Audira player: resolved ${track.id} itag=${stream.itag} hls=${stream.hls}',
    );
    return AudioSource.uri(
      Uri.parse(stream.url),
      headers: stream.headers.isEmpty ? null : stream.headers,
      tag: _mediaItemFor(
        track,
        fallbackDuration: stream.durationMs > 0
            ? Duration(milliseconds: stream.durationMs)
            : null,
      ),
    );
  }

  MediaItem _mediaItemFor(Track track, {Duration? fallbackDuration}) {
    final artwork = artworkUrl(track.thumbs, 512);
    return MediaItem(
      id: track.id,
      title: track.title,
      artist: track.artistLineOrFallback,
      album: track.album?.name,
      artUri: artwork == null ? null : Uri.tryParse(artwork),
      duration: track.duration != null
          ? Duration(seconds: track.duration!)
          : fallbackDuration,
    );
  }

  Future<void> togglePlayPause() async {
    if (!hasCurrent) return;
    if (player.playing || resolving) {
      await pause();
    } else {
      await resume();
    }
    notifyListeners();
  }

  Future<void> pause() async {
    if (resolving) {
      ++_playRequest;
      resolving = false;
    }
    await player.pause();
    notifyListeners();
  }

  Future<void> resume() async {
    if (!hasCurrent || resolving) return;
    if (_loadedTrackId != current?.id ||
        player.audioSource == null ||
        player.processingState == ProcessingState.idle) {
      await _playCurrent();
    } else {
      if (player.processingState == ProcessingState.completed) {
        await player.seek(Duration.zero);
      }
      unawaited(_startPlayer());
    }
  }

  Future<void> next({bool auto = false}) async {
    if (_queue.isEmpty) return;
    if (repeatMode == LoopMode.one && auto) {
      await player.seek(Duration.zero);
      await player.play();
      return;
    }
    if (shuffle) {
      if (_queue.length == 1) {
        await player.seek(Duration.zero);
        await player.play();
        return;
      }
      var nextIndex = _index;
      for (var i = 0; i < 5 && nextIndex == _index; i++) {
        nextIndex = _rng.nextInt(_queue.length);
      }
      _index = nextIndex;
      await _playCurrent();
      return;
    }
    if (_index < _queue.length - 1) {
      _index++;
      await _playCurrent();
    } else if (repeatMode == LoopMode.all && _queue.isNotEmpty) {
      _index = 0;
      await _playCurrent();
    } else {
      // end of queue
      await player.pause();
      await player.seek(Duration.zero);
      notifyListeners();
    }
  }

  Future<void> previous() async {
    if (_queue.isEmpty) return;
    final pos = player.position;
    if (pos.inSeconds > 3) {
      await player.seek(Duration.zero);
      return;
    }
    if (_index > 0) {
      _index--;
      await _playCurrent();
    } else {
      await player.seek(Duration.zero);
    }
  }

  void toggleShuffle() {
    shuffle = !shuffle;
    notifyListeners();
    _updateSystemItem();
    _persistQueue();
  }

  void cycleRepeat() {
    repeatMode = switch (repeatMode) {
      LoopMode.off => LoopMode.all,
      LoopMode.all => LoopMode.one,
      LoopMode.one => LoopMode.off,
    };
    player.setLoopMode(
      repeatMode == LoopMode.one ? LoopMode.one : LoopMode.off,
    );
    notifyListeners();
    _updateSystemItem();
    _persistQueue();
  }

  Future<void> seek(Duration position) => player.seek(position);

  Future<void> setSpeed(double value) async {
    speed = value.clamp(0.5, 2.0);
    await player.setSpeed(speed);
    await _prefs.setDouble(_kSpeed, speed);
    notifyListeners();
  }

  Duration? get sleepRemaining {
    final end = sleepEndsAt;
    if (end == null) return null;
    final left = end.difference(DateTime.now());
    return left.isNegative ? Duration.zero : left;
  }

  void setSleepTimer(Duration? duration) {
    _sleepTimer?.cancel();
    _sleepTick?.cancel();
    if (duration == null || duration <= Duration.zero) {
      sleepEndsAt = null;
      notifyListeners();
      return;
    }
    sleepEndsAt = DateTime.now().add(duration);
    _sleepTimer = Timer(duration, () async {
      _sleepTimer = null;
      _sleepTick?.cancel();
      _sleepTick = null;
      sleepEndsAt = null;
      await player.pause();
      notifyListeners();
    });
    _sleepTick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (sleepEndsAt == null) {
        _sleepTick?.cancel();
        _sleepTick = null;
        return;
      }
      if (DateTime.now().isAfter(sleepEndsAt!)) return;
      notifyListeners();
    });
    notifyListeners();
  }

  void cancelSleepTimer() => setSleepTimer(null);

  Future<void> _handleCompleted() async {
    if (repeatMode == LoopMode.one) {
      await player.seek(Duration.zero);
      await player.play();
      return;
    }
    await next(auto: true);
  }

  Future<void> _expandRadioIfNeeded() async {
    if (_loadingMoreRadio) return;
    final autoplay = _prefs.getBool('autoplay') ?? true;
    if (!autoplay) return;
    if (_queue.isEmpty || _index < 0) return;
    final remaining = _queue.length - _index - 1;
    if (remaining > 2) return;
    final seed = current;
    if (seed == null) return;
    _loadingMoreRadio = true;
    try {
      final tracks = await _api.radio(seed.id, limit: 25);
      final existing = _queue.map((t) => t.id).toSet();
      var added = 0;
      for (final t in tracks) {
        if (existing.add(t.id)) {
          _queue.add(t);
          added++;
        }
        if (added >= 20) break;
      }
      if (added > 0) {
        notifyListeners();
        _updateSystemItem();
        await _persistQueue();
      }
    } catch (_) {
      // ignore
    } finally {
      _loadingMoreRadio = false;
    }
  }

  Future<void> startRadioFromTrack(Track track) async {
    resolving = true;
    notifyListeners();
    try {
      final tracks = await _api.radio(track.id, limit: 25);
      final list = <Track>[track];
      final seen = {track.id};
      for (final t in tracks) {
        if (seen.add(t.id)) list.add(t);
      }
      _queue
        ..clear()
        ..addAll(list);
      _index = 0;
      await _playCurrent();
    } catch (e) {
      resolving = false;
      error = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      onError?.call(error ?? 'Could not start radio.');
    }
  }

  Future<void> toggleLike([Track? track]) async {
    final t = track ?? current;
    if (t == null) return;
    final nowLiked = !likedIds.contains(t.id);
    if (nowLiked) {
      likedIds.add(t.id);
    } else {
      likedIds.remove(t.id);
    }
    notifyListeners();
    await _prefs.setStringList(_kLiked, likedIds.toList());
    if (_api.signedIn) {
      try {
        await _api.setLike(t.id, like: nowLiked);
      } catch (e) {
        // Revert on failure.
        if (nowLiked) {
          likedIds.remove(t.id);
        } else {
          likedIds.add(t.id);
        }
        notifyListeners();
        await _prefs.setStringList(_kLiked, likedIds.toList());
        onError?.call('Could not update like status.');
      }
    }
  }

  Future<void> _loadLyricsForCurrent(Track track) async {
    if (_lyricsForVideoId == track.id && lyrics != null) return;
    _lyricsForVideoId = track.id;
    lyrics = null;
    lyricsLoading = true;
    notifyListeners();
    try {
      final doc = await _lyricsApi.fetch(track);
      if (_lyricsForVideoId != track.id) return;
      lyrics = doc;
    } catch (_) {
      if (_lyricsForVideoId != track.id) return;
      lyrics = null;
    } finally {
      if (_lyricsForVideoId == track.id) {
        lyricsLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> retryLyrics() async {
    final t = current;
    if (t == null) return;
    _lyricsForVideoId = null;
    await _loadLyricsForCurrent(t);
  }

  Future<void> _refreshAccentForCurrent() async {
    final t = current;
    if (t == null) {
      accentColor = null;
      notifyListeners();
      return;
    }
    final url = artworkUrl(t.thumbs, 256);
    if (url == null) {
      accentColor = null;
      notifyListeners();
      return;
    }
    try {
      final palette = await PaletteGenerator.fromImageProvider(
        NetworkImage(url),
        size: const Size(128, 128),
        maximumColorCount: 12,
      ).timeout(const Duration(seconds: 8));
      final color =
          palette.vibrantColor?.color ??
          palette.dominantColor?.color ??
          palette.mutedColor?.color;
      if (current?.id != t.id) return;
      accentColor = color;
      notifyListeners();
    } catch (_) {
      // keep previous/default
    }
  }

  Future<void> _persistQueue() async {
    try {
      await _prefs.setString(
        _kQueue,
        jsonEncode(_queue.map((t) => t.toJson()).toList()),
      );
      await _prefs.setInt(_kIndex, _index);
      await _prefs.setString(_kRepeat, switch (repeatMode) {
        LoopMode.all => 'all',
        LoopMode.one => 'one',
        _ => 'off',
      });
      await _prefs.setBool(_kShuffle, shuffle);
    } catch (_) {}
  }

  Future<void> _persistPosition() async {
    try {
      if (!hasCurrent) return;
      await _prefs.setInt(_kPosition, player.position.inMilliseconds);
    } catch (_) {}
  }

  Future<void> disposeController() async {
    _positionTimer?.cancel();
    _sleepTimer?.cancel();
    _sleepTick?.cancel();
    await _persistPosition();
    await _playbackService.unbind();
    await player.dispose();
  }
}
