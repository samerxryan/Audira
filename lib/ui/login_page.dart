import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../core/auth.dart';
import 'widgets/audira_ui.dart';

/// Google sign-in, like the desktop app: open Google's normal sign-in page in a
/// web view, wait until the flow lands on music.youtube.com with a signed-in
/// session cookie (SAPISID), then hand the cookies to [AppState.signInWithCookie].
///
/// Pops with the normalized Cookie header, or null when the user cancels.
class GoogleLoginPage extends StatefulWidget {
  const GoogleLoginPage({super.key});

  static const startUrl =
      'https://accounts.google.com/ServiceLogin?service=youtube&continue=https%3A%2F%2Fmusic.youtube.com%2F';

  @override
  State<GoogleLoginPage> createState() => _GoogleLoginPageState();
}

class _GoogleLoginPageState extends State<GoogleLoginPage> {
  InAppWebViewController? _web;
  bool _pageLoading = true;
  bool _harvesting = false;
  bool _onMusicSite = false;
  String? _error;

  /// A plain Chrome user agent (no "; wv" marker, which makes Google refuse
  /// embedded sign-in). WebView is Chromium on Android and WebKit on iOS, so
  /// each platform's own browser UA matches the engine.
  static String get _userAgent {
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return 'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1';
    }
    if (defaultTargetPlatform == TargetPlatform.macOS) {
      return 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.0 Safari/605.1.15';
    }
    return 'Mozilla/5.0 (Linux; Android 14; Pixel 8 Pro) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/136.0.0.0 Mobile Safari/537.36';
  }

  static bool _isMusicHome(WebUri? url) {
    if (url == null) return false;
    return url.scheme == 'https' && url.host == 'music.youtube.com';
  }

  @override
  void dispose() {
    unawaited(clearWebViewCookies());
    super.dispose();
  }

  void _handleUrl(WebUri? url) {
    if (!_isMusicHome(url)) return;
    if (!_onMusicSite && mounted) setState(() => _onMusicSite = true);
    unawaited(_tryHarvest());
  }

  Future<void> _tryHarvest() async {
    if (_harvesting || !mounted) return;
    _harvesting = true;
    try {
      final cookies = <String, String>{};
      final manager = CookieManager.instance();
      for (final url in [
        WebUri('https://music.youtube.com/'),
        WebUri('https://www.youtube.com/'),
      ]) {
        List<Cookie> list;
        try {
          list = await manager.getCookies(url: url);
        } catch (_) {
          continue;
        }
        for (final c in list) {
          final name = c.name;
          final value = c.value;
          if (name.isEmpty || value.isEmpty) continue;
          cookies.putIfAbsent(name, () => value);
        }
      }
      if (cookies.isEmpty) return;
      if (!cookies.containsKey('SAPISID') &&
          !cookies.containsKey('__Secure-3PAPISID')) {
        // Landed on YouTube Music while still signed out; wait for the sign-in
        // flow to finish and come back with the session cookie.
        return;
      }
      final header = normalizeCookie(
        cookies.entries.map((e) => '${e.key}=${e.value}').join('; '),
      );
      if (!hasAuthCookie(header)) return;
      await clearWebViewCookies();
      if (!mounted) return;
      Navigator.of(context).pop(header);
    } finally {
      _harvesting = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: const Color(0xFF0E0C12),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              height: 56,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: const BoxDecoration(
                color: Color(0xFF15121A),
                border: Border(bottom: BorderSide(color: Color(0x14FFFFFF))),
              ),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    tooltip: 'Cancel sign-in',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      'Sign in with Google',
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontFamily: 'Inter',
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.refresh_rounded),
                    tooltip: 'Reload page',
                    onPressed: () => _web?.reload(),
                  ),
                ],
              ),
            ),
            if (_pageLoading) const LinearProgressIndicator(minHeight: 2),
            Expanded(
              child: Stack(
                children: [
                  InAppWebView(
                    initialUrlRequest: URLRequest(
                      url: WebUri(GoogleLoginPage.startUrl),
                    ),
                    initialSettings: InAppWebViewSettings(
                      userAgent: _userAgent,
                      javaScriptEnabled: true,
                      domStorageEnabled: true,
                      databaseEnabled: true,
                      thirdPartyCookiesEnabled: true,
                      cacheEnabled: true,
                      supportZoom: true,
                      transparentBackground: false,
                      allowsBackForwardNavigationGestures: true,
                      mediaPlaybackRequiresUserGesture: false,
                      useShouldOverrideUrlLoading: false,
                      useOnLoadResource: false,
                      clearCache: false,
                    ),
                    onWebViewCreated: (controller) {
                      _web = controller;
                    },
                    onLoadStart: (controller, url) {
                      if (!mounted) return;
                      setState(() {
                        _pageLoading = true;
                        _error = null;
                      });
                    },
                    onLoadStop: (controller, url) {
                      if (!mounted) return;
                      setState(() => _pageLoading = false);
                      _handleUrl(url);
                    },
                    onUpdateVisitedHistory: (controller, url, isReload) {
                      _handleUrl(url);
                    },
                    onReceivedError: (controller, request, error) {
                      if (!mounted) return;
                      if (!(request.isForMainFrame ?? false)) return;
                      setState(() {
                        _pageLoading = false;
                        _error = error.description.isEmpty
                            ? 'Could not load the sign-in page.'
                            : error.description;
                      });
                    },
                    onConsoleMessage: (controller, message) {
                      // Keep page diagnostics out of the UI; they can quote account data.
                    },
                  ),
                  if (_error != null)
                    Positioned(
                      left: 16,
                      right: 16,
                      top: 16,
                      child: Material(
                        color: const Color(0xFF2A1B1F),
                        borderRadius: BorderRadius.circular(14),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.cloud_off_rounded,
                                size: 20,
                                color: Color(0xFFFF8A98),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  '$_error Check your connection and try again.',
                                  style: const TextStyle(
                                    color: Color(0xFFF2F0F5),
                                    fontFamily: 'Inter',
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              AudiraPillButton(
                                label: 'Retry',
                                style: AudiraPillStyle.dark,
                                dense: true,
                                onPressed: () {
                                  setState(() => _error = null);
                                  _web?.reload();
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  if (_onMusicSite)
                    Positioned(
                      left: 16,
                      right: 16,
                      bottom: 16,
                      child: IgnorePointer(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xE626222A),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0x1FFFFFFF)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Flexible(
                                child: Text(
                                  'Finish signing in to continue. This window closes by itself once you are signed in.',
                                  style: const TextStyle(
                                    color: Color(0xFFF2F0F5),
                                    fontFamily: 'Inter',
                                    fontSize: 12.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Forgets every cookie the sign-in web view holds, so the next sign-in starts
/// fresh (and signing out really signs out).
Future<void> clearWebViewCookies() async {
  try {
    await CookieManager.instance().deleteAllCookies();
  } catch (_) {
    // No web view platform (widget tests) or already gone.
  }
}
