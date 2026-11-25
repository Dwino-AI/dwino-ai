import 'package:dwino_ai/core/utils/app_error.dart';
import 'package:dwino_ai/core/utils/error_description.dart';
import 'package:firebase_core/firebase_core.dart' show FirebaseException;
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_test/flutter_test.dart' hide Timeout;

class _Unknown implements Exception {
  @override
  String toString() => 'Unknown: SECRET';
}

class TaskException implements Exception {
  @override
  String toString() => 'TaskException: model failed to load';
}

void main() {
  test('FirebaseException keeps code and message', () {
    final e = FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied', message: 'denied');
    final d = describeError(e, includeMessage: true);
    expect((d.type, d.code, d.message), ('FirebaseException', 'permission-denied', 'denied'));
    expect(isSafeErrorSource(e), isTrue);
  });

  test('PlatformException, StateError, ArgumentError and TaskException are safe sources', () {
    final p = describeError(PlatformException(code: 'mic', message: 'busy'), includeMessage: true);
    expect((p.code, p.message), ('mic', 'busy'));
    expect(describeError(StateError('bad state'), includeMessage: true).message, 'bad state');
    expect(describeError(ArgumentError('bad arg'), includeMessage: true).message, 'bad arg');
    expect(describeError(TaskException(), includeMessage: true).message, contains('model failed'));
  });

  test('AppError gives its code and no message', () {
    final d = describeError(const Timeout(), includeMessage: true);
    expect(d.code, 'timeout');
    expect(d.message, isNull);
  });

  test('unknown and content-carrying errors give the type only', () {
    expect(isSafeErrorSource(_Unknown()), isFalse);
    expect(isSafeErrorSource(const FormatException('SECRET')), isFalse);
    for (final e in [_Unknown(), const FormatException('SECRET'), Exception('SECRET')]) {
      final d = describeError(e, includeMessage: true);
      expect(d.message, isNull);
      expect(d.code, isNull);
    }
  });

  test('the message is left out unless requested', () {
    expect(describeError(StateError('x')).message, isNull);
  });
}
