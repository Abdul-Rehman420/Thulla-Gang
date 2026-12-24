import 'package:flutter/material.dart';

import '../themes/game_theme.dart';
import '../widgets/game_widgets.dart';

class HowToPlayScreen extends StatelessWidget {
  const HowToPlayScreen({super.key});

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
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: 14),
                    const OutlinedGameText('HOW TO PLAY THULLA', fontSize: 22),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: const [
                    _RuleCard(
                      title: '1. Objective',
                      body:
                          'Empty your entire hand as fast as possible to become SAFE. The last player left holding cards is declared the BHABHI!',
                    ),
                    _RuleCard(
                      title: '2. Opening Trick (Ace of Spades)',
                      body:
                          'All 52 cards are dealt clockwise. The player holding the Ace of Spades MUST lead it. Everyone plays one card (following Spades if possible). Under default rules, off-suit cards on Trick 1 do NOT cause a Thulla. All cards are discarded and the Ace of Spades holder leads Trick 2.',
                    ),
                    _RuleCard(
                      title: '3. Following Suit & THULLA!',
                      body:
                          'From Trick 2 onward, you MUST follow the led suit if you have it. If all players follow suit, the trick is discarded and the highest card leads next. If a player has NO card of the led suit, they play any card (THULLA!): the trick stops immediately, and the player with the highest led-suit card picks up ALL cards in the trick and leads next!',
                    ),
                    _RuleCard(
                      title: '4. Final Two (1v1 Showdown)',
                      body:
                          'When only 2 players remain, you CANNOT win by playing your last card and winning a clean trick ("Winning on Power" draws 1 random card from your opponent). To win 1v1: either DUCK under your opponent\'s card with your final card, or FORCE a Thulla when you lead your final card!',
                    ),
                    _RuleCard(
                      title: '5. Offline LAN & Hotspot Multiplayer (No Internet!)',
                      body:
                          '• Turn on your phone\'s Mobile Hotspot (or connect everyone to the same Wi-Fi).\n'
                          '• Host taps "Create Room" — your phone acts as the local game server.\n'
                          '• Friends with the app tap "Join Room" or scan the QR code.\n'
                          '• Friends WITHOUT the app simply scan the QR code with their camera — the game loads directly in their browser offline!\n'
                          '• Troubleshooting: Disable VPNs, ensure AP/client isolation is off on Wi-Fi routers, or use Android Mobile Hotspot.',
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RuleCard extends StatelessWidget {
  const _RuleCard({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF0E3A7A),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: GameColors.strokeBlack, width: 2.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          OutlinedGameText(
            title,
            fontSize: 17,
            color: GameColors.goldTop,
            textAlign: TextAlign.left,
            strokeWidth: 2.2,
          ),
          const SizedBox(height: 6),
          Text(
            body,
            style: const TextStyle(
              fontSize: 14,
              color: Colors.white,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}
