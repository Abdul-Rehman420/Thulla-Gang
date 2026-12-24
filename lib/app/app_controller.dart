import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../game_engine/game_engine.dart';
import '../multiplayer/multiplayer.dart';
import '../services/audio_service.dart';
import '../services/storage_service.dart';

/// Central application coordinator combining Storage, Audio, HostServer, LanDiscovery, and GameClient.
class AppController extends ChangeNotifier {
  AppController()
      : storage = StorageService(),
        hostServer = createHostServer(),
        lanDiscovery = createLanDiscovery(),
        client = GameClient() {
    audio = AudioService(storage);
    client.addListener(_onClientChanged);
    storage.addListener(_onStorageChanged);
    _eventSub = client.matchEvents.listen(_onMatchEvent);
  }

  final StorageService storage;
  late final AudioService audio;
  final HostServer hostServer;
  final LanDiscovery lanDiscovery;
  final GameClient client;

  StreamSubscription<MatchEvent>? _eventSub;
  String? _lastRecordedMatchId;
  bool _initialized = false;

  bool get initialized => _initialized;
  bool get isHostingSupported => hostServer.isSupported;
  bool get isHosting => hostServer.isRunning || client.isHostingOnline;
  bool get isOnlineMode => client.isOnlineMode;

  Future<void> init() async {
    if (_initialized) return;
    await storage.init();
    if (storage.settings.supabaseUrl.isNotEmpty &&
        storage.settings.supabaseAnonKey.isNotEmpty) {
      SupabaseOnlineConfig.configure(
        url: storage.settings.supabaseUrl,
        anonKey: storage.settings.supabaseAnonKey,
      );
    }
    _initialized = true;
    notifyListeners();
  }

  /// Starts a local offline match against 1–6 AI bots (works on Android and Web).
  void startOfflineBotMatch({
    required RuleConfig config,
    required BotDifficulty difficulty,
  }) {
    client.startLocalBotMatch(
      config: config,
      nickname: storage.profile.nickname,
      avatarId: storage.profile.avatarId,
      difficulty: difficulty,
    );
    notifyListeners();
  }

  /// Host creates a LAN room, starts embedded HTTP + WS server, and joins as seat 0.
  Future<void> createAndHostRoom({
    required RuleConfig config,
    Map<String, dynamic>? restoreSnapshot,
  }) async {
    await hostServer.start(
      initialConfig: config,
      restoreSnapshot: restoreSnapshot,
      onSnapshotChanged: (snap) {
        storage.saveHostSnapshot(snap);
      },
    );
    try {
      await WakelockPlus.enable();
    } catch (_) {}

    final wsUrl = hostServer.localWsUrl!;
    final code = hostServer.roomCode!;
    final existingToken = _extractHostTokenFromSnapshot(restoreSnapshot);

    await client.connectAndJoin(
      wsUrl: wsUrl,
      roomCode: code,
      nickname: storage.profile.nickname,
      avatarId: storage.profile.avatarId,
      existingSessionToken: existingToken,
    );
    notifyListeners();
  }

  String? _extractHostTokenFromSnapshot(Map<String, dynamic>? snap) {
    if (snap == null) return null;
    final sessions = snap['sessions'] as List<dynamic>?;
    if (sessions == null || sessions.isEmpty) return null;
    return (sessions.first as Map<String, dynamic>)['sessionToken'] as String?;
  }

  /// Host creates an Online Friends room (Different Wi-Fi / 4G / 5G via Supabase Realtime).
  Future<void> createAndHostOnlineRoom({
    required RuleConfig config,
  }) async {
    await client.hostOnlineRoom(
      config: config,
      nickname: storage.profile.nickname,
      avatarId: storage.profile.avatarId,
    );
    try {
      await WakelockPlus.enable();
    } catch (_) {}
    notifyListeners();
  }

  /// Guest joins an Online Friends room by 6-character code (works across any Wi-Fi/4G/5G).
  Future<void> joinOnlineRoom({
    required String roomCode,
    String? existingSessionToken,
  }) async {
    await client.joinOnlineRoom(
      roomCode: roomCode,
      nickname: storage.profile.nickname,
      avatarId: storage.profile.avatarId,
      existingSessionToken: existingSessionToken,
    );
    notifyListeners();
  }

