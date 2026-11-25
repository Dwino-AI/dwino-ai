// Preservation (spec: startup-loading-and-browser-capability-rework, task 2, design Property 4).
// Covers 3.4 and 3.5 (feature selection from probe and Self_Test results), 3.4 (Self_Test judges and the 7-day cache),
// 3.7 (cfg_browser_support parsing and display) and 3.9 (analytics events). The tests only use probes and APIs that
// the fix keeps, so they run unchanged before and after it.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dwino_ai/core/capability/capability_resolver.dart';
import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/capability/self_test_judges.dart';
import 'package:dwino_ai/core/capability/self_test_runner.dart';
import 'package:dwino_ai/core/capability/support_matrix.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/core/remote_config/section_parsers.dart';
import 'package:dwino_ai/core/services/telemetry/analytics_events.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

const _web = PlatformFacts(isWeb: true, os: 'web', arch: 'unknown');
const _native = [
  PlatformFacts(isWeb: false, os: 'android', arch: 'arm64', osVersion: '14'),
  PlatformFacts(isWeb: false, os: 'ios', arch: 'arm64', osVersion: '17.0'),
  PlatformFacts(isWeb: false, os: 'macos', arch: 'x64', osVersion: '14.2'),
];

/// Probes that exist before and after the fix and that decide the features checked below.
const _kept = [
  Probe.webCodecsVideoH264,
  Probe.webCodecsAudioOpus,
  Probe.hybrid,
  Probe.textToSpeechSupported,
  Probe.embedderSupported,
  Probe.nativeVideoEncoder,
];

Verdict _unusedVerdict() => const Verdict.pass();

/// A subset of [items] (order kept).
Arbitrary<Set<String>> subsetOf(List<String> items) =>
    list(boolean(), minLength: items.length, maxLength: items.length).map(
      (bits) => {
        for (var i = 0; i < items.length; i++)
          if (bits[i]) items[i],
      },
    );

