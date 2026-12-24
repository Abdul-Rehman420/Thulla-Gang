import 'card_model.dart';
import 'game_event.dart';
import 'game_phase.dart';
import 'player_state.dart';
import 'rule_config.dart';

enum ResolutionStage {
  displaying,
  collecting;

  static ResolutionStage fromName(String name) =>
      ResolutionStage.values.firstWhere(
        (e) => e.name == name,
        orElse: () => ResolutionStage.displaying,
      );
}

/// Authoritative metadata for a trick currently being displayed/animated before table clear.
class PendingTrickResolution {
  const PendingTrickResolution({
    required this.resolutionId,
    required this.isThulla,
    required this.stage,
    required this.cardCount,
    this.winnerPlayerId,
    this.thullaActorPlayerId,
    this.thullaTargetPlayerId,
    this.thullaCard,
  });

  final String resolutionId;
  final bool isThulla;
  final ResolutionStage stage;
  final int cardCount;
  final String? winnerPlayerId;
  final String? thullaActorPlayerId;
  final String? thullaTargetPlayerId;
  final PlayingCard? thullaCard;

  PendingTrickResolution copyWith({ResolutionStage? stage}) =>
      PendingTrickResolution(
        resolutionId: resolutionId,
        isThulla: isThulla,
        stage: stage ?? this.stage,
        cardCount: cardCount,
        winnerPlayerId: winnerPlayerId,
        thullaActorPlayerId: thullaActorPlayerId,
        thullaTargetPlayerId: thullaTargetPlayerId,
        thullaCard: thullaCard,
      );

  Map<String, dynamic> toJson() => {
        'resolutionId': resolutionId,
        'isThulla': isThulla,
        'stage': stage.name,
        'cardCount': cardCount,
        if (winnerPlayerId != null) 'winnerPlayerId': winnerPlayerId,
        if (thullaActorPlayerId != null)
          'thullaActorPlayerId': thullaActorPlayerId,
        if (thullaTargetPlayerId != null)
          'thullaTargetPlayerId': thullaTargetPlayerId,
        if (thullaCard != null) 'thullaCard': thullaCard!.toJson(),
      };

  factory PendingTrickResolution.fromJson(Map<String, dynamic> json) =>
      PendingTrickResolution(
        resolutionId: json['resolutionId'] as String,
        isThulla: (json['isThulla'] as bool?) ?? false,
        stage: ResolutionStage.fromName(
          (json['stage'] as String?) ?? 'displaying',
        ),
        cardCount: (json['cardCount'] as int?) ?? 0,
        winnerPlayerId: json['winnerPlayerId'] as String?,
        thullaActorPlayerId: json['thullaActorPlayerId'] as String?,
        thullaTargetPlayerId: json['thullaTargetPlayerId'] as String?,
        thullaCard: json['thullaCard'] != null
            ? PlayingCard.fromJson(json['thullaCard'] as Map<String, dynamic>)
            : null,
      );
}

/// Authoritative state for interactive manual face-down card selection in the final stage.
class PendingCardSelection {
  const PendingCardSelection({
    required this.selectionId,
    required this.pickerPlayerId,
    required this.availableCount,
    required this.desiredNextLeaderId,
    this.sourcePlayerId,
    this.isFromDiscard = false,
    this.remainingPicks = 1,
  });

  final String selectionId;
  final String pickerPlayerId;
  final String? sourcePlayerId;
  final bool isFromDiscard;
  final int availableCount;
  final int remainingPicks;
  final String desiredNextLeaderId;

  Map<String, dynamic> toJson() => {
        'selectionId': selectionId,
        'pickerPlayerId': pickerPlayerId,
        if (sourcePlayerId != null) 'sourcePlayerId': sourcePlayerId,
        'isFromDiscard': isFromDiscard,
        'availableCount': availableCount,
        'remainingPicks': remainingPicks,
        'desiredNextLeaderId': desiredNextLeaderId,
      };

  factory PendingCardSelection.fromJson(Map<String, dynamic> json) =>
      PendingCardSelection(
        selectionId: json['selectionId'] as String,
        pickerPlayerId: json['pickerPlayerId'] as String,
        sourcePlayerId: json['sourcePlayerId'] as String?,
        isFromDiscard: (json['isFromDiscard'] as bool?) ?? false,
        availableCount: (json['availableCount'] as int?) ?? 0,
        remainingPicks: (json['remainingPicks'] as int?) ?? 1,
        desiredNextLeaderId: (json['desiredNextLeaderId'] as String?) ?? '',
      );
}

