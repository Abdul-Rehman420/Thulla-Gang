import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../protocol/messages.dart';
import '../server/host_server_io.dart';
import 'lan_discovery_stub.dart';

LanDiscovery createLanDiscovery() => IoLanDiscovery();

class IoLanDiscovery implements LanDiscovery {
  final _controller = StreamController<List<DiscoveredRoom>>.broadcast();
  final Map<String, DiscoveredRoom> _rooms = {};
  RawDatagramSocket? _socket;
  Timer? _pruneTimer;

  @override
  Stream<List<DiscoveredRoom>> get roomsStream => _controller.stream;

  @override
  String? get sameOriginWsUrl => null;

  @override
  String? get initialRoomCodeFromUrl => null;

  @override
  Future<void> startListening() async {
    await stopListening();
    try {
      _socket = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        kLanDiscoveryPort,
        reuseAddress: true,
      );
      _socket!.broadcastEnabled = true;
      _socket!.listen((event) {
        if (event != RawSocketEvent.read) return;
        final dg = _socket?.receive();
        if (dg == null) return;
        try {
          final map =
              jsonDecode(utf8.decode(dg.data)) as Map<String, dynamic>;
          if (map['app'] != 'thulla_master') return;
          final now = DateTime.now().millisecondsSinceEpoch;
          // Use sender IP if beacon reported 127.0.0.1
          final ip = (map['ip'] as String?) ?? dg.address.address;
          map['ip'] = ip == '127.0.0.1' ? dg.address.address : ip;
          final room = DiscoveredRoom.fromJson(map, now);
          _rooms['${room.ip}:${room.port}:${room.roomCode}'] = room;
          _emit();
        } catch (_) {}
      });

      _pruneTimer = Timer.periodic(const Duration(seconds: 2), (_) {
        final cutoff = DateTime.now().millisecondsSinceEpoch - 5000;
        final before = _rooms.length;
        _rooms.removeWhere((_, r) => r.lastSeenMs < cutoff);
        if (_rooms.length != before) _emit();
      });
    } catch (_) {
      _emit();
    }
  }

  void _emit() {
    if (!_controller.isClosed) {
      _controller.add(_rooms.values.toList());
    }
  }

  @override
  Future<void> stopListening() async {
    _pruneTimer?.cancel();
    _pruneTimer = null;
    _socket?.close();
    _socket = null;
    _rooms.clear();
  }
}
