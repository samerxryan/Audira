import 'package:flutter/material.dart';

import '../core/models.dart' show BrowseCard;
import '../core/theme.dart';
import '../state/app_state.dart';
import 'account_page.dart';
import 'explore_page.dart';
import 'downloads_page.dart';
import 'home_page.dart';
import 'library_page.dart';
import 'liked_songs_page.dart';
import 'navigation.dart';
import 'search_page.dart';
import 'settings_page.dart';
import 'widgets/audira_ui.dart';
import 'widgets/artwork.dart';
import 'widgets/mini_player.dart';

/// The main app frame, styled after the desktop app: near-black canvas with the
/// warm glow, a top bar (menu, logo, search, account), the selected tab, a
/// slide-out drawer with navigation and playlists, and the player bar.
class ShellPage extends StatefulWidget {
  const ShellPage({super.key});

  @override
  State<ShellPage> createState() => _ShellPageState();
}

class _ShellPageState extends State<ShellPage> {
  int _index = 0;
  final Set<int> _visitedTabs = {0};
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  void _select(int index) {
    Navigator.of(context).pop();
    if (index != _index) {
      setState(() {
        _index = index;
        _visitedTabs.add(index);
      });
    }
  }

  void _selectBottom(int index) {
    if (index != _index) {
      setState(() {
        _index = index;
        _visitedTabs.add(index);
      });
    }
  }

