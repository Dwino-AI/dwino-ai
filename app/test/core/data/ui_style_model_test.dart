import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/models/user_models.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> _json([Map<String, Object?> extra = const {}]) => {'uid': 'u1', 'displayName': 'Ada', ...extra};

void main() {
  group('UiStyle wire values', () {
    test('wire names are standard and spooky', () {
      expect(UiStyle.standard.wire, 'standard');
      expect(UiStyle.spooky.wire, 'spooky');
    });

    test('tryParse reads known values and returns null for anything else', () {
      expect(UiStyle.tryParse('standard'), UiStyle.standard);
      expect(UiStyle.tryParse('spooky'), UiStyle.spooky);
      for (final bad in [null, '', 'Spooky', ' spooky', 'neon', 'unknown']) {
        expect(UiStyle.tryParse(bad), isNull, reason: '$bad');
      }
    });
  });

  group('UserProfile.uiStyle', () {
    test('reads and writes both styles', () {
      for (final style in UiStyle.values) {
        final profile = UserProfile.fromJson(_json({'uiStyle': style.wire}));
        expect(profile.uiStyle, style);
        expect(profile.toJson()['uiStyle'], style.wire);
      }
    });

    test('an absent, null, empty or unknown value reads as null and never throws', () {
      expect(UserProfile.fromJson(_json()).uiStyle, isNull);
      expect(UserProfile.fromJson(_json({'uiStyle': null})).uiStyle, isNull);
      expect(UserProfile.fromJson(_json({'uiStyle': ''})).uiStyle, isNull);
      expect(UserProfile.fromJson(_json({'uiStyle': 'neon'})).uiStyle, isNull);
    });

    test('a profile without a style does not write the field, and the schema version is unchanged', () {
      final profile = UserProfile.fromJson(_json());
      expect(profile.toJson().containsKey('uiStyle'), isFalse);
      expect(profile.schemaVersion, 1);
    });
  });
}
