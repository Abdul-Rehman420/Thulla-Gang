import 'package:flutter/material.dart';

import '../../app/app_controller.dart';
import '../../services/storage_service.dart';
import '../themes/game_theme.dart';
import '../widgets/game_widgets.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final TextEditingController _nameCtrl;
  late String _selectedAvatar;

  @override
  void initState() {
    super.initState();
    final p = widget.controller.storage.profile;
    _nameCtrl = TextEditingController(text: p.nickname);
    _selectedAvatar = p.avatarId;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    await widget.controller.storage.saveProfile(
      PlayerProfile(
        nickname: name.isEmpty ? 'Player' : name,
        avatarId: _selectedAvatar,
      ),
    );
    widget.controller.audio.playButtonClick();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: CheckeredBlueBackground(
        child: SafeArea(
          child: Column(
            children: [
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
                    const OutlinedGameText('PLAYER PROFILE', fontSize: 22),
                    const Spacer(),
                    GlossyGameButton(
                      label: 'Save',
                      icon: Icons.check,
                      style: GlossyButtonStyle.green,
                      height: 40,
                      minWidth: 100,
                      fontSize: 15,
                      onPressed: _save,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 680),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              PlayerAvatarFrame(
                                avatarId: _selectedAvatar,
                                size: 84,
                                isActiveTurn: true,
                              ),
                              const SizedBox(width: 18),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const OutlinedGameText(
                                      'Nickname',
                                      fontSize: 16,
                                      strokeWidth: 2,
                                    ),
                                    const SizedBox(height: 6),
                                    TextField(
                                      controller: _nameCtrl,
                                      maxLength: 18,
                                      style: const TextStyle(
                                        color: Colors.black87,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 16,
                                      ),
                                      decoration: InputDecoration(
                                        counterText: '',
                                        filled: true,
                                        fillColor: Colors.white,
                                        hintText: 'Enter your name...',
                                        border: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(14),
                                          borderSide: const BorderSide(
                                            color: GameColors.strokeBlack,
                                            width: 2.5,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          const Align(
                            alignment: Alignment.centerLeft,
                            child: OutlinedGameText(
                              'Choose Avatar',
                              fontSize: 17,
                              strokeWidth: 2.2,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            alignment: WrapAlignment.center,
                            children: kAvailableAvatars.map((av) {
                              final selected = av == _selectedAvatar;
                              return GestureDetector(
                                onTap: () {
                                  widget.controller.audio.playCardSelect();
                                  setState(() => _selectedAvatar = av);
                                },
                                child: PlayerAvatarFrame(
                                  avatarId: av,
                                  size: 72,
                                  isActiveTurn: selected,
                                ),
                              );
                            }).toList(),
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
