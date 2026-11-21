import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dwino_ai/core/config/app_config_provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part '../../generated/core/services/firestore_provider.g.dart';

/// The flavor's Firestore database. Settings are applied once by `bootstrap()` before first use.
@Riverpod(keepAlive: true)
FirebaseFirestore firestore(Ref ref) {
  final config = ref.watch(appConfigProvider);
  return FirebaseFirestore.instanceFor(app: Firebase.app(), databaseId: config.firestoreDatabaseId);
}