/// Active "Ask for Card" request from one player to another opponent.
class PendingCardRequest {
  const PendingCardRequest({
    required this.requestId,
    required this.requesterPlayerId,
    required this.targetPlayerId,
    required this.createdAtEpochMs,
  });

  final String requestId;
  final String requesterPlayerId;
  final String targetPlayerId;
  final int createdAtEpochMs;

  Map<String, dynamic> toJson() => {
        'requestId': requestId,
        'requesterPlayerId': requesterPlayerId,
        'targetPlayerId': targetPlayerId,
        'createdAtEpochMs': createdAtEpochMs,
      };

  factory PendingCardRequest.fromJson(Map<String, dynamic> json) =>
      PendingCardRequest(
        requestId: json['requestId'] as String,
        requesterPlayerId: json['requesterPlayerId'] as String,
        targetPlayerId: json['targetPlayerId'] as String,
        createdAtEpochMs: (json['createdAtEpochMs'] as int?) ?? 0,
      );
}

/// Complete authoritative match state stored ONLY on the host.
class MatchState {
  const MatchState({
    required this.matchId,
    required this.roomCode,
    required this.config,
    required this.phase,
    required this.players,
    required this.dealerIndex,
    required this.trickNumber,
    required this.isOpeningTrick,
    required this.isFinalTwoTrick,
    required this.trickParticipants,
    required this.currentTrick,
    required this.discardPile,
    required this.leaderPlayerId,
    required this.currentTurnPlayerId,
    required this.turnId,
    required this.stateVersion,
    required this.eventSequence,
    required this.startedAtEpochMs,
    this.ledSuit,
    this.completedAtEpochMs,
    this.bhabhiPlayerId,
    this.winnerPlayerId,
    this.totalThullas = 0,
    this.lastEvents = const [],
    this.processedActionIds = const {},
    this.pausedFromPhase,
    this.pauseReason,
    this.pendingResolution,
    this.pendingCardSelection,
    this.activeCardRequests = const [],
  });

  final String matchId;
  final String roomCode;
  final RuleConfig config;
  final GamePhase phase;
  final List<MatchPlayer> players;
  final int dealerIndex;
  final int trickNumber;
  final bool isOpeningTrick;
  final bool isFinalTwoTrick;

  /// Ordered player IDs expected to play in the current trick (snapshotted at trick start).
  final List<String> trickParticipants;
  final List<TrickPlay> currentTrick;
  final Suit? ledSuit;
  final List<PlayingCard> discardPile;
  final String leaderPlayerId;
  final String currentTurnPlayerId;
  final int turnId;
  final int stateVersion;
  final int eventSequence;
  final int startedAtEpochMs;
  final int? completedAtEpochMs;
  final String? bhabhiPlayerId;
  final String? winnerPlayerId;
  final int totalThullas;
  final List<MatchEvent> lastEvents;
  final Set<String> processedActionIds;
  final GamePhase? pausedFromPhase;
  final String? pauseReason;
  final PendingTrickResolution? pendingResolution;
  final PendingCardSelection? pendingCardSelection;
  final List<PendingCardRequest> activeCardRequests;

  bool get isResolvingTrick => pendingResolution != null;
  bool get isManualCardSelection =>
      phase == GamePhase.manualCardSelection && pendingCardSelection != null;

  List<MatchPlayer> get activePlayers =>
      players.where((p) => p.isActive).toList();

  MatchPlayer playerById(String id) =>
      players.firstWhere((p) => p.id == id);

  int seatIndexOf(String id) =>
      players.indexWhere((p) => p.id == id);

  int get nextFinishPosition =>
      players.where((p) => p.finishPosition != null).length + 1;

