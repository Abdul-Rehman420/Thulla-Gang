import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../../game_engine/game_engine.dart';
import '../protocol/messages.dart';
import 'host_server_stub.dart';
import 'room_session_manager.dart';

HostServer createHostServer() => IoHostServer();

const int kLanDiscoveryPort = 41234;

class IoHostServer implements HostServer {
  HttpServer? _httpServer;
  RawDatagramSocket? _udpSocket;
  Timer? _beaconTimer;
  RoomSessionManager? _manager;

  final Map<String, WebSocket> _sockets = {};
  int _connSeq = 0;

  String? _roomCode;
  String? _hostIp;
  List<String> _availableIps = const [];
  int? _port;
  Directory? _webRootDir;

  @override
  bool get isSupported => true;

  @override
  bool get isRunning => _httpServer != null;

  @override
  String? get roomCode => _roomCode;

  @override
  String? get hostIp => _hostIp;

  @override
  List<String> get availableIps => _availableIps;

  @override
  int? get port => _port;

  @override
  String? get joinUrl =>
      (_hostIp != null && _port != null && _roomCode != null)
          ? 'http://$_hostIp:$_port/join?room=$_roomCode'
          : null;

  @override
  String? get localWsUrl =>
      _port != null ? 'ws://127.0.0.1:$_port/ws' : null;

  @override
  RoomSessionManager? get sessionManager => _manager;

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
    await stop();

    _availableIps = await _detectLocalIps();
    _hostIp = _availableIps.isNotEmpty ? _availableIps.first : '127.0.0.1';
    _roomCode = (preferredRoomCode ??
            (restoreSnapshot?['roomCode'] as String?) ??
            RoomSessionManager.generateRoomCode())
        .toUpperCase();

    // Bind HTTP server on preferredPort..preferredPort+19
    HttpServer? bound;
    for (var p = preferredPort; p < preferredPort + 20; p++) {
      try {
        bound = await HttpServer.bind(InternetAddress.anyIPv4, p, shared: true);
        _port = p;
        break;
      } on SocketException {
        continue;
      }
    }
    if (bound == null) {
      throw const SocketException(
        'Could not bind local HTTP server on ports 8080-8099.',
      );
    }
    _httpServer = bound;

    // Extract bundled offline Flutter Web client (if packaged in assets/web_client/web_bundle.zip)
    _webRootDir = await _prepareWebBundleDirectory();

    _manager = RoomSessionManager(
      roomCode: _roomCode!,
      joinUrl: joinUrl!,
      initialConfig: initialConfig,
      onSnapshotChanged: onSnapshotChanged,
      sendToConnection: _sendToSocket,
      normalTrickDisplayDuration:
          normalTrickDisplayDuration ?? const Duration(milliseconds: 1000),
      thullaDisplayDuration:
          thullaDisplayDuration ?? const Duration(milliseconds: 2900),
      trickCollectDuration:
          trickCollectDuration ?? const Duration(milliseconds: 450),
    );

    if (restoreSnapshot != null) {
      _manager!.restoreHostSnapshot(restoreSnapshot);
    }

    _httpServer!.listen(_handleHttpRequest, onError: (_) {});

