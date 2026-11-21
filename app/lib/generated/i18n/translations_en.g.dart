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
  late final Translations$onboarding$en onboarding = Translations$onboarding$en.internal(_root);
  late final Translations$system$en system = Translations$system$en.internal(_root);
  late final Translations$nav$en nav = Translations$nav$en.internal(_root);
  late final Translations$home$en home = Translations$home$en.internal(_root);
  late final Translations$account$en account = Translations$account$en.internal(_root);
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

  /// en: 'English'
  String get languageName => 'English';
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

// Path: onboarding
class Translations$onboarding$en {
  Translations$onboarding$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Step {current} of {total}'
  String progress({required Object current, required Object total}) => 'Step ${current} of ${total}';

  /// en: 'Continue'
  String get next => 'Continue';

  /// en: 'Back'
  String get back => 'Back';

  /// en: 'Start learning'
  String get finish => 'Start learning';

  /// en: 'Tell us about you'
  String get profileTitle => 'Tell us about you';

  /// en: 'Your name'
  String get displayName => 'Your name';

  /// en: 'Shown to you and, later, to your teachers.'
  String get displayNameHelp => 'Shown to you and, later, to your teachers.';

  /// en: 'Enter a name of 1 to 80 characters.'
  String get displayNameInvalid => 'Enter a name of 1 to 80 characters.';

  /// en: 'Year of birth'
  String get birthYear => 'Year of birth';

  /// en: 'We only ask for the year, to apply the right privacy rules.'
  String get birthYearHelp => 'We only ask for the year, to apply the right privacy rules.';

  /// en: 'You are too young for Dwino AI'
  String get tooYoungTitle => 'You are too young for Dwino AI';

  /// en: 'You must be at least {age} years old to create an account.'
  String tooYoungMessage({required Object age}) => 'You must be at least ${age} years old to create an account.';

  /// en: 'Delete my sign-in and leave'
  String get tooYoungAction => 'Delete my sign-in and leave';

  /// en: 'How should the tutor run?'
  String get preferencesTitle => 'How should the tutor run?';

  /// en: 'Cloud only'
  String get cloudOnlyTitle => 'Cloud only';

  /// en: 'Every request runs on our servers. Works on every device.'
  String get cloudOnlyDescription => 'Every request runs on our servers. Works on every device.';

  /// en: 'On this device first'
  String get onDeviceTitle => 'On this device first';

  /// en: 'Study tools run on your device when it can, and fall back to the cloud.'
  String get onDeviceDescription => 'Study tools run on your device when it can, and fall back to the cloud.';

  /// en: 'Language'
  String get language => 'Language';

  /// en: 'Your privacy'
  String get consentTitle => 'Your privacy';

  /// en: 'I accept the Terms of Service and the Privacy Policy'
  String get acceptLegal => 'I accept the Terms of Service and the Privacy Policy';

  /// en: 'Read the Terms of Service'
  String get readTerms => 'Read the Terms of Service';

  /// en: 'Read the Privacy Policy'
  String get readPrivacy => 'Read the Privacy Policy';

  /// en: 'Help us improve Dwino AI'
  String get analyticsTitle => 'Help us improve Dwino AI';

  /// en: 'Share anonymous usage and crash data. It never contains your work, voice or name.'
  String get analyticsDescription =>
      'Share anonymous usage and crash data. It never contains your work, voice or name.';

  /// en: 'Share'
  String get analyticsYes => 'Share';

  /// en: 'Don't share'
  String get analyticsNo => 'Don\'t share';

  /// en: 'A parent or guardian must agree'
  String get parentalTitle => 'A parent or guardian must agree';

  /// en: 'You are under {age}. Until a parent or guardian agrees, the tutor, study tools and credit requests stay locked.'
  String parentalDescription({required Object age}) =>
      'You are under ${age}. Until a parent or guardian agrees, the tutor, study tools and credit requests stay locked.';

  /// en: 'Parent or guardian name'
  String get guardianName => 'Parent or guardian name';

  /// en: 'Parent or guardian email'
  String get guardianEmail => 'Parent or guardian email';

  /// en: 'Enter a valid email address.'
  String get guardianEmailInvalid => 'Enter a valid email address.';

