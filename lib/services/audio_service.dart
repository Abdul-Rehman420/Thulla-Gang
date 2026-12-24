import 'dart:async';
import 'dart:collection';
import 'dart:math';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'storage_service.dart';

/// Centralized audio manager handling:
/// - Single BGM player with app lifecycle pause/resume and Web autoplay recovery.
/// - Dedicated Thulla voice player with event-ID deduplication and FIFO queue
///   so card SFX never interrupt announcements and consecutive Thullas play in order.
/// - Dedicated SFX player for card & UI sounds.
class AudioService extends ChangeNotifier {
  AudioService(this._storage, {bool enablePlatformPlayers = true})
      : _enablePlatformPlayers = enablePlatformPlayers;

  final StorageService _storage;
  final bool _enablePlatformPlayers;
  final Random _rng = Random();

  AudioPlayer? _bgmPlayer;
  AudioPlayer? _sfxPlayer;
  AudioPlayer? _voicePlayer;
  StreamSubscription<void>? _voiceCompleteSub;

  String? _desiredBgm;
  String? _activeBgm;
  bool _isBgmPlaying = false;
  bool _pausedForBackground = false;
  bool _webAutoplayBlocked = false;
  bool _initialized = false;

  // Event-ID deduplication & FIFO queue for Thulla voice announcements
  final LinkedHashSet<String> _handledThullaEventIds = LinkedHashSet<String>();
  final Queue<String> _voiceQueue = Queue<String>();
  bool _isVoicePlaying = false;
  Timer? _voiceSafetyTimer;

  /// Exposed for tests & diagnostics
  int thullaAnnouncementsTriggered = 0;

  bool get webAutoplayBlocked => _webAutoplayBlocked;
  bool get isBgmPlaying => _isBgmPlaying;
  String? get desiredBgm => _desiredBgm;
  int get queuedVoiceCount => _voiceQueue.length;

  void _ensurePlayers() {
    if (_initialized || !_enablePlatformPlayers) return;
    _initialized = true;
    try {
      _bgmPlayer = AudioPlayer()..setReleaseMode(ReleaseMode.loop);
      _sfxPlayer = AudioPlayer()..setReleaseMode(ReleaseMode.stop);
      _voicePlayer = AudioPlayer()..setReleaseMode(ReleaseMode.stop);
      _voiceCompleteSub = _voicePlayer!.onPlayerComplete.listen((_) {
        _onVoiceClipFinished();
      });
    } catch (_) {}
  }

  Future<void> applySettings() async {
    final s = _storage.settings;
    final musicVol = s.effectiveMusicVolume;
    final sfxVol = s.effectiveSfxVolume;

    try {
      await _bgmPlayer?.setVolume(musicVol);
      await _sfxPlayer?.setVolume(sfxVol);
      await _voicePlayer?.setVolume(sfxVol);

      if (musicVol <= 0 && _isBgmPlaying) {
        await _bgmPlayer?.pause();
        _isBgmPlaying = false;
        notifyListeners();
      } else if (musicVol > 0 &&
          _desiredBgm != null &&
          !_isBgmPlaying &&
          !_pausedForBackground &&
          !_webAutoplayBlocked) {
        await playBgm(_desiredBgm!);
      }
    } catch (_) {}
  }

  /// Starts or keeps playing [assetFile] without restarting on widget rebuilds.
  Future<void> playBgm(String assetFile) async {
    _ensurePlayers();
    _desiredBgm = assetFile;

    final vol = _storage.settings.effectiveMusicVolume;
    if (vol <= 0) {
      if (_isBgmPlaying) {
        try {
          await _bgmPlayer?.pause();
        } catch (_) {}
        _isBgmPlaying = false;
        notifyListeners();
      }
      return;
    }

    // Do not restart if the exact same track is already playing
    if (_activeBgm == assetFile && _isBgmPlaying) {
      try {
        await _bgmPlayer?.setVolume(vol);
      } catch (_) {}
      return;
    }

    // On Web, do not spam blocked autoplay attempts until user interacts
    if (kIsWeb && _webAutoplayBlocked) {
      return;
    }

    if (!_enablePlatformPlayers) {
      _activeBgm = assetFile;
      _isBgmPlaying = true;
      notifyListeners();
      return;
    }

    try {
      await _bgmPlayer?.setVolume(vol);
      await _bgmPlayer?.play(AssetSource('audio/$assetFile'));
      _activeBgm = assetFile;
      _isBgmPlaying = true;
      if (_webAutoplayBlocked) {
        _webAutoplayBlocked = false;
      }
      notifyListeners();
    } catch (_) {
      _isBgmPlaying = false;
      if (kIsWeb) {
        _webAutoplayBlocked = true;
      }
      notifyListeners();
    }
  }

  /// Called on first user gesture or explicit "Enable Music" tap on Web.
  Future<void> unlockWebAudio() async {
    if (!_webAutoplayBlocked && _isBgmPlaying) return;
    _webAutoplayBlocked = false;
    notifyListeners();
    if (_desiredBgm != null && !_pausedForBackground) {
      await playBgm(_desiredBgm!);
    }
  }

  Future<void> pauseBgmForBackground() async {
    _pausedForBackground = true;
    if (!_isBgmPlaying) return;
    try {
      await _bgmPlayer?.pause();
    } catch (_) {}
    _isBgmPlaying = false;
    notifyListeners();
  }

