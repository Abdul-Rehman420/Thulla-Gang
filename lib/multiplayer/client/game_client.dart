import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../../game_engine/game_engine.dart';
import '../online/online_host_relay.dart';
import '../online/supabase_relay.dart';
import '../protocol/messages.dart';
import '../server/room_session_manager.dart';

enum ClientConnectionState {
  disconnected,
  connecting,
  connected,
  reconnecting,
}

class ActiveEmote {
  const ActiveEmote({
    required this.playerId,
    required this.timestamp,
    this.emoteId,
    this.text,
  });

  final String playerId;
  final int timestamp;
  final String? emoteId;
  final String? text;
}

/// Unified WebSocket multiplayer client shared by native host, native guests, and browser guests.
class GameClient extends ChangeNotifier {
  WebSocketChannel? _channel;
  RoomSessionManager? _localManager;
  OnlineHostRelay? _onlineHostRelay;
  SupabaseRelay? _onlineGuestRelay;
  StreamSubscription<({String from, WireMessage msg})>? _onlineGuestSub;
  StreamSubscription<bool>? _onlineConnSub;
  static const _localConnId = 'local_human';
  StreamSubscription<dynamic>? _sub;
  Timer? _heartbeatTimer;
  Timer? _reconnectTimer;

  ClientConnectionState _connectionState = ClientConnectionState.disconnected;
  String? _wsUrl;
  String? _roomCode;
  String? _nickname;
  String? _avatarId;
  String? _playerId;
  String? _sessionToken;

  RoomStateSnapshot? _roomState;
  PlayerMatchView? _matchView;
  String? _lastError;
  String? _closedReason;
  int _reconnectAttempts = 0;
  int _actionCounter = 0;
  bool _manualDisconnect = false;

  final Map<String, ActiveEmote> _activeEmotes = {};
  final Set<String> _emittedEventIds = {};
  final StreamController<MatchEvent> _eventController =
      StreamController<MatchEvent>.broadcast();

  ClientConnectionState get connectionState => _connectionState;
  String? get wsUrl => _wsUrl;
  String? get roomCode => _roomCode;
  String? get playerId => _playerId;
  String? get sessionToken => _sessionToken;
  RoomStateSnapshot? get roomState => _roomState;
  PlayerMatchView? get matchView => _matchView;
  String? get lastError => _lastError;
  String? get closedReason => _closedReason;
  Map<String, ActiveEmote> get activeEmotes => Map.unmodifiable(_activeEmotes);
  Stream<MatchEvent> get matchEvents => _eventController.stream;

  bool get isConnected =>
      _connectionState == ClientConnectionState.connected;
  bool get isOfflineBotMode => _localManager != null;
  bool get isOnlineMode => _onlineHostRelay != null || _onlineGuestRelay != null;
  bool get isHostingOnline => _onlineHostRelay != null;
  bool get isHost {
    final pid = _playerId;
    final room = _roomState;
    if (pid == null || room == null) return false;
    return room.players.any((p) => p.id == pid && p.isHost);
  }