  /// en: 'I am the parent or guardian and I agree to the Terms of Service and Privacy Policy for this child'
  String get guardianConfirm =>
      'I am the parent or guardian and I agree to the Terms of Service and Privacy Policy for this child';

  /// en: 'Leave this for later'
  String get parentalLater => 'Leave this for later';

  /// en: 'We updated our terms'
  String get newVersionTitle => 'We updated our terms';

  /// en: 'Please review and accept the updated Terms of Service and Privacy Policy to continue.'
  String get newVersionMessage =>
      'Please review and accept the updated Terms of Service and Privacy Policy to continue.';

  /// en: 'We could not save your answers. Check your connection and try again.'
  String get saveFailed => 'We could not save your answers. Check your connection and try again.';
}

// Path: system
class Translations$system$en {
  Translations$system$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Update required'
  String get updateRequiredTitle => 'Update required';

  /// en: 'This version of Dwino AI is no longer supported. Please update the app to continue.'
  String get updateRequiredMessage =>
      'This version of Dwino AI is no longer supported. Please update the app to continue.';

  /// en: 'Down for maintenance'
  String get maintenanceTitle => 'Down for maintenance';

  /// en: 'Dwino AI is being updated. Please try again in a little while.'
  String get maintenanceMessage => 'Dwino AI is being updated. Please try again in a little while.';

  /// en: 'Browser not supported'
  String get unsupportedBrowserTitle => 'Browser not supported';

  /// en: 'Please open Dwino AI in a recent version of Chrome, Edge, Firefox or Safari.'
  String get unsupportedBrowserMessage =>
      'Please open Dwino AI in a recent version of Chrome, Edge, Firefox or Safari.';

  /// en: 'You don't have access to this page.'
  String get noAccessMessage => 'You don\'t have access to this page.';

  /// en: 'This page does not exist.'
  String get notFoundMessage => 'This page does not exist.';

  /// en: 'Go to home'
  String get goHome => 'Go to home';

  /// en: 'Reload'
  String get reload => 'Reload';

  /// en: 'This part of Dwino AI is not available yet.'
  String get notAvailableYet => 'This part of Dwino AI is not available yet.';

  /// en: 'Your last workspace is no longer available, so we opened your personal workspace.'
  String get workspaceFallbackNotice =>
      'Your last workspace is no longer available, so we opened your personal workspace.';
}

// Path: nav
class Translations$nav$en {
  Translations$nav$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Home'
  String get home => 'Home';

  /// en: 'Search'
  String get search => 'Search';

  /// en: 'Credits'
  String get credits => 'Credits';

  /// en: 'Settings'
  String get settings => 'Settings';

  /// en: 'Sign out'
  String get signOut => 'Sign out';

  /// en: 'Account'
  String get account => 'Account';

  /// en: 'Sign-in methods, email, your data and deleting your account'
  String get accountDescription => 'Sign-in methods, email, your data and deleting your account';
}

// Path: home
class Translations$home$en {
  Translations$home$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Your tutor sessions will appear here.'
  String get emptyMessage => 'Your tutor sessions will appear here.';

  /// en: 'Paid by {name}'
  String payingWorkspace({required Object name}) => 'Paid by ${name}';
}

// Path: account
class Translations$account$en {
  Translations$account$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Account'
  String get title => 'Account';

  /// en: 'Sign-in methods'
  String get signInMethods => 'Sign-in methods';

  /// en: 'Email and password'
  String get methodPassword => 'Email and password';

  /// en: 'Google'
  String get methodGoogle => 'Google';

  /// en: 'Apple'
  String get methodApple => 'Apple';

  /// en: 'Link'
  String get link => 'Link';

  /// en: 'Unlink'
  String get unlink => 'Unlink';

  /// en: 'Linked'
  String get linked => 'Linked';

  /// en: 'Sign-in method linked.'
  String get linkedSuccess => 'Sign-in method linked.';

  /// en: 'Sign-in method removed.'
  String get unlinkedSuccess => 'Sign-in method removed.';

  /// en: 'This is your only sign-in method. Link another one before you remove it, or you could not sign in again.'
  String get lastMethod =>
      'This is your only sign-in method. Link another one before you remove it, or you could not sign in again.';

  /// en: 'Remove this sign-in method?'
  String get unlinkTitle => 'Remove this sign-in method?';

  /// en: 'You will no longer be able to sign in with it.'
  String get unlinkMessage => 'You will no longer be able to sign in with it.';

