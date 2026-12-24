import 'package:flutter/material.dart';

class GameColors {
  static const bgBlueDark = Color(0xFF135BB5);
  static const bgBlueLight = Color(0xFF1A6ED8);
  static const dialogHeader = Color(0xFF0D74E7);
  static const dialogBody = Color(0xFF09A6F3);

  static const goldTop = Color(0xFFFFD54F);
  static const goldMid = Color(0xFFFFB300);
  static const goldBot = Color(0xFFE65100);

  static const greenTop = Color(0xFF66BB6A);
  static const greenMid = Color(0xFF43A047);
  static const greenBot = Color(0xFF1B5E20);

  static const skyTop = Color(0xFF4FC3F7);
  static const skyMid = Color(0xFF039BE5);
  static const skyBot = Color(0xFF01579B);

  static const redTop = Color(0xFFEF5350);
  static const redMid = Color(0xFFE53935);
  static const redBot = Color(0xFF8E0000);

  static const purpleTop = Color(0xFFBA68C8);
  static const purpleMid = Color(0xFF8E24AA);
  static const purpleBot = Color(0xFF4A148C);

  static const darkPill = Color(0xFF1A2233);
  static const turnGlow = Color(0xFFFFEE58);
  static const strokeBlack = Color(0xFF11141C);
}

class GameTheme {
  static ThemeData buildTheme() {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: GameColors.bgBlueDark,
      colorScheme: const ColorScheme.dark(
        primary: GameColors.goldMid,
        secondary: GameColors.skyMid,
        surface: Color(0xFF12233F),
        error: GameColors.redMid,
      ),
      fontFamily: 'Roboto',
      textTheme: const TextTheme(
        headlineMedium: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 0.5),
        titleLarge: TextStyle(fontWeight: FontWeight.w800),
        titleMedium: TextStyle(fontWeight: FontWeight.w700),
        bodyMedium: TextStyle(fontWeight: FontWeight.w600),
      ),
    );
  }
}

const List<String> kAvailableAvatars = [
  'avatar_01',
  'avatar_02',
  'avatar_03',
  'avatar_04',
  'avatar_05',
  'avatar_06',
  'avatar_07',
  'avatar_08',
  'avatar_09',
  'avatar_10',
  'avatar_11',
  'avatar_12',
];

const List<({String id, String label})> kTableThemes = [
  (id: 'table_backyard', label: 'Backyard Wood'),
  (id: 'table_alt_1', label: 'Classic Felt'),
  (id: 'table_alt_2', label: 'Royal Lounge'),
  (id: 'table_alt_3', label: 'Garden Party'),
];

const List<String> kQuickChats = [
  'Good Luck!',
  'Well Played!',
  'Faster!',
  'Take My Cards!',
  'Gotcha!',
  'LOL!',
  'Scared?',
  'Too Easy!',
  'Don\'t Give Up!',
  'Great Game!',
];

const List<({String id, String emoji, String label})> kQuickEmotes = [
  (id: 'watch', emoji: '⌚', label: 'Hurry'),
  (id: 'strong', emoji: '💪', label: 'Strong'),
  (id: 'wave', emoji: '👋', label: 'Hello'),
  (id: 'laugh', emoji: '😂', label: 'LOL'),
  (id: 'fire', emoji: '🔥', label: 'On Fire'),
  (id: 'cry', emoji: '😭', label: 'Oh No'),
  (id: 'cool', emoji: '😎', label: 'Swag'),
  (id: 'pray', emoji: '🙏', label: 'Please'),
];

