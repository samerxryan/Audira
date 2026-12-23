import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/models.dart';
import '../core/player_api.dart';

class DownloadsController extends ChangeNotifier {
  DownloadsController(this._playerApi, this._prefs);

  static const _key = 'downloaded_tracks_v1';
  final PlayerApi _playerApi;
  final SharedPreferences _prefs;
  final Map<String, ({Track track, String path})> _saved = {};
  final Map<String, double> _progress = {};
  Directory? _root;

  List<Track> get tracks =>
      _saved.values.map((entry) => entry.track).toList(growable: false);
  bool isDownloaded(String id) => _saved.containsKey(id);
  bool isDownloading(String id) => _progress.containsKey(id);
  double? progress(String id) => _progress[id];
  String? pathFor(String id) => _saved[id]?.path;

  Future<void> initialize() async {
    try {
      final support = await getApplicationSupportDirectory();
      _root = Directory('${support.path}${Platform.pathSeparator}downloads');
      final raw = _prefs.getString(_key);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! List) return;
      for (final item in decoded.whereType<Map>()) {
        final map = Map<String, dynamic>.from(item);
        final trackData = map['track'];
        final path = map['path'];
        if (trackData is! Map || path is! String || path.isEmpty) continue;
        final track = Track.fromJson(Map<String, dynamic>.from(trackData));
        if (await File(path).exists()) {
          _saved[track.id] = (track: track, path: path);
        }
      }
      await _persist();
    } catch (_) {
      _root = null;
    }
  }

  Future<void> download(Track track) async {
    if (isDownloaded(track.id) || isDownloading(track.id)) return;
    final root = _root;
    if (root == null) {
      throw Exception('Downloads are unavailable on this device.');
    }
    final folder = Directory(
      '${root.path}${Platform.pathSeparator}${track.id}',
    );
    _progress[track.id] = 0;
    notifyListeners();
    try {
      final path = await _playerApi.downloadAudio(
        track.id,
        folder,
        onProgress: (value) {
          _progress[track.id] = value;
          notifyListeners();
        },
      );
      _saved[track.id] = (track: track, path: path);
      await _persist();
    } catch (_) {
      if (await folder.exists()) await folder.delete(recursive: true);
      rethrow;
    } finally {
      _progress.remove(track.id);
      notifyListeners();
    }
  }

  Future<void> remove(String id) async {
    final entry = _saved.remove(id);
    if (entry == null) return;
    final folder = File(entry.path).parent;
    if (await folder.exists()) await folder.delete(recursive: true);
    await _persist();
    notifyListeners();
  }

  Future<void> _persist() async {
    final values = _saved.values
        .map(
          (entry) => <String, dynamic>{
            'track': entry.track.toJson(),
            'path': entry.path,
          },
        )
        .toList(growable: false);
    await _prefs.setString(_key, jsonEncode(values));
  }
}
