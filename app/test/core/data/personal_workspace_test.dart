import 'package:dwino_ai/core/data/refs/firestore_refs.dart';
import 'package:dwino_ai/core/data/repositories/firestore/firestore_workspace_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the Personal_Workspace batch writes a zero balance and no ledger entry, and a retry changes nothing', () async {
    final db = FakeFirebaseFirestore();
    final repo = FirestoreWorkspaceRepository(FirestoreRefs(db));
    await repo.ensurePersonalWorkspace('u1', name: 'Ada');
    final balance = await db.doc('workspaces/p-u1/balance/current').get();
    expect(balance.data()?['availableMicro'], 0);
    expect(balance.data()?['lastEntryId'], '');
    expect((await db.collection('workspaces/p-u1/ledger').get()).docs, isEmpty);
    expect((await db.doc('workspaces/p-u1/members/u1').get()).data()?['role'], 'owner');
    // A retry after a partial failure or a second device does nothing.
    await db.doc('workspaces/p-u1/balance/current').update({'availableMicro': 5});
    await repo.ensurePersonalWorkspace('u1', name: 'Ada');
    expect((await db.doc('workspaces/p-u1/balance/current').get()).data()?['availableMicro'], 5);
    expect(await repo.personalWorkspaceExists('u1'), isTrue);
  });
}