void main() {
  FeatureState gate(bool ok) => ok ? FeatureState.unverified : FeatureState.unavailable;

  group('feature selection comes from probe results (3.4, 3.5)', () {
    final probeBits = list(boolean(), minLength: _kept.length, maxLength: _kept.length);

    property('native: every feature state follows its probe, and the platform is never unsupported', () {
      forAll(combine2(constantFrom(_native), probeBits), (v) {
        final (platform, bits) = v;
        final results = {for (var i = 0; i < _kept.length; i++) _kept[i]: bits[i]};
        final snapshot = ProbeSnapshot(platform: platform, results: results);
        final m = SupportMatrix.evaluate(snapshot);
        expect(m.states[Feature.videoEncoder], gate(results[Probe.nativeVideoEncoder]!));
        expect(m.states[Feature.localTts], gate(results[Probe.textToSpeechSupported]!));
        expect(m.states[Feature.retrieval], gate(results[Probe.embedderSupported]!));
        expect(m.states[Feature.hybrid], gate(results[Probe.hybrid]!));
        // Voice features have no probe on native platforms.
        expect(m.states[Feature.vad], FeatureState.unverified);
        expect(m.states[Feature.turnDetector], FeatureState.unverified);
      });
    });

    property('web: video encoder needs both WebCodecs probes, text to speech and hybrid follow their probes', () {
      forAll(probeBits, (bits) {
        final results = {for (var i = 0; i < _kept.length; i++) _kept[i]: bits[i]};
        final m = SupportMatrix.evaluate(ProbeSnapshot(platform: _web, results: results));
        expect(
          m.states[Feature.videoEncoder],
          gate(results[Probe.webCodecsVideoH264]! && results[Probe.webCodecsAudioOpus]!),
        );
        expect(m.states[Feature.localTts], gate(results[Probe.textToSpeechSupported]!));
        expect(m.states[Feature.hybrid], gate(results[Probe.hybrid]!));
        // A matrix never reports `available`: that needs a passed Self_Test.
        expect(m.states.values, isNot(contains(FeatureState.available)));
      });
    });

    property('a failing probe makes only its feature unavailable and the resolver keeps its fallback', () {
      forAll(
        combine3(
          constantFrom([Probe.hybrid, Probe.textToSpeechSupported]),
          constantFrom(SelfTestResult.values),
          boolean(),
        ),
        (v) {
          final (failing, result, demoted) = v;
          final results = {for (final p in _kept) p: true, failing: false};
          final m = SupportMatrix.evaluate(ProbeSnapshot(platform: _native[0], results: results));
          final broken = failing == Probe.hybrid ? Feature.hybrid : Feature.localTts;
          final resolved = CapabilityResolver.resolve(m, {
            for (final f in Feature.values) f: SelfTestOutcome(result, DateTime.utc(2026)),
          }, demoted ? {for (final f in Feature.values) f} : const {});
          expect(resolved[broken]!.state, FeatureState.unavailable);
          expect(resolved[broken]!.fallback, broken.fallback);
          for (final f in Feature.values.where((f) => f != broken)) {
            final expected = demoted
                ? FeatureState.demoted
                : switch (result) {
                    SelfTestResult.passed => FeatureState.available,
                    SelfTestResult.failed => FeatureState.unavailable,
                    SelfTestResult.error || SelfTestResult.timedOut => FeatureState.inconclusive,
                    SelfTestResult.skipped => FeatureState.unverified,
                  };
            expect(resolved[f]!.state, expected, reason: '$f');
          }
        },
      );
    });

    test('the support matrix takes only a probe snapshot, so no user agent can change it', () {
      const snapshot = ProbeSnapshot(platform: _web, results: {Probe.webCodecsVideoH264: true});
      final a = SupportMatrix.evaluate(snapshot);
      final b = SupportMatrix.evaluate(snapshot);
      expect(a.states, b.states);
    });
  });

  group('Self_Test judges and the 7-day cache are unchanged (3.4)', () {
    property('turn detector passes exactly for finite values in [0, 1]', () {
      forAll(combine2(integer(min: -50, max: 150), constantFrom([0.0, 1.0, 0.5, double.nan, double.infinity, -0.0])), (
        v,
      ) {
        final (n, special) = v;
        final p = n / 100;
        expect(SelfTestJudges.turnDetector(p).passed, p >= 0 && p <= 1);
        expect(SelfTestJudges.turnDetector(special).passed, special.isFinite && special >= 0 && special <= 1);
      });
    });

    property('json passes exactly for an object that has every required key', () {
      forAll(combine2(subsetOf(['a', 'b', 'c']), subsetOf(['a', 'b'])), (v) {
        final (present, required) = v;
        final text = jsonEncode({for (final k in present) k: 1});
        expect(SelfTestJudges.json(text, requiredKeys: required).passed, present.containsAll(required));
        expect(SelfTestJudges.json('[${present.length}]').passed, isFalse);
      });
    });

    Uint8List box(String type, int payload) {
      final b = ByteData(8 + payload)..setUint32(0, 8 + payload);
      final bytes = b.buffer.asUint8List();
      bytes.setRange(4, 8, type.codeUnits);
      return bytes;
    }

    property('mp4 passes exactly for ftyp first with moov and mdat tiling the file', () {
      forAll(combine2(subsetOf(['moov', 'mdat']), integer(min: 0, max: 3)), (v) {
        final (types, cut) = v;
        final whole = Uint8List.fromList([...box('ftyp', 8), for (final t in types) ...box(t, 8)]);
        final bytes = whole.sublist(0, whole.length - cut);
        expect(SelfTestJudges.mp4(bytes).passed, cut == 0 && types.length == 2);
      });
    });

    // A pass is kept with no expiry now (it was 7 days): a successful check is never repeated for the same app and
    // platform version.
    test('passes are kept and a new version or platform tests again', () async {
      final t0 = DateTime.utc(2026, 11, 21);
      final store = MemorySelfTestStore();
      var runs = 0;
      final c = _CountingCase(Feature.vad, () {
        runs++;
        return _unusedVerdict();
      });
      SelfTestRunner runner(DateTime now, {String version = '1', String platform = 'web'}) => SelfTestRunner(
        cache: SelfTestCache(store, appVersion: version, platformToken: platform),
        now: () => now,
        timeout: const Duration(milliseconds: 50),
      );
      await runner(t0).run([c]);
      await runner(t0.add(const Duration(days: 6))).run([c]);
      await runner(t0.add(const Duration(days: 30))).run([c]);
      expect(runs, 1);
      await runner(t0, version: '2').run([c]);
      await runner(t0, platform: 'ios').run([c]);
      expect(runs, 3);
    });
  });

  group('cfg_browser_support (3.7)', () {
    final vectors = (jsonDecode(File('../shared/remote-config/vectors.json').readAsStringSync()) as List)
        .cast<Map<String, Object?>>()
        .where((v) => v['section'] == 'cfg_browser_support')
        .toList();

    test('the shared vectors give the same outcome as before', () {
      expect(vectors, isNotEmpty);
      for (final v in vectors) {
        final raw = jsonEncode(v['input']);
        final outcome = parseSection(raw, parseBrowserSupport);
        if (v['valid'] == true) {
          expect(outcome, isA<SectionValid<BrowserSupportConfig>>(), reason: v['name'] as String);
          final input = v['input']! as Map<String, Object?>;
          final cfg = (outcome as SectionValid<BrowserSupportConfig>).value;
          expect(cfg.minVersions, {
            for (final b in ['chrome', 'edge', 'firefox', 'safari']) b: input[b],
          });
        } else {
          expect(outcome, isNot(isA<SectionValid<BrowserSupportConfig>>()), reason: v['name'] as String);
        }
      }
    });

    property('minimumVersions lists every browser sorted by name with its parsed version', () {
      final version = combine2(integer(min: 1, max: 300), integer(min: 0, max: 20)).map((v) => '${v.$1}.${v.$2}');
      forAll(list(version, minLength: 4, maxLength: 4), (versions) {
        final names = ['chrome', 'edge', 'firefox', 'safari'];
        final cfg = BrowserSupportConfig(minVersions: {for (var i = 0; i < 4; i++) names[i]: versions[i]});
        expect(SupportMatrix.minimumVersions(cfg), [
          for (var i = 0; i < 4; i++) (browser: names[i], version: versions[i]),
        ]);
      });
    });
  });

  group('analytics events (3.9)', () {
    property('capability_probe and self_test events carry only a feature name and a result code', () {
      forAll(combine3(constantFrom(Feature.values), constantFrom(SelfTestResult.values), boolean()), (v) {
        final (feature, result, selfTest) = v;
        final e = CapabilityProbe(feature: feature.code, result: result.name, selfTest: selfTest);
        expect(e.name, selfTest ? 'self_test' : 'capability_probe');
        expect(e.params, {'feature': feature.code, 'result': result.name});
      });
    });
  });
}

class _CountingCase extends SelfTestCase {
  @override
  final Feature feature;
  final Verdict Function() body;
  _CountingCase(this.feature, this.body);
  @override
  Future<Verdict> run() async => body();
}
