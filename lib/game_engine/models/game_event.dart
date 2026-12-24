import 'card_model.dart';

class TrickPlay {
  const TrickPlay({
    required this.playerId,
    required this.card,
    required this.playOrder,
    this.isOffSuit = false,
  });

  final String playerId;
  final PlayingCard card;
  final int playOrder;
  final bool isOffSuit;

  Map<String, dynamic> toJson() => {
        'playerId': playerId,
        'card': card.toJson(),
        'playOrder': playOrder,
        'isOffSuit': isOffSuit,
      };

  factory TrickPlay.fromJson(Map<String, dynamic> json) => TrickPlay(
        playerId: json['playerId'] as String,
        card: PlayingCard.fromJson(json['card'] as Map<String, dynamic>),
        playOrder: json['playOrder'] as int,
        isOffSuit: (json['isOffSuit'] as bool?) ?? false,
      );
}

enum MatchEventType {
  matchStarted,
  cardPlayed,
  cleanTrick,
  thullaTriggered,
  cardsPickedUp,
  playerSafe,
  powerDraw,
  manualCardSelected,
  cardRequestAccepted,
  cardRequestDeclined,
  matchCompleted,
  turnTimeoutAutoPlay,
  matchPaused,
  matchResumed;

  static MatchEventType fromName(String name) =>
      MatchEventType.values.firstWhere(
        (e) => e.name == name,
        orElse: () => MatchEventType.cardPlayed,
      );
}

class MatchEvent {
  const MatchEvent({
    required this.type,
    required this.sequence,
    this.eventId = '',
    this.actorPlayerId,
    this.targetPlayerId,
    this.card,
    this.cardCount,
    this.message,
  });

  final MatchEventType type;
  final int sequence;
  final String eventId;
  final String? actorPlayerId;
  final String? targetPlayerId;
  final PlayingCard? card;
  final int? cardCount;
  final String? message;

  Map<String, dynamic> toJson() => {
        'type': type.name,
        'sequence': sequence,
        if (eventId.isNotEmpty) 'eventId': eventId,
        if (actorPlayerId != null) 'actorPlayerId': actorPlayerId,
        if (targetPlayerId != null) 'targetPlayerId': targetPlayerId,
        if (card != null) 'card': card!.toJson(),
        if (cardCount != null) 'cardCount': cardCount,
        if (message != null) 'message': message,
      };

  factory MatchEvent.fromJson(Map<String, dynamic> json) => MatchEvent(
        type: MatchEventType.fromName(json['type'] as String),
        sequence: json['sequence'] as int,
        eventId: (json['eventId'] as String?) ?? '',
        actorPlayerId: json['actorPlayerId'] as String?,
        targetPlayerId: json['targetPlayerId'] as String?,
        card: json['card'] != null
            ? PlayingCard.fromJson(json['card'] as Map<String, dynamic>)
            : null,
        cardCount: json['cardCount'] as int?,
        message: json['message'] as String?,
      );
}
