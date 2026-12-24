# Architecture Plan — Thulla Master

## 1. High-Level System Architecture

```
┌──────────────────────────────────────────────────────────────────────┐
│                      NATIVE HOST DEVICE (Android / Desktop)          │
│  ┌──────────────────────┐   ┌─────────────────────────────────────┐  │
│  │  Embedded HTTP Server│   │      WebSocket Game Server          │  │
│  │  (dart:io HttpServer)│   │  - Room & Session Manager           │  │
│  │  Serves bundled      │   │  - Authoritative ThullaEngine       │  │
│  │  Flutter Web client  │   │  - Hidden-hand State Projector      │  │
│  │  from assets/web/    │   │  - Snapshot Persistence (JSON)      │  │
│  └──────────┬───────────┘   └──────────┬─────────────┬────────────┘  │
│             │ HTTP GET /join?room=XXXX │ WS /ws      │ In-Process /  │
│             │                          │             │ Local WS      │
│  ┌──────────▼───────────┐   ┌──────────▼──────────┐  │               │
│  │  UDP LAN Broadcaster │   │  Native Host UI     │◄─┘               │
│  │  (Port 41234)        │   │  (Flutter Client)   │                  │
│  └──────────────────────┘   └─────────────────────┘                  │
└─────────────┬──────────────────────────┬─────────────────────────────┘
              │ Local Wi-Fi / Hotspot    │
    ┌─────────▼──────────┐    ┌──────────▼──────────────────┐
    │ NATIVE GUEST APP   │    │ BROWSER GUEST (No Install!) │
    │ - UDP Discovery    │    │ - Scans QR or enters URL    │
    │ - QR / Room Code   │    │ - Loads Flutter Web from    │
    │ - WebSocket Client │    │   Host HTTP Server          │
    └────────────────────┘    │ - Same-Origin WebSocket     │
                              └─────────────────────────────┘
```

## 2. Conditional Platform Isolation
- `lib/multiplayer/server/host_server.dart` uses Dart conditional exports (`host_server_io.dart` vs `host_server_web.dart`) so Flutter Web compiles cleanly without `dart:io`.
- `lib/multiplayer/discovery/lan_discovery.dart` uses conditional exports (`lan_discovery_io.dart` for UDP broadcast + `NetworkInterface.list()` vs `lan_discovery_web.dart` reading `Uri.base` for same-origin host URL).
- `lib/multiplayer/client/ws_transport.dart` uses `web_socket_channel` (works identically on Android, iOS, Windows, and Web browsers).

## 3. Offline Flutter Web Bundling Pipeline
1. `flutter build web --release --no-wasm-dry-run` (with `--base-href /`) builds the complete web client into `build/web/`.
   - **Important**: To guarantee 100% offline browser compatibility without CDN CanvasKit downloads, we bundle CanvasKit locally (`--pwa-strategy=none`, local `canvaskit/` inside `build/web/`).
2. `tools/bundle_web_client.py` packages `build/web/` into a single compressed archive `assets/web_client/web_bundle.zip` (or asset manifest + files) embedded inside the native app assets.
3. On native host startup, the embedded HTTP server extracts/caches `web_bundle.zip` into the app's local support directory (version-keyed so it extracts once in <200ms) and serves all static files (`index.html`, `main.dart.js`, `canvaskit/*`, `assets/*`) with proper MIME types + `/join?room=CODE` routing + `/ws` WebSocket upgrade on the **same origin and port** (default `8080`, auto-fallback `8081..8099`).

## 4. Hidden Information Protection
- The authoritative `MatchState` exists ONLY on the host.
- On every state change, `StateProjector.projectForPlayer(matchState, playerId)` constructs a `PlayerMatchView` containing:
  - `myHand`: ONLY `playerId`'s cards.
  - `players`: public metadata (seat, name, avatar, cardCount, status, finishRank, connected).
  - `currentTrick`, `discardCount`, `ledSuit`, `currentTurnPlayerId`, `leaderPlayerId`, `phase`, `stateVersion`, `lastEvent`.
- Guest clients NEVER receive any other player's card IDs.

## 5. Module Layout
- `lib/game_engine/`: Pure Dart, zero Flutter imports. Deterministic PRNG, models, state machine, trick resolver, endgame/1v1 rules, move validator.
- `lib/multiplayer/`: Protocol DTOs, WebSocket server, embedded HTTP server, UDP discovery, session manager, snapshot persistence, WebSocket client.
- `lib/services/`: Audio manager, settings & profile storage, match history & local stats.
- `lib/presentation/`: Custom game theme, glossy cartoon widgets, card widget, responsive dynamic seating table, 16 screens & overlays.
