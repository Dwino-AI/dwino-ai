// Property tests for the pure browser gate (spec: startup-loading-and-browser-capability-rework, task 3.14,
// design Property 2). `evaluateBrowser` takes no probe input, so no probe snapshot can change its result by
// construction; the tests below vary only the browser and the minimum versions.
import 'package:dwino_ai/core/capability/browser/browser_info.dart';
import 'package:dwino_ai/core/capability/browser/browser_parser.dart';
import 'package:dwino_ai/core/capability/browser/browser_verdict.dart';
import 'package:dwino_ai/core/capability/browser/version_compare.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

/// Reference: segment-wise integer comparison with missing segments as 0.
int _reference(List<int> a, List<int> b) {
  final n = a.length > b.length ? a.length : b.length;
  for (var i = 0; i < n; i++) {
    final x = i < a.length ? a[i] : 0;
    final y = i < b.length ? b[i] : 0;
    if (x != y) return x < y ? -1 : 1;
  }
  return 0;
}

int _sign(int v) => v < 0 ? -1 : (v > 0 ? 1 : 0);

String _join(List<int> segments) => segments.join('.');

const _chromeMajorMin = 1;
const _chromeMajorMax = 400;

String _chromeUa(int major, String rest) =>
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) '
    'Chrome/$major.$rest Safari/537.36';

BrowserSupportConfig _config(String chromeMin) =>
    BrowserSupportConfig(minVersions: {'chrome': chromeMin, 'edge': '113.0', 'firefox': '115.0', 'safari': '26.0'});

BrowserInfo _info(String ua, {int touch = 0}) => BrowserInfo(userAgent: ua, maxTouchPoints: touch);