  /// Starts an in-process offline Play With Bots match (works on Android, Desktop, and Web!).
  void startLocalBotMatch({
    required RuleConfig config,
    required String nickname,
    required String avatarId,
    required BotDifficulty difficulty,
    Duration? normalTrickDisplayDuration,
    Duration? thullaDisplayDuration,
    Duration? trickCollectDuration,
    Duration? botThinkDuration,
  }) {
    _manualDisconnect = true;
    _reconnectTimer?.cancel();
    _cleanupSocketOnly();
    _localManager?.dispose();

    final roomCode = 'BOT${RoomSessionManager.generateRoomCode().substring(2)}';
    final mgr = RoomSessionManager(
      roomCode: roomCode,
      joinUrl: 'offline://bots',
      initialConfig: config,
      normalTrickDisplayDuration:
          normalTrickDisplayDuration ?? const Duration(milliseconds: 1000),
      thullaDisplayDuration:
          thullaDisplayDuration ?? const Duration(milliseconds: 2900),
      trickCollectDuration:
          trickCollectDuration ?? const Duration(milliseconds: 450),
      botThinkDuration:
          botThinkDuration ?? const Duration(milliseconds: 800),
      botManualPickDuration:
          botThinkDuration ?? const Duration(milliseconds: 1600),
      sendToConnection: (connId, msg) {
        if (connId == _localConnId) {
          _onRawMessage(msg.encode());
        }
      },
    );

    _localManager = mgr;
    _roomCode = roomCode;
    _nickname = nickname;
    _avatarId = avatarId;
    _closedReason = null;
    _lastError = null;
    _connectionState = ClientConnectionState.connected;

    // Human joins as seat 0 (host)
    mgr.handleMessage(
      _localConnId,
      WireMessage(MsgType.joinRoom, {
        'roomCode': roomCode,
        'nickname': nickname,
        'avatarId': avatarId,
        'clientType': kIsWeb ? 'web' : 'native',
      }),
    );

    // Fill remaining seats with bots (total = config.maxPlayers, 2..7)
    for (var i = 1; i < config.maxPlayers; i++) {
      mgr.addBotSeat(difficulty);
    }

    // Start match immediately!
    mgr.handleMessage(_localConnId, const WireMessage(MsgType.startMatch));
    notifyListeners();
  }

  /// Hosts an Online Friends room (Different Wi-Fi / 4G / 5G) via Supabase Realtime.
  /// The host's phone still runs the authoritative game engine — no laptop needed!
  Future<void> hostOnlineRoom({
    required RuleConfig config,
    required String nickname,
    required String avatarId,
    String? customRoomCode,
    RelayChannelFactory? channelFactory,
    Uri? overrideWsUri,
    SnapshotCallback? onSnapshotChanged,
  }) async {
    _manualDisconnect = true;
    _reconnectTimer?.cancel();
    _cleanupSocketOnly();
    await _cleanupOnlineOnly();
    _localManager?.dispose();
    _localManager = null;

    _connectionState = ClientConnectionState.connecting;
    _closedReason = null;
    _lastError = null;
    _roomState = null;
    _matchView = null;
    _nickname = nickname;
    _avatarId = avatarId;
    notifyListeners();

    try {
      final hostRelay = OnlineHostRelay(channelFactory: channelFactory);
      await hostRelay.start(
        initialConfig: config,
        customRoomCode: customRoomCode,
        overrideWsUri: overrideWsUri,
        onSnapshotChanged: onSnapshotChanged,
        onHostLocalMessage: (msg) => _onRawMessage(msg.encode()),
      );
      _onlineHostRelay = hostRelay;
      _roomCode = hostRelay.roomCode;
      _wsUrl = 'supabase://${hostRelay.roomCode}';
      _connectionState = ClientConnectionState.connected;

      // Host joins as seat 0 locally (0ms latency)
      hostRelay.handleHostLocalMessage(
        WireMessage(MsgType.joinRoom, {
          'roomCode': hostRelay.roomCode,
          'nickname': nickname,
          'avatarId': avatarId,
          'clientType': kIsWeb ? 'web' : 'native',
        }),
      );
      notifyListeners();
    } catch (e) {
      _lastError = e.toString();
      _connectionState = ClientConnectionState.disconnected;
      notifyListeners();
      rethrow;
    }
  }

