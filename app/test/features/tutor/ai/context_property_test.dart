import 'package:dwino_ai/features/tutor/ai/context_builder.dart';
import 'package:dwino_ai/features/tutor/ai/tutor_prompt.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

void main() {
  final locale = constantFrom(['en', 'fr', 'pt-BR', 'zh-Hans', 'de']);
  // Distinct days, so "newest first" is well defined.
  final days = list(integer(min: 0, max: 400), maxLength: 8, unique: true);

  // Feature: dwino-ai-platform, Property 15: Context includes required Tutor inputs
  property('Feature: dwino-ai-platform, Property 15: locale, the last three observations (newest first), the current one, and memory only in a Personal_Workspace', () {
    forAll(
      combine4(
        locale,
        days,
        combine2(boolean(), constantFrom<String?>([null, '', '  ', 'MEM-likes-graphs'])),
        combine2(boolean(), integer(min: 0, max: 3)),
      ),
      (v) async {
        final (tag, ds, (personal, memory), (currentSet, _)) = v;
        final past = [for (final d in ds) DatedObservation(DateTime.utc(2026).add(Duration(days: d)), 'OBS<$d>')];
        final current = currentSet ? 'CURRENT-observation' : '';
        final prompt = await const ContextBuilder().build(
          ContextInput(
            locale: tag,
            personalWorkspace: personal,
            studentMemory: memory,
            pastObservations: past,
            observation: current,
            history: const [],
          ),
        );
        final s = prompt.systemInstruction;
        expect(s, startsWith(kTutorPrompt.trim()));
        expect(s, contains('"$tag"'));

        // Exactly the three newest sessions, newest first.
        final newest = ([...ds]..sort((a, b) => b.compareTo(a))).take(3).toList();
        final positions = [for (final d in newest) s.indexOf('OBS<$d>')];
        expect(positions.every((p) => p >= 0), isTrue);
        expect([...positions]..sort(), positions, reason: 'newest first');
        for (final d in ds.where((d) => !newest.contains(d))) {
          expect(s, isNot(contains('OBS<$d>')));
        }
        expect(s.contains('CURRENT-observation'), currentSet);

        // The memory appears exactly when the Workspace is personal and the memory is not empty.
        final hasMemory = personal && memory != null && memory.trim().isNotEmpty;
        expect(s.contains('MEM-likes-graphs'), hasMemory && memory == 'MEM-likes-graphs');
        expect(s.contains('Student memory'), hasMemory);
        // Release 1 passes no guidance.
        expect(s, isNot(contains('Teacher guidance')));
        // The memory tool is offered only with a memory to keep.
        expect(prompt.tools.any((t) => t.name == 'update_memory'), personal);
      },
    );
  });

  property('Feature: dwino-ai-platform, Property 15: guidance appears exactly when it is given', () {
    forAll(combine2(boolean(), boolean()), (v) async {
      final (given, personal) = v;
      final prompt = await const ContextBuilder().build(
        ContextInput(
          locale: 'en',
          personalWorkspace: personal,
          history: const [],
          guidance: given ? const WorkspaceGuidance(instructions: 'GUIDE-me', referenceTexts: ['REF-text']) : null,
        ),
      );
      expect(prompt.systemInstruction.contains('GUIDE-me'), given);
      expect(prompt.systemInstruction.contains('REF-text'), given);
    });
  });
}
