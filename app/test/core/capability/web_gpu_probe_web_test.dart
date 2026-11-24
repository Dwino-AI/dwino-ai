// WebGPU probe against a fake `navigator.gpu` (spec: startup-loading-and-browser-capability-rework, task 3.16,
// design Property 3). Runs only in a browser:
// `flutter test --platform chrome test/core/capability/web_gpu_probe_web_test.dart`.
//
// **Validates: Requirements 2.13, 2.14, 2.17**
@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/capability/probes/platform_specific_probes_web.dart';
import 'package:flutter_test/flutter_test.dart';

JSObject get _navigator => globalContext.getProperty<JSObject>('navigator'.toJS);

/// Installs `navigator.gpu` whose `requestAdapter` runs the JS statements [body], or removes `gpu` when null.
void _setGpu(String? body) {
  final object = globalContext.getProperty<JSObject>('Object'.toJS);
  JSAny? value;
  if (body != null) {
    final create = globalContext.getProperty<JSFunction>('Function'.toJS);
    final factory = create.callAsConstructor<JSFunction>('return { requestAdapter: function () { $body } };'.toJS);
    value = factory.callAsFunction();
  }
  final descriptor = JSObject()
    ..setProperty('configurable'.toJS, true.toJS)
    ..setProperty('value'.toJS, value);
  object.callMethod<JSAny?>('defineProperty'.toJS, _navigator, 'gpu'.toJS, descriptor);
}

Future<ProbeResult> _webGpu() async => (await platformSpecificProbes())[Probe.webGpu]!;

void main() {
  tearDown(() => _setGpu(null));

  test('no gpu is unavailable', () async {
    _setGpu(null);
    expect(await _webGpu(), isA<ProbeUnavailable>());
  });

  test('a null adapter is unavailable', () async {
    _setGpu('return Promise.resolve(null);');
    expect(await _webGpu(), isA<ProbeUnavailable>());
  });

  test('a fallback adapter is unavailable', () async {
    _setGpu('return Promise.resolve({ isFallbackAdapter: true });');
    expect(await _webGpu(), isA<ProbeUnavailable>());
  });

  test('a hardware adapter is available', () async {
    _setGpu('return Promise.resolve({ isFallbackAdapter: false });');
    expect(await _webGpu(), isA<ProbeAvailable>());
  });

  test('the reference adapter info is available', () async {
    _setGpu(
      "return Promise.resolve({ info: { vendor: 'apple', architecture: 'metal-3', device: '', description: '' } });",
    );
    expect(await _webGpu(), isA<ProbeAvailable>());
  });

  test('a SwiftShader adapter info is unavailable', () async {
    _setGpu("return Promise.resolve({ info: { vendor: 'google', architecture: 'swiftshader' } });");
    expect(await _webGpu(), isA<ProbeUnavailable>());
  });

  test('info.isFallbackAdapter is unavailable', () async {
    _setGpu("return Promise.resolve({ info: { vendor: 'apple', isFallbackAdapter: true } });");
    expect(await _webGpu(), isA<ProbeUnavailable>());
  });

  // Real time: the probe timeout is 10 s.
  test('a call that never completes is inconclusive after the timeout, never unavailable', () async {
    _setGpu('return new Promise(function () {});');
    expect(await _webGpu(), isA<ProbeInconclusive>());
  }, timeout: const Timeout(Duration(seconds: 30)));
}
