// Where the Retrieval_Index database lives, per platform.
export 'package:dwino_ai/core/search/storage/index_storage_stub.dart'
    if (dart.library.io) 'package:dwino_ai/core/search/storage/index_storage_io.dart'
    if (dart.library.js_interop) 'package:dwino_ai/core/search/storage/index_storage_web.dart'
    show indexDatabasePath, deleteIndexDatabase, indexStorageName;
