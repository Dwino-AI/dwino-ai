// The Retrieval_Index on SQLite through `sqlite_async` (design A9): a file on native platforms, and on the web a
// database in a worker whose storage the `sqlite3` package chooses. The app adds no probe, fallback or message. It
// works without cross-origin isolation. Keyword search is FTS5 with `bm25()`; vectors live in a table and are ranked by cosine similarity in
// Dart.
import 'dart:typed_data';

import 'package:dwino_ai/core/search/index_storage.dart';
import 'package:dwino_ai/core/search/index_types.dart';
import 'package:dwino_ai/core/search/retrieval_index.dart';
import 'package:sqlite_async/sqlite_async.dart';

/// Bump when the tables change. A different stored value rebuilds the index from Firestore.
const int kIndexSchemaVersion = 1;

const String _schemaKey = 'schemaVersion';
const String _modelKey = 'embeddingModelVersion';
const String _checkpointPrefix = 'cp:';
const String _notePrefix = 'note:';

/// FTS5 `MATCH` expression for free text: every word quoted (so no operator can be injected), the last one as a
/// prefix, joined with OR so a longer query still finds partial matches and `bm25()` ranks the best ones first.
/// Null when the text holds no word.
String? buildFtsQuery(String text) {
  final words = RegExp(r'[\p{L}\p{N}]+', unicode: true).allMatches(text).map((m) => m.group(0)!).toList();
  if (words.isEmpty) return null;
  return [for (var i = 0; i < words.length; i++) '"${words[i]}"${i == words.length - 1 ? '*' : ''}'].join(' OR ');
}

class SqliteRetrievalIndex implements RetrievalIndex {
  final SqliteDatabase _db;
  final String _path;
  @override
  final bool wasReset;
  bool _closed = false;

  SqliteRetrievalIndex._(this._db, this._path, this.wasReset);

  /// Opens (and creates or rebuilds) the index [name]. [directory] is where native files go (default: application support); the web ignores it.
  static Future<SqliteRetrievalIndex> open(String name, {String? directory}) async {
    final path = await indexDatabasePath(name, directory: directory);
    final db = SqliteDatabase(
      path: path,
      options: const SqliteOptions(webSqliteOptions: WebSqliteOptions()),
    );
    await db.initialize();
    final reset = await _prepare(db);
    return SqliteRetrievalIndex._(db, path, reset);
  }

  /// Removes the index [name] (its data and its file) without keeping it open. Used at sign-out, when the open index
  /// is already closed.
  static Future<void> destroyNamed(String name, {String? directory}) async {
    final index = await open(name, directory: directory);
    await index.destroy();
  }

  /// An index on an already open database, for tests.
  static Future<SqliteRetrievalIndex> withDatabase(SqliteDatabase db) async =>
      SqliteRetrievalIndex._(db, '', await _prepare(db));

  static Future<bool> _prepare(SqliteDatabase db) async {
    await db.execute('CREATE TABLE IF NOT EXISTS meta(key TEXT PRIMARY KEY, value TEXT NOT NULL)');
    final stored = (await db.getOptional('SELECT value FROM meta WHERE key = ?', [_schemaKey]))?['value'] as String?;
    final isNew = stored == null;
    final reset = !isNew && stored != '$kIndexSchemaVersion';
    if (reset) await _dropAll(db);
    await _createTables(db);
    await db.execute('INSERT OR REPLACE INTO meta(key, value) VALUES(?, ?)', [_schemaKey, '$kIndexSchemaVersion']);
    return reset;
  }

  static Future<void> _dropAll(SqliteDatabase db) async {
    for (final sql in [
      'DROP TRIGGER IF EXISTS chunks_ai',
      'DROP TRIGGER IF EXISTS chunks_ad',
      'DROP TRIGGER IF EXISTS chunks_ad_vectors',
      'DROP TABLE IF EXISTS chunks_fts',
      'DROP TABLE IF EXISTS vectors',
      'DROP TABLE IF EXISTS chunks',
      'DELETE FROM meta',
    ]) {
      await db.execute(sql);
    }
  }

