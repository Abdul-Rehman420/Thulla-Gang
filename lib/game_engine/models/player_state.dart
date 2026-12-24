import 'card_model.dart';

enum PlayerStatus {
  active,
  safe,
  bhabhi;

  static PlayerStatus fromName(String name) =>
      PlayerStatus.values.firstWhere(
        (e) => e.name == name,
        orElse: () => PlayerStatus.active,
      );
}

class PlayerMatchStats {
  const PlayerMatchStats({
    this.thullasGiven = 0,
    this.thullasReceived = 0,
    this.cardsCollected = 0,
    this.largestPickup = 0,
    this.tricksWon = 0,
  });

  final int thullasGiven;
  final int thullasReceived;
  final int cardsCollected;
  final int largestPickup;
  final int tricksWon;

  PlayerMatchStats copyWith({
    int? thullasGiven,
    int? thullasReceived,
    int? cardsCollected,
    int? largestPickup,
    int? tricksWon,
  }) =>
      PlayerMatchStats(
        thullasGiven: thullasGiven ?? this.thullasGiven,
        thullasReceived: thullasReceived ?? this.thullasReceived,
        cardsCollected: cardsCollected ?? this.cardsCollected,
        largestPickup: largestPickup ?? this.largestPickup,
        tricksWon: tricksWon ?? this.tricksWon,
      );

  Map<String, dynamic> toJson() => {
        'thullasGiven': thullasGiven,
        'thullasReceived': thullasReceived,
        'cardsCollected': cardsCollected,
        'largestPickup': largestPickup,
        'tricksWon': tricksWon,
      };

  factory PlayerMatchStats.fromJson(Map<String, dynamic> json) =>
      PlayerMatchStats(
        thullasGiven: (json['thullasGiven'] as int?) ?? 0,
        thullasReceived: (json['thullasReceived'] as int?) ?? 0,
        cardsCollected: (json['cardsCollected'] as int?) ?? 0,
        largestPickup: (json['largestPickup'] as int?) ?? 0,
        tricksWon: (json['tricksWon'] as int?) ?? 0,
      );
}

/// Authoritative server-side player model (contains private hand).
class MatchPlayer {
  const MatchPlayer({
    required this.id,
    required this.seatIndex,
    required this.name,
    required this.avatarId,
    required this.hand,
    this.status = PlayerStatus.active,
    this.finishPosition,
    this.connected = true,
    this.isHost = false,
    this.isBot = false,
    this.stats = const PlayerMatchStats(),
  });

  final String id;
  final int seatIndex;
  final String name;
  final String avatarId;
  final List<PlayingCard> hand;
  final PlayerStatus status;
  final int? finishPosition;
  final bool connected;
  final bool isHost;
  final bool isBot;
  final PlayerMatchStats stats;

  bool get isActive => status == PlayerStatus.active;
  bool get isSafe => status == PlayerStatus.safe;
  bool get isBhabhi => status == PlayerStatus.bhabhi;

  MatchPlayer copyWith({
    int? seatIndex,
    String? name,
    String? avatarId,
    List<PlayingCard>? hand,
    PlayerStatus? status,
    int? finishPosition,
    bool clearFinishPosition = false,
    bool? connected,
    bool? isHost,
    bool? isBot,
    PlayerMatchStats? stats,
  }) =>
      MatchPlayer(
        id: id,
        seatIndex: seatIndex ?? this.seatIndex,
        name: name ?? this.name,
        avatarId: avatarId ?? this.avatarId,
        hand: hand ?? this.hand,
        status: status ?? this.status,
        finishPosition:
            clearFinishPosition ? null : (finishPosition ?? this.finishPosition),
        connected: connected ?? this.connected,
        isHost: isHost ?? this.isHost,
        isBot: isBot ?? this.isBot,
        stats: stats ?? this.stats,
      );

  PublicPlayerView toPublicView() => PublicPlayerView(
        id: id,
        seatIndex: seatIndex,
        name: name,
        avatarId: avatarId,
        cardCount: hand.length,
        status: status,
        finishPosition: finishPosition,
        connected: connected,
        isHost: isHost,
        isBot: isBot,
        stats: stats,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'seatIndex': seatIndex,
        'name': name,
        'avatarId': avatarId,
        'hand': hand.map((c) => c.toJson()).toList(),
        'status': status.name,
        'finishPosition': finishPosition,
        'connected': connected,
        'isHost': isHost,
        'isBot': isBot,
        'stats': stats.toJson(),
      };

  factory MatchPlayer.fromJson(Map<String, dynamic> json) => MatchPlayer(
        id: json['id'] as String,
        seatIndex: json['seatIndex'] as int,
        name: json['name'] as String,
        avatarId: json['avatarId'] as String,
        hand: (json['hand'] as List<dynamic>)
            .map((e) => PlayingCard.fromJson(e as Map<String, dynamic>))
            .toList(),
        status: PlayerStatus.fromName(json['status'] as String),
        finishPosition: json['finishPosition'] as int?,
        connected: (json['connected'] as bool?) ?? true,
        isHost: (json['isHost'] as bool?) ?? false,
        isBot: (json['isBot'] as bool?) ?? false,
        stats: json['stats'] != null
            ? PlayerMatchStats.fromJson(json['stats'] as Map<String, dynamic>)
            : const PlayerMatchStats(),
      );
}

/// Public view of a player sent to clients (NEVER includes hand cards).
class PublicPlayerView {
  const PublicPlayerView({
    required this.id,
    required this.seatIndex,
    required this.name,
    required this.avatarId,
    required this.cardCount,
    required this.status,
    required this.finishPosition,
    required this.connected,
    required this.isHost,
    this.isBot = false,
    required this.stats,
  });

  final String id;
  final int seatIndex;
  final String name;
  final String avatarId;
  final int cardCount;
  final PlayerStatus status;
  final int? finishPosition;
  final bool connected;
  final bool isHost;
  final bool isBot;
  final PlayerMatchStats stats;

  bool get isActive => status == PlayerStatus.active;
  bool get isSafe => status == PlayerStatus.safe;
  bool get isBhabhi => status == PlayerStatus.bhabhi;

  Map<String, dynamic> toJson() => {
        'id': id,
        'seatIndex': seatIndex,
        'name': name,
        'avatarId': avatarId,
        'cardCount': cardCount,
        'status': status.name,
        'finishPosition': finishPosition,
        'connected': connected,
        'isHost': isHost,
        'isBot': isBot,
        'stats': stats.toJson(),
      };

  factory PublicPlayerView.fromJson(Map<String, dynamic> json) =>
      PublicPlayerView(
        id: json['id'] as String,
        seatIndex: json['seatIndex'] as int,
        name: json['name'] as String,
        avatarId: json['avatarId'] as String,
        cardCount: json['cardCount'] as int,
        status: PlayerStatus.fromName(json['status'] as String),
        finishPosition: json['finishPosition'] as int?,
        connected: (json['connected'] as bool?) ?? true,
        isHost: (json['isHost'] as bool?) ?? false,
        isBot: (json['isBot'] as bool?) ?? false,
        stats: json['stats'] != null
            ? PlayerMatchStats.fromJson(json['stats'] as Map<String, dynamic>)
            : const PlayerMatchStats(),
      );
}
