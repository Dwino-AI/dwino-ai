/// The page history as [BaseUrlRunner] needs it. The web implementation wraps `window.history` and `location`; tests
/// use a fake.
abstract interface class PageHistory {
  /// The current page URL (`location.href`).
  String get href;

  /// The `<base href>` URL (`document.baseURI`).
  String get baseUri;

  /// The current `history.state`.
  Object? get state;

  /// `history.replaceState(state, '', url)`.
  void replace(Object? state, String url);
}

/// Runs a callback with the page URL set to the base URL (see `runAtBaseUrl`).
class BaseUrlRunner {
  BaseUrlRunner(this._history);

  final PageHistory _history;
  int _active = 0;
  String? _original;

  Future<T> run<T>(Future<T> Function() open) async {
    final base = _history.baseUri;
    if (_active == 0) {
      if (_history.href == base) return open();
      _original = _history.href;
      _history.replace(_history.state, base);
    }
    _active++;
    try {
      return await open();
    } finally {
      _active--;
      if (_active == 0) {
        final original = _original;
        _original = null;
        // Restore only if nobody navigated meanwhile.
        if (original != null && _history.href == base) _history.replace(_history.state, original);
      }
    }
  }
}
