import 'dart:async';
import 'dart:js_interop';

import 'web_pwa_stub.dart';

@JS('window.__thullaPwa')
external _JsPwa? get _pwa;

extension type _JsPwa(JSObject _) implements JSObject {
  external String getPlatformKind();
  external bool hasNativePrompt();
  external bool isStandalone();
  external void addListener(JSFunction cb);
  external JSPromise<JSBoolean> promptInstall();
}

WebPwaController createWebPwaController() => _BrowserWebPwaController();

class _BrowserWebPwaController implements WebPwaController {
  _BrowserWebPwaController() {
    try {
      _pwa?.addListener(
        (() {
          if (!_ctrl.isClosed) _ctrl.add(null);
        }).toJS,
      );
    } catch (_) {}
  }

  final _ctrl = StreamController<void>.broadcast();

  @override
  PwaPlatformKind get platformKind {
    try {
      final raw = _pwa?.getPlatformKind() ?? 'unsupported';
      return switch (raw) {
        'installed' => PwaPlatformKind.installed,
        'android_prompt' => PwaPlatformKind.androidPrompt,
        'android_manual' => PwaPlatformKind.androidManual,
        'ios_safari' => PwaPlatformKind.iosSafari,
        'ios_chrome' => PwaPlatformKind.iosChrome,
        'desktop' => PwaPlatformKind.desktop,
        _ => PwaPlatformKind.unsupported,
      };
    } catch (_) {
      return PwaPlatformKind.unsupported;
    }
  }

  @override
  bool get hasNativePrompt {
    try {
      return _pwa?.hasNativePrompt() ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  bool get isStandalone {
    try {
      return _pwa?.isStandalone() ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Stream<void> get onChanged => _ctrl.stream;

  @override
  Future<bool> promptInstall() async {
    try {
      final res = await _pwa?.promptInstall().toDart;
      return res?.toDart ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  void dispose() {
    _ctrl.close();
  }
}
