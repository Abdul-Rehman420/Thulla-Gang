import 'dart:convert';

import '../../game_engine/game_engine.dart';

class LobbyPlayerInfo {
  const LobbyPlayerInfo({
    required this.id,
    required this.seatIndex,
    required this.name,
    required this.avatarId,
    required this.isHost,
    required this.isReady,
    required this.connected,
    required this.clientType,
    this.isBot = false,
    this.botDifficulty,
  });

  final String id;
  final int seatIndex;
  final String name;
  final String avatarId;
  final bool isHost;
  final bool isReady;
  final bool connected;
  final String clientType; // 'native' | 'web' | 'bot'
  final bool isBot;
  final BotDifficulty? botDifficulty;

  LobbyPlayerInfo copyWith({
    int? seatIndex,
    String? name,
    String? avatarId,
    bool? isHost,
    bool? isReady,
    bool? connected,
    String? clientType,
    bool? isBot,
    BotDifficulty? botDifficulty,
  }) =>
      LobbyPlayerInfo(
        id: id,
        seatIndex: seatIndex ?? this.seatIndex,
        name: name ?? this.name,
        avatarId: avatarId ?? this.avatarId,
        isHost: isHost ?? this.isHost,
        isReady: isReady ?? this.isReady,
        connected: connected ?? this.connected,
        clientType: clientType ?? this.clientType,
        isBot: isBot ?? this.isBot,
        botDifficulty: botDifficulty ?? this.botDifficulty,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'seatIndex': seatIndex,
        'name': name,
        'avatarId': avatarId,
        'isHost': isHost,
        'isReady': isReady,
        'connected': connected,
        'clientType': clientType,
        'isBot': isBot,
        if (botDifficulty != null) 'botDifficulty': botDifficulty!.name,
      };

  factory LobbyPlayerInfo.fromJson(Map<String, dynamic> json) =>
      LobbyPlayerInfo(
        id: json['id'] as String,
        seatIndex: json['seatIndex'] as int,
        name: json['name'] as String,
        avatarId: json['avatarId'] as String,
        isHost: (json['isHost'] as bool?) ?? false,
        isReady: (json['isReady'] as bool?) ?? false,
        connected: (json['connected'] as bool?) ?? true,
        clientType: (json['clientType'] as String?) ?? 'native',
        isBot: (json['isBot'] as bool?) ?? false,
        botDifficulty: json['botDifficulty'] != null
            ? BotDifficulty.fromName(json['botDifficulty'] as String)
            : null,
      );
}

class SessionPlayerScore {
  const SessionPlayerScore({
    required this.playerId,
    required this.name,
    required this.avatarId,
    this.matchesPlayed = 0,
    this.wins = 0,
    this.bhabhis = 0,
    this.thullasGiven = 0,
  });

  final String playerId;
  final String name;
  final String avatarId;
  final int matchesPlayed;
  final int wins;
  final int bhabhis;
  final int thullasGiven;

  SessionPlayerScore copyWith({
    String? name,
    String? avatarId,
    int? matchesPlayed,
    int? wins,
    int? bhabhis,
    int? thullasGiven,
  }) =>
      SessionPlayerScore(
        playerId: playerId,
        name: name ?? this.name,
        avatarId: avatarId ?? this.avatarId,
        matchesPlayed: matchesPlayed ?? this.matchesPlayed,
        wins: wins ?? this.wins,
        bhabhis: bhabhis ?? this.bhabhis,
        thullasGiven: thullasGiven ?? this.thullasGiven,
      );

  Map<String, dynamic> toJson() => {
        'playerId': playerId,
        'name': name,
        'avatarId': avatarId,
        'matchesPlayed': matchesPlayed,
        'wins': wins,
        'bhabhis': bhabhis,
        'thullasGiven': thullasGiven,
      };

  factory SessionPlayerScore.fromJson(Map<String, dynamic> json) =>
      SessionPlayerScore(
        playerId: json['playerId'] as String,
        name: (json['name'] as String?) ?? 'Player',
        avatarId: (json['avatarId'] as String?) ?? 'avatar_01',
        matchesPlayed: (json['matchesPlayed'] as int?) ?? 0,
        wins: (json['wins'] as int?) ?? 0,
        bhabhis: (json['bhabhis'] as int?) ?? 0,
        thullasGiven: (json['thullasGiven'] as int?) ?? 0,
      );
}

class RoomStateSnapshot {
  const RoomStateSnapshot({
    required this.roomCode,
    required this.joinUrl,
    required this.phase,
    required this.config,
    required this.players,
    required this.isLocked,
    required this.matchNumber,
    this.sessionScores = const [],
  });

