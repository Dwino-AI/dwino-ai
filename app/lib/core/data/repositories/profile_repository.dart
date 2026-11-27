import 'dart:typed_data';

import 'package:dwino_ai/core/data/converters/versioned.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/models/user_models.dart';

/// Reads and updates the User_Profile, its consent records and onboarding state.
abstract interface class ProfileRepository {
  /// The profile, from the local cache first, then the server. Null when the user has none yet.
  Stream<Versioned<UserProfile>?> watch(String uid);

  Future<Versioned<UserProfile>?> get(String uid, {bool fromServer = false});

  /// Creates the profile (whole-document write, create only).
  Future<void> create(UserProfile profile);

  /// Sends only the given fields, so fields this app version does not know are never overwritten.
  /// `birthYear` and `birthMonth` are write-once: the rules reject a change once set.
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
  });

  /// Saves the look the user chose. Fire and forget: when the device is offline the write is queued and its future
  /// completes only after the server acknowledged it, so UI code must not await it.
  Future<void> updateUiStyle(String uid, UiStyle style);

  /// Irreversible: starts account deletion and blocks new AI requests.
  Future<void> markDeletionPending(String uid);

  Future<List<ConsentRecord>> consents(String uid);

  /// Appends a consent record and returns its id.
  Future<String> addConsent(String uid, ConsentRecord record);

  Future<void> withdrawConsent(String uid, String consentId);
}
