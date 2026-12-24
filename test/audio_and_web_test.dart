import 'package:flutter_test/flutter_test.dart';
import 'package:thulla_master/platform/web_fullscreen.dart';
import 'package:thulla_master/services/audio_service.dart';
import 'package:thulla_master/services/storage_service.dart';

void main() {
  group('Phase 5: AudioService Thulla Voice Deduplication & BGM Lifecycle', () {
    test('Thulla voice announces exactly once per unique eventId and handles consecutive events', () async {
      final storage = StorageService();
      final audio = AudioService(storage, enablePlatformPlayers: false);

      // Duplicate deliveries / rebuilds with same eventId must trigger ONCE
      await audio.announceThulla(eventId: 'm1_ev_10');
      await audio.announceThulla(eventId: 'm1_ev_10');
      await audio.announceThulla(eventId: 'm1_ev_10');
      expect(audio.thullaAnnouncementsTriggered, equals(1));

      // Distinct consecutive Thulla events each trigger cleanly
      await audio.announceThulla(eventId: 'm1_ev_11');
      await audio.announceThulla(eventId: 'm1_ev_12');
      expect(audio.thullaAnnouncementsTriggered, equals(3));

      audio.dispose();
    });

    test('Home BGM starts, survives rebuilds, pauses in background, resumes, and respects mute', () async {
      final storage = StorageService();
      final audio = AudioService(storage, enablePlatformPlayers: false);

      await audio.playBgm('bgm_lobby.mp3');
      expect(audio.isBgmPlaying, isTrue);
      expect(audio.desiredBgm, equals('bgm_lobby.mp3'));

      // Re-calling playBgm on widget rebuild keeps single track playing
      await audio.playBgm('bgm_lobby.mp3');
      expect(audio.isBgmPlaying, isTrue);

      // App backgrounded -> pauses; app resumed -> resumes automatically
      await audio.pauseBgmForBackground();
      expect(audio.isBgmPlaying, isFalse);

      await audio.resumeBgmFromBackground();
      expect(audio.isBgmPlaying, isTrue);

      // Mute preference pauses BGM immediately
      await storage.saveSettings(storage.settings.copyWith(muted: true));
      await audio.applySettings();
      expect(audio.isBgmPlaying, isFalse);

      // Unmuting resumes desired BGM
      await storage.saveSettings(storage.settings.copyWith(muted: false));
      await audio.applySettings();
      expect(audio.isBgmPlaying, isTrue);

      audio.dispose();
    });
  });

  group('Phase 6: Web Fullscreen Controller Platform Safety', () {
    test('WebFullscreenController safely reports unsupported on non-web VM', () async {
      final fs = createWebFullscreenController();
      expect(fs.isSupported, isFalse);
      expect(fs.isFullscreen, isFalse);
      expect(await fs.toggleFullscreen(), isFalse);
      fs.dispose();
    });
  });
}
