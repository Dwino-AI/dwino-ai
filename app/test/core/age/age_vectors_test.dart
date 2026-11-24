import 'dart:convert';
import 'dart:io';

import 'package:dwino_ai/core/age/age.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:flutter_test/flutter_test.dart';

DateTime _at(Map<String, Object?> v) =>
    DateTime.utc(v['nowYear'] as int, v['nowMonth'] as int, v['nowDay'] as int);

void main() {
  final vectors = jsonDecode(
    File('../shared/age/vectors.json').readAsStringSync(),
  ) as Map<String, Object?>;
  List<Map<String, Object?>> list(String key) =>
      (vectors[key] as List).cast<Map<String, Object?>>();

  test('youngestAge vectors', () {
    for (final v in list('youngestAge')) {
      expect(
        youngestAge(
          birthYear: v['birthYear'] as int,
          birthMonth: v['birthMonth'] as int,
          now: _at(v),
        ),
        v['expected'],
        reason: '$v',
      );
    }
  });

  test('ageBand vectors', () {
    for (final v in list('ageBand')) {
      final config = ConsentConfig(
        minimumAge: v['minimumAge'] as int,
        consentAge: v['consentAge'] as int,
        termsVersion: 't',
        privacyVersion: 'p',
      );
      final band = ageBand(
        birthYear: v['birthYear'] as int,
        birthMonth: v['birthMonth'] as int,
        now: _at(v),
        config: config,
      );
      expect(band.name, v['expected'], reason: '$v');
    }
  });

  test('validBirth vectors', () {
    for (final v in list('validBirth')) {
      expect(
        isValidBirth(
          birthYear: v['birthYear'] as int,
          birthMonth: v['birthMonth'] as int,
          now: _at(v),
        ),
        v['expected'],
        reason: '$v',
      );
    }
  });
}
