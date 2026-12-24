import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:thulla_master/game_engine/game_engine.dart';
import 'package:thulla_master/multiplayer/multiplayer.dart';
import 'package:web_socket_channel/io.dart';

/// In-memory mock Supabase Realtime Phoenix WebSocket server for offline testing.
class _MockPhoenixRelayServer {
  HttpServer? _http;
  final Map<String, List<WebSocket>> _topicSockets = {};

  Uri get wsUri => Uri.parse('ws://127.0.0.1:${_http!.port}/realtime/v1/websocket');

  Future<void> start() async {
    _http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _http!.listen((req) async {
      if (!WebSocketTransformer.isUpgradeRequest(req)) {
        req.response.statusCode = 404;
        await req.response.close();
        return;
      }
      final ws = await WebSocketTransformer.upgrade(req);
      final joinedTopics = <String>{};
      ws.listen(
        (raw) {
          final map = jsonDecode(raw.toString()) as Map<String, dynamic>;
          final topic = map['topic'] as String;
          final event = map['event'] as String;
          final ref = map['ref'];

          if (event == 'phx_join') {
            joinedTopics.add(topic);
            _topicSockets.putIfAbsent(topic, () => []).add(ws);
            ws.add(jsonEncode({
              'topic': topic,
              'event': 'phx_reply',
              'payload': {'status': 'ok', 'response': {}},
              'ref': ref,
            }));
          } else if (event == 'heartbeat') {
            ws.add(jsonEncode({
              'topic': 'phoenix',
              'event': 'phx_reply',
              'payload': {'status': 'ok', 'response': {}},
              'ref': ref,
            }));
          } else if (event == 'broadcast') {
            final peers = List<WebSocket>.from(_topicSockets[topic] ?? const []);
            for (final peer in peers) {
              if (peer != ws && peer.readyState == WebSocket.open) {
                try {
                  peer.add(raw);
                } catch (_) {}
              }
            }
          }
        },
        onDone: () {
          for (final t in joinedTopics) {
            _topicSockets[t]?.remove(ws);
          }
        },
      );
    });
  }

  Future<void> stop() async {
    for (final list in _topicSockets.values) {
      for (final ws in list) {
        await ws.close();
      }
    }
    _topicSockets.clear();
    await _http?.close(force: true);
  }
}

void main() {
  group('Online Friends Mode (Supabase Realtime Phoenix Relay)', () {
    test('Host phone + remote guest connect via Phoenix Relay, join room, and start match with hidden-hand privacy', () async {
      final mockServer = _MockPhoenixRelayServer();
      await mockServer.start();

      final hostClient = GameClient();
      final guestClient = GameClient();

      try {
        await hostClient.hostOnlineRoom(
          config: const RuleConfig(maxPlayers: 2),
          nickname: 'AbdulHost',
          avatarId: 'avatar_01',
          customRoomCode: 'TH7788',
          channelFactory: (uri) => IOWebSocketChannel.connect(uri),
          overrideWsUri: mockServer.wsUri,
        );
        expect(hostClient.isConnected, isTrue);
        expect(hostClient.isHostingOnline, isTrue);
        expect(hostClient.roomCode, equals('TH7788'));
        expect(hostClient.roomState?.players.length, equals(1));

        await guestClient.joinOnlineRoom(
          roomCode: 'TH7788',
          nickname: 'FriendOn4G',
          avatarId: 'avatar_02',
          channelFactory: (uri) => IOWebSocketChannel.connect(uri),
          overrideWsUri: mockServer.wsUri,
        );

        // Wait for guest joinAccepted + roomState over Phoenix relay
        for (var i = 0; i < 20; i++) {
          if (guestClient.roomState != null &&
              hostClient.roomState!.players.length == 2) {
            break;
          }
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }

        expect(hostClient.roomState!.players.length, equals(2));
        expect(guestClient.roomState!.players.length, equals(2));
        expect(
          guestClient.roomState!.joinUrl,
          equals('https://abdul-rehman420.github.io/Thulla-Gang/?online=TH7788'),
        );

        // Host starts the match -> both clients receive private 26-card hands!
        hostClient.startMatch();
        for (var i = 0; i < 20; i++) {
          if (hostClient.matchView != null && guestClient.matchView != null) {
            break;
          }
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }

        expect(hostClient.matchView, isNotNull);
        expect(guestClient.matchView, isNotNull);
        expect(hostClient.matchView!.myHand.length, equals(26));
        expect(guestClient.matchView!.myHand.length, equals(26));

        // Verify hidden-hand privacy: hands are completely disjoint
        final hostIds = hostClient.matchView!.myHand.map((c) => c.id).toSet();
        final guestIds = guestClient.matchView!.myHand.map((c) => c.id).toSet();
        expect(hostIds.intersection(guestIds), isEmpty);
      } finally {
        await guestClient.leaveAndDisconnect();
        await hostClient.leaveAndDisconnect();
        hostClient.dispose();
        guestClient.dispose();
        await mockServer.stop();
      }
    });
  });
}
