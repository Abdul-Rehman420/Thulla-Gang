# Visual Design Analysis — Thulla Master

Based on the 9 reference screenshots and extracted game art:

## 1. Visual Aesthetic & Palette
- **Style**: Bright, tactile, casual cartoon card game — glossy rounded buttons with crisp dark outlines (`2–3px` stroke + bottom 3D bevel), bold outlined display typography, rich outdoor/tabletop play surfaces, and playful character avatars.
- **Primary Colors**:
  - **Lobby / Menu Background**: Deep royal blue checkered pattern (`#1565C0` / `#1976D2` alternating subtle tiles) with faint spade/suit watermark accents.
  - **Primary Action (Create Room / Stay)**: Glossy warm Gold/Amber (`#FFB300` -> `#FF8F00`, dark brown/black border).
  - **Join / Confirm Action**: Glossy vibrant Emerald Green (`#43A047` -> `#2E7D32`, white bold text with dark drop shadow).
  - **Secondary / Sort / Leave Action**: Glossy Sky Blue (`#29B6F6` -> `#0288D1`).
  - **Danger / Thulla / Exit**: Vivid Crimson Red (`#E53935` -> `#B71C1C`) & bright Yellow (`#FFEE58`) for Thulla impact.
  - **Active Turn Highlight**: Glowing golden-yellow ring around the active player's avatar frame with animated pulse.
  - **Dialogs / Modals**: Bright sky-blue header bar (`#0D74E7`) with red circular `X` close button, light azure body (`#03A9F4`), thick black outer stroke and drop shadow.

## 2. Gameplay Table Presentation (Landscape Primary)
- **Full-bleed Table**: Backyard grass + central warm wooden plank table (`Sprite_theme_39.png`).
- **Dynamic Seating (2–7 Players)**:
  - Local player is always anchored at the **bottom-left / bottom** with their fanned hand centered along the bottom edge.
  - Opponents are arranged **clockwise** around the table perimeter (Left, Top-Left, Top, Top-Right, Right, Bottom-Right depending on player count 2..7).
  - Each seat displays: rounded square avatar frame, nickname pill below, yellow card-count badge on top-right corner, mini fanned card-back stack next to opponent avatars, active turn glow ring, leader crown badge, and safe/finished rank medal or disconnected badge.
- **Central Trick Area**:
  - Played cards land in the center of the wooden planks with slight organic tilt and elevation shadows, positioned toward the seat that played them.
  - Discard pile stack sits at the top-left corner of the wooden planks (using the `TM` card back).
  - Led suit indicator pill appears cleanly near the top of the table during an active trick.
- **Local Player Hand**:
  - Large, ultra-legible cards with bold top-left rank & suit pips so overlapping fanned cards remain 100% readable even with 20+ cards.
  - Illegal cards during a trick are dimmed (gray overlay) and non-interactive; legal cards remain bright white and slightly elevated.
  - Selected card lifts upward cleanly; tap again (or tap Play) to play.
  - Floating **Sort** button (glossy sky blue) on bottom-right of hand, plus **Quick Emote/Chat** button (glossy amber) and top-right **Menu/Settings** button.

## 3. Clean Private Edition Adjustments
Per product requirements, all commercial clutter visible in the reference screenshots (coins, gems, keys, Premium Room, Shop, Daily Spin, Free Rewards, Remove Ads, Leaderboard ads) is **completely removed**. Every screen focuses purely on seamless offline LAN hosting, QR/code joining, configurable Thulla rules, and polished gameplay.
