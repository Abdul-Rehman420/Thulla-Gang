import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../app/app_controller.dart';
import '../../multiplayer/multiplayer.dart';
import '../../services/storage_service.dart';
import '../themes/game_theme.dart';
import '../widgets/game_widgets.dart';
import '../widgets/pwa_install_banner.dart';
import 'lobby_screen.dart';
import 'online_room_screen.dart';
import 'qr_scanner_screen.dart';

class JoinRoomScreen extends StatefulWidget {
  const JoinRoomScreen({
    super.key,
    required this.controller,
    this.prefillRoomCode,
    this.prefillWsUrl,
  });

  final AppController controller;
  final String? prefillRoomCode;
  final String? prefillWsUrl;

  @override
  State<JoinRoomScreen> createState() => _JoinRoomScreenState();
}

class _JoinRoomScreenState extends State<JoinRoomScreen> {
  late final TextEditingController _codeCtrl;
  late final TextEditingController _ipCtrl;
  late final TextEditingController _nameCtrl;
  late String _avatarId;

  List<DiscoveredRoom> _discovered = const [];
  StreamSubscription<List<DiscoveredRoom>>? _discSub;
  bool _joining = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final p = widget.controller.storage.profile;
    _nameCtrl = TextEditingController(text: p.nickname);
    _avatarId = p.avatarId;

    final webCode = widget.controller.lanDiscovery.initialRoomCodeFromUrl;
    final webWs = widget.controller.lanDiscovery.sameOriginWsUrl;

    _codeCtrl = TextEditingController(
      text: widget.prefillRoomCode ?? webCode ?? '',
    );
    _ipCtrl = TextEditingController(
      text: widget.prefillWsUrl ?? webWs ?? '192.168.43.1:8080',
    );

