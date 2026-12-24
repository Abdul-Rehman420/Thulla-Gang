import 'package:flutter/material.dart';

import '../../app/app_controller.dart';
import '../../game_engine/game_engine.dart';
import '../themes/game_theme.dart';
import '../widgets/game_widgets.dart';
import 'gameplay_screen.dart';

class PlayWithBotsScreen extends StatefulWidget {
  const PlayWithBotsScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<PlayWithBotsScreen> createState() => _PlayWithBotsScreenState();
}

class _PlayWithBotsScreenState extends State<PlayWithBotsScreen> {
  RuleConfig _config = const RuleConfig(maxPlayers: 4);
  BotDifficulty _difficulty = BotDifficulty.medium;

  void _startBotMatch() {
    widget.controller.audio.playButtonClick();
    widget.controller.startOfflineBotMatch(
      config: _config,
      difficulty: _difficulty,
    );
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => GameplayScreen(controller: widget.controller),
      ),
    );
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
                    const OutlinedGameText('PLAY WITH BOTS', fontSize: 22),
                    const Spacer(),
                    GlossyGameButton(
                      label: 'Start Match',
                      icon: Icons.smart_toy,
                      style: GlossyButtonStyle.green,
                      height: 42,
                      minWidth: 140,
                      fontSize: 15,
                      onPressed: _startBotMatch,
                    ),
                  ],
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
                              'Total Players (You + Bots, 2–7)',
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
                                        doubleDeck:
                                            n >= 6 ? _config.doubleDeck : false,
                                      );
                                    });
                                  },
                                  child: Container(
                                    width: 68,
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
                              'Bot Difficulty',
                              fontSize: 16,
                              color: GameColors.goldTop,
                              strokeWidth: 2,
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 10,
                              runSpacing: 8,
                              children: BotDifficulty.values.map((d) {
                                final sel = _difficulty == d;
                                return GestureDetector(
                                  onTap: () {
                                    widget.controller.audio.playCardSelect();
                                    setState(() => _difficulty = d);
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 18,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: sel
                                          ? GameColors.purpleMid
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
                                      d.displayName,
                                      fontSize: 15,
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
                                    width: 146,
                                    height: 72,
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
                            const Divider(color: Colors.white24, height: 22),
                            SwitchListTile(
                              dense: true,
                              title: const Text(
                                'First-Turn Pickup (Hardcore)',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                              value: _config.firstTurnPickup,
                              activeThumbColor: GameColors.goldTop,
                              onChanged: (v) => setState(
                                () => _config = _config.copyWith(firstTurnPickup: v),
                              ),
                            ),
                            if (_config.maxPlayers >= 6)
                              SwitchListTile(
                                dense: true,
                                title: const Text(
                                  'Double Deck (104 Cards)',
                                  style: TextStyle(fontWeight: FontWeight.w800),
                                ),
                                value: _config.doubleDeck,
                                activeThumbColor: GameColors.goldTop,
                                onChanged: (v) => setState(
                                  () => _config = _config.copyWith(doubleDeck: v),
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
