import 'package:dwino_ai/core/services/telemetry/error_scrubber.dart';
import 'package:dwino_ai/core/utils/app_error.dart';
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
  // Beta: log lines carry the full error. Crash reports (ErrorScrubber) still drop content.
  property('Feature: dwino-ai-platform, Property 48: Log lines carry the full error while the beta runs', () {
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
        expect(line, contains(secret));
        expect(line, contains('count=$number'));

        final scrubbed = ErrorScrubber.scrub(_ContentError(secret));
        expect(scrubbed.toString().contains(secret), isFalse);
        expect(scrubbed.toString(), '_ContentError');

        // Safe sources keep code and message.
        final safe = AppLog.format(
          code,
          error: PlatformException(code: 'mic-denied', message: 'no permission'),
        );
        expect(
          safe,
          contains(
            'type=PlatformException code=mic-denied | PlatformException: PlatformException(mic-denied, no permission',
          ),
        );
      },
    );
  });

  test('records and breadcrumbs carry the error, its cause chain, the detail and both stacks', () {
    final records = <LogRecord>[];
    final crumbs = <String>[];
    AppLog.breadcrumbSink = crumbs.add;
    Logger.root.level = Level.ALL;
    final sub = Logger.root.onRecord.listen(records.add);
    final original = StateError('boom-original');
    final error = ServerError(detail: 'because of X', cause: original, causeStack: StackTrace.current);
    AppLog.error(LogCode.unhandled, error: error, stackTrace: StackTrace.current, detail: 'extra', fields: {'n': 4});
    AppLog.info(LogCode.bootstrapDone);
    final line = records.first.message;
    expect(line, startsWith('unhandled detail="extra" type=ServerError code=server_error'));
    expect(line, contains('detail: because of X'));
    expect(line, contains('cause: StateError: Bad state: boom-original'));
    expect(line, contains(' n=4'));
    expect(line, contains('\nstack:\n'));
    expect(line, contains('cause stack (StateError):'));
    expect(records.first.error, same(error));
    // The Crashlytics breadcrumb is redacted: code, type, error code and numbers only.
    expect(crumbs, ['unhandled type=ServerError code=server_error n=4', 'bootstrapDone']);
    sub.cancel();
    AppLog.breadcrumbSink = null;
  });
}