  Future<void> resumeBgmFromBackground() async {
    if (!_pausedForBackground) return;
    _pausedForBackground = false;
    if (_desiredBgm != null && _storage.settings.effectiveMusicVolume > 0) {
      await playBgm(_desiredBgm!);
    }
  }

  Future<void> stopBgm() async {
    _desiredBgm = null;
    _activeBgm = null;
    _isBgmPlaying = false;
    try {
      await _bgmPlayer?.stop();
    } catch (_) {}
    notifyListeners();
  }

  /// Plays a Thulla voice announcement EXACTLY ONCE per unique [eventId],
  /// using a dedicated voice player + FIFO queue so card SFX never interrupt it.
  Future<void> announceThulla({required String eventId}) async {
    if (eventId.isNotEmpty) {
      if (_handledThullaEventIds.contains(eventId)) {
        return; // Deduplicated: already announced for this event!
      }
      _handledThullaEventIds.add(eventId);
      if (_handledThullaEventIds.length > 200) {
        _handledThullaEventIds.remove(_handledThullaEventIds.first);
      }
    }

    thullaAnnouncementsTriggered++;

    if (_enablePlatformPlayers && _storage.settings.vibrationEnabled) {
      try {
        HapticFeedback.heavyImpact();
      } catch (_) {}
    }

    final voices = <String>[
      'thulla_1.mp3',
      'thulla_2.mp3',
      'thulla_3.mp3',
      'thulla_f1.mp3',
      if (_storage.settings.voiceCalloutsEnabled) 'voice_thulla_extra.wav',
    ];
    final clip = voices[_rng.nextInt(voices.length)];
    _voiceQueue.add(clip);
    await _drainVoiceQueue();
  }

  /// Plays a contextual voice callout (e.g. "Bach Gaya!", "Bhabhi!", "Final Showdown!")
  /// through the dedicated voice queue when [AppSettings.voiceCalloutsEnabled] is ON.
  Future<void> playVoiceCallout(String assetFile) async {
    if (!_storage.settings.voiceCalloutsEnabled) return;
    _voiceQueue.add(assetFile);
    await _drainVoiceQueue();
  }

  Future<void> playBachGayaCallout() => playVoiceCallout('voice_bach_gaya.wav');
  Future<void> playBhabhiCallout() => playVoiceCallout('voice_bhabhi.wav');
  Future<void> playShowdownCallout() => playVoiceCallout('voice_showdown.wav');

  Future<void> _drainVoiceQueue() async {
    if (_isVoicePlaying || _voiceQueue.isEmpty) return;
    final clip = _voiceQueue.removeFirst();

    final vol = _storage.settings.effectiveSfxVolume;
    if (vol <= 0 || !_enablePlatformPlayers) {
      // Still drain cleanly in muted or headless test mode
      if (_voiceQueue.isNotEmpty) {
        await _drainVoiceQueue();
      }
      return;
    }

    _ensurePlayers();
    _isVoicePlaying = true;
    _voiceSafetyTimer?.cancel();
    // Safety timer guarantees queue never stalls even if platform omits onPlayerComplete
    _voiceSafetyTimer = Timer(const Duration(milliseconds: 2200), () {
      _onVoiceClipFinished();
    });

    try {
      await _voicePlayer?.setVolume(vol);
      await _voicePlayer?.play(AssetSource('audio/$clip'));
    } catch (_) {
      _onVoiceClipFinished();
    }
  }

  void _onVoiceClipFinished() {
    if (!_isVoicePlaying) return;
    _voiceSafetyTimer?.cancel();
    _voiceSafetyTimer = null;
    _isVoicePlaying = false;
    if (_voiceQueue.isNotEmpty) {
      _drainVoiceQueue();
    }
  }

  Future<void> playSfx(String assetFile, {bool vibrate = false}) async {
    _ensurePlayers();
    if (vibrate && _storage.settings.vibrationEnabled) {
      try {
        HapticFeedback.mediumImpact();
      } catch (_) {}
    }
    final vol = _storage.settings.effectiveSfxVolume;
    if (vol <= 0 || !_enablePlatformPlayers) return;
    try {
      await _sfxPlayer?.setVolume(vol);
      await _sfxPlayer?.play(AssetSource('audio/$assetFile'));
    } catch (_) {}
  }

  Future<void> playButtonClick() => playSfx('btn_click.mp3');
  Future<void> playButtonClose() => playSfx('btn_close.mp3');
  Future<void> playCardSelect() => playSfx('card_select.mp3');
  Future<void> playCardPlay() => playSfx('card_play.mp3', vibrate: true);
  Future<void> playCardDeal() => playSfx('card_deal.mp3');
  Future<void> playCardPickup() => playSfx('card_pickup.mp3', vibrate: true);
  Future<void> playTrickClean() => playSfx('trick_clean.mp3');
  Future<void> playPlayerJoin() => playSfx('player_join.mp3');
  Future<void> playPlayerLeave() => playSfx('player_leave.mp3');
  Future<void> playTurnNotify() => playSfx('turn_notify.mp3');
  Future<void> playWin() => playSfx('win_fanfare.mp3');
  Future<void> playBhabhiLaugh() => playSfx('bhabhi_laugh.mp3');

  @override
  void dispose() {
    _voiceSafetyTimer?.cancel();
    _voiceCompleteSub?.cancel();
    try {
      _bgmPlayer?.dispose();
      _sfxPlayer?.dispose();
      _voicePlayer?.dispose();
    } catch (_) {}
    super.dispose();
  }
}
