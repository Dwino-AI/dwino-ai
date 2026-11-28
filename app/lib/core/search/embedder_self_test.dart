// Self_Test of the embedder (Requirement 32.8, 32.9): three fixed strings. Passes when no vector is all zero or
// constant, different strings give different vectors and the similar pair is closer than the dissimilar one.
import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/capability/self_test_judges.dart';
import 'package:dwino_ai/core/capability/self_test_runner.dart';
import 'package:dwino_ai/core/search/text_embedder.dart';

/// `[a, similarToA, different]`.
const List<String> kEmbedderTestStrings = [
  'A dog chasing a ball in the park.',
  'A puppy playing fetch outside.',
  'The quadratic formula solves second degree equations.',
];

class EmbedderSelfTest extends SelfTestCase {
  /// Opens the embedder. The controller runs this test only with the model installed.
  final Future<TextEmbedder> Function() open;

  /// Clears the cached embedder and its open failure.
  final Future<void> Function()? onReset;
  EmbedderSelfTest({required this.open, this.onReset});

  @override
  bool get needsModel => true;

  @override
  Future<void> reset() async => onReset?.call();

  @override
  Feature get feature => Feature.retrieval;

  /// Includes loading the embedding model.
  @override
  Duration get timeout => const Duration(seconds: 30);

  @override
  Future<Verdict> run() async {
    final embedder = await open();
    final vectors = <List<double>>[];
    for (final text in kEmbedderTestStrings) {
      vectors.add(await embedder.embed(text));
    }
    return SelfTestJudges.embeddings(vectors);
  }
}
