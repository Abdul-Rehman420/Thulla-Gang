import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/web_socket_channel.dart';

import '../protocol/messages.dart';
import 'supabase_config.dart';

typedef RelayChannelFactory = WebSocketChannel Function(Uri uri);

/// Lightweight, pure-Dart Supabase Realtime Broadcast client over WebSocket.
///
/// Works identically on Android, Windows, iOS Safari, Android Chrome, and Desktop Web
/// using only `web_socket_channel` (zero extra native SDKs required).
class SupabaseRelay {
  SupabaseRelay({
    required this.roomCode,
    required this.localId,
    this.channelFactory,
    this.heartbeatInterval = const Duration(seconds: 25),
  });

  final String roomCode;
  final String localId;
  final RelayChannelFactory? channelFactory;
  final Duration heartbeatInterval;

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _sub;
  Timer? _heartbeatTimer;
  int _refCounter = 0;
  bool _joined = false;
  bool _disposed = false;
  Completer<void>? _joinCompleter;

  final StreamController<({String from, WireMessage msg})> _msgCtrl =
      StreamController<({String from, WireMessage msg})>.broadcast();
  final StreamController<bool> _connCtrl = StreamController<bool>.broadcast();

  String get topic => 'realtime:thulla_room_${roomCode.trim().toUpperCase()}';
  bool get isJoined => _joined;
  Stream<({String from, WireMessage msg})> get onWireMessage => _msgCtrl.stream;
  Stream<bool> get onConnectionChanged => _connCtrl.stream;

  Future<void> connect({Uri? overrideWsUri}) async {
    if (_disposed) return;
    final wsUri = overrideWsUri ?? SupabaseOnlineConfig.buildRealtimeWsUri();
    if (wsUri == null) {
      throw StateError(
        'Online Mode is not configured yet. Add your free Supabase URL & Anon Key first.',
      );
    }

    await disconnect();
    _joinCompleter = Completer<void>();

    final factory = channelFactory ?? WebSocketChannel.connect;
    _channel = factory(wsUri);
    await _channel!.ready;

    _sub = _channel!.stream.listen(
      _handleFrame,
      onError: (_) => _handleSocketClosed(),
      onDone: _handleSocketClosed,
    );

    // Join the Supabase Realtime Broadcast channel
    _sendPhoenixFrame(
      topic: topic,
      event: 'phx_join',
      payload: const {
        'config': {
          'broadcast': {'self': false, 'ack': false},
          'presence': {'key': ''},
        },
      },
    );

    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(heartbeatInterval, (_) {
      _sendPhoenixFrame(
        topic: 'phoenix',
        event: 'heartbeat',
        payload: const {},
      );
    });

    // Wait up to 8 seconds for phx_reply ok
    await _joinCompleter!.future.timeout(
      const Duration(seconds: 8),
      onTimeout: () {
        throw TimeoutException(
          'Timed out connecting to Online Relay. Check your internet connection.',
        );
      },
    );
  }

  /// Sends a [WireMessage] to [targetId] ('host' or a specific guest connId).
  void sendWire(String targetId, WireMessage msg) {
    if (!_joined || _channel == null) return;
    _sendPhoenixFrame(
      topic: topic,
      event: 'broadcast',
      payload: {
        'type': 'broadcast',
        'event': 'wire',
        'payload': {
          'from': localId,
          'to': targetId,
          'wire': {
            'type': msg.type,
            'payload': msg.payload,
          },
        },
      },
    );
  }

  void _sendPhoenixFrame({
    required String topic,
    required String event,
    required Map<String, dynamic> payload,
  }) {
    if (_channel == null) return;
    _refCounter++;
    try {
      _channel!.sink.add(
        jsonEncode({
          'topic': topic,
          'event': event,
          'payload': payload,
          'ref': '$_refCounter',
        }),
      );
    } catch (_) {}
  }

  void _handleFrame(dynamic raw) {
    if (_disposed) return;
    try {
      final map = jsonDecode(raw.toString()) as Map<String, dynamic>;
      final frameTopic = map['topic'] as String?;
      final event = map['event'] as String?;
      final payload = map['payload'];

      if (frameTopic == topic && event == 'phx_reply') {
        final status = (payload is Map<String, dynamic>)
            ? payload['status'] as String?
            : null;
        if (status == 'ok') {
          _joined = true;
          if (!_connCtrl.isClosed) _connCtrl.add(true);
          if (_joinCompleter != null && !_joinCompleter!.isCompleted) {
            _joinCompleter!.complete();
          }
        } else {
          if (_joinCompleter != null && !_joinCompleter!.isCompleted) {
            _joinCompleter!.completeError(
              StateError('Supabase channel join failed: $payload'),
            );
          }
        }
        return;
      }

      if (frameTopic == topic && event == 'broadcast' && payload is Map<String, dynamic>) {
        final inner = payload['payload'];
        if (inner is! Map<String, dynamic>) return;
        final to = inner['to'] as String?;
        final from = inner['from'] as String?;
        if (from == null || from == localId) return;
        if (to != localId && to != '*') return;

        final wireMap = inner['wire'];
        if (wireMap is! Map<String, dynamic>) return;
        final wireType = wireMap['type'] as String?;
        if (wireType == null) return;
        final wirePayload =
            (wireMap['payload'] as Map<String, dynamic>?) ?? const {};
        if (!_msgCtrl.isClosed) {
          _msgCtrl.add((
            from: from,
            msg: WireMessage(wireType, wirePayload),
          ));
        }
      }
    } catch (_) {}
  }

  void _handleSocketClosed() {
    _joined = false;
    _heartbeatTimer?.cancel();
    if (!_connCtrl.isClosed) _connCtrl.add(false);
    if (_joinCompleter != null && !_joinCompleter!.isCompleted) {
      _joinCompleter!.completeError(
        StateError('Online relay connection closed before joining.'),
      );
    }
  }

  Future<void> disconnect() async {
    _joined = false;
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    await _sub?.cancel();
    _sub = null;
    try {
      await _channel?.sink.close();
    } catch (_) {}
    _channel = null;
  }

  Future<void> dispose() async {
    _disposed = true;
    await disconnect();
    await _msgCtrl.close();
    await _connCtrl.close();
  }
}
