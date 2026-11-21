import 'package:dwino_ai/core/data/converters/versioned.dart';
import 'package:dwino_ai/core/data/models/user_models.dart';
import 'package:dwino_ai/core/data/repositories/repository_providers.dart';
import 'package:dwino_ai/features/auth/auth_snapshot.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderListenableSelect;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part '../../generated/core/state/user_providers.g.dart';

/// The uid of the signed-in user, or null. Providers below rebuild (and drop their listeners) when it changes.
@Riverpod(keepAlive: true)
String? currentUid(Ref ref) => ref.watch(authSnapshotProvider.select((s) => s.value?.uid));

/// The User_Profile of the signed-in user, cache first. Null while signed out or before onboarding wrote it.
@Riverpod(keepAlive: true)
Stream<Versioned<UserProfile>?> currentProfile(Ref ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return Stream.value(null);
  return ref.watch(profileRepositoryProvider).watch(uid);
}

/// Consent records of the signed-in user. Invalidate after adding one.
@Riverpod(keepAlive: true)
Future<List<ConsentRecord>> currentConsents(Ref ref) async {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return const [];
  return ref.watch(profileRepositoryProvider).consents(uid);
}
