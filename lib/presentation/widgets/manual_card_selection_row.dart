import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../game_engine/game_engine.dart';
import '../themes/game_theme.dart';
import 'game_widgets.dart';
import 'playing_card_widget.dart';

/// Interactive horizontal overlapping face-down card row displayed on the central wooden table
/// during the final-stage manual card selection (matching the user's reference screenshot).
class ManualCardSelectionRow extends StatefulWidget {
  const ManualCardSelectionRow({
    super.key,
    required this.selection,
    required this.pickerName,
    required this.isMySelection,
    required this.onSelectSlot,
    this.isPickingFromMe = false,
    this.compact = false,
  });

  final PendingCardSelection selection;
  final String pickerName;
  final bool isMySelection;
  final bool isPickingFromMe;
  final void Function(int slotIndex) onSelectSlot;
  final bool compact;

  @override
  State<ManualCardSelectionRow> createState() => _ManualCardSelectionRowState();
}

class _ManualCardSelectionRowState extends State<ManualCardSelectionRow> {
  int? _hoveredIndex;
  int? _pickedIndex;

  @override
  void didUpdateWidget(covariant ManualCardSelectionRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selection.selectionId != widget.selection.selectionId) {
      _hoveredIndex = null;
      _pickedIndex = null;
    }
  }

  void _handleTap(int index) {
    if (!widget.isMySelection || _pickedIndex != null) return;
    setState(() => _pickedIndex = index);
    widget.onSelectSlot(index);
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.selection.availableCount;
    if (count <= 0) return const SizedBox.shrink();

    final screenW = MediaQuery.of(context).size.width;
    final cardW = widget.compact ? 54.0 : 68.0;
    final cardH = cardW / 0.714;
    final maxRowW = math.min(screenW * 0.72, 620.0);

    // Compute clean overlap so every single card remains individually clickable
    final double step;
    if (count == 1) {
      step = 0.0;
    } else {
      final idealStep = (maxRowW - cardW) / (count - 1);
      step = idealStep.clamp(18.0, cardW * 0.72);
    }
    final totalW = cardW + step * (count - 1);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Status banner above the face-down row
        Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
          decoration: BoxDecoration(
            color: widget.isMySelection
                ? GameColors.goldMid
                : Colors.black.withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: GameColors.strokeBlack, width: 2),
            boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 6)],
          ),
          child: OutlinedGameText(
            widget.isMySelection
                ? 'Your Turn — Pick a card!'
                : (widget.isPickingFromMe
                    ? '${widget.pickerName} is picking from YOUR cards...'
                    : '${widget.pickerName} is picking a card...'),
            fontSize: widget.compact ? 12 : 14,
            color: widget.isMySelection ? Colors.white : GameColors.turnGlow,
            strokeWidth: 2.0,
          ),
        ),

        // Horizontal slightly overlapping face-down TM cards
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: SizedBox(
            width: totalW,
            height: cardH + 18,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.bottomLeft,
              children: [
                for (var i = 0; i < count; i++)
                  Positioned(
                    left: i * step,
                    bottom: 0,
                    child: MouseRegion(
                      cursor: widget.isMySelection
                          ? SystemMouseCursors.click
                          : SystemMouseCursors.basic,
                      onEnter: (_) {
                        if (widget.isMySelection) {
                          setState(() => _hoveredIndex = i);
                        }
                      },
                      onExit: (_) {
                        if (_hoveredIndex == i) {
                          setState(() => _hoveredIndex = null);
                        }
                      },
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _handleTap(i),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 140),
                          curve: Curves.easeOutCubic,
                          transform: Matrix4.translationValues(
                            0,
                            (_pickedIndex == i
                                ? -22.0
                                : (_hoveredIndex == i ? -12.0 : 0.0)),
                            0,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: (_pickedIndex == i || _hoveredIndex == i)
                                  ? GameColors.turnGlow
                                  : Colors.white,
                              width: (_pickedIndex == i || _hoveredIndex == i)
                                  ? 2.8
                                  : 1.8,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: (_pickedIndex == i || _hoveredIndex == i)
                                    ? GameColors.turnGlow.withValues(alpha: 0.7)
                                    : Colors.black54,
                                blurRadius:
                                    (_pickedIndex == i || _hoveredIndex == i)
                                        ? 10
                                        : 4,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: PlayingCardWidget(
                              faceDown: true,
                              width: cardW,
                              height: cardH,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Smooth card flight animation between two table/seat anchors
/// (used for both Ask-for-Card transfers and Manual Card Selection picks).
///
/// When [revealCard] is provided (for the local picker in 1v1 manual selection),
/// performs a crisp 3D Y-axis card flip mid-flight from card back -> revealed face!
class CardTransferFlightOverlay extends StatelessWidget {
  const CardTransferFlightOverlay({
    super.key,
    required this.transferId,
    required this.fromAlignment,
    required this.toAlignment,
    this.revealCard,
    this.cardWidth = 62,
    this.cardHeight = 88,
  });

  final String transferId;
  final Alignment fromAlignment;
  final Alignment toAlignment;
  final PlayingCard? revealCard;
  final double cardWidth;
  final double cardHeight;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: TweenAnimationBuilder<double>(
        key: ValueKey('flight_$transferId'),
        tween: Tween(begin: 0.0, end: 1.0),
        duration: Duration(milliseconds: revealCard != null ? 620 : 420),
        curve: Curves.easeInOutCubic,
        builder: (context, t, _) {
          final align = Alignment.lerp(fromAlignment, toAlignment, t)!;
          final showFace = revealCard != null && t >= 0.45;
          final angleY = revealCard == null ? 0.0 : (t * math.pi);
          final displayAngle = showFace ? (angleY - math.pi) : angleY;
          return Align(
            alignment: align,
            child: Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.0015)
                ..rotateY(displayAngle),
              child: PlayingCardWidget(
                card: showFace ? revealCard : null,
                faceDown: !showFace,
                width: cardWidth,
                height: cardHeight,
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Clockwise staggered card-dealing animation from dealer to each player at match start.
class MatchDealingAnimationOverlay extends StatefulWidget {
  const MatchDealingAnimationOverlay({
    super.key,
    required this.seatAlignments,
    required this.onComplete,
  });

  final List<Alignment> seatAlignments;
  final VoidCallback onComplete;

  @override
  State<MatchDealingAnimationOverlay> createState() =>
      _MatchDealingAnimationOverlayState();
}

class _MatchDealingAnimationOverlayState
    extends State<MatchDealingAnimationOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 880),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          widget.onComplete();
        }
      });
    _ctrl.forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.seatAlignments.isEmpty) return const SizedBox.shrink();
    const totalCards = 10;
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (_, __) {
          final v = _ctrl.value;
          return Stack(
            fit: StackFit.expand,
            children: List.generate(totalCards, (i) {
              final startT = i * 0.065;
              final endT = (startT + 0.34).clamp(0.0, 1.0);
              final localT =
                  ((v - startT) / (endT - startT)).clamp(0.0, 1.0);
              if (localT <= 0.0 || localT >= 1.0) {
                return const SizedBox.shrink();
              }
              final eased = Curves.easeOutCubic.transform(localT);
              final target =
                  widget.seatAlignments[i % widget.seatAlignments.length];
              final pos = Alignment.lerp(Alignment.center, target, eased)!;
              return Align(
                alignment: pos,
                child: Transform.rotate(
                  angle: (1 - eased) * 0.6,
                  child: const PlayingCardWidget(
                    faceDown: true,
                    width: 48,
                    height: 68,
                  ),
                ),
              );
            }),
          );
        },
      ),
    );
  }
}
