# Audira

<p align="center">
  <img src="docs/images/logo.png" alt="Audira logo" width="200">
</p>

<p align="center">
  <strong>Your music, your way.</strong><br>
  A community-built Flutter music player and ad-free interface for listeners looking for an alternative to Spotify and YouTube Music.
</p>

<p align="center">
  <img src="docs/images/icon.png" alt="Audira app icon" width="72">
</p>

## About

Audira brings music discovery, a full-screen player, synced lyrics and a compact mini player together in a dark, artwork-inspired interface. Explore YouTube Music catalogs, build a listening queue and keep playback going in the background.

Audira contains no ads or ad SDKs. Music comes from unofficial YouTube Music endpoints, so availability and behavior depend on the upstream service and may change. Audira is an independent community project and is not affiliated with Google, YouTube or Spotify.

## Screenshots

<p align="center">
  <img src="docs/images/screenshot-1.png" alt="Home feed and mini player" width="170">
  <img src="docs/images/screenshot-2.png" alt="Account screen" width="170">
  <img src="docs/images/screenshot-3.png" alt="Now Playing artwork and playback controls" width="170">
  <img src="docs/images/screenshot-4.png" alt="Synced lyrics view" width="170">
  <img src="docs/images/screenshot-5.png" alt="Navigation drawer" width="170">
</p>

## Features

- **Discover** — Browse home recommendations, moods, charts and new releases.
- **Search** — Find songs, videos, albums, artists and playlists.
- **Playback** — Play or pause, seek, skip, shuffle, repeat, adjust speed and set a sleep timer.
- **Mini player** — Keep the current track and quick controls visible while browsing.
- **Background controls** — Access media controls from Android notifications and the lock screen, or iOS Lock Screen and Control Center.
- **Lyrics** — Follow synced lyrics when available, with plain-text fallbacks.
- **Downloads** — Save supported tracks locally for offline playback.
- **Library** — View liked songs and, with optional sign-in, supported account playlists, artists, albums and history.
- **Appearance** — Choose light, dark or system themes and optional artwork-based accent colors.

Account sign-in is experimental and uses a YouTube Music browser cookie. Sessions can expire. Streaming, downloads and lyrics depend on availability. Use the app in accordance with applicable terms and rights.

## Getting started

### Requirements

- Flutter SDK with Dart 3.11.4 or newer compatible with the SDK constraint in `pubspec.yaml`
- Android SDK and an emulator or Android device for Android builds
- macOS and Xcode for iOS builds

### Run locally

```bash
flutter pub get
flutter run
```

### Build an Android APK

```bash
flutter build apk --release
```

The APK is written to `build/app/outputs/flutter-apk/app-release.apk`. The current Android release configuration uses debug signing for local testing. Configure your own release signing before distributing through Google Play.

### Check the project

```bash
flutter analyze
flutter test
```

## Architecture

Audira uses Flutter widgets for the interface and lightweight `ChangeNotifier` controllers for application state. The playback controller owns the queue and resolves tracks as needed. A separate audio service publishes the current media item and playback state to the operating system.

| Location | Responsibility |
| --- | --- |
| `lib/core/ytm_api.dart` | YouTube Music requests for discovery, search and library data |
| `lib/core/ytm_parser.dart` | Maps service responses into app models |
| `lib/core/player_api.dart` | Resolves audio streams and downloads |
| `lib/core/lyrics_api.dart` | Fetches synced and plain lyrics from available providers |
| `lib/core/models.dart` | Shared track, album, artist and playlist models |
| `lib/state/player_controller.dart` | Queue, playback, seeking, shuffle, repeat and sleep timer |
| `lib/state/playback_service.dart` | Bridges media commands and metadata to `audio_service` |
| `lib/state/downloads_controller.dart` | Local download tracking and storage |
| `lib/state/settings.dart` | Persistent preferences and session state |
| `lib/ui/` | Screens, navigation and reusable widgets |
| `android/` and `ios/` | Platform projects and native configuration |

The audio stack uses `just_audio` for playback and `audio_service` for system media controls. Preferences are stored with `shared_preferences`, and downloaded audio is kept in the app's support directory.

## License

Audira is distributed under [GPL-3.0-only](LICENSE). It is a community-made mobile port based on OTOFY.

