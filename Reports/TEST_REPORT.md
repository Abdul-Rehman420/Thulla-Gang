# Automated Test Report — Thulla Master

## Summary
- **Command**: `flutter test -r expanded`
- **Result**: **22 / 22 PASSED** (0 failures, 0 skipped, ~1.5s execution time)
- **Static Analysis (`flutter analyze`)**: **0 errors, 0 warnings** (19 informational lints only)

## Test Suites Covered
1. **`test/game_engine_test.dart`** (19 test cases)
   - Exact card dealing distributions for 2, 3, 4, 5, 6, and 7 players (26/26 through 8/8/8/7/7/7/7).
   - Double-deck 104-card unique ID distribution for 6 and 7 players.
   - Mandatory Ace of Spades (`d0_AS`) opening lead enforcement.
   - Opening trick protection (default OFF) vs Hardcore First-Turn Pickup variant (ON).
   - Illegal off-suit rejection when holding led suit (`MUST_FOLLOW_SUIT`).
   - Immediate Thulla interruption & complete trick transfer to highest led-suit holder.
   - Empty-hand highest-card safety + second-highest Thulla pickup + 3-to-2 transition into `finalTwoShowdown`.
   - 1v1 Showdown: Winning on Power restriction (draws 1 random card from opponent), Ducking victory, Forcing a Thulla victory, Reverse follower final-card Thulla victory, and Simultaneous empty hands resolution.
   - Hidden-hand projection isolation & duplicate `actionId` idempotency rejection.
   - **Property-Based Randomized Simulation**: 600 full randomized matches (100 per player count 2..7, mixing house rules) verifying card conservation (zero missing/duplicated cards), legal move enforcement, and valid state transitions on every single move.
2. **`test/multiplayer_test.dart`** (2 integration test suites)
   - `RoomSessionManager`: room code rejection, 2..7 capacity enforcement, mixed `native` and `web` sessions, hidden-hand isolation in serialized wire messages, disconnect pause (`pauseAndWait`), reconnect with persistent `sessionToken`, and host snapshot export/restore.
   - Live `IoHostServer` HTTP + WebSocket test: real TCP localhost HTTP `/api/room-info`, HTTP `/join?room=TH7777`, two live WebSocket clients (`native` + `web`) playing a complete match to Bhabhi completion, followed by synchronized rematch with clockwise dealer rotation (`0 -> 1`).
3. **`test/widget_test.dart`** (1 UI smoke test)
   - Verifies `ThullaMasterApp` boots cleanly into `SplashScreen` without runtime exceptions.
