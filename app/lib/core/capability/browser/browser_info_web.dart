import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'browser_info.dart';

/// Reads `navigator.userAgent`, `navigator.userAgentData` and `navigator.maxTouchPoints`. Never throws: a missing
/// or unusual value becomes an empty field, which the parser maps to an unknown browser.
BrowserInfo? readBrowserInfo() {
  try {
    final navigator = globalContext.getProperty<JSAny?>('navigator'.toJS);
    if (!navigator.isA<JSObject>()) return const BrowserInfo(userAgent: '');
    final nav = navigator as JSObject;
    final userAgent = _string(nav, 'userAgent');
    final touch = nav.getProperty<JSAny?>('maxTouchPoints'.toJS);
    final brands = <String, String>{};
    var platform = '';
    final data = nav.getProperty<JSAny?>('userAgentData'.toJS);
    if (data.isA<JSObject>()) {
      final dataObject = data as JSObject;
      platform = _string(dataObject, 'platform');
      final list = dataObject.getProperty<JSAny?>('brands'.toJS);
      if (list.isA<JSArray>()) {
        for (final item in (list as JSArray<JSAny?>).toDart) {
          if (item.isA<JSObject>()) {
            final brand = _string(item as JSObject, 'brand');
            if (brand.isNotEmpty) brands[brand] = _string(item, 'version');
          }
        }
      }
    }
    return BrowserInfo(
      userAgent: userAgent,
      brands: brands,
      platform: platform,
      maxTouchPoints: touch.isA<JSNumber>() ? (touch as JSNumber).toDartInt : 0,
    );
  } catch (_) {
    return const BrowserInfo(userAgent: '');
  }
}

String _string(JSObject object, String name) {
  final value = object.getProperty<JSAny?>(name.toJS);
  return value.isA<JSString>() ? (value as JSString).toDart : '';
}
