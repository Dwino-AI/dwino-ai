import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Android, iOS and macOS: a file in `<applicationSupport>/retrieval/`, never in a folder that backups or the
/// user's files app can reach.
Future<String> indexDatabasePath(String name, {String? directory}) async {
  final base = directory ?? '${(await getApplicationSupportDirectory()).path}/retrieval';
  await Directory(base).create(recursive: true);
  return '$base/${name.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_')}.db';
}

/// Removes the database and its write-ahead log files.
Future<void> deleteIndexDatabase(String path) async {
  if (path.isEmpty) return;
  for (final suffix in const ['', '-wal', '-shm', '-journal']) {
    final file = File('$path$suffix');
    try {
      if (await file.exists()) await file.delete();
    } on FileSystemException {
      // Already gone or locked; the tables were dropped before.
    }
  }
}

const String indexStorageName = 'file';