void main() {
  // Small segments keep many equal and near-equal pairs in the generated space.
  final segments = list(integer(min: 0, max: 5), minLength: 1, maxLength: 5);
  final bigSegments = list(integer(min: 0, max: 100000), minLength: 1, maxLength: 5);

  group('compareVersions', () {
    property('agrees with segment-wise integer comparison', () {
      forAll(combine2(bigSegments, bigSegments), (v) {
        final (a, b) = v;
        expect(_sign(compareVersions(_join(a), _join(b))), _reference(a, b));
      });
    });

    property('is antisymmetric', () {
      forAll(combine2(segments, segments), (v) {
        final (a, b) = v;
        expect(_sign(compareVersions(_join(a), _join(b))), -_sign(compareVersions(_join(b), _join(a))));
      });
    });

    property('is transitive', () {
      forAll(combine3(segments, segments, segments), (v) {
        final (a, b, c) = v;
        final ab = compareVersions(_join(a), _join(b));
        final bc = compareVersions(_join(b), _join(c));
        final ac = compareVersions(_join(a), _join(c));
        if (ab <= 0 && bc <= 0) expect(ac, lessThanOrEqualTo(0));
        if (ab >= 0 && bc >= 0) expect(ac, greaterThanOrEqualTo(0));
        if (ab == 0 && bc == 0) expect(ac, 0);
      });
    });

    property('a and a.0 are equal', () {
      forAll(combine2(segments, integer(min: 1, max: 3)), (v) {
        final (a, zeros) = v;
        final padded = [...a, for (var i = 0; i < zeros; i++) 0];
        expect(compareVersions(_join(a), _join(padded)), 0);
        expect(compareVersions(_join(padded), _join(a)), 0);
      });
    });
  });

  group('evaluateBrowser on Chrome', () {
    final minor = list(integer(min: 0, max: 9999), minLength: 1, maxLength: 3).map(_join);

    property('is unsupported exactly when the major is below the minimum (reduced or full user agent)', () {
      forAll(
        combine3(
          integer(min: _chromeMajorMin, max: _chromeMajorMax),
          integer(min: _chromeMajorMin, max: _chromeMajorMax),
          minor,
        ),
        (v) {
          final (major, minMajor, rest) = v;
          final verdict = evaluateBrowser(_info(_chromeUa(major, rest)), _config('$minMajor.0'));
          if (major < minMajor) {
            expect(verdict, isA<BrowserUnsupported>());
            expect((verdict as BrowserUnsupported).browser, 'chrome');
          } else {
            expect(verdict, isA<BrowserSupported>());
          }
        },
      );
    });

    property('the verdict does not depend on anything but the browser and the minimums', () {
      forAll(integer(min: _chromeMajorMin, max: _chromeMajorMax), (major) {
        final a = evaluateBrowser(_info(_chromeUa(major, '0.0.0')), _config('113.0'));
        final b = evaluateBrowser(_info(_chromeUa(major, '0.0.0')), _config('113.0'));
        expect(a.runtimeType, b.runtimeType);
        expect(a is BrowserSupported, major >= 113);
      });
    });
  });

  group('parseBrowser and unknown browsers', () {
    // Pieces that hit every parser rule, so mixes reach more than the final "unknown" branch.
    const pieces = [
      'Mozilla/5.0',
      '(iPhone; CPU iPhone OS 18_2 like Mac OS X)',
      '(Macintosh; Intel Mac OS X 10_15_7)',
      'AppleWebKit/605.1.15',
      'Chrome/157.0.0.0',
      'Chromium/120.0',
      'Edg/130.0',
      'EdgA/130.0',
      'Firefox/130.0',
      'FxiOS/130.0',
      'CriOS/157.0',
      'Version/18.2',
      'Version/',
      'Safari/605.1.15',
      'OPR/110.0',
      'OS 99_',
      'Chrome/',
      '99999999999999999999999.1',
      '',
      '\u0000',
    ];
    final mixed = list(constantFrom(pieces), maxLength: 8).map((p) => p.join(' '));
    final randomText = string(maxLength: 200);

    property('parseBrowser never throws, and an unknown result is never unsupported', () {
      forAll(combine3(mixed, randomText, integer(min: 0, max: 6)), (v) {
        final (mix, random, touch) = v;
        for (final ua in [mix, random, '$mix $random']) {
          final info = _info(ua, touch: touch);
          final parsed = parseBrowser(info);
          final verdict = evaluateBrowser(info, _config('113.0'));
          if (parsed.family == BrowserFamily.unknown) {
            expect(verdict, isA<BrowserUnknown>(), reason: ua);
            expect(verdict, isNot(isA<BrowserUnsupported>()), reason: ua);
          }
        }
      });
    });
  });

  group('evaluateBrowser on WebKit below the minimum', () {
    const templates = [
      // Safari, Chrome, Firefox and Edge on iPhone, then Safari on iPad. `{v}` is the iOS version.
      'Mozilla/5.0 (iPhone; CPU iPhone OS {v} like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) '
          'Version/{v} Mobile/15E148 Safari/604.1',
      'Mozilla/5.0 (iPhone; CPU iPhone OS {v} like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) '
          'CriOS/157.0.8103.79 Mobile/15E148 Safari/604.1',
      'Mozilla/5.0 (iPhone; CPU iPhone OS {v} like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) '
          'FxiOS/130.0 Mobile/15E148 Safari/605.1.15',
      'Mozilla/5.0 (iPhone; CPU iPhone OS {v} like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) '
          'Version/18.0 EdgiOS/130.0 Mobile/15E148 Safari/605.1.15',
      'Mozilla/5.0 (iPad; CPU OS {v} like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) '
          'Version/{v} Mobile/15E148 Safari/604.1',
    ];

    property('an iOS version below the minimum is webkitTutorUnavailable, never unsupported', () {
      forAll(combine3(constantFrom(templates), integer(min: 1, max: 25), integer(min: 0, max: 9)), (v) {
        final (template, major, minor) = v;
        final ua = template.replaceAll('{v}', '${major}_$minor');
        final verdict = evaluateBrowser(_info(ua), _config('113.0'));
        expect(verdict, isA<BrowserWebkitTutorUnavailable>(), reason: ua);
        expect((verdict as BrowserWebkitTutorUnavailable).platform, WebkitPlatform.ios);
      });
    });

    property('an iOS version at or above the minimum is supported', () {
      forAll(combine3(constantFrom(templates), integer(min: 26, max: 40), integer(min: 0, max: 9)), (v) {
        final (template, major, minor) = v;
        final ua = template.replaceAll('{v}', '${major}_$minor');
        expect(evaluateBrowser(_info(ua), _config('113.0')), isA<BrowserSupported>(), reason: ua);
      });
    });
  });
}
