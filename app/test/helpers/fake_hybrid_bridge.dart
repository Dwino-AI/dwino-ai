// ignore_for_file: prefer_initializing_formals
import 'dart:async';

import 'package:dwino_ai/core/ai/ai_types.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_codec.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';

/// A bridge that answers from a function, for tests of the router, the gateway, the self-test and the screens. By
/// default it behaves like the SDK: `prefer_on_device` answers from the device when the model is ready and from the
/// cloud otherwise, `only_on_device` fails when the model is not ready, `only_in_cloud` answers from the cloud.
class FakeHybridBridge implements HybridBridge {
  HybridStatus _status;
  final StreamController<HybridStatus> _controller = StreamController<HybridStatus>.broadcast();
  @override
  final bool available;
  @override
  HybridCapabilities capabilities;

  /// Answers [generate]. Throw a [HybridException] to fail.
  late FutureOr<HybridResponse> Function(HybridRequest request) answer;
  final List<HybridRequest> requests = [];
  int prepareCalls = 0;

  FakeHybridBridge({
    HybridStatus status = const HybridReady(),
    this.available = true,
    this.capabilities = const HybridCapabilities(supportsImage: true, maxInputTokens: 9216),
    FutureOr<HybridResponse> Function(HybridRequest request)? answer,
  }) : _status = status {
    this.answer = answer ?? sdkLike;
  }

  /// The SDK behaviour described above, answering with [text].
  HybridResponse sdkLike(HybridRequest r, {String text = 'answer'}) {
    final ready = _status is HybridReady;
    switch (r.mode) {
      case HybridMode.onlyOnDevice:
        if (!ready) throw const HybridException(HybridFailure(kHybridNotReady));
        return HybridResponse(text: text, source: InferenceSource.onDevice);
      case HybridMode.preferOnDevice:
        return ready ? HybridResponse(text: text, source: InferenceSource.onDevice) : cloudAnswer(text);
      case HybridMode.onlyInCloud:
        return cloudAnswer(text);
    }
  }

  static HybridResponse cloudAnswer(String text) => HybridResponse(
    text: text,
    source: InferenceSource.inCloud,
    usage: const ModelUsage(prompt: {Modality.text: 100}, candidates: {Modality.text: 20}),
  );

  void setStatus(HybridStatus s) {
    _status = s;
    _controller.add(s);
  }

  @override
  HybridStatus get status => _status;

  @override
  Stream<HybridStatus> get statuses => _controller.stream;

  @override
  Future<HybridStatus> refresh() async => _status;

  @override
  Future<HybridStatus> prepare() async {
    prepareCalls++;
    if (_status is HybridDownloadable) setStatus(const HybridReady());
    return _status;
  }

  @override
  Future<HybridResponse> generate(HybridRequest request, {HybridCancelToken? cancel}) async {
    requests.add(request);
    return await answer(request);
  }

  @override
  Stream<HybridChunk> generateStream(HybridRequest request, {HybridCancelToken? cancel}) async* {
    final r = await generate(request, cancel: cancel);
    yield HybridChunk(r.text, done: r);
  }

  @override
  Future<void> dispose() async => _controller.close();
}
