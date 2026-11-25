import 'dart:typed_data';

import 'package:dwino_ai/core/capability/capability_resolver.dart';
import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/capability/self_test_judges.dart';
import 'package:dwino_ai/core/capability/self_test_runner.dart';
import 'package:dwino_ai/core/capability/support_matrix.dart';
import 'package:flutter_test/flutter_test.dart';

class _Case extends SelfTestCase {
  @override
  final Feature feature;
  final Future<Verdict> Function() body;
  int runs = 0;
  _Case(this.feature, this.body);
  @override
  Future<Verdict> run() {
    runs++;
    return body();
  }
}

ProbeSnapshot _web(Map<Probe, bool> r) => ProbeSnapshot(
  platform: const PlatformFacts(isWeb: true, os: 'web', arch: 'unknown'),
  results: r,
);

Uint8List _box(String type, int payload) {
  final b = ByteData(8 + payload)..setUint32(0, 8 + payload);
  final bytes = b.buffer.asUint8List();
  bytes.setRange(4, 8, type.codeUnits);
  return bytes;
}

void main() {
  group('SupportMatrix', () {
    test('web features start unverified or unavailable, never available', () {
      final m = SupportMatrix.evaluate(_web({Probe.webCodecsVideoH264: true, Probe.textToSpeechSupported: true}));
      expect(m.states[Feature.vad], FeatureState.unverified);
      expect(m.states[Feature.localTts], FeatureState.unverified);
      expect(m.states[Feature.videoEncoder], FeatureState.unavailable); // no Opus encoder
      expect(m.states[Feature.retrieval], FeatureState.unavailable);
      expect(m.states[Feature.hybrid], FeatureState.unavailable);
    });

    test('a probe that could not finish makes the feature inconclusive, never unavailable', () {
      final m = SupportMatrix.evaluate(
        ProbeSnapshot(
          platform: const PlatformFacts(isWeb: true, os: 'web', arch: 'unknown'),
          results: const {Probe.webCodecsVideoH264: true},
          inconclusive: const {Probe.webCodecsAudioOpus},
        ),
      );
      expect(m.states[Feature.videoEncoder], FeatureState.inconclusive);
      final resolved = CapabilityResolver.resolve(m, const {}, const {});
      expect(resolved[Feature.videoEncoder]!.state, FeatureState.inconclusive);
      // A real failure of the operation (the Self_Test) still counts as failure.
      final failed = CapabilityResolver.resolve(m, {
        Feature.videoEncoder: SelfTestOutcome(SelfTestResult.failed, DateTime.utc(2026)),
      }, const {});
      expect(failed[Feature.videoEncoder]!.state, FeatureState.unavailable);
    });

    test('native platforms follow their probes', () {
      final m = SupportMatrix.evaluate(
        const ProbeSnapshot(
          platform: PlatformFacts(isWeb: false, os: 'ios', arch: 'arm64', osVersion: '17.0'),
          results: {Probe.nativeVideoEncoder: true},
        ),
      );
      expect(m.states[Feature.videoEncoder], FeatureState.unverified);
    });
  });

  group('SelfTestJudges', () {
    test('mp4 structure', () {
      final ok = Uint8List.fromList([..._box('ftyp', 8), ..._box('moov', 4), ..._box('mdat', 4)]);
      expect(SelfTestJudges.mp4(ok).passed, isTrue);
      expect(SelfTestJudges.mp4(Uint8List(0)).passed, isFalse);
      expect(SelfTestJudges.mp4(Uint8List.fromList([..._box('moov', 8), ..._box('mdat', 8)])).code, 'no_ftyp');
      expect(SelfTestJudges.mp4(Uint8List.fromList([..._box('ftyp', 8), ..._box('moov', 8)])).code, 'missing_box');
      expect(SelfTestJudges.mp4(Uint8List.fromList(ok.sublist(0, ok.length - 3))).passed, isFalse);
    });

    test('json', () {
      expect(SelfTestJudges.json('{"a":1}', requiredKeys: {'a'}).passed, isTrue);
      expect(SelfTestJudges.json('{"a":1}', requiredKeys: {'b'}).passed, isFalse);
      expect(SelfTestJudges.json('nope').passed, isFalse);
      expect(SelfTestJudges.json('[1]').passed, isFalse);
    });

    test('turn detector range', () {
      expect(SelfTestJudges.turnDetector(0.5).passed, isTrue);
      expect(SelfTestJudges.turnDetector(double.nan).passed, isFalse);
      expect(SelfTestJudges.turnDetector(1.2).passed, isFalse);
    });
  });

  group('SelfTestRunner', () {
    final t0 = DateTime.utc(2026, 11, 21);

    SelfTestRunner runner(MemorySelfTestStore store, DateTime Function() now, {String version = '1'}) => SelfTestRunner(
      cache: SelfTestCache(store, appVersion: version, platformToken: 'web'),
      now: now,
      timeout: const Duration(milliseconds: 50),
    );

    test('keeps a pass with no expiry and runs a failure again every time', () async {
      final store = MemorySelfTestStore();
      var now = t0;
      final pass = _Case(Feature.vad, () async => const Verdict.pass());
      final fail = _Case(Feature.localTts, () async => const Verdict.fail('silent'));
      final r = runner(store, () => now);
      final results = await r.run([pass, fail]);
      expect(results[Feature.vad]!.passed, isTrue);
      expect(results[Feature.localTts]!.result, SelfTestResult.failed);
      await r.run([pass, fail]);
      expect(pass.runs, 1);
      expect(fail.runs, 2, reason: 'a failure is never stored');
      now = t0.add(const Duration(days: 400));
      await r.run([pass]);
      expect(pass.runs, 1, reason: 'a pass does not expire');
    });

    test('a later failure removes a stored pass', () async {
      final store = MemorySelfTestStore();
      final cache = SelfTestCache(store, appVersion: '1', platformToken: 'p');
      await cache.write(Feature.vad, SelfTestOutcome(SelfTestResult.passed, t0));
      expect(cache.read(Feature.vad, t0)?.passed, isTrue);
      await cache.write(Feature.vad, SelfTestOutcome(SelfTestResult.failed, t0, code: 'separation'));
      expect(cache.read(Feature.vad, t0), isNull);
    });

    test('a stored failure from an older build is ignored', () async {
      final store = MemorySelfTestStore()
        ..value = '{"vad|1|p":{"r":"failed","t":${t0.millisecondsSinceEpoch},"c":"x"}}';
      expect(SelfTestCache(store, appVersion: '1', platformToken: 'p').read(Feature.vad, t0), isNull);
    });

    test('a new app version or platform runs the tests again', () async {
      final store = MemorySelfTestStore();
      final c = _Case(Feature.vad, () async => const Verdict.pass());
      await runner(store, () => t0).run([c]);
      await runner(store, () => t0, version: '2').run([c]);
      expect(c.runs, 2);
    });

    test('force ignores the cache', () async {
      final store = MemorySelfTestStore();
      final c = _Case(Feature.vad, () async => const Verdict.pass());
      final r = runner(store, () => t0);
      await r.run([c]);
      await r.run([c], force: true);
      expect(c.runs, 2);
    });

    test('errors and timeouts are not cached and leave the feature inconclusive', () async {
      final store = MemorySelfTestStore();
      final boom = _Case(Feature.hybrid, () async => throw StateError('x'));
      final slow = _Case(
        Feature.retrieval,
        () => Future.delayed(const Duration(seconds: 1), () => const Verdict.pass()),
      );
      final r = runner(store, () => t0);
      final results = await r.run([boom, slow]);
      expect(results[Feature.hybrid]!.result, SelfTestResult.error);
      expect(results[Feature.retrieval]!.result, SelfTestResult.timedOut);
      await r.run([boom]);
      expect(boom.runs, 2);

      final matrix = MatrixResult(states: {for (final f in Feature.values) f: FeatureState.unverified});
      final resolved = CapabilityResolver.resolve(matrix, {Feature.retrieval: results[Feature.retrieval]!}, const {});
      // A timeout is "could not verify" (inconclusive), never a failure, and carries its code.
      expect(resolved[Feature.retrieval]!.state, FeatureState.inconclusive);
      expect(resolved[Feature.retrieval]!.reason, 'timeout');
      expect(resolved[Feature.retrieval]!.usable, isFalse);
    });

    test('a thrown SelfTestFailure keeps its code, anything else is a generic error', () async {
      final r = runner(MemorySelfTestStore(), () => t0);
      final results = await r.run([
        _Case(Feature.hybrid, () async => throw const SelfTestFailure('open_failed')),
        _Case(Feature.retrieval, () async => throw StateError('x')),
      ]);
      expect(results[Feature.hybrid]!.result, SelfTestResult.error);
      expect(results[Feature.hybrid]!.code, 'open_failed');
      expect(results[Feature.retrieval]!.code, 'error');
    });
  });

  group('RuntimeDemotion', () {
    test('three consecutive failures demote; a success resets the count', () {
      final d = RuntimeDemotion();
      expect(d.reportFailure(Feature.localTts), isFalse);
      expect(d.reportFailure(Feature.localTts), isFalse);
      d.reportSuccess(Feature.localTts);
      expect(d.reportFailure(Feature.localTts), isFalse);
      expect(d.reportFailure(Feature.localTts), isFalse);
      expect(d.reportFailure(Feature.localTts), isTrue);
      expect(d.demoted, {Feature.localTts});
    });

    test('a demoted feature resolves to demoted and is announced', () {
      final matrix = MatrixResult(states: {for (final f in Feature.values) f: FeatureState.unverified});
      final r = CapabilityResolver.resolve(matrix, const {}, {Feature.localTts, Feature.hybrid});
      expect(r[Feature.localTts]!.state, FeatureState.demoted);
      expect(CapabilityResolver.announceable(r), {Feature.localTts}); // hybrid is opt-in and silent
    });
  });
}