  /// en: 'Sign in with email and password'
  String get setPasswordTitle => 'Sign in with email and password';

  /// en: 'Password'
  String get newPassword => 'Password';

  /// en: 'Repeat the password'
  String get confirmPassword => 'Repeat the password';

  /// en: 'Use at least {count} characters.'
  String passwordTooShort({required Object count}) => 'Use at least ${count} characters.';

  /// en: 'The passwords do not match.'
  String get passwordsDiffer => 'The passwords do not match.';

  /// en: 'Email'
  String get email => 'Email';

  /// en: 'Change email'
  String get changeEmail => 'Change email';

  /// en: 'New email address'
  String get newEmail => 'New email address';

  /// en: 'Enter a valid email address.'
  String get emailInvalid => 'Enter a valid email address.';

  /// en: 'We send a link to the new address. Your current address keeps working until you open it.'
  String get changeEmailHelp =>
      'We send a link to the new address. Your current address keeps working until you open it.';

  /// en: 'Check your new inbox and open the link to finish the change.'
  String get changeEmailSent => 'Check your new inbox and open the link to finish the change.';

  /// en: 'Your email comes from your Google or Apple account. Link email and password to change it here.'
  String get changeEmailProviderOnly =>
      'Your email comes from your Google or Apple account. Link email and password to change it here.';

  /// en: 'Send link'
  String get send => 'Send link';

  /// en: 'Save'
  String get save => 'Save';

  /// en: 'Confirm it is you'
  String get reauthTitle => 'Confirm it is you';

  /// en: 'For your security, sign in again to continue. What you entered is kept.'
  String get reauthMessage => 'For your security, sign in again to continue. What you entered is kept.';

  /// en: 'Your password'
  String get reauthPassword => 'Your password';

  /// en: 'Continue with password'
  String get reauthWithPassword => 'Continue with password';

  /// en: 'Continue with Google'
  String get reauthWithGoogle => 'Continue with Google';

  /// en: 'Continue with Apple'
  String get reauthWithApple => 'Continue with Apple';

  /// en: 'Your data'
  String get dataSection => 'Your data';

  /// en: 'Export my data'
  String get exportData => 'Export my data';

  /// en: 'Download a machine-readable archive of your profile, sessions, memory, study results and credit history.'
  String get exportDescription =>
      'Download a machine-readable archive of your profile, sessions, memory, study results and credit history.';

  /// en: 'Include recordings'
  String get includeRecordings => 'Include recordings';

  /// en: 'Preparing your archive…'
  String get exportPreparing => 'Preparing your archive…';

  /// en: 'Your archive is ready.'
  String get exportReady => 'Your archive is ready.';

  /// en: 'We could not build the archive. Try again.'
  String get exportFailed => 'We could not build the archive. Try again.';

  /// en: 'Clear tutor memory'
  String get clearMemory => 'Clear tutor memory';

  /// en: 'The tutor forgets what it noted about you across sessions.'
  String get clearMemoryDescription => 'The tutor forgets what it noted about you across sessions.';

  /// en: 'Clear the tutor memory?'
  String get clearMemoryTitle => 'Clear the tutor memory?';

  /// en: 'This cannot be undone. Your sessions are not affected.'
  String get clearMemoryMessage => 'This cannot be undone. Your sessions are not affected.';

  /// en: 'Tutor memory cleared.'
  String get memoryCleared => 'Tutor memory cleared.';

  /// en: 'Clear'
  String get clear => 'Clear';

  /// en: 'Delete account'
  String get dangerSection => 'Delete account';

  /// en: 'Delete my account'
  String get deleteAccount => 'Delete my account';

  /// en: 'Permanently deletes your profile, sessions, memory, study results, workspace and credits.'
  String get deleteDescription =>
      'Permanently deletes your profile, sessions, memory, study results, workspace and credits.';

  /// en: 'Delete your account?'
  String get deleteTitle => 'Delete your account?';

  /// en: 'This cannot be undone. All your data and remaining credits are deleted and you are signed out everywhere.'
  String get deleteMessage =>
      'This cannot be undone. All your data and remaining credits are deleted and you are signed out everywhere.';

  /// en: 'Delete everything'
  String get deleteConfirm => 'Delete everything';

