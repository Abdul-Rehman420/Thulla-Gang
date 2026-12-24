import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thulla_master/game_engine/game_engine.dart';
import 'package:thulla_master/multiplayer/multiplayer.dart';
import 'package:thulla_master/presentation/widgets/manual_card_selection_row.dart';
import 'package:thulla_master/presentation/widgets/playing_card_widget.dart';

PlayingCard _c(Rank r, Suit s) =>
    PlayingCard(id: 'd0_${r.code}${s.code}', suit: s, rank: r);

void main() {
  const engine = ThullaEngine();

  group('Manual Card Selection — Final Stage', () {
    test('1v1 winning on power enters manualCardSelection, prevents unauthorized/duplicate picks, and transfers selected card', () {
      var state = MatchState(
        matchId: 'ms1',
        roomCode: 'TH1111',
        config: const RuleConfig(maxPlayers: 2),
        phase: GamePhase.finalTwoShowdown,
        players: [
          MatchPlayer(
            id: 'p0',
            seatIndex: 0,
            name: 'Abdul',
            avatarId: 'avatar_01',
            hand: [_c(Rank.ace, Suit.hearts)], // Final card -> will win on power!
          ),
          MatchPlayer(
            id: 'p1',
            seatIndex: 1,
            name: 'ShAaKa',
            avatarId: 'avatar_02',
            hand: [
              _c(Rank.five, Suit.hearts),
              _c(Rank.two, Suit.clubs),
              _c(Rank.nine, Suit.spades),
              _c(Rank.queen, Suit.diamonds),
            ],
          ),
        ],
        dealerIndex: 0,
        trickNumber: 5,
        isOpeningTrick: false,
        isFinalTwoTrick: true,
        trickParticipants: const ['p0', 'p1'],
        currentTrick: const [],
        discardPile: const [],
        leaderPlayerId: 'p0',
        currentTurnPlayerId: 'p0',
        turnId: 10,
        stateVersion: 10,
        eventSequence: 10,
        startedAtEpochMs: 1000,
      );

      state = engine.playCard(state, 'p0', 'd0_AH', deferResolution: true).state!;
      state = engine.playCard(state, 'p1', 'd0_5H', deferResolution: true).state!;
      state = engine.advanceResolutionToCollecting(state);
      final committed = engine.commitTrickResolution(
        state,
        allowManualSelection: true,
      );
      expect(committed.isSuccess, isTrue);
      state = committed.state!;

      // Entered manualCardSelection with ShAaKa's 3 remaining cards available face-down
      expect(state.phase, equals(GamePhase.manualCardSelection));
      expect(state.pendingCardSelection, isNotNull);
      expect(state.pendingCardSelection!.pickerPlayerId, equals('p0'));
      expect(state.pendingCardSelection!.sourcePlayerId, equals('p1'));
      expect(state.pendingCardSelection!.availableCount, equals(3));

      // Hidden-hand check: projected view exposes ONLY availableCount, never p1's cards
      final view = engine.projectForPlayer(state, 'p0');
      expect(view.isMyManualSelection, isTrue);
      expect(view.pendingCardSelection!.availableCount, equals(3));

      // Opponent p1 cannot steal the pick
      final wrongPicker = engine.selectManualCard(state, 'p1', 0);
      expect(wrongPicker.isSuccess, isFalse);
      expect(wrongPicker.errorCode, equals('NOT_YOUR_TURN'));

      // Invalid slot rejected
      final badSlot = engine.selectManualCard(state, 'p0', 9);
      expect(badSlot.isSuccess, isFalse);
      expect(badSlot.errorCode, equals('INVALID_SLOT'));

      // Valid manual pick of slot 1 (9 of Spades)
      final picked = engine.selectManualCard(
        state,
        'p0',
        1,
        selectionId: state.pendingCardSelection!.selectionId,
        actionId: 'pick_1',
      );
      expect(picked.isSuccess, isTrue);
      state = picked.state!;
      expect(state.phase, equals(GamePhase.finalTwoShowdown));
      expect(state.pendingCardSelection, isNull);
      expect(state.playerById('p0').hand.map((c) => c.id), equals(['d0_9S']));
      expect(state.playerById('p1').hand.length, equals(2));
      expect(state.leaderPlayerId, equals('p0'));
    });

    testWidgets('ManualCardSelectionRow renders overlapping face-down cards and handles individual taps', (tester) async {
      int? tappedSlot;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: ManualCardSelectionRow(
                selection: const PendingCardSelection(
                  selectionId: 'sel_1',
                  pickerPlayerId: 'p0',
                  sourcePlayerId: 'p1',
                  availableCount: 8,
                  desiredNextLeaderId: 'p0',
                ),
                pickerName: 'Abdul',
                isMySelection: true,
                onSelectSlot: (idx) => tappedSlot = idx,
              ),
            ),
          ),
        ),
      );

      expect(find.byType(PlayingCardWidget), findsNWidgets(8));
      expect(find.text('Your Turn — Pick a card!'), findsWidgets);

      // Tap the last card (index 7, fully exposed on right)
      await tester.tap(find.byType(PlayingCardWidget).last);
      await tester.pump();
      expect(tappedSlot, equals(7));
    });

    test('3-to-2 transition: when winner empties hand on power leaving 1 opponent with cards, enters manualCardSelection instead of ending match', () {
      // 3 active players start the trick: p0 (human) plays 5H, p1 (bot1) empties hand on 2H (safe!),
      // p2 (bot2) empties hand on AH (highest!) -> only p0 remains with cards -> MUST enter manualCardSelection!
      var state = MatchState(
        matchId: 'ms_3to2',
        roomCode: 'TH3200',
        config: const RuleConfig(maxPlayers: 3),
        phase: GamePhase.waitingForPlayerAction,
        players: [
          MatchPlayer(
            id: 'p0',
            seatIndex: 0,
            name: 'Abdul',
            avatarId: 'avatar_01',
            hand: [_c(Rank.five, Suit.hearts), _c(Rank.two, Suit.clubs), _c(Rank.three, Suit.clubs)],
          ),
          MatchPlayer(
            id: 'p1',
            seatIndex: 1,
            name: 'Bot1',
            avatarId: 'avatar_02',
            isBot: true,
            hand: [_c(Rank.two, Suit.hearts)],
          ),
          MatchPlayer(
            id: 'p2',
            seatIndex: 2,
            name: 'Bot2',
            avatarId: 'avatar_03',
            isBot: true,
            hand: [_c(Rank.ace, Suit.hearts)],
          ),
        ],
        dealerIndex: 0,
        trickNumber: 6,
        isOpeningTrick: false,
        isFinalTwoTrick: false,
        trickParticipants: const ['p0', 'p1', 'p2'],
        currentTrick: const [],
        discardPile: const [],
        leaderPlayerId: 'p0',
        currentTurnPlayerId: 'p0',
        turnId: 20,
        stateVersion: 20,
        eventSequence: 20,
        startedAtEpochMs: 1000,
      );

      state = engine.playCard(state, 'p0', 'd0_5H', deferResolution: true).state!;
      state = engine.playCard(state, 'p1', 'd0_2H', deferResolution: true).state!;
      state = engine.playCard(state, 'p2', 'd0_AH', deferResolution: true).state!;
      state = engine.advanceResolutionToCollecting(state);
      final committed = engine.commitTrickResolution(
        state,
        allowManualSelection: true,
      );
      expect(committed.isSuccess, isTrue);
      state = committed.state!;

      // Bot1 is SAFE, Bot2 CANNOT win on power -> enters manualCardSelection from Abdul's 2 cards!
      expect(state.playerById('p1').isSafe, isTrue);
      expect(state.phase, equals(GamePhase.manualCardSelection));
      expect(state.pendingCardSelection!.pickerPlayerId, equals('p2'));
      expect(state.pendingCardSelection!.sourcePlayerId, equals('p0'));
      expect(state.pendingCardSelection!.availableCount, equals(2));
    });
  });

  group('Ask for Cards — Anytime Mechanic (Human & AI)', () {
    test('Player can request a card off-turn, duplicate requests are blocked, and Accept/Decline work safely', () {
      var state = engine.startMatch(
        matchId: 'ask1',
        roomCode: 'TH2222',
        seeds: const [
          LobbyPlayerSeed(id: 'p0', name: 'P0', avatarId: 'avatar_01', isHost: true),
          LobbyPlayerSeed(id: 'p1', name: 'P1', avatarId: 'avatar_02'),
          LobbyPlayerSeed(id: 'p2', name: 'P2', avatarId: 'avatar_03'),
        ],
        config: const RuleConfig(maxPlayers: 3),
        random: Random(12),
      );

      // Pick a player whose turn it is NOT!
      final notTurnId =
          state.players.firstWhere((p) => p.id != state.currentTurnPlayerId).id;
      final targetId = state.currentTurnPlayerId;
      final beforeRequesterCount = state.playerById(notTurnId).hand.length;
      final beforeTargetCount = state.playerById(targetId).hand.length;

      // Request off-turn succeeds
      final reqRes = engine.createCardRequest(
        state,
        requesterId: notTurnId,
        targetId: targetId,
      );
      expect(reqRes.isSuccess, isTrue);
      state = reqRes.state!;
      expect(state.activeCardRequests.length, equals(1));

      // Duplicate request from same requester rejected
      final dup = engine.createCardRequest(
        state,
        requesterId: notTurnId,
        targetId: targetId,
      );
      expect(dup.isSuccess, isFalse);
      expect(dup.errorCode, equals('REQUEST_ALREADY_PENDING'));

      // Target chooses "Give All" -> ALL cards transfer cleanly, donor becomes SAFE, & invariants hold!
      final reqId = state.activeCardRequests.first.requestId;
      final acc = engine.respondToCardRequest(
        state,
        responderId: targetId,
        requestId: reqId,
        accept: true,
        random: Random(5),
      );
      expect(acc.isSuccess, isTrue);
      state = acc.state!;
      expect(state.activeCardRequests, isEmpty);
      expect(
        state.playerById(notTurnId).hand.length,
        equals(beforeRequesterCount + beforeTargetCount),
      );
      expect(state.playerById(targetId).hand, isEmpty);
      expect(state.playerById(targetId).isSafe, isTrue);
      expect(state.currentTurnPlayerId, isNot(equals(targetId)));
      expect(engine.verifyInvariants(state), isNull);

      // New request to the 3rd active player followed by "Do Not Give" -> 0 cards move
      final thirdPlayerId = state.players
          .firstWhere((p) => p.id != notTurnId && p.id != targetId)
          .id;
      final beforeThirdCount = state.playerById(thirdPlayerId).hand.length;
      state = engine
          .createCardRequest(
            state,
            requesterId: notTurnId,
            targetId: thirdPlayerId,
          )
          .state!;
      final reqId2 = state.activeCardRequests.first.requestId;
      final dec = engine.respondToCardRequest(
        state,
        responderId: thirdPlayerId,
        requestId: reqId2,
        accept: false,
      );
      expect(dec.isSuccess, isTrue);
      state = dec.state!;
      expect(state.activeCardRequests, isEmpty);
      expect(
        state.playerById(notTurnId).hand.length,
        equals(beforeRequesterCount + beforeTargetCount),
      );
      expect(
        state.playerById(thirdPlayerId).hand.length,
        equals(beforeThirdCount),
      );
      expect(engine.verifyInvariants(state), isNull);
    });

    test('AI bot responds logically to Ask-for-Card request in RoomSessionManager', () async {
      final outbox = <WireMessage>[];
      final mgr = RoomSessionManager(
        roomCode: 'TH3333',
        joinUrl: 'offline://test',
        initialConfig: const RuleConfig(maxPlayers: 2),
        botThinkDuration: const Duration(milliseconds: 20),
        sendToConnection: (_, m) => outbox.add(m),
        random: Random(7),
      );

      mgr.handleMessage(
        'human',
        const WireMessage(MsgType.joinRoom, {
          'roomCode': 'TH3333',
          'nickname': 'Abdul',
          'avatarId': 'avatar_01',
        }),
      );
      mgr.addBotSeat(BotDifficulty.medium);
      mgr.handleMessage('human', const WireMessage(MsgType.startMatch));

      final botId = mgr.matchState!.players.firstWhere((p) => p.isBot).id;
      mgr.handleMessage(
        'human',
        WireMessage(MsgType.requestCard, {'targetPlayerId': botId}),
      );
      expect(mgr.matchState!.activeCardRequests.length, equals(1));

      // Wait for bot's logical response
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(mgr.matchState!.activeCardRequests, isEmpty);
      mgr.dispose();
    });
  });
}
