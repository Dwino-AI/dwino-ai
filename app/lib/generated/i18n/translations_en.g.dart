///
/// Generated file. Do not edit.
///
// coverage:ignore-file
// ignore_for_file: type=lint, unused_import

part of 'translations.g.dart';

// Path: <root>
typedef TranslationsEn = Translations; // ignore: unused_element

class Translations with BaseTranslations<AppLocale, Translations> {
  /// Returns the current translations of the given [context].
  ///
  /// Usage:
  /// final tr = Translations.of(context);
  static Translations of(BuildContext context) => InheritedLocaleData.of<AppLocale, Translations>(context).translations;

  /// You can call this constructor and build your own translation instance of this locale.
  /// Constructing via the enum [AppLocale.build] is preferred.
  Translations({
    Map<String, Node>? overrides,
    PluralResolver? cardinalResolver,
    PluralResolver? ordinalResolver,
    TranslationMetadata<AppLocale, Translations>? meta,
  }) : assert(overrides == null, 'Set "translation_overrides: true" in order to enable this feature.'),
       _meta =
           meta ??
           TranslationMetadata(
             locale: AppLocale.en,
             overrides: overrides ?? {},
             cardinalResolver: cardinalResolver,
             ordinalResolver: ordinalResolver,
           ) {
    _meta.setFlatMapFunction(_flatMapFunction);
  }

  /// Metadata for the translations of <en>.
  final TranslationMetadata<AppLocale, Translations> _meta;
  @override
  TranslationMetadata<AppLocale, Translations> get $meta => _meta;

  /// Access flat map
  dynamic operator [](String key) => _meta.getTranslation(key);

  late final Translations _root = this; // ignore: unused_field

  Translations $copyWith({TranslationMetadata<AppLocale, Translations>? meta}) =>
      Translations(meta: meta ?? this.$meta);

  // Translations
  late final Translations$common$en common = Translations$common$en.internal(_root);
  late final Translations$core$en core = Translations$core$en.internal(_root);
  late final Translations$auth$en auth = Translations$auth$en.internal(_root);
  late final Translations$errors$en errors = Translations$errors$en.internal(_root);
}

// Path: common
class Translations$common$en {
  Translations$common$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Dwino AI'
  String get appName => 'Dwino AI';

  /// en: 'and'
  String get and => 'and';

  /// en: 'or'
  String get or => 'or';

  /// en: 'Try again'
  String get retry => 'Try again';

  /// en: 'Cancel'
  String get cancel => 'Cancel';

  /// en: 'Close'
  String get close => 'Close';

  /// en: 'Dismiss'
  String get dismiss => 'Dismiss';

  /// en: 'Loading'
  String get loading => 'Loading';

  /// en: 'You are offline. Some features are unavailable.'
  String get offline => 'You are offline. Some features are unavailable.';

  /// en: 'Something went wrong'
  String get errorTitle => 'Something went wrong';

  /// en: 'Personal'
  String get personalWorkspace => 'Personal';

  /// en: 'Teacher'
  String get teacherWorkspace => 'Teacher';

  /// en: 'Switch workspace'
  String get workspaceSwitcher => 'Switch workspace';

  /// en: 'Ready'
  String get downloadReady => 'Ready';

  /// en: 'Verifying…'
  String get downloadVerifying => 'Verifying…';

  /// en: 'Download failed'
  String get downloadFailed => 'Download failed';

  /// en: 'Low balance'
  String get creditsLow => 'Low balance';

