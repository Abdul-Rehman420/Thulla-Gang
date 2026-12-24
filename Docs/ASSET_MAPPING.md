# Asset Mapping — Thulla Master

Curated assets copied and optimized into `assets/` (originals preserved untouched):

## 1. Playing Cards (`assets/cards/`)
- **52 Card Faces (`2C.png` .. `AS.png`)**: Selected from `extracted/remote_assets/cards/<CARD>/` using consistent crisp vector-style card pack (`210x280`, matching the clean white faces and illustrated J/Q/K in the gameplay screenshots).
- **Card Back (`card_back.png`)**: `analysis/extracted/images/Sprite_card-back_41.png` (`210x280`, black dotted TM emblem).

## 2. Table Themes (`assets/tables/`)
Optimized to JPEG/WebP-friendly `1280x640` (saving ~85% size for fast local LAN web loading while remaining sharp on mobile & desktop):
- `table_backyard.jpg`: `analysis/extracted/images/Sprite_theme_39.png` (Default backyard grass + wooden plank table from reference screenshots).
- `table_alt_1.jpg`, `table_alt_2.jpg`, `table_alt_3.jpg`: 3 additional distinct table themes from `extracted/remote_assets/images/themes_assets_all_19_theme_*.png`.

## 3. Player Avatars (`assets/avatars/`)
- `avatar_01.png` .. `avatar_12.png`: 12 diverse, crisp illustrated character portraits selected from `extracted/remote_assets/images/avatars_assets_all_f_placeholder_*.png` (deduplicated, resized to `192x192` square PNGs).

## 4. Thulla & VFX (`assets/vfx/`)
- `thulla_banner.png`: `extracted/remote_assets/images/thulla_assets_all_ed_thulla_2_-1468269195644553427.png` (Bold yellow/maroon "THULLA" text).
- `thulla_explosion.png`: `extracted/remote_assets/images/thulla_assets_all_ed_explosion_spike01_3534158425386977965.png` (resized to `512x512`).
- `sunburst.png`: `analysis/extracted/images/Sprite_sunburst_354.png` (resized to `512x512`, used for winner celebration).
- `bhabhi_ribbon.png`: `analysis/extracted/images/Sprite_Badge_Bhabhi_356.png` (resized to `512x266`, used for Bhabhi badge).

## 5. Audio (`assets/audio/`)
Converted from uncompressed `.wav` (some 22–36 MB) to compact `.mp3` via FFmpeg for instant offline loading on Android and local LAN Web browsers:
- **BGM**: `bgm_lobby.mp3` (`Carefree`), `bgm_game.mp3` (`music_premium_private`) — 96 kbps mono/stereo MP3.
- **Thulla Voices**: `thulla_1.mp3`, `thulla_2.mp3`, `thulla_3.mp3`, `thulla_f1.mp3` (`thulla_voice_1..3`, `thulla_female_voice_1`).
- **Card SFX**:
  - `card_deal.mp3` (`Card_Game_Movement_Deal_Multiple_Fast.wav`)
  - `card_play.mp3` (`zapsplat_leisure_playing_card_single_place_down_on_table_001_20464.wav`)
  - `card_select.mp3` (`zapsplat_leisure_playing_card_single_movement_in_hand_003_20460_fast.wav`)
  - `card_pickup.mp3` (`zapsplat_leisure_playing_card_pick_up_scrape_table_004_20453_fast.wav`)
  - `card_shuffle.mp3` (`zapsplat_leisure_playing_cards_deck_flick_through_006_20490.wav`)
  - `trick_clean.mp3` (`SFX_Movement_Swoosh_Fast_1.wav`)
- **UI & Event SFX**:
  - `btn_click.mp3` (`SFX_UI_Button_Click_Generic_1.wav`)
  - `btn_close.mp3` (`SFX_UI_Button_Click_Close_2.wav`)
  - `player_join.mp3` (`SFX_Pop_Mouth_Med_1.wav`)
  - `player_leave.mp3` (`SFX_Pop_Mouth_Low_2.wav`)
  - `turn_notify.mp3` (`SFX_UI_Success_Achievement_Pop_1.wav`)
  - `win_fanfare.mp3` (`STGR_Success_Energetic_Happy.wav`)
  - `confetti.mp3` (`SFX_Confetti_Explosion_Bright_1.wav`)
  - `bhabhi_laugh.mp3` (`ochoochogift-winner-laugh-154997.wav`)
  - `countdown_tick.mp3` (`SFX_UI_Countdown_End_1.wav`)
