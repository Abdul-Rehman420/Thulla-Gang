import 'package:flutter/material.dart';

import '../../app/app_controller.dart';
import '../../game_engine/game_engine.dart';
import '../../multiplayer/multiplayer.dart';
import '../themes/game_theme.dart';
import '../widgets/game_widgets.dart';
import '../widgets/pwa_install_banner.dart';
import 'lobby_screen.dart';

/// Online Friends screen (Different Wi-Fi / 4G / 5G via Supabase Realtime).
/// Both Android App and Web (iPhone Safari / Android Chrome) players can host or join!
class OnlineRoomScreen extends StatefulWidget {
  const OnlineRoomScreen({
    super.key,
    required this.controller,
    this.prefillRoomCode,
  });

  final AppController controller;
  final String? prefillRoomCode;

  @override
  State<OnlineRoomScreen> createState() => _OnlineRoomScreenState();
}

class _OnlineRoomScreenState extends State<OnlineRoomScreen> {
  late bool _isHostTab;
  late final TextEditingController _codeCtrl;
  late final TextEditingController _nameCtrl;

  int _maxPlayers = 4;
  String _tableTheme = 'table_backyard';
  int _turnTimerSec = 0;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _isHostTab = (widget.prefillRoomCode ?? '').isEmpty;
    _codeCtrl = TextEditingController(
      text: (widget.prefillRoomCode ?? '').toUpperCase(),
    );
    _nameCtrl = TextEditingController(
      text: widget.controller.storage.profile.nickname,
    );
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveName() async {
    final name = _nameCtrl.text.trim();
    if (name.isNotEmpty && name != widget.controller.storage.profile.nickname) {
      await widget.controller.storage.saveProfile(
        widget.controller.storage.profile.copyWith(nickname: name),
      );
    }
  }

