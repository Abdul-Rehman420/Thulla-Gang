import 'dart:async';

/// Platform-agnostic interface for browser fullscreen control.
abstract class WebFullscreenController {
  bool get isSupported;
  bool get isFullscreen;
  Stream<bool> get onFullscreenChange;

  Future<bool> toggleFullscreen();
  Future<bool> enterFullscreen();
  Future<void> exitFullscreen();
  void dispose();
}

WebFullscreenController createWebFullscreenController() =>
    _StubWebFullscreenController();

class _StubWebFullscreenController implements WebFullscreenController {
  final _ctrl = StreamController<bool>.broadcast();

  @override
  bool get isSupported => false;

  @override
  bool get isFullscreen => false;

  @override
  Stream<bool> get onFullscreenChange => _ctrl.stream;

  @override
  Future<bool> enterFullscreen() async => false;

  @override
  Future<void> exitFullscreen() async {}

  @override
  Future<bool> toggleFullscreen() async => false;

  @override
  void dispose() => _ctrl.close();
}
