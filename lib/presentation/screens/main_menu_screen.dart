import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../app/app_controller.dart';
import '../../game_engine/game_engine.dart';
import '../../main.dart' show appRouteObserver;
import '../../platform/web_fullscreen.dart';
import '../themes/game_theme.dart';
import '../widgets/game_widgets.dart';
import '../widgets/pwa_install_banner.dart';
import 'create_room_screen.dart';
import 'how_to_play_screen.dart';
import 'join_room_screen.dart';
import 'lobby_screen.dart';
import 'match_history_screen.dart';
import 'online_room_screen.dart';
import 'play_with_bots_screen.dart';
import 'profile_screen.dart';
import 'qr_scanner_screen.dart';
import 'settings_screen.dart';

class MainMenuScreen extends StatefulWidget {
  const MainMenuScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<MainMenuScreen> createState() => _MainMenuScreenState();
}

class _MainMenuScreenState extends State<MainMenuScreen> with RouteAware {
  late final WebFullscreenController _fullscreen;
  StreamSubscription<bool>? _fsSub;
  bool _isFullscreen = false;

  @override
  void initState() {
    super.initState();
    _fullscreen = createWebFullscreenController();
    _isFullscreen = _fullscreen.isFullscreen;
    _fsSub = _fullscreen.onFullscreenChange.listen((fs) {
      if (mounted) setState(() => _isFullscreen = fs);
    });
    widget.controller.addListener(_onUpdate);
    widget.controller.audio.addListener(_onUpdate);
    widget.controller.audio.playBgm('bgm_lobby.mp3');
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != null) {
      appRouteObserver.subscribe(this, route);
    }
  }

  @override
  void didPopNext() {
    // Returned to Home screen from any sub-screen: ensure lobby BGM resumes cleanly
    widget.controller.audio.playBgm('bgm_lobby.mp3');
  }

  void _onUpdate() {
    if (mounted) setState(() {});
  }

  Future<void> _handleFullscreenTap() async {
    widget.controller.audio.playButtonClick();
    if (_fullscreen.isSupported) {
      await _fullscreen.toggleFullscreen();
      if (mounted) setState(() => _isFullscreen = _fullscreen.isFullscreen);
      return;
    }
    if (!mounted) return;
    showDialog<void>(
      context: context,
      builder: (ctx) => CartoonDialogFrame(
        title: 'Full-Screen Mode',
        onClose: () => Navigator.of(ctx).pop(),
        child: const Text(
          'Your browser restricts programmatic fullscreen.\n\n'
          'For full-screen play without the address bar:\n'
          '• Chrome / Edge: Tap menu (⋮) → "Add to Home screen" or "Install App".\n'
          '• iPhone Safari: Tap Share (↑) → "Add to Home Screen".\n\n'
          'Then launch Thulla Master from your home screen!',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, height: 1.4),
        ),
      ),
    );
  }

  @override
  void dispose() {
    appRouteObserver.unsubscribe(this);
    _fsSub?.cancel();
    _fullscreen.dispose();
    widget.controller.removeListener(_onUpdate);
    widget.controller.audio.removeListener(_onUpdate);
    super.dispose();
  }

  Future<void> _resumeSavedSession() async {
    final saved = widget.controller.storage.savedSession;
    if (saved == null) return;
    widget.controller.audio.playButtonClick();
    await widget.controller.joinRoom(
      wsUrl: saved.wsUrl,
      roomCode: saved.roomCode,
      existingSessionToken: saved.sessionToken,
    );
    if (!mounted) return;
    if (widget.controller.client.isConnected) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => LobbyScreen(controller: widget.controller),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.controller.client.lastError ??
                'Could not reconnect to previous room.',
          ),
        ),
      );
    }
  }

  Future<void> _restoreHostMatch() async {
    final snap = widget.controller.storage.hostSnapshot;
    if (snap == null) return;
    widget.controller.audio.playButtonClick();
    try {
      final cfg = RuleConfig.fromJson(snap['config'] as Map<String, dynamic>);
      await widget.controller.createAndHostRoom(
        config: cfg,
        restoreSnapshot: snap,
      );
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => LobbyScreen(controller: widget.controller),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to restore host match: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = widget.controller.storage.profile;
    final savedSession = widget.controller.storage.savedSession;
    final hostSnap = widget.controller.storage.hostSnapshot;
    final size = MediaQuery.of(context).size;
    final isWide = size.width > 640;

    return Scaffold(
      body: CheckeredBlueBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            child: Column(
              children: [
                const PwaInstallBanner(),
                // Top Bar: Player Profile Pill + Settings & History Icons
                Row(
                  children: [
                    GestureDetector(
                      onTap: () {
                        widget.controller.audio.playButtonClick();
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                ProfileScreen(controller: widget.controller),
                          ),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: GameColors.dialogHeader,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: GameColors.strokeBlack,
                            width: 2.5,
                          ),
                          boxShadow: const [
                            BoxShadow(color: Colors.black38, blurRadius: 6),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            PlayerAvatarFrame(
                              avatarId: profile.avatarId,
                              size: 42,
                            ),
                            const SizedBox(width: 10),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                OutlinedGameText(
                                  profile.nickname,
                                  fontSize: 16,
                                  strokeWidth: 2.2,
                                ),
                                const Text(
                                  'Tap to edit profile',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.white70,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(width: 6),
                          ],
                        ),
                      ),
                    ),
                    const Spacer(),
                    if (kIsWeb && widget.controller.audio.webAutoplayBlocked)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: GlossyGameButton(
                          label: 'Music On',
                          icon: Icons.volume_up,
                          style: GlossyButtonStyle.gold,
                          height: 38,
                          minWidth: 108,
                          fontSize: 13,
                          onPressed: () =>
                              widget.controller.audio.unlockWebAudio(),
                        ),
                      ),
                    if (kIsWeb) ...[
                      _TopIconBtn(
                        icon: _isFullscreen
                            ? Icons.fullscreen_exit
                            : Icons.fullscreen,
                        tooltip: _isFullscreen
                            ? 'Exit Fullscreen'
                            : 'Fullscreen Mode',
                        onTap: _handleFullscreenTap,
                      ),
                      const SizedBox(width: 8),
                    ],
                    _TopIconBtn(
                      icon: Icons.help_outline,
                      tooltip: 'How to Play',
                      onTap: () {
                        widget.controller.audio.playButtonClick();
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const HowToPlayScreen(),
                          ),
                        );
                      },
                    ),
                    const SizedBox(width: 8),
                    _TopIconBtn(
                      icon: Icons.emoji_events,
                      tooltip: 'Match History',
                      onTap: () {
                        widget.controller.audio.playButtonClick();
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => MatchHistoryScreen(
                              controller: widget.controller,
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(width: 8),
                    _TopIconBtn(
                      icon: Icons.settings,
                      tooltip: 'Settings',
                      onTap: () {
                        widget.controller.audio.playButtonClick();
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                SettingsScreen(controller: widget.controller),
                          ),
                        );
                      },
                    ),
                  ],
                ),

                // Center Title & Main Action Cards
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Image.asset(
                            'assets/vfx/thulla_banner.png',
                            height: isWide ? 64 : 54,
                            errorBuilder: (_, __, ___) =>
                                const OutlinedGameText(
                              'THULLA MASTER',
                              fontSize: 34,
                              color: GameColors.goldTop,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const OutlinedGameText(
                            'PLAY OFFLINE WITH FRIENDS OVER WI-FI OR HOTSPOT',
                            fontSize: 13,
                            color: Color(0xFFFFF59D),
                            strokeWidth: 2.2,
                          ),
                          const SizedBox(height: 18),

                          // Recovery banners if previous session/host snapshot exists
                          if (hostSnap != null &&
                              widget.controller.isHostingSupported)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: GlossyGameButton(
                                label:
                                    'Restore Interrupted Host Match (${hostSnap['roomCode']})',
                                icon: Icons.restore,
                                style: GlossyButtonStyle.purple,
                                height: 42,
                                fontSize: 14,
                                onPressed: _restoreHostMatch,
                              ),
                            )
                          else if (savedSession != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: GlossyGameButton(
                                label:
                                    'Reconnect to Room ${savedSession.roomCode}',
                                icon: Icons.refresh,
                                style: GlossyButtonStyle.purple,
                                height: 42,
                                fontSize: 14,
                                onPressed: _resumeSavedSession,
                              ),
                            ),

                          // Mode Cards (matching screenshot 1 card-tile feel)
                          Wrap(
                            spacing: 16,
                            runSpacing: 14,
                            alignment: WrapAlignment.center,
                            children: [
                              if (widget.controller.isHostingSupported)
                                _MenuModeCard(
                                  title: 'CREATE ROOM',
                                  subtitle: 'Host Phone Acts as Server\n2–7 Players + Browser Guests',
                                  icon: Icons.wifi_tethering,
                                  gradient: const [
                                    GameColors.goldTop,
                                    GameColors.goldMid,
                                    GameColors.goldBot,
                                  ],
                                  onTap: () {
                                    widget.controller.audio.playButtonClick();
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => CreateRoomScreen(
                                          controller: widget.controller,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              _MenuModeCard(
                                title: 'JOIN ROOM',
                                subtitle: kIsWeb
                                    ? 'Join Host Room Code\nNo Install Needed'
                                    : 'Auto-Discover LAN Rooms\nor Enter Code / IP',
                                icon: Icons.groups,
                                gradient: const [
                                  GameColors.greenTop,
                                  GameColors.greenMid,
                                  GameColors.greenBot,
                                ],
                                onTap: () {
                                  widget.controller.audio.playButtonClick();
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => JoinRoomScreen(
                                        controller: widget.controller,
                                      ),
                                    ),
                                  );
                                },
                              ),
                              _MenuModeCard(
                                title: 'ONLINE FRIENDS',
                                subtitle: 'Different Wi-Fi / 4G / 5G\nAndroid + iPhone Browser',
                                icon: Icons.public,
                                gradient: const [
                                  GameColors.skyTop,
                                  GameColors.skyMid,
                                  GameColors.skyBot,
                                ],
                                onTap: () {
                                  widget.controller.audio.playButtonClick();
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => OnlineRoomScreen(
                                        controller: widget.controller,
                                      ),
                                    ),
                                  );
                                },
                              ),
                              _MenuModeCard(
                                title: 'PLAY WITH BOTS',
                                subtitle: 'Offline Solo Practice\n2–7P • Easy / Med / Hard',
                                icon: Icons.smart_toy,
                                gradient: const [
                                  GameColors.purpleTop,
                                  GameColors.purpleMid,
                                  GameColors.purpleBot,
                                ],
                                onTap: () {
                                  widget.controller.audio.playButtonClick();
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => PlayWithBotsScreen(
                                        controller: widget.controller,
                                      ),
                                    ),
                                  );
                                },
                              ),
                              if (!kIsWeb)
                                _MenuModeCard(
                                  title: 'SCAN QR',
                                  subtitle: 'Point Camera at Host QR\nInstant Room Join',
                                  icon: Icons.qr_code_scanner,
                                  gradient: const [
                                    GameColors.skyTop,
                                    GameColors.skyMid,
                                    GameColors.skyBot,
                                  ],
                                  onTap: () async {
                                    widget.controller.audio.playButtonClick();
                                    final scanned =
                                        await Navigator.of(context).push<String>(
                                      MaterialPageRoute(
                                        builder: (_) => const QrScannerScreen(),
                                      ),
                                    );
                                    if (scanned != null && mounted) {
                                      final onlineCode =
                                          AppController.parseOnlineRoomCode(scanned);
                                      if (onlineCode != null) {
                                        Navigator.of(context).push(
                                          MaterialPageRoute(
                                            builder: (_) => OnlineRoomScreen(
                                              controller: widget.controller,
                                              prefillRoomCode: onlineCode,
                                            ),
                                          ),
                                        );
                                        return;
                                      }
                                      final parsed =
                                          AppController.parseJoinUrl(scanned);
                                      if (parsed == null) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                              'Invalid QR code. Please scan the host room QR code.',
                                            ),
                                          ),
                                        );
                                        return;
                                      }
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => JoinRoomScreen(
                                            controller: widget.controller,
                                            prefillRoomCode: parsed.roomCode,
                                            prefillWsUrl: parsed.wsUrl,
                                          ),
                                        ),
                                      );
                                    }
                                  },
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Footer note
                const Text(
                  '100% Offline • No Ads • No Accounts • Private Friends & Family Edition',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.white70,
                    fontWeight: FontWeight.w600,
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

class _TopIconBtn extends StatelessWidget {
  const _TopIconBtn({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [GameColors.skyTop, GameColors.skyMid],
            ),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: GameColors.strokeBlack, width: 2.5),
            boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 4)],
          ),
          child: Icon(icon, color: Colors.white, size: 24),
        ),
      ),
    );
  }
}

class _MenuModeCard extends StatelessWidget {
  const _MenuModeCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.gradient,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final List<Color> gradient;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 190,
        height: 180,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: GameColors.strokeBlack, width: 3),
          boxShadow: const [
            BoxShadow(
              color: Colors.black45,
              offset: Offset(0, 6),
              blurRadius: 8,
            ),
          ],
        ),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: gradient,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.22),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 38, color: Colors.white),
              ),
              const SizedBox(height: 10),
              OutlinedGameText(title, fontSize: 18, strokeWidth: 2.8),
              const SizedBox(height: 6),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 11,
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
