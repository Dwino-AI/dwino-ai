import 'package:dwino_ai/core/capability/self_test_runner.dart';
import 'package:dwino_ai/core/models/model_store.dart';

/// A revocable reference to a stored model file: a file path (native) or a `blob:` URL (web).
abstract interface class ModelHandle {
  /// A file path (native) or a `blob:` URL (web). Valid until [release].
  String get location;

  /// Revokes the URL on web; a no-op on native. Safe to call twice.
  Future<void> release();
}

/// A handle with a fixed [location] and an optional [onRelease] callback.
class SimpleModelHandle implements ModelHandle {
  SimpleModelHandle(this.location, [this.onRelease]);

  @override
  final String location;
  final Future<void> Function()? onRelease;
  bool _released = false;

  @override
  Future<void> release() async {
    if (_released) return;
    _released = true;
    await onRelease?.call();
  }
}

/// Opens the stored file [id]: `pathOf` first, then `openUrl`. Throws `SelfTestFailure('open_failed')` when the
/// file is missing or unreadable.
Future<ModelHandle> openModel(ModelFileStore store, String id) async {
  try {
    final path = await store.pathOf(id);
    if (path != null) return SimpleModelHandle(path);
    final handle = await store.openUrl(id);
    if (handle != null) return handle;
  } catch (_) {
    // Falls through to the single failure code.
  }
  throw const SelfTestFailure('open_failed');
}
