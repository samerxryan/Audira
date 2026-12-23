import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:audio_service/audio_service.dart';

import 'core/theme.dart';
import 'state/app_state.dart';
import 'state/playback_service.dart';
import 'ui/shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarIconBrightness: Brightness.light,
      systemStatusBarContrastEnforced: false,
      systemNavigationBarContrastEnforced: false,
    ),
  );
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  const playbackChannelId = 'app.audira.mobile.playback.v1';
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    // Create the media notification channel before the audio service starts so
    // it is a normal (non-silent) channel that Android keeps on the lock screen,
    // without playing a sound or vibrating.
    try {
      await const MethodChannel(
        'app.audira.mobile/notifications',
      ).invokeMethod<void>('ensurePlaybackChannel', <String, String>{
        'id': playbackChannelId,
        'name': 'Audira playback',
        'description': 'Music playback controls',
      });
    } on PlatformException catch (e) {
      debugPrint('Audira notifications: could not prepare channel: $e');
    } on MissingPluginException catch (e) {
      debugPrint('Audira notifications: could not prepare channel: $e');
    }
  }

  final playbackService = await AudioService.init(
    builder: PlaybackService.new,
    config: const AudioServiceConfig(
      androidNotificationChannelId: playbackChannelId,
      androidNotificationChannelName: 'Audira playback',
      androidNotificationChannelDescription: 'Music playback controls',
      androidNotificationIcon: 'drawable/ic_stat_music',
      androidNotificationClickStartsActivity: true,
      artDownscaleWidth: 256,
      artDownscaleHeight: 256,
      // Keep playback controls available in the notification shade.
      androidNotificationOngoing: true,
      // audio_service requires this when the notification is ongoing. On pause
      // the notification stays posted (detached), so Android can still deliver
      // the next Play action from the notification or lock screen.
      androidStopForegroundOnPause: true,
    ),
  );

  LicenseRegistry.addLicense(() async* {
    yield const LicenseEntryWithLineBreaks(
      ['Audira'],
      'Audira is a community-made mobile music app based on OTOFY.\n'
      'Copyright (C) 2024-2026 OTOFY contributors\n\n'
      'This program is free software: you can redistribute it and/or modify it under the terms of '
      'the GNU General Public License as published by the Free Software Foundation, version 3 only.\n\n'
      'This program is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY; '
      'without even the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. '
      'See the GNU General Public License for more details.\n\n'
      'Audira is not affiliated with YouTube or Google.',
    );
  });

  final state = await AppState.create(playbackService);
  runApp(AudiraApp(state: state));
}

class AudiraApp extends StatefulWidget {
  const AudiraApp({super.key, required this.state});
  final AppState state;

  @override
  State<AudiraApp> createState() => _AudiraAppState();
}

class _AudiraAppState extends State<AudiraApp> {
  @override
  void dispose() {
    widget.state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: widget.state,
      child: AnimatedBuilder(
        animation: Listenable.merge([
          widget.state.settings,
          widget.state.player,
        ]),
        builder: (context, _) {
          final settings = widget.state.settings;
          final accent = settings.dynamicAccent
              ? widget.state.player.accentColor
              : null;
          return MaterialApp(
            title: 'Audira',
            debugShowCheckedModeBanner: false,
            scaffoldMessengerKey: widget.state.messengerKey,
            theme: buildAudiraTheme(
              brightness: Brightness.light,
              accent: accent,
            ),
            darkTheme: buildAudiraTheme(
              brightness: Brightness.dark,
              accent: accent,
            ),
            themeMode: settings.flutterThemeMode,
            home: const ShellPage(),
          );
        },
      ),
    );
  }
}
