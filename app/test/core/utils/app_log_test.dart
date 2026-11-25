import 'package:dwino_ai/core/services/telemetry/error_scrubber.dart';
import 'package:dwino_ai/core/utils/app_log.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';
import 'package:logging/logging.dart';

/// An exception whose message carries user content.
class _ContentError implements Exception {
  final String content;
  _ContentError(this.content);
  @override
  String toString() => 'ContentError: $content';
}

void main() {
  // Feature: dwino-ai-platform, Property 48: Logs and crash reports contain no content
  property('Feature: dwino-ai-platform, Property 48: Log lines carry the error type and message', () {
    forAll(
      combine3(
        string(minLength: 1, maxLength: 80),
        integer(min: 0, max: LogCode.values.length - 1),
        integer(min: -1000000, max: 1000000),
      ),
      (v) {
        final (raw, codeIndex, number) = v;
        final secret = 'SECRET-$raw';
        final code = LogCode.values[codeIndex];
        final line = AppLog.format(code, error: _ContentError(secret), fields: {'count': number});
        expect(line, startsWith(code.name));
        expect(line, contains('type=_ContentError'));
        expect(line.contains(secret), isFalse);
        expect(line, contains('count=$number'));

        final scrubbed = ErrorScrubber.scrub(_ContentError(secret));
        expect(scrubbed.toString().contains(secret), isFalse);
        expect(scrubbed.toString(), '_ContentError');

        // Safe sources keep code and message.
        final safe = AppLog.format(code, error: PlatformException(code: 'mic-denied', message: 'no permission'));
        expect(safe, contains('type=PlatformException code=mic-denied | no permission'));
      },
    );
  });

  test('emitted records and breadcrumbs carry the error type, never content or an error object', () {
    const secret = 'SECRET-student-homework';
    final lines = <String>[];
    final records = <LogRecord>[];
    AppLog.breadcrumbSink = lines.add;
    Logger.root.level = Level.ALL;
    final sub = Logger.root.onRecord.listen(records.add);
    AppLog.error(LogCode.unhandled, error: _ContentError(secret), stackTrace: StackTrace.current, fields: {'n': 4});
    AppLog.info(LogCode.bootstrapDone);
    // Tests run with kDebugMode, so the raw error may travel in the record for the console only.
    expect(records.map((r) => r.message), contains('unhandled type=_ContentError n=4'));
    expect(lines.any((l) => l.contains(secret)), isFalse);
    expect(records.any((r) => r.message.contains(secret)), isFalse);
    sub.cancel();
    AppLog.breadcrumbSink = null;
  });
}