    // Start UDP LAN discovery broadcaster
    await _startUdpBroadcaster();
  }

  Future<void> _handleHttpRequest(HttpRequest request) async {
    final path = request.uri.path;

    // 1. WebSocket endpoint
    if (path == '/ws') {
      if (WebSocketTransformer.isUpgradeRequest(request)) {
        try {
          final socket = await WebSocketTransformer.upgrade(request);
          _attachWebSocket(socket);
        } catch (_) {
          request.response.statusCode = HttpStatus.badRequest;
          await request.response.close();
        }
        return;
      }
    }

    // 2. Room info diagnostic API
    if (path == '/api/room-info') {
      request.response.headers
        ..contentType = ContentType.json
        ..set('Access-Control-Allow-Origin', '*')
        ..set('Cache-Control', 'no-store');
      request.response.write(
        jsonEncode({
          'roomCode': _roomCode,
          'hostName': _manager?.hostName ?? 'Host',
          'playerCount': _manager?.playerCount ?? 0,
          'maxPlayers': _manager?.config.maxPlayers ?? 4,
          'inProgress': _manager?.isMatchInProgress ?? false,
          'wsPath': '/ws',
        }),
      );
      await request.response.close();
      return;
    }

    // 3. Static bundled Flutter Web client
    await _serveWebAsset(request);
  }

  void _attachWebSocket(WebSocket socket) {
    final connId = 'c_${++_connSeq}';
    _sockets[connId] = socket;

    socket.listen(
      (data) {
        if (data is String) {
          try {
            final msg = WireMessage.decode(data);
            _manager?.handleMessage(connId, msg);
          } catch (_) {
            _sendToSocket(
              connId,
              const WireMessage(MsgType.actionRejected, {
                'errorCode': 'MALFORMED_MESSAGE',
                'message': 'Malformed JSON message.',
              }),
            );
          }
        }
      },
      onDone: () {
        _sockets.remove(connId);
        _manager?.handleDisconnect(connId);
      },
      onError: (_) {
        _sockets.remove(connId);
        _manager?.handleDisconnect(connId);
      },
      cancelOnError: true,
    );
  }

  void _sendToSocket(String connId, WireMessage msg) {
    final socket = _sockets[connId];
    if (socket == null || socket.readyState != WebSocket.open) return;
    try {
      socket.add(msg.encode());
    } catch (_) {}
  }

  Future<void> _serveWebAsset(HttpRequest request) async {
    final root = _webRootDir;
    var reqPath = request.uri.path;
    if (reqPath == '/' || reqPath == '/join' || reqPath.isEmpty) {
      reqPath = '/index.html';
    }

    // Security: prevent directory traversal
    final cleanRel = reqPath.startsWith('/') ? reqPath.substring(1) : reqPath;
    if (cleanRel.contains('..')) {
      request.response.statusCode = HttpStatus.forbidden;
      await request.response.close();
      return;
    }

    if (root != null) {
      var file = File('${root.path}${Platform.pathSeparator}$cleanRel');
      if (!await file.exists()) {
        // SPA fallback to index.html for routes without file extension
        if (!cleanRel.contains('.')) {
          file = File('${root.path}${Platform.pathSeparator}index.html');
        }
      }
      if (await file.exists()) {
        final mime = _mimeTypeFor(file.path);
        request.response.headers.set(HttpHeaders.contentTypeHeader, mime);
        if (file.path.endsWith('index.html')) {
          request.response.headers.set('Cache-Control', 'no-cache');
        } else {
          request.response.headers.set('Cache-Control', 'public, max-age=3600');
        }
        await file.openRead().pipe(request.response);
        return;
      }
    }

    // Fallback HTML if web bundle is not yet packaged (e.g. during unit test)
    request.response.statusCode = HttpStatus.ok;
    request.response.headers.contentType = ContentType.html;
    request.response.write('''
<!DOCTYPE html>
<html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Thulla Master — Room $_roomCode</title></head>
<body style="font-family:sans-serif;background:#1565C0;color:#fff;text-align:center;padding:32px">
<h1>Thulla Master LAN Host</h1>
<p>Room Code: <strong>$_roomCode</strong></p>
<p>Web client bundle is not packaged in this debug run. Run the full build script to bundle the offline Flutter Web client.</p>
</body></html>
''');
    await request.response.close();
  }

  Future<Directory?> _prepareWebBundleDirectory() async {
    try {
      final bytes = await rootBundle.load('assets/web_client/web_bundle.zip');
      final data = bytes.buffer.asUint8List();
      if (data.length < 32) return null;

      final baseDir = await getApplicationSupportDirectory();
      final outDir = Directory(
        '${baseDir.path}${Platform.pathSeparator}web_client_${data.length}',
      );
      final marker = File('${outDir.path}${Platform.pathSeparator}index.html');
      if (await marker.exists()) {
        return outDir;
      }
      await outDir.create(recursive: true);

      final archive = ZipDecoder().decodeBytes(data);
      for (final file in archive) {
        final outPath = '${outDir.path}${Platform.pathSeparator}${file.name}';
        if (file.isFile) {
          final f = File(outPath);
          await f.parent.create(recursive: true);
          await f.writeAsBytes(file.content as List<int>, flush: true);
        } else {
          await Directory(outPath).create(recursive: true);
        }
      }
      return outDir;
    } catch (_) {
      return null;
    }
  }

  Future<void> _startUdpBroadcaster() async {
    try {
      _udpSocket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      _udpSocket!.broadcastEnabled = true;

      void sendBeacon() {
        if (_udpSocket == null || _hostIp == null || _port == null || _roomCode == null) {
          return;
        }
        final payload = utf8.encode(
          jsonEncode({
            'app': 'thulla_master',
            'roomCode': _roomCode,
            'hostName': _manager?.hostName ?? 'Host',
            'ip': _hostIp,
            'port': _port,
            'playerCount': _manager?.playerCount ?? 0,
            'maxPlayers': _manager?.config.maxPlayers ?? 4,
            'inProgress': _manager?.isMatchInProgress ?? false,
          }),
        );
        try {
          _udpSocket!.send(
            payload,
            InternetAddress('255.255.255.255'),
            kLanDiscoveryPort,
          );
          // Also send to /24 subnet broadcast if IPv4
          final parts = _hostIp!.split('.');
          if (parts.length == 4) {
            final subnetBroadcast = '${parts[0]}.${parts[1]}.${parts[2]}.255';
            _udpSocket!.send(
              payload,
              InternetAddress(subnetBroadcast),
              kLanDiscoveryPort,
            );
          }
        } catch (_) {}
      }

      sendBeacon();
      _beaconTimer = Timer.periodic(
        const Duration(milliseconds: 1500),
        (_) => sendBeacon(),
      );
    } catch (_) {
      // UDP broadcast is best-effort; QR & manual IP still work
    }
  }

  Future<List<String>> _detectLocalIps() async {
    final results = <String>[];
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );
      final scored = <(int, String)>[];
      for (final iface in interfaces) {
        final name = iface.name.toLowerCase();
        // Deprioritize virtual/docker/vpn adapters
        final isVirtual = name.contains('docker') ||
            name.contains('vethernet') ||
            name.contains('vmware') ||
            name.contains('virtualbox') ||
            name.contains('tun') ||
            name.contains('tap') ||
            name.contains('wsl');
        for (final addr in iface.addresses) {
          final ip = addr.address;
          if (ip.startsWith('127.') || ip.startsWith('169.254.')) continue;
          var score = 0;
          if (!isVirtual) score += 100;
          if (ip.startsWith('192.168.43.') || ip.startsWith('192.168.49.')) {
            score += 50; // Android Wi-Fi Hotspot / Wi-Fi Direct
          } else if (ip.startsWith('192.168.')) {
            score += 40;
          } else if (ip.startsWith('10.')) {
            score += 30;
          } else if (ip.startsWith('172.')) {
            score += 20;
          }
          if (name.contains('wlan') || name.contains('wi-fi') || name.contains('ap')) {
            score += 25;
          }
          scored.add((score, ip));
        }
      }
      scored.sort((a, b) => b.$1.compareTo(a.$1));
      for (final item in scored) {
        if (!results.contains(item.$2)) results.add(item.$2);
      }
    } catch (_) {}
    return results;
  }

  String _mimeTypeFor(String path) {
    final p = path.toLowerCase();
    if (p.endsWith('.html')) return 'text/html; charset=utf-8';
    if (p.endsWith('.js') || p.endsWith('.mjs')) {
      return 'application/javascript; charset=utf-8';
    }
    if (p.endsWith('.wasm')) return 'application/wasm';
    if (p.endsWith('.css')) return 'text/css; charset=utf-8';
    if (p.endsWith('.json')) return 'application/json; charset=utf-8';
    if (p.endsWith('.png')) return 'image/png';
    if (p.endsWith('.jpg') || p.endsWith('.jpeg')) return 'image/jpeg';
    if (p.endsWith('.svg')) return 'image/svg+xml';
    if (p.endsWith('.mp3')) return 'audio/mpeg';
    if (p.endsWith('.wav')) return 'audio/wav';
    if (p.endsWith('.ttf')) return 'font/ttf';
    if (p.endsWith('.otf')) return 'font/otf';
    if (p.endsWith('.woff2')) return 'font/woff2';
    if (p.endsWith('.ico')) return 'image/x-icon';
    return 'application/octet-stream';
  }

  @override
  Future<void> stop({String reason = 'Host closed the room.'}) async {
    _beaconTimer?.cancel();
    _beaconTimer = null;
    _udpSocket?.close();
    _udpSocket = null;

    _manager?.closeRoom(reason);
    _manager?.dispose();
    _manager = null;

    for (final s in _sockets.values.toList()) {
      try {
        await s.close();
      } catch (_) {}
    }
    _sockets.clear();

    await _httpServer?.close(force: true);
    _httpServer = null;
    _port = null;
  }
}
