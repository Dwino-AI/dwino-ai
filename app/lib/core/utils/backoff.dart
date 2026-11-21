import 'dart:math';

/// Jittered exponential backoff: the delay before attempt `n` is uniform in `[0, min(cap, base * 2^n)]`.
class Backoff {
  final Duration base;
  final Duration cap;
  final int maxAttempts;

  const Backoff({
    this.base = const Duration(seconds: 1),
    this.cap = const Duration(seconds: 30),
    this.maxAttempts = 3,
  });

  /// User-driven calls (cap 30 s, 3 attempts).
  static const userDriven = Backoff();

  /// Rate-limited requests: first delay at most 1 s, never more than 8 s, 3 attempts.
  static const rateLimited = Backoff(cap: Duration(seconds: 8));

  /// Background retries such as settlement and index sync: up to 5 minutes, no attempt limit.
  static const background = Backoff(cap: Duration(minutes: 5), maxAttempts: 1 << 30);

  /// Upper bound of the delay for a zero-based [attempt].
  Duration maxDelay(int attempt) {
    final exponent = attempt.clamp(0, 30);
    final micros = base.inMicroseconds * (1 << exponent);
    return Duration(microseconds: min(micros, cap.inMicroseconds));
  }

  Duration delay(int attempt, Random random) {
    final upper = maxDelay(attempt).inMicroseconds;
    return Duration(microseconds: upper == 0 ? 0 : random.nextInt(upper + 1));
  }

  /// Whether a zero-based [attempt] index is still allowed.
  bool allows(int attempt) => attempt < maxAttempts;

  /// Runs [action], retrying while [retryIf] accepts the error and attempts remain.
  Future<T> run<T>(
    Future<T> Function() action, {
    bool Function(Object error)? retryIf,
    Random? random,
    Future<void> Function(Duration delay)? sleep,
  }) async {
    final rng = random ?? Random();
    final wait = sleep ?? Future<void>.delayed;
    var attempt = 0;
    while (true) {
      try {
        return await action();
      } catch (error) {
        attempt++;
        if (!allows(attempt) || (retryIf != null && !retryIf(error))) rethrow;
        await wait(delay(attempt - 1, rng));
      }
    }
  }
}
