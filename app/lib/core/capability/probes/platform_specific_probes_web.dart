import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/capability/probes/web_gpu_adapter_info.dart';

/// Web Capability_Probes. Only three exist: the WebGPU hardware adapter, WebCodecs H.264 and Opus encoding, and
/// (in `platform_probes.dart`) hybrid availability. They run when a feature is about to be used, never at start-up.
///
/// Detection does not depend on timing: `isConfigSupported` and `requestAdapter` answer when the browser is ready.
/// A call that does not finish within the generous [_probeTimeout] is `inconclusive`, never missing (Requirement 2.13).
/// Baseline APIs, the microphone, AudioWorklet, MediaRecorder, OPFS, WebAssembly threads and cross-origin isolation
/// are not probed: the packages that use them choose their own implementation.
Future<Map<Probe, ProbeResult>> platformSpecificProbes() async {
  final results = await Future.wait<(Probe, ProbeResult)>([
    _probe(Probe.webGpu, _webGpuAdapter),
    _probe(
      Probe.webCodecsVideoH264,
      () => _encoderSupported('VideoEncoder', {'codec': 'avc1.42001f', 'width': 720, 'height': 540, 'bitrate': 200000}),
    ),
    _probe(
      Probe.webCodecsAudioOpus,
      () => _encoderSupported('AudioEncoder', {'codec': 'opus', 'sampleRate': 16000, 'numberOfChannels': 1}),
    ),
  ]);
  return {for (final (probe, result) in results) probe: result};
}

const _probeTimeout = Duration(seconds: 10);

Future<(Probe, ProbeResult)> _probe(Probe probe, Future<ProbeResult> Function() check) async {
  try {
    return (probe, await check().timeout(_probeTimeout));
  } on TimeoutException {
    return (probe, const ProbeResult.inconclusive('timeout'));
  } catch (_) {
    // A call that throws is a browser that rejects the API, not a slow one.
    return (probe, const ProbeResult.unavailable('error'));
  }
}

bool _bool(JSObject object, String name) {
  final value = object.getProperty<JSAny?>(name.toJS);
  return value.isA<JSBoolean>() && (value as JSBoolean).toDart;
}

JSObject? _object(JSObject parent, String name) {
  final value = parent.getProperty<JSAny?>(name.toJS);
  return value.isA<JSObject>() ? value as JSObject : null;
}

JSObject? get _navigator => _object(globalContext, 'navigator');

/// Semantic search needs a hardware adapter: a missing `gpu`, a `null` adapter or a fallback adapter is unavailable.
Future<ProbeResult> _webGpuAdapter() async {
  final navigator = _navigator;
  final gpu = navigator == null ? null : _object(navigator, 'gpu');
  if (gpu == null) return const ProbeResult.unavailable('noHardwareAdapter');
  final adapter = await (gpu.callMethod<JSPromise<JSAny?>>('requestAdapter'.toJS)).toDart;
  if (adapter == null || !adapter.isA<JSObject>()) return const ProbeResult.unavailable('noHardwareAdapter');
  final object = adapter as JSObject;
  final info = _object(object, 'info');
  String text(String name) {
    final value = info?.getProperty<JSAny?>(name.toJS);
    return value.isA<JSString>() ? (value as JSString).toDart : '';
  }

  final hardware = isHardwareWebGpuAdapter(
    infoIsFallback: info != null && _bool(info, 'isFallbackAdapter'),
    adapterIsFallback: _bool(object, 'isFallbackAdapter'),
    vendor: text('vendor'),
    architecture: text('architecture'),
    description: text('description'),
  );
  return hardware ? ProbeResult.available : const ProbeResult.unavailable('noHardwareAdapter');
}

Future<ProbeResult> _encoderSupported(String type, Map<String, Object> config) async {
  final encoder = _object(globalContext, type);
  if (encoder == null || !encoder.has('isConfigSupported')) return const ProbeResult.unavailable('noEncoder');
  final result = await (encoder.callMethod<JSPromise<JSAny?>>('isConfigSupported'.toJS, config.jsify())).toDart;
  final supported = result.isA<JSObject>() && _bool(result as JSObject, 'supported');
  return supported ? ProbeResult.available : const ProbeResult.unavailable('configNotSupported');
}
