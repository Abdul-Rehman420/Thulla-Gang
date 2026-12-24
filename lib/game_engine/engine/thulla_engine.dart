import 'dart:math';

import '../models/card_model.dart';
import '../models/game_event.dart';
import '../models/game_phase.dart';
import '../models/match_state.dart';
import '../models/player_state.dart';
import '../models/rule_config.dart';

class LobbyPlayerSeed {
  const LobbyPlayerSeed({
    required this.id,
    required this.name,
    required this.avatarId,
    this.isHost = false,
    this.isBot = false,
    this.connected = true,
  });

  final String id;
  final String name;
  final String avatarId;
  final bool isHost;
  final bool isBot;
  final bool connected;
}

class MoveValidationResult {
  const MoveValidationResult.valid()
      : isValid = true,
        errorCode = null,
        errorMessage = null;

  const MoveValidationResult.invalid(this.errorCode, this.errorMessage)
      : isValid = false;

  final bool isValid;
  final String? errorCode;
  final String? errorMessage;
}

class EngineResult {
  const EngineResult.ok(this.state, this.events)
      : isSuccess = true,
        errorCode = null,
        errorMessage = null;

  const EngineResult.error(this.errorCode, this.errorMessage)
      : isSuccess = false,
        state = null,
        events = const [];

  final bool isSuccess;
  final MatchState? state;
  final List<MatchEvent> events;
  final String? errorCode;
  final String? errorMessage;
}

/// Pure Dart, deterministic, host-authoritative Thulla/Bhabhi rules engine.
class ThullaEngine {
  const ThullaEngine();

  /// Creates and deals a brand new match.
  MatchState startMatch({
    required String matchId,
    required String roomCode,
    required List<LobbyPlayerSeed> seeds,
    required RuleConfig config,
    int dealerIndex = 0,
    Random? random,
    int? nowEpochMs,
  }) {
    if (seeds.length < 2 || seeds.length > 7) {
      throw ArgumentError('Thulla requires between 2 and 7 players.');
    }

    final rng = random ?? Random.secure();
    final useDoubleDeck = config.effectiveDoubleDeck(seeds.length);
    final deck = DeckBuilder.buildDeck(doubleDeck: useDoubleDeck);

    // Fisher-Yates shuffle
    for (var i = deck.length - 1; i > 0; i--) {
      final j = rng.nextInt(i + 1);
      final tmp = deck[i];
      deck[i] = deck[j];
      deck[j] = tmp;
    }

    final n = seeds.length;
    final normalizedDealer = dealerIndex % n;
    final hands = List<List<PlayingCard>>.generate(n, (_) => []);

    // Deal clockwise starting from player left of dealer
    var targetSeat = (normalizedDealer + 1) % n;
    for (final card in deck) {
      hands[targetSeat].add(card);
      targetSeat = (targetSeat + 1) % n;
    }

    final players = <MatchPlayer>[];
    String? openingLeaderId;
    for (var i = 0; i < n; i++) {
      final s = seeds[i];
      if (hands[i].any((c) => c.isOpeningAceOfSpades)) {
        openingLeaderId = s.id;
      }
      players.add(
        MatchPlayer(
          id: s.id,
          seatIndex: i,
          name: s.name,
          avatarId: s.avatarId,
          hand: List<PlayingCard>.unmodifiable(hands[i]),
          isHost: s.isHost,
          isBot: s.isBot,
          connected: s.connected,
        ),
      );
    }

    openingLeaderId ??= players[0].id;
    final participants = _clockwiseActiveIds(players, openingLeaderId);
    final isFinalTwo = players.length == 2;
    final startTs = nowEpochMs ?? DateTime.now().millisecondsSinceEpoch;

    final startEvent = MatchEvent(
      type: MatchEventType.matchStarted,
      sequence: 1,
      actorPlayerId: openingLeaderId,
      message: 'Match started! Ace of Spades leads.',
    );

    return MatchState(
      matchId: matchId,
      roomCode: roomCode,
      config: config,
      phase: GamePhase.openingTrick,
      players: List<MatchPlayer>.unmodifiable(players),
      dealerIndex: normalizedDealer,
      trickNumber: 1,
      isOpeningTrick: true,
      isFinalTwoTrick: isFinalTwo,
      trickParticipants: List<String>.unmodifiable(participants),
      currentTrick: const [],
      discardPile: const [],
      leaderPlayerId: openingLeaderId,
      currentTurnPlayerId: openingLeaderId,
      turnId: 1,
      stateVersion: 1,
      eventSequence: 1,
      startedAtEpochMs: startTs,
      lastEvents: [startEvent],
    );
  }

  /// Returns the set of legal card IDs the given player can play right now.
  Set<String> getLegalCardIds(MatchState state, String playerId) {
    if (!state.phase.isPlayablePhase) return const {};
    if (state.currentTurnPlayerId != playerId) return const {};

    final idx = state.seatIndexOf(playerId);
    if (idx < 0) return const {};
    final player = state.players[idx];
    if (!player.isActive || player.hand.isEmpty) return const {};

    // Opening trick lead MUST be d0_AS
    if (state.isOpeningTrick && state.currentTrick.isEmpty) {
      final hasAceSpades = player.hand.any((c) => c.isOpeningAceOfSpades);
      if (hasAceSpades) {
        return player.hand
            .where((c) => c.isOpeningAceOfSpades)
            .map((c) => c.id)
            .toSet();
      }
    }

    // Leading any standard trick: any card is legal
    if (state.currentTrick.isEmpty || state.ledSuit == null) {
      return player.hand.map((c) => c.id).toSet();
    }

    // Following: must follow ledSuit if held
    final matching =
        player.hand.where((c) => c.suit == state.ledSuit).toList();
    if (matching.isNotEmpty) {
      return matching.map((c) => c.id).toSet();
    }

    // No ledSuit in hand: any card is legal (off-suit / Thulla)
    return player.hand.map((c) => c.id).toSet();
  }

  MoveValidationResult validateMove(
    MatchState state,
    String playerId,
    String cardId, {
    String? actionId,
  }) {
    if (actionId != null && state.processedActionIds.contains(actionId)) {
      return const MoveValidationResult.invalid(
        'DUPLICATE_ACTION',
        'Action was already processed.',
      );
    }
    if (!state.phase.isPlayablePhase || state.pendingResolution != null) {
      return MoveValidationResult.invalid(
        'INVALID_PHASE',
        'Cannot play card during phase ${state.phase.name}.',
      );
    }
    if (state.currentTurnPlayerId != playerId) {
      return const MoveValidationResult.invalid(
        'NOT_YOUR_TURN',
        'It is not your turn.',
      );
    }

    final idx = state.seatIndexOf(playerId);
    if (idx < 0) {
      return const MoveValidationResult.invalid(
        'UNKNOWN_PLAYER',
        'Player not found in match.',
      );
    }
    final player = state.players[idx];
    if (!player.isActive) {
      return const MoveValidationResult.invalid(
        'PLAYER_NOT_ACTIVE',
        'Finished players cannot play.',
      );
    }
    if (!player.hand.any((c) => c.id == cardId)) {
      return const MoveValidationResult.invalid(
        'CARD_NOT_IN_HAND',
        'Card is not in player hand.',
      );
    }

    final legal = getLegalCardIds(state, playerId);
    if (!legal.contains(cardId)) {
      if (state.isOpeningTrick && state.currentTrick.isEmpty) {
        return const MoveValidationResult.invalid(
          'MUST_LEAD_ACE_SPADES',
          'You must lead the opening trick with the Ace of Spades.',
        );
      }
      return MoveValidationResult.invalid(
        'MUST_FOLLOW_SUIT',
        'You must follow ${state.ledSuit?.displayName ?? "the led suit"}.',
      );
    }

    return const MoveValidationResult.valid();
  }

