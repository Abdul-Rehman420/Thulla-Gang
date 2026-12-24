import 'package:flutter/material.dart';

import '../../app/app_controller.dart';
import '../themes/game_theme.dart';
import '../widgets/game_widgets.dart';

class MatchHistoryScreen extends StatefulWidget {
  const MatchHistoryScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<MatchHistoryScreen> createState() => _MatchHistoryScreenState();
}

class _MatchHistoryScreenState extends State<MatchHistoryScreen> {
  bool _showLeaderboard = false;

  @override
  Widget build(BuildContext context) {
    final history = widget.controller.storage.history;
    final board = widget.controller.storage.leaderboard;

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
                    const OutlinedGameText('HISTORY & STATS', fontSize: 21),
                    const Spacer(),
                    GlossyGameButton(
                      label: _showLeaderboard ? 'Matches' : 'Leaderboard',
                      icon: _showLeaderboard ? Icons.history : Icons.leaderboard,
                      style: GlossyButtonStyle.sky,
                      height: 40,
                      minWidth: 120,
                      fontSize: 14,
                      onPressed: () {
                        widget.controller.audio.playButtonClick();
                        setState(() => _showLeaderboard = !_showLeaderboard);
                      },
                    ),
                  ],
                ),
              ),
              if (_showLeaderboard)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                  child: Text(
                    'Note: Local statistics are tracked by nickname on this device only and are not globally verified identities.',
                    style: TextStyle(fontSize: 11, color: Colors.white70),
                  ),
                ),
              Expanded(
                child: _showLeaderboard
                    ? (board.isEmpty
                        ? const Center(
                            child: OutlinedGameText(
                              'Play a match to see friend-group stats!',
                              fontSize: 18,
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.all(14),
                            itemCount: board.length,
                            itemBuilder: (_, i) {
                              final st = board[i];
                              return Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF0E3A7A),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: GameColors.strokeBlack,
                                    width: 2.2,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    CircleAvatar(
                                      backgroundColor: GameColors.goldMid,
                                      child: Text(
                                        '#${i + 1}',
                                        style: const TextStyle(
                                          color: Colors.black,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            st.nickname,
                                            style: const TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w900,
                                            ),
                                          ),
                                          Text(
                                            'Played: ${st.matchesPlayed} • Won: ${st.matchesWon} (${st.winRate.toStringAsFixed(0)}%) • Bhabhi: ${st.bhabhiCount}',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: Colors.white70,
                                            ),
                                          ),
                                          Text(
                                            'Streak: ${st.currentStreak} (Best ${st.longestStreak}) • Thullas Given: ${st.thullasGiven} / Recv: ${st.thullasReceived}',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: Color(0xFFFFF59D),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ))
                    : (history.isEmpty
                        ? const Center(
                            child: OutlinedGameText(
                              'No completed matches yet.',
                              fontSize: 18,
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.all(14),
                            itemCount: history.length,
                            itemBuilder: (_, i) {
                              final m = history[i];
                              final dt = DateTime.fromMillisecondsSinceEpoch(
                                m.completedAtEpochMs,
                              );
                              return Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF0E3A7A),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: GameColors.strokeBlack,
                                    width: 2.2,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        OutlinedGameText(
                                          'Room ${m.roomCode}',
                                          fontSize: 15,
                                          color: GameColors.goldTop,
                                          strokeWidth: 2,
                                        ),
                                        const Spacer(),
                                        Text(
                                          '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')} '
                                          '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: Colors.white70,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Winner: ${m.winnerName}  |  Bhabhi: ${m.bhabhiName}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 14,
                                      ),
                                    ),
                                    Text(
                                      'Players (${m.playerNames.length}): ${m.playerNames.join(', ')} • ${m.totalTricks} tricks • ${m.totalThullas} Thullas • ${m.durationSeconds}s',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Colors.white70,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          )),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
