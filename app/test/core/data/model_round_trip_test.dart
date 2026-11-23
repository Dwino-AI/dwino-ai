import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dwino_ai/core/data/converters/versioned.dart';
import 'package:dwino_ai/core/data/models/content_models.dart';
import 'package:dwino_ai/core/data/models/credit_models.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/models/session_event.dart';
import 'package:dwino_ai/core/data/models/session_models.dart';
import 'package:dwino_ai/core/data/models/user_models.dart';
import 'package:dwino_ai/core/data/models/workspace_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

import '../../helpers/model_gen.dart';

Arbitrary<int> seeds() => integer(min: 0, max: 1 << 30);

/// toJson, then fromJson with the document id re-injected (as the typed references do).
void roundTrip<T>(
  String name,
  T Function(ModelGen g) make,
  Map<String, Object?> Function(T v) toJson,
  T Function(Map<String, Object?> json) fromJson,
  String Function(T v)? idOf,
) {
  // Feature: dwino-ai-platform, Property 60: Typed model round trip and tolerance
  property('Feature: dwino-ai-platform, Property 60: $name serialises to the stored map and parses back equal', () {
    forAll(seeds(), (seed) {
      final value = make(ModelGen(seed));
      final stored = toJson(value);
      expect(stored.containsKey('id'), isFalse, reason: 'the document id is not stored as a field');
      final parsed = fromJson({...stored, if (idOf != null) 'id': idOf(value)});
      expect(parsed, value);
      // Stored values are Firestore types, never base64 text.
      for (final v in stored.values) {
        expect(v is String && v.length > 4096, isFalse);
      }
    });
  });
}

