import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dwino_ai/core/data/converters/versioned.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/models/user_models.dart';
import 'package:dwino_ai/core/data/refs/firestore_refs.dart';
import 'package:dwino_ai/core/data/repositories/firestore/firestore_cursor.dart';
import 'package:dwino_ai/core/data/repositories/profile_repository.dart';

class FirestoreProfileRepository implements ProfileRepository {
  final FirestoreRefs _refs;
  FirestoreProfileRepository(this._refs);

  DocumentReference<Versioned<UserProfile>> _doc(String uid) => _refs.users.doc(uid);

  @override
  Stream<Versioned<UserProfile>?> watch(String uid) => _doc(uid).snapshots().map((s) => s.data());

  @override
  Future<Versioned<UserProfile>?> get(String uid, {bool fromServer = false}) async =>
      (await _doc(uid).get(sourceOptions(fromServer))).data();

  @override
  Future<void> create(UserProfile profile) => _doc(profile.uid).set(Current(profile));

  @override
  Future<void> update(
    String uid, {
    String? displayName,
    Uint8List? avatar,
    int? birthYear,
    int? birthMonth,
    String? locale,
    InferencePreference? inferencePreference,
    UiStyle? uiStyle,
    bool? onboardingComplete,
    String? lastActiveWorkspaceId,
  }) {
    final changes = <String, Object?>{
      'displayName': ?displayName,
      'avatar': ?(avatar == null ? null : Blob(avatar)),
      'birthYear': ?birthYear,
      'birthMonth': ?birthMonth,
      'locale': ?locale,
      'inferencePreference': ?(inferencePreference == null ? null : wireName(inferencePreference)),
      'uiStyle': ?uiStyle?.wire,
      'onboardingComplete': ?onboardingComplete,
      'lastActiveWorkspaceId': ?lastActiveWorkspaceId,
    };
    if (changes.isEmpty) return Future.value();
    return _refs.db.doc('users/$uid').update({...changes, 'updatedAt': FieldValue.serverTimestamp()});
  }

  @override
  Future<void> updateUiStyle(String uid, UiStyle style) => update(uid, uiStyle: style);

  @override
  Future<void> markDeletionPending(String uid) =>
      _refs.db.doc('users/$uid').update({'deletionPending': true, 'updatedAt': FieldValue.serverTimestamp()});

  @override
  Future<List<ConsentRecord>> consents(String uid) async => [
    for (final d in (await _refs.consents(uid).get()).docs) d.data(),
  ];

  @override
  Future<String> addConsent(String uid, ConsentRecord record) async => (await _refs.consents(uid).add(record)).id;

  @override
  Future<void> withdrawConsent(String uid, String consentId) =>
      // The rules allow only `withdrawnAt` to change on a consent record.
      _refs.db.doc('users/$uid/consents/$consentId').update({'withdrawnAt': FieldValue.serverTimestamp()});
}
