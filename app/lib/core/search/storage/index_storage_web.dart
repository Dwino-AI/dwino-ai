/// The web: the name of the database. `sqlite_async` picks OPFS, IndexedDB or memory in its worker.
Future<String> indexDatabasePath(String name, {String? directory}) async =>
    'dwino-index-${name.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_')}.db';

/// Nothing to delete from here; the tables are dropped and vacuumed before.
Future<void> deleteIndexDatabase(String path) async {}

const String indexStorageName = 'web';
