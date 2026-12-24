import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../game_engine/game_engine.dart';
import '../themes/game_theme.dart';
import 'game_widgets.dart';
import 'playing_card_widget.dart';

/// Synchronized presentation layer for cards on the table.
///
/// Drives:
/// - Smooth throw-in from each player's seat to their table slot.
/// - Normal trick completion: ~1s full display -> synchronized slide into discard pile.
/// - 5-step Thulla sequence:
///   1. Card leaves hand & lands visibly on table (0..290ms)
///   2. Card stays visible on table (~1.0s, 290..1300ms)
///   3. Card launches upward into sky & slams down with bounce + impact ring (1300..1970ms)
///   4. Card remains clearly visible post-impact (~1.0s, 1970..2900ms)
///   5. All trick cards smoothly slide to the authoritative receiving player (`cardPickup`, 450ms)
class TrickTableLayer extends StatefulWidget {
  const TrickTableLayer({
    super.key,
    required this.view,
    required this.seatAlignmentForPlayer,
    required this.tableSlotForPlay,
    required this.discardPileAlignment,
    required this.cardWidth,
    required this.cardHeight,
    this.reducedMotion = false,
  });

  final PlayerMatchView view;
  final Alignment Function(String playerId) seatAlignmentForPlayer;
  final Alignment Function(TrickPlay play, int index, int total) tableSlotForPlay;
  final Alignment discardPileAlignment;
  final double cardWidth;
  final double cardHeight;
  final bool reducedMotion;

  @override
  State<TrickTableLayer> createState() => _TrickTableLayerState();
}

