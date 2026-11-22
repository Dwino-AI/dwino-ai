// A test double for the native hybrid handler: it answers the same channels as the Kotlin handler, so the Dart
// bridge and its conformance suite run in CI without a device.
import 'package:dwino_ai/core/ai/hybrid/channel_hybrid_bridge.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeHybridNative {
  /// What `checkStatus` answers.
  Object? statusReply = {'status': 'AVAILABLE'};

  /// What the download channel sends, then it ends.
  List<Object?> downloadEvents = [
    {'event': 'started', 'bytesToDownload': 100},
    {'event': 'progress', 'bytesDownloaded': 50},
    {'event': 'completed'},
  ];
  bool missing = false;
  int warmUps = 0;

  /// What `generate` answers, or a function of the request.
  Object? Function(Map<Object?, Object?> request) onGenerate = (r) => {
    'text': 'echo: ${r['prompt']}',
    'inferenceSource': r['mode'] == 'only_in_cloud' ? 'IN_CLOUD' : 'ON_DEVICE',
    'usage': r['mode'] == 'only_in_cloud' ? {'promptTokenCount': 10, 'candidatesTokenCount': 5} : null,
  };

  /// Answer after a delay, to test timeouts and cancels.
  Duration generateDelay = Duration.zero;
  List<Object?> streamEvents = [
    {'text': 'a'},
    {'text': 'b'},
    {'done': true, 'inferenceSource': 'ON_DEVICE'},
  ];
  final List<String> cancelled = [];
  final List<Map<Object?, Object?>> requests = [];
  bool streamCancelled = false;

  static const method = MethodChannel(kHybridMethodChannel);
  static const downloadChannel = EventChannel(kHybridDownloadChannel);
  static const streamChannel = EventChannel(kHybridStreamChannel);

  void install() {
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(method, (call) async {
      if (missing) throw MissingPluginException();
      switch (call.method) {
        case 'checkStatus':
          return statusReply;
        case 'warmUp':
          warmUps++;
          return <String, Object?>{};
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
      downloadChannel,
      MockStreamHandler.inline(
        onListen: (args, sink) {
          for (final e in downloadEvents) {
            sink.success(e);
          }
          statusReply = {'status': 'AVAILABLE'};
          sink.endOfStream();
        },
      ),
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

  void uninstall() {
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(method, null);
    messenger.setMockStreamHandler(downloadChannel, null);
    messenger.setMockStreamHandler(streamChannel, null);
  }
}
