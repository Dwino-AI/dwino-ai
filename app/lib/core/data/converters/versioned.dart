/// Highest `schemaVersion` this build can read and write.
const int kSupportedSchemaVersion = 1;

/// A decoded document, or the raw data of a document written by a newer app.
///
/// A [Forward] item is shown read-only with an update prompt and is never written back.
sealed class Versioned<T> {
  const Versioned();

  /// The value of a [Current] item, or null for a [Forward] item.
  T? get valueOrNull => switch (this) {
    Current<T>(:final value) => value,
    Forward<T>() => null,
  };

  bool get isForward => this is Forward<T>;

  /// Decodes [data] when its `schemaVersion` (a missing one counts as 1) is supported, otherwise returns [Forward].
  /// A document that fails to parse at a supported version still throws, because that is a bug and not a newer app.
  static Versioned<T> decode<T>(
    Map<String, Object?> data,
    T Function(Map<String, Object?> data) fromJson, {
    int supported = kSupportedSchemaVersion,
  }) {
    final version = data['schemaVersion'];
    final v = version is int ? version : 1;
    if (v > supported) return Forward<T>(raw: Map.unmodifiable(data), schemaVersion: v);
    return Current<T>(fromJson(data));
  }
}

final class Current<T> extends Versioned<T> {
  final T value;
  const Current(this.value);

  @override
  bool operator ==(Object other) => other is Current<T> && other.value == value;

  @override
  int get hashCode => Object.hash(Current, value);
}

final class Forward<T> extends Versioned<T> {
  final Map<String, Object?> raw;
  final int schemaVersion;
  const Forward({required this.raw, required this.schemaVersion});
}
