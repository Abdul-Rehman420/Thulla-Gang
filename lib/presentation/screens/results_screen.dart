import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/app_controller.dart';
import '../../game_engine/game_engine.dart';
import '../themes/game_theme.dart';
import '../widgets/game_widgets.dart';
import 'gameplay_screen.dart';
import 'main_menu_screen.dart';

class ResultsScreen extends StatefulWidget {
  const ResultsScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen>
    with SingleTickerProviderStateMixin {
  bool _navigatedRematch = false;
  late final AnimationController _celebrateCtrl;

  @override
  void initState() {
    super.initState();
    _celebrateCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat();
    widget.controller.addListener(_onUpdate);
    widget.controller.audio.playSfx('confetti.mp3');
  }

  void _onUpdate() {
    if (!mounted) return;
    final mv = widget.controller.client.matchView;
    if (mv != null &&
        mv.phase != GamePhase.matchCompleted &&
        !_navigatedRematch) {
      _navigatedRematch = true;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => GameplayScreen(controller: widget.controller),
        ),
      );
      return;
    }
    setState(() {});
  }

  @override
  void dispose() {
    _celebrateCtrl.dispose();
    widget.controller.removeListener(_onUpdate);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final view = widget.controller.client.matchView;
    final isHost = widget.controller.client.isHost;

    if (view == null) {
      return Scaffold(
        body: CheckeredBlueBackground(
          child: Center(
            child: GlossyGameButton(
              label: 'Main Menu',
              onPressed: () => Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(
                  builder: (_) => MainMenuScreen(controller: widget.controller),
                ),
                (_) => false,
              ),
            ),
          ),
        ),
      );
    }

    final sorted = List<PublicPlayerView>.from(view.players)
      ..sort((a, b) => (a.finishPosition ?? 99).compareTo(b.finishPosition ?? 99));
    final winner = view.players
            .where((p) => p.id == view.winnerPlayerId)
            .firstOrNull ??
        view.players.where((p) => p.finishPosition == 1).firstOrNull ??
        sorted.first;
    final bhabhi = view.players
            .where((p) => p.id == view.bhabhiPlayerId)
            .firstOrNull ??
        view.players.where((p) => p.isBhabhi).firstOrNull ??
        sorted.last;
    final durSec = (((view.completedAtEpochMs ??
                    DateTime.now().millisecondsSinceEpoch) -
                view.startedAtEpochMs) /
            1000)
        .round()
        .clamp(0, 86400);

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          CheckeredBlueBackground(
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    const OutlinedGameText(
                      'MATCH RESULTS',
                      fontSize: 26,
                      color: GameColors.goldTop,
                    ),
                    Text(
                      'Tricks: ${view.trickNumber} • Total Thullas: ${view.totalThullas} • Duration: ${durSec}s',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: Colors.white70,
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Winner & Bhabhi Spotlight (with animated Bhabhi Stamp!)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _SpotlightCard(
                          title: '1ST — WINNER!',
                          player: winner,
                          accent: GameColors.greenMid,
                          bgVfx: 'assets/vfx/sunburst.png',
                        ),
                        const SizedBox(width: 16),
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: 1.7, end: 1.0),
                          duration: const Duration(milliseconds: 650),
                          curve: Curves.elasticOut,
                          builder: (_, scale, child) => Transform.scale(
                            scale: scale,
                            child: Transform.rotate(
                              angle: -0.04,
                              child: child,
                            ),
                          ),
                          child: _SpotlightCard(
                            title: 'BHABHI!',
                            player: bhabhi,
                            accent: GameColors.redMid,
                            bgVfx: 'assets/vfx/bhabhi_ribbon.png',
                          ),
                        ),
                      ],
                    ),

                const SizedBox(height: 12),

                // Full Standings & Stats Table
                Expanded(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 720),
                      child: ListView.builder(
                        itemCount: sorted.length,
                        itemBuilder: (_, i) {
                          final p = sorted[i];
                          return Container(
                            margin: const EdgeInsets.only(bottom: 6),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: p.isBhabhi
                                  ? const Color(0xFF7B1C1C)
                                  : const Color(0xFF0E3A7A),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: GameColors.strokeBlack,
                                width: 2,
                              ),
                            ),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 58,
                                  child: OutlinedGameText(
                                    p.isBhabhi
                                        ? 'BHABHI'
                                        : '#${p.finishPosition ?? i + 1}',
                                    fontSize: 13,
                                    color: p.isBhabhi
                                        ? GameColors.turnGlow
                                        : Colors.white,
                                    strokeWidth: 2,
                                  ),
                                ),
                                PlayerAvatarFrame(
                                  avatarId: p.avatarId,
                                  size: 38,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    p.name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 15,
                                    ),
                                  ),
                                ),
                                Text(
                                  'Thullas Given: ${p.stats.thullasGiven} | Recv: ${p.stats.thullasReceived} | Pickups: ${p.stats.cardsCollected} (Max ${p.stats.largestPickup})',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Colors.white70,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),

                // Session Bhabhi Tally across consecutive rematches
                if ((widget.controller.client.roomState?.sessionScores ?? const [])
                    .isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Builder(
                    builder: (_) {
                      final scores =
                          widget.controller.client.roomState!.sessionScores;
                      final roundNum =
                          widget.controller.client.roomState!.matchNumber;
                      final topBhabhi = scores.reduce(
                        (a, b) => a.bhabhis >= b.bhabhis ? a : b,
                      );
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xDD0E3A7A),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: GameColors.goldMid,
                            width: 1.8,
                          ),
                        ),
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              OutlinedGameText(
                                'SESSION TALLY ($roundNum ${roundNum == 1 ? 'MATCH' : 'MATCHES'}):',
                                fontSize: 11,
                                color: GameColors.goldTop,
                                strokeWidth: 1.8,
                              ),
                              const SizedBox(width: 8),
                              ...scores.map((s) {
                                final isKingBhabhi =
                                    topBhabhi.bhabhis > 0 &&
                                    s.playerId == topBhabhi.playerId;
                                return Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isKingBhabhi
                                          ? const Color(0xAA8E1B1B)
                                          : Colors.black26,
                                      borderRadius: BorderRadius.circular(8),
                                      border: isKingBhabhi
                                          ? Border.all(
                                              color: GameColors.turnGlow,
                                              width: 1.2,
                                            )
                                          : null,
                                    ),
                                    child: Text(
                                      '${s.name}: 🏆${s.wins} | Bhabhi ${s.bhabhis}',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                );
                              }),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ],

                const SizedBox(height: 8),

                // Rematch & Leave Controls
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (isHost)
                      GlossyGameButton(
                        label: 'Play Rematch',
                        icon: Icons.replay,
                        style: GlossyButtonStyle.green,
                        height: 46,
                        minWidth: 170,
                        fontSize: 17,
                        onPressed: () {
                          widget.controller.audio.playButtonClick();
                          widget.controller.client.startRematch();
                        },
                      )
                    else
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 12),
                        child: Text(
                          'Waiting for host to start rematch...',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    const SizedBox(width: 14),
                    GlossyGameButton(
                      label: 'Main Menu',
                      icon: Icons.home,
                      style: GlossyButtonStyle.gold,
                      height: 46,
                      minWidth: 140,
                      fontSize: 16,
                      onPressed: () async {
                        await widget.controller.leaveRoom();
                        if (!mounted) return;
                        Navigator.of(context).pushAndRemoveUntil(
                          MaterialPageRoute(
                            builder: (_) =>
                                MainMenuScreen(controller: widget.controller),
                          ),
                          (_) => false,
                        );
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
          if (!widget.controller.storage.settings.reducedMotion)
            IgnorePointer(
              child: AnimatedBuilder(
                animation: _celebrateCtrl,
                builder: (_, __) => CustomPaint(
                  painter: _ConfettiPainter(_celebrateCtrl.value),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.progress);

  final double progress;
  static const _colors = [
    Color(0xFFFFD54F),
    Color(0xFF66BB6A),
    Color(0xFF4FC3F7),
    Color(0xFFEF5350),
    Color(0xFFBA68C8),
    Colors.white,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (var i = 0; i < 36; i++) {
      final seedX = ((i * 73) % 100) / 100.0;
      final speed = 0.65 + ((i * 19) % 10) * 0.08;
      final yNorm = (progress * speed + (i * 0.13)) % 1.15 - 0.08;
      final sway = math.sin(progress * math.pi * 4 + i) * 18.0;
      final x = seedX * size.width + sway;
      final y = yNorm * size.height;
      paint.color = _colors[i % _colors.length].withValues(alpha: 0.85);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(progress * math.pi * 6 + i);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: 10, height: 6),
          const Radius.circular(2),
        ),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _SpotlightCard extends StatelessWidget {
  const _SpotlightCard({
    required this.title,
    required this.player,
    required this.accent,
    required this.bgVfx,
  });

  final String title;
  final PublicPlayerView player;
  final Color accent;
  final String bgVfx;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 170,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: accent,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: GameColors.strokeBlack, width: 2.5),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Opacity(
            opacity: 0.28,
            child: Image.asset(bgVfx, width: 110, height: 80, fit: BoxFit.contain),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              OutlinedGameText(title, fontSize: 14, color: GameColors.turnGlow),
              const SizedBox(height: 6),
              PlayerAvatarFrame(avatarId: player.avatarId, size: 54),
              const SizedBox(height: 4),
              OutlinedGameText(player.name, fontSize: 15, strokeWidth: 2),
            ],
          ),
        ],
      ),
    );
  }
}
