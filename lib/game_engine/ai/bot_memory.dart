import '../models/card_model.dart';
import '../models/game_event.dart';

/// Record of a specific Thulla card received by a player from another player.
class ThullaMemoryRecord {
  const ThullaMemoryRecord({
    required this.card,
    required this.fromPlayerId,
    required this.receiverPlayerId,
    required this.ledSuit,
    required this.trickNumber,
  });

  final PlayingCard card;
  final String fromPlayerId;
  final String receiverPlayerId;
  final Suit ledSuit;
  final int trickNumber;
}

/// Fair, public-information-only memory shared by AI bots during a match.
///
/// Tracks ONLY events every human player at the table can observe:
/// - Which exact Thulla card each player received and from whom.
/// - Which publicly played cards each player picked up in Thulla tricks.
/// - Which suits each player has shown a void in (by playing off-suit).
/// - Which cards have been permanently discarded in clean tricks.
///
/// Never accesses or stores any player's unrevealed dealt hand.
class BotTableMemory {
  final Map<String, Set<Suit>> _knownVoidSuits = {};
  final Map<String, List<PlayingCard>> _knownPickedCards = {};
  final Map<String, List<ThullaMemoryRecord>> _receivedThullas = {};
  final Set<String> _discardedCardIds = {};

  void reset() {
    _knownVoidSuits.clear();
    _knownPickedCards.clear();
    _receivedThullas.clear();
    _discardedCardIds.clear();
  }

  /// Records a publicly played card onto the table.
  void recordCardPlayed({
    required String playerId,
    required PlayingCard card,
    required Suit ledSuit,
    required bool isOffSuit,
  }) {
    if (isOffSuit) {
      _knownVoidSuits.putIfAbsent(playerId, () => <Suit>{}).add(ledSuit);
    }
    // If this player was known to hold this card from a prior pickup, remove it now that it's played
    _knownPickedCards[playerId]?.removeWhere((c) => c.id == card.id);
    _receivedThullas[playerId]?.removeWhere((r) => r.card.id == card.id);
  }

  /// Records a completed clean trick moved to the discard pile.
  void recordCleanTrickDiscarded(List<TrickPlay> trick) {
    for (final play in trick) {
      _discardedCardIds.add(play.card.id);
    }
  }

  /// Records a Thulla pickup: [receiverPlayerId] picks up all [trick] cards
  /// triggered by [giverPlayerId] throwing [thullaCard] on [ledSuit].
  void recordThullaPickup({
    required String giverPlayerId,
    required String receiverPlayerId,
    required PlayingCard thullaCard,
    required Suit ledSuit,
    required List<TrickPlay> trick,
    required int trickNumber,
  }) {
    // Giver is known void in ledSuit
    _knownVoidSuits.putIfAbsent(giverPlayerId, () => <Suit>{}).add(ledSuit);

    // Receiver now holds every card in the trick publicly!
    final pickedList =
        _knownPickedCards.putIfAbsent(receiverPlayerId, () => <PlayingCard>[]);
    final receiverVoids = _knownVoidSuits[receiverPlayerId];
    for (final play in trick) {
      if (!pickedList.any((c) => c.id == play.card.id)) {
        pickedList.add(play.card);
      }
      // If receiver was previously void in this card's suit, they aren't void anymore!
      receiverVoids?.remove(play.card.suit);
    }

    // Remember specifically WHICH Thulla card receiver got from WHICH person!
    _receivedThullas
        .putIfAbsent(receiverPlayerId, () => <ThullaMemoryRecord>[])
        .add(
          ThullaMemoryRecord(
            card: thullaCard,
            fromPlayerId: giverPlayerId,
            receiverPlayerId: receiverPlayerId,
            ledSuit: ledSuit,
            trickNumber: trickNumber,
          ),
        );
  }

  /// Returns all Thulla cards [playerId] currently still holds that were received from opponents.
  List<ThullaMemoryRecord> thullasReceivedBy(String playerId) =>
      List<ThullaMemoryRecord>.unmodifiable(
        _receivedThullas[playerId] ?? const [],
      );

  /// Returns whether [playerId] previously received a Thulla from [giverPlayerId] in this match.
  bool receivedThullaFrom(String playerId, String giverPlayerId) =>
      (_receivedThullas[playerId] ?? const [])
          .any((r) => r.fromPlayerId == giverPlayerId);

  /// Returns all known cards [playerId] picked up publicly and hasn't played yet.
  List<PlayingCard> knownCardsHeldBy(String playerId) =>
      List<PlayingCard>.unmodifiable(_knownPickedCards[playerId] ?? const []);

  /// Returns known void suits for [playerId].
  Set<Suit> knownVoidSuitsOf(String playerId) =>
      Set<Suit>.unmodifiable(_knownVoidSuits[playerId] ?? const {});

  /// Returns true if any active player in [otherPlayerIds] is known to be void in [suit].
  bool isAnyOpponentVoidIn(Suit suit, Iterable<String> otherPlayerIds) {
    for (final id in otherPlayerIds) {
      if (_knownVoidSuits[id]?.contains(suit) == true) return true;
    }
    return false;
  }

  /// Returns the count of cards strictly higher than [card] in the same suit
  /// that have NOT been discarded AND are NOT in [myHandIds] (full 52-card counting!).
  int remainingHigherCardsInSuit(
    PlayingCard card, {
    Set<String> myHandIds = const {},
  }) {
    var count = 0;
    for (final rank in Rank.values) {
      if (rank.value > card.rank.value) {
        final higherId = 'd0_${rank.code}${card.suit.code}';
        if (!_discardedCardIds.contains(higherId) &&
            !myHandIds.contains(higherId)) {
          count++;
        }
      }
    }
    return count;
  }

  /// Returns true if [card] is currently the highest un-discarded card of its suit.
  bool isHighestRemainingInSuit(
    PlayingCard card, {
    Set<String> myHandIds = const {},
  }) =>
      remainingHigherCardsInSuit(card, myHandIds: myHandIds) == 0;

  /// Returns the highest known picked-up card rank of [suit] held by any player in [otherPlayerIds].
  int highestKnownOpponentRankInSuit(Suit suit, Iterable<String> otherPlayerIds) {
    var maxRank = 0;
    for (final id in otherPlayerIds) {
      for (final c in _knownPickedCards[id] ?? const <PlayingCard>[]) {
        if (c.suit == suit && c.rank.value > maxRank) {
          maxRank = c.rank.value;
        }
      }
    }
    return maxRank;
  }
}
