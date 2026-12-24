import 'package:flutter/material.dart';

import '../themes/game_theme.dart';

/// Royal-blue checkered background matching the Friends / Lobby reference screens.
class CheckeredBlueBackground extends StatelessWidget {
  const CheckeredBlueBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _CheckeredBgPainter(),
      child: child,
    );
  }
}

class _CheckeredBgPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p1 = Paint()..color = GameColors.bgBlueDark;
    final p2 = Paint()..color = GameColors.bgBlueLight;
    canvas.drawRect(Offset.zero & size, p1);
    const tile = 44.0;
    for (var y = 0.0; y < size.height; y += tile) {
      final row = (y / tile).floor();
      for (var x = 0.0; x < size.width; x += tile) {
        final col = (x / tile).floor();
        if ((row + col).isEven) {
          canvas.drawRect(Rect.fromLTWH(x, y, tile, tile), p2);
        }
      }
    }
    // Subtle radial vignette for depth
    final vignette = Paint()
      ..shader = RadialGradient(
        colors: [
          Colors.white.withValues(alpha: 0.06),
          Colors.black.withValues(alpha: 0.25),
        ],
        radius: 0.95,
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, vignette);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Bold cartoon outlined text matching the Thulla Master UI style.
class OutlinedGameText extends StatelessWidget {
  const OutlinedGameText(
    this.text, {
    super.key,
    this.fontSize = 18,
    this.color = Colors.white,
    this.strokeColor = GameColors.strokeBlack,
    this.strokeWidth = 3.0,
    this.textAlign = TextAlign.center,
    this.maxLines = 1,
  });

