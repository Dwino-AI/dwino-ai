import 'package:dwino_ai/core/data/models/user_models.dart';

/// How long a deletion tombstone lives (the Firestore TTL policy on `purgeAt` removes it afterwards).
const Duration kTombstoneTtl = Duration(days: 30);

/// The tombstone that tells the index sync that [docId] of [collection] was deleted. `updatedAt` is the server
/// timestamp (the converter writes the sentinel while it is null).
Tombstone newTombstone(String collection, String docId, DateTime now) =>
    Tombstone(id: '', collection: collection, docId: docId, purgeAt: now.toUtc().add(kTombstoneTtl));
