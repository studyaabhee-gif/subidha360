// On the website Google requires its own button; elsewhere the app draws one.
export 'google_button_stub.dart'
    if (dart.library.js_interop) 'google_button_web.dart';
