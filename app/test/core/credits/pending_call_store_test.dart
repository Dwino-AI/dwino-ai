import 'package:dwino_ai/core/credits/pending_calls.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

PendingCall _call(String id) => PendingCall(
  requestId: id,
  workspaceId: 'p-u1',
  actorId: 'u1',
  sessionId: 's1',
  reason: LedgerReason.companionQuiz,
  modelId: 'm',
  priceVersion: 'p',
  maxCostMicro: 5,
  startedAt: DateTime.utc(2026),
);

void main() {
  test('calls survive a restart in insertion order, with their usage', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = PreferencesPendingCallStore(prefs);
    await Future.wait([store.put(_call('a')), store.put(_call('b'))]);
    await store.put(_call('a').withUsage(const {'textIn': 2}, 9));
    final reopened = await PreferencesPendingCallStore(prefs).all();
    expect(reopened.map((c) => c.requestId), ['a', 'b']);
    expect(reopened.first.hasUsage, isTrue);
    expect(reopened.first.reason, LedgerReason.companionQuiz);
    expect(reopened.last.hasUsage, isFalse);
    await store.remove('a');
    await store.remove('b');
    expect(prefs.getString(PreferencesPendingCallStore.key), isNull);
  });
  test('a damaged entry is dropped instead of failing the start', () async {
    SharedPreferences.setMockInitialValues({PreferencesPendingCallStore.key: '[{"requestId":1},"x"]'});
    expect(await PreferencesPendingCallStore(await SharedPreferences.getInstance()).all(), isEmpty);
  });
}