  /// Joins a friend's Online Room (Different Wi-Fi / 4G / 5G) by 6-char room code via Supabase Realtime.
  Future<void> joinOnlineRoom({
    required String roomCode,
    required String nickname,
    required String avatarId,
    String? existingSessionToken,
    RelayChannelFactory? channelFactory,
    Uri? overrideWsUri,
  }) async {
    _manualDisconnect = false;
    _reconnectTimer?.cancel();
    _cleanupSocketOnly();
    await _cleanupOnlineOnly();
    _localManager?.dispose();
    _localManager = null;

    final cleanCode = roomCode.trim().toUpperCase();
    _roomCode = cleanCode;
    _wsUrl = 'supabase://$cleanCode';
    _nickname = nickname;
    _avatarId = avatarId;
    _sessionToken = existingSessionToken;
    _closedReason = null;
    _lastError = null;
    _roomState = null;
    _matchView = null;
    _connectionState = ClientConnectionState.connecting;
    notifyListeners();

    try {
      final rand = Random.secure();
      final guestConnId =
          'g_${DateTime.now().millisecondsSinceEpoch}_${1000 + rand.nextInt(9000)}';
      final relay = SupabaseRelay(
        roomCode: cleanCode,
        localId: guestConnId,
        channelFactory: channelFactory,
      );
      await relay.connect(overrideWsUri: overrideWsUri);

      _onlineGuestRelay = relay;
      _onlineGuestSub = relay.onWireMessage.listen((packet) {
        _onRawMessage(packet.msg.encode());
      });
      _onlineConnSub = relay.onConnectionChanged.listen((connected) {
        if (!connected && !_manualDisconnect) {
          _connectionState = ClientConnectionState.reconnecting;
          notifyListeners();
        }
      });

      _connectionState = ClientConnectionState.connected;
      relay.sendWire(
        'host',
        WireMessage(MsgType.joinRoom, {
          'roomCode': cleanCode,
          'nickname': nickname,
          'avatarId': avatarId,
          'clientType': kIsWeb ? 'web' : 'native',
          if (existingSessionToken != null) 'sessionToken': existingSessionToken,
        }),
      );
      notifyListeners();
    } catch (e) {
      _lastError = e.toString();
      _connectionState = ClientConnectionState.disconnected;
      notifyListeners();
    }
  }

  /// Connects and joins a room. Optionally pass [existingSessionToken] to reconnect.
  Future<void> connectAndJoin({
    required String wsUrl,
    required String roomCode,
    required String nickname,
    required String avatarId,
    String? existingSessionToken,
  }) async {
    _manualDisconnect = false;
    _closedReason = null;
    _lastError = null;
    _wsUrl = wsUrl;
    _roomCode = roomCode.trim().toUpperCase();
    _nickname = nickname.trim();
    _avatarId = avatarId;
    if (existingSessionToken != null && existingSessionToken.isNotEmpty) {
      _sessionToken = existingSessionToken;
    }
    _reconnectAttempts = 0;
    await _openSocket(isReconnect: false);
  }

  Future<void> _openSocket({required bool isReconnect}) async {
    _cleanupSocketOnly();
    _connectionState = isReconnect
        ? ClientConnectionState.reconnecting
        : ClientConnectionState.connecting;
    notifyListeners();

    try {
      final uri = Uri.parse(_wsUrl!);
      final channel = WebSocketChannel.connect(uri);
      await channel.ready;
      _channel = channel;
      _connectionState = ClientConnectionState.connected;
      _reconnectAttempts = 0;
      _lastError = null;
      notifyListeners();

      _sub = channel.stream.listen(
        _onRawMessage,
        onDone: _onSocketClosed,
        onError: (_) => _onSocketClosed(),
        cancelOnError: true,
      );

      // Send join/rejoin immediately
      _send(
        WireMessage(MsgType.joinRoom, {
          'roomCode': _roomCode,
          'nickname': _nickname,
          'avatarId': _avatarId,
          if (_sessionToken != null) 'sessionToken': _sessionToken,
          'clientType': kIsWeb ? 'web' : 'native',
        }),
      );

      _heartbeatTimer?.cancel();
      _heartbeatTimer = Timer.periodic(
        const Duration(seconds: 10),
        (_) => _send(const WireMessage(MsgType.ping)),
      );
    } catch (e) {
      _lastError = 'Could not connect to $_wsUrl. Check Wi-Fi / hotspot.';
      if (!_manualDisconnect && _sessionToken != null) {
        _scheduleReconnect();
      } else {
        _connectionState = ClientConnectionState.disconnected;
        notifyListeners();
      }
    }
  }

