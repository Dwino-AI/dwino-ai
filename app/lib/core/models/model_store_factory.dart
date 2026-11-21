export 'package:dwino_ai/core/models/store/model_store_stub.dart'
    if (dart.library.io) 'package:dwino_ai/core/models/store/model_store_io.dart'
    if (dart.library.js_interop) 'package:dwino_ai/core/models/store/model_store_web.dart'
    show createPlatformModelStore, createFreeSpaceProbe;