  Future<void> _hostOnline() async {
    if (!SupabaseOnlineConfig.isConfigured) {
      _showSupabaseSetupDialog();
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    widget.controller.audio.playButtonClick();
    await _saveName();
    try {
      final cfg = RuleConfig(
        maxPlayers: _maxPlayers,
        tableTheme: _tableTheme,
        turnTimerSeconds: _turnTimerSec,
      );
      await widget.controller.createAndHostOnlineRoom(config: cfg);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => LobbyScreen(controller: widget.controller),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Could not create online room: $e';
      });
    }
  }

  Future<void> _joinOnline() async {
    if (!SupabaseOnlineConfig.isConfigured) {
      _showSupabaseSetupDialog();
      return;
    }
    final code = _codeCtrl.text.trim().toUpperCase();
    if (code.length < 4) {
      setState(() => _error = 'Enter the 6-character Room Code (e.g. TH4827).');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    widget.controller.audio.playButtonClick();
    await _saveName();

    await widget.controller.joinOnlineRoom(roomCode: code);
    // Wait briefly for host to send joinAccepted + roomState over Realtime
    for (var i = 0; i < 20; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 200));
      if (!mounted) return;
      if (widget.controller.client.roomState != null) break;
      if (widget.controller.client.lastError != null) break;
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
        _busy = false;
        _error = widget.controller.client.lastError ??
            'Room "$code" did not respond. Make sure the Host has opened the Online Room.';
      });
    }
  }

  void _showSupabaseSetupDialog() {
    final urlCtrl = TextEditingController(text: SupabaseOnlineConfig.url);
    final keyCtrl = TextEditingController(text: SupabaseOnlineConfig.anonKey);
    showDialog<void>(
      context: context,
      builder: (ctx) => CartoonDialogFrame(
        title: 'Online Relay Setup',
        onClose: () => Navigator.of(ctx).pop(),
        child: SizedBox(
          width: 360,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Enter your free Supabase Project URL & Anon Key so friends on different Wi-Fi / 4G can play together:',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: urlCtrl,
                  style: const TextStyle(color: Colors.black, fontSize: 13),
                  decoration: InputDecoration(
                    hintText: 'https://xxxxx.supabase.co',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: keyCtrl,
                  style: const TextStyle(color: Colors.black, fontSize: 13),
                  decoration: InputDecoration(
                    hintText: 'Supabase Anon / Publishable Key',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 12),
                Center(
                  child: GlossyGameButton(
                    label: 'Save Relay Config',
                    style: GlossyButtonStyle.green,
                    height: 40,
                    minWidth: 180,
                    onPressed: () async {
                      final u = urlCtrl.text.trim();
                      final k = keyCtrl.text.trim();
                      SupabaseOnlineConfig.configure(url: u, anonKey: k);
                      await widget.controller.storage.saveSettings(
                        widget.controller.storage.settings.copyWith(
                          supabaseUrl: u,
                          supabaseAnonKey: k,
                        ),
                      );
                      if (ctx.mounted) Navigator.of(ctx).pop();
                      if (mounted) setState(() => _error = null);
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final configured = SupabaseOnlineConfig.isConfigured;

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
                    const SizedBox(width: 12),
                    const Expanded(
                      child: OutlinedGameText(
                        'ONLINE FRIENDS (DIFF. WI-FI)',
                        fontSize: 20,
                      ),
                    ),
                    GlossyGameButton(
                      label: 'Relay',
                      icon: Icons.settings,
                      style: configured
                          ? GlossyButtonStyle.sky
                          : GlossyButtonStyle.red,
                      height: 38,
                      minWidth: 88,
                      fontSize: 13,
                      onPressed: _showSupabaseSetupDialog,
                    ),
                  ],
                ),
              ),
              if (!configured)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xCC8E1B1B),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: GameColors.turnGlow, width: 2),
                    ),
                    child: const Text(
                      'Supabase Relay is not configured yet. Tap "Relay" above to paste your free Supabase URL & Anon Key (or use Offline LAN / Hotspot mode with zero internet!).',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              // Host / Join Tab Toggle
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  GlossyGameButton(
                    label: 'Host Online Room',
                    icon: Icons.public,
                    style: _isHostTab
                        ? GlossyButtonStyle.gold
                        : GlossyButtonStyle.gray,
                    height: 42,
                    minWidth: 165,
                    fontSize: 14,
                    onPressed: () => setState(() {
                      _isHostTab = true;
                      _error = null;
                    }),
                  ),
                  const SizedBox(width: 10),
                  GlossyGameButton(
                    label: 'Join by Code',
                    icon: Icons.login,
                    style: !_isHostTab
                        ? GlossyButtonStyle.green
                        : GlossyButtonStyle.gray,
                    height: 42,
                    minWidth: 155,
                    fontSize: 14,
                    onPressed: () => setState(() {
                      _isHostTab = false;
                      _error = null;
                    }),
                  ),
                ],
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 520),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0E3A7A),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: GameColors.strokeBlack,
                            width: 3,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text(
                              'Your Nickname',
                              style: TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 6),
                            TextField(
                              controller: _nameCtrl,
                              style: const TextStyle(
                                color: Colors.black,
                                fontWeight: FontWeight.w800,
                              ),
                              decoration: InputDecoration(
                                filled: true,
                                fillColor: Colors.white,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                isDense: true,
                              ),
                            ),
                            const SizedBox(height: 12),
                            if (_isHostTab) ...[
                              const Text(
                                'Max Players (2–7)',
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                children: [2, 3, 4, 5, 6, 7].map((n) {
                                  return ChoiceChip(
                                    label: Text('${n}P'),
                                    selected: _maxPlayers == n,
                                    selectedColor: GameColors.goldMid,
                                    onSelected: (_) =>
                                        setState(() => _maxPlayers = n),
                                  );
                                }).toList(),
                              ),
                              const SizedBox(height: 10),
                              const Text(
                                'Table Theme',
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: kTableThemes.map((t) {
                                  return ChoiceChip(
                                    label: Text(t.label),
                                    selected: _tableTheme == t.id,
                                    selectedColor: GameColors.skyMid,
                                    onSelected: (_) =>
                                        setState(() => _tableTheme = t.id),
                                  );
                                }).toList(),
                              ),
                              const SizedBox(height: 10),
                              const Text(
                                'Turn Timer',
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                children: [0, 15, 30, 60].map((sec) {
                                  return ChoiceChip(
                                    label:
                                        Text(sec == 0 ? 'Unlimited' : '${sec}s'),
                                    selected: _turnTimerSec == sec,
                                    selectedColor: GameColors.greenMid,
                                    onSelected: (_) =>
                                        setState(() => _turnTimerSec = sec),
                                  );
                                }).toList(),
                              ),
                              const SizedBox(height: 16),
                              GlossyGameButton(
                                label: _busy
                                    ? 'Creating Online Room...'
                                    : 'Create Online Room',
                                icon: Icons.public,
                                style: GlossyButtonStyle.green,
                                height: 48,
                                enabled: !_busy,
                                onPressed: _busy ? null : _hostOnline,
                              ),
                            ] else ...[
                              const Text(
                                'Room Code (e.g. TH4827)',
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 6),
                              TextField(
                                controller: _codeCtrl,
                                textCapitalization:
                                    TextCapitalization.characters,
                                style: const TextStyle(
                                  color: Colors.black,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 18,
                                  letterSpacing: 2,
                                ),
                                decoration: InputDecoration(
                                  hintText: 'TH4827',
                                  filled: true,
                                  fillColor: Colors.white,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  isDense: true,
                                ),
                              ),
                              const SizedBox(height: 16),
                              GlossyGameButton(
                                label: _busy
                                    ? 'Joining Online Room...'
                                    : 'Join Online Room',
                                icon: Icons.login,
                                style: GlossyButtonStyle.green,
                                height: 48,
                                enabled: !_busy,
                                onPressed: _busy ? null : _joinOnline,
                              ),
                            ],
                            if (_error != null) ...[
                              const SizedBox(height: 12),
                              Text(
                                _error!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Color(0xFFFF8A80),
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ],
                        ),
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
