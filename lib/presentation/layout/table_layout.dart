import 'package:flutter/painting.dart';

/// Responsive rectangular table layout for 2 to 7 players.
///
/// Places every opponent avatar clockwise around the rectangular table perimeter
/// and maps each player's played card directly in front of their own avatar,
/// automatically scaling table cards down for 5–7 players to prevent collisions.
class TableLayout {
  const TableLayout({
    required this.playerCount,
    required this.isPortrait,
    required this.isCompact,
    required this.localAvatarAlignment,
    required this.localCardSlot,
    required this.opponentAvatarAlignments,
    required this.opponentCardSlots,
    required this.discardPileAlignment,
    required this.tableCardWidth,
    required this.tableCardHeight,
    required this.avatarSize,
  });

  final int playerCount;
  final bool isPortrait;
  final bool isCompact;
  final Alignment localAvatarAlignment;
  final Alignment localCardSlot;
  final List<Alignment> opponentAvatarAlignments;
  final List<Alignment> opponentCardSlots;
  final Alignment discardPileAlignment;
  final double tableCardWidth;
  final double tableCardHeight;
  final double avatarSize;

  static TableLayout compute({
    required Size screenSize,
    required int playerCount,
  }) {
    final n = playerCount.clamp(2, 7);
    final oppCount = n - 1;
    final isPortrait = screenSize.height > screenSize.width;
    final isCompact = screenSize.width < 640 || screenSize.height < 420;

    // 1. Opponent avatar anchors (clockwise from local player at bottom)
    final List<Alignment> oppAvatars;
    // 2. Corresponding card drop slots directly in front of each opponent avatar
    final List<Alignment> oppCards;
    final Alignment localCard;

    if (isPortrait) {
      localCard = const Alignment(0.0, 0.20);
      switch (oppCount) {
        case 1: // 2P
          oppAvatars = const [Alignment(0.0, -0.78)];
          oppCards = const [Alignment(0.0, -0.22)];
        case 2: // 3P
          oppAvatars = const [Alignment(-0.74, -0.52), Alignment(0.74, -0.52)];
          oppCards = const [Alignment(-0.28, -0.18), Alignment(0.28, -0.18)];
        case 3: // 4P
          oppAvatars = const [
            Alignment(-0.80, -0.14),
            Alignment(0.0, -0.78),
            Alignment(0.80, -0.14),
          ];
          oppCards = const [
            Alignment(-0.34, -0.04),
            Alignment(0.0, -0.26),
            Alignment(0.34, -0.04),
          ];
        case 4: // 5P
          oppAvatars = const [
            Alignment(-0.82, -0.06),
            Alignment(-0.46, -0.76),
            Alignment(0.46, -0.76),
            Alignment(0.82, -0.06),
          ];
          oppCards = const [
            Alignment(-0.38, 0.02),
            Alignment(-0.20, -0.26),
            Alignment(0.20, -0.26),
            Alignment(0.38, 0.02),
          ];
        case 5: // 6P
          oppAvatars = const [
            Alignment(-0.84, 0.00),
            Alignment(-0.62, -0.64),
            Alignment(0.0, -0.80),
            Alignment(0.62, -0.64),
            Alignment(0.84, 0.00),
          ];
          oppCards = const [
            Alignment(-0.42, 0.04),
            Alignment(-0.28, -0.22),
            Alignment(0.0, -0.30),
            Alignment(0.28, -0.22),
            Alignment(0.42, 0.04),
          ];
        default: // 7P
          oppAvatars = const [
            Alignment(-0.86, 0.08),
            Alignment(-0.78, -0.50),
            Alignment(-0.32, -0.78),
            Alignment(0.32, -0.78),
            Alignment(0.78, -0.50),
            Alignment(0.86, 0.08),
          ];
          oppCards = const [
            Alignment(-0.44, 0.08),
            Alignment(-0.36, -0.18),
            Alignment(-0.15, -0.30),
            Alignment(0.15, -0.30),
            Alignment(0.36, -0.18),
            Alignment(0.44, 0.08),
          ];
      }
    } else {
      // Landscape rectangular wooden table layout (matches reference screenshot!)
      localCard = Alignment(0.0, n >= 6 ? 0.16 : 0.14);
      switch (oppCount) {
        case 1: // 2P
          oppAvatars = const [Alignment(0.0, -0.84)];
          oppCards = const [Alignment(0.0, -0.24)];
        case 2: // 3P
          oppAvatars = const [Alignment(-0.76, -0.34), Alignment(0.76, -0.34)];
          oppCards = const [Alignment(-0.24, -0.16), Alignment(0.24, -0.16)];
        case 3: // 4P (Top, Left, Right, Bottom — rectangular table!)
          oppAvatars = const [
            Alignment(-0.78, -0.18),
            Alignment(0.0, -0.86),
            Alignment(0.78, -0.18),
          ];
          oppCards = const [
            Alignment(-0.25, -0.06),
            Alignment(0.0, -0.28),
            Alignment(0.25, -0.06),
          ];
        case 4: // 5P
          oppAvatars = const [
            Alignment(-0.82, -0.08),
            Alignment(-0.42, -0.84),
            Alignment(0.42, -0.84),
            Alignment(0.82, -0.08),
          ];
          oppCards = const [
            Alignment(-0.30, -0.02),
            Alignment(-0.15, -0.28),
            Alignment(0.15, -0.28),
            Alignment(0.30, -0.02),
          ];
        case 5: // 6P
          oppAvatars = const [
            Alignment(-0.84, -0.02),
            Alignment(-0.56, -0.78),
            Alignment(0.0, -0.88),
            Alignment(0.56, -0.78),
            Alignment(0.84, -0.02),
          ];
          oppCards = const [
            Alignment(-0.34, 0.02),
            Alignment(-0.22, -0.26),
            Alignment(0.0, -0.32),
            Alignment(0.22, -0.26),
            Alignment(0.34, 0.02),
          ];
        default: // 7P
          oppAvatars = const [
            Alignment(-0.86, 0.06),
            Alignment(-0.74, -0.64),
            Alignment(-0.26, -0.88),
            Alignment(0.26, -0.88),
            Alignment(0.74, -0.64),
            Alignment(0.86, 0.06),
          ];
          oppCards = const [
            Alignment(-0.36, 0.06),
            Alignment(-0.28, -0.22),
            Alignment(-0.11, -0.32),
            Alignment(0.11, -0.32),
            Alignment(0.28, -0.22),
            Alignment(0.36, 0.06),
          ];
      }
    }

    // 3. Automatic table card scaling based on player count & viewport dimensions
    final baseW = isCompact ? 62.0 : 74.0;
    final countFactor = switch (n) {
      <= 4 => 1.0,
      5 => 0.88,
      6 => 0.80,
      _ => 0.72,
    };
    final maxByHeight = screenSize.height * (isPortrait ? 0.14 : 0.24);
    final maxByWidth = screenSize.width * (isPortrait ? 0.17 : 0.105);
    final cardW = (baseW * countFactor)
        .clamp(42.0, maxByWidth.clamp(44.0, 82.0))
        .clamp(42.0, (maxByHeight * 0.714).clamp(44.0, 82.0));
    final cardH = cardW / 0.714;

    final avatarSize = (isCompact || n >= 6)
        ? (n >= 7 ? 44.0 : 48.0)
        : 60.0;

    return TableLayout(
      playerCount: n,
      isPortrait: isPortrait,
      isCompact: isCompact,
      localAvatarAlignment: const Alignment(0.0, 0.85),
      localCardSlot: localCard,
      opponentAvatarAlignments: oppAvatars,
      opponentCardSlots: oppCards,
      discardPileAlignment: isPortrait
          ? const Alignment(-0.56, -0.38)
          : const Alignment(-0.42, -0.44),
      tableCardWidth: cardW,
      tableCardHeight: cardH,
      avatarSize: avatarSize,
    );
  }
}
