import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../platform/web_pwa.dart';
import '../themes/game_theme.dart';
import 'game_widgets.dart';

/// Sleek 1-tap "Install App (Full Screen)" banner for Mobile Web guests
/// (Android Chrome native prompt + tailored guides for iPhone Safari,
/// iPhone Chrome, and Android Chrome over local LAN HTTP).
class PwaInstallBanner extends StatefulWidget {
  const PwaInstallBanner({super.key});

  @override
  State<PwaInstallBanner> createState() => _PwaInstallBannerState();
}

class _PwaInstallBannerState extends State<PwaInstallBanner> {
  late final WebPwaController _pwa;
  StreamSubscription<void>? _sub;
  bool _dismissed = false;

  @override
  void initState() {
    super.initState();
    _pwa = createWebPwaController();
    _sub = _pwa.onChanged.listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _pwa.dispose();
    super.dispose();
  }

  bool get _shouldShow {
    if (!kIsWeb || _dismissed) return false;
    final kind = _pwa.platformKind;
    return kind == PwaPlatformKind.androidPrompt ||
        kind == PwaPlatformKind.androidManual ||
        kind == PwaPlatformKind.iosSafari ||
        kind == PwaPlatformKind.iosChrome;
  }

  Future<void> _onInstallTap() async {
    if (_pwa.hasNativePrompt) {
      final accepted = await _pwa.promptInstall();
      if (accepted && mounted) {
        setState(() => _dismissed = true);
      }
      return;
    }
    if (!mounted) return;
    final kind = _pwa.platformKind;
    final String title;
    final String steps;
    switch (kind) {
      case PwaPlatformKind.iosSafari:
        title = 'Install on iPhone (Safari)';
        steps = '1. Tap the Share button (⬆️) at the bottom of Safari.\n\n'
            '2. Scroll down and tap "Add to Home Screen".\n\n'
            '3. Tap "Add" — Thulla Master will launch Full-Screen with no address bar!';
      case PwaPlatformKind.iosChrome:
        title = 'Install on iPhone (Chrome)';
        steps = '1. Tap the Share icon (⬆️) in the top-right address bar of Chrome.\n\n'
            '2. Tap "Add to Home Screen".\n\n'
            '3. Tap "Add" — open it from your Home Screen to play Full-Screen!';
      default:
        title = 'Install on Android Chrome';
        steps = '1. Tap the Menu icon (⋮) in the top-right corner of Chrome.\n\n'
            '2. Tap "Add to Home screen" or "Install app".\n\n'
            '3. Launch Thulla Master from your Home Screen for full-screen gameplay!';
    }

    showDialog<void>(
      context: context,
      builder: (ctx) => CartoonDialogFrame(
        title: title,
        onClose: () => Navigator.of(ctx).pop(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.install_mobile,
              color: GameColors.goldTop,
              size: 42,
            ),
            const SizedBox(height: 10),
            Text(
              steps,
              textAlign: TextAlign.left,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 14),
            GlossyGameButton(
              label: 'Got It!',
              style: GlossyButtonStyle.green,
              height: 40,
              minWidth: 140,
              onPressed: () => Navigator.of(ctx).pop(),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_shouldShow) return const SizedBox.shrink();
    final isIos = _pwa.platformKind == PwaPlatformKind.iosSafari ||
        _pwa.platformKind == PwaPlatformKind.iosChrome;
    final subtitle = _pwa.hasNativePrompt
        ? '1-Tap Install for Full-Screen gameplay'
        : (isIos
            ? 'Add to iPhone Home Screen for Full-Screen'
            : 'Add to Home Screen — Hide Address Bar');

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1A5FB4), Color(0xFF0E3A7A)],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: GameColors.goldMid, width: 2),
        boxShadow: const [
          BoxShadow(color: Colors.black38, blurRadius: 6, offset: Offset(0, 2)),
        ],
      ),
      child: Row(
        children: [
          const Icon(Icons.install_mobile, color: GameColors.goldTop, size: 22),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Play Full-Screen!',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 12,
                    color: GameColors.turnGlow,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          GlossyGameButton(
            label: 'Install App',
            style: GlossyButtonStyle.green,
            height: 32,
            minWidth: 96,
            fontSize: 12,
            onPressed: _onInstallTap,
          ),
          const SizedBox(width: 4),
          GestureDetector(
            onTap: () => setState(() => _dismissed = true),
            child: const Padding(
              padding: EdgeInsets.all(4),
              child: Icon(Icons.close, color: Colors.white70, size: 18),
            ),
          ),
        ],
      ),
    );
  }
}