  /// Applies a validated card play and resolves trick/Thulla/endgame deterministically.
  ///
  /// When [deferResolution] is true, completing a trick or triggering a Thulla enters
  /// a synchronized hold phase (`cleanTrickResolution` / `thullaResolution`) keeping all
  /// cards visible in `currentTrick` until [advanceResolutionToCollecting] and
  /// [commitTrickResolution] are invoked by the authoritative host timer.
  EngineResult playCard(
    MatchState state,
    String playerId,
    String cardId, {
    String? actionId,
    Random? random,
    int? nowEpochMs,
    bool deferResolution = false,
  }) {
    final validation = validateMove(state, playerId, cardId, actionId: actionId);
    if (!validation.isValid) {
      return EngineResult.error(
        validation.errorCode ?? 'INVALID_MOVE',
        validation.errorMessage ?? 'Invalid move.',
      );
    }

    final rng = random ?? Random.secure();
    final events = <MatchEvent>[];
    var seq = state.eventSequence;

    MatchEvent emit(
      MatchEventType type, {
      String? actor,
      String? target,
      PlayingCard? card,
      int? cardCount,
      String? message,
    }) {
      seq++;
      final ev = MatchEvent(
        type: type,
        sequence: seq,
        eventId: '${state.matchId}_ev_$seq',
        actorPlayerId: actor,
        targetPlayerId: target,
        card: card,
        cardCount: cardCount,
        message: message,
      );
      events.add(ev);
      return ev;
    }

    final players = List<MatchPlayer>.from(state.players);
    final pIdx = state.seatIndexOf(playerId);
    final actor = players[pIdx];
    final card = actor.hand.firstWhere((c) => c.id == cardId);
    final newHand = List<PlayingCard>.from(actor.hand)..removeWhere((c) => c.id == cardId);
    players[pIdx] = actor.copyWith(hand: List<PlayingCard>.unmodifiable(newHand));

    final ledSuit = state.ledSuit ?? card.suit;
    final isOffSuit = state.currentTrick.isNotEmpty && card.suit != ledSuit;
    final play = TrickPlay(
      playerId: playerId,
      card: card,
      playOrder: state.currentTrick.length,
      isOffSuit: isOffSuit,
    );
    final trick = List<TrickPlay>.from(state.currentTrick)..add(play);

    emit(
      MatchEventType.cardPlayed,
      actor: playerId,
      card: card,
      message: '${actor.name} played ${card.rank.code}${card.suit.symbol}',
    );

    final updatedActions = Set<String>.from(state.processedActionIds);
    if (actionId != null) updatedActions.add(actionId);

    // Check if Thulla triggers immediately on this off-suit play
    final openingProtected =
        state.isOpeningTrick && !state.config.firstTurnPickup;
    if (isOffSuit && !openingProtected) {
      if (deferResolution) {
        final pickupPlayerId = _determineThullaTargetId(
          state: state,
          players: players,
          trick: trick,
          ledSuit: ledSuit,
          thullaGiverId: playerId,
        );
        final targetName =
            players.firstWhere((p) => p.id == pickupPlayerId).name;
        emit(
          MatchEventType.thullaTriggered,
          actor: playerId,
          target: pickupPlayerId,
          card: card,
          cardCount: trick.length,
          message: 'THULLA! ${actor.name} hit $targetName!',
        );
        final resId =
            '${state.matchId}_res_${state.trickNumber}_${state.stateVersion + 1}';
        final holdState = state.copyWith(
          phase: GamePhase.thullaResolution,
          players: List<MatchPlayer>.unmodifiable(players),
          currentTrick: List<TrickPlay>.unmodifiable(trick),
          ledSuit: ledSuit,
          pendingResolution: PendingTrickResolution(
            resolutionId: resId,
            isThulla: true,
            stage: ResolutionStage.displaying,
            cardCount: trick.length,
            thullaActorPlayerId: playerId,
            thullaTargetPlayerId: pickupPlayerId,
            thullaCard: card,
          ),
          stateVersion: state.stateVersion + 1,
          eventSequence: seq,
          lastEvents: List<MatchEvent>.unmodifiable(events),
          processedActionIds: Set<String>.unmodifiable(updatedActions),
        );
        return EngineResult.ok(holdState, events);
      }
      return _resolveThulla(
        state: state,
        players: players,
        trick: trick,
        ledSuit: ledSuit,
        thullaGiverId: playerId,
        events: events,
        emit: emit,
        seqGetter: () => seq,
        updatedActions: updatedActions,
        nowEpochMs: nowEpochMs,
      );
    }

    // In >= 3 player tricks, if player just emptied their hand (and trick continues),
    // wait until trick finishes to evaluate empty-hand-power-pickup cleanly,
    // OR check if all trickParticipants have played.
    final nextParticipantIdx = trick.length;
    if (nextParticipantIdx < state.trickParticipants.length) {
      final nextPlayerId = state.trickParticipants[nextParticipantIdx];
      final nextState = state.copyWith(
        players: List<MatchPlayer>.unmodifiable(players),
        currentTrick: List<TrickPlay>.unmodifiable(trick),
        ledSuit: ledSuit,
        currentTurnPlayerId: nextPlayerId,
        turnId: state.turnId + 1,
        stateVersion: state.stateVersion + 1,
        eventSequence: seq,
        lastEvents: List<MatchEvent>.unmodifiable(events),
        processedActionIds: Set<String>.unmodifiable(updatedActions),
      );
      return EngineResult.ok(nextState, events);
    }

    // All participants in this trick have played!
    if (deferResolution) {
      final winnerId = _determineCleanTrickWinnerId(
        state: state,
        trick: trick,
        ledSuit: ledSuit,
      );
      final resId =
          '${state.matchId}_res_${state.trickNumber}_${state.stateVersion + 1}';
      final holdState = state.copyWith(
        phase: GamePhase.cleanTrickResolution,
        players: List<MatchPlayer>.unmodifiable(players),
        currentTrick: List<TrickPlay>.unmodifiable(trick),
        ledSuit: ledSuit,
        pendingResolution: PendingTrickResolution(
          resolutionId: resId,
          isThulla: false,
          stage: ResolutionStage.displaying,
          cardCount: trick.length,
          winnerPlayerId: winnerId,
        ),
        stateVersion: state.stateVersion + 1,
        eventSequence: seq,
        lastEvents: List<MatchEvent>.unmodifiable(events),
        processedActionIds: Set<String>.unmodifiable(updatedActions),
      );
      return EngineResult.ok(holdState, events);
    }

    return _resolveCleanTrick(
      state: state,
      players: players,
      trick: trick,
      ledSuit: ledSuit,
      events: events,
      emit: emit,
      seqGetter: () => seq,
      updatedActions: updatedActions,
      rng: rng,
      nowEpochMs: nowEpochMs,
    );
  }

