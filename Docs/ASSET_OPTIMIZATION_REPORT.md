# Asset Optimization Report — Thulla Master

## Optimization Goals
1. Keep the embedded Flutter Web bundle + native Android APK compact so local Wi-Fi/hotspot browser clients load in **< 2 seconds** over LAN HTTP.
2. Maintain crisp 60 FPS rendering on low-end and mid-range Android devices.
3. Preserve all original extracted files untouched in `extracted/`, `analysis/`, and `device_capture/`.

## Optimization Pipeline (`tools/prepare_assets.py`)
1. **Cards (52 faces + 1 back)**:
   - Copied as optimized PNGs (`210x280`, ~15–25 KB each, ~1.1 MB total).
   - Retains full crispness for large hand fanning and table center plays.
2. **Table Themes (4 themes)**:
   - Downscaled from `2048x1024` (2.0–3.0 MB PNGs) to `1280x640` JPEG quality 84 (~110–150 KB each, >93% reduction, total ~500 KB).
3. **Avatars (12 portraits)**:
   - Deduplicated and centered onto `192x192` RGBA PNGs (~20–35 KB each, total ~350 KB).
4. **VFX & Badges (4 sprites)**:
   - Resized to `512px` max dimension, palette/PNG optimized (~180 KB total).
5. **Audio (18 curated SFX + 2 BGM tracks)**:
   - Raw WAV files total >95 MB (e.g., `Carefree.wav` is 36 MB, `music_premium_private.wav` is 29 MB).
   - Transcoded with FFmpeg to MP3 (`128k` for short SFX, `96k` stereo trimmed/loopable ~60s for BGM): total audio footprint reduced from **~95 MB to ~2.1 MB** (>97% savings) with universal Android & browser (Chrome/Safari) playback support.

## Total Curated Asset Budget
- Images (cards + tables + avatars + VFX): **~2.1 MB**
- Audio (SFX + BGM): **~2.1 MB**
- **Combined asset bundle: ~4.2 MB** — fast to bundle into APK and fast to serve over local hotspot HTTP to up to 6 browser guests simultaneously.
