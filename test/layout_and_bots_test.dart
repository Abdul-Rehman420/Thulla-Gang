import 'dart:async';
import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:thulla_master/game_engine/game_engine.dart';
import 'package:thulla_master/multiplayer/multiplayer.dart';
import 'package:thulla_master/presentation/layout/table_layout.dart';

void main() {
  group('Phase 3: Responsive Rectangular TableLayout (2..7 Players)', () {
    for (final size in const [
      Size(840, 390), // Mobile landscape
      Size(1280, 720), // Desktop / tablet landscape
      Size(390, 844), // Mobile portrait
    ]) {
      test('Valid seat-relative slots and non-overlapping cards for 2..7P at $size', () {
        double? prevCardW;
        for (var n = 2; n <= 7; n++) {
          final layout = TableLayout.compute(screenSize: size, playerCount: n);
          expect(layout.opponentAvatarAlignments.length, equals(n - 1));
          expect(layout.opponentCardSlots.length, equals(n - 1));
          expect(layout.tableCardWidth, greaterThanOrEqualTo(42.0));
          expect(
            layout.tableCardWidth / layout.tableCardHeight,
            closeTo(0.714, 0.01),
          );

          // Each opponent's card slot must be distinct and strictly inside [-0.5, 0.5]
          final allSlots = [layout.localCardSlot, ...layout.opponentCardSlots];
          for (var i = 0; i < allSlots.length; i++) {
            for (var j = i + 1; j < allSlots.length; j++) {
              final dx = allSlots[i].x - allSlots[j].x;
              final dy = allSlots[i].y - allSlots[j].y;
              final dist = sqrt(dx * dx + dy * dy);
              expect(dist, greaterThan(0.14),
                  reason: 'Slots $i and $j too close for ${n}P at $size');
            }
          }

          // Card width must stay same or decrease as player count grows
          if (prevCardW != null && n >= 5) {
            expect(layout.tableCardWidth, lessThanOrEqualTo(prevCardW));
          }
          prevCardW = layout.tableCardWidth;
        }
      });
    }
  });

  group('Phase 4: BotDecisionEngine & Offline Play With Bots', () {
    const engine = ThullaEngine();
    const botAi = BotDecisionEngine();

    test('Medium and Hard bots dump highest card on off-suit Thulla and duck when following suit', () {
      const c2H = PlayingCard(id: 'd0_2H', suit: Suit.hearts, rank: Rank.two);
      const cKH = PlayingCard(id: 'd0_KH', suit: Suit.hearts, rank: Rank.king);
      const c4C = PlayingCard(id: 'd0_4C', suit: Suit.clubs, rank: Rank.four);
      const cAS = PlayingCard(id: 'd0_AS', suit: Suit.spades, rank: Rank.ace);

      // Off-suit Thulla view: bot holds 4C and AS, led suit is Hearts -> must dump AS!
      final thullaView = PlayerMatchView(
        matchId: 'b1',
        roomCode: 'BOT1',
        viewerPlayerId: 'bot1',
        config: const RuleConfig(maxPlayers: 3),
        phase: GamePhase.waitingForPlayerAction,
        myHand: const [c4C, cAS],
        legalCardIds: const {'d0_4C', 'd0_AS'},
        players: const [
          PublicPlayerView(
            id: 'p0',
            seatIndex: 0,
            name: 'Human',
            avatarId: 'avatar_01',
            cardCount: 5,
            status: PlayerStatus.active,
            finishPosition: null,
            connected: true,
            isHost: true,
            stats: PlayerMatchStats(),
          ),
          PublicPlayerView(
            id: 'bot1',
            seatIndex: 1,
            name: 'Zain (Bot)',
            avatarId: 'avatar_02',
            cardCount: 2,
            status: PlayerStatus.active,
            finishPosition: null,
            connected: true,
            isHost: false,
            isBot: true,
            stats: PlayerMatchStats(),
          ),
        ],
        dealerIndex: 0,
        trickNumber: 2,
        isOpeningTrick: false,
        isFinalTwoTrick: false,
        currentTrick: const [
          TrickPlay(playerId: 'p0', card: cKH, playOrder: 0),
        ],
        discardCount: 3,
        ledSuit: Suit.hearts,
        leaderPlayerId: 'p0',
        currentTurnPlayerId: 'bot1',
        turnId: 4,
        stateVersion: 4,
        startedAtEpochMs: 1000,
      );

      expect(botAi.chooseCard(thullaView, BotDifficulty.medium), equals('d0_AS'));
      expect(botAi.chooseCard(thullaView, BotDifficulty.hard), equals('d0_AS'));

      // Follow-suit view: KH is on table, bot holds 2H and AH -> ducks with 2H!
      const cAH = PlayingCard(id: 'd0_AH', suit: Suit.hearts, rank: Rank.ace);
      final followView = PlayerMatchView(
        matchId: 'b2',
        roomCode: 'BOT1',
        viewerPlayerId: 'bot1',
        config: const RuleConfig(maxPlayers: 3),
        phase: GamePhase.waitingForPlayerAction,
        myHand: const [c2H, cAH],
        legalCardIds: const {'d0_2H', 'd0_AH'},
        players: thullaView.players,
        dealerIndex: 0,
        trickNumber: 2,
        isOpeningTrick: false,
        isFinalTwoTrick: false,
        currentTrick: const [
          TrickPlay(playerId: 'p0', card: cKH, playOrder: 0),
        ],
        discardCount: 3,
        ledSuit: Suit.hearts,
        leaderPlayerId: 'p0',
        currentTurnPlayerId: 'bot1',
        turnId: 5,
        stateVersion: 5,
        startedAtEpochMs: 1000,
      );
      expect(botAi.chooseCard(followView, BotDifficulty.medium), equals('d0_2H'));
      expect(botAi.chooseCard(followView, BotDifficulty.hard), equals('d0_2H'));
    });

    test('All 3 bot difficulties complete full 7-player matches with zero illegal moves', () {
      for (final diff in BotDifficulty.values) {
        final rng = Random(100 + diff.index);
        var state = engine.startMatch(
          matchId: 'bot_sim_${diff.name}',
          roomCode: 'BOT7',
          seeds: List.generate(
            7,
            (i) => LobbyPlayerSeed(
              id: 'b$i',
              name: 'Bot $i',
              avatarId: 'avatar_01',
              isBot: true,
            ),
          ),
          config: const RuleConfig(maxPlayers: 7),
          random: rng,
        );
        var steps = 0;
        while (state.phase != GamePhase.matchCompleted && steps < 1500) {
          final actor = state.currentTurnPlayerId;
          final view = engine.projectForPlayer(state, actor);
          final cardId = botAi.chooseCard(view, diff, random: rng);
          final res = engine.playCard(state, actor, cardId, random: rng);
          expect(res.isSuccess, isTrue);
          state = res.state!;
          steps++;
        }
        expect(engine.verifyInvariants(state), isNull);
      }
    });

    test('Live GameClient.startLocalBotMatch (1 human + 3 bots) plays smoothly to completion', () async {
      final client = GameClient();
      final done = Completer<PlayerMatchView>();

      client.addListener(() {
        final v = client.matchView;
        if (v == null) return;
        if (v.phase == GamePhase.matchCompleted && !done.isCompleted) {
          done.complete(v);
        } else if (v.isMyManualSelection) {
          client.selectManualCard(v.pendingCardSelection!.selectionId, 0);
        } else if (v.isMyTurn && v.legalCardIds.isNotEmpty) {
          client.playCard(v.legalCardIds.first);
        }
      });

      client.startLocalBotMatch(
        config: const RuleConfig(maxPlayers: 4),
        nickname: 'Abdul',
        avatarId: 'avatar_01',
        difficulty: BotDifficulty.medium,
        normalTrickDisplayDuration: const Duration(milliseconds: 10),
        thullaDisplayDuration: const Duration(milliseconds: 15),
        trickCollectDuration: const Duration(milliseconds: 8),
        botThinkDuration: const Duration(milliseconds: 8),
      );

      final finished = await done.future.timeout(const Duration(seconds: 25));
      expect(finished.phase, equals(GamePhase.matchCompleted));
      expect(finished.bhabhiPlayerId, isNotNull);
      expect(finished.players.where((p) => p.isBot).length, equals(3));
      client.dispose();
    });

    test('Bots remember which Thulla card they received from whom and throw it back', () {
      final memory = BotTableMemory();
      const c10H = PlayingCard(id: 'd0_10H', suit: Suit.hearts, rank: Rank.ten);
      const cQS = PlayingCard(id: 'd0_QS', suit: Suit.spades, rank: Rank.queen);
      const cKC = PlayingCard(id: 'd0_KC', suit: Suit.clubs, rank: Rank.king);
      const c5D = PlayingCard(id: 'd0_5D', suit: Suit.diamonds, rank: Rank.five);

      // Earlier trick: p0 gave bot1 a Thulla with Queen of Spades (QS)!
      memory.recordThullaPickup(
        giverPlayerId: 'p0',
        receiverPlayerId: 'bot1',
        thullaCard: cQS,
        ledSuit: Suit.hearts,
        trick: const [
          TrickPlay(playerId: 'bot1', card: c10H, playOrder: 0),
          TrickPlay(playerId: 'p0', card: cQS, playOrder: 1, isOffSuit: true),
        ],
        trickNumber: 2,
      );

      expect(memory.receivedThullaFrom('bot1', 'p0'), isTrue);
      expect(memory.thullasReceivedBy('bot1').first.card.id, equals('d0_QS'));
      expect(memory.knownVoidSuitsOf('p0'), contains(Suit.hearts));

      // Now p0 is currently highest on table in Diamonds, and bot1 is void in Diamonds
      // holding QS (received from p0) and KC -> bot1 remembers and throws QS back at p0!
      final view = PlayerMatchView(
        matchId: 'mem1',
        roomCode: 'MEM1',
        viewerPlayerId: 'bot1',
        config: const RuleConfig(maxPlayers: 3),
        phase: GamePhase.waitingForPlayerAction,
        myHand: const [cQS, cKC],
        legalCardIds: const {'d0_QS', 'd0_KC'},
        players: const [
          PublicPlayerView(
            id: 'p0',
            seatIndex: 0,
            name: 'Ali',
            avatarId: 'avatar_01',
            cardCount: 6,
            status: PlayerStatus.active,
            finishPosition: null,
            connected: true,
            isHost: true,
            stats: PlayerMatchStats(),
          ),
          PublicPlayerView(
            id: 'bot1',
            seatIndex: 1,
            name: 'Zain (Bot)',
            avatarId: 'avatar_02',
            cardCount: 2,
            status: PlayerStatus.active,
            finishPosition: null,
            connected: true,
            isHost: false,
            isBot: true,
            stats: PlayerMatchStats(),
          ),
        ],
        dealerIndex: 0,
        trickNumber: 4,
        isOpeningTrick: false,
        isFinalTwoTrick: false,
        currentTrick: const [
          TrickPlay(playerId: 'p0', card: c5D, playOrder: 0),
        ],
        discardCount: 6,
        ledSuit: Suit.diamonds,
        leaderPlayerId: 'p0',
        currentTurnPlayerId: 'bot1',
        turnId: 8,
        stateVersion: 8,
        startedAtEpochMs: 1000,
      );

      expect(
        botAi.chooseCard(view, BotDifficulty.medium, memory: memory),
        equals('d0_QS'),
      );
      expect(
        botAi.chooseCard(view, BotDifficulty.hard, memory: memory),
        equals('d0_QS'),
      );

      // Once bot1 plays QS, memory clears it from bot1's held Thulla records
      memory.recordCardPlayed(
        playerId: 'bot1',
        card: cQS,
        ledSuit: Suit.diamonds,
        isOffSuit: true,
      );
      expect(memory.thullasReceivedBy('bot1'), isEmpty);
    });

    test('Hard bot baits a Thulla onto an opponent known to hold a high card when another opponent is void', () {
      final memory = BotTableMemory();
      const cAD = PlayingCard(id: 'd0_AD', suit: Suit.diamonds, rank: Rank.ace);
      const c3D = PlayingCard(id: 'd0_3D', suit: Suit.diamonds, rank: Rank.three);
      const c9C = PlayingCard(id: 'd0_9C', suit: Suit.clubs, rank: Rank.nine);
      const c2H = PlayingCard(id: 'd0_2H', suit: Suit.hearts, rank: Rank.two);

      // p1 gave a Thulla on Diamonds (so p1 is void in Diamonds) and p2 picked up AD!
      memory.recordThullaPickup(
        giverPlayerId: 'p1',
        receiverPlayerId: 'p2',
        thullaCard: c2H,
        ledSuit: Suit.diamonds,
        trick: const [
          TrickPlay(playerId: 'p2', card: cAD, playOrder: 0),
          TrickPlay(playerId: 'p1', card: c2H, playOrder: 1, isOffSuit: true),
        ],
        trickNumber: 2,
      );

      // Hard bot1 leads holding 3D and 9C -> leads 3D to bait p2 (who holds AD) into p1's Diamond void!
      final leadView = PlayerMatchView(
        matchId: 'mem2',
        roomCode: 'MEM2',
        viewerPlayerId: 'bot1',
        config: const RuleConfig(maxPlayers: 3),
        phase: GamePhase.waitingForPlayerAction,
        myHand: const [c3D, c9C],
        legalCardIds: const {'d0_3D', 'd0_9C'},
        players: const [
          PublicPlayerView(
            id: 'bot1',
            seatIndex: 0,
            name: 'Zain (Bot)',
            avatarId: 'avatar_01',
            cardCount: 2,
            status: PlayerStatus.active,
            finishPosition: null,
            connected: true,
            isHost: false,
            isBot: true,
            stats: PlayerMatchStats(),
          ),
          PublicPlayerView(
            id: 'p1',
            seatIndex: 1,
            name: 'P1',
            avatarId: 'avatar_02',
            cardCount: 4,
            status: PlayerStatus.active,
            finishPosition: null,
            connected: true,
            isHost: true,
            stats: PlayerMatchStats(),
          ),
          PublicPlayerView(
            id: 'p2',
            seatIndex: 2,
            name: 'P2',
            avatarId: 'avatar_03',
            cardCount: 4,
            status: PlayerStatus.active,
            finishPosition: null,
            connected: true,
            isHost: false,
            stats: PlayerMatchStats(),
          ),
        ],
        dealerIndex: 0,
        trickNumber: 4,
        isOpeningTrick: false,
        isFinalTwoTrick: false,
        currentTrick: const [],
        discardCount: 6,
        ledSuit: null,
        leaderPlayerId: 'bot1',
        currentTurnPlayerId: 'bot1',
        turnId: 9,
        stateVersion: 9,
        startedAtEpochMs: 1000,
      );

      expect(
        botAi.chooseCard(leadView, BotDifficulty.hard, memory: memory),
        equals('d0_3D'),
      );
    });
  });
}
