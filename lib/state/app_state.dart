import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/auth.dart';
import '../core/lyrics_api.dart';
import '../core/player_api.dart';
import '../core/ytm_api.dart';
import 'player_controller.dart';
import 'playback_service.dart';
import 'downloads_controller.dart';
import 'settings.dart';

class AppState extends ChangeNotifier {
  AppState._(this.settings, this.api, this.player, this.downloads)
    : accountName = settings.accountName,
      accountPhoto = settings.accountPhoto;

  final SettingsController settings;
  final YtmApi api;
  final PlayerController player;
  final DownloadsController downloads;

  int dataVersion = 0;
  String? accountName;
  String? accountPhoto;
  bool accountLoading = false;
  final GlobalKey<ScaffoldMessengerState> messengerKey =
      GlobalKey<ScaffoldMessengerState>();

  static Future<AppState> create(PlaybackService playbackService) async {
    final prefs = await SharedPreferences.getInstance();
    final settings = await SettingsController.load();
    final api = YtmApi(session: settings.session)
      ..hl = settings.hl
      ..gl = settings.gl
      ..showVideosOnHome = settings.showVideosOnHome;
    final playerApi = PlayerApi(ytm: api);
    final lyricsApi = LyricsApi(ytm: api);
    final downloads = DownloadsController(playerApi, prefs);
    await downloads.initialize();
    final player = PlayerController(
      api: api,
      playerApi: playerApi,
      lyricsApi: lyricsApi,
      downloads: downloads,
      prefs: prefs,
      playbackService: playbackService,
    );
    final state = AppState._(settings, api, player, downloads);
    settings.addListener(state._onSettingsChanged);
    downloads.addListener(state._onDownloadsChanged);
    player.onError = state.showError;
    await player.restore();
    if (state.api.signedIn) unawaited(state.refreshAccount());
    return state;
  }

  void _onSettingsChanged() {
    api.setSession(settings.session);
    api.hl = settings.hl;
    api.gl = settings.gl;
    api.showVideosOnHome = settings.showVideosOnHome;
    dataVersion++;
    notifyListeners();
  }

  void _onDownloadsChanged() => notifyListeners();

  void showError(String message) {
    final messenger = messengerKey.currentState;
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  void showMessage(String message) {
    final messenger = messengerKey.currentState;
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  /// Refreshes the display name and avatar shown in Account and the top bar.
  Future<void> refreshAccount() async {
    if (!api.signedIn) {
      await _clearAccount();
      return;
    }
    accountLoading = true;
    notifyListeners();
    try {
      final info = await api.accountMenu();
      if (info != null) {
        final name = info.name?.trim();
        final photo = info.photo;
        if ((name != null && name.isNotEmpty) ||
            (photo != null && photo.isNotEmpty)) {
          accountName = (name != null && name.isNotEmpty) ? name : accountName;
          accountPhoto = (photo != null && photo.isNotEmpty)
              ? photo
              : accountPhoto;
          await settings.saveAccountInfo(accountName, accountPhoto);
        }
      }
    } catch (_) {
      // Keep the cached name/avatar when the menu can't be loaded right now.
    } finally {
      accountLoading = false;
      notifyListeners();
    }
  }

  Future<void> _clearAccount() async {
    if (accountName == null && accountPhoto == null) return;
    accountName = null;
    accountPhoto = null;
    await settings.saveAccountInfo(null, null);
    notifyListeners();
  }

  Future<void> signOut() async {
    await settings.setSession(null);
    api.setSession(null);
    await _clearAccount();
    showMessage('Signed out');
  }

  Future<void> signInWithCookie(String rawCookie) async {
    final session = await validateCookie(rawCookie);
    await settings.setSession(session);
    api.setSession(session);
    if (accountName != null || accountPhoto != null) {
      accountName = null;
      accountPhoto = null;
      await settings.saveAccountInfo(null, null);
    }
    notifyListeners();
    try {
      await refreshAccount();
    } catch (_) {
      // The name is cosmetic; sign-in already succeeded.
    }
    showMessage('Signed in');
  }

  @override
  void dispose() {
    settings.removeListener(_onSettingsChanged);
    downloads.removeListener(_onDownloadsChanged);
    downloads.dispose();
    player.disposeController();
    api.dispose();
    super.dispose();
  }
}

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
    : super(notifier: state);

  static AppState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope not found');
    return scope!.notifier!;
  }

  static AppState read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope not found');
    return scope!.notifier!;
  }
}