class _TrickTableLayerState extends State<TrickTableLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _thullaCtrl;
  String? _activeThullaResId;

  @override
  void initState() {
    super.initState();
    _thullaCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2900),
    );
    _syncResolutionAnimation();
  }

  @override
  void didUpdateWidget(covariant TrickTableLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncResolutionAnimation();
  }

  void _syncResolutionAnimation() {
    final pending = widget.view.pendingResolution;
    if (pending != null && pending.isThulla) {
      if (_activeThullaResId != pending.resolutionId) {
        _activeThullaResId = pending.resolutionId;
        if (pending.stage == ResolutionStage.collecting) {
          // Client reconnected mid-pickup: jump directly to post-impact pose
          _thullaCtrl.value = 1.0;
        } else {
          _thullaCtrl.forward(from: 0.0);
        }
      }
    } else {
      if (_activeThullaResId != null) {
        _activeThullaResId = null;
        _thullaCtrl.stop();
        _thullaCtrl.value = 0.0;
      }
    }
  }

  @override
  void dispose() {
    _thullaCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final view = widget.view;
    final pending = view.pendingResolution;
    final isCollecting = pending?.stage == ResolutionStage.collecting;
    final isThulla = pending?.isThulla == true;
    final thullaCardId = pending?.thullaCard?.id;
    final thullaTargetId = pending?.thullaTargetPlayerId;

    // Where all cards slide during the collecting stage
    final Alignment collectDest = isThulla && thullaTargetId != null
        ? widget.seatAlignmentForPlayer(thullaTargetId)
        : widget.discardPileAlignment;

    final targetPlayerName = thullaTargetId != null
        ? view.players
                .where((p) => p.id == thullaTargetId)
                .firstOrNull
                ?.name ??
            'Player'
        : null;

    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _thullaCtrl,
        builder: (context, _) {
          final t = _thullaCtrl.value;
          // Impact occurs at t = 0.63 (~1827ms); shockwave plays 0.62..0.76
          final showImpactVfx = isThulla && !isCollecting && t >= 0.62;
          final shockProgress =
              ((t - 0.62) / 0.16).clamp(0.0, 1.0);

          return Stack(
            fit: StackFit.expand,
            children: [
              // Render every card currently on the table simultaneously
              for (var i = 0; i < view.currentTrick.length; i++)
                _buildAnimatedTrickCard(
                  play: view.currentTrick[i],
                  index: i,
                  total: view.currentTrick.length,
                  isCollecting: isCollecting,
                  collectDest: collectDest,
                  isThullaCard: isThulla && view.currentTrick[i].card.id == thullaCardId,
                  isCleanWinnerCard: !isThulla &&
                      pending != null &&
                      view.currentTrick[i].playerId == pending.winnerPlayerId,
                  thullaT: t,
                  shockProgress: shockProgress,
                ),

              // Synchronized THULLA impact banner (appears right as card slams table!)
              if (showImpactVfx)
                Align(
                  alignment: const Alignment(0.0, -0.52),
                  child: _ThullaImpactHeader(
                    targetName: targetPlayerName,
                    cardCount: pending?.cardCount ?? view.currentTrick.length,
                    popProgress: ((t - 0.62) / 0.12).clamp(0.0, 1.0),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildAnimatedTrickCard({
    required TrickPlay play,
    required int index,
    required int total,
    required bool isCollecting,
    required Alignment collectDest,
    required bool isThullaCard,
    required bool isCleanWinnerCard,
    required double thullaT,
    required double shockProgress,
  }) {
    final startAlign = widget.seatAlignmentForPlayer(play.playerId);
    final tableSlot = widget.tableSlotForPlay(play, index, total);
    final baseAngle = ((index % 3) - 1) * 0.06;

    // Compute Thulla 5-step vertical lift, scale, and tilt for the Thulla card
    var dy = 0.0;
    var scale = 1.0;
    var extraAngle = 0.0;

    if (isThullaCard && !isCollecting) {
      final skyLift = widget.reducedMotion ? 55.0 : 145.0;
      if (thullaT < 0.45) {
        // Step 1 (land) & Step 2 (~1s visible pause on table)
        dy = 0.0;
        scale = 1.0;
      } else if (thullaT < 0.56) {
        // Step 3a: Rocket upward into the sky
        final p = Curves.easeOutCubic.transform((thullaT - 0.45) / 0.11);
        dy = -skyLift * p;
        scale = 1.0 + 0.36 * p;
        extraAngle = -0.14 * p;
      } else if (thullaT < 0.63) {
        // Step 3b: Fast slam back down onto the table
        final p = Curves.easeInQuart.transform((thullaT - 0.56) / 0.07);
        dy = -skyLift * (1.0 - p);
        scale = 1.36 - 0.42 * p; // squashes to 0.94 on hit
        extraAngle = -0.14 * (1.0 - p);
      } else if (thullaT < 0.69) {
        // Step 3c: Crisp impact rebound bounce
        final p = (thullaT - 0.63) / 0.06;
        final bounce = math.sin(p * math.pi);
        dy = -10.0 * bounce;
        scale = 0.94 + 0.14 * bounce + 0.06 * p;
      } else {
        // Step 4: Post-impact ~1s display (slightly emphasized)
        dy = 0.0;
        scale = 1.05;
      }
    }

    final targetAlign = isCollecting ? collectDest : tableSlot;
    final targetScale = isCollecting ? 0.52 : scale;
    final targetOpacity = isCollecting ? 0.25 : 1.0;

    // Initial fly-in from player seat -> table slot using TweenAnimationBuilder keyed by card ID
    return TweenAnimationBuilder<Alignment>(
      key: ValueKey('trick_fly_${play.card.id}'),
      tween: AlignmentTween(begin: startAlign, end: tableSlot),
      duration: Duration(milliseconds: widget.reducedMotion ? 120 : 280),
      curve: Curves.easeOutCubic,
      builder: (context, flyAlign, child) {
        final effectiveAlign = isCollecting ? targetAlign : flyAlign;
        return AnimatedAlign(
          alignment: effectiveAlign,
          duration: isCollecting
              ? const Duration(milliseconds: 400)
              : Duration.zero,
          curve: Curves.easeInCubic,
          child: AnimatedOpacity(
            opacity: targetOpacity,
            duration: const Duration(milliseconds: 380),
            child: Transform.translate(
              offset: Offset(0, dy),
              child: Transform.rotate(
                angle: baseAngle + extraAngle,
                child: AnimatedScale(
                  scale: targetScale,
                  duration: isCollecting
                      ? const Duration(milliseconds: 400)
                      : const Duration(milliseconds: 80),
                  curve: Curves.easeInOut,
                  child: Stack(
                    alignment: Alignment.center,
                    clipBehavior: Clip.none,
                    children: [
                      // Impact shockwave ring under Thulla card on table hit
                      if (isThullaCard &&
                          !isCollecting &&
                          shockProgress > 0.0 &&
                          shockProgress < 1.0)
                        Transform.scale(
                          scale: 0.7 + shockProgress * 1.9,
                          child: Opacity(
                            opacity: (1.0 - shockProgress).clamp(0.0, 1.0),
                            child: Container(
                              width: widget.cardWidth * 1.25,
                              height: widget.cardWidth * 1.25,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: GameColors.turnGlow,
                                  width: 4.5,
                                ),
                                color: GameColors.redMid.withValues(alpha: 0.22),
                              ),
                            ),
                          ),
                        ),
                      // Card with subtle emphasis glow for winning or Thulla card
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(11),
                          boxShadow: [
                            if (isThullaCard && !isCollecting && thullaT >= 0.62)
                              BoxShadow(
                                color: GameColors.redMid.withValues(alpha: 0.85),
                                blurRadius: 18,
                                spreadRadius: 3,
                              )
                            else if (isCleanWinnerCard && !isCollecting)
                              BoxShadow(
                                color: GameColors.turnGlow.withValues(alpha: 0.75),
                                blurRadius: 14,
                                spreadRadius: 2,
                              ),
                          ],
                        ),
                        child: PlayingCardWidget(
                          card: play.card,
                          width: widget.cardWidth,
                          height: widget.cardHeight,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ThullaImpactHeader extends StatelessWidget {
  const _ThullaImpactHeader({
    required this.targetName,
    required this.cardCount,
    required this.popProgress,
  });

  final String? targetName;
  final int cardCount;
  final double popProgress;

  @override
  Widget build(BuildContext context) {
    final scale = Curves.easeOutBack.transform(popProgress.clamp(0.0, 1.0));
    return Transform.scale(
      scale: scale,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              Image.asset(
                'assets/vfx/thulla_explosion.png',
                width: 170,
                height: 92,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
              Image.asset(
                'assets/vfx/thulla_banner.png',
                width: 190,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const OutlinedGameText(
                  'THULLA!',
                  fontSize: 28,
                  color: GameColors.turnGlow,
                ),
              ),
            ],
          ),
          if (targetName != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: GameColors.redMid,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: GameColors.strokeBlack, width: 2),
                boxShadow: const [
                  BoxShadow(color: Colors.black45, blurRadius: 6),
                ],
              ),
              child: OutlinedGameText(
                '$targetName picks up $cardCount cards!',
                fontSize: 13,
                strokeWidth: 2.0,
              ),
            ),
        ],
      ),
    );
  }
}
