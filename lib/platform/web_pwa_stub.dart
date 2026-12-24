import 'dart:async';

enum PwaPlatformKind {
  unsupported,
  installed,
  androidPrompt,
  androidManual,
  iosSafari,
  iosChrome,
  desktop,
}

abstract class WebPwaController {
  PwaPlatformKind get platformKind;
  bool get hasNativePrompt;
  bool get isStandalone;
  Stream<void> get onChanged;
  Future<bool> promptInstall();
  void dispose();
}

WebPwaController createWebPwaController() => _StubWebPwaController();

class _StubWebPwaController implements WebPwaController {
  @override
  PwaPlatformKind get platformKind => PwaPlatformKind.unsupported;

  @override
  bool get hasNativePrompt => false;

  @override
  bool get isStandalone => true;

  @override
  Stream<void> get onChanged => const Stream<void>.empty();

  @override
  Future<bool> promptInstall() async => false;

  @override
  void dispose() {}
}
