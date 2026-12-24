# Multiplayer Verification Report — Thulla Master

## Verified Automated Multiplayer Scenarios
- [x] Embedded native HTTP server binds dynamically (`8080..8099`) and serves `/api/room-info`, `/join?room=CODE`, static offline web bundle assets, and `/ws` WebSocket upgrades on the **same origin**.
- [x] Room code validation rejects invalid codes (`INVALID_ROOM_CODE`).
- [x] Room capacity enforcement rejects joins above `maxPlayers` (`ROOM_FULL`).
- [x] Room lock prevents new joins while allowing existing disconnected players to reconnect.
- [x] Mixed `native` and `web` clients play together in the same authoritative room.
- [x] Hidden-hand protection verified on wire JSON: guest payloads contain ONLY `myHand` and public `cardCount` for other seats.
- [x] Disconnect under default `pauseAndWait` policy pauses the match without discarding cards; reconnecting with saved `sessionToken` restores seat, hand, and resumes gameplay.
- [x] Host snapshot export/restore preserves players, session tokens, and match state.
- [x] Rematch rotates dealer clockwise and resets match state while preserving player profiles and room settings.

## Physical Device Testing Status (Honest Disclosure)
- Automated tests ran on Windows localhost TCP/WebSocket + Dart VM.
- **Not yet physically tested on real Android/iOS hardware** in this build environment (no physical Android/iOS devices attached via ADB).
- Before large group sessions, perform a quick 2-phone smoke test on your Android Mobile Hotspot:
  1. Host phone turns on Mobile Hotspot (mobile data OFF) and creates a room.
  2. Guest phone connects to hotspot, scans QR with Camera, and joins in Chrome/Safari.
  3. Confirm VPNs are off and local IP is reachable.
