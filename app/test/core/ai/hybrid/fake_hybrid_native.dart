// A fake native handler for the hybrid channels, so the bridge and its conformance suite run in CI without a device.

import 'package:dwino_ai/core/ai/hybrid/channel_hybrid_bridge.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeHybridNative {
  /// What `status` and `prepare` answer.
  Map<String, Object?> statusReply = {'state': 'ready'};
  Map<String, Object?>? prepareReply;
  Duration prepareDelay = Duration.zero;
  Object? capabilitiesReply = {'supportsImage': true, 'maxInputTokens': 9216, 'structuredOutput': true};
  bool missing = false;

  /// What `generate` answers, or a function of the request.
  Object? Function(Map<Object?, Object?> request) onGenerate = (r) => {'text': 'echo: ${r['prompt']}'};

  /// Answer after a delay, to test timeouts and cancels.
  Duration generateDelay = Duration.zero;
  List<Object?> streamEvents = [
    {'text': 'a'},
    {'text': 'ab'},
    {'done': true},
  ];
  final List<String> cancelled = [];
  final List<Map<Object?, Object?>> requests = [];
  MockStreamHandlerEventSink? _statusSink;
  bool streamCancelled = false;

  static const method = MethodChannel(kHybridMethodChannel);
  static const statusChannel = EventChannel(kHybridStatusChannel);
  static const streamChannel = EventChannel(kHybridStreamChannel);

  void install() {
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(method, (call) async {
      if (missing) throw MissingPluginException();
      switch (call.method) {
        case 'status':
          return statusReply;
        case 'capabilities':
          return capabilitiesReply;
        case 'prepare':
          if (prepareDelay > Duration.zero) await Future<void>.delayed(prepareDelay);
          return prepareReply ?? {'state': 'ready'};
        case 'generate':
          final args = Map<Object?, Object?>.of(call.arguments as Map);
          requests.add(args);
          if (generateDelay > Duration.zero) await Future<void>.delayed(generateDelay);
          return onGenerate(args);
        case 'cancel':
          cancelled.add((call.arguments as Map)['id'] as String);
          return null;
      }
      throw MissingPluginException();
    });
    messenger.setMockStreamHandler(
      statusChannel,
      MockStreamHandler.inline(onListen: (args, sink) => _statusSink = sink, onCancel: (args) => _statusSink = null),
    );
    messenger.setMockStreamHandler(
      streamChannel,
      MockStreamHandler.inline(
        onListen: (args, sink) {
          requests.add(Map<Object?, Object?>.of(args as Map));
          streamCancelled = false;
          for (final e in streamEvents) {
            sink.success(e);
          }
        },
        onCancel: (args) => streamCancelled = true,
      ),
    );
  }

  /// Sends a status event, as the native side does during a download.
  void emitStatus(Map<String, Object?> message) => _statusSink?.success(message);

  void uninstall() {
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(method, null);
    messenger.setMockStreamHandler(statusChannel, null);
    messenger.setMockStreamHandler(streamChannel, null);
  }
}
