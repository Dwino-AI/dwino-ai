// Picks the encoder of the platform: native, web (task 19.3) or the unsupported fallback.
export 'turn_video_encoder_stub.dart' if (dart.library.io) 'turn_video_encoder_io.dart';
