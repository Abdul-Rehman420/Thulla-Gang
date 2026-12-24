import 'package:flutter/material.dart';

import '../../app/app_controller.dart';
import '../../game_engine/game_engine.dart';
import '../themes/game_theme.dart';
import '../widgets/game_widgets.dart';
import 'lobby_screen.dart';

class CreateRoomScreen extends StatefulWidget {
  const CreateRoomScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<CreateRoomScreen> createState() => _CreateRoomScreenState();
}

class _CreateRoomScreenState extends State<CreateRoomScreen> {
  RuleConfig _config = const RuleConfig(maxPlayers: 4);
  bool _creating = false;
  String? _error;

  Future<void> _create() async {
    setState(() {
      _creating = true;
      _error = null;
    });
    widget.controller.audio.playButtonClick();
    try {
      await widget.controller.createAndHostRoom(config: _config);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => LobbyScreen(controller: widget.controller),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _creating = false;
        _error = 'Failed to start local server: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: CheckeredBlueBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    GlossyGameButton(
                      label: 'Back',
                      icon: Icons.arrow_back,
                      style: GlossyButtonStyle.gold,
                      height: 40,
                      minWidth: 96,
                      fontSize: 15,
                      onPressed: () {
                        widget.controller.audio.playButtonClose();
                        Navigator.of(context).pop();
                      },
                    ),
                    const SizedBox(width: 14),
                    const OutlinedGameText('CREATE LAN ROOM', fontSize: 22),
                    const Spacer(),
                    GlossyGameButton(
                      label: _creating ? 'Starting...' : 'Create Room',
                      icon: Icons.wifi_tethering,
                      style: GlossyButtonStyle.green,
                      height: 42,
                      minWidth: 140,
                      fontSize: 15,
                      enabled: !_creating,
                      onPressed: _create,
                    ),
                  ],
                ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: GameColors.redMid,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(_error!, style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 740),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0E3A7A),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: GameColors.strokeBlack,
                            width: 3,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const OutlinedGameText(
                              'Select Max Players (2–7)',
                              fontSize: 16,
                              color: GameColors.goldTop,
                              strokeWidth: 2,
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [2, 3, 4, 5, 6, 7].map((n) {
                                final sel = _config.maxPlayers == n;
                                return GestureDetector(
                                  onTap: () {
                                    widget.controller.audio.playCardSelect();
                                    setState(() {
                                      _config = _config.copyWith(
                                        maxPlayers: n,
                                        doubleDeck: n >= 6 ? _config.doubleDeck : false,
                                      );
                                    });
                                  },
                                  child: Container(
                                    width: 58,
                                    height: 44,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: sel
                                          ? GameColors.skyMid
                                          : const Color(0xFF1F2B44),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: sel
                                            ? GameColors.turnGlow
                                            : GameColors.strokeBlack,
                                        width: 2.5,
                                      ),
                                    ),
                                    child: OutlinedGameText(
                                      '${n}P',
                                      fontSize: 16,
                                      strokeWidth: 2,
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 16),
                            const OutlinedGameText(
                              'Table Theme',
                              fontSize: 16,
                              color: GameColors.goldTop,
                              strokeWidth: 2,
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 10,
                              runSpacing: 8,
                              children: kTableThemes.map((t) {
                                final sel = _config.tableTheme == t.id;
                                return GestureDetector(
                                  onTap: () {
                                    widget.controller.audio.playCardSelect();
                                    setState(() {
                                      _config = _config.copyWith(tableTheme: t.id);
                                    });
                                  },
                                  child: Container(
                                    width: 150,
                                    height: 76,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: sel
                                            ? GameColors.turnGlow
                                            : GameColors.strokeBlack,
                                        width: sel ? 3 : 2,
                                      ),
                                    ),
                                    clipBehavior: Clip.antiAlias,
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        Image.asset(
                                          'assets/tables/${t.id}.jpg',
                                          fit: BoxFit.cover,
                                        ),
                                        Container(
                                          color: Colors.black38,
                                          alignment: Alignment.bottomCenter,
                                          padding: const EdgeInsets.all(4),
                                          child: Text(
                                            t.label,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                            const Divider(color: Colors.white24, height: 24),
                            const OutlinedGameText(
                              'House Rules',
                              fontSize: 16,
                              color: GameColors.goldTop,
                              strokeWidth: 2,
                            ),
                            SwitchListTile(
                              dense: true,
                              title: const Text(
                                'First-Turn Pickup (Hardcore)',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                              subtitle: const Text(
                                'Off-suit card on Trick 1 triggers Thulla pickup',
                              ),
                              value: _config.firstTurnPickup,
                              activeThumbColor: GameColors.goldTop,
                              onChanged: (v) => setState(
                                () => _config = _config.copyWith(firstTurnPickup: v),
                              ),
                            ),
                            SwitchListTile(
                              dense: true,
                              title: const Text(
                                'Empty-Hand Power Pickup',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                              subtitle: const Text(
                                'Winning a clean trick with final card draws 1 from discard',
                              ),
                              value: _config.emptyHandPowerPickup,
                              activeThumbColor: GameColors.goldTop,
                              onChanged: (v) => setState(
                                () => _config =
                                    _config.copyWith(emptyHandPowerPickup: v),
                              ),
                            ),
                            if (_config.maxPlayers >= 6)
                              SwitchListTile(
                                dense: true,
                                title: const Text(
                                  'Double Deck (104 Cards)',
                                  style: TextStyle(fontWeight: FontWeight.w800),
                                ),
                                subtitle: const Text(
                                  'Available for 6–7 players; later duplicate outranks earlier',
                                ),
                                value: _config.doubleDeck,
                                activeThumbColor: GameColors.goldTop,
                                onChanged: (v) => setState(
                                  () => _config = _config.copyWith(doubleDeck: v),
                                ),
                              ),
                            ListTile(
                              dense: true,
                              title: const Text(
                                '1v1 Power-Win Draw Source',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                              trailing: DropdownButton<FinalTwoDrawSource>(
                                value: _config.finalTwoDrawSource,
                                dropdownColor: const Color(0xFF0E3A7A),
                                items: const [
                                  DropdownMenuItem(
                                    value: FinalTwoDrawSource.opponentHand,
                                    child: Text("Opponent's Hand (Default)"),
                                  ),
                                  DropdownMenuItem(
                                    value: FinalTwoDrawSource.discardPile,
                                    child: Text('Discard Pile'),
                                  ),
                                ],
                                onChanged: (v) {
                                  if (v != null) {
                                    setState(() => _config =
                                        _config.copyWith(finalTwoDrawSource: v));
                                  }
                                },
                              ),
                            ),
                            ListTile(
                              dense: true,
                              title: const Text(
                                'Turn Timer',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                              trailing: DropdownButton<int>(
                                value: _config.turnTimerSeconds,
                                dropdownColor: const Color(0xFF0E3A7A),
                                items: const [
                                  DropdownMenuItem(value: 0, child: Text('Unlimited')),
                                  DropdownMenuItem(value: 15, child: Text('15 seconds')),
                                  DropdownMenuItem(value: 30, child: Text('30 seconds')),
                                  DropdownMenuItem(value: 60, child: Text('60 seconds')),
                                ],
                                onChanged: (v) {
                                  if (v != null) {
                                    setState(() => _config =
                                        _config.copyWith(turnTimerSeconds: v));
                                  }
                                },
                              ),
                            ),
                            ListTile(
                              dense: true,
                              title: const Text(
                                'Disconnect Policy',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                              trailing: DropdownButton<DisconnectPolicy>(
                                value: _config.disconnectPolicy,
                                dropdownColor: const Color(0xFF0E3A7A),
                                items: const [
                                  DropdownMenuItem(
                                    value: DisconnectPolicy.pauseAndWait,
                                    child: Text('Pause & Wait (Default)'),
                                  ),
                                  DropdownMenuItem(
                                    value: DisconnectPolicy.autoPlay,
                                    child: Text('Legal Auto-Play'),
                                  ),
                                  DropdownMenuItem(
                                    value: DisconnectPolicy.abandonMatch,
                                    child: Text('Abandon Match'),
                                  ),
                                ],
                                onChanged: (v) {
                                  if (v != null) {
                                    setState(() => _config =
                                        _config.copyWith(disconnectPolicy: v));
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
