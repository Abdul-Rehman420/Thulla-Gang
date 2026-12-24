# Asset Inventory — Thulla Master

## Overview
All original extracted resources in `extracted/`, `analysis/`, and `device_capture/` are preserved untouched. Curated, optimized copies are placed into the Flutter `assets/` directory for bundling in both native Android and embedded offline Flutter Web builds.

## Source Directory Breakdown

| Directory | File Count | Contents |
|---|---:|---|
| `extracted/remote_assets/cards/` | 1,040 PNGs | 52 card folders (`2C`..`AS`), 20 card-pack variants per card (`210x280` / `192x256`). |
| `extracted/remote_assets/images/` | 2,101 PNGs | `cardpacks` (1,080), `avatars` (466), `emote` (299), `offers` (149), `themes` (80 — 20 unique 2048×1024 table themes), `roomcards` (15), `thulla` (9 VFX & banners), `crosspromo` (2). |
| `analysis/extracted/images/` | 880 PNGs | 611 `Sprite_*` and 269 `Texture2D_*` UI components, buttons, frames, icons, `Sprite_theme_39.png` (2048×1024 default backyard table), `Sprite_card-back_41.png` (210×280 TM card back), `Sprite_Badge_Bhabhi_356.png`, sunburst/glow VFX, font atlases. |
| `analysis/extracted/audio/` | 71 WAVs | 3 BGM tracks, 6 Thulla voice lines (3 male, 3 female), card deal/flick/place/pickup/turn SFX, UI button clicks, countdowns, confetti/win/laugh/chime SFX. |
| `analysis/extracted/animations/` | 4 files | Unity keyframe JSONs (`Card_Loader_keyframes.json`, `circle_quarter_rotating_7_1_keyframes.json`, `Loader_controller.json`). |
| `device_capture/cached_bundles/images/` | 2,687 PNGs | Cached Unity bundle duplicates (hash-prefixed copies of remote assets). |
| `device_capture/ui/` | 26 PNGs + 26 XMLs | Reference gameplay & lobby screenshots from device capture. |
| `device_capture/summary/` | 8 files | Metadata JSONs (`game_cardPack.json`, `game_characters.json`, `game_emojis.json`, `game_themes.json`, `game_thullas.json`, `game_rules_hints.txt`). |

## Duplicate, Unused, and Unsupported Files
- **Duplicates**: `device_capture/cached_bundles/images/` largely duplicates `extracted/remote_assets/images/` (~2,100 overlapping hashes). Many `Sprite_*` and `Texture2D_*` pairs in `analysis/extracted/images/` are identical copies. Only deduplicated curated assets are bundled into `assets/`.
- **Commercial/Excluded Assets**: `offers_*`, `crosspromo_*`, coin/gem shop icons, ad banners, and Unity `.fsb` / `.bundle` / `.unity3d` / `.so` / `.dex` / `.apk` files are **excluded** from the Flutter build.
- **Unsupported Formats**: `.fsb` FMOD banks (already decoded to `.wav` in `analysis/extracted/audio/`), Unity `.bundle` / `.unity3d` archives, and SDF font atlases are not imported directly into Flutter.

## Licensing & Authorization Notice
The extracted assets in `extracted/`, `analysis/`, and `device_capture/` appear to originate from an extracted third-party Unity APK (`Thulla Masters`) and third-party audio libraries (`chosic.com`, `zapsplat`).
- **Intended Use**: Private, non-commercial offline entertainment with friends and family only, as specified by the project owner.
- **Licensing Uncertainty**: Commercial redistribution or public app-store publishing would require explicit copyright clearance or replacement with original/CC0 assets. All original source files remain untouched so assets can be swapped cleanly at any time.