  /// Moves a pending trick resolution from `displaying` -> `collecting`
  /// so all clients animate cards sliding together to discard/receiver.
  MatchState advanceResolutionToCollecting(MatchState state) {
    final pending = state.pendingResolution;
    if (pending == null || pending.stage == ResolutionStage.collecting) {
      return state;
    }
    return state.copyWith(
      phase: pending.isThulla
          ? GamePhase.cardPickup
          : GamePhase.collectingTrick,
      pendingResolution: pending.copyWith(stage: ResolutionStage.collecting),
      stateVersion: state.stateVersion + 1,
      lastEvents: const [],
    );
  }

  /// Commits a held trick resolution into the authoritative game state,
  /// transferring cards to discard or pickup player and advancing to next trick.
  EngineResult commitTrickResolution(
    MatchState state, {
    Random? random,
    int? nowEpochMs,
    bool allowManualSelection = false,
  }) {
    final pending = state.pendingResolution;
    if (pending == null || state.currentTrick.isEmpty || state.ledSuit == null) {
      return const EngineResult.error(
        'NO_PENDING_RESOLUTION',
        'There is no pending trick resolution to commit.',
      );
    }

    final rng = random ?? Random.secure();
    final events = <MatchEvent>[];
    var seq = state.eventSequence;

    MatchEvent emit(
      MatchEventType type, {
      String? actor,
      String? target,
      PlayingCard? card,
      int? cardCount,
      String? message,
    }) {
      seq++;
      final ev = MatchEvent(
        type: type,
        sequence: seq,
        eventId: '${state.matchId}_ev_$seq',
        actorPlayerId: actor,
        targetPlayerId: target,
        card: card,
        cardCount: cardCount,
        message: message,
      );
      events.add(ev);
      return ev;
    }

    final players = List<MatchPlayer>.from(state.players);
    final trick = List<TrickPlay>.from(state.currentTrick);
    final ledSuit = state.ledSuit!;

    if (pending.isThulla) {
      return _resolveThulla(
        state: state,
        players: players,
        trick: trick,
        ledSuit: ledSuit,
        thullaGiverId: pending.thullaActorPlayerId ?? trick.last.playerId,
        events: events,
        emit: emit,
        seqGetter: () => seq,
        updatedActions: state.processedActionIds,
        nowEpochMs: nowEpochMs,
        emitThullaEvent: false,
      );
    }

    return _resolveCleanTrick(
      state: state,
      players: players,
      trick: trick,
      ledSuit: ledSuit,
      events: events,
      emit: emit,
      seqGetter: () => seq,
      updatedActions: state.processedActionIds,
      rng: rng,
      nowEpochMs: nowEpochMs,
      allowManualSelection: allowManualSelection,
    );
  }

  /// Resolves an interactive face-down manual card pick during `GamePhase.manualCardSelection`.
  EngineResult selectManualCard(
    MatchState state,
    String playerId,
    int slotIndex, {
    String? selectionId,
    String? actionId,
    int? nowEpochMs,
  }) {
    if (actionId != null && state.processedActionIds.contains(actionId)) {
      return const EngineResult.error(
        'DUPLICATE_ACTION',
        'Selection action already processed.',
      );
    }
    final pending = state.pendingCardSelection;
    if (state.phase != GamePhase.manualCardSelection || pending == null) {
      return const EngineResult.error(
        'INVALID_PHASE',
        'No manual card selection is currently active.',
      );
    }
    if (selectionId != null && selectionId != pending.selectionId) {
      return const EngineResult.error(
        'STALE_SELECTION',
        'Card selection session has changed.',
      );
    }
    if (pending.pickerPlayerId != playerId) {
      return const EngineResult.error(
        'NOT_YOUR_TURN',
        'It is not your turn to pick a card.',
      );
    }

    final players = List<MatchPlayer>.from(state.players);
    final discardPile = List<PlayingCard>.from(state.discardPile);
    final pickerIdx = players.indexWhere((p) => p.id == playerId);
    if (pickerIdx < 0) {
      return const EngineResult.error('UNKNOWN_PLAYER', 'Picker not found.');
    }

    PlayingCard pickedCard;
    int? sourceIdx;
    if (pending.isFromDiscard) {
      if (slotIndex < 0 || slotIndex >= discardPile.length) {
        return const EngineResult.error(
          'INVALID_SLOT',
          'Selected card slot is no longer available.',
        );
      }
      pickedCard = discardPile.removeAt(slotIndex);
    } else {
      sourceIdx = players.indexWhere((p) => p.id == pending.sourcePlayerId);
      if (sourceIdx < 0) {
        return const EngineResult.error(
          'INVALID_SOURCE',
          'Source player not found.',
        );
      }
      final srcHand = List<PlayingCard>.from(players[sourceIdx].hand);
      if (slotIndex < 0 || slotIndex >= srcHand.length) {
        return const EngineResult.error(
          'INVALID_SLOT',
          'Selected card slot is no longer available.',
        );
      }
      pickedCard = srcHand.removeAt(slotIndex);
      players[sourceIdx] = players[sourceIdx].copyWith(
        hand: List<PlayingCard>.unmodifiable(srcHand),
      );
    }

    final newPickerHand = List<PlayingCard>.from(players[pickerIdx].hand)
      ..add(pickedCard);
    players[pickerIdx] = players[pickerIdx].copyWith(
      hand: List<PlayingCard>.unmodifiable(newPickerHand),
    );

    final events = <MatchEvent>[];
    var seq = state.eventSequence;
    MatchEvent emit(
      MatchEventType type, {
      String? actor,
      String? target,
      PlayingCard? card,
      int? cardCount,
      String? message,
    }) {
      seq++;
      final ev = MatchEvent(
        type: type,
        sequence: seq,
        eventId: '${state.matchId}_ev_$seq',
        actorPlayerId: actor,
        targetPlayerId: target,
        card: card,
        cardCount: cardCount,
        message: message,
      );
      events.add(ev);
      return ev;
    }

    emit(
      MatchEventType.manualCardSelected,
      actor: playerId,
      target: pending.sourcePlayerId,
      card: pickedCard,
      cardCount: slotIndex,
      message: '${players[pickerIdx].name} picked a card!',
    );

    // If taking from opponent emptied their hand, opponent becomes SAFE!
    if (sourceIdx != null &&
        players[sourceIdx].isActive &&
        players[sourceIdx].hand.isEmpty) {
      _markPlayerSafe(players, sourceIdx, emit);
    }

    final updatedActions = Set<String>.from(state.processedActionIds);
    if (actionId != null) updatedActions.add(actionId);

    return _finalizeTrickTransition(
      state: state,
      players: players,
      discardPile: discardPile,
      desiredNextLeaderId: pending.desiredNextLeaderId.isNotEmpty
          ? pending.desiredNextLeaderId
          : playerId,
      totalThullas: state.totalThullas,
      events: events,
      emit: emit,
      seqGetter: () => seq,
      updatedActions: updatedActions,
      nowEpochMs: nowEpochMs,
    );
  }

