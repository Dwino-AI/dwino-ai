import 'package:dwino_ai/core/ai/ai_gateway.dart' show CostConfirmation;
import 'package:dwino_ai/core/ai/inference_router.dart';
import 'package:dwino_ai/core/data/models/content_models.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/repositories/companion_repository.dart';
import 'package:dwino_ai/core/data/repositories/page.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/core/services/telemetry/analytics_events.dart';
import 'package:dwino_ai/core/utils/app_error.dart';
import 'package:dwino_ai/features/companion/companion_controller.dart';
import 'package:dwino_ai/features/companion/companion_output.dart';
import 'package:flutter_test/flutter_test.dart';

class _Repo implements CompanionRepository {
  final saved = <CompanionResult>[];
  @override
  Future<Page<CompanionResult>> list(String uid, String workspaceId, {PageCursor? after, int? limit}) async =>
      Page(items: saved);
  @override
  Future<String> save(String uid, CompanionResult result) async {
    saved.add(result);
    return 'r${saved.length}';
  }

  @override
  Future<void> delete(String uid, String resultId) async {}
}

const _summaryJson = '```json\n{"summary": "Short text."}\n```';

void main() {
  late _Repo repo;
  late List<InferenceJob> jobs;
  late List<AnalyticsEvent> events;
  var on = <Flag>{Flag.summarize, Flag.quiz};

  CompanionController make(List<InferenceResult> answers, {int limit = 20480}) {
    var i = 0;
    return CompanionController(
      run: (job, {CostConfirmation? confirm}) async {
        jobs.add(job);
        return answers[i++];
      },
      repository: repo,
      flag: on.contains,
      maxResultBytes: () => limit,
      uid: () => 'u1',
      log: events.add,
    );
  }

  setUp(() {
    repo = _Repo();
    jobs = [];
    events = [];
    on = {Flag.summarize, Flag.quiz};
  });

  test('stores a parsed result with the producing model class', () async {
    final c = make([const InferenceDone(text: _summaryJson, producedBy: ProducedBy.onDevice)]);
    final r = await c.run(CompanionSpec.summarize('Some long material'), workspaceId: 'w1');
    expect(r, isA<CompanionCompleted>());
    final saved = repo.saved.single;
    expect(saved.producedBy, ProducedBy.onDevice);
    expect(saved.modelId, isNull);
    expect(CompanionOutput.decode(saved.tool, saved.output), isA<SummaryOutput>());
    expect(jobs.single.task, InferenceTask.companionSummarize);
  });

  test('a disabled tool does not call the model', () async {
    final c = make([]);
    final r = await c.run(CompanionSpec.translate('hi', targetLanguage: 'French'), workspaceId: 'w1');
    expect((r as CompanionFailed).error, isA<FlagDisabled>());
    expect(jobs, isEmpty);
  });

  test('a result over the limit is asked again shorter, then refused', () async {
    final big = '{"summary": "${List.filled(400, 'word').join(' ')}"}';
    final c = make([
      InferenceDone(text: big, producedBy: ProducedBy.cloud, modelId: 'm'),
      InferenceDone(text: big, producedBy: ProducedBy.cloud, modelId: 'm'),
    ], limit: 1024);
    final r = await c.run(CompanionSpec.summarize('x'), workspaceId: 'w1');
    expect((r as CompanionFailed).error, isA<PayloadTooLarge>());
    expect(jobs, hasLength(2));
    expect(jobs[1].prompt, contains('at most 120 words'));
    expect(repo.saved, isEmpty);
  });

  test('a shorter second result is stored', () async {
    final c = make([
      InferenceDone(text: '{"summary": "${List.filled(400, 'word').join(' ')}"}', producedBy: ProducedBy.cloud),
      const InferenceDone(text: _summaryJson, producedBy: ProducedBy.cloud, modelId: 'm'),
    ], limit: 1024);
    final r = await c.run(CompanionSpec.summarize('x'), workspaceId: 'w1');
    expect(r, isA<CompanionCompleted>());
    expect(repo.saved.single.modelId, 'm');
  });

  test('declined and failed outcomes store nothing', () async {
    expect(
      await make([const InferenceDeclined()]).run(CompanionSpec.summarize('x'), workspaceId: 'w1'),
      isA<CompanionDeclined>(),
    );
    expect(
      await make([const InferenceFailed(NetworkUnavailable())]).run(CompanionSpec.summarize('x'), workspaceId: 'w1'),
      isA<CompanionFailed>(),
    );
    expect(repo.saved, isEmpty);
    expect(events.whereType<CompanionRun>().map((e) => e.outcome), ['declined', 'failed']);
  });

  group('parsers', () {
    test('summary is cut at 300 words', () {
      final o = parseSummary('{"summary": "${List.filled(500, 'a').join(' ')}"}')!;
      expect(o.summary.split(' '), hasLength(300));
    });

    test('quiz accepts letters, drops invalid questions and returns null for garbage', () {
      final o = parseQuiz('''Here you go:
{"questions": [
 {"question": "Q1", "options": ["a","b","c","d"], "answerIndex": "C", "explanation": "e"},
 {"question": "Q2", "options": ["a"], "answerIndex": 0, "explanation": "e"},
 {"question": "Q3", "options": ["a","b"], "answerIndex": 5, "explanation": "e"}
]}''')!;
      expect(o.questions, hasLength(1));
      expect(o.questions.single.answerIndex, 2);
      expect(parseQuiz('not json'), isNull);
      expect(parseSummary('{"summary": ""}'), isNull);
    });
  });
}