/// Bundled offline animated reaction GIFs (custom picks first, then emoji loops).
const List<({String id, String assetPath, String label, String category})>
    kReactionGifs = [
  // Featured Custom GIFs (shown on top!)
  (
    id: 'gif:custom_wizard',
    assetPath: 'assets/gifs/custom_wizard.gif',
    label: 'Zen',
    category: 'Top',
  ),
  (
    id: 'gif:custom_thumbs_up',
    assetPath: 'assets/gifs/custom_thumbs_up.gif',
    label: 'Nice!',
    category: 'Top',
  ),
  (
    id: 'gif:custom_tiger_clap',
    assetPath: 'assets/gifs/custom_tiger_clap.gif',
    label: 'Bravo!',
    category: 'Top',
  ),
  (
    id: 'gif:custom_shaking_punk',
    assetPath: 'assets/gifs/custom_shaking_punk.gif',
    label: 'Shook!',
    category: 'Top',
  ),
  (
    id: 'gif:custom_egg_throw',
    assetPath: 'assets/gifs/custom_egg_throw.gif',
    label: 'Egg!',
    category: 'Top',
  ),
  (
    id: 'gif:custom_gifer_il6',
    assetPath: 'assets/gifs/custom_gifer_il6.gif',
    label: 'Haha!',
    category: 'Top',
  ),
  (
    id: 'gif:custom_gifer_7mor',
    assetPath: 'assets/gifs/custom_gifer_7mor.gif',
    label: 'Vibe',
    category: 'Top',
  ),
  (
    id: 'gif:custom_gifer_snk',
    assetPath: 'assets/gifs/custom_gifer_snk.gif',
    label: 'Savage',
    category: 'Top',
  ),
  (
    id: 'gif:custom_gifer_7nuj',
    assetPath: 'assets/gifs/custom_gifer_7nuj.gif',
    label: 'Mood',
    category: 'Top',
  ),
  // Laughing (3)
  (
    id: 'gif:laugh_tears',
    assetPath: 'assets/gifs/laugh_tears.gif',
    label: 'LOL',
    category: 'Laugh',
  ),
  (
    id: 'gif:laugh_rofl',
    assetPath: 'assets/gifs/laugh_rofl.gif',
    label: 'ROFL',
    category: 'Laugh',
  ),
  (
    id: 'gif:laugh_grin',
    assetPath: 'assets/gifs/laugh_grin.gif',
    label: 'Haha',
    category: 'Laugh',
  ),
  // Frustrated (2)
  (
    id: 'gif:frustrated_steam',
    assetPath: 'assets/gifs/frustrated_steam.gif',
    label: 'Argh!',
    category: 'Angry',
  ),
  (
    id: 'gif:frustrated_rage',
    assetPath: 'assets/gifs/frustrated_rage.gif',
    label: 'Rage',
    category: 'Angry',
  ),
  // Crying (2)
  (
    id: 'gif:crying_loud',
    assetPath: 'assets/gifs/crying_loud.gif',
    label: 'Nooo!',
    category: 'Cry',
  ),
  (
    id: 'gif:crying_tear',
    assetPath: 'assets/gifs/crying_tear.gif',
    label: 'Sad',
    category: 'Cry',
  ),
  // Game Reactions (5)
  (
    id: 'gif:shocked',
    assetPath: 'assets/gifs/shocked.gif',
    label: 'Whoa!',
    category: 'Game',
  ),
  (
    id: 'gif:fire',
    assetPath: 'assets/gifs/fire.gif',
    label: 'Fire',
    category: 'Game',
  ),
  (
    id: 'gif:cool',
    assetPath: 'assets/gifs/cool.gif',
    label: 'Cool',
    category: 'Game',
  ),
  (
    id: 'gif:clap',
    assetPath: 'assets/gifs/clap.gif',
    label: 'GG!',
    category: 'Game',
  ),
  (
    id: 'gif:party',
    assetPath: 'assets/gifs/party.gif',
    label: 'Party',
    category: 'Game',
  ),
];

/// Returns the bundled asset path if [emoteId] refers to an animated reaction GIF.
String? gifAssetPathForEmote(String? emoteId) {
  if (emoteId == null || !emoteId.startsWith('gif:')) return null;
  for (final g in kReactionGifs) {
    if (g.id == emoteId) return g.assetPath;
  }
  return null;
}