  final String text;
  final double fontSize;
  final Color color;
  final Color strokeColor;
  final double strokeWidth;
  final TextAlign textAlign;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Text(
          text,
          textAlign: textAlign,
          maxLines: maxLines,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.w900,
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = strokeWidth
              ..strokeJoin = StrokeJoin.round
              ..color = strokeColor,
          ),
        ),
        Text(
          text,
          textAlign: textAlign,
          maxLines: maxLines,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.w900,
            color: color,
            shadows: const [
              Shadow(
                offset: Offset(0, 1.5),
                blurRadius: 2,
                color: Colors.black54,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

enum GlossyButtonStyle { gold, green, sky, red, purple, gray }

/// Tactile glossy 3D cartoon button with dark outline and specular top highlight.
class GlossyGameButton extends StatefulWidget {
  const GlossyGameButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.style = GlossyButtonStyle.gold,
    this.icon,
    this.height = 48,
    this.minWidth = 120,
    this.fontSize = 17,
    this.enabled = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final GlossyButtonStyle style;
  final IconData? icon;
  final double height;
  final double minWidth;
  final double fontSize;
  final bool enabled;

  @override
  State<GlossyGameButton> createState() => _GlossyGameButtonState();
}

class _GlossyGameButtonState extends State<GlossyGameButton> {
  bool _pressed = false;

  (Color top, Color mid, Color bot) _palette() {
    if (!widget.enabled || widget.onPressed == null) {
      return (const Color(0xFF9E9E9E), const Color(0xFF757575), const Color(0xFF424242));
    }
    switch (widget.style) {
      case GlossyButtonStyle.gold:
        return (GameColors.goldTop, GameColors.goldMid, GameColors.goldBot);
      case GlossyButtonStyle.green:
        return (GameColors.greenTop, GameColors.greenMid, GameColors.greenBot);
      case GlossyButtonStyle.sky:
        return (GameColors.skyTop, GameColors.skyMid, GameColors.skyBot);
      case GlossyButtonStyle.red:
        return (GameColors.redTop, GameColors.redMid, GameColors.redBot);
      case GlossyButtonStyle.purple:
        return (GameColors.purpleTop, GameColors.purpleMid, GameColors.purpleBot);
      case GlossyButtonStyle.gray:
        return (const Color(0xFF607D8B), const Color(0xFF455A64), const Color(0xFF263238));
    }
  }

  @override
  Widget build(BuildContext context) {
    final (top, mid, bot) = _palette();
    final active = widget.enabled && widget.onPressed != null;

    return GestureDetector(
      onTapDown: active ? (_) => setState(() => _pressed = true) : null,
      onTapUp: active
          ? (_) {
              setState(() => _pressed = false);
              widget.onPressed?.call();
            }
          : null,
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.95 : 1.0,
        duration: const Duration(milliseconds: 80),
        child: Container(
          constraints: BoxConstraints(minWidth: widget.minWidth),
          height: widget.height,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [top, mid, bot],
              stops: const [0.0, 0.55, 1.0],
            ),
            border: Border.all(color: GameColors.strokeBlack, width: 2.5),
            boxShadow: const [
              BoxShadow(
                color: Colors.black45,
                offset: Offset(0, 4),
                blurRadius: 4,
              ),
            ],
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Top glossy highlight bar
              Positioned(
                top: 3,
                left: 6,
                right: 6,
                child: Container(
                  height: widget.height * 0.28,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    color: Colors.white.withValues(alpha: 0.25),
                  ),
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (widget.icon != null) ...[
                    Icon(widget.icon, color: Colors.white, size: widget.fontSize + 4),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: OutlinedGameText(
                      widget.label,
                      fontSize: widget.fontSize,
                      strokeWidth: 2.8,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Cartoon modal frame matching screenshot 4 (blue header, red X, azure body).
class CartoonDialogFrame extends StatelessWidget {
  const CartoonDialogFrame({
    super.key,
    required this.title,
    required this.child,
    this.onClose,
    this.maxWidth = 460,
  });

  final String title;
  final Widget child;
  final VoidCallback? onClose;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Container(
          decoration: BoxDecoration(
            color: GameColors.dialogBody,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: GameColors.strokeBlack, width: 3),
            boxShadow: const [
              BoxShadow(
                color: Colors.black54,
                offset: Offset(0, 8),
                blurRadius: 14,
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                color: GameColors.dialogHeader,
                child: Row(
                  children: [
                    const SizedBox(width: 34),
                    Expanded(
                      child: OutlinedGameText(title, fontSize: 20),
                    ),
                    if (onClose != null)
                      GestureDetector(
                        onTap: onClose,
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: GameColors.redMid,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: GameColors.strokeBlack,
                              width: 2,
                            ),
                          ),
                          child: const Icon(Icons.close, color: Colors.white, size: 22),
                        ),
                      )
                    else
                      const SizedBox(width: 34),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: child,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Rounded cartoon avatar frame matching the gameplay & lobby screenshots.
class PlayerAvatarFrame extends StatelessWidget {
  const PlayerAvatarFrame({
    super.key,
    required this.avatarId,
    this.size = 64,
    this.isActiveTurn = false,
    this.cardCount,
    this.isHost = false,
    this.isLeader = false,
    this.finishPosition,
    this.isBhabhi = false,
    this.connected = true,
  });

  final String avatarId;
  final double size;
  final bool isActiveTurn;
  final int? cardCount;
  final bool isHost;
  final bool isLeader;
  final int? finishPosition;
  final bool isBhabhi;
  final bool connected;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          width: size,
          height: size,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF4FC3F7), Color(0xFF0288D1)],
            ),
            border: Border.all(
              color: isActiveTurn ? GameColors.turnGlow : Colors.white,
              width: isActiveTurn ? 3.5 : 2.5,
            ),
            boxShadow: [
              BoxShadow(
                color: isActiveTurn
                    ? GameColors.turnGlow.withValues(alpha: 0.85)
                    : Colors.black54,
                blurRadius: isActiveTurn ? 14 : 6,
                spreadRadius: isActiveTurn ? 2 : 0,
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(11),
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColorFiltered(
                  colorFilter: connected
                      ? const ColorFilter.mode(Colors.transparent, BlendMode.dst)
                      : const ColorFilter.mode(Colors.grey, BlendMode.saturation),
                  child: Image.asset(
                    'assets/avatars/$avatarId.png',
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const Icon(
                      Icons.person,
                      color: Colors.white,
                      size: 36,
                    ),
                  ),
                ),
                if (!connected)
                  Container(
                    color: Colors.black54,
                    alignment: Alignment.center,
                    child: const Icon(Icons.wifi_off, color: Colors.orangeAccent, size: 24),
                  ),
              ],
            ),
          ),
        ),
        // Card count badge (top-right, yellow square like screenshot)
        if (cardCount != null && finishPosition == null)
          Positioned(
            top: -5,
            right: -6,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: GameColors.turnGlow,
                borderRadius: BorderRadius.circular(7),
                border: Border.all(color: GameColors.strokeBlack, width: 1.8),
              ),
              child: Text(
                '$cardCount',
                style: const TextStyle(
                  color: GameColors.strokeBlack,
                  fontWeight: FontWeight.w900,
                  fontSize: 12,
                ),
              ),
            ),
          ),
        // Safe / Finish position badge
        if (finishPosition != null)
          Positioned(
            top: -8,
            right: -8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: isBhabhi ? GameColors.redMid : GameColors.greenMid,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: GameColors.strokeBlack, width: 1.8),
              ),
              child: Text(
                isBhabhi ? 'BHABHI' : '#$finishPosition',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 10,
                ),
              ),
            ),
          ),
        // Host / Leader crown badge (top-left)
        if (isLeader || isHost)
          Positioned(
            top: -8,
            left: -8,
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: isLeader ? GameColors.goldMid : GameColors.purpleMid,
                shape: BoxShape.circle,
                border: Border.all(color: GameColors.strokeBlack, width: 1.5),
              ),
              child: Icon(
                isLeader ? Icons.star : Icons.vpn_key,
                size: 13,
                color: Colors.white,
              ),
            ),
          ),
      ],
    );
  }
}
