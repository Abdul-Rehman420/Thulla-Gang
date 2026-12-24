import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:thulla_master/game_engine/game_engine.dart';

PlayingCard _card(Rank r, Suit s, {int d = 0}) => PlayingCard(
      id: 'd${d}_${r.code}${s.code}',
      suit: s,
      rank: r,
      deckIndex: d,
    );

List<LobbyPlayerSeed> _seeds(int count) => List.generate(
      count,
      (i) => LobbyPlayerSeed(
        id: 'p$i',
        name: 'Player ${i + 1}',
        avatarId: 'avatar_0${(i % 9) + 1}',
        isHost: i == 0,
      ),
    );

MatchState _customState({
  required List<MatchPlayer> players,
  required String leaderId,
  String? turnId,
  bool isOpeningTrick = false,
  bool isFinalTwoTrick = false,
  List<TrickPlay> currentTrick = const [],
  Suit? ledSuit,
  List<PlayingCard> discardPile = const [],
  RuleConfig config = const RuleConfig(),
}) {
  final activeIds = <String>[];
  final startIdx = players.indexWhere((p) => p.id == leaderId);
  for (var o = 0; o < players.length; o++) {
    final p = players[(startIdx + o) % players.length];
    if (p.isActive) activeIds.add(p.id);
  }
  return MatchState(
    matchId: 'm1',
    roomCode: 'TH1234',
    config: config,
    phase: isOpeningTrick
        ? GamePhase.openingTrick
        : (isFinalTwoTrick
            ? GamePhase.finalTwoShowdown
            : GamePhase.waitingForPlayerAction),
    players: players,
    dealerIndex: 0,
    trickNumber: isOpeningTrick ? 1 : 2,
    isOpeningTrick: isOpeningTrick,
    isFinalTwoTrick: isFinalTwoTrick,
    trickParticipants: activeIds,
    currentTrick: currentTrick,
    ledSuit: ledSuit,
    discardPile: discardPile,
    leaderPlayerId: leaderId,
    currentTurnPlayerId: turnId ?? leaderId,
    turnId: 1,
    stateVersion: 1,
    eventSequence: 1,
    startedAtEpochMs: 1000,
  );
}

