import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../app/app_controller.dart';
import '../../game_engine/game_engine.dart';
import '../../multiplayer/multiplayer.dart';
import '../../platform/web_fullscreen.dart';
import '../layout/table_layout.dart';
import '../themes/game_theme.dart';
import '../widgets/game_widgets.dart';
import '../widgets/manual_card_selection_row.dart';
import '../widgets/playing_card_widget.dart';
import '../widgets/trick_table_layer.dart';
import 'main_menu_screen.dart';
import 'results_screen.dart';
import 'settings_screen.dart';

class GameplayScreen extends StatefulWidget {
  const GameplayScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<GameplayScreen> createState() => _GameplayScreenState();
}

class _GameplayScreenState extends State<GameplayScreen> {
  String? _selectedCardId;
  late HandSortMode _sortMode;
  bool _showEmotePanel = false;
  int _emoteTab = 0; // 0 = Animated GIFs, 1 = Quick Chat
  bool _showThullaBanner = false;
  String? _bannerText;
  bool _navigatedToResults = false;
  StreamSubscription<MatchEvent>? _evSub;
  Timer? _bannerTimer;
  Timer? _turnCountdownTimer;
  int _remainingSeconds = 0;
  int _lastTurnId = -1;
  late final WebFullscreenController _fullscreen;
  StreamSubscription<bool>? _fsSub;
  bool _isFullscreen = false;
  ({String id, String? fromPlayerId, String toPlayerId, PlayingCard? revealCard})?
      _activeTransferFlight;
  Timer? _flightTimer;
  bool _showDealAnimation = true;
  String? _dealtMatchId;
  String? _announcedShowdownMatchId;

  @override
  void initState() {
    super.initState();
    _fullscreen = createWebFullscreenController();
    _isFullscreen = _fullscreen.isFullscreen;
    _fsSub = _fullscreen.onFullscreenChange.listen((fs) {
      if (mounted) setState(() => _isFullscreen = fs);
    });
    _sortMode = widget.controller.storage.settings.defaultSortMode;
    widget.controller.addListener(_onUpdate);
    _evSub = widget.controller.client.matchEvents.listen(_onEvent);
    _syncTurnTimer();
  }