  /// Creates an "Ask for Card" request from [requesterId] to [targetId] at any moment during active gameplay.
  EngineResult createCardRequest(
    MatchState state, {
    required String requesterId,
    required String targetId,
    String? requestId,
    int? nowEpochMs,
  }) {
    if (state.phase == GamePhase.matchCompleted ||
        state.phase == GamePhase.matchPaused) {
      return const EngineResult.error(
        'INVALID_PHASE',
        'Cannot request cards right now.',
      );
    }
    if (requesterId == targetId) {
      return const EngineResult.error(
        'INVALID_TARGET',
        'You cannot request a card from yourself.',
      );
    }
    final reqIdx = state.seatIndexOf(requesterId);
    final tgtIdx = state.seatIndexOf(targetId);
    if (reqIdx < 0 || tgtIdx < 0) {
      return const EngineResult.error('UNKNOWN_PLAYER', 'Player not found.');
    }
    final requester = state.players[reqIdx];
    final target = state.players[tgtIdx];
    if (!requester.isActive || !target.isActive) {
      return const EngineResult.error(
        'PLAYER_NOT_ACTIVE',
        'Both players must be active in the match.',
      );
    }
    if (target.hand.isEmpty) {
      return EngineResult.error(
        'NO_CARDS_AVAILABLE',
        '${target.name} has no cards to give.',
      );
    }
    // Prevent duplicate pending requests from same requester
    if (state.activeCardRequests.any((r) => r.requesterPlayerId == requesterId)) {
      return const EngineResult.error(
        'REQUEST_ALREADY_PENDING',
        'You already have a pending card request.',
      );
    }

    final ts = nowEpochMs ?? DateTime.now().millisecondsSinceEpoch;
    final req = PendingCardRequest(
      requestId: requestId ?? '${state.matchId}_creq_${state.stateVersion + 1}',
      requesterPlayerId: requesterId,
      targetPlayerId: targetId,
      createdAtEpochMs: ts,
    );

    final nextState = state.copyWith(
      activeCardRequests: List<PendingCardRequest>.unmodifiable([
        ...state.activeCardRequests,
        req,
      ]),
      stateVersion: state.stateVersion + 1,
      lastEvents: const [],
    );
    return EngineResult.ok(nextState, const []);
  }

  /// Authoritatively accepts or declines a pending "Ask for Card" request.
  /// Never reveals hidden cards to the requester; transfers 1 card from responder to requester if accepted.
  EngineResult respondToCardRequest(
    MatchState state, {
    required String responderId,
    required String requestId,
    required bool accept,
    Random? random,
    int? nowEpochMs,
  }) {
    final reqIdx = state.activeCardRequests.indexWhere(
      (r) => r.requestId == requestId && r.targetPlayerId == responderId,
    );
    if (reqIdx < 0) {
      return const EngineResult.error(
        'REQUEST_NOT_FOUND',
        'Card request no longer exists.',
      );
    }

    final req = state.activeCardRequests[reqIdx];
    final remaining = List<PendingCardRequest>.from(state.activeCardRequests)
      ..removeAt(reqIdx);

    var seq = state.eventSequence;
    final events = <MatchEvent>[];
    MatchEvent emit(
      MatchEventType type, {
      String? actor,
      String? target,
      int? cardCount,
      String? message,
    }) {
      seq++;
      final ev = MatchEvent(
        type: type,
        sequence: seq,
        eventId: '${state.matchId}_ev_$seq',
        actorPlayerId: actor,
        targetPlayerId: target,
        cardCount: cardCount,
        message: message,
      );
      events.add(ev);
      return ev;
    }

    final players = List<MatchPlayer>.from(state.players);
    final donorIdx = players.indexWhere((p) => p.id == responderId);
    final askerIdx = players.indexWhere((p) => p.id == req.requesterPlayerId);

    if (!accept ||
        donorIdx < 0 ||
        askerIdx < 0 ||
        !players[donorIdx].isActive ||
        !players[askerIdx].isActive ||
        players[donorIdx].hand.isEmpty) {
      emit(
        MatchEventType.cardRequestDeclined,
        actor: responderId,
        target: req.requesterPlayerId,
        message:
            '${donorIdx >= 0 ? players[donorIdx].name : "Opponent"} declined the card request.',
      );
      final declined = state.copyWith(
        activeCardRequests: List<PendingCardRequest>.unmodifiable(remaining),
        stateVersion: state.stateVersion + 1,
        eventSequence: seq,
        lastEvents: List<MatchEvent>.unmodifiable(events),
      );
      return EngineResult.ok(declined, events);
    }

    // Transfer ALL cards from donor to requester (Give All vs Do Not Give!)
    final donorHand = List<PlayingCard>.from(players[donorIdx].hand);
    final transferredCount = donorHand.length;
    players[donorIdx] = players[donorIdx].copyWith(
      hand: const <PlayingCard>[],
    );

    final askerHand = List<PlayingCard>.from(players[askerIdx].hand)
      ..addAll(donorHand);
    players[askerIdx] = players[askerIdx].copyWith(
      hand: List<PlayingCard>.unmodifiable(askerHand),
    );

    emit(
      MatchEventType.cardRequestAccepted,
      actor: responderId,
      target: req.requesterPlayerId,
      cardCount: transferredCount,
      message:
          '${players[donorIdx].name} gave ALL $transferredCount cards to ${players[askerIdx].name}!',
    );

    // Donor now has 0 cards -> mark donor SAFE and check match end / turn advance!
    if (players[donorIdx].hand.isEmpty && players[donorIdx].isActive) {
      _markPlayerSafe(players, donorIdx, (type,
          {actor, target, card, cardCount, message}) {
        return emit(type,
            actor: actor,
            target: target,
            cardCount: cardCount,
            message: message);
      });
      final active = players.where((p) => p.isActive).toList();
      if (active.length <= 1) {
        return _finalizeTrickTransition(
          state: state.copyWith(
            activeCardRequests: const [],
          ),
          players: players,
          discardPile: state.discardPile,
          desiredNextLeaderId: state.leaderPlayerId,
          totalThullas: state.totalThullas,
          events: events,
          emit: (type, {actor, target, card, cardCount, message}) => emit(
            type,
            actor: actor,
            target: target,
            cardCount: cardCount,
            message: message,
          ),
          seqGetter: () => seq,
          updatedActions: state.processedActionIds,
          nowEpochMs: nowEpochMs,
        );
      }
    }

    // If donor became safe and was still expected to act in the current trick,
    // remove them from pending participants and advance the turn safely clockwise.
    var nextTurnId = state.currentTurnPlayerId;
    var nextLeaderId = state.leaderPlayerId;
    var nextParticipants = List<String>.from(state.trickParticipants);
    if (!players[donorIdx].isActive) {
      final hasPlayed = state.currentTrick.any((p) => p.playerId == responderId);
      if (!hasPlayed) {
        nextParticipants.remove(responderId);
      }
      if (nextTurnId == responderId) {
        nextTurnId = _nextActiveClockwise(players, donorIdx) ?? nextTurnId;
      }
      if (nextLeaderId == responderId) {
        nextLeaderId = _nextActiveClockwise(players, donorIdx) ?? nextLeaderId;
      }
    }

    // Drop any other pending card requests involving the now-safe donor
    final cleanedRequests = remaining
        .where((r) =>
            r.requesterPlayerId != responderId &&
            r.targetPlayerId != responderId)
        .toList();

    final accepted = state.copyWith(
      players: List<MatchPlayer>.unmodifiable(players),
      trickParticipants: List<String>.unmodifiable(nextParticipants),
      leaderPlayerId: nextLeaderId,
      currentTurnPlayerId: nextTurnId,
      activeCardRequests: List<PendingCardRequest>.unmodifiable(cleanedRequests),
      stateVersion: state.stateVersion + 1,
      eventSequence: seq,
      lastEvents: List<MatchEvent>.unmodifiable(events),
    );
    return EngineResult.ok(accepted, events);
  }

