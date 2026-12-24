import 'dart:math';

import '../models/card_model.dart';
import '../models/match_state.dart';
import 'bot_memory.dart';

enum BotDifficulty {
  easy,
  medium,
  hard;

  String get displayName {
    switch (this) {
      case BotDifficulty.easy:
        return 'Easy';
      case BotDifficulty.medium:
        return 'Medium';
      case BotDifficulty.hard:
        return 'Hard';
    }
  }

  static BotDifficulty fromName(String name) =>
      BotDifficulty.values.firstWhere(
        (e) => e.name == name,
        orElse: () => BotDifficulty.medium,
      );
}

/// Pure Dart AI decision engine for Thulla / Bhabhi bots.
///
/// Strictly consumes ONLY [PlayerMatchView] (the bot's own hand and public table state)
/// plus optional [BotTableMemory] (publicly observed plays, voids, and Thulla pickups).
/// Never accesses any other player's hidden cards.
class BotDecisionEngine {
  const BotDecisionEngine();

  static const List<String> botNames = [
    'Zain (Bot)',
    'Bilal (Bot)',
    'Ayesha (Bot)',
    'Hamza (Bot)',
    'Hina (Bot)',
    'Usman (Bot)',
  ];

  /// Selects a strictly legal card ID from [view.legalCardIds].
  String chooseCard(
    PlayerMatchView view,
    BotDifficulty difficulty, {
    BotTableMemory? memory,
    Random? random,
  }) {
    final rng = random ?? Random();
    final legalCards =
        view.myHand.where((c) => view.legalCardIds.contains(c.id)).toList();

    if (legalCards.isEmpty) {
      throw StateError('Bot ${view.viewerPlayerId} has no legal cards to play.');
    }
    if (legalCards.length == 1) {
      return legalCards.first.id;
    }

    // Sort ascending by rank for clean strategic selection
    legalCards.sort((a, b) {
      final r = a.rank.value.compareTo(b.rank.value);
      if (r != 0) return r;
      return a.suit.index.compareTo(b.suit.index);
    });

    switch (difficulty) {
      case BotDifficulty.easy:
        return _chooseEasy(legalCards, rng);
      case BotDifficulty.medium:
        return _chooseMedium(view, legalCards, memory, rng);
      case BotDifficulty.hard:
        return _chooseHard(view, legalCards, memory, rng);
    }
  }

  String _chooseEasy(List<PlayingCard> legal, Random rng) {
    return legal[rng.nextInt(legal.length)].id;
  }

  String _chooseMedium(
    PlayerMatchView view,
    List<PlayingCard> legal,
    BotTableMemory? memory,
    Random rng,
  ) {
    final activeOppIds = view.players
        .where((p) => p.isActive && p.id != view.viewerPlayerId)
        .map((p) => p.id)
        .toList();

    // 1. Leading a trick
    if (view.currentTrick.isEmpty || view.ledSuit == null) {
      if (view.isFinalTwoTrick) {
        return legal.first.id;
      }

      final bySuit = _groupBySuit(legal);
      // Prefer leading a safe suit where no opponent is known to be void
      if (memory != null) {
        final safeSuits = bySuit.entries
            .where((e) => !memory.isAnyOpponentVoidIn(e.key, activeOppIds))
            .toList();
        if (safeSuits.isNotEmpty) {
          safeSuits.sort((a, b) => b.value.length.compareTo(a.value.length));
          final ofSuit = safeSuits.first.value;
          final pickIdx = ofSuit.length > 2 ? rng.nextInt(2) : 0;
          return ofSuit[pickIdx].id;
        }
      }

      final longestSuit = bySuit.entries
          .reduce((a, b) => a.value.length >= b.value.length ? a : b)
          .value;
      final pickIdx = longestSuit.length > 2 ? rng.nextInt(2) : 0;
      return longestSuit[pickIdx].id;
    }

    final ledSuit = view.ledSuit!;
    final isFollowingSuit = legal.first.suit == ledSuit;

    // 2. Off-suit (Thulla!)
    if (!isFollowingSuit) {
      // Remember which card we received as a Thulla from the current highest-card holder
      // and throw it right back at them if it's a meaningful card!
      final revengeCard = _findRevengeThullaCard(view, legal, ledSuit, memory);
      if (revengeCard != null) return revengeCard.id;
      return legal.last.id;
    }

    // 3. Following suit -> Try to duck just under the current highest card of ledSuit
    final currentHighestRank = _currentHighestLedRank(view, ledSuit);
    final underCards =
        legal.where((c) => c.rank.value < currentHighestRank).toList();
    if (underCards.isNotEmpty) {
      return underCards.last.id;
    }

    return legal.first.id;
  }

