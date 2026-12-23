import 'package:flutter/material.dart';

import '../core/models.dart';
import '../state/app_state.dart';
import 'widgets/audira_ui.dart';
import 'widgets/mini_player.dart';
import 'widgets/shelf_section.dart';
import 'widgets/states.dart';

class MoodPageView extends StatefulWidget {
  const MoodPageView({super.key, required this.params, required this.title});
  final String params;
  final String title;

  @override
  State<MoodPageView> createState() => _MoodPageViewState();
}

class _MoodPageViewState extends State<MoodPageView> {
  MoodPage? _page;
  Object? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await AppScope.read(context).api.mood(widget.params);
      if (!mounted) return;
      setState(() {
        _page = page;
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

  @override
  Widget build(BuildContext context) {
    final title = (_page?.title.trim().isNotEmpty ?? false)
        ? _page!.title.trim()
        : widget.title;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AudiraBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              AudiraPageHeader(
                title: title,
                showBack: true,
                showClose: false,
                trailing: IconButton(
                  icon: const Icon(Icons.refresh_rounded, size: 22),
                  tooltip: 'Refresh',
                  onPressed: _load,
                ),
              ),
              Expanded(
                child: _loading
                    ? const LoadingState()
                    : _error != null || _page == null
                    ? ErrorState(
                        message:
                            _error?.toString().replaceFirst(
                              'Exception: ',
                              '',
                            ) ??
                            'Could not load this page.',
                        onRetry: _load,
                      )
                    : _page!.shelves.isEmpty
                    ? const EmptyState(
                        icon: Icons.music_note_rounded,
                        title: 'No songs here yet',
                        subtitle: 'Try another mood or genre.',
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.only(bottom: 28),
                        itemCount: _page!.shelves.length,
                        itemBuilder: (context, i) {
                          final shelf = _page!.shelves[i];
                          return AudiraShelfSection(
                            shelf: shelf,
                            topPadding: i == 0 ? 6 : 24,
                          );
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
}