  String _determineThullaTargetId({
    required MatchState state,
    required List<MatchPlayer> players,
    required List<TrickPlay> trick,
    required Suit ledSuit,
    required String thullaGiverId,
  }) {
    final giverIdx = players.indexWhere((p) => p.id == thullaGiverId);
    if (state.isFinalTwoTrick) {
      final leaderPlay = trick.first;
      final leaderPlayer =
          players.firstWhere((p) => p.id == leaderPlay.playerId);
      if (leaderPlayer.hand.isEmpty) {
        return thullaGiverId;
      }
      return leaderPlay.playerId;
    }

    final eligibleLedPlays = trick.where((t) {
      if (t.card.suit != ledSuit) return false;
      final pl = players.firstWhere((p) => p.id == t.playerId);
      return pl.isActive && pl.hand.isNotEmpty;
    }).toList();

    if (eligibleLedPlays.isNotEmpty) {
      eligibleLedPlays.sort(_comparePlaysDesc);
      return eligibleLedPlays.first.playerId;
    }
    if (players[giverIdx].hand.isNotEmpty) {
      return thullaGiverId;
    }
    return _nextPlayerWithCardsClockwise(players, giverIdx) ?? thullaGiverId;
  }

  String _determineCleanTrickWinnerId({
    required MatchState state,
    required List<TrickPlay> trick,
    required Suit ledSuit,
  }) {
    if (state.isOpeningTrick && !state.config.firstTurnPickup) {
      return state.leaderPlayerId;
    }
    final ledPlays = trick.where((t) => t.card.suit == ledSuit).toList()
      ..sort(_comparePlaysDesc);
    return ledPlays.isNotEmpty ? ledPlays.first.playerId : state.leaderPlayerId;
  }

  EngineResult _resolveThulla({
    required MatchState state,
    required List<MatchPlayer> players,
    required List<TrickPlay> trick,
    required Suit ledSuit,
    required String thullaGiverId,
    required List<MatchEvent> events,
    required MatchEvent Function(
      MatchEventType type, {
      String? actor,
      String? target,
      PlayingCard? card,
      int? cardCount,
      String? message,
    }) emit,
    required int Function() seqGetter,
    required Set<String> updatedActions,
    int? nowEpochMs,
    bool emitThullaEvent = true,
  }) {
    final giverIdx = players.indexWhere((p) => p.id == thullaGiverId);
    final giver = players[giverIdx];
    players[giverIdx] = giver.copyWith(
      stats: giver.stats.copyWith(thullasGiven: giver.stats.thullasGiven + 1),
    );

    final trickCards = trick.map((t) => t.card).toList();
    final pickupPlayerId = _determineThullaTargetId(
      state: state,
      players: players,
      trick: trick,
      ledSuit: ledSuit,
      thullaGiverId: thullaGiverId,
    );

    if (emitThullaEvent) {
      emit(
        MatchEventType.thullaTriggered,
        actor: thullaGiverId,
        target: pickupPlayerId,
        card: trick.last.card,
        cardCount: trickCards.length,
        message:
            'THULLA! ${players[giverIdx].name} hit ${players.firstWhere((p) => p.id == pickupPlayerId).name}!',
      );
    }

    // Transfer all trick cards to pickup player
    final pickIdx = players.indexWhere((p) => p.id == pickupPlayerId);
    final picker = players[pickIdx];
    final combinedHand = List<PlayingCard>.from(picker.hand)..addAll(trickCards);
    final newLargest = trickCards.length > picker.stats.largestPickup
        ? trickCards.length
        : picker.stats.largestPickup;
    players[pickIdx] = picker.copyWith(
      hand: List<PlayingCard>.unmodifiable(combinedHand),
      stats: picker.stats.copyWith(
        thullasReceived: picker.stats.thullasReceived + 1,
        cardsCollected: picker.stats.cardsCollected + trickCards.length,
        largestPickup: newLargest,
      ),
    );

    emit(
      MatchEventType.cardsPickedUp,
      actor: pickupPlayerId,
      cardCount: trickCards.length,
      message: '${picker.name} picked up ${trickCards.length} cards.',
    );

    // Mark any empty-hand active players (other than picker) as safe in play order
    _markEmptyPlayersSafe(players, trick, emit);

    return _finalizeTrickTransition(
      state: state,
      players: players,
      discardPile: state.discardPile,
      desiredNextLeaderId: pickupPlayerId,
      totalThullas: state.totalThullas + 1,
      events: events,
      emit: emit,
      seqGetter: seqGetter,
      updatedActions: updatedActions,
      nowEpochMs: nowEpochMs,
    );
  }

