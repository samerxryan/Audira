import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/auth.dart';

enum AppThemeModeSetting { system, dark, light }

class SettingsController extends ChangeNotifier {
  SettingsController(this._prefs);

  final SharedPreferences _prefs;

  static const _kTheme = 'theme_mode';
  static const _kDynamicAccent = 'dynamic_accent';
  static const _kAutoplay = 'autoplay';
  static const _kShowVideos = 'show_videos_home';
  static const _kHighQuality = 'high_quality';
  static const _kHl = 'hl';
  static const _kGl = 'gl';
  static const _kSession = 'auth_session';
  static const _kAccountName = 'account_name';
  static const _kAccountPhoto = 'account_photo';

  AppThemeModeSetting themeMode = AppThemeModeSetting.dark;
  bool dynamicAccent = true;
  bool autoplay = true;
  bool showVideosOnHome = false;
  bool highQuality = true;
  String hl = 'en';
  String gl = 'US';
  AuthSession? session;
  String? accountName;
  String? accountPhoto;

  static Future<SettingsController> load() async {
    final prefs = await SharedPreferences.getInstance();
    final c = SettingsController(prefs);
    c.themeMode = switch (prefs.getString(_kTheme)) {
      'light' => AppThemeModeSetting.light,
      'system' => AppThemeModeSetting.system,
      _ => AppThemeModeSetting.dark,
    };
    c.dynamicAccent = prefs.getBool(_kDynamicAccent) ?? true;
    c.autoplay = prefs.getBool(_kAutoplay) ?? true;
    c.showVideosOnHome = prefs.getBool(_kShowVideos) ?? false;
    c.highQuality = prefs.getBool(_kHighQuality) ?? true;
    c.hl = prefs.getString(_kHl) ?? 'en';
    c.gl = prefs.getString(_kGl) ?? 'US';
    c.accountName = prefs.getString(_kAccountName);
    c.accountPhoto = prefs.getString(_kAccountPhoto);
    final sessionRaw = prefs.getString(_kSession);
    if (sessionRaw != null && sessionRaw.isNotEmpty) {
      try {
        final decoded = jsonDecode(sessionRaw);
        if (decoded is Map) {
          c.session = AuthSession.fromJson(Map<String, dynamic>.from(decoded));
        }
      } catch (_) {}
    }
    return c;
  }

  ThemeMode get flutterThemeMode => switch (themeMode) {
    AppThemeModeSetting.system => ThemeMode.system,
    AppThemeModeSetting.dark => ThemeMode.dark,
    AppThemeModeSetting.light => ThemeMode.light,
  };

  Future<void> setThemeMode(AppThemeModeSetting value) async {
    themeMode = value;
    await _prefs.setString(_kTheme, switch (value) {
      AppThemeModeSetting.system => 'system',
      AppThemeModeSetting.dark => 'dark',
      AppThemeModeSetting.light => 'light',
    });
    notifyListeners();
  }

  Future<void> setDynamicAccent(bool value) async {
    dynamicAccent = value;
    await _prefs.setBool(_kDynamicAccent, value);
    notifyListeners();
  }

  Future<void> setAutoplay(bool value) async {
    autoplay = value;
    await _prefs.setBool(_kAutoplay, value);
    notifyListeners();
  }

  Future<void> setShowVideosOnHome(bool value) async {
    showVideosOnHome = value;
    await _prefs.setBool(_kShowVideos, value);
    notifyListeners();
  }

  Future<void> setHighQuality(bool value) async {
    highQuality = value;
    await _prefs.setBool(_kHighQuality, value);
    notifyListeners();
  }

  Future<void> setHl(String value) async {
    hl = value.trim().isEmpty ? 'en' : value.trim();
    await _prefs.setString(_kHl, hl);
    notifyListeners();
  }

  Future<void> setGl(String value) async {
    gl = value.trim().isEmpty ? 'US' : value.trim().toUpperCase();
    await _prefs.setString(_kGl, gl);
    notifyListeners();
  }

  Future<void> setSession(AuthSession? value) async {
    session = value;
    if (value == null) {
      await _prefs.remove(_kSession);
    } else {
      await _prefs.setString(_kSession, jsonEncode(value.toJson()));
    }
    notifyListeners();
  }

  /// Caches the account's display name and avatar without notifying settings
  /// listeners (which would refetch every feed just because the name arrived).
  Future<void> saveAccountInfo(String? name, String? photo) async {
    accountName = name;
    accountPhoto = photo;
    if (name == null || name.isEmpty) {
      await _prefs.remove(_kAccountName);
    } else {
      await _prefs.setString(_kAccountName, name);
    }
    if (photo == null || photo.isEmpty) {
      await _prefs.remove(_kAccountPhoto);
    } else {
      await _prefs.setString(_kAccountPhoto, photo);
    }
  }
}