    widget.controller.lanDiscovery.startListening();
    _discSub = widget.controller.lanDiscovery.roomsStream.listen((rooms) {
      if (mounted) setState(() => _discovered = rooms);
    });
  }

  @override
  void dispose() {
    _discSub?.cancel();
    widget.controller.lanDiscovery.stopListening();
    _codeCtrl.dispose();
    _ipCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  String? _normalizeWsUrl(String raw) {
    final t = raw.trim();
    if (t.isEmpty) return null;
    if (t.startsWith('ws://') || t.startsWith('wss://')) {
      final u = Uri.tryParse(t);
      if (u == null || u.host.isEmpty) return null;
      final path = (u.path.isEmpty || u.path == '/') ? '/ws' : u.path;
      return u.replace(path: path).toString();
    }
    if (t.startsWith('http://')) {
      final u = Uri.tryParse(t);
      if (u == null || u.host.isEmpty) return null;
      return 'ws://${u.host}:${u.hasPort ? u.port : 8080}/ws';
    }
    if (t.startsWith('https://')) {
      final u = Uri.tryParse(t);
      if (u == null || u.host.isEmpty) return null;
      return 'wss://${u.host}:${u.hasPort ? u.port : 443}/ws';
    }
    final withScheme = Uri.tryParse('http://$t');
    if (withScheme == null || withScheme.host.isEmpty) return null;
    final port = withScheme.hasPort ? withScheme.port : 8080;
    return 'ws://${withScheme.host}:$port/ws';
  }

  Future<void> _join({String? overrideWs, String? overrideCode}) async {
    final code = (overrideCode ?? _codeCtrl.text).trim().toUpperCase();
    final rawAddr = (overrideWs ?? _ipCtrl.text).trim();
    if (code.isEmpty) {
      setState(() => _error = 'Please enter a room code.');
      return;
    }

    // If native user typed only room code and a matching LAN room was discovered, use it!
    String wsUrl;
    final match = _discovered
        .where((r) => r.roomCode.toUpperCase() == code)
        .firstOrNull;
    if (overrideWs != null) {
      wsUrl = overrideWs;
    } else if (match != null && !kIsWeb) {
      wsUrl = match.wsUrl;
    } else if (rawAddr.isNotEmpty) {
      final normalized = _normalizeWsUrl(rawAddr);
      if (normalized == null) {
        setState(() {
          _error = 'Invalid host address. Enter host IP:Port (e.g. 192.168.43.1:8080).';
        });
        return;
      }
      wsUrl = normalized;
    } else {
      setState(() => _error = 'Enter host IP:Port or scan the host QR code.');
      return;
    }

    final parsedWs = Uri.tryParse(wsUrl);
    if (parsedWs != null &&
        parsedWs.host.toLowerCase().endsWith('.github.io')) {
      setState(() {
        _error =
            'GitHub Pages (${parsedWs.host}) cannot host a LAN WebSocket server. '
            'Enter the host phone IP:Port (e.g. 192.168.43.1:8080) or use Online Friends mode to join "$code".';
      });
      return;
    }

    setState(() {
      _joining = true;
      _error = null;
    });
    widget.controller.audio.playButtonClick();

    // Save chosen nickname/avatar before joining
    final name = _nameCtrl.text.trim();
    await widget.controller.storage.saveProfile(
      PlayerProfile(
        nickname: name.isEmpty ? 'Player' : name,
        avatarId: _avatarId,
      ),
    );

    // Check if we have a saved session token for this exact room (browser refresh / reconnect)
    final saved = widget.controller.storage.savedSession;
    final token = (saved != null &&
            saved.roomCode.toUpperCase() == code &&
            saved.wsUrl == wsUrl)
        ? saved.sessionToken
        : null;

    await widget.controller.joinRoom(
      wsUrl: wsUrl,
      roomCode: code,
      existingSessionToken: token,
    );

    // Wait up to 4 seconds for joinAccepted or joinRejected over Wi-Fi / hotspot
    for (var i = 0; i < 20; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 200));
      if (!mounted) return;
      if (widget.controller.client.roomState != null) break;
      if (widget.controller.client.lastError != null) break;
      if (!widget.controller.client.isConnected) break;
    }
    if (!mounted) return;

    if (widget.controller.client.isConnected &&
        widget.controller.client.roomState != null) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => LobbyScreen(controller: widget.controller),
        ),
      );
    } else {
      setState(() {
        _joining = false;
        _error = widget.controller.client.lastError ??
            'Could not join room "$code". Check the room code, host IP:Port, and that both devices share the same Wi-Fi/Hotspot.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: CheckeredBlueBackground(
        child: SafeArea(
          child: Column(
            children: [
              const PwaInstallBanner(),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    GlossyGameButton(
                      label: 'Back',
                      icon: Icons.arrow_back,
                      style: GlossyButtonStyle.gold,
                      height: 40,
                      minWidth: 96,
                      fontSize: 15,
                      onPressed: () {
                        widget.controller.audio.playButtonClose();
                        Navigator.of(context).pop();
                      },
                    ),
                    const SizedBox(width: 14),
                    const OutlinedGameText('JOIN LAN ROOM', fontSize: 22),
                    const Spacer(),
                    if (!kIsWeb)
                      GlossyGameButton(
                        label: 'Scan QR',
                        icon: Icons.qr_code_scanner,
                        style: GlossyButtonStyle.sky,
                        height: 40,
                        minWidth: 112,
                        fontSize: 14,
                        onPressed: () async {
                          final scanned =
                              await Navigator.of(context).push<String>(
                            MaterialPageRoute(
                              builder: (_) => const QrScannerScreen(),
                            ),
                          );
                          if (scanned != null && mounted) {
                            final onlineCode =
                                AppController.parseOnlineRoomCode(scanned);
                            if (onlineCode != null) {
                              Navigator.of(context).pushReplacement(
                                MaterialPageRoute(
                                  builder: (_) => OnlineRoomScreen(
                                    controller: widget.controller,
                                    prefillRoomCode: onlineCode,
                                  ),
                                ),
                              );
                              return;
                            }
                            final parsed = AppController.parseJoinUrl(scanned);
                            if (parsed != null) {
                              _ipCtrl.text = parsed.wsUrl;
                              _codeCtrl.text = parsed.roomCode;
                              _join(
                                overrideWs: parsed.wsUrl,
                                overrideCode: parsed.roomCode,
                              );
                            } else {
                              setState(() {
                                _error =
                                    'Invalid QR code. Please scan the QR code shown on the host screen.';
                              });
                            }
                          }
                        },
                      ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 740),
                      child: Column(
                        children: [
                          // Player identity bar (especially helpful for Browser Guests!)
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0E3A7A),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: GameColors.strokeBlack,
                                width: 2.5,
                              ),
                            ),
                            child: Row(
                              children: [
                                GestureDetector(
                                  onTap: () {
                                    final idx =
                                        kAvailableAvatars.indexOf(_avatarId);
                                    setState(() {
                                      _avatarId = kAvailableAvatars[
                                          (idx + 1) % kAvailableAvatars.length];
                                    });
                                  },
                                  child: Column(
                                    children: [
                                      PlayerAvatarFrame(
                                        avatarId: _avatarId,
                                        size: 56,
                                      ),
                                      const SizedBox(height: 2),
                                      const Text(
                                        'Tap Avatar',
                                        style: TextStyle(
                                          fontSize: 10,
                                          color: Colors.white70,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: TextField(
                                    controller: _nameCtrl,
                                    maxLength: 18,
                                    style: const TextStyle(
                                      color: Colors.black87,
                                      fontWeight: FontWeight.w800,
                                    ),
                                    decoration: InputDecoration(
                                      counterText: '',
                                      labelText: 'Your Nickname',
                                      labelStyle: const TextStyle(
                                        color: Colors.black54,
                                        fontWeight: FontWeight.w700,
                                      ),
                                      filled: true,
                                      fillColor: Colors.white,
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 14),

                          // Auto-discovered rooms on LAN (Native)
                          if (!kIsWeb) ...[
                            Align(
                              alignment: Alignment.centerLeft,
                              child: OutlinedGameText(
                                'Nearby LAN Rooms (${_discovered.length})',
                                fontSize: 16,
                                color: GameColors.goldTop,
                                strokeWidth: 2,
                              ),
                            ),
                            const SizedBox(height: 8),
                            if (_discovered.isEmpty)
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: Colors.black26,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: Colors.white24),
                                ),
                                child: const Text(
                                  'Scanning Wi-Fi / Hotspot for rooms... You can also enter the Room Code + Host IP below or Scan QR.',
                                  style: TextStyle(color: Colors.white70),
                                ),
                              )
                            else
                              ..._discovered.map(
                                (r) => Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF0E3A7A),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: GameColors.turnGlow,
                                      width: 2,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.wifi,
                                        color: GameColors.goldTop,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              "${r.hostName}'s Room (${r.roomCode})",
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w900,
                                                fontSize: 15,
                                              ),
                                            ),
                                            Text(
                                              '${r.ip}:${r.port} • ${r.playerCount}/${r.maxPlayers} players${r.inProgress ? " • In Match" : ""}',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: Colors.white70,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      GlossyGameButton(
                                        label: 'Join',
                                        style: GlossyButtonStyle.green,
                                        height: 38,
                                        minWidth: 84,
                                        fontSize: 14,
                                        onPressed: _joining
                                            ? null
                                            : () => _join(
                                                  overrideWs: r.wsUrl,
                                                  overrideCode: r.roomCode,
                                                ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            const SizedBox(height: 14),
                          ],

                          // Manual Room Code + Host IP
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0E3A7A),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: GameColors.strokeBlack,
                                width: 2.5,
                              ),
                            ),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      flex: 2,
                                      child: TextField(
                                        controller: _codeCtrl,
                                        textCapitalization:
                                            TextCapitalization.characters,
                                        style: const TextStyle(
                                          color: Colors.black87,
                                          fontWeight: FontWeight.w900,
                                          fontSize: 18,
                                        ),
                                        decoration: InputDecoration(
                                          labelText: 'Room Code (e.g. TH4827)',
                                          labelStyle: const TextStyle(
                                            color: Colors.black54,
                                          ),
                                          filled: true,
                                          fillColor: Colors.white,
                                          border: OutlineInputBorder(
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      flex: 3,
                                      child: TextField(
                                        controller: _ipCtrl,
                                        style: const TextStyle(
                                          color: Colors.black87,
                                          fontWeight: FontWeight.w700,
                                        ),
                                        decoration: InputDecoration(
                                          labelText: 'Host IP:Port or URL',
                                          labelStyle: const TextStyle(
                                            color: Colors.black54,
                                          ),
                                          filled: true,
                                          fillColor: Colors.white,
                                          border: OutlineInputBorder(
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (_error != null) ...[
                                  const SizedBox(height: 10),
                                  Text(
                                    _error!,
                                    style: const TextStyle(
                                      color: Color(0xFFFF8A80),
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 14),
                                GlossyGameButton(
                                  label: _joining ? 'Joining...' : 'Join Room',
                                  icon: Icons.login,
                                  style: GlossyButtonStyle.green,
                                  height: 48,
                                  minWidth: 200,
                                  fontSize: 18,
                                  enabled: !_joining,
                                  onPressed: () => _join(),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
