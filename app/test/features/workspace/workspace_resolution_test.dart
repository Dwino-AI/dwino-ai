import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/features/workspace/workspace_resolution.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

const _personal = 'p-u1';
const _ids = [null, _personal, 't-1', 't-2', 'gone'];

void main() {
  // Feature: dwino-ai-platform, Property 56: Workspace resolution and session start guard
  property('Feature: dwino-ai-platform, Property 56: Workspace resolution and session start guard (resolution)', () {
    final memberSets = constantFrom<Set<String>>([
      {},
      {'t-1'},
      {'t-1', 't-2'},
      {_personal, 't-2'},
    ]);
    forAll(combine3(constantFrom(_ids), constantFrom(_ids), memberSets), (v) {
      final (routed, persisted, members) = v;
      final r = resolveActiveWorkspace(
        routed: routed,
        persisted: persisted,
        memberships: members,
        personalId: _personal,
      );
      bool valid(String? id) => id != null && (id == _personal || members.contains(id));
      if (valid(routed)) {
        expect(r.workspaceId, routed);
        expect(r.fellBackWithNotice, isFalse);
      } else if (valid(persisted)) {
        expect(r.workspaceId, persisted);
        expect(r.fellBackWithNotice, isFalse);
      } else {
        expect(r.workspaceId, _personal);
        expect(r.fellBackWithNotice, persisted != null);
      }
      // Never a workspace the user cannot open.
      expect(valid(r.workspaceId), isTrue);
    });
  });

  property('Feature: dwino-ai-platform, Property 56: Workspace resolution and session start guard (session start)', () {
    forAll(combine2(constantFrom(WorkspaceType.values), boolean()), (v) {
      final (type, assigned) = v;
      final allowed = canStartSession(type: type, hasAssignmentForStudent: assigned);
      expect(allowed, switch (type) {
        WorkspaceType.personal => true,
        WorkspaceType.teacher => assigned,
        WorkspaceType.unknown => false,
      });
    });
  });
}