  /// en: 'Deleting your account'
  String get deletingTitle => 'Deleting your account';

  /// en: 'Keep the app open. If it stops, deletion continues the next time you open it.'
  String get deletingMessage => 'Keep the app open. If it stops, deletion continues the next time you open it.';

  /// en: 'Deletion did not finish. It will continue when you open the app again.'
  String get deleteFailed => 'Deletion did not finish. It will continue when you open the app again.';

  /// en: 'That did not work. Try again.'
  String get operationFailed => 'That did not work. Try again.';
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
      'common.languageName' => 'English',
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
      'onboarding.progress' => ({required Object current, required Object total}) => 'Step ${current} of ${total}',
      'onboarding.next' => 'Continue',
      'onboarding.back' => 'Back',
      'onboarding.finish' => 'Start learning',
      'onboarding.profileTitle' => 'Tell us about you',
      'onboarding.displayName' => 'Your name',
      'onboarding.displayNameHelp' => 'Shown to you and, later, to your teachers.',
      'onboarding.displayNameInvalid' => 'Enter a name of 1 to 80 characters.',
      'onboarding.birthYear' => 'Year of birth',
      'onboarding.birthYearHelp' => 'We only ask for the year, to apply the right privacy rules.',
      'onboarding.tooYoungTitle' => 'You are too young for Dwino AI',
      'onboarding.tooYoungMessage' => ({
        required Object age,
      }) => 'You must be at least ${age} years old to create an account.',
      'onboarding.tooYoungAction' => 'Delete my sign-in and leave',
      'onboarding.preferencesTitle' => 'How should the tutor run?',
      'onboarding.cloudOnlyTitle' => 'Cloud only',
      'onboarding.cloudOnlyDescription' => 'Every request runs on our servers. Works on every device.',
      'onboarding.onDeviceTitle' => 'On this device first',
      'onboarding.onDeviceDescription' => 'Study tools run on your device when it can, and fall back to the cloud.',
      'onboarding.language' => 'Language',
      'onboarding.consentTitle' => 'Your privacy',
      'onboarding.acceptLegal' => 'I accept the Terms of Service and the Privacy Policy',
      'onboarding.readTerms' => 'Read the Terms of Service',
      'onboarding.readPrivacy' => 'Read the Privacy Policy',
      'onboarding.analyticsTitle' => 'Help us improve Dwino AI',
      'onboarding.analyticsDescription' =>
        'Share anonymous usage and crash data. It never contains your work, voice or name.',
      'onboarding.analyticsYes' => 'Share',
      'onboarding.analyticsNo' => 'Don\'t share',
      'onboarding.parentalTitle' => 'A parent or guardian must agree',
      'onboarding.parentalDescription' => ({
        required Object age,
      }) => 'You are under ${age}. Until a parent or guardian agrees, the tutor, study tools and credit requests stay locked.',
      'onboarding.guardianName' => 'Parent or guardian name',
      'onboarding.guardianEmail' => 'Parent or guardian email',
      'onboarding.guardianEmailInvalid' => 'Enter a valid email address.',
      'onboarding.guardianConfirm' =>
        'I am the parent or guardian and I agree to the Terms of Service and Privacy Policy for this child',
      'onboarding.parentalLater' => 'Leave this for later',
      'onboarding.newVersionTitle' => 'We updated our terms',
      'onboarding.newVersionMessage' =>
        'Please review and accept the updated Terms of Service and Privacy Policy to continue.',
      'onboarding.saveFailed' => 'We could not save your answers. Check your connection and try again.',
      'system.updateRequiredTitle' => 'Update required',
      'system.updateRequiredMessage' =>
        'This version of Dwino AI is no longer supported. Please update the app to continue.',
      'system.maintenanceTitle' => 'Down for maintenance',
      'system.maintenanceMessage' => 'Dwino AI is being updated. Please try again in a little while.',
      'system.unsupportedBrowserTitle' => 'Browser not supported',
      'system.unsupportedBrowserMessage' =>
        'Please open Dwino AI in a recent version of Chrome, Edge, Firefox or Safari.',
      'system.noAccessMessage' => 'You don\'t have access to this page.',
      'system.notFoundMessage' => 'This page does not exist.',
      'system.goHome' => 'Go to home',
      'system.reload' => 'Reload',
      'system.notAvailableYet' => 'This part of Dwino AI is not available yet.',
      'system.workspaceFallbackNotice' =>
        'Your last workspace is no longer available, so we opened your personal workspace.',
      'nav.home' => 'Home',
      'nav.search' => 'Search',
      'nav.credits' => 'Credits',
      'nav.settings' => 'Settings',
      'nav.signOut' => 'Sign out',
      'nav.account' => 'Account',
      'nav.accountDescription' => 'Sign-in methods, email, your data and deleting your account',
      'home.emptyMessage' => 'Your tutor sessions will appear here.',
      'home.payingWorkspace' => ({required Object name}) => 'Paid by ${name}',
      'account.title' => 'Account',
      'account.signInMethods' => 'Sign-in methods',
      'account.methodPassword' => 'Email and password',
      'account.methodGoogle' => 'Google',
      'account.methodApple' => 'Apple',
      'account.link' => 'Link',
      'account.unlink' => 'Unlink',
      'account.linked' => 'Linked',
      'account.linkedSuccess' => 'Sign-in method linked.',
      'account.unlinkedSuccess' => 'Sign-in method removed.',
      'account.lastMethod' =>
        'This is your only sign-in method. Link another one before you remove it, or you could not sign in again.',
      'account.unlinkTitle' => 'Remove this sign-in method?',
      'account.unlinkMessage' => 'You will no longer be able to sign in with it.',
      'account.setPasswordTitle' => 'Sign in with email and password',
      'account.newPassword' => 'Password',
      'account.confirmPassword' => 'Repeat the password',
      'account.passwordTooShort' => ({required Object count}) => 'Use at least ${count} characters.',
      'account.passwordsDiffer' => 'The passwords do not match.',
      'account.email' => 'Email',
      'account.changeEmail' => 'Change email',
      'account.newEmail' => 'New email address',
      'account.emailInvalid' => 'Enter a valid email address.',
      'account.changeEmailHelp' =>
        'We send a link to the new address. Your current address keeps working until you open it.',
      'account.changeEmailSent' => 'Check your new inbox and open the link to finish the change.',
      'account.changeEmailProviderOnly' =>
        'Your email comes from your Google or Apple account. Link email and password to change it here.',
      'account.send' => 'Send link',
      'account.save' => 'Save',
      'account.reauthTitle' => 'Confirm it is you',
      'account.reauthMessage' => 'For your security, sign in again to continue. What you entered is kept.',
      'account.reauthPassword' => 'Your password',
      'account.reauthWithPassword' => 'Continue with password',
      'account.reauthWithGoogle' => 'Continue with Google',
      'account.reauthWithApple' => 'Continue with Apple',
      'account.dataSection' => 'Your data',
      'account.exportData' => 'Export my data',
      'account.exportDescription' =>
        'Download a machine-readable archive of your profile, sessions, memory, study results and credit history.',
      'account.includeRecordings' => 'Include recordings',
      'account.exportPreparing' => 'Preparing your archive…',
      'account.exportReady' => 'Your archive is ready.',
      'account.exportFailed' => 'We could not build the archive. Try again.',
      'account.clearMemory' => 'Clear tutor memory',
      'account.clearMemoryDescription' => 'The tutor forgets what it noted about you across sessions.',
      'account.clearMemoryTitle' => 'Clear the tutor memory?',
      'account.clearMemoryMessage' => 'This cannot be undone. Your sessions are not affected.',
      'account.memoryCleared' => 'Tutor memory cleared.',
      'account.clear' => 'Clear',
      'account.dangerSection' => 'Delete account',
      'account.deleteAccount' => 'Delete my account',
      'account.deleteDescription' =>
        'Permanently deletes your profile, sessions, memory, study results, workspace and credits.',
      'account.deleteTitle' => 'Delete your account?',
      'account.deleteMessage' =>
        'This cannot be undone. All your data and remaining credits are deleted and you are signed out everywhere.',
      'account.deleteConfirm' => 'Delete everything',
      'account.deletingTitle' => 'Deleting your account',
      'account.deletingMessage' => 'Keep the app open. If it stops, deletion continues the next time you open it.',
      'account.deleteFailed' => 'Deletion did not finish. It will continue when you open the app again.',
      'account.operationFailed' => 'That did not work. Try again.',
      _ => null,
    };
  }
}
