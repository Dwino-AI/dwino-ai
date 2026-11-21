import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:dwino_ai/core/capability/capability_types.dart';

/// Browser feature detection. Each probe checks that an API exists or asks the browser, never the user agent
/// (Requirement 32.2). Asynchronous probes are capped so the whole stage stays well under a second.
Future<Map<Probe, bool>> platformSpecificProbes() async {
  final isolated = _bool(globalContext, 'crossOriginIsolated');
  final results = await Future.wait<(Probe, bool)>([
    Future.value((Probe.microphoneApi, _hasMediaDevices())),
    Future.value((Probe.audioWorklet, globalContext.has('AudioWorkletNode'))),
    Future.value((Probe.webAssembly, globalContext.has('WebAssembly'))),
    Future.value((Probe.crossOriginIsolated, isolated)),
    Future.value((Probe.wasmThreads, isolated && globalContext.has('SharedArrayBuffer'))),
    Future.value((Probe.mediaRecorder, globalContext.has('MediaRecorder'))),
    Future.value((Probe.cacheStorage, globalContext.has('caches'))),
    Future.value((Probe.originPrivateFileSystem, _hasOpfs())),
    _capped(Probe.webGpu, _hasWebGpuAdapter()),
    _capped(
      Probe.webCodecsVideoH264,
      _encoderSupported('VideoEncoder', {'codec': 'avc1.42001f', 'width': 720, 'height': 540, 'bitrate': 200000}),
    ),
    _capped(
      Probe.webCodecsAudioOpus,
      _encoderSupported('AudioEncoder', {'codec': 'opus', 'sampleRate': 16000, 'numberOfChannels': 1}),
    ),
    _capped(Probe.indexedDb, _canOpenIndexedDb()),
  ]);
  return {for (final (probe, ok) in results) probe: ok};
}

Future<(Probe, bool)> _capped(Probe probe, Future<bool> check) async {
  try {
    return (probe, await check.timeout(const Duration(milliseconds: 80), onTimeout: () => false));
  } catch (_) {
    return (probe, false);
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

bool _hasMediaDevices() {
  final devices = _navigator == null ? null : _object(_navigator!, 'mediaDevices');
  return devices != null && devices.has('getUserMedia');
}

bool _hasOpfs() {
  final storage = _navigator == null ? null : _object(_navigator!, 'storage');
  return storage != null && storage.has('getDirectory');
}

/// A hardware or fallback adapter both count here; the retrieval package decides separately that only a hardware
/// adapter is enough for semantic search.
Future<bool> _hasWebGpuAdapter() async {
  final gpu = _navigator == null ? null : _object(_navigator!, 'gpu');
  if (gpu == null) return false;
  final adapter = await (gpu.callMethod<JSPromise<JSAny?>>('requestAdapter'.toJS)).toDart;
  return adapter != null;
}

Future<bool> _encoderSupported(String type, Map<String, Object> config) async {
  final encoder = _object(globalContext, type);
  if (encoder == null || !encoder.has('isConfigSupported')) return false;
  final result = await (encoder.callMethod<JSPromise<JSAny?>>('isConfigSupported'.toJS, config.jsify())).toDart;
  return result.isA<JSObject>() && _bool(result as JSObject, 'supported');
}

Future<bool> _canOpenIndexedDb() {
  final idb = _object(globalContext, 'indexedDB');
  if (idb == null) return Future.value(false);
  final done = Completer<bool>();
  try {
    final request = idb.callMethod<JSObject>('open'.toJS, 'dwino-probe'.toJS);
    request.setProperty('onsuccess'.toJS, ((JSAny? _) {
      if (!done.isCompleted) done.complete(true);
    }).toJS);
    request.setProperty('onerror'.toJS, ((JSAny? _) {
      if (!done.isCompleted) done.complete(false);
    }).toJS);
  } catch (_) {
    return Future.value(false);
  }
  return done.future;
}