  /// Guest joins a LAN room via discovered room, QR URL, or manual IP/code.
  Future<void> joinRoom({
    required String wsUrl,
    required String roomCode,
    String? existingSessionToken,
  }) async {
    await client.connectAndJoin(
      wsUrl: wsUrl,
      roomCode: roomCode,
      nickname: storage.profile.nickname,
      avatarId: storage.profile.avatarId,
      existingSessionToken: existingSessionToken,
    );
    notifyListeners();
  }

  /// Parses an Online Friends QR URL like https://abdul-rehman420.github.io/Thulla-Gang/?online=TH4827
  static String? parseOnlineRoomCode(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final normalized = trimmed.contains('://') ? trimmed : 'https://$trimmed';
    final uri = Uri.tryParse(normalized);
    if (uri == null || uri.host.isEmpty) return null;
    final onlineCode = (uri.queryParameters['online'] ?? '').trim().toUpperCase();
    return onlineCode.isNotEmpty ? onlineCode : null;
  }

  /// Parses a scanned QR URL or manually pasted URL like http://192.168.43.1:8080/join?room=TH4827
  static ({String wsUrl, String roomCode})? parseJoinUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final normalized = trimmed.contains('://') ? trimmed : 'http://$trimmed';
    final uri = Uri.tryParse(normalized);
    if (uri == null || uri.host.isEmpty) return null;
    // Static GitHub Pages URLs cannot host a LAN WebSocket endpoint.
    if (uri.host.toLowerCase().endsWith('.github.io')) return null;
    final code = (uri.queryParameters['room'] ?? '').trim().toUpperCase();
    final isSecure = uri.scheme == 'https' || uri.scheme == 'wss';
    final scheme = isSecure ? 'wss' : 'ws';
    final port = uri.hasPort ? uri.port : (isSecure ? 443 : 8080);
    return (
      wsUrl: '$scheme://${uri.host}:$port/ws',
      roomCode: code,
    );
  }

  /// Leave current room (and stop embedded server if hosting).
  Future<void> leaveRoom() async {
    await client.leaveAndDisconnect();
    if (hostServer.isRunning) {
      await hostServer.stop();
      await storage.saveHostSnapshot(null);
      try {
        await WakelockPlus.disable();
      } catch (_) {}
    }
    await storage.saveSession(null);
    notifyListeners();
  }

  void _onClientChanged() {
    // Persist session token for automatic browser refresh / reconnect recovery
    if (client.isConnected &&
        client.wsUrl != null &&
        client.roomCode != null &&
        client.sessionToken != null) {
      final cur = storage.savedSession;
      if (cur == null ||
          cur.sessionToken != client.sessionToken ||
          cur.roomCode != client.roomCode) {
        storage.saveSession(
          SavedSessionInfo(
            wsUrl: client.wsUrl!,
            roomCode: client.roomCode!,
            sessionToken: client.sessionToken!,
          ),
        );
      }
    }

    // Record completed match stats & history once
    final view = client.matchView;
    if (view != null &&
        view.phase == GamePhase.matchCompleted &&
        view.matchId != _lastRecordedMatchId) {
      _lastRecordedMatchId = view.matchId;
      storage.recordCompletedMatch(view);
      if (hostServer.isRunning) {
        storage.saveHostSnapshot(null);
      }
    }
    notifyListeners();
  }

  void _onStorageChanged() {
    audio.applySettings();
    notifyListeners();
  }

  void _onMatchEvent(MatchEvent ev) {
    switch (ev.type) {
      case MatchEventType.matchStarted:
        audio.playCardDeal();
        audio.playBgm('bgm_game.mp3');
      case MatchEventType.cardPlayed:
        audio.playCardPlay();
      case MatchEventType.cleanTrick:
        audio.playTrickClean();
      case MatchEventType.thullaTriggered:
        final evId = ev.eventId.isNotEmpty
            ? ev.eventId
            : '${client.matchView?.matchId ?? "m"}_thulla_${ev.sequence}';
        audio.announceThulla(eventId: evId);
      case MatchEventType.cardsPickedUp:
        audio.playCardPickup();
      case MatchEventType.playerSafe:
        audio.playTurnNotify();
      case MatchEventType.matchCompleted:
        if (ev.targetPlayerId == client.playerId) {
          audio.playBhabhiLaugh();
        } else {
          audio.playWin();
        }
      default:
        break;
    }
  }

  @override
  void dispose() {
    _eventSub?.cancel();
    client.removeListener(_onClientChanged);
    storage.removeListener(_onStorageChanged);
    client.dispose();
    hostServer.stop();
    lanDiscovery.stopListening();
    audio.dispose();
    super.dispose();
  }
}
