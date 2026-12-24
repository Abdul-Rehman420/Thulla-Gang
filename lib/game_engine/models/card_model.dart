enum Suit {
  spades,
  hearts,
  diamonds,
  clubs;

  String get code {
    switch (this) {
      case Suit.spades:
        return 'S';
      case Suit.hearts:
        return 'H';
      case Suit.diamonds:
        return 'D';
      case Suit.clubs:
        return 'C';
    }
  }

  String get symbol {
    switch (this) {
      case Suit.spades:
        return '♠';
      case Suit.hearts:
        return '♥';
      case Suit.diamonds:
        return '♦';
      case Suit.clubs:
        return '♣';
    }
  }

  String get displayName {
    switch (this) {
      case Suit.spades:
        return 'Spades';
      case Suit.hearts:
        return 'Hearts';
      case Suit.diamonds:
        return 'Diamonds';
      case Suit.clubs:
        return 'Clubs';
    }
  }

  bool get isRed => this == Suit.hearts || this == Suit.diamonds;

  static Suit fromCode(String code) {
    switch (code.toUpperCase()) {
      case 'S':
        return Suit.spades;
      case 'H':
        return Suit.hearts;
      case 'D':
        return Suit.diamonds;
      case 'C':
        return Suit.clubs;
      default:
        throw ArgumentError('Unknown suit code: $code');
    }
  }
}

enum Rank {
  two(2, '2'),
  three(3, '3'),
  four(4, '4'),
  five(5, '5'),
  six(6, '6'),
  seven(7, '7'),
  eight(8, '8'),
  nine(9, '9'),
  ten(10, '10'),
  jack(11, 'J'),
  queen(12, 'Q'),
  king(13, 'K'),
  ace(14, 'A');

  const Rank(this.value, this.code);

  final int value;
  final String code;

  static Rank fromCode(String code) {
    final upper = code.toUpperCase();
    for (final r in Rank.values) {
      if (r.code == upper) return r;
    }
    throw ArgumentError('Unknown rank code: $code');
  }
}

class PlayingCard {
  const PlayingCard({
    required this.id,
    required this.suit,
    required this.rank,
    this.deckIndex = 0,
  });

  /// Unique physical card identifier, e.g. "d0_AS" or "d1_AS".
  final String id;
  final Suit suit;
  final Rank rank;
  final int deckIndex;

  /// Asset filename key without extension, e.g. "AS", "10H", "2C".
  String get assetKey => '${rank.code}${suit.code}';

  bool get isOpeningAceOfSpades =>
      deckIndex == 0 && suit == Suit.spades && rank == Rank.ace;

  Map<String, dynamic> toJson() => {
        'id': id,
        'suit': suit.code,
        'rank': rank.code,
        'deckIndex': deckIndex,
      };

  factory PlayingCard.fromJson(Map<String, dynamic> json) => PlayingCard(
        id: json['id'] as String,
        suit: Suit.fromCode(json['suit'] as String),
        rank: Rank.fromCode(json['rank'] as String),
        deckIndex: (json['deckIndex'] as int?) ?? 0,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is PlayingCard && other.id == id);

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => id;
}

class DeckBuilder {
  static List<PlayingCard> buildDeck({bool doubleDeck = false}) {
    final copies = doubleDeck ? 2 : 1;
    final cards = <PlayingCard>[];
    for (var d = 0; d < copies; d++) {
      for (final suit in Suit.values) {
        for (final rank in Rank.values) {
          cards.add(
            PlayingCard(
              id: 'd${d}_${rank.code}${suit.code}',
              suit: suit,
              rank: rank,
              deckIndex: d,
            ),
          );
        }
      }
    }
    return cards;
  }
}
