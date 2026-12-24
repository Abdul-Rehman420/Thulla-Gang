import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app/app_controller.dart';
import 'presentation/screens/splash_screen.dart';
import 'presentation/themes/game_theme.dart';

/// Shared RouteObserver so screens like MainMenuScreen reliably resume Home BGM on return.
final RouteObserver<ModalRoute<void>> appRouteObserver =
    RouteObserver<ModalRoute<void>>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb) {
    // Prefer landscape gameplay on mobile devices (matching reference screenshots)
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }
  runApp(const ThullaMasterApp());
}

class ThullaMasterApp extends StatefulWidget {
  const ThullaMasterApp({super.key});

  @override
  State<ThullaMasterApp> createState() => _ThullaMasterAppState();
}

class _ThullaMasterAppState extends State<ThullaMasterApp>
    with WidgetsBindingObserver {
  final AppController _controller = AppController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.inactive) {
      _controller.audio.pauseBgmForBackground();
    } else if (state == AppLifecycleState.resumed) {
      _controller.audio.resumeBgmFromBackground();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Capture first user tap on Web to unlock browser-blocked autoplay cleanly
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) {
        if (kIsWeb && _controller.audio.webAutoplayBlocked) {
          _controller.audio.unlockWebAudio();
        }
      },
      child: MaterialApp(
        title: 'Thulla Master — Offline LAN',
        debugShowCheckedModeBanner: false,
        theme: GameTheme.buildTheme(),
        navigatorObservers: [appRouteObserver],
        home: SplashScreen(controller: _controller),
      ),
    );
  }
}
