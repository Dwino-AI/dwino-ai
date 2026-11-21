import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/refs/firestore_refs.dart';
import 'package:dwino_ai/core/data/repositories/credit_request_repository.dart';
import 'package:dwino_ai/core/data/repositories/firestore/firestore_credit_request_repository.dart';
import 'package:dwino_ai/features/credits/credit_request_policy.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

CreditRequestInputs _in({
  int balance = 0,
  CreditRequestStatus? status,
  bool minor = false,
  bool flag = true,
  bool online = true,
  bool personal = true,
}) => CreditRequestInputs(
  availableMicro: balance,
  status: status,
  needsParentalConsent: minor,
  flagOn: flag,
  online: online,
  personal: personal,
);

void main() {
  group('CreditRequestPolicy', () {
    test('offers the form with no credits and no request', () {
      expect(CreditRequestPolicy.entry(_in()), CreditRequestEntry.available);
      expect(CreditRequestPolicy.canSubmit(_in()), isTrue);
    });
    test('one open request at a time', () {
      expect(CreditRequestPolicy.entry(_in(status: CreditRequestStatus.pending)), CreditRequestEntry.pending);
      expect(
        CreditRequestPolicy.entry(_in(balance: 5, status: CreditRequestStatus.pending)),
        CreditRequestEntry.pending,
      );
      expect(CreditRequestPolicy.canSubmit(_in(status: CreditRequestStatus.pending)), isFalse);
    });
    test('a decided request can be followed by a new one', () {
      expect(CreditRequestPolicy.entry(_in(status: CreditRequestStatus.rejected)), CreditRequestEntry.rejected);
      expect(CreditRequestPolicy.canSubmit(_in(status: CreditRequestStatus.rejected)), isTrue);
      expect(CreditRequestPolicy.entry(_in(status: CreditRequestStatus.approved)), CreditRequestEntry.approved);
      expect(CreditRequestPolicy.canSubmit(_in(status: CreditRequestStatus.approved)), isTrue);
    });
    test('blocked below the Consent_Age without consent, before anything else', () {
      expect(CreditRequestPolicy.entry(_in(minor: true, flag: false)), CreditRequestEntry.blockedNeedsConsent);
      expect(CreditRequestPolicy.canSubmit(_in(minor: true)), isFalse);
    });
    test('the flag off shows the entry as unavailable', () {
      expect(CreditRequestPolicy.entry(_in(flag: false)), CreditRequestEntry.unavailableFlag);
      expect(CreditRequestPolicy.canSubmit(_in(flag: false)), isFalse);
    });
    test('offline disables submission', () {
      expect(CreditRequestPolicy.entry(_in(online: false)), CreditRequestEntry.offline);
      expect(CreditRequestPolicy.canSubmit(_in(online: false)), isFalse);
    });
    test('hidden with credits, and outside the Personal_Workspace', () {
      expect(CreditRequestPolicy.entry(_in(balance: 1)), CreditRequestEntry.hidden);
      expect(CreditRequestPolicy.entry(_in(personal: false)), CreditRequestEntry.hidden);
    });
    test('the dialog after onboarding is offered once, only with no request', () {
      expect(CreditRequestPolicy.offerAfterOnboarding(_in(), alreadyShown: false), isTrue);
      expect(CreditRequestPolicy.offerAfterOnboarding(_in(), alreadyShown: true), isFalse);
      expect(
        CreditRequestPolicy.offerAfterOnboarding(_in(status: CreditRequestStatus.rejected), alreadyShown: false),
        isFalse,
      );
      expect(CreditRequestPolicy.offerAfterOnboarding(_in(balance: 9), alreadyShown: false), isFalse);
    });
    test('field bounds', () {
      expect(CreditRequestPolicy.purposeError('  '), isNotNull);
      expect(CreditRequestPolicy.purposeError('a' * 500), isNull);
      expect(CreditRequestPolicy.purposeError('a' * 501), isNotNull);
      expect(CreditRequestPolicy.organizationError('a' * 121), isNotNull);
    });
  });

  group('FirestoreCreditRequestRepository', () {
    late FakeFirebaseFirestore db;
    late FirestoreCreditRequestRepository repo;
    setUp(() {
      db = FakeFirebaseFirestore();
      repo = FirestoreCreditRequestRepository(FirestoreRefs(db));
    });
    test('submits a pending request with attempt 1 and only the allowed fields', () async {
      await repo.submit(workspaceId: 'p-u1', requesterId: 'u1', purpose: ' Homework ', organization: ' ');
      final data = (await db.doc('creditRequests/p-u1').get()).data()!;
      expect(data.keys.toSet(), {
        'workspaceId',
        'requesterId',
        'purpose',
        'status',
        'attempt',
        'schemaVersion',
        'createdAt',
        'updatedAt',
      });
      expect((data['purpose'], data['status'], data['attempt']), ('Homework', 'pending', 1));
    });
    test('refuses a second submission while pending', () async {
      await repo.submit(workspaceId: 'p-u1', requesterId: 'u1', purpose: 'A');
      await expectLater(
        repo.submit(workspaceId: 'p-u1', requesterId: 'u1', purpose: 'B'),
        throwsA(isA<CreditRequestRejected>()),
      );
    });
    test('a resubmission after a decision is a clean pending document with the next attempt', () async {
      await repo.submit(workspaceId: 'p-u1', requesterId: 'u1', purpose: 'A', organization: 'School');
      await db.doc('creditRequests/p-u1').update({
        'status': 'rejected',
        'decisionNote': 'Tell us more',
        'grantedMicro': 0,
      });
      expect((await repo.get('p-u1'))!.decisionNote, 'Tell us more');
      await repo.submit(workspaceId: 'p-u1', requesterId: 'u1', purpose: 'B');
      final data = (await db.doc('creditRequests/p-u1').get()).data()!;
      expect((data['status'], data['attempt'], data['purpose']), ('pending', 2, 'B'));
      expect(
        data.containsKey('decisionNote') || data.containsKey('grantedMicro') || data.containsKey('organization'),
        isFalse,
      );
    });
    test('rejects text out of bounds', () async {
      await expectLater(
        repo.submit(workspaceId: 'p-u1', requesterId: 'u1', purpose: ''),
        throwsA(isA<CreditRequestRejected>()),
      );
      await expectLater(
        repo.submit(workspaceId: 'p-u1', requesterId: 'u1', purpose: 'x', organization: 'o' * 121),
        throwsA(isA<CreditRequestRejected>()),
      );
    });
  });
}
