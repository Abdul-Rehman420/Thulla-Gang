export 'web_fullscreen_stub.dart' show WebFullscreenController;
export 'web_fullscreen_stub.dart'
    if (dart.library.js_interop) 'web_fullscreen_web.dart'
    show createWebFullscreenController;