  String _chooseHard(
    PlayerMatchView view,
    List<PlayingCard> legal,
    BotTableMemory? memory,
    Random rng,
  ) {
    final activeOpponents = view.players
        .where((p) => p.isActive && p.id != view.viewerPlayerId)
        .toList();
    final activeOppIds = activeOpponents.map((p) => p.id).toList();
    final minOppCards = activeOpponents.isEmpty
        ? 0
        : activeOpponents
            .map((p) => p.cardCount)
            .reduce((a, b) => a < b ? a : b);

    // 1. Leading a trick
    if (view.currentTrick.isEmpty || view.ledSuit == null) {
      final bySuit = _groupBySuit(legal);

      if (view.isFinalTwoTrick) {
        // In 1v1: if opponent is known void in a suit and we have 1-2 cards,
        // leading that suit forces a Thulla!
        if (memory != null && activeOppIds.isNotEmpty) {
          final oppId = activeOppIds.first;
          final oppVoids = memory.knownVoidSuitsOf(oppId);
          for (final voidSuit in oppVoids) {
            final matching = bySuit[voidSuit];
            if (matching != null && matching.isNotEmpty) {
              // Lead our lowest card of the opponent's void suit (especially deadly as last card!)
              return matching.first.id;
            }
          }
        }
        if (legal.length == 2) {
          return legal.last.id;
        }
        final shortest = bySuit.entries
            .reduce((a, b) => a.value.length <= b.value.length ? a : b)
            .value;
        return shortest.first.id;
      }

      // Hard Strategy A — Bait a Thulla onto an opponent who picked up a known high card!
      // If Suit S has someone void in S AND another opponent holds a known higher card of S,
      // lead our LOWEST card of S so the high-card holder gets hit!
      if (memory != null) {
        for (final entry in bySuit.entries) {
          final suit = entry.key;
          final cards = entry.value;
          if (memory.isAnyOpponentVoidIn(suit, activeOppIds)) {
            final knownHigh = memory.highestKnownOpponentRankInSuit(
              suit,
              activeOppIds,
            );
            if (knownHigh > cards.first.rank.value && cards.first.rank.value <= 8) {
              return cards.first.id;
            }
          }
        }
      }

      // Hard Strategy B — Full 52-Card Counting: safely shed master/high cards in suits with NO known voids!
      if (minOppCards >= 4) {
        final myIds = view.myHand.map((c) => c.id).toSet();
        final safeHigh = legal.where((c) {
          final isMaster = memory != null &&
              memory.isHighestRemainingInSuit(c, myHandIds: myIds);
          if (c.rank.value < 11 && !isMaster) return false;
          if (memory != null && memory.isAnyOpponentVoidIn(c.suit, activeOppIds)) {
            return false;
          }
          return true;
        }).toList();
        if (safeHigh.isNotEmpty) {
          return safeHigh.last.id;
        }
      }

      // Hard Strategy C — Prefer safe suits (no known voids) and avoid leading guaranteed-highest cards into voids
      if (memory != null) {
        final safeEntries = bySuit.entries
            .where((e) => !memory.isAnyOpponentVoidIn(e.key, activeOppIds))
            .toList();
        if (safeEntries.isNotEmpty) {
          safeEntries.sort((a, b) => b.value.length.compareTo(a.value.length));
          return safeEntries.first.value.first.id;
        }
      }

      // Fallback: lead lowest card from longest suit
      final longest = bySuit.entries
          .reduce((a, b) => a.value.length >= b.value.length ? a : b)
          .value;
      return longest.first.id;
    }

    final ledSuit = view.ledSuit!;
    final isFollowingSuit = legal.first.suit == ledSuit;

    // 2. Off-suit (Thulla!)
    if (!isFollowingSuit) {
      // Remember which card we received as a Thulla from the current pickup target -> throw it back!
      final revengeCard = _findRevengeThullaCard(view, legal, ledSuit, memory);
      if (revengeCard != null) return revengeCard.id;

      final bySuit = _groupBySuit(legal);
      final receivedIds = memory != null
          ? memory
              .thullasReceivedBy(view.viewerPlayerId)
              .map((r) => r.card.id)
              .toSet()
          : const <String>{};

      PlayingCard best = legal.last;
      var bestScore = -1;
      for (final c in legal) {
        final suitLen = bySuit[c.suit]?.length ?? 1;
        final isReceivedThulla = receivedIds.contains(c.id);
        final score = c.rank.value * 10 +
            (suitLen == 1 ? 15 : (suitLen == 2 ? 6 : 0)) +
            (isReceivedThulla ? 18 : 0);
        if (score > bestScore) {
          bestScore = score;
          best = c;
        }
      }
      return best.id;
    }

    // 3. Following suit
    final currentHighestRank = _currentHighestLedRank(view, ledSuit);
    final underCards =
        legal.where((c) => c.rank.value < currentHighestRank).toList();
    if (underCards.isNotEmpty) {
      // Safely shed the highest card that still ducks below the current winner!
      return underCards.last.id;
    }

    // Check if any remaining player yet to act in this trick is known to be void in ledSuit!
    final playedIds = view.currentTrick.map((t) => t.playerId).toSet()
      ..add(view.viewerPlayerId);
    final remainingOppIds = activeOppIds.where((id) => !playedIds.contains(id)).toList();
    final incomingThullaRisk = memory != null &&
        remainingOppIds.isNotEmpty &&
        memory.isAnyOpponentVoidIn(ledSuit, remainingOppIds);

    final isLastToPlay = remainingOppIds.isEmpty;
    if (isLastToPlay && !view.isFinalTwoTrick) {
      // Safe clean trick win — shed highest card!
      return legal.last.id;
    }
    if (incomingThullaRisk) {
      // Someone after us is known void in ledSuit -> play lowest winning card to minimize damage
      return legal.first.id;
    }

    return legal.first.id;
  }

