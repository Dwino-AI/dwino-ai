import 'browser_info.dart';

/// Native builds and bare VMs have no browser: the check is skipped.
BrowserInfo? readBrowserInfo() => null;