  static Future<void> _createTables(SqliteDatabase db) async {
    for (final sql in [
      '''CREATE TABLE IF NOT EXISTS chunks(
           id INTEGER PRIMARY KEY,
           doc_id TEXT NOT NULL,
           chunk_index INTEGER NOT NULL,
           text TEXT NOT NULL,
           kind TEXT NOT NULL,
           workspace_id TEXT NOT NULL,
           owner_id TEXT NOT NULL,
           date INTEGER NOT NULL,
           updated_at INTEGER NOT NULL,
           UNIQUE(doc_id, chunk_index))''',
      'CREATE INDEX IF NOT EXISTS chunks_scope ON chunks(workspace_id, kind, date)',
      'CREATE INDEX IF NOT EXISTS chunks_owner ON chunks(owner_id, kind)',
      '''CREATE VIRTUAL TABLE IF NOT EXISTS chunks_fts USING fts5(
           text, content='chunks', content_rowid='id', tokenize='unicode61 remove_diacritics 2')''',
      '''CREATE TRIGGER IF NOT EXISTS chunks_ai AFTER INSERT ON chunks BEGIN
           INSERT INTO chunks_fts(rowid, text) VALUES (new.id, new.text);
         END''',
      '''CREATE TRIGGER IF NOT EXISTS chunks_ad AFTER DELETE ON chunks BEGIN
           INSERT INTO chunks_fts(chunks_fts, rowid, text) VALUES('delete', old.id, old.text);
         END''',
      '''CREATE TABLE IF NOT EXISTS vectors(
           chunk_id INTEGER PRIMARY KEY,
           embedding BLOB NOT NULL,
           model_version TEXT NOT NULL)''',
      '''CREATE TRIGGER IF NOT EXISTS chunks_ad_vectors AFTER DELETE ON chunks BEGIN
           DELETE FROM vectors WHERE chunk_id = old.id;
         END''',
    ]) {
      await db.execute(sql);
    }
  }

  @override
  String get storage => indexStorageName;

  @override
  Future<void> replaceDocument(
    IndexDocument doc,
    List<String> chunks, {
    List<Float32List>? vectors,
    String? modelVersion,
  }) {
    if (vectors != null && (vectors.length != chunks.length || modelVersion == null)) {
      throw ArgumentError('one vector per chunk and a model version are required together');
    }
    return _db.writeTransaction((tx) async {
      await tx.execute('DELETE FROM chunks WHERE doc_id = ?', [doc.docId]);
      for (var i = 0; i < chunks.length; i++) {
        await tx.execute(
          'INSERT INTO chunks(doc_id, chunk_index, text, kind, workspace_id, owner_id, date, updated_at) '
          'VALUES(?, ?, ?, ?, ?, ?, ?, ?)',
          [
            doc.docId,
            i,
            chunks[i],
            doc.kind.code,
            doc.workspaceId,
            doc.ownerId,
            doc.date.microsecondsSinceEpoch,
            doc.updatedAt.microsecondsSinceEpoch,
          ],
        );
        if (vectors != null) {
          await tx.execute(
            'INSERT INTO vectors(chunk_id, embedding, model_version) VALUES(last_insert_rowid(), ?, ?)',
            [encodeVector(vectors[i]), modelVersion],
          );
        }
      }
    });
  }

  @override
  Future<void> removeDocument(String docId) => _db.execute('DELETE FROM chunks WHERE doc_id = ?', [docId]);

  @override
  Future<List<String>> chunkTexts(String docId) async {
    final rows = await _db.getAll('SELECT text FROM chunks WHERE doc_id = ? ORDER BY chunk_index', [docId]);
    return [for (final r in rows) r['text'] as String];
  }

  @override
  Future<void> updateDocumentMeta(IndexDocument doc) => _db.execute(
    'UPDATE chunks SET kind = ?, workspace_id = ?, owner_id = ?, date = ?, updated_at = ? WHERE doc_id = ?',
    [
      doc.kind.code,
      doc.workspaceId,
      doc.ownerId,
      doc.date.microsecondsSinceEpoch,
      doc.updatedAt.microsecondsSinceEpoch,
      doc.docId,
    ],
  );

  @override
  Future<int> removeWorkspacesExcept(Set<String> keep) {
    if (keep.isEmpty) throw ArgumentError('keep must not be empty');
    return _db.writeTransaction((tx) async {
      final marks = List.filled(keep.length, '?').join(', ');
      final count =
          (await tx.get('SELECT COUNT(*) AS n FROM chunks WHERE workspace_id NOT IN ($marks)', keep.toList()))['n']
              as int;
      if (count > 0) await tx.execute('DELETE FROM chunks WHERE workspace_id NOT IN ($marks)', keep.toList());
      return count;
    });
  }

