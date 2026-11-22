import 'dart:async';

import 'package:dwino_ai/core/ai/hybrid/hybrid_codec.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart';

/// A bridge that answers from a function, for tests of the router, the self-test and the screens.
class FakeHybridBridge implements HybridBridge {
  HybridStatus _status;
  HybridCapabilities _capabilities;
  final StreamController<HybridStatus> _controller = StreamController<HybridStatus>.broadcast();

  /// Answers [generate]. Throw a [HybridException] to fail.
  FutureOr<String> Function(HybridRequest request) answer;
  final List<HybridRequest> requests = [];
  int prepareCalls = 0;

  FakeHybridBridge({
    HybridStatus status = const HybridReady(),
    HybridCapabilities capabilities = const HybridCapabilities(
      supportsImage: true,
      maxInputTokens: 9216,
      structuredOutput: true,
    ),
    this.answer = _echo,
  }) : _status = status,
       _capabilities = capabilities;

  static String _echo(HybridRequest r) => 'echo: ${r.prompt}';

  void setStatus(HybridStatus s) {
    _status = s;
    _controller.add(s);
  }

  void setCapabilities(HybridCapabilities c) => _capabilities = c;

  @override
  HybridStatus get status => _status;

  @override
  Stream<HybridStatus> get statuses => _controller.stream;

  @override
  HybridCapabilities get capabilities => _capabilities;

  @override
  Future<HybridStatus> refresh() async => _status;

  @override
  Future<HybridStatus> prepare() async {
    prepareCalls++;
    if (_status is HybridDownloadable) setStatus(const HybridReady());
    return _status;
  }

  @override
  Future<String> generate(HybridRequest request, {HybridCancelToken? cancel}) async {
    if (_status is! HybridReady) throw const HybridException(HybridFailure(kHybridNotReady));
    requests.add(request);
    return await answer(request);
  }

  @override
  Stream<String> generateStream(HybridRequest request, {HybridCancelToken? cancel}) async* {
    yield await generate(request, cancel: cancel);
  }

  @override
  Future<void> dispose() async => _controller.close();
}