  /// en: '(one) {{count} minute ago} (other) {{count} minutes ago}'
  String minutesAgo({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(
    count,
    one: '${count} minute ago',
    other: '${count} minutes ago',
  );
}

// Path: core
class Translations$core$en {
  Translations$core$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations
  late final Translations$core$widgets$en widgets = Translations$core$widgets$en.internal(_root);
}

// Path: auth
class Translations$auth$en {
  Translations$auth$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'By signing up, you agree to our'
  String get disclaimerPrefixPreceding => 'By signing up, you agree to our';

  /// en: 'By signing in, you agree to our'
  String get disclaimerPrefixPreceding2 => 'By signing in, you agree to our';

  /// en: 'Terms of Service'
  String get termsOfService => 'Terms of Service';

  /// en: 'Privacy Policy'
  String get privacyPolicy => 'Privacy Policy';

  /// en: 'Your email is verified.'
  String get successBannerConfirming => 'Your email is verified.';

  /// en: 'Verification was cancelled.'
  String get errorBannerDisplayed => 'Verification was cancelled.';

  late final Translations$auth$welcome$en welcome = Translations$auth$welcome$en.internal(_root);

  /// en: 'Welcome back, {name}'
  String welcomeBack({required Object name}) => 'Welcome back, ${name}';

  /// en: 'You were signed out because this account is disabled or was deleted.'
  String get signedOutAccountDisabled => 'You were signed out because this account is disabled or was deleted.';
}

// Path: errors
class Translations$errors$en {
  Translations$errors$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'No connection. Check your network and try again.'
  String get networkUnavailable => 'No connection. Check your network and try again.';

  /// en: 'Too many requests. Please wait a moment and try again.'
  String get rateLimited => 'Too many requests. Please wait a moment and try again.';

  /// en: 'This is taking too long. Please try again.'
  String get timeout => 'This is taking too long. Please try again.';

  /// en: 'Something went wrong on our side. Please try again.'
  String get serverError => 'Something went wrong on our side. Please try again.';

  /// en: 'You do not have enough credits for this request.'
  String get insufficientCredits => 'You do not have enough credits for this request.';

  /// en: 'You reached today's usage limit. It resets soon.'
  String get dailyCapReached => 'You reached today\'s usage limit. It resets soon.';

  /// en: 'A usage limit was reached for now.'
  String get limitExceeded => 'A usage limit was reached for now.';

  /// en: 'This feature is temporarily unavailable.'
  String get featureUnavailable => 'This feature is temporarily unavailable.';

  /// en: 'This file or recording is too large to send.'
  String get payloadTooLarge => 'This file or recording is too large to send.';

  /// en: 'This feature is not supported on your device.'
  String get unsupportedFeature => 'This feature is not supported on your device.';

  /// en: 'The tutor is temporarily unavailable. Other features still work.'
  String get modelUnavailable => 'The tutor is temporarily unavailable. Other features still work.';

  /// en: 'Please update the app to continue.'
  String get updateRequired => 'Please update the app to continue.';

  /// en: 'Some of the information is not valid.'
  String get validation => 'Some of the information is not valid.';

  /// en: 'Something went wrong. Please try again.'
  String get unknown => 'Something went wrong. Please try again.';

  late final Translations$errors$auth$en auth = Translations$errors$auth$en.internal(_root);
}

// Path: core.widgets
class Translations$core$widgets$en {
  Translations$core$widgets$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Loading image…'
  String get networkImageLoading => 'Loading image…';
}

// Path: auth.welcome
class Translations$auth$welcome$en {
  Translations$auth$welcome$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Welcome to Dwino AI'
  String get title => 'Welcome to Dwino AI';

  /// en: 'Your personal STEM tutor'
  String get tagline => 'Your personal STEM tutor';

  /// en: 'Sign in to start learning'
  String get invitation => 'Sign in to start learning';
}

// Path: errors.auth
class Translations$errors$auth$en {
  Translations$errors$auth$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'The email or password is incorrect.'
  String get invalidCredentials => 'The email or password is incorrect.';

  /// en: 'An account already exists with another sign-in method.'
  String get accountExistsWithOtherProvider => 'An account already exists with another sign-in method.';

  /// en: 'Sign-in was cancelled.'
  String get cancelled => 'Sign-in was cancelled.';

  /// en: 'Too many attempts. Please try again later.'
  String get tooManyAttempts => 'Too many attempts. Please try again later.';

  /// en: 'This account has been disabled.'
  String get accountDisabled => 'This account has been disabled.';

  /// en: 'We could not sign you in. Please try again.'
  String get other => 'We could not sign you in. Please try again.';
}

/// The flat map containing all translations for locale <en>.
/// Only for edge cases! For simple maps, use the map function of this library.
///
/// The Dart AOT compiler has issues with very large switch statements,
/// so the map is split into smaller functions (512 entries each).
extension on Translations {
  dynamic _flatMapFunction(String path) {
    return switch (path) {
      'common.appName' => 'Dwino AI',
      'common.and' => 'and',
      'common.or' => 'or',
      'common.retry' => 'Try again',
      'common.cancel' => 'Cancel',
      'common.close' => 'Close',
      'common.dismiss' => 'Dismiss',
      'common.loading' => 'Loading',
      'common.offline' => 'You are offline. Some features are unavailable.',
      'common.errorTitle' => 'Something went wrong',
      'common.personalWorkspace' => 'Personal',
      'common.teacherWorkspace' => 'Teacher',
      'common.workspaceSwitcher' => 'Switch workspace',
      'common.downloadReady' => 'Ready',
      'common.downloadVerifying' => 'Verifying…',
      'common.downloadFailed' => 'Download failed',
      'common.creditsLow' => 'Low balance',
      'common.minutesAgo' => ({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(
        count,
        one: '${count} minute ago',
        other: '${count} minutes ago',
      ),
      'core.widgets.networkImageLoading' => 'Loading image…',
      'auth.disclaimerPrefixPreceding' => 'By signing up, you agree to our',
      'auth.disclaimerPrefixPreceding2' => 'By signing in, you agree to our',
      'auth.termsOfService' => 'Terms of Service',
      'auth.privacyPolicy' => 'Privacy Policy',
      'auth.successBannerConfirming' => 'Your email is verified.',
      'auth.errorBannerDisplayed' => 'Verification was cancelled.',
      'auth.welcome.title' => 'Welcome to Dwino AI',
      'auth.welcome.tagline' => 'Your personal STEM tutor',
      'auth.welcome.invitation' => 'Sign in to start learning',
      'auth.welcomeBack' => ({required Object name}) => 'Welcome back, ${name}',
      'auth.signedOutAccountDisabled' => 'You were signed out because this account is disabled or was deleted.',
      'errors.networkUnavailable' => 'No connection. Check your network and try again.',
      'errors.rateLimited' => 'Too many requests. Please wait a moment and try again.',
      'errors.timeout' => 'This is taking too long. Please try again.',
      'errors.serverError' => 'Something went wrong on our side. Please try again.',
      'errors.insufficientCredits' => 'You do not have enough credits for this request.',
      'errors.dailyCapReached' => 'You reached today\'s usage limit. It resets soon.',
      'errors.limitExceeded' => 'A usage limit was reached for now.',
      'errors.featureUnavailable' => 'This feature is temporarily unavailable.',
      'errors.payloadTooLarge' => 'This file or recording is too large to send.',
      'errors.unsupportedFeature' => 'This feature is not supported on your device.',
      'errors.modelUnavailable' => 'The tutor is temporarily unavailable. Other features still work.',
      'errors.updateRequired' => 'Please update the app to continue.',
      'errors.validation' => 'Some of the information is not valid.',
      'errors.unknown' => 'Something went wrong. Please try again.',
      'errors.auth.invalidCredentials' => 'The email or password is incorrect.',
      'errors.auth.accountExistsWithOtherProvider' => 'An account already exists with another sign-in method.',
      'errors.auth.cancelled' => 'Sign-in was cancelled.',
      'errors.auth.tooManyAttempts' => 'Too many attempts. Please try again later.',
      'errors.auth.accountDisabled' => 'This account has been disabled.',
      'errors.auth.other' => 'We could not sign you in. Please try again.',
      _ => null,
    };
  }
}
