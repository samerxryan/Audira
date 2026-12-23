import 'package:flutter/material.dart' hide Chip;

import '../core/models.dart' hide HomePage;
import '../core/models.dart' as m show HomePage;
import '../state/app_state.dart';
import 'widgets/audira_ui.dart';
import 'widgets/shelf_section.dart';
import 'widgets/states.dart';

class HomeTab extends StatefulWidget {
  const HomeTab({super.key});

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  m.HomePage? _data;
  Object? _error;
  bool _loading = true;
  bool _loadingMore = false;
  String? _params;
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

  Future<void> _load({String? params}) async {
    setState(() {
      _loading = true;
      _error = null;
      _params = params;
    });
    try {
      final page = await AppScope.read(context).api.home(params: params);
      if (!mounted) return;
      setState(() {
        _data = page;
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

  Future<void> _loadMore() async {
    final data = _data;
    if (data == null || data.continuation == null || _loadingMore) return;
    setState(() => _loadingMore = true);
    try {
      final more = await AppScope.read(
        context,
      ).api.homeMore(data.continuation!);
      if (!mounted) return;
      setState(() {
        _data = data.copyWith(
          shelves: [...data.shelves, ...more.shelves],
          continuation: more.continuation,
          clearContinuation: more.continuation == null,
        );
        _loadingMore = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingMore = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final shelves = data?.shelves ?? const <Shelf>[];
    final chips = data?.chips ?? const <Chip>[];
    return RefreshIndicator(
      onRefresh: () => _load(params: _params),
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          if (_loading)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: LoadingState(message: 'Loading your music...'),
            )
          else if (_error != null)
            SliverFillRemaining(
              hasScrollBody: false,
              child: ErrorState(
                message: _error.toString().replaceFirst('Exception: ', ''),
                onRetry: () => _load(params: _params),
              ),
            )
          else ...[
            const SliverToBoxAdapter(child: SizedBox(height: 6)),
            if (chips.isNotEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final chip in chips)
                        AudiraChip(
                          label: chip.title,
                          selected: chip.selected,
                          onTap: () => _load(params: chip.params),
                        ),
                    ],
                  ),
                ),
              ),
            if (shelves.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyState(
                  icon: Icons.home_outlined,
                  title: 'Nothing to show yet',
                  subtitle:
                      'Pull down to refresh, or sign in to see your own mixes, playlists, and likes.',
                ),
              )
            else
              ...shelves.map(
                (s) => SliverToBoxAdapter(child: AudiraShelfSection(shelf: s)),
              ),
            if (data?.continuation != null)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 22, 16, 8),
                  child: Center(
                    child: AudiraPillButton(
                      label: 'Load more',
                      style: AudiraPillStyle.dark,
                      busy: _loadingMore,
                      onPressed: _loadingMore ? null : _loadMore,
                    ),
                  ),
                ),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 28)),
          ],
        ],
      ),
    );
  }
}