  void _onRawMessage(dynamic raw) {
    if (raw is! String) return;
    try {
      final msg = WireMessage.decode(raw);
      switch (msg.type) {
        case MsgType.pong:
          return;
        case MsgType.joinAccepted:
          _playerId = msg.payload['playerId'] as String?;
          _sessionToken = msg.payload['sessionToken'] as String?;
          if (msg.payload['roomState'] != null) {
            _roomState = RoomStateSnapshot.fromJson(
              msg.payload['roomState'] as Map<String, dynamic>,
            );
          }
          if (msg.payload['matchView'] != null) {
            _matchView = PlayerMatchView.fromJson(
              msg.payload['matchView'] as Map<String, dynamic>,
            );
          }
          _lastError = null;
          notifyListeners();
        case MsgType.joinRejected:
          _lastError = (msg.payload['message'] as String?) ?? 'Join rejected.';
          _manualDisconnect = true;
          _cleanupSocketOnly();
          _connectionState = ClientConnectionState.disconnected;
          notifyListeners();
        case MsgType.roomState:
          _roomState = RoomStateSnapshot.fromJson(msg.payload);
          notifyListeners();
        case MsgType.matchState:
          final nextView = PlayerMatchView.fromJson(msg.payload);
          _matchView = nextView;
          for (final ev in nextView.lastEvents) {
            final key = ev.eventId.isNotEmpty
                ? ev.eventId
                : '${nextView.matchId}_${ev.sequence}_${ev.type.name}';
            if (_emittedEventIds.add(key) && !_eventController.isClosed) {
              _eventController.add(ev);
            }
          }
          notifyListeners();
        case MsgType.actionRejected:
          _lastError =
              (msg.payload['message'] as String?) ?? 'Action rejected.';
          notifyListeners();
        case MsgType.emoteBroadcast:
          final pid = msg.payload['playerId'] as String?;
          if (pid != null) {
            final ts = (msg.payload['timestamp'] as int?) ??
                DateTime.now().millisecondsSinceEpoch;
            _activeEmotes[pid] = ActiveEmote(
              playerId: pid,
              timestamp: ts,
              emoteId: msg.payload['emoteId'] as String?,
              text: msg.payload['text'] as String?,
            );
            notifyListeners();
            Future<void>.delayed(const Duration(seconds: 3), () {
              if (_activeEmotes[pid]?.timestamp == ts) {
                _activeEmotes.remove(pid);
                notifyListeners();
              }
            });
          }
        case MsgType.roomClosed:
          _closedReason =
              (msg.payload['reason'] as String?) ?? 'Room closed by host.';
          _manualDisconnect = true;
          _cleanupSocketOnly();
          _connectionState = ClientConnectionState.disconnected;
          notifyListeners();
        default:
          break;
      }
    } catch (_) {}
  }

  void _onSocketClosed() {
    _cleanupSocketOnly();
    if (_manualDisconnect) {
      _connectionState = ClientConnectionState.disconnected;
      notifyListeners();
      return;
    }
    _scheduleReconnect();
  }

  void _scheduleReconnect() {
    _reconnectTimer?.cancel();
    _reconnectAttempts++;
    final delaySec = _reconnectAttempts <= 3 ? 2 : (_reconnectAttempts <= 8 ? 4 : 6);
    _connectionState = ClientConnectionState.reconnecting;
    notifyListeners();
    _reconnectTimer = Timer(Duration(seconds: delaySec), () {
      if (!_manualDisconnect && _wsUrl != null) {
        _openSocket(isReconnect: true);
      }
    });
  }

  void _send(WireMessage msg) {
    final local = _localManager;
    if (local != null) {
      local.handleMessage(_localConnId, msg);
      return;
    }
    final onlineHost = _onlineHostRelay;
    if (onlineHost != null) {
      onlineHost.handleHostLocalMessage(msg);
      return;
    }
    final onlineGuest = _onlineGuestRelay;
    if (onlineGuest != null) {
      onlineGuest.sendWire('host', msg);
      return;
    }
    final ch = _channel;
    if (ch == null || _connectionState != ClientConnectionState.connected) return;
    try {
      ch.sink.add(msg.encode());
    } catch (_) {}
  }

  // --- Gameplay & Lobby Commands ---

  void setReady(bool ready) =>
      _send(WireMessage(MsgType.setReady, {'ready': ready}));