  final String roomCode;
  final String joinUrl;
  final GamePhase phase;
  final RuleConfig config;
  final List<LobbyPlayerInfo> players;
  final bool isLocked;
  final int matchNumber;
  final List<SessionPlayerScore> sessionScores;

  Map<String, dynamic> toJson() => {
        'roomCode': roomCode,
        'joinUrl': joinUrl,
        'phase': phase.name,
        'config': config.toJson(),
        'players': players.map((p) => p.toJson()).toList(),
        'isLocked': isLocked,
        'matchNumber': matchNumber,
        'sessionScores': sessionScores.map((s) => s.toJson()).toList(),
      };

  factory RoomStateSnapshot.fromJson(Map<String, dynamic> json) =>
      RoomStateSnapshot(
        roomCode: json['roomCode'] as String,
        joinUrl: (json['joinUrl'] as String?) ?? '',
        phase: GamePhase.fromName(json['phase'] as String),
        config: RuleConfig.fromJson(json['config'] as Map<String, dynamic>),
        players: (json['players'] as List<dynamic>)
            .map((e) => LobbyPlayerInfo.fromJson(e as Map<String, dynamic>))
            .toList(),
        isLocked: (json['isLocked'] as bool?) ?? false,
        matchNumber: (json['matchNumber'] as int?) ?? 0,
        sessionScores: (json['sessionScores'] as List<dynamic>? ?? const [])
            .map((e) => SessionPlayerScore.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class DiscoveredRoom {
  const DiscoveredRoom({
    required this.roomCode,
    required this.hostName,
    required this.ip,
    required this.port,
    required this.playerCount,
    required this.maxPlayers,
    required this.inProgress,
    required this.lastSeenMs,
  });

  final String roomCode;
  final String hostName;
  final String ip;
  final int port;
  final int playerCount;
  final int maxPlayers;
  final bool inProgress;
  final int lastSeenMs;

  String get wsUrl => 'ws://$ip:$port/ws';
  String get joinUrl => 'http://$ip:$port/join?room=$roomCode';

  Map<String, dynamic> toJson() => {
        'roomCode': roomCode,
        'hostName': hostName,
        'ip': ip,
        'port': port,
        'playerCount': playerCount,
        'maxPlayers': maxPlayers,
        'inProgress': inProgress,
      };

  factory DiscoveredRoom.fromJson(Map<String, dynamic> json, int nowMs) =>
      DiscoveredRoom(
        roomCode: json['roomCode'] as String,
        hostName: (json['hostName'] as String?) ?? 'Host',
        ip: json['ip'] as String,
        port: json['port'] as int,
        playerCount: (json['playerCount'] as int?) ?? 1,
        maxPlayers: (json['maxPlayers'] as int?) ?? 4,
        inProgress: (json['inProgress'] as bool?) ?? false,
        lastSeenMs: nowMs,
      );
}

class WireMessage {
  const WireMessage(this.type, [this.payload = const {}]);

  final String type;
  final Map<String, dynamic> payload;

  String encode() => jsonEncode({'type': type, 'payload': payload});

  static WireMessage decode(String raw) {
    final map = jsonDecode(raw) as Map<String, dynamic>;
    return WireMessage(
      map['type'] as String,
      (map['payload'] as Map<String, dynamic>?) ?? const {},
    );
  }
}

class MsgType {
  static const joinRoom = 'join_room';
  static const joinAccepted = 'join_accepted';
  static const joinRejected = 'join_rejected';
  static const roomState = 'room_state';
  static const setReady = 'set_ready';
  static const updateConfig = 'update_config';
  static const kickPlayer = 'kick_player';
  static const addBot = 'add_bot';
  static const removeBot = 'remove_bot';
  static const reorderSeat = 'reorder_seat';
  static const toggleLock = 'toggle_lock';
  static const startMatch = 'start_match';
  static const startRematch = 'start_rematch';
  static const playCard = 'play_card';
  static const selectManualCard = 'select_manual_card';
  static const requestCard = 'request_card';
  static const respondCardRequest = 'respond_card_request';
  static const matchState = 'match_state';
  static const actionRejected = 'action_rejected';
  static const sendEmote = 'send_emote';
  static const emoteBroadcast = 'emote_broadcast';
  static const requestResync = 'request_resync';
  static const leaveRoom = 'leave_room';
  static const roomClosed = 'room_closed';
  static const pauseToggle = 'pause_toggle';
  static const ping = 'ping';
  static const pong = 'pong';
}
