import 'dart:async';
import 'dart:math';

import '../../game_engine/game_engine.dart';
import '../protocol/messages.dart';
import '../server/room_session_manager.dart';
import 'supabase_config.dart';
import 'supabase_relay.dart';

/// Host-authoritative Online Room server that runs right on the Host's phone
/// (or browser!) and relays guest traffic through [SupabaseRelay].
class OnlineHostRelay {
  OnlineHostRelay({
    this.channelFactory,
    Random? random,
  }) : _rng = random ?? Random.secure();

  final RelayChannelFactory? channelFactory;
  final Random _rng;

  static const String hostLocalConnId = 'online_host_local';

  SupabaseRelay? _relay;
  RoomSessionManager? _manager;
  StreamSubscription<({String from, WireMessage msg})>? _sub;
  void Function(WireMessage msg)? _onHostLocalMessage;

  bool get isRunning => _relay != null && _manager != null;
  String? get roomCode => _manager?.roomCode;
  String? get inviteUrl =>
      roomCode == null ? null : SupabaseOnlineConfig.buildOnlineInviteUrl(roomCode!);
  RoomSessionManager? get manager => _manager;

  Future<void> start({
    required RuleConfig initialConfig,
    required void Function(WireMessage msg) onHostLocalMessage,
    SnapshotCallback? onSnapshotChanged,
    String? customRoomCode,
    Uri? overrideWsUri,
  }) async {
    await stop();
    _onHostLocalMessage = onHostLocalMessage;

    final code =
        (customRoomCode ?? RoomSessionManager.generateRoomCode(_rng)).toUpperCase();
    final joinUrl = SupabaseOnlineConfig.buildOnlineInviteUrl(code);

    final relay = SupabaseRelay(
      roomCode: code,
      localId: 'host',
      channelFactory: channelFactory,
    );
    await relay.connect(overrideWsUri: overrideWsUri);

    final mgr = RoomSessionManager(
      roomCode: code,
      joinUrl: joinUrl,
      initialConfig: initialConfig,
      onSnapshotChanged: onSnapshotChanged,
      random: _rng,
      sendToConnection: (connId, msg) {
        if (connId == hostLocalConnId) {
          _onHostLocalMessage?.call(msg);
        } else {
          relay.sendWire(connId, msg);
        }
      },
    );

    _relay = relay;
    _manager = mgr;

    _sub = relay.onWireMessage.listen((packet) {
      _manager?.handleMessage(packet.from, packet.msg);
    });
  }

  /// Sends a message directly from the Host's own UI/GameClient into the authoritative engine.
  void handleHostLocalMessage(WireMessage msg) {
    _manager?.handleMessage(hostLocalConnId, msg);
  }

  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
    _manager?.closeRoom('The host closed the online room.');
    _manager?.dispose();
    _manager = null;
    await _relay?.dispose();
    _relay = null;
    _onHostLocalMessage = null;
  }
}