  MatchState copyWith({
    GamePhase? phase,
    List<MatchPlayer>? players,
    int? dealerIndex,
    int? trickNumber,
    bool? isOpeningTrick,
    bool? isFinalTwoTrick,
    List<String>? trickParticipants,
    List<TrickPlay>? currentTrick,
    Suit? ledSuit,
    bool clearLedSuit = false,
    List<PlayingCard>? discardPile,
    String? leaderPlayerId,
    String? currentTurnPlayerId,
    int? turnId,
    int? stateVersion,
    int? eventSequence,
    int? completedAtEpochMs,
    String? bhabhiPlayerId,
    String? winnerPlayerId,
    int? totalThullas,
    List<MatchEvent>? lastEvents,
    Set<String>? processedActionIds,
    GamePhase? pausedFromPhase,
    bool clearPause = false,
    String? pauseReason,
    PendingTrickResolution? pendingResolution,
    bool clearPendingResolution = false,
    PendingCardSelection? pendingCardSelection,
    bool clearPendingCardSelection = false,
    List<PendingCardRequest>? activeCardRequests,
  }) =>
      MatchState(
        matchId: matchId,
        roomCode: roomCode,
        config: config,
        phase: phase ?? this.phase,
        players: players ?? this.players,
        dealerIndex: dealerIndex ?? this.dealerIndex,
        trickNumber: trickNumber ?? this.trickNumber,
        isOpeningTrick: isOpeningTrick ?? this.isOpeningTrick,
        isFinalTwoTrick: isFinalTwoTrick ?? this.isFinalTwoTrick,
        trickParticipants: trickParticipants ?? this.trickParticipants,
        currentTrick: currentTrick ?? this.currentTrick,
        ledSuit: clearLedSuit ? null : (ledSuit ?? this.ledSuit),
        discardPile: discardPile ?? this.discardPile,
        leaderPlayerId: leaderPlayerId ?? this.leaderPlayerId,
        currentTurnPlayerId: currentTurnPlayerId ?? this.currentTurnPlayerId,
        turnId: turnId ?? this.turnId,
        stateVersion: stateVersion ?? this.stateVersion,
        eventSequence: eventSequence ?? this.eventSequence,
        startedAtEpochMs: startedAtEpochMs,
        completedAtEpochMs: completedAtEpochMs ?? this.completedAtEpochMs,
        bhabhiPlayerId: bhabhiPlayerId ?? this.bhabhiPlayerId,
        winnerPlayerId: winnerPlayerId ?? this.winnerPlayerId,
        totalThullas: totalThullas ?? this.totalThullas,
        lastEvents: lastEvents ?? this.lastEvents,
        processedActionIds: processedActionIds ?? this.processedActionIds,
        pausedFromPhase:
            clearPause ? null : (pausedFromPhase ?? this.pausedFromPhase),
        pauseReason: clearPause ? null : (pauseReason ?? this.pauseReason),
        pendingResolution: clearPendingResolution
            ? null
            : (pendingResolution ?? this.pendingResolution),
        pendingCardSelection: clearPendingCardSelection
            ? null
            : (pendingCardSelection ?? this.pendingCardSelection),
        activeCardRequests: activeCardRequests ?? this.activeCardRequests,
      );

  Map<String, dynamic> toJson() => {
        'matchId': matchId,
        'roomCode': roomCode,
        'config': config.toJson(),
        'phase': phase.name,
        'players': players.map((p) => p.toJson()).toList(),
        'dealerIndex': dealerIndex,
        'trickNumber': trickNumber,
        'isOpeningTrick': isOpeningTrick,
        'isFinalTwoTrick': isFinalTwoTrick,
        'trickParticipants': trickParticipants,
        'currentTrick': currentTrick.map((t) => t.toJson()).toList(),
        'ledSuit': ledSuit?.code,
        'discardPile': discardPile.map((c) => c.toJson()).toList(),
        'leaderPlayerId': leaderPlayerId,
        'currentTurnPlayerId': currentTurnPlayerId,
        'turnId': turnId,
        'stateVersion': stateVersion,
        'eventSequence': eventSequence,
        'startedAtEpochMs': startedAtEpochMs,
        'completedAtEpochMs': completedAtEpochMs,
        'bhabhiPlayerId': bhabhiPlayerId,
        'winnerPlayerId': winnerPlayerId,
        'totalThullas': totalThullas,
        'lastEvents': lastEvents.map((e) => e.toJson()).toList(),
        'pausedFromPhase': pausedFromPhase?.name,
        'pauseReason': pauseReason,
        if (pendingResolution != null)
          'pendingResolution': pendingResolution!.toJson(),
        if (pendingCardSelection != null)
          'pendingCardSelection': pendingCardSelection!.toJson(),
        if (activeCardRequests.isNotEmpty)
          'activeCardRequests':
              activeCardRequests.map((r) => r.toJson()).toList(),
      };

