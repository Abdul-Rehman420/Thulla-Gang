import 'dart:async';

import '../protocol/messages.dart';

abstract class LanDiscovery {
  Stream<List<DiscoveredRoom>> get roomsStream;
  Future<void> startListening();
  Future<void> stopListening();

  /// On Flutter Web, returns the same-origin WebSocket URL (ws://host:port/ws).
  String? get sameOriginWsUrl;

  /// On Flutter Web, returns `?room=CODE` query param if opened from QR/link.
  String? get initialRoomCodeFromUrl;
}

LanDiscovery createLanDiscovery() => WebLanDiscovery();

class WebLanDiscovery implements LanDiscovery {
  final _controller = StreamController<List<DiscoveredRoom>>.broadcast();

  @override
  Stream<List<DiscoveredRoom>> get roomsStream => _controller.stream;

  @override
  Future<void> startListening() async {
    _controller.add(const []);
  }

  @override
  Future<void> stopListening() async {}

  @override
  String? get sameOriginWsUrl {
    final base = Uri.base;
    if (base.host.isEmpty) return null;
    // Static hosts like GitHub Pages do not provide a /ws WebSocket endpoint.
    if (base.host.toLowerCase().endsWith('.github.io')) return null;
    final scheme = base.scheme == 'https' ? 'wss' : 'ws';
    final portPart = base.hasPort ? ':${base.port}' : '';
    return '$scheme://${base.host}$portPart/ws';
  }

  @override
  String? get initialRoomCodeFromUrl {
    final code = Uri.base.queryParameters['room'];
    return (code != null && code.trim().isNotEmpty)
        ? code.trim().toUpperCase()
        : null;
  }
}
