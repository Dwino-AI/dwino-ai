// Picks the encoder of the platform: native, web, or the unsupported fallback.
export 'turn_video_encoder_stub.dart'
    if (dart.library.io) 'turn_video_encoder_io.dart'
    if (dart.library.js_interop) 'turn_video_encoder_web.dart';