  @override
  Future<void> removeDocuments({String? workspaceId, String? ownerId, IndexKind? kind}) {
    final where = <String>[];
    final args = <Object?>[];
    if (workspaceId != null) {
      where.add('workspace_id = ?');
      args.add(workspaceId);
    }
    if (ownerId != null) {
      where.add('owner_id = ?');
      args.add(ownerId);
    }
    if (kind != null) {
      where.add('kind = ?');
      args.add(kind.code);
    }
    if (where.isEmpty) throw ArgumentError('removeDocuments needs at least one field');
    return _db.execute('DELETE FROM chunks WHERE ${where.join(' AND ')}', args);
  }

  /// SQL conditions and arguments for [filter], on the table alias `c`.
  (List<String>, List<Object?>) _where(SearchFilter filter) {
    final where = <String>[];
    final args = <Object?>[];
    if (filter.workspaceId != null) {
      where.add('c.workspace_id = ?');
      args.add(filter.workspaceId);
    }
    final kinds = filter.kinds;
    if (kinds != null) {
      if (kinds.isEmpty) {
        where.add('0');
      } else {
        where.add('c.kind IN (${List.filled(kinds.length, '?').join(', ')})');
        args.addAll(kinds.map((k) => k.code));
      }
    }
    if (filter.from != null) {
      where.add('c.date >= ?');
      args.add(filter.from!.microsecondsSinceEpoch);
    }
    if (filter.to != null) {
      where.add('c.date <= ?');
      args.add(filter.to!.microsecondsSinceEpoch);
    }
    return (where, args);
  }

  SearchHit _hit(Map<String, Object?> row, double score, MatchKind match) => SearchHit(
    docId: row['doc_id'] as String,
    chunkIndex: row['chunk_index'] as int,
    text: row['text'] as String,
    kind: IndexKind.fromCode(row['kind'] as String) ?? IndexKind.observation,
    workspaceId: row['workspace_id'] as String,
    date: DateTime.fromMicrosecondsSinceEpoch(row['date'] as int, isUtc: true),
    score: score,
    match: match,
  );

  /// Keeps the best-ranked chunk of each document, in order, up to [limit].
  List<SearchHit> _onePerDocument(Iterable<SearchHit> ranked, int limit) {
    final seen = <String>{};
    final out = <SearchHit>[];
    for (final hit in ranked) {
      if (seen.add(hit.docId)) out.add(hit);
      if (out.length == limit) break;
    }
    return out;
  }

  @override
  Future<List<SearchHit>> searchKeyword(String query, {SearchFilter filter = SearchFilter.none, int limit = 10}) async {
    final fts = buildFtsQuery(query);
    if (fts == null || limit <= 0) return const [];
    final (where, args) = _where(filter);
    final rows = await _db.getAll(
      'SELECT c.doc_id, c.chunk_index, c.text, c.kind, c.workspace_id, c.date, bm25(chunks_fts) AS rank '
      'FROM chunks_fts JOIN chunks c ON c.id = chunks_fts.rowid '
      'WHERE chunks_fts MATCH ? ${where.map((w) => 'AND $w').join(' ')} '
      'ORDER BY rank LIMIT ?',
      [fts, ...args, limit * 8],
    );
    // bm25() is lower for better matches, so the score is its negation.
    return _onePerDocument(rows.map((r) => _hit(r, -(r['rank'] as num).toDouble(), MatchKind.keyword)), limit);
  }

  @override
  Future<List<SearchHit>> searchSemantic(
    Float32List query, {
    required String modelVersion,
    SearchFilter filter = SearchFilter.none,
    int limit = 10,
  }) async {
    if (limit <= 0) return const [];
    final (where, args) = _where(filter);
    final rows = await _db.getAll(
      'SELECT c.doc_id, c.chunk_index, c.text, c.kind, c.workspace_id, c.date, v.embedding AS embedding '
      'FROM vectors v JOIN chunks c ON c.id = v.chunk_id '
      'WHERE v.model_version = ? ${where.map((w) => 'AND $w').join(' ')}',
      [modelVersion, ...args],
    );
    final scored = <SearchHit>[];
    for (final row in rows) {
      final score = cosineSimilarity(query, decodeVector(row['embedding'] as Uint8List));
      scored.add(_hit(row, score, MatchKind.semantic));
    }
    scored.sort((a, b) => b.score.compareTo(a.score));
    return _onePerDocument(scored, limit);
  }

