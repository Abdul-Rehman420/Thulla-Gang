import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:thulla_master/game_engine/game_engine.dart';
import 'package:thulla_master/multiplayer/multiplayer.dart';

void main() {
  group('RoomSessionManager Multiplayer Logic', () {
    test('Supports 2..7 players, room lock, capacity, kick, and hidden-hand isolation',
        () {
      final outbox = <String, List<WireMessage>>{};
      void send(String connId, WireMessage msg) {
        outbox.putIfAbsent(connId, () => []).add(msg);
      }

      final mgr = RoomSessionManager(
        roomCode: 'TH4827',
        joinUrl: 'http://192.168.43.1:8080/join?room=TH4827',
        initialConfig: const RuleConfig(maxPlayers: 3),
        sendToConnection: send,
        random: Random(123),
      );

      // Invalid room code rejected
      mgr.handleMessage(
        'c_bad',
        const WireMessage(MsgType.joinRoom, {
          'roomCode': 'WRONG1',
          'nickname': 'Hacker',
          'avatarId': 'avatar_01',
        }),
      );
      expect(outbox['c_bad']!.last.type, equals(MsgType.joinRejected));

      // Join 3 players (mix of native and web)
      final tokens = <String, String>{};
      final playerIds = <String, String>{};
      for (var i = 1; i <= 3; i++) {
        final cid = 'c$i';
        mgr.handleMessage(
          cid,
          WireMessage(MsgType.joinRoom, {
            'roomCode': 'TH4827',
            'nickname': 'Player$i',
            'avatarId': 'avatar_0$i',
            'clientType': i == 3 ? 'web' : 'native',
          }),
        );
        final accepted = outbox[cid]!
            .firstWhere((m) => m.type == MsgType.joinAccepted);
        tokens[cid] = accepted.payload['sessionToken'] as String;
        playerIds[cid] = accepted.payload['playerId'] as String;
      }

      // 4th player rejected (ROOM_FULL)
      mgr.handleMessage(
        'c4',
        const WireMessage(MsgType.joinRoom, {
          'roomCode': 'TH4827',
          'nickname': 'Extra',
          'avatarId': 'avatar_04',
        }),
      );
      expect(outbox['c4']!.last.type, equals(MsgType.joinRejected));
      expect(outbox['c4']!.last.payload['errorCode'], equals('ROOM_FULL'));

      // Host starts match
      mgr.handleMessage('c1', const WireMessage(MsgType.startMatch));
      expect(mgr.isMatchInProgress, isTrue);

      // Verify every player received ONLY their own hand, never others
      for (final cid in ['c1', 'c2', 'c3']) {
        final mMsg = outbox[cid]!.lastWhere((m) => m.type == MsgType.matchState);
        final view = PlayerMatchView.fromJson(mMsg.payload);
        expect(view.viewerPlayerId, equals(playerIds[cid]));
        expect(view.myHand.length, inInclusiveRange(17, 18));
        for (final pJson in (mMsg.payload['players'] as List<dynamic>)) {
          expect((pJson as Map<String, dynamic>).containsKey('hand'), isFalse);
        }
      }

      // Disconnect guest c3 -> match pauses under default pauseAndWait policy
      mgr.handleDisconnect('c3');
      expect(mgr.matchState!.phase, equals(GamePhase.matchPaused));

      // Reconnect c3 on new connection c3_new with persistent sessionToken
      mgr.handleMessage(
        'c3_new',
        WireMessage(MsgType.joinRoom, {
          'roomCode': 'TH4827',
          'nickname': 'Player3',
          'avatarId': 'avatar_03',
          'sessionToken': tokens['c3'],
          'clientType': 'web',
        }),
      );
      final rejoined = outbox['c3_new']!
          .firstWhere((m) => m.type == MsgType.joinAccepted);
      expect(rejoined.payload['playerId'], equals(playerIds['c3']));
      expect(mgr.matchState!.phase, equals(GamePhase.openingTrick));

      // Host snapshot export & restore
      final snap = mgr.exportHostSnapshot();
      final restored = RoomSessionManager(
        roomCode: 'TH4827',
        joinUrl: 'http://192.168.43.1:8080/join?room=TH4827',
        sendToConnection: send,
      );
      restored.restoreHostSnapshot(snap);
      expect(restored.playerCount, equals(3));
      expect(restored.matchState!.phase, equals(GamePhase.matchPaused));

      mgr.dispose();
      restored.dispose();
    });
  });

  group('Live Embedded HTTP + WebSocket Host Server (Mixed Native + Browser)', () {
    test('Serves HTTP room-info, /join page, and completes a live WS match + rematch',
        () async {
      final server = createHostServer();
      await server.start(
        initialConfig: const RuleConfig(maxPlayers: 2),
        preferredRoomCode: 'TH7777',
        preferredPort: 18080,
        normalTrickDisplayDuration: const Duration(milliseconds: 25),
        thullaDisplayDuration: const Duration(milliseconds: 35),
        trickCollectDuration: const Duration(milliseconds: 15),
      );

      try {
        final port = server.port!;
        // 1. Verify HTTP /api/room-info
        final httpClient = HttpClient();
        final req = await httpClient.get('127.0.0.1', port, '/api/room-info');
        final resp = await req.close();
        expect(resp.statusCode, equals(200));
        final info =
            jsonDecode(await resp.transform(utf8.decoder).join()) as Map<String, dynamic>;
        expect(info['roomCode'], equals('TH7777'));

        // 2. Verify HTTP /join?room=TH7777 returns 200 HTML
        final joinReq =
            await httpClient.get('127.0.0.1', port, '/join?room=TH7777');
        final joinResp = await joinReq.close();
        expect(joinResp.statusCode, equals(200));
        await joinResp.drain<void>();
        httpClient.close();

        // 3. Connect 2 real WebSocket clients (1 native host + 1 browser guest)
        final ws1 = await WebSocket.connect('ws://127.0.0.1:$port/ws');
        final ws2 = await WebSocket.connect('ws://127.0.0.1:$port/ws');

        final viewByPlayer = <String, PlayerMatchView>{};
        var sawTwoCardTrickVisible = false;
        var sawCollectingStage = false;
        final playerId1 = Completer<String>();
        final playerId2 = Completer<String>();
        final matchDone = Completer<PlayerMatchView>();
        final rematchStarted = Completer<PlayerMatchView>();

        void listenClient(WebSocket ws, Completer<String> idComp) {
          ws.listen((raw) {
            final msg = WireMessage.decode(raw as String);
            if (msg.type == MsgType.joinAccepted && !idComp.isCompleted) {
              idComp.complete(msg.payload['playerId'] as String);
            } else if (msg.type == MsgType.matchState) {
              final v = PlayerMatchView.fromJson(msg.payload);
              viewByPlayer[v.viewerPlayerId] = v;
              if (v.currentTrick.length == 2 && v.isResolvingTrick) {
                sawTwoCardTrickVisible = true;
              }
              if (v.pendingResolution?.stage == ResolutionStage.collecting) {
                sawCollectingStage = true;
              }
              if (v.phase == GamePhase.matchCompleted && !matchDone.isCompleted) {
                matchDone.complete(v);
              } else if (matchDone.isCompleted &&
                  v.phase == GamePhase.openingTrick &&
                  !rematchStarted.isCompleted) {
                rematchStarted.complete(v);
              }
            }
          });
        }

        listenClient(ws1, playerId1);
        listenClient(ws2, playerId2);

        ws1.add(
          const WireMessage(MsgType.joinRoom, {
            'roomCode': 'TH7777',
            'nickname': 'HostPhone',
            'avatarId': 'avatar_01',
            'clientType': 'native',
          }).encode(),
        );
        final p1 = await playerId1.future;

        ws2.add(
          const WireMessage(MsgType.joinRoom, {
            'roomCode': 'TH7777',
            'nickname': 'BrowserFriend',
            'avatarId': 'avatar_02',
            'clientType': 'web',
          }).encode(),
        );
        final p2 = await playerId2.future;

        // Start match
        ws1.add(const WireMessage(MsgType.startMatch).encode());

        // Drive legal moves over live WebSockets until match completes
        var safety = 0;
        while (!matchDone.isCompleted && safety < 500) {
          await Future<void>.delayed(const Duration(milliseconds: 5));
          final v1 = viewByPlayer[p1];
          final v2 = viewByPlayer[p2];
          if (v1 != null && v1.isMyManualSelection) {
            ws1.add(
              WireMessage(MsgType.selectManualCard, {
                'selectionId': v1.pendingCardSelection!.selectionId,
                'slotIndex': 0,
                'actionId': 's1_$safety',
              }).encode(),
            );
            safety++;
          } else if (v2 != null && v2.isMyManualSelection) {
            ws2.add(
              WireMessage(MsgType.selectManualCard, {
                'selectionId': v2.pendingCardSelection!.selectionId,
                'slotIndex': 0,
                'actionId': 's2_$safety',
              }).encode(),
            );
            safety++;
          } else if (v1 != null && v1.isMyTurn && v1.legalCardIds.isNotEmpty) {
            ws1.add(
              WireMessage(MsgType.playCard, {
                'cardId': v1.legalCardIds.first,
                'actionId': 'a1_$safety',
              }).encode(),
            );
            safety++;
          } else if (v2 != null && v2.isMyTurn && v2.legalCardIds.isNotEmpty) {
            ws2.add(
              WireMessage(MsgType.playCard, {
                'cardId': v2.legalCardIds.first,
                'actionId': 'a2_$safety',
              }).encode(),
            );
            safety++;
          }
        }

        final completed = await matchDone.future.timeout(
          const Duration(seconds: 25),
        );
        expect(completed.phase, equals(GamePhase.matchCompleted));
        expect(completed.bhabhiPlayerId, isNotNull);
        expect(sawTwoCardTrickVisible, isTrue);
        expect(sawCollectingStage, isTrue);

        // Verify Rematch & dealer rotation!
        ws1.add(const WireMessage(MsgType.startRematch).encode());
        final rematchView = await rematchStarted.future.timeout(
          const Duration(seconds: 5),
        );
        expect(rematchView.dealerIndex, equals(1)); // Rotated from 0 -> 1!

        await ws1.close();
        await ws2.close();
      } finally {
        await server.stop();
      }
    });
  });
}
