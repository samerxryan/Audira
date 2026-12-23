import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../state/app_state.dart';
import 'login_page.dart';
import 'widgets/audira_ui.dart';
import 'widgets/mini_player.dart';

/// Account page: Google sign-in and the signed-in account card.
class AccountPage extends StatefulWidget {
  const AccountPage({super.key});

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  bool _busyGoogle = false;
  bool _busySignOut = false;

  String _friendly(Object e) {
    return e
        .toString()
        .replaceFirst('FormatException: ', '')
        .replaceFirst('Bad state: ', '')
        .replaceFirst('Exception: ', '');
  }

  Future<void> _signInWithGoogle() async {
    if (_busyGoogle) return;
    final state = AppScope.read(context);
    final cookie = await Navigator.of(
      context,
    ).push<String>(MaterialPageRoute(builder: (_) => const GoogleLoginPage()));
    if (!mounted) return;
    if (cookie == null || cookie.isEmpty) return;
    setState(() => _busyGoogle = true);
    try {
      await state.signInWithCookie(cookie);
      await clearWebViewCookies();
    } catch (e) {
      state.showError(_friendly(e));
    } finally {
      if (mounted) setState(() => _busyGoogle = false);
    }
  }

  Future<void> _signOut() async {
    if (_busySignOut) return;
    final state = AppScope.read(context);
    setState(() => _busySignOut = true);
    try {
      await state.signOut();
      await clearWebViewCookies();
    } finally {
      if (mounted) setState(() => _busySignOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final signedIn = state.api.signedIn;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final card = dark ? AudiraColors.darkCard : AudiraColors.lightCard;
    final border = dark ? const Color(0x0DFFFFFF) : const Color(0x0F000000);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AudiraBackground(
        child: SafeArea(
          child: Column(
            children: [
              const AudiraPageHeader(
                title: 'Account',
                showBack: true,
                showClose: true,
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: card,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: border),
                      ),
                      child: signedIn
                          ? _signedInCard(context, state)
                          : _signedOutCard(context),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: const AudiraMiniPlayerHost(),
    );
  }

  Widget _signedInCard(BuildContext context, AppState state) {
    final scheme = Theme.of(context).colorScheme;
    final name = (state.accountName ?? '').trim().isEmpty
        ? 'YouTube Music'
        : state.accountName!.trim();
    final photo = state.accountPhoto;
    final avatar = ClipOval(
      child: Container(
        width: 56,
        height: 56,
        color: const Color(0x1FFFFFFF),
        alignment: Alignment.center,
        child: photo != null && photo.isNotEmpty
            ? Image.network(
                photo,
                width: 56,
                height: 56,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => _avatarFallback(name, scheme),
              )
            : _avatarFallback(name, scheme),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            avatar,
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontFamily: 'Inter',
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Signed in with Google. Your home feed, library and likes come from this account.',
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontFamily: 'Inter',
                      fontSize: 13.2,
                      height: 1.38,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (state.accountLoading) ...[
          const SizedBox(height: 14),
          const LinearProgressIndicator(minHeight: 2),
        ],
        const SizedBox(height: 16),
        AudiraPillButton(
          label: 'Sign out',
          icon: Icons.logout_rounded,
          style: AudiraPillStyle.dark,
          busy: _busySignOut,
          expand: true,
          onPressed: _signOut,
        ),
      ],
    );
  }

  Widget _avatarFallback(String name, ColorScheme scheme) {
    final letter = name.trim().isEmpty
        ? '?'
        : name.trim().characters.first.toUpperCase();
    return Text(
      letter,
      style: TextStyle(
        color: scheme.onSurface,
        fontFamily: 'Inter',
        fontSize: 22,
        fontWeight: FontWeight.w700,
      ),
    );
  }

  Widget _signedOutCard(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Not signed in',
          style: TextStyle(
            color: scheme.onSurface,
            fontFamily: 'Inter',
            fontSize: 16.5,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.1,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Sign in to get your home feed, library and likes.',
          style: TextStyle(
            color: scheme.onSurfaceVariant,
            fontFamily: 'Inter',
            fontSize: 13.2,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 16),
        AudiraPillButton(
          label: 'Sign in with Google',
          icon: Icons.account_circle_outlined,
          style: AudiraPillStyle.light,
          busy: _busyGoogle,
          expand: true,
          onPressed: _busyGoogle ? null : _signInWithGoogle,
        ),
      ],
    );
  }
}
