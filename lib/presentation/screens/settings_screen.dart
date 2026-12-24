import 'package:flutter/material.dart';

import '../../app/app_controller.dart';
import '../../game_engine/game_engine.dart';
import '../themes/game_theme.dart';
import '../widgets/game_widgets.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  @override
  Widget build(BuildContext context) {
    final s = widget.controller.storage.settings;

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
                    const OutlinedGameText('SETTINGS', fontSize: 22),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 620),
                      child: Container(
                        padding: const EdgeInsets.all(18),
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
                            SwitchListTile(
                              title: const Text(
                                'Mute All Audio',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                              value: s.muted,
                              activeThumbColor: GameColors.goldTop,
                              onChanged: (v) async {
                                await widget.controller.storage
                                    .saveSettings(s.copyWith(muted: v));
                                setState(() {});
                              },
                            ),
                            _SliderRow(
                              label: 'Master Volume',
                              value: s.masterVolume,
                              onChanged: (v) async {
                                await widget.controller.storage
                                    .saveSettings(s.copyWith(masterVolume: v));
                                setState(() {});
                              },
                            ),
                            _SliderRow(
                              label: 'Music Volume',
                              value: s.musicVolume,
                              onChanged: (v) async {
                                await widget.controller.storage
                                    .saveSettings(s.copyWith(musicVolume: v));
                                setState(() {});
                              },
                            ),
                            _SliderRow(
                              label: 'Sound Effects Volume',
                              value: s.sfxVolume,
                              onChanged: (v) async {
                                await widget.controller.storage
                                    .saveSettings(s.copyWith(sfxVolume: v));
                                setState(() {});
                              },
                            ),
                            const Divider(color: Colors.white24),
                            SwitchListTile(
                              title: const Text(
                                'Voice Callout Pack',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                              subtitle: const Text(
                                'Play "Bach Gaya!", "Bhabhi!", "Final Showdown!" & extra Thulla voices',
                                style: TextStyle(fontSize: 12, color: Colors.white70),
                              ),
                              value: s.voiceCalloutsEnabled,
                              activeThumbColor: GameColors.goldTop,
                              onChanged: (v) async {
                                await widget.controller.storage.saveSettings(
                                  s.copyWith(voiceCalloutsEnabled: v),
                                );
                                if (v) {
                                  widget.controller.audio.playBachGayaCallout();
                                }
                                setState(() {});
                              },
                            ),
                            SwitchListTile(
                              title: const Text(
                                'Vibration / Haptics',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                              value: s.vibrationEnabled,
                              activeThumbColor: GameColors.goldTop,
                              onChanged: (v) async {
                                await widget.controller.storage
                                    .saveSettings(s.copyWith(vibrationEnabled: v));
                                setState(() {});
                              },
                            ),
                            SwitchListTile(
                              title: const Text(
                                'Reduced Motion',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                              subtitle: const Text(
                                'Minimizes heavy animations for older devices',
                              ),
                              value: s.reducedMotion,
                              activeThumbColor: GameColors.goldTop,
                              onChanged: (v) async {
                                await widget.controller.storage
                                    .saveSettings(s.copyWith(reducedMotion: v));
                                setState(() {});
                              },
                            ),
                            const Divider(color: Colors.white24),
                            ListTile(
                              title: const Text(
                                'Default Hand Sorting',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                              trailing: SegmentedButton<HandSortMode>(
                                segments: const [
                                  ButtonSegment(
                                    value: HandSortMode.bySuit,
                                    label: Text('By Suit'),
                                  ),
                                  ButtonSegment(
                                    value: HandSortMode.byRank,
                                    label: Text('By Rank'),
                                  ),
                                ],
                                selected: {s.defaultSortMode},
                                onSelectionChanged: (sel) async {
                                  await widget.controller.storage.saveSettings(
                                    s.copyWith(defaultSortMode: sel.first),
                                  );
                                  setState(() {});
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

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 150,
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          Expanded(
            child: Slider(
              value: value,
              activeColor: GameColors.goldTop,
              onChanged: onChanged,
            ),
          ),
          SizedBox(
            width: 42,
            child: Text(
              '${(value * 100).round()}%',
              textAlign: TextAlign.right,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}