  void _onUpdate() {
    if (!mounted) return;
    final view = widget.controller.client.matchView;
    if (view != null &&
        view.phase == GamePhase.matchCompleted &&
        !_navigatedToResults) {
      _navigatedToResults = true;
      Future<void>.delayed(const Duration(milliseconds: 900), () {
        if (!mounted) return;
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => ResultsScreen(controller: widget.controller),
          ),
        );
      });
    }
    if (view != null &&
        view.isFinalTwoTrick &&
        _announcedShowdownMatchId != view.matchId) {
      _announcedShowdownMatchId = view.matchId;
      widget.controller.audio.playShowdownCallout();
    }
    _syncTurnTimer();
    setState(() {});
  }

  void _syncTurnTimer() {
    final view = widget.controller.client.matchView;
    if (view == null || view.config.turnTimerSeconds <= 0) {
      _turnCountdownTimer?.cancel();
      _remainingSeconds = 0;
      return;
    }
    if (view.turnId != _lastTurnId) {
      _lastTurnId = view.turnId;
      _remainingSeconds = view.config.turnTimerSeconds;
      _turnCountdownTimer?.cancel();
      if (view.phase.isPlayablePhase) {
        _turnCountdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
          if (!mounted) return;
          setState(() {
            if (_remainingSeconds > 0) _remainingSeconds--;
          });
        });
      }
    }
  }

  void _onEvent(MatchEvent ev) {
    if (!mounted) return;
    // Thulla impact banner is now synchronized with Step 3 slam inside TrickTableLayer!
    if (ev.type == MatchEventType.matchStarted) {
      if (!widget.controller.storage.settings.reducedMotion) {
        setState(() => _showDealAnimation = true);
      }
    } else if (ev.type == MatchEventType.playerSafe) {
      widget.controller.audio.playBachGayaCallout();
      _triggerBanner(ev.message ?? 'BACH GAYA! SAFE!', isThulla: false);
    } else if (ev.type == MatchEventType.matchCompleted) {
      widget.controller.audio.playBhabhiCallout();
    } else if (ev.type == MatchEventType.powerDraw) {
      _triggerBanner(ev.message ?? 'Power Draw!', isThulla: false);
    } else if (ev.type == MatchEventType.manualCardSelected &&
        ev.actorPlayerId != null) {
      widget.controller.audio.playCardPickup();
      _triggerCardFlight(
        id: ev.eventId.isNotEmpty ? ev.eventId : 'sel_${ev.sequence}',
        fromPlayerId: null, // From central face-down table row
        toPlayerId: ev.actorPlayerId!,
        revealCard: ev.card,
      );
    } else if (ev.type == MatchEventType.cardRequestAccepted &&
        ev.actorPlayerId != null &&
        ev.targetPlayerId != null) {
      widget.controller.audio.playCardPickup();
      _triggerCardFlight(
        id: ev.eventId.isNotEmpty ? ev.eventId : 'req_${ev.sequence}',
        fromPlayerId: ev.actorPlayerId,
        toPlayerId: ev.targetPlayerId!,
      );
      _triggerBanner(ev.message ?? 'Card transferred!', isThulla: false);
    } else if (ev.type == MatchEventType.cardRequestDeclined) {
      _triggerBanner(ev.message ?? 'Card request declined.', isThulla: false);
    }
  }

  void _triggerCardFlight({
    required String id,
    required String? fromPlayerId,
    required String toPlayerId,
    PlayingCard? revealCard,
  }) {
    _flightTimer?.cancel();
    setState(() {
      _activeTransferFlight = (
        id: id,
        fromPlayerId: fromPlayerId,
        toPlayerId: toPlayerId,
        revealCard: revealCard,
      );
    });
    _flightTimer = Timer(
      Duration(milliseconds: revealCard != null ? 720 : 520),
      () {
        if (mounted) setState(() => _activeTransferFlight = null);
      },
    );
  }

  void _showAskCardDialog(PlayerMatchView view, PublicPlayerView me) {
    widget.controller.audio.playButtonClick();
    final eligible = view.players
        .where((p) => p.id != me.id && p.isActive && p.cardCount > 0)
        .toList();
    if (eligible.isEmpty) {
      _triggerBanner('No opponents with cards available.', isThulla: false);
      return;
    }
    showDialog<void>(
      context: context,
      builder: (ctx) => CartoonDialogFrame(
        title: 'Ask for Cards',
        onClose: () => Navigator.of(ctx).pop(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Choose an opponent to ask for ALL their cards (they can Give All or Do Not Give):',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            ...eligible.map(
              (opp) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  onTap: () {
                    Navigator.of(ctx).pop();
                    widget.controller.audio.playButtonClick();
                    widget.controller.client.requestCardFrom(opp.id);
                    _triggerBanner(
                      'Requested a card from ${opp.name}...',
                      isThulla: false,
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0E3A7A),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: GameColors.strokeBlack,
                        width: 2,
                      ),
                    ),
                    child: Row(
                      children: [
                        PlayerAvatarFrame(avatarId: opp.avatarId, size: 42),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                opp.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 15,
                                ),
                              ),
                              Text(
                                '${opp.cardCount} cards in hand',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.white70,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.card_giftcard,
                          color: GameColors.goldTop,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _triggerBanner(String text, {required bool isThulla}) {
    _bannerTimer?.cancel();
    setState(() {
      _showThullaBanner = isThulla;
      _bannerText = text;
    });
    _bannerTimer = Timer(const Duration(milliseconds: 1900), () {
      if (mounted) {
        setState(() {
          _showThullaBanner = false;
          _bannerText = null;
        });
      }
    });
  }

  @override
  void dispose() {
    _fsSub?.cancel();
    _fullscreen.dispose();
    _evSub?.cancel();
    _bannerTimer?.cancel();
    _flightTimer?.cancel();
    _turnCountdownTimer?.cancel();
    widget.controller.removeListener(_onUpdate);
    super.dispose();
  }

  Future<void> _toggleWebFullscreen() async {
    widget.controller.audio.playButtonClick();
    if (_fullscreen.isSupported) {
      await _fullscreen.toggleFullscreen();
      if (mounted) setState(() => _isFullscreen = _fullscreen.isFullscreen);
      return;
    }
    if (!mounted) return;
    showDialog<void>(
      context: context,
      builder: (ctx) => CartoonDialogFrame(
        title: 'Full-Screen Tip',
        onClose: () => Navigator.of(ctx).pop(),
        child: const Text(
          'Your mobile browser restricts programmatic fullscreen.\n\n'
          'Tap your browser menu → "Add to Home Screen" to play full-screen without the address bar!',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, height: 1.4),
        ),
      ),
    );
  }

  void _onCardTap(PlayingCard card, bool isLegal) {
    if (!isLegal) return;
    if (_selectedCardId == card.id) {
      // Second tap plays the card immediately!
      widget.controller.client.playCard(card.id);
      setState(() => _selectedCardId = null);
    } else {
      widget.controller.audio.playCardSelect();
      setState(() => _selectedCardId = card.id);
    }
  }

  void _showMenuDialog() {
    widget.controller.audio.playButtonClick();
    final isHost = widget.controller.client.isHost;
    final view = widget.controller.client.matchView;
    showDialog<void>(
      context: context,
      builder: (ctx) => CartoonDialogFrame(
        title: 'Game Menu',
        onClose: () => Navigator.of(ctx).pop(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isHost && view != null) ...[
              GlossyGameButton(
                label: view.phase == GamePhase.matchPaused
                    ? 'Resume Match'
                    : 'Pause Match',
                icon: view.phase == GamePhase.matchPaused
                    ? Icons.play_arrow
                    : Icons.pause,
                style: GlossyButtonStyle.gold,
                minWidth: 220,
                onPressed: () {
                  Navigator.of(ctx).pop();
                  widget.controller.client.togglePause();
                },
              ),
              const SizedBox(height: 10),
            ],
            GlossyGameButton(
              label: 'Audio & Settings',
              icon: Icons.settings,
              style: GlossyButtonStyle.sky,
              minWidth: 220,
              onPressed: () {
                Navigator.of(ctx).pop();
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        SettingsScreen(controller: widget.controller),
                  ),
                );
              },
            ),
            const SizedBox(height: 10),
            GlossyGameButton(
              label: 'Resync Table',
              icon: Icons.sync,
              style: GlossyButtonStyle.green,
              minWidth: 220,
              onPressed: () {
                Navigator.of(ctx).pop();
                widget.controller.client.requestResync();
              },
            ),
            const SizedBox(height: 10),
            GlossyGameButton(
              label: 'Leave Match',
              icon: Icons.exit_to_app,
              style: GlossyButtonStyle.red,
              minWidth: 220,
              onPressed: () async {
                Navigator.of(ctx).pop();
                await widget.controller.leaveRoom();
                if (!mounted) return;
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(
                    builder: (_) =>
                        MainMenuScreen(controller: widget.controller),
                  ),
                  (_) => false,
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final view = widget.controller.client.matchView;
    final conn = widget.controller.client.connectionState;
    if (view == null) {
      return const Scaffold(
        body: CheckeredBlueBackground(
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    final myIdx = view.players.indexWhere((p) => p.id == view.viewerPlayerId);
    final safeMyIdx = myIdx < 0 ? 0 : myIdx;
    final me = view.players[safeMyIdx];

    // Opponents arranged strictly clockwise starting from seat after local player
    final opponents = <PublicPlayerView>[];
    for (var offset = 1; offset < view.players.length; offset++) {
      opponents.add(view.players[(safeMyIdx + offset) % view.players.length]);
    }

    final sortedHand = HandSortHelper.sortHand(view.myHand, _sortMode);
    final size = MediaQuery.of(context).size;
    final layout = TableLayout.compute(
      screenSize: size,
      playerCount: view.players.length,
    );
    final isCompact = layout.isCompact;
    final isUltraShort = size.height < 360;
    final handHeight = isUltraShort ? 92.0 : (isCompact ? 108.0 : 128.0);
    final oppAligns = layout.opponentAvatarAlignments;
    final emotes = widget.controller.client.activeEmotes;

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Full-bleed Backyard Wooden Table Background
          Image.asset(
            'assets/tables/${view.config.tableTheme}.jpg',
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) =>
                Container(color: const Color(0xFF2E7D32)),
          ),

          SafeArea(
            child: Stack(
              children: [
                // 2. Top-Left Info Pill (Trick #, Mode, Led Suit, Timer)
                Positioned(
                  top: 6,
                  left: 8,
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.62),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.white24),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              view.isOpeningTrick
                                  ? 'OPENING TRICK'
                                  : (view.isFinalTwoTrick
                                      ? '1v1 SHOWDOWN'
                                      : 'TRICK #${view.trickNumber}'),
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 11,
                                color: GameColors.turnGlow,
                              ),
                            ),
                            if (view.ledSuit != null) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 1,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  '${view.ledSuit!.symbol} ${view.ledSuit!.displayName}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w900,
                                    color: view.ledSuit!.isRed
                                        ? Colors.red.shade700
                                        : Colors.black,
                                  ),
                                ),
                              ),
                            ],
                            if (_remainingSeconds > 0) ...[
                              const SizedBox(width: 8),
                              Icon(
                                Icons.timer,
                                size: 13,
                                color: _remainingSeconds <= 5
                                    ? Colors.redAccent
                                    : Colors.white,
                              ),
                              const SizedBox(width: 2),
                              Text(
                                '${_remainingSeconds}s',
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 12,
                                  color: _remainingSeconds <= 5
                                      ? Colors.redAccent
                                      : Colors.white,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // 3. Top-Right Menu, Emote & Web Fullscreen Buttons
                Positioned(
                  top: isUltraShort ? 4 : 6,
                  right: 8,
                  child: Row(
                    children: [
                      if (kIsWeb) ...[
                        _TableMiniButton(
                          icon: _isFullscreen
                              ? Icons.fullscreen_exit
                              : Icons.fullscreen,
                          onTap: _toggleWebFullscreen,
                        ),
                        const SizedBox(width: 6),
                      ],
                      _TableMiniButton(
                        icon: Icons.chat_bubble_outline,
                        onTap: () {
                          widget.controller.audio.playButtonClick();
                          setState(() => _showEmotePanel = !_showEmotePanel);
                        },
                      ),
                      const SizedBox(width: 6),
                      _TableMiniButton(
                        icon: Icons.menu,
                        onTap: _showMenuDialog,
                      ),
                    ],
                  ),
                ),

                // 4. Discard Pile Indicator (top-left of wooden table)
                if (view.discardCount > 0)
                  Align(
                    alignment: layout.discardPileAlignment,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const PlayingCardWidget(
                          faceDown: true,
                          width: 44,
                          height: 62,
                        ),
                        const SizedBox(height: 2),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black87,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '${view.discardCount}',
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                // 5. Opponents Seated Clockwise (with 1-tap Ask Card gift badge!)
                for (var i = 0; i < opponents.length; i++)
                  Align(
                    alignment: oppAligns[i],
                    child: _OpponentSeatWidget(
                      player: opponents[i],
                      isActiveTurn:
                          (view.currentTurnPlayerId == opponents[i].id &&
                                  view.phase.isPlayablePhase) ||
                              (view.isManualCardSelection &&
                                  view.pendingCardSelection?.pickerPlayerId ==
                                      opponents[i].id),
                      isLeader: view.leaderPlayerId == opponents[i].id,
                      compact: isCompact || opponents.length >= 5,
                      emote: emotes[opponents[i].id],
                      canAskCard: me.isActive &&
                          opponents[i].isActive &&
                          opponents[i].cardCount > 0 &&
                          view.phase != GamePhase.matchCompleted &&
                          view.phase != GamePhase.matchPaused &&
                          !view.activeCardRequests
                              .any((r) => r.requesterPlayerId == me.id),
                      onAskCard: () {
                        widget.controller.audio.playButtonClick();
                        widget.controller.client
                            .requestCardFrom(opponents[i].id);
                        _triggerBanner(
                          'Requested a card from ${opponents[i].name}...',
                          isThulla: false,
                        );
                      },
                    ),
                  ),

                // 6. Central Trick Area / Manual Final-Stage Card Selection Row
                if (view.isManualCardSelection)
                  Align(
                    alignment: const Alignment(0.0, 0.14),
                    child: ManualCardSelectionRow(
                      selection: view.pendingCardSelection!,
                      pickerName: view.players
                              .where((p) =>
                                  p.id ==
                                  view.pendingCardSelection!.pickerPlayerId)
                              .firstOrNull
                              ?.name ??
                          'Player',
                      isMySelection: view.isMyManualSelection,
                      isPickingFromMe:
                          view.pendingCardSelection!.sourcePlayerId == me.id,
                      compact: isCompact,
                      onSelectSlot: (slotIdx) {
                        widget.controller.audio.playCardSelect();
                        widget.controller.client.selectManualCard(
                          view.pendingCardSelection!.selectionId,
                          slotIdx,
                        );
                      },
                    ),
                  )
                else if (view.currentTrick.isEmpty)
                  Align(
                    alignment: const Alignment(0.0, -0.08),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black38,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: OutlinedGameText(
                        view.isMyTurn
                            ? (view.isOpeningTrick
                                ? 'Your Turn — Play A♠!'
                                : 'Your Turn — Lead any card')
                            : 'Waiting for ${view.players.firstWhere((p) => p.id == view.currentTurnPlayerId).name}...',
                        fontSize: 14,
                        strokeWidth: 2,
                      ),
                    ),
                  )
                else
                  Positioned.fill(
                    child: TrickTableLayer(
                      view: view,
                      discardPileAlignment: layout.discardPileAlignment,
                      cardWidth: layout.tableCardWidth,
                      cardHeight: layout.tableCardHeight,
                      reducedMotion:
                          widget.controller.storage.settings.reducedMotion,
                      seatAlignmentForPlayer: (pid) {
                        if (pid == me.id) return layout.localAvatarAlignment;
                        final oppIdx =
                            opponents.indexWhere((o) => o.id == pid);
                        if (oppIdx >= 0 && oppIdx < oppAligns.length) {
                          return oppAligns[oppIdx];
                        }
                        return Alignment.center;
                      },
                      tableSlotForPlay: (play, index, total) {
                        if (play.playerId == me.id) {
                          return layout.localCardSlot;
                        }
                        final oppIdx = opponents
                            .indexWhere((o) => o.id == play.playerId);
                        if (oppIdx >= 0 &&
                            oppIdx < layout.opponentCardSlots.length) {
                          return layout.opponentCardSlots[oppIdx];
                        }
                        return Alignment.center;
                      },
                    ),
                  ),

                // 6a. Match-Start Clockwise Card Dealing Animation
                if (_showDealAnimation &&
                    !widget.controller.storage.settings.reducedMotion &&
                    view.trickNumber == 1 &&
                    view.currentTrick.isEmpty &&
                    _dealtMatchId != view.matchId)
                  Positioned.fill(
                    child: MatchDealingAnimationOverlay(
                      seatAlignments: [
                        layout.localAvatarAlignment,
                        ...oppAligns,
                      ],
                      onComplete: () {
                        if (mounted) {
                          setState(() {
                            _showDealAnimation = false;
                            _dealtMatchId = view.matchId;
                          });
                        }
                      },
                    ),
                  ),

                // 6b. Smooth Card Transfer Flight Animation (Ask Card / Manual Selection 3D Flip)
                if (_activeTransferFlight != null)
                  Positioned.fill(
                    child: CardTransferFlightOverlay(
                      transferId: _activeTransferFlight!.id,
                      revealCard: _activeTransferFlight!.revealCard,
                      fromAlignment: _activeTransferFlight!.fromPlayerId == null
                          ? const Alignment(0.0, 0.14)
                          : (_activeTransferFlight!.fromPlayerId == me.id
                              ? layout.localAvatarAlignment
                              : (opponents.indexWhere((o) =>
                                          o.id ==
                                          _activeTransferFlight!.fromPlayerId) >=
                                      0
                                  ? oppAligns[opponents.indexWhere((o) =>
                                      o.id ==
                                      _activeTransferFlight!.fromPlayerId)]
                                  : Alignment.center)),
                      toAlignment: _activeTransferFlight!.toPlayerId == me.id
                          ? layout.localAvatarAlignment
                          : (opponents.indexWhere((o) =>
                                      o.id ==
                                      _activeTransferFlight!.toPlayerId) >=
                                  0
                              ? oppAligns[opponents.indexWhere((o) =>
                                  o.id == _activeTransferFlight!.toPlayerId)]
                              : Alignment.center),
                    ),
                  ),

                // 6c. Incoming "Ask for Cards" Request Notification (Give All / Do Not Give)
                ...view.activeCardRequests
                    .where((r) => r.targetPlayerId == me.id)
                    .take(1)
                    .map((req) {
                  final asker = view.players
                      .where((p) => p.id == req.requesterPlayerId)
                      .firstOrNull;
                  return Align(
                    alignment: const Alignment(0.0, -0.68),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: GameColors.dialogHeader,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: GameColors.turnGlow,
                          width: 2.5,
                        ),
                        boxShadow: const [
                          BoxShadow(color: Colors.black54, blurRadius: 10),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.card_giftcard,
                            color: GameColors.turnGlow,
                            size: 22,
                          ),
                          const SizedBox(width: 8),
                          OutlinedGameText(
                            '${asker?.name ?? "Player"} asks for ALL your cards!',
                            fontSize: 13,
                            strokeWidth: 2,
                          ),
                          const SizedBox(width: 10),
                          GlossyGameButton(
                            label: 'Give All (${me.cardCount})',
                            style: GlossyButtonStyle.green,
                            height: 34,
                            minWidth: 106,
                            fontSize: 13,
                            onPressed: () {
                              widget.controller.audio.playButtonClick();
                              widget.controller.client.respondToCardRequest(
                                req.requestId,
                                accept: true,
                              );
                            },
                          ),
                          const SizedBox(width: 6),
                          GlossyGameButton(
                            label: 'Do Not Give',
                            style: GlossyButtonStyle.red,
                            height: 34,
                            minWidth: 102,
                            fontSize: 13,
                            onPressed: () {
                              widget.controller.audio.playButtonClose();
                              widget.controller.client.respondToCardRequest(
                                req.requestId,
                                accept: false,
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  );
                }),

                // 7. Local Player Avatar (bottom-left like screenshots 5–8)
                Positioned(
                  bottom: handHeight - (isUltraShort ? 18 : 16),
                  left: 10,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (emotes[me.id] != null)
                        _EmoteBubble(emote: emotes[me.id]!),
                      PlayerAvatarFrame(
                        avatarId: me.avatarId,
                        size: isUltraShort ? 46 : (isCompact ? 54 : 64),
                        isActiveTurn: view.isMyTurn || view.isMyManualSelection,
                        cardCount: me.cardCount,
                        isLeader: view.leaderPlayerId == me.id,
                        isHost: me.isHost,
                        finishPosition: me.finishPosition,
                        isBhabhi: me.isBhabhi,
                        connected: me.connected,
                      ),
                      const SizedBox(height: 3),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: GameColors.darkPill,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.black, width: 1.5),
                        ),
                        child: Text(
                          me.name,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // 8. Floating Sort + Play Selected Button (bottom-right like screenshots)
                Positioned(
                  bottom: handHeight - (isUltraShort ? 10 : 12),
                  right: 10,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_selectedCardId != null && view.isMyTurn) ...[
                        GlossyGameButton(
                          label: 'Play',
                          icon: Icons.upload,
                          style: GlossyButtonStyle.green,
                          height: 40,
                          minWidth: 92,
                          fontSize: 15,
                          onPressed: () {
                            final cid = _selectedCardId;
                            if (cid != null) {
                              widget.controller.client.playCard(cid);
                              setState(() => _selectedCardId = null);
                            }
                          },
                        ),
                        const SizedBox(width: 8),
                      ],
                      if (me.isActive &&
                          view.phase != GamePhase.matchCompleted &&
                          view.phase != GamePhase.matchPaused &&
                          !view.activeCardRequests
                              .any((r) => r.requesterPlayerId == me.id)) ...[
                        GlossyGameButton(
                          label: 'Ask Cards',
                          icon: Icons.card_giftcard,
                          style: GlossyButtonStyle.gold,
                          height: 40,
                          minWidth: 102,
                          fontSize: 13,
                          onPressed: () => _showAskCardDialog(view, me),
                        ),
                        const SizedBox(width: 8),
                      ],
                      GlossyGameButton(
                        label: _sortMode == HandSortMode.bySuit
                            ? 'Sort: Suit'
                            : 'Sort: Rank',
                        style: GlossyButtonStyle.sky,
                        height: 40,
                        minWidth: 96,
                        fontSize: 14,
                        onPressed: () {
                          widget.controller.audio.playCardSelect();
                          setState(() {
                            _sortMode = _sortMode == HandSortMode.bySuit
                                ? HandSortMode.byRank
                                : HandSortMode.bySuit;
                          });
                        },
                      ),
                    ],
                  ),
                ),

                // 9. Local Player Interactive Hand (bottom center, smoothly scrollable for large hands)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 2,
                  height: handHeight,
                  child: sortedHand.isEmpty
                      ? Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: GameColors.greenMid,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: GameColors.strokeBlack,
                                width: 2.5,
                              ),
                            ),
                            child: const OutlinedGameText(
                              'YOU ARE SAFE! Spectating remaining players...',
                              fontSize: 15,
                            ),
                          ),
                        )
                      : _InteractiveCardHand(
                          cards: sortedHand,
                          legalIds: view.isMyTurn
                              ? view.legalCardIds
                              : const <String>{},
                          selectedCardId: _selectedCardId,
                          isMyTurn: view.isMyTurn,
                          compact: isCompact,
                          onTapCard: _onCardTap,
                          onSwipePlayCard: (card) {
                            widget.controller.client.playCard(card.id);
                            setState(() => _selectedCardId = null);
                          },
                        ),
                ),

                // 10. Animated GIFs, Emotes & Quick Chat Drawer
                if (_showEmotePanel)
                  Positioned(
                    top: 52,
                    right: 10,
                    bottom: 84,
                    width: 260,
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xF0182032),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.white24, width: 2),
                        boxShadow: const [
                          BoxShadow(color: Colors.black54, blurRadius: 12),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const OutlinedGameText(
                                'GIFs & Chat',
                                fontSize: 14,
                                strokeWidth: 2,
                              ),
                              const Spacer(),
                              GestureDetector(
                                onTap: () =>
                                    setState(() => _showEmotePanel = false),
                                child: const Icon(Icons.close, size: 20),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: GestureDetector(
                                  onTap: () => setState(() => _emoteTab = 0),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 5,
                                    ),
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: _emoteTab == 0
                                          ? GameColors.skyMid
                                          : Colors.white12,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Text(
                                      'GIFs',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: GestureDetector(
                                  onTap: () => setState(() => _emoteTab = 1),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 5,
                                    ),
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: _emoteTab == 1
                                          ? GameColors.skyMid
                                          : Colors.white12,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Text(
                                      'Chat',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (_emoteTab == 0)
                            Expanded(
                              child: GridView.builder(
                                gridDelegate:
                                    const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 3,
                                  mainAxisSpacing: 6,
                                  crossAxisSpacing: 6,
                                  childAspectRatio: 0.95,
                                ),
                                itemCount: kReactionGifs.length,
                                itemBuilder: (_, idx) {
                                  final g = kReactionGifs[idx];
                                  return GestureDetector(
                                    onTap: () {
                                      widget.controller.audio.playButtonClick();
                                      widget.controller.client
                                          .sendEmote(emoteId: g.id);
                                      setState(() => _showEmotePanel = false);
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.all(4),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: GameColors.strokeBlack,
                                          width: 1.5,
                                        ),
                                      ),
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Expanded(
                                            child: Image.asset(
                                              g.assetPath,
                                              fit: BoxFit.contain,
                                            ),
                                          ),
                                          Text(
                                            g.label,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Colors.black87,
                                              fontWeight: FontWeight.w900,
                                              fontSize: 9.5,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            )
                          else
                            Expanded(
                              child: ListView(
                                children: [
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: kQuickEmotes.map((e) {
                                      return GestureDetector(
                                        onTap: () {
                                          widget.controller.client
                                              .sendEmote(emoteId: e.emoji);
                                          setState(
                                              () => _showEmotePanel = false);
                                        },
                                        child: Container(
                                          width: 48,
                                          height: 36,
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            borderRadius:
                                                BorderRadius.circular(10),
                                          ),
                                          child: Text(
                                            e.emoji,
                                            style:
                                                const TextStyle(fontSize: 20),
                                          ),
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                  const Divider(
                                    color: Colors.white24,
                                    height: 14,
                                  ),
                                  ...kQuickChats.map((msg) {
                                    return Padding(
                                      padding: const EdgeInsets.only(bottom: 4),
                                      child: InkWell(
                                        onTap: () {
                                          widget.controller.client
                                              .sendEmote(text: msg);
                                          setState(
                                              () => _showEmotePanel = false);
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.white12,
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            msg,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  }),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),

                // 11. THULLA Impact Banner / Event Toast
                if (_bannerText != null)
                  IgnorePointer(
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_showThullaBanner)
                            Stack(
                              alignment: Alignment.center,
                              children: [
                                Image.asset(
                                  'assets/vfx/thulla_explosion.png',
                                  width: 220,
                                  height: 150,
                                  fit: BoxFit.contain,
                                ),
                                Image.asset(
                                  'assets/vfx/thulla_banner.png',
                                  width: 240,
                                  fit: BoxFit.contain,
                                ),
                              ],
                            ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: _showThullaBanner
                                  ? GameColors.redMid
                                  : GameColors.dialogHeader,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: GameColors.strokeBlack,
                                width: 2.5,
                              ),
                            ),
                            child: OutlinedGameText(_bannerText!, fontSize: 16),
                          ),
                        ],
                      ),
                    ),
                  ),

                // 12. Paused / Reconnecting Overlay
                if (view.phase == GamePhase.matchPaused ||
                    conn == ClientConnectionState.reconnecting)
                  Container(
                    color: Colors.black54,
                    alignment: Alignment.center,
                    child: Container(
                      padding: const EdgeInsets.all(20),
                      margin: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: GameColors.dialogHeader,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: GameColors.strokeBlack,
                          width: 3,
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const CircularProgressIndicator(
                            color: GameColors.turnGlow,
                          ),
                          const SizedBox(height: 12),
                          OutlinedGameText(
                            conn == ClientConnectionState.reconnecting
                                ? 'RECONNECTING TO HOST...'
                                : 'MATCH PAUSED',
                            fontSize: 20,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            conn == ClientConnectionState.reconnecting
                                ? 'Attempting to restore your session automatically...'
                                : (view.pauseReason ?? 'Waiting for host to resume...'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          if (widget.controller.client.isHost &&
                              view.phase == GamePhase.matchPaused) ...[
                            const SizedBox(height: 14),
                            GlossyGameButton(
                              label: 'Resume Now',
                              style: GlossyButtonStyle.green,
                              height: 42,
                              onPressed: () =>
                                  widget.controller.client.togglePause(),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TableMiniButton extends StatelessWidget {
  const _TableMiniButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: GameColors.strokeBlack, width: 2.2),
        ),
        child: Icon(icon, color: GameColors.strokeBlack, size: 22),
      ),
    );
  }
}

class _OpponentSeatWidget extends StatelessWidget {
  const _OpponentSeatWidget({
    required this.player,
    required this.isActiveTurn,
    required this.isLeader,
    required this.compact,
    this.emote,
    this.canAskCard = false,
    this.onAskCard,
  });

  final PublicPlayerView player;
  final bool isActiveTurn;
  final bool isLeader;
  final bool compact;
  final ActiveEmote? emote;
  final bool canAskCard;
  final VoidCallback? onAskCard;

  @override
  Widget build(BuildContext context) {
    final avatarSize = compact ? 48.0 : 60.0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (emote != null) _EmoteBubble(emote: emote!),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (canAskCard && onAskCard != null)
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Tooltip(
                  message: 'Ask ${player.name} for a card',
                  child: GestureDetector(
                    onTap: onAskCard,
                    child: Container(
                      width: compact ? 24 : 28,
                      height: compact ? 24 : 28,
                      decoration: BoxDecoration(
                        color: GameColors.skyMid,
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(
                          color: GameColors.strokeBlack,
                          width: 1.8,
                        ),
                        boxShadow: const [
                          BoxShadow(color: Colors.black38, blurRadius: 3),
                        ],
                      ),
                      child: Icon(
                        Icons.card_giftcard,
                        color: Colors.white,
                        size: compact ? 14 : 16,
                      ),
                    ),
                  ),
                ),
              ),
            PlayerAvatarFrame(
              avatarId: player.avatarId,
              size: avatarSize,
              isActiveTurn: isActiveTurn,
              cardCount: player.cardCount,
              isLeader: isLeader,
              isHost: player.isHost,
              finishPosition: player.finishPosition,
              isBhabhi: player.isBhabhi,
              connected: player.connected,
            ),
            if (player.cardCount > 0 && !compact) ...[
              const SizedBox(width: 4),
              SizedBox(
                width: 38,
                height: 44,
                child: Stack(
                  children: List.generate(
                    math.min(3, player.cardCount),
                    (k) => Positioned(
                      left: k * 6.0,
                      child: Transform.rotate(
                        angle: (k - 1) * 0.14,
                        child: const PlayingCardWidget(
                          faceDown: true,
                          width: 24,
                          height: 34,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 2),
        Container(
          constraints: const BoxConstraints(maxWidth: 96),
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: GameColors.darkPill,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.black, width: 1.5),
          ),
          child: Text(
            player.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900),
          ),
        ),
        if (player.isBot && isActiveTurn)
          Container(
            margin: const EdgeInsets.only(top: 2),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(
              color: GameColors.purpleMid,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: Colors.black, width: 1.2),
            ),
            child: const Text(
              'Thinking...',
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w900,
                color: GameColors.turnGlow,
              ),
            ),
          ),
      ],
    );
  }
}

class _EmoteBubble extends StatelessWidget {
  const _EmoteBubble({required this.emote});

  final ActiveEmote emote;

  @override
  Widget build(BuildContext context) {
    final gifPath = gifAssetPathForEmote(emote.emoteId);
    return TweenAnimationBuilder<double>(
      key: ValueKey('${emote.playerId}_${emote.emoteId}_${emote.text}'),
      tween: Tween(begin: 0.4, end: 1.0),
      duration: const Duration(milliseconds: 240),
      curve: Curves.elasticOut,
      builder: (_, scale, child) => Transform.scale(scale: scale, child: child),
      child: Container(
        margin: const EdgeInsets.only(bottom: 4),
        padding: gifPath != null
            ? const EdgeInsets.all(4)
            : const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(gifPath != null ? 16 : 12),
          border: Border.all(color: GameColors.strokeBlack, width: 2.2),
          boxShadow: const [
            BoxShadow(color: Colors.black38, blurRadius: 6, offset: Offset(0, 2)),
          ],
        ),
        child: gifPath != null
            ? Image.asset(
                gifPath,
                width: 54,
                height: 54,
                fit: BoxFit.contain,
              )
            : Text(
                emote.emoteId ?? emote.text ?? '',
                style: TextStyle(
                  color: Colors.black,
                  fontWeight: FontWeight.w900,
                  fontSize: emote.emoteId != null ? 20 : 12,
                ),
              ),
      ),
    );
  }
}

class _InteractiveCardHand extends StatefulWidget {
  const _InteractiveCardHand({
    required this.cards,
    required this.legalIds,
    required this.selectedCardId,
    required this.isMyTurn,
    required this.compact,
    required this.onTapCard,
    required this.onSwipePlayCard,
  });

  final List<PlayingCard> cards;
  final Set<String> legalIds;
  final String? selectedCardId;
  final bool isMyTurn;
  final bool compact;
  final void Function(PlayingCard card, bool isLegal) onTapCard;
  final void Function(PlayingCard card) onSwipePlayCard;

  @override
  State<_InteractiveCardHand> createState() => _InteractiveCardHandState();
}

class _InteractiveCardHandState extends State<_InteractiveCardHand> {
  String? _draggingCardId;
  double _dragDy = 0.0;

  @override
  Widget build(BuildContext context) {
    final cards = widget.cards;
    final cardW = widget.compact ? 64.0 : 78.0;
    final cardH = widget.compact ? 92.0 : 112.0;
    final overlapStep = cards.length > 14
        ? (widget.compact ? 26.0 : 32.0)
        : (widget.compact ? 34.0 : 42.0);
    final totalWidth = cardW + (cards.length - 1) * overlapStep;

    return Center(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: SizedBox(
          width: math.max(totalWidth, cardW),
          height: cardH + 22,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.bottomLeft,
            children: [
              for (var i = 0; i < cards.length; i++)
                Builder(
                  builder: (_) {
                    final card = cards[i];
                    final isLegal =
                        widget.isMyTurn && widget.legalIds.contains(card.id);
                    final isDragging = _draggingCardId == card.id;
                    return Positioned(
                      left: i * overlapStep,
                      bottom: 0,
                      child: GestureDetector(
                        onVerticalDragStart: isLegal
                            ? (_) => setState(() {
                                  _draggingCardId = card.id;
                                  _dragDy = 0.0;
                                })
                            : null,
                        onVerticalDragUpdate: isLegal
                            ? (details) => setState(() {
                                  _dragDy =
                                      (_dragDy + details.delta.dy).clamp(-90.0, 10.0);
                                })
                            : null,
                        onVerticalDragEnd: isLegal
                            ? (details) {
                                final flungUp =
                                    (details.primaryVelocity ?? 0) < -300;
                                final pulledUp = _dragDy < -36.0;
                                setState(() {
                                  _draggingCardId = null;
                                  _dragDy = 0.0;
                                });
                                if (flungUp || pulledUp) {
                                  widget.onSwipePlayCard(card);
                                }
                              }
                            : null,
                        onVerticalDragCancel: () => setState(() {
                          _draggingCardId = null;
                          _dragDy = 0.0;
                        }),
                        child: Transform.translate(
                          offset: Offset(0, isDragging ? _dragDy : 0.0),
                          child: PlayingCardWidget(
                            card: card,
                            width: cardW,
                            height: cardH,
                            isLegal: !widget.isMyTurn ||
                                widget.legalIds.contains(card.id),
                            isSelected: widget.selectedCardId == card.id ||
                                (isDragging && _dragDy < -24),
                            onTap: () => widget.onTapCard(card, isLegal),
                          ),
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}