  EngineResult _resolveCleanTrick({
    required MatchState state,
    required List<MatchPlayer> players,
    required List<TrickPlay> trick,
    required Suit ledSuit,
    required List<MatchEvent> events,
    required MatchEvent Function(
      MatchEventType type, {
      String? actor,
      String? target,
      PlayingCard? card,
      int? cardCount,
      String? message,
    }) emit,
    required int Function() seqGetter,
    required Set<String> updatedActions,
    required Random rng,
    int? nowEpochMs,
    bool allowManualSelection = false,
  }) {
    final trickCards = trick.map((t) => t.card).toList();
    final discardPile = List<PlayingCard>.from(state.discardPile)
      ..addAll(trickCards);

    // Protected opening trick: Ace of Spades holder leads Trick 2
    if (state.isOpeningTrick && !state.config.firstTurnPickup) {
      emit(
        MatchEventType.cleanTrick,
        actor: state.leaderPlayerId,
        cardCount: trickCards.length,
        message: 'Opening trick complete.',
      );
      _markEmptyPlayersSafe(players, trick, emit);
      return _finalizeTrickTransition(
        state: state,
        players: players,
        discardPile: discardPile,
        desiredNextLeaderId: state.leaderPlayerId,
        totalThullas: state.totalThullas,
        events: events,
        emit: emit,
        seqGetter: seqGetter,
        updatedActions: updatedActions,
        nowEpochMs: nowEpochMs,
      );
    }

    // Standard / 1v1 clean trick: highest card of ledSuit wins
    final ledPlays = trick.where((t) => t.card.suit == ledSuit).toList()
      ..sort(_comparePlaysDesc);
    final winningPlay = ledPlays.first;
    final winnerIdx = players.indexWhere((p) => p.id == winningPlay.playerId);
    players[winnerIdx] = players[winnerIdx].copyWith(
      stats: players[winnerIdx]
          .stats
          .copyWith(tricksWon: players[winnerIdx].stats.tricksWon + 1),
    );

    emit(
      MatchEventType.cleanTrick,
      actor: winningPlay.playerId,
      cardCount: trickCards.length,
      message: '${players[winnerIdx].name} won the trick.',
    );

    if (state.isFinalTwoTrick) {
      // 1v1 Showdown clean trick
      final loserPlay = trick.firstWhere((t) => t.playerId != winningPlay.playerId);
      final loserIdx = players.indexWhere((p) => p.id == loserPlay.playerId);
      final winnerEmpty = players[winnerIdx].hand.isEmpty;
      final loserEmpty = players[loserIdx].hand.isEmpty;

      if (loserEmpty && !winnerEmpty) {
        // Valid 1v1 Ducking Victory!
        _markPlayerSafe(players, loserIdx, emit);
      } else if (loserEmpty && winnerEmpty) {
        // Simultaneous empty hands: ducking player (loser) wins, power-winner is Bhabhi!
        _markPlayerSafe(players, loserIdx, emit);
      } else if (winnerEmpty && !loserEmpty) {
        // Winning on Power Restriction!
        final useDiscard =
            state.config.finalTwoDrawSource == FinalTwoDrawSource.discardPile &&
                discardPile.isNotEmpty;
        if (allowManualSelection) {
          final poolCount =
              useDiscard ? discardPile.length : players[loserIdx].hand.length;
          final selId =
              '${state.matchId}_sel_${state.trickNumber}_${state.stateVersion + 1}';
          final manualState = state.copyWith(
            phase: GamePhase.manualCardSelection,
            players: List<MatchPlayer>.unmodifiable(players),
            currentTrick: const [],
            clearLedSuit: true,
            clearPendingResolution: true,
            discardPile: List<PlayingCard>.unmodifiable(discardPile),
            leaderPlayerId: winningPlay.playerId,
            currentTurnPlayerId: winningPlay.playerId,
            pendingCardSelection: PendingCardSelection(
              selectionId: selId,
              pickerPlayerId: winningPlay.playerId,
              sourcePlayerId: useDiscard ? null : loserPlay.playerId,
              isFromDiscard: useDiscard,
              availableCount: poolCount,
              remainingPicks: 1,
              desiredNextLeaderId: winningPlay.playerId,
            ),
            turnId: state.turnId + 1,
            stateVersion: state.stateVersion + 1,
            eventSequence: seqGetter(),
            lastEvents: List<MatchEvent>.unmodifiable(events),
            processedActionIds: Set<String>.unmodifiable(updatedActions),
          );
          return EngineResult.ok(manualState, events);
        }

        // Automatic fallback (for headless unit simulations with allowManualSelection == false)
        PlayingCard? drawn;
        String drawSourceLabel = '';
        if (useDiscard) {
          final pick = rng.nextInt(discardPile.length);
          drawn = discardPile.removeAt(pick);
          drawSourceLabel = 'the discard pile';
        } else {
          // Default: draw 1 random card from opponent's hand
          final oppHand = List<PlayingCard>.from(players[loserIdx].hand);
          final pick = rng.nextInt(oppHand.length);
          drawn = oppHand.removeAt(pick);
          players[loserIdx] = players[loserIdx].copyWith(
            hand: List<PlayingCard>.unmodifiable(oppHand),
          );
          drawSourceLabel = "${players[loserIdx].name}'s hand";
        }

        players[winnerIdx] = players[winnerIdx].copyWith(
          hand: List<PlayingCard>.unmodifiable([drawn]),
        );
        emit(
          MatchEventType.powerDraw,
          actor: winningPlay.playerId,
          cardCount: 1,
          message:
              '${players[winnerIdx].name} won on power and drew 1 card from $drawSourceLabel!',
        );

        // If drawing from opponent emptied the opponent's hand, opponent becomes safe!
        if (players[loserIdx].hand.isEmpty) {
          _markPlayerSafe(players, loserIdx, emit);
        }
      }

      return _finalizeTrickTransition(
        state: state,
        players: players,
        discardPile: discardPile,
        desiredNextLeaderId: winningPlay.playerId,
        totalThullas: state.totalThullas,
        events: events,
        emit: emit,
        seqGetter: seqGetter,
        updatedActions: updatedActions,
        nowEpochMs: nowEpochMs,
      );
    }

    // >= 3-player clean trick
    // 1. Mark non-winning empty-hand players safe
    for (final tp in trick) {
      if (tp.playerId == winningPlay.playerId) continue;
      final idx = players.indexWhere((p) => p.id == tp.playerId);
      if (players[idx].isActive && players[idx].hand.isEmpty) {
        _markPlayerSafe(players, idx, emit);
      }
    }

    // 2. Handle winner if winner emptied their hand
    String desiredLeaderId = winningPlay.playerId;
    if (players[winnerIdx].isActive && players[winnerIdx].hand.isEmpty) {
      // Check if only 1 other active player with cards remains (final showdown transition!)
      final otherActiveWithCards = players
          .where((p) =>
              p.id != winningPlay.playerId && p.isActive && p.hand.isNotEmpty)
          .toList();

      if (allowManualSelection && otherActiveWithCards.length == 1) {
        // Final-stage winning-on-power restriction: must manually pick 1 face-down card
        // from the last remaining opponent (or discard pile if configured)!
        final lastOpp = otherActiveWithCards.first;
        final useDiscard =
            state.config.finalTwoDrawSource == FinalTwoDrawSource.discardPile &&
                discardPile.isNotEmpty;
        final poolCount = useDiscard ? discardPile.length : lastOpp.hand.length;
        final selId =
            '${state.matchId}_sel_${state.trickNumber}_${state.stateVersion + 1}';
        final manualState = state.copyWith(
          phase: GamePhase.manualCardSelection,
          players: List<MatchPlayer>.unmodifiable(players),
          currentTrick: const [],
          clearLedSuit: true,
          clearPendingResolution: true,
          discardPile: List<PlayingCard>.unmodifiable(discardPile),
          leaderPlayerId: winningPlay.playerId,
          currentTurnPlayerId: winningPlay.playerId,
          pendingCardSelection: PendingCardSelection(
            selectionId: selId,
            pickerPlayerId: winningPlay.playerId,
            sourcePlayerId: useDiscard ? null : lastOpp.id,
            isFromDiscard: useDiscard,
            availableCount: poolCount,
            remainingPicks: 1,
            desiredNextLeaderId: winningPlay.playerId,
          ),
          turnId: state.turnId + 1,
          stateVersion: state.stateVersion + 1,
          eventSequence: seqGetter(),
          lastEvents: List<MatchEvent>.unmodifiable(events),
          processedActionIds: Set<String>.unmodifiable(updatedActions),
        );
        return EngineResult.ok(manualState, events);
      }

      if (state.config.emptyHandPowerPickup) {
        // Optional house rule: draw 1 random card from discard pile
        PlayingCard? drawn;
        if (discardPile.isNotEmpty) {
          drawn = discardPile.removeAt(rng.nextInt(discardPile.length));
        } else {
          final donorId = _nextPlayerWithCardsClockwise(players, winnerIdx);
          if (donorId != null) {
            final dIdx = players.indexWhere((p) => p.id == donorId);
            final dHand = List<PlayingCard>.from(players[dIdx].hand);
            drawn = dHand.removeAt(rng.nextInt(dHand.length));
            players[dIdx] = players[dIdx].copyWith(
              hand: List<PlayingCard>.unmodifiable(dHand),
            );
            if (players[dIdx].hand.isEmpty) {
              _markPlayerSafe(players, dIdx, emit);
            }
          }
        }
        if (drawn != null) {
          players[winnerIdx] = players[winnerIdx].copyWith(
            hand: List<PlayingCard>.unmodifiable([drawn]),
          );
          emit(
            MatchEventType.powerDraw,
            actor: winningPlay.playerId,
            cardCount: 1,
            message:
                '${players[winnerIdx].name} drew 1 card (Empty-Hand Power Pickup).',
          );
        } else {
          _markPlayerSafe(players, winnerIdx, emit);
        }
      } else {
        // Default: winner becomes safe, leadership passes to next-highest active led-suit holder
        _markPlayerSafe(players, winnerIdx, emit);
        final nextHighest = ledPlays.where((t) {
          final pl = players.firstWhere((p) => p.id == t.playerId);
          return pl.isActive && pl.hand.isNotEmpty;
        }).toList();
        if (nextHighest.isNotEmpty) {
          desiredLeaderId = nextHighest.first.playerId;
        } else {
          desiredLeaderId = _nextPlayerWithCardsClockwise(players, winnerIdx) ??
              winningPlay.playerId;
        }
      }
    }

    return _finalizeTrickTransition(
      state: state,
      players: players,
      discardPile: discardPile,
      desiredNextLeaderId: desiredLeaderId,
      totalThullas: state.totalThullas,
      events: events,
      emit: emit,
      seqGetter: seqGetter,
      updatedActions: updatedActions,
      nowEpochMs: nowEpochMs,
    );
  }

