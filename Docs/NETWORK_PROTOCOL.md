# Network Protocol Specification — Thulla Master

## Transport
- **Local HTTP Server (Native Host)**: Bound to `0.0.0.0:8080` (auto-fallback `8080..8099`).
  - `GET /` & `GET /join?room=TH4827` -> Serves locally bundled Flutter Web application (`index.html` + static JS/CanvasKit/assets).
  - `GET /api/room-info` -> JSON metadata (`roomCode`, `hostName`, `playerCount`, `maxPlayers`, `inProgress`, `wsPath`).
  - `GET /ws` -> Upgrades to same-origin WebSocket connection.
- **UDP LAN Discovery (Native Only)**: Broadcasts JSON beacon every 1.5s on UDP port `41234` (`255.255.255.255` + `/24` subnet broadcast).

## WebSocket Message Envelope
All messages are compact UTF-8 JSON:
```json
{
  "type": "<message_type>",
  "payload": { ... }
}
```

### Client -> Host Messages
| Type | Payload | Description |
|---|---|---|
| `join_room` | `{roomCode, nickname, avatarId, sessionToken?, clientType}` | Join or reconnect to room. |
| `set_ready` | `{ready: bool}` | Toggle lobby readiness. |
| `update_config` | `RuleConfig` JSON | Host updates house rules before match starts. |
| `toggle_lock` | `{locked: bool}` | Host locks/unlocks lobby. |
| `kick_player` | `{targetPlayerId}` | Host removes a guest before match starts. |
| `reorder_seat` | `{playerId, newIndex}` | Host changes clockwise seating order. |
| `start_match` | `{}` | Host starts match (requires ≥ 2 players). |
| `start_rematch` | `{}` | Host starts next match with rotated dealer. |
| `play_card` | `{cardId, actionId}` | Play a card; host validates legality and duplicate `actionId`. |
| `send_emote` | `{emoteId?, text?}` | Broadcast emoji or quick chat to table. |
| `pause_toggle` | `{}` | Host pauses or resumes active match. |
| `request_resync` | `{}` | Request full authoritative room + projected match state. |
| `leave_room` | `{}` | Gracefully leave room. |
| `ping` | `{}` | Heartbeat keep-alive (every 10s). |

### Host -> Client Messages
| Type | Payload | Description |
|---|---|---|
| `join_accepted` | `{playerId, sessionToken, roomState, matchView?}` | Confirmed join/reconnect with persistent session token. |
| `join_rejected` | `{errorCode, message}` | Invalid room code, room full, locked, or match in progress. |
| `room_state` | `RoomStateSnapshot` | Updated lobby seats, ready states, lock, config. |
| `match_state` | `PlayerMatchView` | Per-player projected state (ONLY viewer's `myHand` + public card counts). |
| `action_rejected` | `{actionId?, errorCode, message}` | Illegal move or duplicate action rejected by host. |
| `emote_broadcast` | `{playerId, emoteId?, text?, timestamp}` | Ephemeral table emote/chat bubble. |
| `room_closed` | `{reason}` | Host closed the room or kicked player. |
| `pong` | `{}` | Heartbeat reply. |

## Security & Hidden-Hand Guarantee
- Authoritative `MatchState` never leaves the host.
- `ThullaEngine.projectForPlayer(state, playerId)` strips all other players' hands and transmits only `cardCount` in `PublicPlayerView`.
- Every `play_card` action is validated against `currentTurnPlayerId`, `legalCardIds`, and `processedActionIds`.