void main() {
  roundTrip<UserProfile>('UserProfile', (g) => g.userProfile(), (v) => v.toJson(), UserProfile.fromJson, null);
  roundTrip<ConsentRecord>(
    'ConsentRecord',
    (g) => g.consentRecord(),
    (v) => v.toJson(),
    ConsentRecord.fromJson,
    (v) => v.id,
  );
  roundTrip<StudentMemory>('StudentMemory', (g) => g.studentMemory(), (v) => v.toJson(), StudentMemory.fromJson, null);
  roundTrip<Tombstone>('Tombstone', (g) => g.tombstone(), (v) => v.toJson(), Tombstone.fromJson, (v) => v.id);
  roundTrip<Workspace>('Workspace', (g) => g.workspace(), (v) => v.toJson(), Workspace.fromJson, (v) => v.id);
  roundTrip<Membership>('Membership', (g) => g.membership(), (v) => v.toJson(), Membership.fromJson, (v) => v.id);
  roundTrip<Balance>('Balance', (g) => g.balance(), (v) => v.toJson(), Balance.fromJson, null);
  roundTrip<LimitsDocument>(
    'LimitsDocument',
    (g) => g.limitsDocument(),
    (v) => v.toJson(),
    LimitsDocument.fromJson,
    null,
  );
  roundTrip<LedgerEntry>('LedgerEntry', (g) => g.ledgerEntry(), (v) => v.toJson(), LedgerEntry.fromJson, (v) => v.id);
  roundTrip<DailyUsage>('DailyUsage', (g) => g.dailyUsage(), (v) => v.toJson(), DailyUsage.fromJson, (v) => v.id);
  roundTrip<TutorSession>(
    'TutorSession',
    (g) => g.tutorSession(),
    (v) => v.toJson(),
    TutorSession.fromJson,
    (v) => v.id,
  );
  roundTrip<CompanionResult>(
    'CompanionResult',
    (g) => g.companionResult(),
    (v) => v.toJson(),
    CompanionResult.fromJson,
    (v) => v.id,
  );
  roundTrip<SessionSummary>(
    'SessionSummary',
    (g) => g.sessionSummary(),
    (v) => v.toJson(),
    SessionSummary.fromJson,
    (v) => v.id,
  );

  // Feature: dwino-ai-platform, Property 26: Session event serialisation round trip
  property('Feature: dwino-ai-platform, Property 26: Every Session_Event kind serialises and parses back equal', () {
    forAll(combine2(seeds(), integer(min: 0, max: 7)), (v) {
      final (seed, kind) = v;
      final event = ModelGen(seed).sessionEvent(kind);
      final stored = event.toJson();
      expect(stored['kind'], event.payload.kind);
      expect(stored['heavy'], event.isHeavy);
      final parsed = SessionEvent.fromJson({...stored, 'id': event.id});
      expect(parsed, event);
      expect(parsed.expectedId, event.id);
    });
  });

  group('tolerance', () {
    test('unknown enum values parse to unknown and never throw', () {
      final profile = UserProfile.fromJson({
        'uid': 'u',
        'displayName': 'A',
        'inferencePreference': 'quantum',
        'schemaVersion': 1,
      });
      expect(profile.inferencePreference, InferencePreference.unknown);

      final entry = LedgerEntry.fromJson({
        'id': 'r:settle',
        'type': 'teleport',
        'amountMicro': -5,
        'balanceAfterMicro': 1,
        'reason': 'mystery',
        'requestId': 'r',
        'actorId': 'u',
      });
      expect(entry.type, LedgerEntryType.unknown);
      expect(entry.reason, LedgerReason.unknown);

      final turn = EventPayload.fromJson({
        'kind': 'student_turn',
        'durationMs': 5,
        'tier': 'T9',
        'transcriptStatus': 'weird',
      });
      expect((turn as StudentTurnPayload).tier, EncoderTier.unknown);
      expect(turn.transcriptStatus, TranscriptStatus.unknown);
    });

    test('unknown extra fields are ignored when parsing', () {
      final session = TutorSession.fromJson({
        'id': 's',
        'workspaceId': 'p-u',
        'ownerId': 'u',
        'title': 't',
        'futureField': {'nested': true},
      });
      expect(session.title, 't');
      expect(session.toJson().containsKey('futureField'), isFalse);
    });

    test('an unknown event kind keeps the raw map and is written back unchanged', () {
      final raw = {
        'id': '0000000007',
        'ownerId': 'u',
        'deviceId': 'd',
        'seq': 7,
        't': 3,
        'kind': 'hologram',
        'heavy': false,
        'payload2': [1, 2, 3],
      };
      final event = SessionEvent.fromJson(raw);
      expect(event.payload, isA<UnknownPayload>());
      expect(event.payload.kind, 'hologram');
      expect(event.seq, 7);
      expect(event.toJson(), raw);
    });

    test('a schema version above the supported one yields Forward, which cannot be decoded as current', () {
      final data = {'uid': 'u', 'displayName': 'A', 'schemaVersion': kSupportedSchemaVersion + 1, 'unheardOf': 1};
      final decoded = Versioned.decode<UserProfile>(data, UserProfile.fromJson);
      expect(decoded, isA<Forward<UserProfile>>());
      expect(decoded.valueOrNull, isNull);
      expect((decoded as Forward<UserProfile>).raw['unheardOf'], 1);

      final current = Versioned.decode<UserProfile>({...data, 'schemaVersion': 1}, UserProfile.fromJson);
      expect(current.valueOrNull?.displayName, 'A');
      // A missing schemaVersion counts as version 1.
      expect(Versioned.decode<UserProfile>({'uid': 'u', 'displayName': 'A'}, UserProfile.fromJson).isForward, isFalse);
    });

    test('server timestamp fields: null is written as the sentinel and reads back as null while pending', () {
      const session = TutorSession(id: 's', workspaceId: 'w', ownerId: 'u', title: 't');
      final stored = session.toJson();
      expect(stored['createdAt'], isA<FieldValue>());
      expect(stored['updatedAt'], isA<FieldValue>());
      final pending = TutorSession.fromJson({
        'id': 's',
        'workspaceId': 'w',
        'ownerId': 'u',
        'title': 't',
        'createdAt': null,
      });
      expect(pending.createdAt, isNull);
    });

    test('optional fields are omitted when null, so rules checks like `thumbnail in data` stay valid', () {
      const session = TutorSession(id: 's', workspaceId: 'w', ownerId: 'u', title: 't');
      final stored = session.toJson();
      expect(stored.containsKey('thumbnail'), isFalse);
      expect(stored.containsKey('assignmentId'), isFalse);
      expect(stored.containsKey('lease'), isFalse);
      final profile = const UserProfile(uid: 'u', displayName: 'A').toJson();
      expect(profile.containsKey('deletionPending'), isFalse);
      expect(profile.containsKey('avatar'), isFalse);
    });

    test('wireName matches the names json_serializable writes', () {
      for (final v in InferencePreference.values) {
        final stored = UserProfile(uid: 'u', displayName: 'A', inferencePreference: v).toJson()['inferencePreference'];
        expect(wireName(v), stored);
      }
      for (final v in LedgerReason.values.where((e) => e != LedgerReason.unknown)) {
        final stored = LedgerEntry(
          id: 'i',
          type: LedgerEntryType.settle,
          amountMicro: -1,
          balanceAfterMicro: 0,
          reason: v,
          requestId: 'r',
          actorId: 'u',
        ).toJson()['reason'];
        expect(wireName(v), stored);
      }
    });

    test('a new balance starts at zero with no ledger entry', () {
      final fresh = Balance.fromJson({'availableMicro': 0});
      expect(fresh.availableMicro, 0);
      expect(fresh.lastEntryId, '');
      expect(fresh.toJson()['lastEntryId'], '');
    });

    test('ledger ids follow {requestId}:{type}', () {
      expect(LedgerEntry.idFor('req1', LedgerEntryType.settle), 'req1:settle');
      expect(LedgerEntry.idFor('req1', LedgerEntryType.lateAdjustment), 'req1:late_adjustment');
      expect(Workspace.personalId('abc'), 'p-abc');
    });
  });
}
