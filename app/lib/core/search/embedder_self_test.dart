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

class EmbedderSelfTest implements SelfTestCase {
  /// Throws when the embedding model is not installed, which leaves the feature unverified (and uncached).
  final Future<TextEmbedder> Function() open;
  EmbedderSelfTest({required this.open});

  @override
  Feature get feature => Feature.retrieval;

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
