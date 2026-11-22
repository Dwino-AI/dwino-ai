// The spool of the platform: temporary files on native, memory on the web.
export 'turn_spool_stub.dart' if (dart.library.io) 'turn_spool_io.dart';
