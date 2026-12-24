import 'dart:async';
import 'dart:js_interop';

import 'web_fullscreen_stub.dart';

@JS('document')
external _JsDocument get _document;

extension type _JsDocument(JSObject _) implements JSObject {
  external bool? get fullscreenEnabled;
  external JSObject? get fullscreenElement;
  external _JsElement? get documentElement;
  external JSPromise<JSAny?>? exitFullscreen();
  external void addEventListener(String type, JSFunction listener);
  external void removeEventListener(String type, JSFunction listener);
}

extension type _JsElement(JSObject _) implements JSObject {
  external JSPromise<JSAny?>? requestFullscreen();
}

WebFullscreenController createWebFullscreenController() =>
    _BrowserFullscreenController();

class _BrowserFullscreenController implements WebFullscreenController {
  _BrowserFullscreenController() {
    _jsListener = ((JSAny? _) {
      if (!_ctrl.isClosed) {
        _ctrl.add(isFullscreen);
      }
    }).toJS;
    try {
      _document.addEventListener('fullscreenchange', _jsListener);
    } catch (_) {}
  }

  final _ctrl = StreamController<bool>.broadcast();
  late final JSFunction _jsListener;

  @override
  bool get isSupported {
    try {
      return _document.fullscreenEnabled == true &&
          _document.documentElement != null;
    } catch (_) {
      return false;
    }
  }

  @override
  bool get isFullscreen {
    try {
      return _document.fullscreenElement != null;
    } catch (_) {
      return false;
    }
  }

  @override
  Stream<bool> get onFullscreenChange => _ctrl.stream;

  @override
  Future<bool> enterFullscreen() async {
    if (!isSupported) return false;
    try {
      final promise = _document.documentElement?.requestFullscreen();
      if (promise != null) {
        await promise.toDart;
      }
      return isFullscreen;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> exitFullscreen() async {
    if (!isFullscreen) return;
    try {
      final promise = _document.exitFullscreen();
      if (promise != null) {
        await promise.toDart;
      }
    } catch (_) {}
  }

  @override
  Future<bool> toggleFullscreen() async {
    if (isFullscreen) {
      await exitFullscreen();
      return false;
    }
    return enterFullscreen();
  }

  @override
  void dispose() {
    try {
      _document.removeEventListener('fullscreenchange', _jsListener);
    } catch (_) {}
    _ctrl.close();
  }
}
