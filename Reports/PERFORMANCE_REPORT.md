# Performance & Asset Optimization Report — Thulla Master

## Asset Footprint Optimization
- **Original Extracted Sources**: >150 MB of uncompressed WAVs, 2048×1024 PNGs, and duplicate Unity bundles (preserved untouched).
- **Curated Flutter Assets (`assets/`)**: **4.21 MB total**:
  - 52 card faces + TM card back (`210x280` optimized PNG): ~1.1 MB
  - 4 selectable table themes (`1280x640` JPEG Q84): ~0.5 MB
  - 12 illustrated avatars (`192x192` PNG): ~0.35 MB
  - 4 VFX/banner sprites (`<=512px` PNG): ~0.18 MB
  - 21 audio tracks (MP3 `96k–128k` via FFmpeg): ~2.08 MB

## Runtime & Network Optimizations
- **Local LAN Web Bundle**: Compressed into `assets/web_client/web_bundle.zip`, extracted once per app version to device support storage, served with `Cache-Control: public, max-age=3600` for static assets and local `/canvaskit/` (zero CDN requests).
- **Compact WebSocket Protocol**: Event-driven JSON updates; per-player projected views transmit only the local player's hand.
- **UI Rendering**: Hardware-accelerated transforms, reduced-motion setting support, scrollable fanned hand for large card counts (20+ cards), and proper disposal of timers, streams, audio players, and sockets.