  /// Checks if the current pickup target previously gave this bot a Thulla card
  /// that the bot still holds in [legal] — if so, returns the highest such card to throw back!
  PlayingCard? _findRevengeThullaCard(
    PlayerMatchView view,
    List<PlayingCard> legal,
    Suit ledSuit,
    BotTableMemory? memory,
  ) {
    if (memory == null) return null;
    final pickupTargetId = _currentHighestLedPlayerId(view, ledSuit);
    if (pickupTargetId == null) return null;

    final receivedFromTarget = memory
        .thullasReceivedBy(view.viewerPlayerId)
        .where((r) => r.fromPlayerId == pickupTargetId)
        .map((r) => r.card.id)
        .toSet();
    if (receivedFromTarget.isEmpty) return null;

    final matching =
        legal.where((c) => receivedFromTarget.contains(c.id)).toList();
    if (matching.isEmpty) return null;
    // Prefer returning a high-value Thulla card (>= 8) or if it's our only choice from them
    matching.sort((a, b) => b.rank.value.compareTo(a.rank.value));
    if (matching.first.rank.value >= 8 || legal.last.rank.value - matching.first.rank.value <= 3) {
      return matching.first;
    }
    return null;
  }

  int _currentHighestLedRank(PlayerMatchView view, Suit ledSuit) {
    return view.currentTrick
        .where((p) => p.card.suit == ledSuit)
        .map((p) => p.card.rank.value)
        .fold<int>(0, (prev, r) => r > prev ? r : prev);
  }

  String? _currentHighestLedPlayerId(PlayerMatchView view, Suit ledSuit) {
    final ledPlays =
        view.currentTrick.where((p) => p.card.suit == ledSuit).toList();
    if (ledPlays.isEmpty) return null;
    ledPlays.sort((a, b) {
      final r = b.card.rank.value.compareTo(a.card.rank.value);
      if (r != 0) return r;
      return b.playOrder.compareTo(a.playOrder);
    });
    return ledPlays.first.playerId;
  }

  Map<Suit, List<PlayingCard>> _groupBySuit(List<PlayingCard> cards) {
    final map = <Suit, List<PlayingCard>>{};
    for (final c in cards) {
      map.putIfAbsent(c.suit, () => []).add(c);
    }
    return map;
  }
}