  void _openBottomSearch() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const SearchPage()));
  }

  void _openBottomDownloads() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const DownloadsPage()));
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    const pages = [HomeTab(), ExplorePage(), LibraryPage()];
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: Colors.transparent,
      drawerScrimColor: const Color(0x99000000),
      drawer: _AudiraDrawer(index: _index, onSelect: _select),
      body: AudiraBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _TopBar(onMenu: () => _scaffoldKey.currentState?.openDrawer()),
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    for (var index = 0; index < pages.length; index++)
                      if (_visitedTabs.contains(index))
                        AnimatedOpacity(
                          key: ValueKey(index),
                          opacity: _index == index ? 1 : 0,
                          duration: const Duration(milliseconds: 180),
                          curve: Curves.easeOut,
                          child: IgnorePointer(
                            ignoring: _index != index,
                            child: TickerMode(
                              enabled: _index == index,
                              child: RepaintBoundary(child: pages[index]),
                            ),
                          ),
                        ),
                  ],
                ),
              ),
              AnimatedBuilder(
                animation: state.player,
                builder: (context, _) {
                  final track = state.player.current;
                  if (track == null) {
                    return SizedBox(
                      height: MediaQuery.paddingOf(context).bottom,
                    );
                  }
                  return AudiraMiniPlayerBar(track: track);
                },
              ),
              _AudiraBottomNavigation(
                selectedIndex: _index,
                onHome: () => _selectBottom(0),
                onExplore: () => _selectBottom(1),
                onSearch: _openBottomSearch,
                onLibrary: () => _selectBottom(2),
                onDownloads: _openBottomDownloads,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AudiraBottomNavigation extends StatelessWidget {
  const _AudiraBottomNavigation({
    required this.selectedIndex,
    required this.onHome,
    required this.onExplore,
    required this.onSearch,
    required this.onLibrary,
    required this.onDownloads,
  });

  final int selectedIndex;
  final VoidCallback onHome;
  final VoidCallback onExplore;
  final VoidCallback onSearch;
  final VoidCallback onLibrary;
  final VoidCallback onDownloads;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    final selectedColor = dark
        ? AudiraColors.darkAccent
        : AudiraColors.lightAccent;
    return Container(
      decoration: BoxDecoration(
        color: dark ? const Color(0xF5100E13) : AudiraColors.lightSurface,
        border: Border(
          top: BorderSide(
            color: dark ? const Color(0x20FFFFFF) : const Color(0x14000000),
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 60,
          child: Row(
            children: [
              _BottomNavItem(
                icon: Icons.home_outlined,
                selectedIcon: Icons.home_rounded,
                label: 'Home',
                selected: selectedIndex == 0,
                color: selectedColor,
                muted: scheme.onSurfaceVariant,
                onTap: onHome,
              ),
              _BottomNavItem(
                icon: Icons.explore_outlined,
                selectedIcon: Icons.explore_rounded,
                label: 'Explore',
                selected: selectedIndex == 1,
                color: selectedColor,
                muted: scheme.onSurfaceVariant,
                onTap: onExplore,
              ),
              _BottomNavItem(
                icon: Icons.search_rounded,
                selectedIcon: Icons.search_rounded,
                label: 'Search',
                selected: false,
                color: selectedColor,
                muted: scheme.onSurfaceVariant,
                onTap: onSearch,
              ),
              _BottomNavItem(
                icon: Icons.library_music_outlined,
                selectedIcon: Icons.library_music_rounded,
                label: 'Library',
                selected: selectedIndex == 2,
                color: selectedColor,
                muted: scheme.onSurfaceVariant,
                onTap: onLibrary,
              ),
              _BottomNavItem(
                icon: Icons.download_for_offline_outlined,
                selectedIcon: Icons.download_for_offline_rounded,
                label: 'Downloads',
                selected: false,
                color: selectedColor,
                muted: scheme.onSurfaceVariant,
                onTap: onDownloads,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomNavItem extends StatelessWidget {
  const _BottomNavItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.selected,
    required this.color,
    required this.muted,
    required this.onTap,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final bool selected;
  final Color color;
  final Color muted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final foreground = selected ? color : muted;
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: InkResponse(
          onTap: onTap,
          radius: 34,
          child: SizedBox.expand(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedScale(
                  scale: selected ? 1.08 : 1,
                  duration: const Duration(milliseconds: 140),
                  curve: Curves.easeOut,
                  child: Icon(
                    selected ? selectedIcon : icon,
                    size: 23,
                    color: foreground,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: foreground,
                    fontFamily: 'Inter',
                    fontSize: 10.5,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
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

// ---------------------------------------------------------------------------
// Top bar

class _TopBar extends StatelessWidget {
  const _TopBar({required this.onMenu});

  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      height: 58,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(2, 4, 10, 4),
        child: Row(
          children: [
            IconButton(
              icon: const Icon(Icons.menu_rounded, size: 26),
              onPressed: onMenu,
              tooltip: 'Menu',
            ),
            Semantics(
              label: 'Audira',
              image: true,
              child: Image.asset(
                'assets/icon/mark.png',
                height: 26,
                color: scheme.onSurface,
                excludeFromSemantics: true,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _SearchPill(
                hint: MediaQuery.sizeOf(context).width < 380
                    ? 'Search songs, ...'
                    : 'Search songs, albums, artists',
              ),
            ),
            const SizedBox(width: 8),
            _AccountButton(photo: state.accountPhoto, dark: dark),
          ],
        ),
      ),
    );
  }
}

class _SearchPill extends StatelessWidget {
  const _SearchPill({required this.hint});

  final String hint;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: dark ? const Color(0x14FFFFFF) : const Color(0x0F000000),
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const SearchPage())),
        child: SizedBox(
          height: 44,
          child: Row(
            children: [
              const SizedBox(width: 12),
              Icon(
                Icons.search_rounded,
                size: 20,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  hint,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant.withValues(alpha: 0.92),
                    fontFamily: 'Inter',
                    fontSize: 13.2,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ),
              const SizedBox(width: 12),
            ],
          ),
        ),
      ),
    );
  }
}

class _AccountButton extends StatelessWidget {
  const _AccountButton({required this.photo, required this.dark});

  final String? photo;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fallback = Icon(
      Icons.account_circle_outlined,
      size: 23,
      color: scheme.onSurface.withValues(alpha: 0.9),
    );
    return Tooltip(
      message: 'Account',
      child: Material(
        color: dark ? const Color(0x14FFFFFF) : const Color(0x0F000000),
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => openAccount(context),
          child: SizedBox(
            width: 42,
            height: 42,
            child: Center(
              child: photo != null && photo!.isNotEmpty
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.network(
                        photo!,
                        width: 28,
                        height: 28,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => fallback,
                      ),
                    )
                  : fallback,
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Drawer / sidebar

class _AudiraDrawer extends StatefulWidget {
  const _AudiraDrawer({required this.index, required this.onSelect});

  final int index;
  final ValueChanged<int> onSelect;

  @override
  State<_AudiraDrawer> createState() => _AudiraDrawerState();
}

class _AudiraDrawerState extends State<_AudiraDrawer> {
  List<BrowseCard>? _playlists;
  bool _loading = false;
  Object? _error;
  int _seenVersion = -1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = AppScope.of(context);
    if (_seenVersion != state.dataVersion) {
      _seenVersion = state.dataVersion;
      _load();
    }
  }

  Future<void> _load() async {
    final state = AppScope.read(context);
    if (!state.api.signedIn) {
      setState(() {
        _playlists = const [];
        _loading = false;
        _error = null;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final lists = await state.api.savedPlaylists();
      if (!mounted) return;
      setState(() {
        _playlists = lists;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  void _go(Widget page) {
    final navigator = Navigator.of(context);
    navigator.pop();
    navigator.push(MaterialPageRoute(builder: (_) => page));
  }

  void _notAvailable(String message) {
    Navigator.of(context).pop();
    AppScope.read(context).showMessage(message);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final signedIn = state.api.signedIn;
    final width = (MediaQuery.sizeOf(context).width * 0.82).clamp(280.0, 316.0);
    final line = dark ? const Color(0x14FFFFFF) : const Color(0x14000000);
    return Drawer(
      width: width,
      backgroundColor: dark
          ? const Color(0xF5100E13)
          : AudiraColors.lightSurface,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              child: Semantics(
                label: 'Audira',
                header: true,
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.asset(
                        'assets/icon/icon.png',
                        width: 34,
                        height: 34,
                        excludeFromSemantics: true,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Image.asset(
                      'assets/icon/logo.png',
                      height: 23,
                      color: scheme.onSurface,
                      excludeFromSemantics: true,
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Column(
                children: [
                  _DrawerNavRow(
                    icon: Icons.home_outlined,
                    selectedIcon: Icons.home_rounded,
                    label: 'Home',
                    selected: widget.index == 0,
                    onTap: () => widget.onSelect(0),
                  ),
                  _DrawerNavRow(
                    icon: Icons.explore_outlined,
                    label: 'Explore',
                    selected: widget.index == 1,
                    onTap: () => widget.onSelect(1),
                  ),
                  _DrawerNavRow(
                    icon: Icons.library_music_outlined,
                    label: 'Library',
                    selected: widget.index == 2,
                    onTap: () => widget.onSelect(2),
                  ),
                  _DrawerNavRow(
                    icon: Icons.download_for_offline_outlined,
                    label: 'Downloads',
                    onTap: () => _go(const DownloadsPage()),
                  ),
                  _DrawerNavRow(
                    icon: Icons.people_outline_rounded,
                    label: 'Listen together',
                    onTap: () => _notAvailable(
                      "Listen together isn't available on mobile yet.",
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              child: Container(height: 1, color: line),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 6, 2),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'PLAYLISTS',
                      style: TextStyle(
                        color: scheme.onSurfaceVariant.withValues(alpha: 0.88),
                        fontFamily: 'Inter',
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.add_rounded, size: 22),
                    color: scheme.onSurfaceVariant,
                    onPressed: () => _notAvailable(
                      "Creating playlists isn't available on mobile yet.",
                    ),
                    tooltip: 'New playlist',
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
                children: [
                  _LikedMusicRow(
                    onTap: () {
                      if (!signedIn) {
                        _go(const AccountPage());
                        return;
                      }
                      _go(const LikedSongsPage());
                    },
                  ),
                  if (!signedIn)
                    _SignInPromptRow(onTap: () => _go(const AccountPage()))
                  else
                    ..._playlistRows(context),
                ],
              ),
            ),
            Container(height: 1, color: line),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
              child: _DrawerNavRow(
                icon: Icons.settings_outlined,
                label: 'Settings',
                onTap: () => _go(const SettingsPage()),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _playlistRows(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final lists = _playlists;
    if (lists == null) {
      return [
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 14, 10, 6),
          child: _loading
              ? const LinearProgressIndicator(minHeight: 2)
              : const SizedBox(height: 2),
        ),
      ];
    }
    if (_error != null && lists.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  "Couldn't load your playlists",
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontFamily: 'Inter',
                    fontSize: 12.5,
                  ),
                ),
              ),
              TextButton(
                onPressed: _load,
                style: TextButton.styleFrom(
                  minimumSize: const Size(44, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  foregroundColor: scheme.primary,
                ),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      ];
    }
    if (lists.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
          child: Text(
            'No saved playlists yet.',
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontFamily: 'Inter',
              fontSize: 12.5,
            ),
          ),
        ),
      ];
    }
    return [
      for (final card in lists)
        _PlaylistRow(
          card: card,
          onTap: () {
            final navigator = Navigator.of(context);
            navigator.pop();
            openTarget(context, card.target);
          },
        ),
      if (_loading)
        const Padding(
          padding: EdgeInsets.fromLTRB(10, 8, 10, 4),
          child: LinearProgressIndicator(minHeight: 2),
        ),
    ];
  }
}

class _DrawerNavRow extends StatelessWidget {
  const _DrawerNavRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.selectedIcon,
    this.selected = false,
  });

  final IconData icon;
  final IconData? selectedIcon;
  final String label;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final fg = selected
        ? scheme.onSurface
        : scheme.onSurface.withValues(alpha: 0.86);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Material(
        color: selected
            ? (dark ? const Color(0x17FFFFFF) : const Color(0x0F000000))
            : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 46,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  Icon(
                    selected ? (selectedIcon ?? icon) : icon,
                    size: 22,
                    color: fg,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: fg,
                        fontFamily: 'Inter',
                        fontSize: 15,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        letterSpacing: -0.1,
                      ),
                    ),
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

class _LikedMusicRow extends StatelessWidget {
  const _LikedMusicRow({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFFB15CFF), Color(0xFFE84C9B)],
                    ),
                  ),
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.thumb_up_rounded,
                    size: 20,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Liked Music',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: scheme.onSurface,
                          fontFamily: 'Inter',
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.1,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Auto playlist',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontFamily: 'Inter',
                          fontSize: 12.2,
                        ),
                      ),
                    ],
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

class _SignInPromptRow extends StatelessWidget {
  const _SignInPromptRow({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                children: [
                  Icon(
                    Icons.person_add_alt_rounded,
                    size: 19,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Sign in to see your playlists',
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontFamily: 'Inter',
                        fontSize: 12.8,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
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

class _PlaylistRow extends StatelessWidget {
  const _PlaylistRow({required this.card, required this.onTap});

  final BrowseCard card;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 50),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Row(
                children: [
                  Artwork(
                    thumbs: card.thumbs,
                    size: 36,
                    borderRadius: 8,
                    icon: card.round
                        ? Icons.person_rounded
                        : Icons.queue_music_rounded,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      card.title.isEmpty ? 'Playlist' : card.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: scheme.onSurface.withValues(alpha: 0.92),
                        fontFamily: 'Inter',
                        fontSize: 13.8,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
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