  EngineResult _finalizeTrickTransition({
    required MatchState state,
    required List<MatchPlayer> players,
    required List<PlayingCard> discardPile,
    required String desiredNextLeaderId,
    required int totalThullas,
    required List<MatchEvent> events,
    required MatchEvent Function(
      MatchEventType type, {
      String? actor,
      String? target,
      PlayingCard? card,
      int? cardCount,
      String? message,
    }) emit,
    required int Function() seqGetter,
    required Set<String> updatedActions,
    int? nowEpochMs,
  }) {
    final active = players.where((p) => p.isActive).toList();

    // Check match completion: exactly 1 active player remains -> Bhabhi!
    if (active.length <= 1) {
      String? bhabhiId;
      if (active.length == 1) {
        final bIdx = players.indexWhere((p) => p.id == active.first.id);
        final pos = players.length;
        players[bIdx] = players[bIdx].copyWith(
          status: PlayerStatus.bhabhi,
          finishPosition: pos,
        );
        bhabhiId = players[bIdx].id;
      }
      final winner = players.where((p) => p.finishPosition == 1).firstOrNull;
      emit(
        MatchEventType.matchCompleted,
        actor: winner?.id,
        target: bhabhiId,
        message: bhabhiId != null
            ? '${players.firstWhere((p) => p.id == bhabhiId).name} is the BHABHI!'
            : 'Match completed!',
      );

      final completedState = state.copyWith(
        phase: GamePhase.matchCompleted,
        players: List<MatchPlayer>.unmodifiable(players),
        currentTrick: const [],
        clearLedSuit: true,
        clearPendingResolution: true,
        clearPendingCardSelection: true,
        discardPile: List<PlayingCard>.unmodifiable(discardPile),
        trickParticipants: const [],
        totalThullas: totalThullas,
        bhabhiPlayerId: bhabhiId,
        winnerPlayerId: winner?.id,
        completedAtEpochMs:
            nowEpochMs ?? DateTime.now().millisecondsSinceEpoch,
        turnId: state.turnId + 1,
        stateVersion: state.stateVersion + 1,
        eventSequence: seqGetter(),
        lastEvents: List<MatchEvent>.unmodifiable(events),
        processedActionIds: Set<String>.unmodifiable(updatedActions),
      );
      return EngineResult.ok(completedState, events);
    }

    // Resolve actual next leader (must be active; if desired leader is safe, pass clockwise)
    var nextLeaderId = desiredNextLeaderId;
    final desiredIdx = players.indexWhere((p) => p.id == desiredNextLeaderId);
    if (desiredIdx < 0 || !players[desiredIdx].isActive) {
      nextLeaderId = _nextActiveClockwise(players, desiredIdx < 0 ? 0 : desiredIdx)!;
    }

    final nextParticipants = _clockwiseActiveIds(players, nextLeaderId);
    final isFinalTwo = nextParticipants.length == 2;
    final nextPhase = isFinalTwo
        ? GamePhase.finalTwoShowdown
        : GamePhase.waitingForPlayerAction;

    final nextState = state.copyWith(
      phase: nextPhase,
      players: List<MatchPlayer>.unmodifiable(players),
      trickNumber: state.trickNumber + 1,
      isOpeningTrick: false,
      isFinalTwoTrick: isFinalTwo,
      trickParticipants: List<String>.unmodifiable(nextParticipants),
      currentTrick: const [],
      clearLedSuit: true,
      clearPendingResolution: true,
      clearPendingCardSelection: true,
      discardPile: List<PlayingCard>.unmodifiable(discardPile),
      leaderPlayerId: nextLeaderId,
      currentTurnPlayerId: nextLeaderId,
      totalThullas: totalThullas,
      turnId: state.turnId + 1,
      stateVersion: state.stateVersion + 1,
      eventSequence: seqGetter(),
      lastEvents: List<MatchEvent>.unmodifiable(events),
      processedActionIds: Set<String>.unmodifiable(updatedActions),
    );
    return EngineResult.ok(nextState, events);
  }

  /// Deterministic legal auto-play for turn timer expiration or disconnect auto-play.
  String chooseAutoPlayCardId(MatchState state, String playerId) {
    final legalIds = getLegalCardIds(state, playerId);
    if (legalIds.isEmpty) {
      throw StateError('No legal cards available for $playerId');
    }
    final player = state.playerById(playerId);
    final legalCards =
        player.hand.where((c) => legalIds.contains(c.id)).toList();

    legalCards.sort((a, b) {
      final r = a.rank.value.compareTo(b.rank.value);
      if (r != 0) return r;
      final s = a.suit.index.compareTo(b.suit.index);
      if (s != 0) return s;
      return a.id.compareTo(b.id);
    });

    // If giving off-suit Thulla, dump highest card; otherwise play lowest legal card.
    final isOffSuit =
        state.ledSuit != null && legalCards.first.suit != state.ledSuit;
    return isOffSuit ? legalCards.last.id : legalCards.first.id;
  }

