import 'package:dwino_ai/core/capability/browser/browser_info.dart';
import 'package:dwino_ai/core/capability/browser/browser_parser.dart';
import 'package:dwino_ai/core/capability/browser/browser_verdict.dart';
import 'package:dwino_ai/core/capability/browser/version_compare.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:flutter_test/flutter_test.dart';

const _chromeReduced =
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) '
    'Chrome/157.0.0.0 Safari/537.36';
const _chromeFull =
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) '
    'Chrome/157.0.8103.79 Safari/537.36';
const _edgeDesktop = '$_chromeReduced Edg/157.0.3000.10';
const _edgeAndroid =
    'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) '
    'Chrome/157.0.0.0 Mobile Safari/537.36 EdgA/157.0.3000.10';
const _firefoxDesktop = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:130.0) Gecko/20100101 Firefox/130.0';
const _firefoxAndroid = 'Mozilla/5.0 (Android 14; Mobile; rv:130.0) Gecko/130.0 Firefox/130.0';
const _firefoxIos =
    'Mozilla/5.0 (iPhone; CPU iPhone OS 18_2 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) '
    'FxiOS/130.0 Mobile/15E148 Safari/605.1.15';
const _safariMac =
    'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) '
    'Version/18.2 Safari/605.1.15';
const _safariMac26 =
    'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) '
    'Version/26.0 Safari/605.1.15';
const _safariIphone =
    'Mozilla/5.0 (iPhone; CPU iPhone OS 18_2 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) '
    'Version/18.2 Mobile/15E148 Safari/604.1';
const _safariIphone26 =
    'Mozilla/5.0 (iPhone; CPU iPhone OS 26_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) '
    'Version/26.0 Mobile/15E148 Safari/604.1';
const _safariIpad =
    'Mozilla/5.0 (iPad; CPU OS 17_5 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) '
    'Version/17.5 Mobile/15E148 Safari/604.1';
const _crios =
    'Mozilla/5.0 (iPhone; CPU iPhone OS 18_2 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) '
    'CriOS/157.0.8103.79 Mobile/15E148 Safari/604.1';
const _edgios =
    'Mozilla/5.0 (iPhone; CPU iPhone OS 18_2 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) '
    'Version/18.0 EdgiOS/130.0 Mobile/15E148 Safari/605.1.15';
const _opera = '$_chromeReduced OPR/110.0.0.0';
const _samsung =
    'Mozilla/5.0 (Linux; Android 14; SM-S911B) AppleWebKit/537.36 (KHTML, like Gecko) '
    'SamsungBrowser/25.0 Chrome/121.0.0.0 Mobile Safari/537.36';

BrowserInfo _info(String ua, {Map<String, String> brands = const {}, int touch = 0}) =>
    BrowserInfo(userAgent: ua, brands: brands, maxTouchPoints: touch);

const _config = BrowserSupportConfig(
  minVersions: {'chrome': '113.0', 'edge': '113.0', 'firefox': '115.0', 'safari': '26.0'},
);

