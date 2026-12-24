import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../app/app_controller.dart';
import '../../game_engine/game_engine.dart';
import '../themes/game_theme.dart';
import '../widgets/game_widgets.dart';
import 'gameplay_screen.dart';
import 'main_menu_screen.dart';

class LobbyScreen extends StatefulWidget {
  const LobbyScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends State<LobbyScreen> {
  bool _navigatedToGame = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onUpdate);
    _checkMatchStarted();
  }

  void _onUpdate() {
    if (!mounted) return;
    if (widget.controller.client.closedReason != null) {
      final reason = widget.controller.client.closedReason!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(reason)),
      );
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => MainMenuScreen(controller: widget.controller),
        ),
        (_) => false,
      );
      return;
    }
    _checkMatchStarted();
    setState(() {});
  }

  void _checkMatchStarted() {
    if (_navigatedToGame) return;
    final mv = widget.controller.client.matchView;
    if (mv != null && mv.phase != GamePhase.matchCompleted) {
      _navigatedToGame = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => GameplayScreen(controller: widget.controller),
          ),
        );
      });
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onUpdate);
    super.dispose();
  }

  Future<void> _confirmExit() async {
    widget.controller.audio.playButtonClick();
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => CartoonDialogFrame(
        title: 'Exit Room',
        onClose: () => Navigator.of(ctx).pop(false),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.controller.isHosting
                  ? 'Leaving now will close the LAN server for all connected friends. Do you really want to quit the room?'
                  : 'Leaving now will take you back to the main menu. Do you really want to quit the room?',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                GlossyGameButton(
                  label: 'Leave',
                  style: GlossyButtonStyle.sky,
                  height: 44,
                  minWidth: 118,
                  onPressed: () => Navigator.of(ctx).pop(true),
                ),
                GlossyGameButton(
                  label: 'Stay',
                  style: GlossyButtonStyle.gold,
                  height: 44,
                  minWidth: 118,
                  onPressed: () => Navigator.of(ctx).pop(false),
                ),
              ],
            ),
          ],
        ),
      ),
    );

    if (leave == true && mounted) {
      await widget.controller.leaveRoom();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => MainMenuScreen(controller: widget.controller),
        ),
        (_) => false,
      );
    }
  }

  void _showRulesAndThemeDialog(RuleConfig current, int currentPlayerCount) {
    widget.controller.audio.playButtonClick();
    var draft = current;
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => CartoonDialogFrame(
          title: 'Room Rules & Theme',
          onClose: () => Navigator.of(ctx).pop(),
          child: SizedBox(
            width: 360,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Table Theme',
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: kTableThemes.map((t) {
                      final sel = draft.tableTheme == t.id;
                      return ChoiceChip(
                        label: Text(
                          t.label,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                          ),
                        ),
                        selected: sel,
                        selectedColor: GameColors.goldMid,
                        onSelected: (_) => setDialogState(
                          () => draft = draft.copyWith(tableTheme: t.id),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Max Players',
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    children: [2, 3, 4, 5, 6, 7].map((n) {
                      final disabled = n < currentPlayerCount;
                      return ChoiceChip(
                        label: Text('${n}P'),
                        selected: draft.maxPlayers == n,
                        selectedColor: GameColors.skyMid,
                        onSelected: disabled
                            ? null
                            : (_) => setDialogState(
                                  () => draft = draft.copyWith(
                                    maxPlayers: n,
                                    doubleDeck: n >= 6 ? draft.doubleDeck : false,
                                  ),
                                ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Turn Timer',
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    children: [0, 15, 30, 60].map((sec) {
                      return ChoiceChip(
                        label: Text(sec == 0 ? 'Unlimited' : '${sec}s'),
                        selected: draft.turnTimerSeconds == sec,
                        selectedColor: GameColors.greenMid,
                        onSelected: (_) => setDialogState(
                          () => draft = draft.copyWith(turnTimerSeconds: sec),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 6),
                  SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'First-Turn Thulla Pickup',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                    ),
                    value: draft.firstTurnPickup,
                    activeThumbColor: GameColors.goldTop,
                    onChanged: (v) => setDialogState(
                      () => draft = draft.copyWith(firstTurnPickup: v),
                    ),
                  ),
                  SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Empty-Hand Power Pickup',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                    ),
                    value: draft.emptyHandPowerPickup,
                    activeThumbColor: GameColors.goldTop,
                    onChanged: (v) => setDialogState(
                      () => draft = draft.copyWith(emptyHandPowerPickup: v),
                    ),
                  ),
                  if (draft.maxPlayers >= 6)
                    SwitchListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Double Deck (104 Cards)',
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                      ),
                      value: draft.doubleDeck,
                      activeThumbColor: GameColors.goldTop,
                      onChanged: (v) => setDialogState(
                        () => draft = draft.copyWith(doubleDeck: v),
                      ),
                    ),
                  const SizedBox(height: 12),
                  Center(
                    child: GlossyGameButton(
                      label: 'Apply Settings',
                      icon: Icons.check,
                      style: GlossyButtonStyle.green,
                      height: 42,
                      minWidth: 190,
                      onPressed: () {
                        widget.controller.audio.playButtonClick();
                        widget.controller.client.updateConfig(draft);
                        Navigator.of(ctx).pop();
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showQrModal(String joinUrl, String roomCode, List<String> allIps, int? port) {
    widget.controller.audio.playButtonClick();
    showDialog<void>(
      context: context,
      builder: (ctx) => CartoonDialogFrame(
        title: 'Invite Friends ($roomCode)',
        onClose: () => Navigator.of(ctx).pop(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.controller.isOnlineMode
                  ? 'ONLINE ROOM (Any Wi-Fi / 4G / 5G) — Share this permanent link or QR on WhatsApp so friends on Android or iPhone can join!'
                  : 'Friends WITHOUT the app can scan this QR with their phone camera to play in their browser — 100% offline!',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: GameColors.strokeBlack, width: 2.5),
              ),
              child: QrImageView(
                data: joinUrl,
                version: QrVersions.auto,
                size: 190,
                backgroundColor: Colors.white,
              ),
            ),
            const SizedBox(height: 10),
            SelectableText(
              joinUrl,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 14,
                color: Color(0xFFFFF59D),
              ),
            ),
            if (allIps.length > 1 && port != null) ...[
              const SizedBox(height: 6),
              Text(
                'Alternate local IPs: ${allIps.skip(1).map((ip) => 'http://$ip:$port/join?room=$roomCode').join(', ')}',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 11, color: Colors.white70),
              ),
            ],
            const SizedBox(height: 12),
            GlossyGameButton(
              label: 'Copy Invite Link',
              icon: Icons.copy,
              style: GlossyButtonStyle.green,
              height: 42,
              onPressed: () {
                Clipboard.setData(ClipboardData(text: joinUrl));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Invite URL copied!')),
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
    final room = widget.controller.client.roomState;
    final myId = widget.controller.client.playerId;
    final isHost = widget.controller.client.isHost;

    if (room == null) {
      return Scaffold(
        body: CheckeredBlueBackground(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(color: GameColors.goldTop),
                const SizedBox(height: 12),
                const OutlinedGameText('Connecting to Room...', fontSize: 18),
                const SizedBox(height: 16),
                GlossyGameButton(
                  label: 'Cancel',
                  style: GlossyButtonStyle.red,
                  height: 42,
                  onPressed: () async {
                    await widget.controller.leaveRoom();
                    if (mounted) {
                      Navigator.of(context).pushAndRemoveUntil(
                        MaterialPageRoute(
                          builder: (_) =>
                              MainMenuScreen(controller: widget.controller),
                        ),
                        (_) => false,
                      );
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      );
    }

    final me = room.players.where((p) => p.id == myId).firstOrNull;
    final canStart = isHost && room.players.length >= 2;
    final joinUrl = widget.controller.hostServer.joinUrl ?? room.joinUrl;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmExit();
      },
      child: Scaffold(
        body: CheckeredBlueBackground(
          child: SafeArea(
            child: Column(
              children: [
                // Top bar matching screenshot 3
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  child: Row(
                    children: [
                      GlossyGameButton(
                        label: 'Exit',
                        icon: Icons.arrow_back,
                        style: GlossyButtonStyle.gold,
                        height: 40,
                        minWidth: 90,
                        fontSize: 15,
                        onPressed: _confirmExit,
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          OutlinedGameText(
                            'LOBBY (${room.players.length}/${room.config.maxPlayers})',
                            fontSize: 19,
                          ),
                          Text(
                            '${room.config.effectiveDoubleDeck(room.config.maxPlayers) ? "Double Deck" : "52 Cards"} • '
                            'Timer: ${room.config.turnTimerSeconds == 0 ? "Off" : "${room.config.turnTimerSeconds}s"}'
                            '${room.isLocked ? " • LOCKED" : ""}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: Colors.white70,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const Spacer(),
                      // Room Code + QR Share box
                      GestureDetector(
                        onTap: () => _showQrModal(
                          joinUrl,
                          room.roomCode,
                          widget.controller.hostServer.availableIps,
                          widget.controller.hostServer.port,
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0E3A7A),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: GameColors.strokeBlack,
                              width: 2.5,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  OutlinedGameText(
                                    room.roomCode,
                                    fontSize: 18,
                                    color: GameColors.goldTop,
                                    strokeWidth: 2.2,
                                  ),
                                  const Text(
                                    'Tap for QR & URL',
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: Colors.white70,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(width: 8),
                              const Icon(
                                Icons.qr_code_2,
                                color: Colors.white,
                                size: 30,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Session Bhabhi Tally (shown after 1+ completed matches in this room)
                if (room.sessionScores.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xCC0E3A7A),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: GameColors.goldMid,
                          width: 1.8,
                        ),
                      ),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            OutlinedGameText(
                              'SESSION TALLY (${room.matchNumber}R):',
                              fontSize: 11,
                              color: GameColors.goldTop,
                              strokeWidth: 1.8,
                            ),
                            const SizedBox(width: 8),
                            ...room.sessionScores.map((s) => Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.black26,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      '${s.name}: 🏆${s.wins} • 😅${s.bhabhis}',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                )),
                          ],
                        ),
                      ),
                    ),
                  ),

                // Main Player Seats Grid
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: Wrap(
                        spacing: 16,
                        runSpacing: 16,
                        alignment: WrapAlignment.center,
                        children: List.generate(room.config.maxPlayers, (idx) {
                          if (idx < room.players.length) {
                            final p = room.players[idx];
                            return _SeatedPlayerCard(
                              player: p,
                              isMe: p.id == myId,
                              canManage: isHost && !p.isHost,
                              canMoveLeft: isHost && idx > 0,
                              canMoveRight:
                                  isHost && idx < room.players.length - 1,
                              onKick: () =>
                                  widget.controller.client.kickPlayer(p.id),
                              onMoveLeft: () => widget.controller.client
                                  .reorderSeat(p.id, idx - 1),
                              onMoveRight: () => widget.controller.client
                                  .reorderSeat(p.id, idx + 1),
                            );
                          }
                          return const _EmptySeatCard();
                        }),
                      ),
                    ),
                  ),
                ),

                // Bottom Action Bar
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      if (isHost) ...[
                        if (room.players.length < room.config.maxPlayers)
                          GlossyGameButton(
                            label: 'Add Bot',
                            icon: Icons.smart_toy,
                            style: GlossyButtonStyle.gold,
                            height: 44,
                            minWidth: 112,
                            fontSize: 14,
                            onPressed: () {
                              widget.controller.audio.playButtonClick();
                              showDialog<void>(
                                context: context,
                                builder: (ctx) => CartoonDialogFrame(
                                  title: 'Add AI Bot',
                                  onClose: () => Navigator.of(ctx).pop(),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Text(
                                        'Choose bot difficulty:',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 15,
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      ...BotDifficulty.values.map(
                                        (d) => Padding(
                                          padding:
                                              const EdgeInsets.only(bottom: 8),
                                          child: GlossyGameButton(
                                            label: '${d.displayName} Bot',
                                            icon: Icons.smart_toy,
                                            style: d == BotDifficulty.hard
                                                ? GlossyButtonStyle.red
                                                : (d == BotDifficulty.medium
                                                    ? GlossyButtonStyle.purple
                                                    : GlossyButtonStyle.green),
                                            minWidth: 200,
                                            height: 42,
                                            onPressed: () {
                                              Navigator.of(ctx).pop();
                                              widget.controller.client
                                                  .addBot(d);
                                            },
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        GlossyGameButton(
                          label: 'Rules & Theme',
                          icon: Icons.tune,
                          style: GlossyButtonStyle.purple,
                          height: 44,
                          minWidth: 138,
                          fontSize: 14,
                          onPressed: () => _showRulesAndThemeDialog(
                            room.config,
                            room.players.length,
                          ),
                        ),
                        GlossyGameButton(
                          label: room.isLocked ? 'Unlock' : 'Lock Room',
                          icon: room.isLocked ? Icons.lock_open : Icons.lock,
                          style: GlossyButtonStyle.sky,
                          height: 44,
                          minWidth: 125,
                          fontSize: 14,
                          onPressed: () {
                            widget.controller.audio.playButtonClick();
                            widget.controller.client.toggleLock(!room.isLocked);
                          },
                        ),
                        GlossyGameButton(
                          label: 'Show QR',
                          icon: Icons.qr_code,
                          style: GlossyButtonStyle.purple,
                          height: 44,
                          minWidth: 120,
                          fontSize: 14,
                          onPressed: () => _showQrModal(
                            joinUrl,
                            room.roomCode,
                            widget.controller.hostServer.availableIps,
                            widget.controller.hostServer.port,
                          ),
                        ),
                        GlossyGameButton(
                          label: room.players.length < 2
                              ? 'Need 2+ Players'
                              : 'Start Game',
                          icon: Icons.play_arrow,
                          style: canStart
                              ? GlossyButtonStyle.green
                              : GlossyButtonStyle.gray,
                          height: 48,
                          minWidth: 175,
                          fontSize: 18,
                          enabled: canStart,
                          onPressed: canStart
                              ? () {
                                  widget.controller.audio.playButtonClick();
                                  widget.controller.client.startMatch();
                                }
                              : null,
                        ),
                      ] else if (me != null) ...[
                        GlossyGameButton(
                          label: me.isReady ? 'Ready ✓' : 'Mark Ready',
                          icon: me.isReady
                              ? Icons.check_circle
                              : Icons.radio_button_unchecked,
                          style: me.isReady
                              ? GlossyButtonStyle.green
                              : GlossyButtonStyle.gold,
                          height: 48,
                          minWidth: 180,
                          fontSize: 17,
                          onPressed: () {
                            widget.controller.audio.playButtonClick();
                            widget.controller.client.setReady(!me.isReady);
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SeatedPlayerCard extends StatelessWidget {
  const _SeatedPlayerCard({
    required this.player,
    required this.isMe,
    required this.canManage,
    required this.canMoveLeft,
    required this.canMoveRight,
    required this.onKick,
    required this.onMoveLeft,
    required this.onMoveRight,
  });

  final dynamic player;
  final bool isMe;
  final bool canManage;
  final bool canMoveLeft;
  final bool canMoveRight;
  final VoidCallback onKick;
  final VoidCallback onMoveLeft;
  final VoidCallback onMoveRight;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 132,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: const Color(0xFF0E3A7A),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isMe ? GameColors.turnGlow : GameColors.strokeBlack,
          width: 2.5,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              PlayerAvatarFrame(
                avatarId: player.avatarId as String,
                size: 62,
                isHost: player.isHost as bool,
                connected: player.connected as bool,
              ),
              if (player.isReady as bool)
                Positioned(
                  bottom: -4,
                  right: -4,
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: GameColors.greenMid,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.black, width: 1.5),
                    ),
                    child: const Icon(Icons.check, size: 14, color: Colors.white),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            player.name as String,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
          ),
          Text(
            '${(player.isHost as bool) ? "HOST" : "SEAT ${(player.seatIndex as int) + 1}"} • ${(player.clientType as String).toUpperCase()}',
            style: const TextStyle(fontSize: 10, color: Colors.white70),
          ),
          if (canManage || canMoveLeft || canMoveRight) ...[
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (canMoveLeft)
                  InkWell(
                    onTap: onMoveLeft,
                    child: const Icon(Icons.arrow_left, size: 22, color: Colors.white70),
                  ),
                if (canManage)
                  InkWell(
                    onTap: onKick,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6),
                      child: Icon(Icons.person_remove, size: 18, color: Colors.redAccent),
                    ),
                  ),
                if (canMoveRight)
                  InkWell(
                    onTap: onMoveRight,
                    child: const Icon(Icons.arrow_right, size: 22, color: Colors.white70),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _EmptySeatCard extends StatelessWidget {
  const _EmptySeatCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 132,
      height: 118,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.black26,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white30, width: 2),
      ),
      child: const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.person_outline, size: 42, color: Colors.white38),
          SizedBox(height: 4),
          Text(
            'Waiting...',
            style: TextStyle(color: Colors.white54, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
