import 'package:flutter/material.dart';

import '../../game_engine/game_engine.dart';

class PlayingCardWidget extends StatelessWidget {
  const PlayingCardWidget({
    super.key,
    this.card,
    this.faceDown = false,
    this.width = 74,
    this.height = 104,
    this.isLegal = true,
    this.isSelected = false,
    this.onTap,
  });

  final PlayingCard? card;
  final bool faceDown;
  final double width;
  final double height;
  final bool isLegal;
  final bool isSelected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final assetPath = (faceDown || card == null)
        ? 'assets/cards/card_back.png'
        : 'assets/cards/${card!.assetKey}.png';

    return GestureDetector(
      onTap: isLegal ? onTap : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
        width: width,
        height: height,
        transform: Matrix4.translationValues(0, isSelected ? -18 : 0, 0),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: isSelected
              ? Border.all(color: const Color(0xFFFFEE58), width: 3)
              : Border.all(color: Colors.black26, width: 1),
          boxShadow: [
            BoxShadow(
              color: isSelected
                  ? const Color(0xFFFFEE58).withValues(alpha: 0.65)
                  : Colors.black45,
              blurRadius: isSelected ? 12 : 5,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(9),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                assetPath,
                fit: BoxFit.fill,
                filterQuality: FilterQuality.medium,
                errorBuilder: (_, __, ___) => _FallbackCardFace(
                  card: card,
                  faceDown: faceDown,
                ),
              ),
              if (!isLegal && !faceDown)
                Container(
                  color: Colors.black.withValues(alpha: 0.42),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FallbackCardFace extends StatelessWidget {
  const _FallbackCardFace({required this.card, required this.faceDown});

  final PlayingCard? card;
  final bool faceDown;

  @override
  Widget build(BuildContext context) {
    if (faceDown || card == null) {
      return Container(
        color: const Color(0xFF1A1A2E),
        alignment: Alignment.center,
        child: const Text(
          'TM',
          style: TextStyle(
            color: Colors.amber,
            fontWeight: FontWeight.w900,
            fontSize: 18,
          ),
        ),
      );
    }
    final color = card!.suit.isRed ? Colors.red.shade700 : Colors.black;
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.all(6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            card!.rank.code,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w900,
              fontSize: 18,
              height: 1,
            ),
          ),
          Text(
            card!.suit.symbol,
            style: TextStyle(color: color, fontSize: 16, height: 1),
          ),
        ],
      ),
    );
  }
}

class HandSortHelper {
  static List<PlayingCard> sortHand(
    List<PlayingCard> hand,
    HandSortMode mode,
  ) {
    final copy = List<PlayingCard>.from(hand);
    if (mode == HandSortMode.byRank) {
      copy.sort((a, b) {
        final r = a.rank.value.compareTo(b.rank.value);
        if (r != 0) return r;
        return a.suit.index.compareTo(b.suit.index);
      });
    } else {
      // Default: bySuit (Diamonds, Clubs, Hearts, Spades — alternating red/black like screenshot!)
      const suitOrder = {
        Suit.diamonds: 0,
        Suit.clubs: 1,
        Suit.hearts: 2,
        Suit.spades: 3,
      };
      copy.sort((a, b) {
        final s = (suitOrder[a.suit] ?? 0).compareTo(suitOrder[b.suit] ?? 0);
        if (s != 0) return s;
        return a.rank.value.compareTo(b.rank.value);
      });
    }
    return copy;
  }
}