void main() {
  group('compareVersions', () {
    test('missing segments count as 0', () {
      expect(compareVersions('113', '113.0'), 0);
      expect(compareVersions('113.0.0', '113'), 0);
      expect(compareVersions('113', '113.0.1'), lessThan(0));
    });

    test('leading zeros are numeric', () {
      expect(compareVersions('113.05', '113.5'), 0);
      expect(compareVersions('1.007', '1.7'), 0);
    });

    test('numeric, not lexicographic', () {
      expect(compareVersions('99.0', '113.0'), lessThan(0));
      expect(compareVersions('113.0', '99.0'), greaterThan(0));
      expect(compareVersions('9', '10'), lessThan(0));
    });

    test('long Chrome version against a short minimum', () {
      expect(compareVersions('157.0.8103.79', '113.0'), greaterThan(0));
      expect(compareVersions('112.0.9999.9', '113.0'), lessThan(0));
    });

    test('garbage never throws', () {
      expect(() => compareVersions('', 'abc'), returnsNormally);
      expect(compareVersions('', ''), 0);
    });
  });

  group('parseBrowser', () {
    void expectParsed(BrowserInfo i, BrowserFamily f, String v, [WebkitPlatform? p]) {
      final r = parseBrowser(i);
      expect(r.family, f);
      expect(r.version, v);
      expect(r.platform, p);
    }

    test('Chrome reduced and full', () {
      expectParsed(_info(_chromeReduced), BrowserFamily.chrome, '157.0.0.0');
      expectParsed(_info(_chromeFull), BrowserFamily.chrome, '157.0.8103.79');
    });

    test('Chrome takes the major from userAgentData brands', () {
      expectParsed(_info(_chromeReduced, brands: {'Google Chrome': '158'}), BrowserFamily.chrome, '158');
    });

    test('Edge desktop and Android', () {
      expectParsed(_info(_edgeDesktop), BrowserFamily.edge, '157.0.3000.10');
      expectParsed(_info(_edgeAndroid), BrowserFamily.edge, '157.0.3000.10');
    });

    test('Firefox desktop, Android and iOS', () {
      expectParsed(_info(_firefoxDesktop), BrowserFamily.firefox, '130.0');
      expectParsed(_info(_firefoxAndroid), BrowserFamily.firefox, '130.0');
      expectParsed(_info(_firefoxIos), BrowserFamily.iosWebKit, '18.2', WebkitPlatform.ios);
    });

    test('Safari macOS uses Version/, never Safari/', () {
      expectParsed(_info(_safariMac), BrowserFamily.safari, '18.2', WebkitPlatform.macos);
    });

    test('iPhone and iPad Safari use the iOS version', () {
      expectParsed(_info(_safariIphone), BrowserFamily.iosWebKit, '18.2', WebkitPlatform.ios);
      expectParsed(_info(_safariIpad), BrowserFamily.iosWebKit, '17.5', WebkitPlatform.ios);
    });

    test('CriOS and EdgiOS use the iOS version', () {
      expectParsed(_info(_crios), BrowserFamily.iosWebKit, '18.2', WebkitPlatform.ios);
      expectParsed(_info(_edgios), BrowserFamily.iosWebKit, '18.2', WebkitPlatform.ios);
    });

    test('iPadOS in desktop mode (Macintosh with touch) is iOS WebKit', () {
      expectParsed(_info(_safariMac, touch: 5), BrowserFamily.iosWebKit, '18.2', WebkitPlatform.ios);
    });

    test('Brave (brand) and Opera and Samsung are Chromium by Chrome/ token', () {
      expectParsed(_info(_chromeReduced, brands: {'Brave': '130', 'Chromium': '130'}), BrowserFamily.chromium, '130');
      expectParsed(_info(_opera), BrowserFamily.chromium, '157.0.0.0');
      expectParsed(_info(_samsung), BrowserFamily.chromium, '121.0.0.0');
    });

    test('empty string and bot are unknown', () {
      expect(parseBrowser(_info('')).family, BrowserFamily.unknown);
      expect(parseBrowser(_info('   ')).family, BrowserFamily.unknown);
      expect(parseBrowser(_info('Mozilla/5.0 (compatible; Bot)')).family, BrowserFamily.unknown);
      expect(parseBrowser(_info('Googlebot/2.1 (+http://www.google.com/bot.html)')).family, BrowserFamily.unknown);
    });
  });

  group('evaluateBrowser', () {
    BrowserVerdict v(String ua, {Map<String, String> brands = const {}, int touch = 0}) =>
        evaluateBrowser(_info(ua, brands: brands, touch: touch), _config);

    test('Chrome 157 reduced and full are supported', () {
      expect(v(_chromeReduced), isA<BrowserSupported>());
      expect(v(_chromeFull), isA<BrowserSupported>());
    });

    test('Chrome exactly at the minimum is supported, below is unsupported with version', () {
      expect(
        v('Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 Chrome/113.0.0.0 Safari/537.36'),
        isA<BrowserSupported>(),
      );
      final r = v('Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 Chrome/99.0.0.0 Safari/537.36');
      expect(r, isA<BrowserUnsupported>());
      expect((r as BrowserUnsupported).browser, 'chrome');
      expect(r.version, '99.0.0.0');
    });

    test('Edge and Firefox use their own minimums', () {
      expect(v(_edgeDesktop), isA<BrowserSupported>());
      expect(v('$_chromeReduced Edg/100.0.0.0'), isA<BrowserUnsupported>());
      expect(v(_firefoxDesktop), isA<BrowserSupported>());
      final r = v('Mozilla/5.0 (Android 14; Mobile; rv:100.0) Gecko/100.0 Firefox/100.0');
      expect((r as BrowserUnsupported).browser, 'firefox');
    });

    test('other Chromium browsers compare against the Chrome minimum', () {
      expect(v(_opera), isA<BrowserSupported>());
      expect(v(_samsung), isA<BrowserSupported>());
    });

    test('WebKit 18 on iOS gives webkitTutorUnavailable(ios), never unsupported', () {
      for (final ua in [_safariIphone, _safariIpad, _crios, _edgios, _firefoxIos]) {
        final r = v(ua);
        expect(r, isA<BrowserWebkitTutorUnavailable>(), reason: ua);
        expect((r as BrowserWebkitTutorUnavailable).platform, WebkitPlatform.ios);
      }
    });

    test('Safari 18 on macOS gives webkitTutorUnavailable(macos)', () {
      final r = v(_safariMac);
      expect((r as BrowserWebkitTutorUnavailable).platform, WebkitPlatform.macos);
    });

    test('WebKit 26 is supported', () {
      expect(v(_safariMac26), isA<BrowserSupported>());
      expect(v(_safariIphone26), isA<BrowserSupported>());
    });

    test('unknown user agents are unknown, not unsupported', () {
      expect(v(''), isA<BrowserUnknown>());
      expect(v('Mozilla/5.0 (compatible; Bot)'), isA<BrowserUnknown>());
    });

    test('Chromium without a Chrome/ token is unknown', () {
      expect(
        v('Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chromium/120.0 Safari/537.36'),
        isA<BrowserUnknown>(),
      );
    });

    test('a missing minimum never blocks', () {
      expect(evaluateBrowser(_info(_chromeFull), const BrowserSupportConfig(minVersions: {})), isA<BrowserSupported>());
    });
  });
}
