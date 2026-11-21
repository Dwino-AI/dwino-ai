import 'package:dwino_ai/core/utils/app_error.dart';

/// Outcome of an operation that can fail with an [AppError].
sealed class Result<T> {
  const Result();

  bool get isOk => this is Ok<T>;

  T? get valueOrNull => switch (this) {
    Ok<T>(:final value) => value,
    Err<T>() => null,
  };

  AppError? get errorOrNull => switch (this) {
    Ok<T>() => null,
    Err<T>(:final error) => error,
  };

  Result<R> map<R>(R Function(T value) transform) => switch (this) {
    Ok<T>(:final value) => Ok(transform(value)),
    Err<T>(:final error) => Err(error),
  };

  T getOrElse(T Function(AppError error) fallback) => switch (this) {
    Ok<T>(:final value) => value,
    Err<T>(:final error) => fallback(error),
  };
}

final class Ok<T> extends Result<T> {
  final T value;
  const Ok(this.value);
}

final class Err<T> extends Result<T> {
  final AppError error;
  const Err(this.error);
}
