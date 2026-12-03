import 'package:dwino_ai/core/models/model_downloader.dart';
import 'package:dwino_ai/core/models/model_provisioner.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/features/models/speech_helpers.dart';
import 'package:flutter_test/flutter_test.dart';

ModelSpec _spec(String id, int size) =>
    ModelSpec(id: id, url: Uri.parse('https://x.test/$id'), sha256: 'x', sizeBytes: size);

void main() {
  final a = _spec('a', 100);
  final b = _spec('b', 300);

  test('sizes and received bytes add up, so progress covers both files', () {
    final s = combineFileStates(
      [a, b],
      {
        'a': const FileState(FileStatus.ready, received: 100, total: 100),
        'b': const FileState(FileStatus.downloading, received: 150, total: 300, bytesPerSecond: 10),
      },
    );
    expect(s.status, FileStatus.downloading);
    expect(s.total, 400);
    expect(s.received, 250);
    expect(s.fraction, closeTo(0.625, 1e-9));
    expect(s.bytesPerSecond, 10);
  });

  test('ready only when every file is ready; a failure wins', () {
    const ready = FileState(FileStatus.ready);
    expect(combineFileStates([a, b], {'a': ready, 'b': ready}).status, FileStatus.ready);
    expect(combineFileStates([a, b], {'a': ready}).status, FileStatus.missing);
    expect(
      combineFileStates([a, b], {'a': ready, 'b': const FileState(FileStatus.failed, errorCode: 'net')}).status,
      FileStatus.failed,
    );
  });

  test('the AI backend wire values round-trip, and the bundled default is the Gemini Developer API', () {
    expect(AiBackend.agentPlatform.wire, 'agent_platform');
    expect(AiBackend.fromWire('google_ai'), AiBackend.googleAi);
    expect(AiBackend.fromWire('nope'), isNull);
    expect(const ModelsConfig(roles: {}).aiBackend, AiBackend.googleAi);
  });
}