  factory MatchState.fromJson(Map<String, dynamic> json) => MatchState(
        matchId: json['matchId'] as String,
        roomCode: json['roomCode'] as String,
        config: RuleConfig.fromJson(json['config'] as Map<String, dynamic>),
        phase: GamePhase.fromName(json['phase'] as String),
        players: (json['players'] as List<dynamic>)
            .map((e) => MatchPlayer.fromJson(e as Map<String, dynamic>))
            .toList(),
        dealerIndex: json['dealerIndex'] as int,
        trickNumber: json['trickNumber'] as int,
        isOpeningTrick: json['isOpeningTrick'] as bool,
        isFinalTwoTrick: json['isFinalTwoTrick'] as bool,
        trickParticipants: (json['trickParticipants'] as List<dynamic>)
            .map((e) => e as String)
            .toList(),
        currentTrick: (json['currentTrick'] as List<dynamic>)
            .map((e) => TrickPlay.fromJson(e as Map<String, dynamic>))
            .toList(),
        ledSuit: json['ledSuit'] != null
            ? Suit.fromCode(json['ledSuit'] as String)
            : null,
        discardPile: (json['discardPile'] as List<dynamic>)
            .map((e) => PlayingCard.fromJson(e as Map<String, dynamic>))
            .toList(),
        leaderPlayerId: json['leaderPlayerId'] as String,
        currentTurnPlayerId: json['currentTurnPlayerId'] as String,
        turnId: json['turnId'] as int,
        stateVersion: json['stateVersion'] as int,
        eventSequence: json['eventSequence'] as int,
        startedAtEpochMs: json['startedAtEpochMs'] as int,
        completedAtEpochMs: json['completedAtEpochMs'] as int?,
        bhabhiPlayerId: json['bhabhiPlayerId'] as String?,
        winnerPlayerId: json['winnerPlayerId'] as String?,
        totalThullas: (json['totalThullas'] as int?) ?? 0,
        lastEvents: (json['lastEvents'] as List<dynamic>? ?? const [])
            .map((e) => MatchEvent.fromJson(e as Map<String, dynamic>))
            .toList(),
        pausedFromPhase: json['pausedFromPhase'] != null
            ? GamePhase.fromName(json['pausedFromPhase'] as String)
            : null,
        pauseReason: json['pauseReason'] as String?,
        pendingResolution: json['pendingResolution'] != null
            ? PendingTrickResolution.fromJson(
                json['pendingResolution'] as Map<String, dynamic>,
              )
            : null,
        pendingCardSelection: json['pendingCardSelection'] != null
            ? PendingCardSelection.fromJson(
                json['pendingCardSelection'] as Map<String, dynamic>,
              )
            : null,
        activeCardRequests: (json['activeCardRequests'] as List<dynamic>? ??
                const [])
            .map((e) => PendingCardRequest.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

/// Hidden-hand-safe view projected for a specific player.
class PlayerMatchView {
  const PlayerMatchView({
    required this.matchId,
    required this.roomCode,
    required this.viewerPlayerId,
    required this.config,
    required this.phase,
    required this.myHand,
    required this.legalCardIds,
    required this.players,
    required this.dealerIndex,
    required this.trickNumber,
    required this.isOpeningTrick,
    required this.isFinalTwoTrick,
    required this.currentTrick,
    required this.discardCount,
    required this.leaderPlayerId,
    required this.currentTurnPlayerId,
    required this.turnId,
    required this.stateVersion,
    required this.startedAtEpochMs,
    this.ledSuit,
    this.completedAtEpochMs,
    this.bhabhiPlayerId,
    this.winnerPlayerId,
    this.totalThullas = 0,
    this.lastEvents = const [],
    this.pauseReason,
    this.pendingResolution,
    this.pendingCardSelection,
    this.activeCardRequests = const [],
  });

  final String matchId;
  final String roomCode;
  final String viewerPlayerId;
  final RuleConfig config;
  final GamePhase phase;
  final List<PlayingCard> myHand;
  final Set<String> legalCardIds;
  final List<PublicPlayerView> players;
  final int dealerIndex;
  final int trickNumber;
  final bool isOpeningTrick;
  final bool isFinalTwoTrick;
  final List<TrickPlay> currentTrick;
  final int discardCount;
  final Suit? ledSuit;
  final String leaderPlayerId;
  final String currentTurnPlayerId;
  final int turnId;
  final int stateVersion;
  final int startedAtEpochMs;
  final int? completedAtEpochMs;
  final String? bhabhiPlayerId;
  final String? winnerPlayerId;
  final int totalThullas;
  final List<MatchEvent> lastEvents;
  final String? pauseReason;
  final PendingTrickResolution? pendingResolution;
  final PendingCardSelection? pendingCardSelection;
  final List<PendingCardRequest> activeCardRequests;

  bool get isResolvingTrick => pendingResolution != null;
  bool get isManualCardSelection =>
      phase == GamePhase.manualCardSelection && pendingCardSelection != null;
  bool get isMyManualSelection =>
      isManualCardSelection &&
      pendingCardSelection!.pickerPlayerId == viewerPlayerId;

  bool get isMyTurn =>
      phase.isPlayablePhase &&
      pendingResolution == null &&
      pendingCardSelection == null &&
      currentTurnPlayerId == viewerPlayerId;

  Map<String, dynamic> toJson() => {
        'matchId': matchId,
        'roomCode': roomCode,
        'viewerPlayerId': viewerPlayerId,
        'config': config.toJson(),
        'phase': phase.name,
        'myHand': myHand.map((c) => c.toJson()).toList(),
        'legalCardIds': legalCardIds.toList(),
        'players': players.map((p) => p.toJson()).toList(),
        'dealerIndex': dealerIndex,
        'trickNumber': trickNumber,
        'isOpeningTrick': isOpeningTrick,
        'isFinalTwoTrick': isFinalTwoTrick,
        'currentTrick': currentTrick.map((t) => t.toJson()).toList(),
        'discardCount': discardCount,
        'ledSuit': ledSuit?.code,
        'leaderPlayerId': leaderPlayerId,
        'currentTurnPlayerId': currentTurnPlayerId,
        'turnId': turnId,
        'stateVersion': stateVersion,
        'startedAtEpochMs': startedAtEpochMs,
        'completedAtEpochMs': completedAtEpochMs,
        'bhabhiPlayerId': bhabhiPlayerId,
        'winnerPlayerId': winnerPlayerId,
        'totalThullas': totalThullas,
        'lastEvents': lastEvents.map((e) => e.toJson()).toList(),
        'pauseReason': pauseReason,
        if (pendingResolution != null)
          'pendingResolution': pendingResolution!.toJson(),
        if (pendingCardSelection != null)
          'pendingCardSelection': pendingCardSelection!.toJson(),
        if (activeCardRequests.isNotEmpty)
          'activeCardRequests':
              activeCardRequests.map((r) => r.toJson()).toList(),
      };

  factory PlayerMatchView.fromJson(Map<String, dynamic> json) =>
      PlayerMatchView(
        matchId: json['matchId'] as String,
        roomCode: json['roomCode'] as String,
        viewerPlayerId: json['viewerPlayerId'] as String,
        config: RuleConfig.fromJson(json['config'] as Map<String, dynamic>),
        phase: GamePhase.fromName(json['phase'] as String),
        myHand: (json['myHand'] as List<dynamic>)
            .map((e) => PlayingCard.fromJson(e as Map<String, dynamic>))
            .toList(),
        legalCardIds: (json['legalCardIds'] as List<dynamic>)
            .map((e) => e as String)
            .toSet(),
        players: (json['players'] as List<dynamic>)
            .map((e) => PublicPlayerView.fromJson(e as Map<String, dynamic>))
            .toList(),
        dealerIndex: json['dealerIndex'] as int,
        trickNumber: json['trickNumber'] as int,
        isOpeningTrick: json['isOpeningTrick'] as bool,
        isFinalTwoTrick: json['isFinalTwoTrick'] as bool,
        currentTrick: (json['currentTrick'] as List<dynamic>)
            .map((e) => TrickPlay.fromJson(e as Map<String, dynamic>))
            .toList(),
        discardCount: json['discardCount'] as int,
        ledSuit: json['ledSuit'] != null
            ? Suit.fromCode(json['ledSuit'] as String)
            : null,
        leaderPlayerId: json['leaderPlayerId'] as String,
        currentTurnPlayerId: json['currentTurnPlayerId'] as String,
        turnId: json['turnId'] as int,
        stateVersion: json['stateVersion'] as int,
        startedAtEpochMs: json['startedAtEpochMs'] as int,
        completedAtEpochMs: json['completedAtEpochMs'] as int?,
        bhabhiPlayerId: json['bhabhiPlayerId'] as String?,
        winnerPlayerId: json['winnerPlayerId'] as String?,
        totalThullas: (json['totalThullas'] as int?) ?? 0,
        lastEvents: (json['lastEvents'] as List<dynamic>? ?? const [])
            .map((e) => MatchEvent.fromJson(e as Map<String, dynamic>))
            .toList(),
        pauseReason: json['pauseReason'] as String?,
        pendingResolution: json['pendingResolution'] != null
            ? PendingTrickResolution.fromJson(
                json['pendingResolution'] as Map<String, dynamic>,
              )
            : null,
        pendingCardSelection: json['pendingCardSelection'] != null
            ? PendingCardSelection.fromJson(
                json['pendingCardSelection'] as Map<String, dynamic>,
              )
            : null,
        activeCardRequests: (json['activeCardRequests'] as List<dynamic>? ??
                const [])
            .map((e) => PendingCardRequest.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}
