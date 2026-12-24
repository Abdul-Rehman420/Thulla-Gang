export 'web_pwa_stub.dart' show PwaPlatformKind, WebPwaController;
export 'web_pwa_stub.dart'
    if (dart.library.js_interop) 'web_pwa_web.dart'
    show createWebPwaController;