  void updateConfig(RuleConfig config) =>
      _send(WireMessage(MsgType.updateConfig, config.toJson()));

  void toggleLock(bool locked) =>
      _send(WireMessage(MsgType.toggleLock, {'locked': locked}));

  void kickPlayer(String targetPlayerId) =>
      _send(WireMessage(MsgType.kickPlayer, {'targetPlayerId': targetPlayerId}));

  void addBot(BotDifficulty difficulty) =>
      _send(WireMessage(MsgType.addBot, {'difficulty': difficulty.name}));

  void removeBot(String botPlayerId) =>
      _send(WireMessage(MsgType.removeBot, {'botPlayerId': botPlayerId}));

  void reorderSeat(String targetPlayerId, int newIndex) =>
      _send(WireMessage(MsgType.reorderSeat, {
        'playerId': targetPlayerId,
        'newIndex': newIndex,
      }));

  void startMatch() => _send(const WireMessage(MsgType.startMatch));

  void startRematch() => _send(const WireMessage(MsgType.startRematch));

  void togglePause() => _send(const WireMessage(MsgType.pauseToggle));

  void requestResync() => _send(const WireMessage(MsgType.requestResync));

  void playCard(String cardId) {
    _actionCounter++;
    final actionId =
        '${_playerId ?? "p"}_${_matchView?.turnId ?? 0}_$_actionCounter';
    _send(WireMessage(MsgType.playCard, {
      'cardId': cardId,
      'actionId': actionId,
    }));
  }

  void selectManualCard(String selectionId, int slotIndex) {
    _actionCounter++;
    final actionId =
        '${_playerId ?? "p"}_sel_${slotIndex}_$_actionCounter';
    _send(WireMessage(MsgType.selectManualCard, {
      'selectionId': selectionId,
      'slotIndex': slotIndex,
      'actionId': actionId,
    }));
  }

  void requestCardFrom(String targetPlayerId) {
    _send(WireMessage(MsgType.requestCard, {
      'targetPlayerId': targetPlayerId,
    }));
  }

  void respondToCardRequest(String requestId, {required bool accept}) {
    _send(WireMessage(MsgType.respondCardRequest, {
      'requestId': requestId,
      'accept': accept,
    }));
  }

  void sendEmote({String? emoteId, String? text}) =>
      _send(WireMessage(MsgType.sendEmote, {
        if (emoteId != null) 'emoteId': emoteId,
        if (text != null) 'text': text,
      }));

  void clearError() {
    _lastError = null;
    notifyListeners();
  }

  Future<void> leaveAndDisconnect() async {
    _manualDisconnect = true;
    if (_localManager != null) {
      _localManager!.dispose();
      _localManager = null;
    } else if (_onlineHostRelay != null) {
      await _cleanupOnlineOnly();
    } else if (_onlineGuestRelay != null) {
      _send(const WireMessage(MsgType.leaveRoom));
      await _cleanupOnlineOnly();
    } else {
      _send(const WireMessage(MsgType.leaveRoom));
    }
    _reconnectTimer?.cancel();
    _cleanupSocketOnly();
    _roomState = null;
    _matchView = null;
    _playerId = null;
    _sessionToken = null;
    _connectionState = ClientConnectionState.disconnected;
    notifyListeners();
  }

  Future<void> _cleanupOnlineOnly() async {
    await _onlineGuestSub?.cancel();
    _onlineGuestSub = null;
    await _onlineConnSub?.cancel();
    _onlineConnSub = null;
    await _onlineGuestRelay?.dispose();
    _onlineGuestRelay = null;
    await _onlineHostRelay?.stop();
    _onlineHostRelay = null;
  }

  void _cleanupSocketOnly() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    _sub?.cancel();
    _sub = null;
    try {
      _channel?.sink.close();
    } catch (_) {}
    _channel = null;
  }

  @override
  void dispose() {
    _manualDisconnect = true;
    _reconnectTimer?.cancel();
    _localManager?.dispose();
    _localManager = null;
    unawaited(_cleanupOnlineOnly());
    _cleanupSocketOnly();
    _eventController.close();
    super.dispose();
  }
}
