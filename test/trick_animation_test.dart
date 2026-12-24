import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thulla_master/game_engine/game_engine.dart';
import 'package:thulla_master/presentation/widgets/playing_card_widget.dart';
import 'package:thulla_master/presentation/widgets/trick_table_layer.dart';

PlayerMatchView _makeView({
  required GamePhase phase,
  required List<TrickPlay> trick,
  PendingTrickResolution? pending,
}) {
  return PlayerMatchView(
    matchId: 'anim_m1',
    roomCode: 'TH2026',
    viewerPlayerId: 'p0',
    config: const RuleConfig(maxPlayers: 4),
    phase: phase,
    myHand: const [],
    legalCardIds: const {},
    players: const [
      PublicPlayerView(
        id: 'p0',
        seatIndex: 0,
        name: 'Abdul',
        avatarId: 'avatar_01',
        cardCount: 10,
        status: PlayerStatus.active,
        finishPosition: null,
        connected: true,
        isHost: true,
        stats: PlayerMatchStats(),
      ),
      PublicPlayerView(
        id: 'p1',
        seatIndex: 1,
        name: 'Ali',
        avatarId: 'avatar_02',
        cardCount: 10,
        status: PlayerStatus.active,
        finishPosition: null,
        connected: true,
        isHost: false,
        stats: PlayerMatchStats(),
      ),
      PublicPlayerView(
        id: 'p2',
        seatIndex: 2,
        name: 'Sara',
        avatarId: 'avatar_03',
        cardCount: 10,
        status: PlayerStatus.active,
        finishPosition: null,
        connected: true,
        isHost: false,
        stats: PlayerMatchStats(),
      ),
    ],
    dealerIndex: 0,
    trickNumber: 2,
    isOpeningTrick: false,
    isFinalTwoTrick: false,
    currentTrick: trick,
    discardCount: 3,
    ledSuit: Suit.hearts,
    leaderPlayerId: 'p0',
    currentTurnPlayerId: 'p0',
    turnId: 5,
    stateVersion: 10,
    startedAtEpochMs: 1000,
    pendingResolution: pending,
  );
}

Widget _wrap(PlayerMatchView view) {
  return MaterialApp(
    home: Scaffold(
      body: SizedBox(
        width: 800,
        height: 450,
        child: TrickTableLayer(
          view: view,
          discardPileAlignment: const Alignment(-0.34, -0.40),
          cardWidth: 72,
          cardHeight: 100,
          seatAlignmentForPlayer: (pid) {
            if (pid == 'p0') return const Alignment(0, 0.85);
            if (pid == 'p1') return const Alignment(-0.8, -0.2);
            return const Alignment(0.8, -0.2);
          },
          tableSlotForPlay: (_, index, total) {
            final x = (index - (total - 1) / 2) * 0.22;
            return Alignment(x, -0.08);
          },
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('Normal trick keeps all cards visible and transitions smoothly to collectingTrick',
      (tester) async {
    const c1 = PlayingCard(id: 'd0_2H', suit: Suit.hearts, rank: Rank.two);
    const c2 = PlayingCard(id: 'd0_KH', suit: Suit.hearts, rank: Rank.king);
    const trick = [
      TrickPlay(playerId: 'p0', card: c1, playOrder: 0),
      TrickPlay(playerId: 'p1', card: c2, playOrder: 1),
    ];

    final displayView = _makeView(
      phase: GamePhase.cleanTrickResolution,
      trick: trick,
      pending: const PendingTrickResolution(
        resolutionId: 'res_1',
        isThulla: false,
        stage: ResolutionStage.displaying,
        cardCount: 2,
        winnerPlayerId: 'p1',
      ),
    );

    await tester.pumpWidget(_wrap(displayView));
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(PlayingCardWidget), findsNWidgets(2));

    // Transition to collecting stage -> cards slide together to discard pile
    final collectView = _makeView(
      phase: GamePhase.collectingTrick,
      trick: trick,
      pending: const PendingTrickResolution(
        resolutionId: 'res_1',
        isThulla: false,
        stage: ResolutionStage.collecting,
        cardCount: 2,
        winnerPlayerId: 'p1',
      ),
    );
    await tester.pumpWidget(_wrap(collectView));
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.byType(PlayingCardWidget), findsNWidgets(2));
  });

  testWidgets('Thulla 5-step sequence displays all cards, triggers impact header at slam, and slides to receiver',
      (tester) async {
    const c1 = PlayingCard(id: 'd0_2H', suit: Suit.hearts, rank: Rank.two);
    const c2 = PlayingCard(id: 'd0_KH', suit: Suit.hearts, rank: Rank.king);
    const c3 = PlayingCard(id: 'd0_AS', suit: Suit.spades, rank: Rank.ace);
    const trick = [
      TrickPlay(playerId: 'p0', card: c1, playOrder: 0),
      TrickPlay(playerId: 'p1', card: c2, playOrder: 1),
      TrickPlay(playerId: 'p2', card: c3, playOrder: 2, isOffSuit: true),
    ];

    final thullaView = _makeView(
      phase: GamePhase.thullaResolution,
      trick: trick,
      pending: const PendingTrickResolution(
        resolutionId: 'res_thulla_1',
        isThulla: true,
        stage: ResolutionStage.displaying,
        cardCount: 3,
        thullaActorPlayerId: 'p2',
        thullaTargetPlayerId: 'p1',
        thullaCard: c3,
      ),
    );

    await tester.pumpWidget(_wrap(thullaView));
    // Step 1 & 2 (before sky launch & slam): all 3 cards visible, impact banner NOT yet shown
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.byType(PlayingCardWidget), findsNWidgets(3));
    expect(find.text('Ali picks up 3 cards!'), findsNothing);

    // Step 3 & 4 (after sky launch + slam at ~1830ms): impact header with exact receiver shown!
    await tester.pump(const Duration(milliseconds: 1300));
    expect(find.byType(PlayingCardWidget), findsNWidgets(3));
    expect(find.text('Ali picks up 3 cards!'), findsWidgets);

    // Step 5 (cardPickup collecting stage): slides all 3 cards to Ali's seat cleanly
    final pickupView = _makeView(
      phase: GamePhase.cardPickup,
      trick: trick,
      pending: const PendingTrickResolution(
        resolutionId: 'res_thulla_1',
        isThulla: true,
        stage: ResolutionStage.collecting,
        cardCount: 3,
        thullaActorPlayerId: 'p2',
        thullaTargetPlayerId: 'p1',
        thullaCard: c3,
      ),
    );
    await tester.pumpWidget(_wrap(pickupView));
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.byType(PlayingCardWidget), findsNWidgets(3));
  });
}