  /// Projects authoritative state to a hidden-hand-safe view for [viewerPlayerId].
  PlayerMatchView projectForPlayer(MatchState state, String viewerPlayerId) {
    final viewer = state.players.where((p) => p.id == viewerPlayerId).firstOrNull;
    final myHand = viewer?.hand ?? const <PlayingCard>[];
    final legalIds = getLegalCardIds(state, viewerPlayerId);

    // Hidden-hand security: strip picked card identity from manualCardSelected for non-pickers!
    final safeEvents = state.lastEvents.map((ev) {
      if (ev.type == MatchEventType.manualCardSelected &&
          ev.actorPlayerId != viewerPlayerId &&
          ev.card != null) {
        return MatchEvent(
          type: ev.type,
          sequence: ev.sequence,
          eventId: ev.eventId,
          actorPlayerId: ev.actorPlayerId,
          targetPlayerId: ev.targetPlayerId,
          cardCount: ev.cardCount,
          message: ev.message,
        );
      }
      return ev;
    }).toList();

    return PlayerMatchView(
      matchId: state.matchId,
      roomCode: state.roomCode,
      viewerPlayerId: viewerPlayerId,
      config: state.config,
      phase: state.phase,
      myHand: List<PlayingCard>.unmodifiable(myHand),
      legalCardIds: Set<String>.unmodifiable(legalIds),
      players: state.players.map((p) => p.toPublicView()).toList(),
      dealerIndex: state.dealerIndex,
      trickNumber: state.trickNumber,
      isOpeningTrick: state.isOpeningTrick,
      isFinalTwoTrick: state.isFinalTwoTrick,
      currentTrick: List<TrickPlay>.unmodifiable(state.currentTrick),
      discardCount: state.discardPile.length,
      ledSuit: state.ledSuit,
      leaderPlayerId: state.leaderPlayerId,
      currentTurnPlayerId: state.currentTurnPlayerId,
      turnId: state.turnId,
      stateVersion: state.stateVersion,
      startedAtEpochMs: state.startedAtEpochMs,
      completedAtEpochMs: state.completedAtEpochMs,
      bhabhiPlayerId: state.bhabhiPlayerId,
      winnerPlayerId: state.winnerPlayerId,
      totalThullas: state.totalThullas,
      lastEvents: List<MatchEvent>.unmodifiable(safeEvents),
      pauseReason: state.pauseReason,
      pendingResolution: state.pendingResolution,
      pendingCardSelection: state.pendingCardSelection,
      activeCardRequests: state.activeCardRequests,
    );
  }

  /// Pause match (e.g., on guest disconnection under pauseAndWait policy).
  MatchState pauseMatch(MatchState state, String reason) {
    if (state.phase == GamePhase.matchPaused ||
        state.phase == GamePhase.matchCompleted) {
      return state;
    }
    final seq = state.eventSequence + 1;
    final ev = MatchEvent(
      type: MatchEventType.matchPaused,
      sequence: seq,
      message: reason,
    );
    return state.copyWith(
      pausedFromPhase: state.phase,
      pauseReason: reason,
      phase: GamePhase.matchPaused,
      stateVersion: state.stateVersion + 1,
      eventSequence: seq,
      lastEvents: [ev],
    );
  }

  /// Resume a paused match back to its previous gameplay phase.
  MatchState resumeMatch(MatchState state) {
    if (state.phase != GamePhase.matchPaused) return state;
    final seq = state.eventSequence + 1;
    final ev = MatchEvent(
      type: MatchEventType.matchResumed,
      sequence: seq,
      message: 'Match resumed.',
    );
    return state.copyWith(
      phase: state.pausedFromPhase ?? GamePhase.waitingForPlayerAction,
      clearPause: true,
      stateVersion: state.stateVersion + 1,
      eventSequence: seq,
      lastEvents: [ev],
    );
  }

  /// Verifies strict card conservation & state machine invariants.
  /// Returns null if all invariants hold, or a descriptive error string.
  String? verifyInvariants(MatchState state) {
    final expectedTotal =
        state.config.effectiveDoubleDeck(state.players.length) ? 104 : 52;
    final seenIds = <String>{};

    void checkCard(PlayingCard c, String loc) {
      if (!seenIds.add(c.id)) {
        throw StateError('Duplicate card ${c.id} found in $loc');
      }
    }

    try {
      for (final p in state.players) {
        for (final c in p.hand) {
          checkCard(c, 'hand:${p.id}');
        }
        if (p.isSafe && p.hand.isNotEmpty) {
          return 'Safe player ${p.id} still holds ${p.hand.length} cards';
        }
      }
      for (final tp in state.currentTrick) {
        checkCard(tp.card, 'currentTrick');
      }
      for (final c in state.discardPile) {
        checkCard(c, 'discardPile');
      }
      if (seenIds.length != expectedTotal) {
        return 'Card count mismatch: found ${seenIds.length}, expected $expectedTotal';
      }
      if (state.phase.isPlayablePhase) {
        final cur = state.playerById(state.currentTurnPlayerId);
        if (!cur.isActive) {
          return 'Current turn player ${cur.id} is not active';
        }
      }
      if (state.phase == GamePhase.matchCompleted) {
        final bhabhis = state.players.where((p) => p.isBhabhi).length;
        if (bhabhis != 1) {
          return 'Completed match must have exactly 1 Bhabhi, found $bhabhis';
        }
      }
    } catch (e) {
      return e.toString();
    }
    return null;
  }

  // --- Private Helpers ---

  int _comparePlaysDesc(TrickPlay a, TrickPlay b) {
    final rankCmp = b.card.rank.value.compareTo(a.card.rank.value);
    if (rankCmp != 0) return rankCmp;
    // Duplicate rank tie-break (double deck): later-played card ranks higher
    return b.playOrder.compareTo(a.playOrder);
  }

  void _markEmptyPlayersSafe(
    List<MatchPlayer> players,
    List<TrickPlay> trick,
    MatchEvent Function(
      MatchEventType type, {
      String? actor,
      String? target,
      PlayingCard? card,
      int? cardCount,
      String? message,
    }) emit,
  ) {
    for (final tp in trick) {
      final idx = players.indexWhere((p) => p.id == tp.playerId);
      if (idx >= 0 && players[idx].isActive && players[idx].hand.isEmpty) {
        _markPlayerSafe(players, idx, emit);
      }
    }
  }

  void _markPlayerSafe(
    List<MatchPlayer> players,
    int idx,
    MatchEvent Function(
      MatchEventType type, {
      String? actor,
      String? target,
      PlayingCard? card,
      int? cardCount,
      String? message,
    }) emit,
  ) {
    if (!players[idx].isActive) return;
    final pos = players.where((p) => p.finishPosition != null).length + 1;
    players[idx] = players[idx].copyWith(
      status: PlayerStatus.safe,
      finishPosition: pos,
    );
    emit(
      MatchEventType.playerSafe,
      actor: players[idx].id,
      message: '${players[idx].name} is SAFE (#$pos)!',
    );
  }

  List<String> _clockwiseActiveIds(
    List<MatchPlayer> players,
    String startPlayerId,
  ) {
    final n = players.length;
    final startIdx = players.indexWhere((p) => p.id == startPlayerId);
    if (startIdx < 0) return const [];
    final out = <String>[];
    for (var offset = 0; offset < n; offset++) {
      final p = players[(startIdx + offset) % n];
      if (p.isActive) out.add(p.id);
    }
    return out;
  }

  String? _nextActiveClockwise(List<MatchPlayer> players, int fromIndex) {
    final n = players.length;
    for (var offset = 1; offset <= n; offset++) {
      final p = players[(fromIndex + offset) % n];
      if (p.isActive) return p.id;
    }
    return null;
  }

  String? _nextPlayerWithCardsClockwise(
      List<MatchPlayer> players, int fromIndex) {
    final n = players.length;
    for (var offset = 1; offset <= n; offset++) {
      final p = players[(fromIndex + offset) % n];
      if (p.isActive && p.hand.isNotEmpty) return p.id;
    }
    return null;
  }
}
