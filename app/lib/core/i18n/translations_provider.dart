import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The current translations for code that has no `BuildContext` (controllers, error mapping). Rebuilds when the
/// locale changes; tests override it with a fixed instance.
///
/// Written by hand: the Riverpod generator cannot resolve `Translations`, because Slang generates it in the same
/// build run.
final translationsProvider = Provider<Translations>((ref) {
  final subscription = LocaleSettings.getLocaleStream().listen((_) => ref.invalidateSelf());
  ref.onDispose(subscription.cancel);
  return LocaleSettings.instance.currentTranslations;
});