  @override
  Future<List<SearchHit>> documentsByDate({SearchFilter filter = SearchFilter.none, int limit = 10}) async {
    if (limit <= 0) return const [];
    final (where, args) = _where(filter);
    final rows = await _db.getAll(
      'SELECT c.doc_id, c.chunk_index, c.text, c.kind, c.workspace_id, c.date FROM chunks c '
      '${where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}'} '
      'ORDER BY c.date DESC, c.doc_id, c.chunk_index LIMIT ?',
      [...args, limit * 8],
    );
    return _onePerDocument(rows.map((r) => _hit(r, 0, MatchKind.keyword)), limit);
  }

  @override
  Future<List<PendingChunk>> chunksWithoutVectors(String modelVersion, {int limit = 16}) async {
    final rows = await _db.getAll(
      'SELECT c.id, c.text FROM chunks c '
      'LEFT JOIN vectors v ON v.chunk_id = c.id AND v.model_version = ? '
      'WHERE v.chunk_id IS NULL ORDER BY c.updated_at, c.id LIMIT ?',
      [modelVersion, limit],
    );
    return [for (final r in rows) PendingChunk(r['id'] as int, r['text'] as String)];
  }

  @override
  Future<void> setVectors(Map<int, Float32List> vectors, String modelVersion) {
    if (vectors.isEmpty) return Future.value();
    return _db.writeTransaction((tx) async {
      for (final e in vectors.entries) {
        // A chunk that was replaced meanwhile no longer exists; its vector is dropped silently.
        await tx.execute(
          'INSERT OR REPLACE INTO vectors(chunk_id, embedding, model_version) '
          'SELECT id, ?, ? FROM chunks WHERE id = ?',
          [encodeVector(e.value), modelVersion, e.key],
        );
      }
    });
  }

  @override
  Future<bool> adoptEmbeddingModel(String? modelVersion) {
    return _db.writeTransaction((tx) async {
      final stored = (await tx.getOptional('SELECT value FROM meta WHERE key = ?', [_modelKey]))?['value'] as String?;
      if (stored == modelVersion) return false;
      await tx.execute('DELETE FROM vectors');
      if (modelVersion == null) {
        await tx.execute('DELETE FROM meta WHERE key = ?', [_modelKey]);
      } else {
        await tx.execute('INSERT OR REPLACE INTO meta(key, value) VALUES(?, ?)', [_modelKey, modelVersion]);
      }
      return true;
    });
  }

  @override
  Future<int> chunkCount() async => (await _db.get('SELECT COUNT(*) AS n FROM chunks'))['n'] as int;

  @override
  Future<int> vectorCount(String modelVersion) async =>
      (await _db.get('SELECT COUNT(*) AS n FROM vectors WHERE model_version = ?', [modelVersion]))['n'] as int;

  @override
  Future<DateTime?> checkpoint(String key) async {
    final row = await _db.getOptional('SELECT value FROM meta WHERE key = ?', ['$_checkpointPrefix$key']);
    final micros = int.tryParse((row?['value'] as String?) ?? '');
    return micros == null ? null : DateTime.fromMicrosecondsSinceEpoch(micros, isUtc: true);
  }

  @override
  Future<void> setCheckpoint(String key, DateTime value) => _db.execute(
    'INSERT OR REPLACE INTO meta(key, value) VALUES(?, ?)',
    ['$_checkpointPrefix$key', '${value.microsecondsSinceEpoch}'],
  );

  @override
  Future<void> clearCheckpoints() => _db.execute('DELETE FROM meta WHERE key LIKE ?', ['$_checkpointPrefix%']);

  @override
  Future<String?> readNote(String key) async =>
      (await _db.getOptional('SELECT value FROM meta WHERE key = ?', ['$_notePrefix$key']))?['value'] as String?;

  @override
  Future<void> writeNote(String key, String value) =>
      _db.execute('INSERT OR REPLACE INTO meta(key, value) VALUES(?, ?)', ['$_notePrefix$key', value]);

  @override
  Future<void> clearAll() => _db.writeTransaction((tx) async {
    await tx.execute('DELETE FROM chunks');
    await tx.execute('DELETE FROM meta WHERE key LIKE ?', ['$_checkpointPrefix%']);
  });

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _db.close();
  }

  @override
  Future<void> destroy() async {
    if (!_closed) {
      // The web has no file to delete from here, so the data is dropped first on every platform.
      try {
        await _dropAll(_db);
        await _db.execute('VACUUM');
      } catch (_) {
        // The file is deleted below where there is one.
      }
    }
    await close();
    await deleteIndexDatabase(_path);
  }
}
