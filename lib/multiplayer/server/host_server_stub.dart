import '../../game_engine/game_engine.dart';
import 'room_session_manager.dart';

/// Platform-agnostic interface for the embedded host HTTP + WebSocket server.
abstract class HostServer {
  bool get isSupported;
  bool get isRunning;
  String? get roomCode;
  String? get hostIp;
  List<String> get availableIps;
  int? get port;
  String? get joinUrl;
  String? get localWsUrl;
  RoomSessionManager? get sessionManager;

  Future<void> start({
    required RuleConfig initialConfig,
    String? preferredRoomCode,
    int preferredPort = 8080,
    Map<String, dynamic>? restoreSnapshot,
    SnapshotCallback? onSnapshotChanged,
    Duration? normalTrickDisplayDuration,
    Duration? thullaDisplayDuration,
    Duration? trickCollectDuration,
  });

  Future<void> stop({String reason = 'Host closed the room.'});
}

HostServer createHostServer() => StubHostServer();

class StubHostServer implements HostServer {
  @override
  bool get isSupported => false;

  @override
  bool get isRunning => false;

  @override
  String? get roomCode => null;

  @override
  String? get hostIp => null;

  @override
  List<String> get availableIps => const [];

  @override
  int? get port => null;

  @override
  String? get joinUrl => null;

  @override
  String? get localWsUrl => null;

  @override
  RoomSessionManager? get sessionManager => null;

  @override
  Future<void> start({
    required RuleConfig initialConfig,
    String? preferredRoomCode,
    int preferredPort = 8080,
    Map<String, dynamic>? restoreSnapshot,
    SnapshotCallback? onSnapshotChanged,
    Duration? normalTrickDisplayDuration,
    Duration? thullaDisplayDuration,
    Duration? trickCollectDuration,
  }) async {
    throw UnsupportedError('Hosting a LAN server is only supported on native apps.');
  }

  @override
  Future<void> stop({String reason = 'Host closed the room.'}) async {}
}