void main() {
  const engine = ThullaEngine();

  group('Deck & Dealing (2..7 players)', () {
    final expectedDist = <int, List<int>>{
      2: [26, 26],
      3: [18, 17, 17],
      4: [13, 13, 13, 13],
      5: [11, 11, 10, 10, 10],
      6: [9, 9, 9, 9, 8, 8],
      7: [8, 8, 8, 7, 7, 7, 7],
    };

    for (final entry in expectedDist.entries) {
      test('Deals exact distribution for ${entry.key} players', () {
        final state = engine.startMatch(
          matchId: 'm_${entry.key}',
          roomCode: 'TH0001',
          seeds: _seeds(entry.key),
          config: RuleConfig(maxPlayers: entry.key),
          dealerIndex: 0,
          random: Random(42),
        );
        final counts = state.players.map((p) => p.hand.length).toList()
          ..sort((a, b) => b.compareTo(a));
        expect(counts, equals(entry.value));
        expect(engine.verifyInvariants(state), isNull);

        // Mandatory Ace of Spades holder leads Trick 1
        final leader = state.playerById(state.leaderPlayerId);
        expect(leader.hand.any((c) => c.isOpeningAceOfSpades), isTrue);
        expect(engine.getLegalCardIds(state, leader.id), equals({'d0_AS'}));
      });
    }

    test('Double deck deals 104 unique cards for 6 and 7 players', () {
      for (final n in [6, 7]) {
        final state = engine.startMatch(
          matchId: 'dd_$n',
          roomCode: 'TH0002',
          seeds: _seeds(n),
          config: RuleConfig(maxPlayers: n, doubleDeck: true),
          random: Random(7),
        );
        final total =
            state.players.fold<int>(0, (sum, p) => sum + p.hand.length);
        expect(total, equals(104));
        expect(engine.verifyInvariants(state), isNull);
      }
    });
  });

  group('Opening Trick Protection & Hardcore Variant', () {
    test('Opening trick off-suit does NOT trigger Thulla by default', () {
      var state = _customState(
        isOpeningTrick: true,
        leaderId: 'p0',
        players: [
          MatchPlayer(
            id: 'p0',
            seatIndex: 0,
            name: 'P0',
            avatarId: 'a1',
            hand: [_card(Rank.ace, Suit.spades), _card(Rank.two, Suit.clubs)],
          ),
          MatchPlayer(
            id: 'p1',
            seatIndex: 1,
            name: 'P1',
            avatarId: 'a2',
            hand: [_card(Rank.king, Suit.hearts), _card(Rank.three, Suit.clubs)],
          ),
          MatchPlayer(
            id: 'p2',
            seatIndex: 2,
            name: 'P2',
            avatarId: 'a3',
            hand: [_card(Rank.five, Suit.spades), _card(Rank.four, Suit.clubs)],
          ),
        ],
      );

      // P0 cannot lead non-AS
      final bad = engine.playCard(state, 'p0', 'd0_2C');
      expect(bad.isSuccess, isFalse);
      expect(bad.errorCode, equals('MUST_LEAD_ACE_SPADES'));

      // P0 plays AS
      state = engine.playCard(state, 'p0', 'd0_AS').state!;
      // P1 has no Spades, plays KH off-suit -> should NOT interrupt!
      state = engine.playCard(state, 'p1', 'd0_KH').state!;
      expect(state.trickNumber, equals(1));
      expect(state.currentTurnPlayerId, equals('p2'));
      // P2 plays 5S -> trick completes cleanly, all 3 to discard, P0 leads Trick 2!
      state = engine.playCard(state, 'p2', 'd0_5S').state!;
      expect(state.trickNumber, equals(2));
      expect(state.discardPile.length, equals(3));
      expect(state.leaderPlayerId, equals('p0'));
      expect(state.totalThullas, equals(0));
    });

    test('Opening trick with firstTurnPickup=true triggers Thulla on off-suit',
        () {
      var state = _customState(
        isOpeningTrick: true,
        leaderId: 'p0',
        config: const RuleConfig(firstTurnPickup: true),
        players: [
          MatchPlayer(
            id: 'p0',
            seatIndex: 0,
            name: 'P0',
            avatarId: 'a1',
            hand: [_card(Rank.ace, Suit.spades), _card(Rank.two, Suit.clubs)],
          ),
          MatchPlayer(
            id: 'p1',
            seatIndex: 1,
            name: 'P1',
            avatarId: 'a2',
            hand: [_card(Rank.king, Suit.hearts), _card(Rank.three, Suit.clubs)],
          ),
          MatchPlayer(
            id: 'p2',
            seatIndex: 2,
            name: 'P2',
            avatarId: 'a3',
            hand: [_card(Rank.five, Suit.spades), _card(Rank.four, Suit.clubs)],
          ),
        ],
      );

      state = engine.playCard(state, 'p0', 'd0_AS').state!;
      state = engine.playCard(state, 'p1', 'd0_KH').state!;
      // Interrupted immediately! P0 picks up both cards, P2 never played!
      expect(state.trickNumber, equals(2));
      expect(state.totalThullas, equals(1));
      expect(state.playerById('p0').hand.length, equals(3));
      expect(state.playerById('p2').hand.length, equals(2));
      expect(state.leaderPlayerId, equals('p0'));
    });
  });

  group('Standard Tricks, Illegal Off-Suit & Thulla Interruption', () {
    test('Rejects illegal off-suit play when holding led suit', () {
      var state = _customState(
        leaderId: 'p0',
        players: [
          MatchPlayer(
            id: 'p0',
            seatIndex: 0,
            name: 'P0',
            avatarId: 'a1',
            hand: [_card(Rank.ten, Suit.hearts), _card(Rank.two, Suit.clubs)],
          ),
          MatchPlayer(
            id: 'p1',
            seatIndex: 1,
            name: 'P1',
            avatarId: 'a2',
            hand: [_card(Rank.king, Suit.hearts), _card(Rank.ace, Suit.clubs)],
          ),
          MatchPlayer(
            id: 'p2',
            seatIndex: 2,
            name: 'P2',
            avatarId: 'a3',
            hand: [_card(Rank.four, Suit.diamonds), _card(Rank.five, Suit.clubs)],
          ),
        ],
      );

      state = engine.playCard(state, 'p0', 'd0_10H').state!;
      final illegal = engine.playCard(state, 'p1', 'd0_AC');
      expect(illegal.isSuccess, isFalse);
      expect(illegal.errorCode, equals('MUST_FOLLOW_SUIT'));

      // P1 follows suit with KH
      state = engine.playCard(state, 'p1', 'd0_KH').state!;
      // P2 has no hearts, plays 4D -> Thulla! P1 picks up all 3 and leads next
      state = engine.playCard(state, 'p2', 'd0_4D').state!;
      expect(state.totalThullas, equals(1));
      expect(state.playerById('p1').hand.length, equals(4)); // AC + 10H, KH, 4D
      expect(state.leaderPlayerId, equals('p1'));
    });

    test('Highest led-suit player with 1 card left receives Thulla (not giver)',
        () {
      var state = _customState(
        leaderId: 'p0',
        players: [
          MatchPlayer(
            id: 'p0',
            seatIndex: 0,
            name: 'P0',
            avatarId: 'a1',
            hand: [_card(Rank.ten, Suit.hearts), _card(Rank.two, Suit.clubs)],
          ),
          MatchPlayer(
            id: 'p1',
            seatIndex: 1,
            name: 'P1',
            avatarId: 'a2',
            hand: [_card(Rank.ace, Suit.hearts)], // Final card!
          ),
          MatchPlayer(
            id: 'p2',
            seatIndex: 2,
            name: 'P2',
            avatarId: 'a3',
            hand: [_card(Rank.nine, Suit.clubs), _card(Rank.three, Suit.clubs)],
          ),
        ],
      );

      state = engine.playCard(state, 'p0', 'd0_10H').state!;
      state = engine.playCard(state, 'p1', 'd0_AH').state!;
      state = engine.playCard(state, 'p2', 'd0_9C').state!;

      // P1 played the highest led-suit card (AH) so P1 picks up all 3 (not P2/P0)!
      expect(state.playerById('p1').isActive, isTrue);
      expect(state.playerById('p1').hand.length, equals(3));
      expect(state.playerById('p0').hand.length, equals(1));
      expect(state.playerById('p2').hand.length, equals(1));
      expect(state.leaderPlayerId, equals('p1'));
    });

    test('3-player leader with 1 card left receives Thulla (never giver)', () {
      var state = _customState(
        leaderId: 'p0',
        players: [
          MatchPlayer(
            id: 'p0',
            seatIndex: 0,
            name: 'P0',
            avatarId: 'a1',
            hand: [_card(Rank.ten, Suit.hearts)], // Only 1 card left
          ),
          MatchPlayer(
            id: 'p1',
            seatIndex: 1,
            name: 'P1',
            avatarId: 'a2',
            hand: [_card(Rank.nine, Suit.clubs), _card(Rank.three, Suit.clubs)],
          ),
          MatchPlayer(
            id: 'p2',
            seatIndex: 2,
            name: 'P2',
            avatarId: 'a3',
            hand: [_card(Rank.four, Suit.hearts), _card(Rank.five, Suit.spades)],
          ),
        ],
      );

      state = engine.playCard(state, 'p0', 'd0_10H').state!;
      state = engine.playCard(state, 'p1', 'd0_9C').state!;

      // P0 (not P1 who threw the Thulla) must receive both cards.
      expect(state.totalThullas, equals(1));
      expect(state.playerById('p0').hand.length, equals(2));
      expect(state.playerById('p1').hand.length, equals(1));
      expect(state.leaderPlayerId, equals('p0'));
    });
  });

  group('Final Two (1v1 Showdown) Rules', () {
    test('Winning on power restriction draws 1 random card from opponent', () {
      var state = _customState(
        leaderId: 'p0',
        isFinalTwoTrick: true,
        players: [
          MatchPlayer(
            id: 'p0',
            seatIndex: 0,
            name: 'P0',
            avatarId: 'a1',
            hand: [_card(Rank.ace, Suit.hearts)],
          ),
          MatchPlayer(
            id: 'p1',
            seatIndex: 1,
            name: 'P1',
            avatarId: 'a2',
            hand: [
              _card(Rank.five, Suit.hearts),
              _card(Rank.two, Suit.clubs),
              _card(Rank.three, Suit.clubs),
            ],
          ),
        ],
      );

      state = engine.playCard(state, 'p0', 'd0_AH', random: Random(1)).state!;
      state = engine.playCard(state, 'p1', 'd0_5H', random: Random(1)).state!;

      // P0 won on power -> NOT safe, drew 1 card from P1!
      expect(state.phase, equals(GamePhase.finalTwoShowdown));
      expect(state.playerById('p0').isActive, isTrue);
      expect(state.playerById('p0').hand.length, equals(1));
      expect(state.playerById('p1').hand.length, equals(1));
      expect(state.leaderPlayerId, equals('p0'));
    });

    test('Valid 1v1 Victory: Ducking wins immediately', () {
      var state = _customState(
        leaderId: 'p0',
        isFinalTwoTrick: true,
        players: [
          MatchPlayer(
            id: 'p0',
            seatIndex: 0,
            name: 'P0',
            avatarId: 'a1',
            hand: [_card(Rank.king, Suit.hearts), _card(Rank.two, Suit.clubs)],
          ),
          MatchPlayer(
            id: 'p1',
            seatIndex: 1,
            name: 'P1',
            avatarId: 'a2',
            hand: [_card(Rank.three, Suit.hearts)],
          ),
        ],
      );

      state = engine.playCard(state, 'p0', 'd0_KH').state!;
      state = engine.playCard(state, 'p1', 'd0_3H').state!;

      expect(state.phase, equals(GamePhase.matchCompleted));
      expect(state.playerById('p1').isSafe, isTrue);
      expect(state.bhabhiPlayerId, equals('p0'));
    });

    test('1v1 Thulla: Leader with 1 card left receives Thulla (not giver)', () {
      var state = _customState(
        leaderId: 'p0',
        isFinalTwoTrick: true,
        players: [
          MatchPlayer(
            id: 'p0',
            seatIndex: 0,
            name: 'P0',
            avatarId: 'a1',
            hand: [_card(Rank.king, Suit.hearts)],
          ),
          MatchPlayer(
            id: 'p1',
            seatIndex: 1,
            name: 'P1',
            avatarId: 'a2',
            hand: [_card(Rank.two, Suit.clubs), _card(Rank.three, Suit.clubs)],
          ),
        ],
      );

      state = engine.playCard(state, 'p0', 'd0_KH').state!;
      state = engine.playCard(state, 'p1', 'd0_2C').state!;

      expect(state.phase, equals(GamePhase.finalTwoShowdown));
      expect(state.playerById('p0').isActive, isTrue);
      expect(state.playerById('p0').hand.length, equals(2));
      expect(state.playerById('p1').hand.length, equals(1));
      expect(state.leaderPlayerId, equals('p0'));
    });

    test('3-player endgame: first escaped is Winner, last with cards is Bhabhi',
        () {
      var state = _customState(
        leaderId: 'p0',
        players: [
          MatchPlayer(
            id: 'p0',
            seatIndex: 0,
            name: 'P0',
            avatarId: 'a1',
            hand: [_card(Rank.king, Suit.hearts)],
          ),
          MatchPlayer(
            id: 'p1',
            seatIndex: 1,
            name: 'P1',
            avatarId: 'a2',
            hand: [_card(Rank.two, Suit.hearts)],
          ),
          MatchPlayer(
            id: 'p2',
            seatIndex: 2,
            name: 'P2',
            avatarId: 'a3',
            hand: [
              _card(Rank.five, Suit.hearts),
              _card(Rank.ace, Suit.clubs),
              _card(Rank.four, Suit.spades),
            ],
          ),
        ],
      );

      // Clean trick: P1 ducks and escapes #1 (winner), P0 wins trick and escapes #2, P2 remains holding cards -> BHABHI!
      state = engine.playCard(state, 'p0', 'd0_KH').state!;
      state = engine.playCard(state, 'p1', 'd0_2H').state!;
      state = engine.playCard(state, 'p2', 'd0_5H').state!;

      expect(state.phase, equals(GamePhase.matchCompleted));
      expect(state.playerById('p0').isSafe, isTrue);
      expect(state.playerById('p0').isBhabhi, isFalse);
      expect(state.playerById('p1').isSafe, isTrue);
      expect(state.playerById('p1').isBhabhi, isFalse);
      expect(state.playerById('p2').isBhabhi, isTrue);
      expect(state.bhabhiPlayerId, equals('p2'));
      expect(state.winnerPlayerId, equals('p1'));
    });

    test('Reverse 1v1: Follower gives Thulla with final card and wins', () {
      var state = _customState(
        leaderId: 'p0',
        isFinalTwoTrick: true,
        players: [
          MatchPlayer(
            id: 'p0',
            seatIndex: 0,
            name: 'P0',
            avatarId: 'a1',
            hand: [_card(Rank.king, Suit.hearts), _card(Rank.two, Suit.spades)],
          ),
          MatchPlayer(
            id: 'p1',
            seatIndex: 1,
            name: 'P1',
            avatarId: 'a2',
            hand: [_card(Rank.ace, Suit.clubs)], // Final card, off-suit!
          ),
        ],
      );

      state = engine.playCard(state, 'p0', 'd0_KH').state!;
      state = engine.playCard(state, 'p1', 'd0_AC').state!;

      expect(state.phase, equals(GamePhase.matchCompleted));
      expect(state.playerById('p1').isSafe, isTrue);
      expect(state.bhabhiPlayerId, equals('p0'));
      expect(state.playerById('p0').hand.length, equals(3));
    });

    test('Simultaneous empty hands in 1v1 resolves cleanly without invalid draw',
        () {
      var state = _customState(
        leaderId: 'p0',
        isFinalTwoTrick: true,
        players: [
          MatchPlayer(
            id: 'p0',
            seatIndex: 0,
            name: 'P0',
            avatarId: 'a1',
            hand: [_card(Rank.ace, Suit.hearts)],
          ),
          MatchPlayer(
            id: 'p1',
            seatIndex: 1,
            name: 'P1',
            avatarId: 'a2',
            hand: [_card(Rank.two, Suit.hearts)],
          ),
        ],
      );

      state = engine.playCard(state, 'p0', 'd0_AH').state!;
      state = engine.playCard(state, 'p1', 'd0_2H').state!;

      expect(state.phase, equals(GamePhase.matchCompleted));
      expect(state.playerById('p1').isSafe, isTrue);
      expect(state.bhabhiPlayerId, equals('p0'));
    });
  });

  group('Hidden Hand Protection & Duplicate Action Prevention', () {
    test('State projection never leaks other players hands', () {
      final state = engine.startMatch(
        matchId: 'sec1',
        roomCode: 'TH9999',
        seeds: _seeds(4),
        config: const RuleConfig(maxPlayers: 4),
        random: Random(99),
      );
      final view = engine.projectForPlayer(state, 'p1');
      final json = view.toJson();
      expect(view.myHand.length, equals(13));
      for (final pJson in (json['players'] as List<dynamic>)) {
        final map = pJson as Map<String, dynamic>;
        expect(map.containsKey('hand'), isFalse);
        expect(map['cardCount'], equals(13));
      }
    });

    test('Duplicate actionId is rejected', () {
      final state = engine.startMatch(
        matchId: 'dup1',
        roomCode: 'TH8888',
        seeds: _seeds(3),
        config: const RuleConfig(maxPlayers: 3),
        random: Random(11),
      );
      final leaderId = state.currentTurnPlayerId;
      final r1 = engine.playCard(state, leaderId, 'd0_AS', actionId: 'act-1');
      expect(r1.isSuccess, isTrue);
      final r2 =
          engine.playCard(r1.state!, leaderId, 'd0_AS', actionId: 'act-1');
      expect(r2.isSuccess, isFalse);
      expect(r2.errorCode, equals('DUPLICATE_ACTION'));
    });
  });

  group('Phase 1: Deferred Trick Resolution & Synchronized Hold Lifecycle', () {
    for (var n = 2; n <= 7; n++) {
      test('All $n played cards remain simultaneously visible during cleanTrickResolution before commit', () {
        final rng = Random(500 + n);
        var state = engine.startMatch(
          matchId: 'def_$n',
          roomCode: 'TH100$n',
          seeds: _seeds(n),
          config: RuleConfig(maxPlayers: n),
          random: rng,
        );

        // Play all n cards of opening trick with deferResolution: true
        for (var i = 0; i < n; i++) {
          final actor = state.currentTurnPlayerId;
          final legal = engine.getLegalCardIds(state, actor).first;
          final res = engine.playCard(
            state,
            actor,
            legal,
            actionId: 'd_${n}_$i',
            random: rng,
            deferResolution: true,
          );
          expect(res.isSuccess, isTrue);
          state = res.state!;
          // After each play, every card played so far MUST still be visible!
          expect(state.currentTrick.length, equals(i + 1));
          expect(engine.verifyInvariants(state), isNull);
        }

        // Now all n cards are on the table in cleanTrickResolution!
        expect(state.phase, equals(GamePhase.cleanTrickResolution));
        expect(state.currentTrick.length, equals(n));
        expect(state.pendingResolution, isNotNull);
        expect(state.pendingResolution!.isThulla, isFalse);
        expect(state.pendingResolution!.stage, equals(ResolutionStage.displaying));

        // Any card play during resolution hold MUST be rejected!
        final blocked = engine.playCard(
          state,
          state.currentTurnPlayerId,
          state.playerById(state.currentTurnPlayerId).hand.first.id,
          deferResolution: true,
        );
        expect(blocked.isSuccess, isFalse);
        expect(blocked.errorCode, equals('INVALID_PHASE'));

        // Advance to collecting stage -> all n cards still visible for slide animation
        state = engine.advanceResolutionToCollecting(state);
        expect(state.phase, equals(GamePhase.collectingTrick));
        expect(state.pendingResolution!.stage, equals(ResolutionStage.collecting));
        expect(state.currentTrick.length, equals(n));

        // Commit resolution -> table clears, discard pile grows by n, next trick begins
        final committed = engine.commitTrickResolution(state, random: rng);
        expect(committed.isSuccess, isTrue);
        state = committed.state!;
        expect(state.currentTrick, isEmpty);
        expect(state.pendingResolution, isNull);
        expect(state.discardPile.length, equals(n));
        expect(state.trickNumber, equals(2));
        expect(engine.verifyInvariants(state), isNull);
      });
    }

    test('Deferred Thulla keeps all played cards + Thulla card visible, emits unique eventId once, and transfers accurately on commit', () {
      var state = _customState(
        leaderId: 'p0',
        players: [
          MatchPlayer(
            id: 'p0',
            seatIndex: 0,
            name: 'P0',
            avatarId: 'a1',
            hand: [_card(Rank.ten, Suit.hearts), _card(Rank.two, Suit.clubs)],
          ),
          MatchPlayer(
            id: 'p1',
            seatIndex: 1,
            name: 'P1',
            avatarId: 'a2',
            hand: [_card(Rank.king, Suit.hearts), _card(Rank.three, Suit.clubs)],
          ),
          MatchPlayer(
            id: 'p2',
            seatIndex: 2,
            name: 'P2',
            avatarId: 'a3',
            hand: [_card(Rank.ace, Suit.diamonds), _card(Rank.four, Suit.clubs)],
          ),
        ],
      );

      state = engine.playCard(state, 'p0', 'd0_10H', deferResolution: true).state!;
      state = engine.playCard(state, 'p1', 'd0_KH', deferResolution: true).state!;
      final thullaRes = engine.playCard(state, 'p2', 'd0_AD', deferResolution: true);
      expect(thullaRes.isSuccess, isTrue);
      state = thullaRes.state!;

      // All 3 cards (10H, KH, AD) remain visible during thullaResolution!
      expect(state.phase, equals(GamePhase.thullaResolution));
      expect(state.currentTrick.length, equals(3));
      expect(state.pendingResolution!.isThulla, isTrue);
      expect(state.pendingResolution!.thullaActorPlayerId, equals('p2'));
      expect(state.pendingResolution!.thullaTargetPlayerId, equals('p1'));
      expect(state.pendingResolution!.thullaCard!.id, equals('d0_AD'));
      final thullaEvents = state.lastEvents
          .where((e) => e.type == MatchEventType.thullaTriggered)
          .toList();
      expect(thullaEvents.length, equals(1));
      expect(thullaEvents.first.eventId, isNotEmpty);

      // Advance to cardPickup (collecting) -> thullaTriggered NOT re-emitted!
      state = engine.advanceResolutionToCollecting(state);
      expect(state.phase, equals(GamePhase.cardPickup));
      expect(state.lastEvents, isEmpty);
      expect(state.currentTrick.length, equals(3));

      // Commit -> P1 receives all 3 cards, thullaTriggered NOT emitted a second time
      final committed = engine.commitTrickResolution(state);
      expect(committed.isSuccess, isTrue);
      state = committed.state!;
      expect(state.currentTrick, isEmpty);
      expect(state.pendingResolution, isNull);
      expect(state.playerById('p1').hand.length, equals(4));
      expect(state.leaderPlayerId, equals('p1'));
      expect(
        state.lastEvents.where((e) => e.type == MatchEventType.thullaTriggered),
        isEmpty,
      );
    });
  });

  group('Property-Based Randomized Simulations (600 full matches, 2..7 players)',
      () {
    test('Card conservation & valid state machine across 600 random matches',
        () {
      var completedCount = 0;
      var cyclicDetected = 0;

      for (var n = 2; n <= 7; n++) {
        for (var seed = 0; seed < 100; seed++) {
          final rng = Random(n * 10000 + seed);
          final config = RuleConfig(
            maxPlayers: n,
            firstTurnPickup: seed % 10 == 0,
            emptyHandPowerPickup: seed % 15 == 0,
            finalTwoDrawSource: seed % 5 == 0
                ? FinalTwoDrawSource.discardPile
                : FinalTwoDrawSource.opponentHand,
            doubleDeck: n >= 6 && seed % 4 == 0,
          );
          var state = engine.startMatch(
            matchId: 'sim_${n}_$seed',
            roomCode: 'SIM001',
            seeds: _seeds(n),
            config: config,
            dealerIndex: seed % n,
            random: rng,
          );

          var steps = 0;
          const maxSteps = 2000;
          while (state.phase != GamePhase.matchCompleted && steps < maxSteps) {
            final inv = engine.verifyInvariants(state);
            expect(inv, isNull,
                reason: 'Invariant failed at n=$n seed=$seed step=$steps: $inv');

            final actorId = state.currentTurnPlayerId;
            final legal = engine.getLegalCardIds(state, actorId).toList();
            expect(legal, isNotEmpty,
                reason: 'No legal cards for $actorId at n=$n seed=$seed');

            final chosenCard = legal[rng.nextInt(legal.length)];
            final res = engine.playCard(
              state,
              actorId,
              chosenCard,
              actionId: 's_$steps',
              random: rng,
            );
            expect(res.isSuccess, isTrue,
                reason: 'Legal card rejected: ${res.errorMessage}');
            state = res.state!;
            steps++;
          }

          final finalInv = engine.verifyInvariants(state);
          expect(finalInv, isNull,
              reason: 'Final invariant failed at n=$n seed=$seed: $finalInv');

          if (state.phase == GamePhase.matchCompleted) {
            completedCount++;
          } else {
            cyclicDetected++;
          }
        }
      }

      // Expect almost all matches to terminate cleanly (very rare long cycles tolerated & detected)
      expect(completedCount, greaterThan(550));
      expect(completedCount + cyclicDetected, equals(600));
    });
  });
}
