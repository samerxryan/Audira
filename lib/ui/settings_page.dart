import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../core/theme.dart';
import '../state/app_state.dart';
import '../state/settings.dart';
import 'account_page.dart';
import 'widgets/audira_ui.dart';
import 'widgets/mini_player.dart';

/// One row in the Settings index.
class _SettingEntry {
  const _SettingEntry({
    required this.title,
    required this.group,
    required this.icon,
    required this.keywords,
    required this.description,
  });

  final String title;
  final String group;
  final IconData icon;
  final String keywords;
  final String description;

  bool matches(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return title.toLowerCase().contains(q) ||
        description.toLowerCase().contains(q) ||
        keywords.toLowerCase().contains(q);
  }
}

const _entries = <_SettingEntry>[
  // Listening
  _SettingEntry(
    title: 'Playback',
    group: 'Listening',
    icon: Icons.play_circle_outline_rounded,
    keywords: 'autoplay queue recommendations radio',
    description: 'Autoplay keeps the queue going with similar songs.',
  ),
  _SettingEntry(
    title: 'Sound',
    group: 'Listening',
    icon: Icons.volume_up_outlined,
    keywords: 'audio quality high bitrate 256',
    description: 'Audio quality for streaming songs.',
  ),
  _SettingEntry(
    title: 'Equalizer',
    group: 'Listening',
    icon: Icons.equalizer_rounded,
    keywords: 'bass treble bands sound',
    description: 'Shape the sound from deep bass to treble.',
  ),
  _SettingEntry(
    title: 'Lyrics',
    group: 'Listening',
    icon: Icons.mic_none_rounded,
    keywords: 'synced lyrics words now playing',
    description: 'Synced lyrics shown while a song plays.',
  ),
  _SettingEntry(
    title: 'Music videos',
    group: 'Listening',
    icon: Icons.movie_outlined,
    keywords: 'videos home shelves',
    description: 'Show music videos on Home when available.',
  ),
  _SettingEntry(
    title: 'Content & ratings',
    group: 'Listening',
    icon: Icons.shield_outlined,
    keywords: 'explicit content filter ratings',
    description: 'Explicit tracks are marked with a red E.',
  ),
  // Look
  _SettingEntry(
    title: 'Themes',
    group: 'Look',
    icon: Icons.palette_outlined,
    keywords: 'dark light system theme mode color',
    description: 'Choose between System, Dark and Light.',
  ),
  _SettingEntry(
    title: 'Appearance',
    group: 'Look',
    icon: Icons.auto_awesome_outlined,
    keywords: 'dynamic accent color artwork player',
    description: 'Tint the player and accents from the album art.',
  ),
  _SettingEntry(
    title: 'Mini player',
    group: 'Look',
    icon: Icons.picture_in_picture_alt_outlined,
    keywords: 'player bar bottom controls',
    description: 'The player bar shown while a song is loaded.',
  ),
  _SettingEntry(
    title: 'App icon',
    group: 'Look',
    icon: Icons.image_outlined,
    keywords: 'icon logo launcher',
    description: 'The icon on the home screen.',
  ),
  // Accounts
  _SettingEntry(
    title: 'Account',
    group: 'Accounts',
    icon: Icons.account_circle_outlined,
    keywords: 'google sign in cookies sign out account',
    description: 'Sign in with Google or cookies.',
  ),
  _SettingEntry(
    title: 'Connections',
    group: 'Accounts',
    icon: Icons.link_rounded,
    keywords: 'last fm connections services',
    description: 'Connections to other music services.',
  ),
  _SettingEntry(
    title: 'Discord',
    group: 'Accounts',
    icon: Icons.sports_esports_outlined,
    keywords: 'discord rich presence status',
    description: 'Show what you are listening to on Discord.',
  ),
  // App
  _SettingEntry(
    title: 'General',
    group: 'App',
    icon: Icons.settings_outlined,
    keywords: 'language region hl gl country',
    description: 'Language and region for YouTube Music.',
  ),
  _SettingEntry(
    title: 'About',
    group: 'App',
    icon: Icons.info_outline_rounded,
    keywords: 'version license gpl credits audira open source',
    description: 'About Audira and its license.',
  ),
];

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _open(_SettingEntry entry) {
    final Widget page = switch (entry.title) {
      'Playback' => const _PlaybackSettingsPage(),
      'Sound' => const _SoundSettingsPage(),
      'Lyrics' => const _InfoSettingsPage(
        title: 'Lyrics',
        icon: Icons.mic_none_rounded,
        body:
            'Synced lyrics are fetched automatically for the song that is playing. '
            'Open the Now Playing screen and tap the lyrics button to see them, or tap a line to seek to it.',
      ),
      'Music videos' => const _MusicVideosSettingsPage(),
      'Content & ratings' => const _InfoSettingsPage(
        title: 'Content & ratings',
        icon: Icons.shield_outlined,
        body:
            'Explicit tracks are marked with a red E beside their title. '
            'Content filters and rating options from the desktop app are not available on mobile yet.',
      ),
      'Themes' => const _ThemeSettingsPage(),
      'Appearance' => const _AppearanceSettingsPage(),
      'Mini player' => const _MiniPlayerSettingsPage(),
      'App icon' => const _AppIconSettingsPage(),
      'Account' => const AccountPage(),
      'Connections' => const _InfoSettingsPage(
        title: 'Connections',
        icon: Icons.link_rounded,
        body:
            'Connections to other music services, such as the desktop app\'s Spotify transfer, are not available on mobile yet.',
      ),
      'Discord' => const _InfoSettingsPage(
        title: 'Discord',
        icon: Icons.sports_esports_outlined,
        body: 'Discord Rich Presence is not available on mobile.',
      ),
      'General' => const _GeneralSettingsPage(),
      'About' => const _AboutSettingsPage(),
      _ => _InfoSettingsPage(
        title: entry.title,
        icon: Icons.equalizer_rounded,
        body:
            'The equalizer from the desktop app is not available on mobile yet.',
      ),
    };
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final settings = state.settings;
    final query = _searchController.text;
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AudiraBackground(
        child: SafeArea(
          child: Column(
            children: [
              const AudiraPageHeader(title: 'Settings', showClose: true),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                child: Container(
                  height: 46,
                  decoration: BoxDecoration(
                    color: dark ? const Color(0xFF1A171F) : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: dark
                          ? const Color(0x0FFFFFFF)
                          : const Color(0x12000000),
                    ),
                  ),
                  child: Row(
                    children: [
                      const SizedBox(width: 12),
                      Icon(
                        Icons.search_rounded,
                        size: 20,
                        color: scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          style: TextStyle(
                            color: scheme.onSurface,
                            fontFamily: 'Inter',
                            fontSize: 14,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Search settings',
                            filled: false,
                            isDense: true,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            contentPadding: EdgeInsets.zero,
                            hintStyle: TextStyle(
                              color: scheme.onSurfaceVariant.withValues(
                                alpha: 0.8,
                              ),
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                      if (query.isEmpty)
                        Container(
                          margin: const EdgeInsets.only(right: 10),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(
                              color: dark
                                  ? const Color(0x2EFFFFFF)
                                  : const Color(0x26000000),
                            ),
                          ),
                          child: Text(
                            '/',
                            style: TextStyle(
                              color: scheme.onSurfaceVariant,
                              fontFamily: 'Inter',
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        )
                      else
                        IconButton(
                          icon: const Icon(Icons.close_rounded, size: 20),
                          tooltip: 'Clear search',
                          color: scheme.onSurfaceVariant,
                          onPressed: _searchController.clear,
                        ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: AnimatedBuilder(
                  animation: settings,
                  builder: (context, _) {
                    return query.trim().isEmpty
                        ? _buildIndex(context)
                        : _buildResults(context, query);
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

  Widget _buildIndex(BuildContext context) {
    const groups = ['Listening', 'Look', 'Accounts', 'App'];
    final children = <Widget>[];
    for (final group in groups) {
      children.add(
        AudiraGroupLabel(
          group,
          padding: EdgeInsets.fromLTRB(20, children.isEmpty ? 8 : 18, 20, 4),
        ),
      );
      for (final entry in _entries.where((e) => e.group == group)) {
        children.add(_SettingsRow(entry: entry, onTap: () => _open(entry)));
      }
    }
    children.add(const SizedBox(height: 28));
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      children: children,
    );
  }

  Widget _buildResults(BuildContext context, String query) {
    final results = _entries.where((e) => e.matches(query)).toList();
    if (results.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text(
            'No settings found',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 14,
              color: AudiraColors.darkDim,
            ),
          ),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      children: [
        const AudiraGroupLabel(
          'Search results',
          padding: EdgeInsets.fromLTRB(20, 8, 20, 4),
        ),
        for (final entry in results)
          _SettingsRow(entry: entry, onTap: () => _open(entry)),
        const SizedBox(height: 28),
      ],
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({required this.entry, required this.onTap});

  final _SettingEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        highlightColor: dark
            ? const Color(0x12FFFFFF)
            : const Color(0x0D000000),
        splashColor: dark ? const Color(0x1AFFFFFF) : const Color(0x14000000),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(
              children: [
                Icon(
                  entry.icon,
                  size: 21,
                  color: scheme.onSurfaceVariant.withValues(alpha: 0.92),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    entry.title,
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontFamily: 'Inter',
                      fontSize: 15.5,
                      fontWeight: FontWeight.w500,
                      letterSpacing: -0.1,
                    ),
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 21,
                  color: scheme.onSurfaceVariant.withValues(alpha: 0.75),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Shared frame for a Settings detail page.
class _DetailScaffold extends StatelessWidget {
  const _DetailScaffold({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AudiraBackground(
        child: SafeArea(
          child: Column(
            children: [
              AudiraPageHeader(title: title, showBack: true, showClose: true),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                  children: children,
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

class _DetailCard extends StatelessWidget {
  const _DetailCard({
    required this.children,
    this.padding = const EdgeInsets.all(16),
  });

  final List<Widget> children;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: dark ? AudiraColors.darkCard : AudiraColors.lightCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: dark ? const Color(0x0DFFFFFF) : const Color(0x0F000000),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final selectedBg = dark ? const Color(0x14FFFFFF) : const Color(0x0D000000);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Material(
        color: selected ? selectedBg : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            color: scheme.onSurface,
                            fontFamily: 'Inter',
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          subtitle,
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontFamily: 'Inter',
                            fontSize: 12.2,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Icon(
                    selected
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_off_rounded,
                    size: 22,
                    color: selected ? scheme.primary : scheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.title,
    required this.description,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String description;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontFamily: 'Inter',
                    fontSize: 15.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontFamily: 'Inter',
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Switch(
              value: value,
              onChanged: onChanged,
              activeThumbColor: Colors.white,
              activeTrackColor: scheme.primary,
              inactiveThumbColor: dark
                  ? const Color(0xFFD6D1DE)
                  : const Color(0xFFF6F4F8),
              inactiveTrackColor: dark
                  ? const Color(0xFF3A3542)
                  : const Color(0xFFD8D3DE),
              trackOutlineColor: const WidgetStatePropertyAll(
                Colors.transparent,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NoteText extends StatelessWidget {
  const _NoteText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        fontFamily: 'Inter',
        fontSize: 13.2,
        height: 1.45,
      ),
    );
  }
}

class _MiniPlayerSettingsPage extends StatefulWidget {
  const _MiniPlayerSettingsPage();

  @override
  State<_MiniPlayerSettingsPage> createState() =>
      _MiniPlayerSettingsPageState();
}

class _MiniPlayerSettingsPageState extends State<_MiniPlayerSettingsPage>
    with WidgetsBindingObserver {
  static const _channel = MethodChannel('app.audira.mobile/notifications');
  bool get _android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  Map<String, dynamic>? _status;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  Future<void> _refresh() async {
    if (!_android) return;
    try {
      final status = await _channel.invokeMapMethod<String, dynamic>(
        'playbackNotificationStatus',
      );
      if (mounted) {
        setState(() {
          _status = status;
          _failed = status == null;
        });
      }
    } on PlatformException {
      if (mounted) setState(() => _failed = true);
    } on MissingPluginException {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _openSettings() async {
    try {
      final opened = await _channel.invokeMethod<bool>(
        'openPlaybackNotificationSettings',
      );
      if (opened != true) await _refresh();
    } on PlatformException {
      await _refresh();
    } on MissingPluginException {
      await _refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final enabled =
        _status?['appEnabled'] == true && _status?['channelEnabled'] == true;
    return _DetailScaffold(
      title: 'Mini player',
      children: [
        _DetailCard(
          children: [
            const _NoteText(
              'Play a song to show the mini player in Audira. Android also shows '
              'playback controls in the notification shade and on the lock screen.',
            ),
          ],
        ),
        if (_android) ...[
          const SizedBox(height: 12),
          _DetailCard(
            children: [
              _NoteText(
                _failed
                    ? 'Could not read notification settings.'
                    : _status == null
                    ? 'Checking notification settings…'
                    : enabled
                    ? 'Audira playback notifications are enabled.'
                    : 'Audira playback notifications are disabled.',
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _openSettings,
                child: const Text('Open notification settings'),
              ),
              const SizedBox(height: 12),
              const _NoteText(
                'In Android settings, allow notifications and enable them on the '
                'lock screen. On vivo phones, check the app’s lock-screen notification '
                'setting and allow background playback if needed.',
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _PlaybackSettingsPage extends StatelessWidget {
  const _PlaybackSettingsPage();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final settings = state.settings;
    return _DetailScaffold(
      title: 'Playback',
      children: [
        AnimatedBuilder(
          animation: settings,
          builder: (context, _) => _DetailCard(
            children: [
              _ToggleRow(
                title: 'Autoplay',
                description: 'Keep playing similar songs when the queue ends.',
                value: settings.autoplay,
                onChanged: settings.setAutoplay,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _DetailCard(
          children: const [
            _NoteText(
              'Tapping a song plays it with the rest of its list queued after it. '
              'Use the queue button in Now Playing to see what is coming up.',
            ),
          ],
        ),
      ],
    );
  }
}

class _SoundSettingsPage extends StatelessWidget {
  const _SoundSettingsPage();

  @override
  Widget build(BuildContext context) {
    final settings = AppScope.of(context).settings;
    return _DetailScaffold(
      title: 'Sound',
      children: [
        AnimatedBuilder(
          animation: settings,
          builder: (context, _) => _DetailCard(
            children: [
              _ToggleRow(
                title: 'High quality audio',
                description:
                    '256 kbps instead of 128 kbps, for accounts with YouTube Premium. Applies from the next song.',
                value: settings.highQuality,
                onChanged: settings.setHighQuality,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _DetailCard(
          children: const [
            _NoteText(
              'Songs play through YouTube Music\'s audio-only stream. '
              'Playback speed and sleep timer are available in Now Playing. The equalizer from the desktop app is not available on mobile yet.',
            ),
          ],
        ),
      ],
    );
  }
}

class _MusicVideosSettingsPage extends StatelessWidget {
  const _MusicVideosSettingsPage();

  @override
  Widget build(BuildContext context) {
    final settings = AppScope.of(context).settings;
    return _DetailScaffold(
      title: 'Music videos',
      children: [
        AnimatedBuilder(
          animation: settings,
          builder: (context, _) => _DetailCard(
            children: [
              _ToggleRow(
                title: 'Show music videos on Home',
                description:
                    'Include music videos in home shelves when available.',
                value: settings.showVideosOnHome,
                onChanged: settings.setShowVideosOnHome,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ThemeSettingsPage extends StatelessWidget {
  const _ThemeSettingsPage();

  @override
  Widget build(BuildContext context) {
    final settings = AppScope.of(context).settings;
    return _DetailScaffold(
      title: 'Themes',
      children: [
        AnimatedBuilder(
          animation: settings,
          builder: (context, _) => _DetailCard(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            children: [
              for (final entry in const [
                (
                  AppThemeModeSetting.system,
                  'System',
                  'Follow the device\'s light or dark setting.',
                ),
                (
                  AppThemeModeSetting.dark,
                  'Dark',
                  'Audira\'s near-black theme with the warm glow.',
                ),
                (
                  AppThemeModeSetting.light,
                  'Light',
                  'A light background with dark text.',
                ),
              ])
                _ChoiceRow(
                  title: entry.$2,
                  subtitle: entry.$3,
                  selected: settings.themeMode == entry.$1,
                  onTap: () => settings.setThemeMode(entry.$1),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _DetailCard(
          children: const [
            _NoteText(
              'Community themes from the desktop app, such as Better Lyrics themes, are not ported to mobile yet. '
              'Colors, spacing and the glow here follow Audira\'s default dark theme.',
            ),
          ],
        ),
      ],
    );
  }
}

class _AppearanceSettingsPage extends StatelessWidget {
  const _AppearanceSettingsPage();

  @override
  Widget build(BuildContext context) {
    final settings = AppScope.of(context).settings;
    return _DetailScaffold(
      title: 'Appearance',
      children: [
        AnimatedBuilder(
          animation: settings,
          builder: (context, _) => _DetailCard(
            children: [
              _ToggleRow(
                title: 'Dynamic color from artwork',
                description:
                    'Use the current album art to tint the glow, player and accents.',
                value: settings.dynamicAccent,
                onChanged: settings.setDynamicAccent,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AppIconSettingsPage extends StatelessWidget {
  const _AppIconSettingsPage();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return _DetailScaffold(
      title: 'App icon',
      children: [
        _DetailCard(
          children: [
            Row(
              children: [
                Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    color: const Color(0xFF0C0A0E),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0x1FFFFFFF)),
                  ),
                  alignment: Alignment.center,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.asset(
                      'assets/icon/icon.png',
                      width: 62,
                      height: 62,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Audira',
                        style: TextStyle(
                          color: scheme.onSurface,
                          fontFamily: 'Inter',
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'The Audira mark on a near-black background.',
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontFamily: 'Inter',
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        _DetailCard(
          children: const [
            _NoteText(
              'The icon on the home screen and in the app switcher. Alternate icons are not available on mobile yet.',
            ),
          ],
        ),
      ],
    );
  }
}

class _GeneralSettingsPage extends StatefulWidget {
  const _GeneralSettingsPage();

  @override
  State<_GeneralSettingsPage> createState() => _GeneralSettingsPageState();
}

class _GeneralSettingsPageState extends State<_GeneralSettingsPage> {
  final _hlController = TextEditingController();
  final _glController = TextEditingController();
  bool _filled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_filled) {
      final settings = AppScope.read(context).settings;
      _hlController.text = settings.hl;
      _glController.text = settings.gl;
      _filled = true;
    }
  }

  @override
  void dispose() {
    _hlController.dispose();
    _glController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final state = AppScope.read(context);
    await state.settings.setHl(_hlController.text);
    await state.settings.setGl(_glController.text);
    if (mounted) state.showMessage('Language and region saved');
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return _DetailScaffold(
      title: 'General',
      children: [
        _DetailCard(
          children: [
            Text(
              'YouTube Music language and region',
              style: TextStyle(
                color: scheme.onSurface,
                fontFamily: 'Inter',
                fontSize: 15.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Song titles, shelves and recommendations come in this language and region.',
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontFamily: 'Inter',
                fontSize: 13,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 420;
                final hlField = TextField(
                  controller: _hlController,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Language (hl)',
                    hintText: 'en',
                  ),
                );
                final glField = TextField(
                  controller: _glController,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _save(),
                  decoration: const InputDecoration(
                    labelText: 'Region (gl)',
                    hintText: 'US',
                  ),
                );
                if (wide) {
                  return Row(
                    children: [
                      Expanded(child: hlField),
                      const SizedBox(width: 12),
                      Expanded(child: glField),
                    ],
                  );
                }
                return Column(
                  children: [hlField, const SizedBox(height: 12), glField],
                );
              },
            ),
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerLeft,
              child: AudiraPillButton(
                label: 'Save',
                style: AudiraPillStyle.light,
                onPressed: _save,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _DetailCard(
          children: const [
            _NoteText(
              'The app\'s own text is in American English. Interface languages from the desktop app are not available on mobile yet.',
            ),
          ],
        ),
      ],
    );
  }
}

class _AboutSettingsPage extends StatelessWidget {
  const _AboutSettingsPage();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return _DetailScaffold(
      title: 'About',
      children: [
        _DetailCard(
          children: [
            Row(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: const Color(0xFF0C0A0E),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0x1FFFFFFF)),
                  ),
                  alignment: Alignment.center,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.asset(
                      'assets/icon/icon.png',
                      width: 52,
                      height: 52,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Audira',
                        style: TextStyle(
                          color: scheme.onSurface,
                          fontFamily: 'Inter',
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Version 1.0.0 · GPL-3.0-only',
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
            const SizedBox(height: 14),
            const _NoteText(
              'Audira is a community-made music app based on OTOFY. It is free software under the GNU General Public License, version 3 only, '
              'and comes with no warranty.',
            ),
            const SizedBox(height: 10),
            const _NoteText(
              'Not affiliated with YouTube or Google. YouTube Music is a trademark of Google LLC.',
            ),
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerLeft,
              child: AudiraPillButton(
                label: 'Open-source licenses',
                icon: Icons.balance_rounded,
                style: AudiraPillStyle.dark,
                dense: true,
                onPressed: () {
                  showLicensePage(
                    context: context,
                    applicationName: 'Audira',
                    applicationVersion: '1.0.0',
                    applicationIcon: Padding(
                      padding: const EdgeInsets.all(8),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.asset(
                          'assets/icon/icon.png',
                          width: 56,
                          height: 56,
                        ),
                      ),
                    ),
                    applicationLegalese:
                        'Audira — a community-made music app based on OTOFY.\n'
                        'Copyright (C) 2024-2026 OTOFY contributors\n'
                        'GPL-3.0-only\n\n'
                        'Audira is not affiliated with YouTube or Google.',
                  );
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _DetailCard(
          children: const [
            _NoteText(
              'Audira uses Flutter, just_audio, flutter_inappwebview, url_launcher and other open-source packages. '
              'Their licenses are listed under Open-source licenses.',
            ),
          ],
        ),
      ],
    );
  }
}

class _InfoSettingsPage extends StatelessWidget {
  const _InfoSettingsPage({
    required this.title,
    required this.icon,
    required this.body,
  });

  final String title;
  final IconData icon;
  final String body;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return _DetailScaffold(
      title: title,
      children: [
        _DetailCard(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AudiraIconBox(
                  icon: icon,
                  size: 40,
                  iconSize: 21,
                  background: const Color(0x12FFFFFF),
                ),
                const SizedBox(width: 14),
                Expanded(child: _NoteText(body)),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        _DetailCard(
          children: [
            Text(
              'This screen is part of the desktop app. Mobile keeps the phone experience focused and adds these options as they are ported.',
              style: TextStyle(
                color: scheme.onSurfaceVariant.withValues(alpha: 0.85),
                fontFamily: 'Inter',
                fontSize: 12.5,
                height: 1.4,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
