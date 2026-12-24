import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../app/app_controller.dart';
import '../themes/game_theme.dart';
import '../widgets/game_widgets.dart';
import '../widgets/playing_card_widget.dart';
import '../../game_engine/game_engine.dart';
import 'join_room_screen.dart';
import 'main_menu_screen.dart';
import 'online_room_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..forward();
    _boot();
  }

  Future<void> _boot() async {
    await widget.controller.init();
    await Future<void>.delayed(const Duration(milliseconds: 950));
    if (!mounted) return;

    // If opened in a browser via Online Invite URL (e.g. https://abdul-rehman420.github.io/Thulla-Gang/?online=TH4827)
    // or LAN QR URL (e.g. http://192.168.43.1:8080/join?room=TH4827), jump straight to join!
    if (kIsWeb) {
      final onlineCode = (Uri.base.queryParameters['online'] ?? '').trim();
      if (onlineCode.isNotEmpty) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => OnlineRoomScreen(
              controller: widget.controller,
              prefillRoomCode: onlineCode.toUpperCase(),
            ),
          ),
        );
        return;
      }
      final initialCode = widget.controller.lanDiscovery.initialRoomCodeFromUrl;
      final sameOriginWs = widget.controller.lanDiscovery.sameOriginWsUrl;
      if (initialCode != null && sameOriginWs != null) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => JoinRoomScreen(
              controller: widget.controller,
              prefillRoomCode: initialCode,
              prefillWsUrl: sameOriginWs,
            ),
          ),
        );
        return;
      }
    }

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => MainMenuScreen(controller: widget.controller),
      ),
    );
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: CheckeredBlueBackground(
        child: SafeArea(
          child: Center(
            child: ScaleTransition(
              scale: CurvedAnimation(parent: _anim, curve: Curves.easeOutBack),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: 120,
                    width: 220,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Transform.rotate(
                          angle: -0.25,
                          child: const PlayingCardWidget(
                            card: PlayingCard(
                              id: 'sp_kh',
                              suit: Suit.hearts,
                              rank: Rank.king,
                            ),
                            width: 72,
                            height: 100,
                          ),
                        ),
                        Transform.rotate(
                          angle: 0.25,
                          child: const PlayingCardWidget(
                            card: PlayingCard(
                              id: 'sp_qd',
                              suit: Suit.diamonds,
                              rank: Rank.queen,
                            ),
                            width: 72,
                            height: 100,
                          ),
                        ),
                        const PlayingCardWidget(
                          card: PlayingCard(
                            id: 'sp_as',
                            suit: Suit.spades,
                            rank: Rank.ace,
                          ),
                          width: 78,
                          height: 108,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  Image.asset(
                    'assets/vfx/thulla_banner.png',
                    height: 68,
                    errorBuilder: (_, __, ___) => const OutlinedGameText(
                      'THULLA MASTER',
                      fontSize: 36,
                      color: GameColors.goldTop,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const OutlinedGameText(
                    'OFFLINE LAN MULTIPLAYER',
                    fontSize: 15,
                    color: Colors.white,
                  ),
                  const SizedBox(height: 22),
                  const SizedBox(
                    width: 28,
                    height: 28,
                    child: CircularProgressIndicator(
                      strokeWidth: 3,
                      color: GameColors.goldTop,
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
