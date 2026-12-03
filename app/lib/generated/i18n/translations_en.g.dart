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
  late final Translations$modelVariant$en modelVariant = Translations$modelVariant$en.internal(_root);
  late final Translations$home$en home = Translations$home$en.internal(_root);
  late final Translations$account$en account = Translations$account$en.internal(_root);
  late final Translations$credits$en credits = Translations$credits$en.internal(_root);
  late final Translations$capability$en capability = Translations$capability$en.internal(_root);
  late final Translations$localVoicePrompt$en localVoicePrompt = Translations$localVoicePrompt$en.internal(_root);
  late final Translations$models$en models = Translations$models$en.internal(_root);
  late final Translations$turn$en turn = Translations$turn$en.internal(_root);
  late final Translations$session$en session = Translations$session$en.internal(_root);
  late final Translations$theme$en theme = Translations$theme$en.internal(_root);
  late final Translations$uiStyle$en uiStyle = Translations$uiStyle$en.internal(_root);
  late final Translations$history$en history = Translations$history$en.internal(_root);
  late final Translations$board$en board = Translations$board$en.internal(_root);
  late final Translations$memory$en memory = Translations$memory$en.internal(_root);
  late final Translations$settings$en settings = Translations$settings$en.internal(_root);
  late final Translations$processingIntro$en processingIntro = Translations$processingIntro$en.internal(_root);
  late final Translations$processingGuard$en processingGuard = Translations$processingGuard$en.internal(_root);
  late final Translations$processingBar$en processingBar = Translations$processingBar$en.internal(_root);
  late final Translations$search$en search = Translations$search$en.internal(_root);
  late final Translations$companion$en companion = Translations$companion$en.internal(_root);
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

  /// en: 'Switch workspace (Coming soon with Teacher features)'
  String get workspaceSwitcher => 'Switch workspace (Coming soon with Teacher features)';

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

  /// en: 'Stopped.'
  String get cancelled => 'Stopped.';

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

  /// en: 'Month of birth'
  String get birthMonth => 'Month of birth';

  /// en: 'We only ask for the month and year, to apply the right privacy rules.'
  String get birthDateHelp => 'We only ask for the month and year, to apply the right privacy rules.';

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

  /// en: 'Companion tools run on your device when possible, and use the cloud otherwise. On-device AI models are completely free but less powerful than cloud models.'
  String get onDeviceDescription =>
      'Companion tools run on your device when possible, and use the cloud otherwise. On-device AI models are completely free but less powerful than cloud models.';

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

  /// en: 'Choose what you share. Neither ever contains your work, voice or name, and you can change your mind in settings.'
  String get analyticsDescription =>
      'Choose what you share. Neither ever contains your work, voice or name, and you can change your mind in settings.';

  /// en: 'Usage statistics'
  String get usageDataTitle => 'Usage statistics';

  /// en: 'Which screens and features are used, so we know what to improve.'
  String get usageDataDescription => 'Which screens and features are used, so we know what to improve.';

  /// en: 'Crash reports'
  String get crashReportsTitle => 'Crash reports';

  /// en: 'Technical details when the app crashes or fails, so we can fix it.'
  String get crashReportsDescription => 'Technical details when the app crashes or fails, so we can fix it.';

  /// en: 'Share'
  String get analyticsYes => 'Share';

  /// en: 'Don't share'
  String get analyticsNo => 'Don\'t share';

  /// en: 'A parent or guardian must agree'
  String get parentalTitle => 'A parent or guardian must agree';

  /// en: 'You are under {age}. Until a parent or guardian agrees, the tutor, companion tools and credit requests stay locked.'
  String parentalDescription({required Object age}) =>
      'You are under ${age}. Until a parent or guardian agrees, the tutor, companion tools and credit requests stay locked.';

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

  /// en: 'Your browser: {browser} {version}'
  String detectedBrowser({required Object browser, required Object version}) => 'Your browser: ${browser} ${version}';

  /// en: 'Supported browsers'
  String get minimumVersionsTitle => 'Supported browsers';

  /// en: '{browser} {version} or newer'
  String minimumVersion({required Object browser, required Object version}) => '${browser} ${version} or newer';

  /// en: 'Dwino AI does not recognize this browser and may not work properly. For the best experience use {browsers}, or the Dwino AI app for Android, iOS or macOS.'
  String unknownBrowserWarning({required Object browsers}) =>
      'Dwino AI does not recognize this browser and may not work properly. For the best experience use ${browsers}, or the Dwino AI app for Android, iOS or macOS.';

  /// en: 'A newer version of Dwino AI is available. Update when you can.'
  String get updateRecommended => 'A newer version of Dwino AI is available. Update when you can.';

  /// en: 'A new version of Dwino AI is ready. Reload to use it.'
  String get newBuildAvailable => 'A new version of Dwino AI is ready. Reload to use it.';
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

  /// en: 'Fold the menu'
  String get collapse => 'Fold the menu';

  /// en: 'Unfold the menu'
  String get expand => 'Unfold the menu';

  /// en: 'Sign out'
  String get signOut => 'Sign out';

  /// en: 'Account'
  String get account => 'Account';

  /// en: 'Sign-in methods, email, your data and deleting your account'
  String get accountDescription => 'Sign-in methods, email, your data and deleting your account';

  /// en: 'Where AI runs'
  String get inference => 'Where AI runs';

  /// en: 'Cloud only, or on this device first'
  String get inferenceDescription => 'Cloud only, or on this device first';

  /// en: 'Voice and downloads'
  String get models => 'Voice and downloads';

  /// en: 'Voice files, on-device voice and search'
  String get modelsDescription => 'Voice files, on-device voice and search';

  /// en: 'Tutor memory'
  String get memory => 'Tutor memory';

  /// en: 'What the tutor remembers about you, which you can change or clear'
  String get memoryDescription => 'What the tutor remembers about you, which you can change or clear';

  /// en: 'Back to settings'
  String get back => 'Back to settings';
}

// Path: modelVariant
class Translations$modelVariant$en {
  Translations$modelVariant$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Cloud'
  String get cloud => 'Cloud';

  /// en: 'On device'
  String get onDevice => 'On device';

  /// en: 'Tutor model'
  String get tutor => 'Tutor model';

  /// en: 'Voice'
  String get voice => 'Voice';

  /// en: 'Model'
  String get model => 'Model';

  /// en: 'Expected model'
  String get expected => 'Expected model';

  /// en: '{subject}: {variant}'
  String label({required Object subject, required Object variant}) => '${subject}: ${variant}';
}

// Path: home
class Translations$home$en {
  Translations$home$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Your tutor sessions will appear here.'
  String get emptyMessage => 'Your tutor sessions will appear here.';

  /// en: 'You have no credits yet. Ask for credits to start learning with the tutor.'
  String get noCredits => 'You have no credits yet. Ask for credits to start learning with the tutor.';

  /// en: 'New session'
  String get newSession => 'New session';

  /// en: 'New session'
  String get newSessionTitle => 'New session';

  /// en: 'Today {time}'
  String today({required Object time}) => 'Today ${time}';

  /// en: 'Yesterday {time}'
  String yesterday({required Object time}) => 'Yesterday ${time}';

  /// en: 'Untitled session'
  String get untitled => 'Untitled session';

  /// en: 'Sessions'
  String get sessionsLabel => 'Sessions';

  /// en: 'Rename'
  String get rename => 'Rename';

  /// en: 'Rename session'
  String get renameTitle => 'Rename session';

  /// en: 'Session name'
  String get renameLabel => 'Session name';

  /// en: 'Use 1 to 120 characters.'
  String get renameInvalid => 'Use 1 to 120 characters.';

  /// en: 'The name couldn't be saved. Try again.'
  String get renameFailed => 'The name couldn\'t be saved. Try again.';

  /// en: 'Delete'
  String get delete => 'Delete';

  /// en: 'Delete this session?'
  String get deleteTitle => 'Delete this session?';

  /// en: 'The session and everything in it will be deleted. This can't be undone.'
  String get deleteMessage => 'The session and everything in it will be deleted. This can\'t be undone.';

  /// en: 'Deleting… {count} items removed'
  String deleting({required Object count}) => 'Deleting… ${count} items removed';

  /// en: 'The session couldn't be deleted completely. Deletion continues the next time you open Dwino AI.'
  String get deleteFailed =>
      'The session couldn\'t be deleted completely. Deletion continues the next time you open Dwino AI.';

  /// en: 'Your sessions couldn't be loaded.'
  String get loadFailed => 'Your sessions couldn\'t be loaded.';

  /// en: 'Show more'
  String get loadMore => 'Show more';

  /// en: 'The session couldn't be started. Try again.'
  String get createFailed => 'The session couldn\'t be started. Try again.';

  /// en: 'Made with a newer version. Update the app to open it.'
  String get needsUpdate => 'Made with a newer version. Update the app to open it.';

  /// en: 'Session actions'
  String get sessionActions => 'Session actions';

  /// en: 'Process'
  String get process => 'Process';

  /// en: 'Processing'
  String get stateProcessing => 'Processing';

  /// en: 'Processed'
  String get stateProcessed => 'Processed';

  /// en: 'Not processed'
  String get stateUnprocessed => 'Not processed';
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

  /// en: 'Usage and crash reports'
  String get privacyTitle => 'Usage and crash reports';

  /// en: 'Choose what you share to help us improve Dwino AI.'
  String get privacyDescription => 'Choose what you share to help us improve Dwino AI.';

  /// en: 'A parent or guardian must agree before anything is shared. Until then nothing is collected.'
  String get privacyMinor =>
      'A parent or guardian must agree before anything is shared. Until then nothing is collected.';

  /// en: 'Your choice applies on this device. We will save it to your account when you are back online.'
  String get privacySaveFailed =>
      'Your choice applies on this device. We will save it to your account when you are back online.';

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

// Path: credits
class Translations$credits$en {
  Translations$credits$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Credits'
  String get title => 'Credits';

  /// en: 'Available balance'
  String get available => 'Available balance';

  /// en: '{amount} credits'
  String creditsAmount({required Object amount}) => '${amount} credits';

  /// en: 'Your balance is low: {amount} credits left. Ask for more before it runs out.'
  String low({required Object amount}) =>
      'Your balance is low: ${amount} credits left. Ask for more before it runs out.';

  /// en: 'You have no credits left. The tutor stops answering until credits arrive. Drawing, your sessions and settings keep working.'
  String get exhausted =>
      'You have no credits left. The tutor stops answering until credits arrive. Drawing, your sessions and settings keep working.';

  /// en: 'Buy credits'
  String get topUpTitle => 'Buy credits';

  /// en: 'Buying credits is not available yet. Send a credit request instead.'
  String get topUpUnavailable => 'Buying credits is not available yet. Send a credit request instead.';

  /// en: 'Your spending'
  String get spendingTitle => 'Your spending';

  /// en: 'Today'
  String get today => 'Today';

  /// en: 'This week'
  String get thisWeek => 'This week';

  /// en: 'This month'
  String get thisMonth => 'This month';

  /// en: 'By activity'
  String get byReason => 'By activity';

  /// en: 'By session'
  String get bySession => 'By session';

  /// en: 'Outside sessions'
  String get outsideSessions => 'Outside sessions';

  /// en: 'Session {id}'
  String sessionLabel({required Object id}) => 'Session ${id}';

  /// en: 'Nothing spent yet.'
  String get noSpending => 'Nothing spent yet.';

  /// en: 'History'
  String get historyTitle => 'History';

  /// en: 'No credit activity yet.'
  String get historyEmpty => 'No credit activity yet.';

  /// en: 'Load more'
  String get loadMore => 'Load more';

  /// en: 'We could not load your credit history.'
  String get loadFailed => 'We could not load your credit history.';

  late final Translations$credits$reasons$en reasons = Translations$credits$reasons$en.internal(_root);

  /// en: 'Use credits?'
  String get confirmTitle => 'Use credits?';

  /// en: 'This request can cost up to {amount} credits. You pay only for what it actually uses.'
  String confirmMessage({required Object amount}) =>
      'This request can cost up to ${amount} credits. You pay only for what it actually uses.';

  /// en: 'Continue'
  String get confirmAction => 'Continue';

  /// en: '{name} does not have enough credits for this request. It needs up to {required} credits and {available} are left.'
  String insufficient({required Object name, required Object required, required Object available}) =>
      '${name} does not have enough credits for this request. It needs up to ${required} credits and ${available} are left.';

  /// en: 'Your turn is kept. Send it when credits are available.'
  String get insufficientKept => 'Your turn is kept. Send it when credits are available.';

  /// en: 'Send'
  String get send => 'Send';

  /// en: 'You reached today’s usage limit. It resets at {time}.'
  String dailyCap({required Object time}) => 'You reached today’s usage limit. It resets at ${time}.';

  late final Translations$credits$request$en request = Translations$credits$request$en.internal(_root);
}

// Path: capability
class Translations$capability$en {
  Translations$capability$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Voice isn't available on this device, so you can draw on the board but the tutor can't hear you.'
  String get fallbackVad =>
      'Voice isn\'t available on this device, so you can draw on the board but the tutor can\'t hear you.';

  /// en: 'We couldn't check whether voice works here. Try again; you can keep drawing meanwhile.'
  String get vadInconclusive =>
      'We couldn\'t check whether voice works here. Try again; you can keep drawing meanwhile.';

  /// en: 'Checking that voice works on this device…'
  String get vadChecking => 'Checking that voice works on this device…';

  /// en: 'Smart turn detection isn't available here, so the tutor waits for a short pause before it answers.'
  String get fallbackTurnDetector =>
      'Smart turn detection isn\'t available here, so the tutor waits for a short pause before it answers.';

  /// en: 'On-device voice isn't available here, so the tutor uses cloud voice, which costs credits.'
  String get fallbackLocalTts =>
      'On-device voice isn\'t available here, so the tutor uses cloud voice, which costs credits.';

  /// en: 'The tutor's voice isn't available right now, so replies show as captions only.'
  String get speechUnavailable => 'The tutor\'s voice isn\'t available right now, so replies show as captions only.';

  /// en: 'Tutor sessions record your voice and board as video, which this browser or device can't do. You can still draw on the board.'
  String get fallbackVideoEncoder =>
      'Tutor sessions record your voice and board as video, which this browser or device can\'t do. You can still draw on the board.';

  /// en: 'On-device AI isn't available here, so Dwino uses the cloud instead.'
  String get fallbackHybrid => 'On-device AI isn\'t available here, so Dwino uses the cloud instead.';

  /// en: 'We couldn't check whether this browser can record tutor sessions. Try again, or go on and we'll see if it works.'
  String get videoEncoderInconclusive =>
      'We couldn\'t check whether this browser can record tutor sessions. Try again, or go on and we\'ll see if it works.';

  /// en: 'We couldn't check whether on-device AI works here. Try again, or go on and we'll see if it works.'
  String get hybridInconclusive =>
      'We couldn\'t check whether on-device AI works here. Try again, or go on and we\'ll see if it works.';

  /// en: 'Try again'
  String get retry => 'Try again';

  /// en: 'We couldn't check whether on-device voice works here. Try again, or go on and the tutor uses cloud voice if it doesn't.'
  String get localTtsCouldNotVerify =>
      'We couldn\'t check whether on-device voice works here. Try again, or go on and the tutor uses cloud voice if it doesn\'t.';

  /// en: 'Checking that on-device voice works on this device…'
  String get localTtsChecking => 'Checking that on-device voice works on this device…';

  /// en: 'We couldn't finish the check. Try again.'
  String get couldNotVerify => 'We couldn\'t finish the check. Try again.';

  /// en: 'Check finished: {reason}'
  String retryResult({required Object reason}) => 'Check finished: ${reason}';

  /// en: 'Check finished. This now works.'
  String get retryNowReady => 'Check finished. This now works.';

  late final Translations$capability$reason$en reason = Translations$capability$reason$en.internal(_root);

  /// en: 'Tutor sessions aren't available in this browser on iPhone and iPad yet. Download the Dwino AI app for iOS to start a session. Everything else works here.'
  String get tutorUnavailableIos =>
      'Tutor sessions aren\'t available in this browser on iPhone and iPad yet. Download the Dwino AI app for iOS to start a session. Everything else works here.';

  /// en: 'Tutor sessions aren't available in this version of Safari yet. Download the Dwino AI app for macOS, or update Safari, to start a session. Everything else works here.'
  String get tutorUnavailableMacos =>
      'Tutor sessions aren\'t available in this version of Safari yet. Download the Dwino AI app for macOS, or update Safari, to start a session. Everything else works here.';
}

// Path: localVoicePrompt
class Translations$localVoicePrompt$en {
  Translations$localVoicePrompt$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Smoother sessions during the beta'
  String get title => 'Smoother sessions during the beta';

  /// en: 'Find a quiet spot'
  String get tipTitle => 'Find a quiet spot';

  /// en: 'Sit somewhere quiet and don't talk to other people while your microphone is on. The tutor can tell when you are not talking to it, but every voice it hears is another request, and that can reach the beta's rate limit quickly.'
  String get tipBody =>
      'Sit somewhere quiet and don\'t talk to other people while your microphone is on. The tutor can tell when you are not talking to it, but every voice it hears is another request, and that can reach the beta\'s rate limit quickly.';

  /// en: 'Use the on-device voice'
  String get voiceTitle => 'Use the on-device voice';

  /// en: 'The tutor's thinking and voice use the same online service, which limits how many requests it accepts. The on-device voice speaks without that service, so your session is less likely to hit the limit, and it uses no credits.'
  String get voiceBody =>
      'The tutor\'s thinking and voice use the same online service, which limits how many requests it accepts. The on-device voice speaks without that service, so your session is less likely to hit the limit, and it uses no credits.';

  /// en: 'Download and use'
  String get downloadAndUse => 'Download and use';

  /// en: 'The download goes on if you close this.'
  String get closeWhileDownloading => 'The download goes on if you close this.';

  /// en: 'Not now'
  String get notNow => 'Not now';

  /// en: 'Done'
  String get done => 'Done';

  /// en: 'Don't show this again'
  String get dontShowAgain => 'Don\'t show this again';

  /// en: 'The on-device voice is ready. The tutor uses it now.'
  String get ready => 'The on-device voice is ready. The tutor uses it now.';
}

// Path: models
class Translations$models$en {
  Translations$models$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Set up voice'
  String get setupTitle => 'Set up voice';

  /// en: 'Voice needs two small files that are stored on your device. Drawing on the board works without them.'
  String get setupMessage =>
      'Voice needs two small files that are stored on your device. Drawing on the board works without them.';

  /// en: 'Voice isn't set up yet.'
  String get setupPrompt => 'Voice isn\'t set up yet.';

  /// en: 'Set up'
  String get setupAction => 'Set up';

  /// en: 'Download'
  String get download => 'Download';

  /// en: '{size} to download'
  String downloadTotal({required Object size}) => '${size} to download';

  /// en: 'Voice is ready.'
  String get allReady => 'Voice is ready.';

  /// en: 'Your browser can't keep these files, so they download again next time you open Dwino AI.'
  String get notPersistent =>
      'Your browser can\'t keep these files, so they download again next time you open Dwino AI.';

  /// en: 'Not enough free storage. You need {size} free.'
  String insufficientSpace({required Object size}) => 'Not enough free storage. You need ${size} free.';

  /// en: 'Use mobile data?'
  String get meteredTitle => 'Use mobile data?';

  /// en: 'This download is {size} and you are on mobile data.'
  String meteredMessage({required Object size}) => 'This download is ${size} and you are on mobile data.';

  /// en: 'Download anyway'
  String get meteredConfirm => 'Download anyway';

  /// en: '{received} of {total}'
  String sizeOfTotal({required Object received, required Object total}) => '${received} of ${total}';

  /// en: '{speed}/s'
  String speed({required Object speed}) => '${speed}/s';

  /// en: '{time} left'
  String remaining({required Object time}) => '${time} left';

  /// en: 'Optional downloads'
  String get optionalTitle => 'Optional downloads';

  /// en: 'On-device voice'
  String get localVoiceName => 'On-device voice';

  /// en: 'The tutor speaks without using credits (English). {size}'
  String localVoiceOption({required Object size}) => 'The tutor speaks without using credits (English). ${size}';

  /// en: 'Search by meaning'
  String get embeddingName => 'Search by meaning';

  /// en: 'Find past sessions by what they mean. {size}'
  String embeddingOption({required Object size}) => 'Find past sessions by what they mean. ${size}';

  /// en: 'Checking compatibility…'
  String get checkingTitle => 'Checking compatibility…';

  /// en: 'Making sure voice works on this device. This can take a few seconds.'
  String get checkingMessage => 'Making sure voice works on this device. This can take a few seconds.';

  /// en: 'All set. Voice works on this device.'
  String get checkPassed => 'All set. Voice works on this device.';

  /// en: 'Some checks didn't pass.'
  String get checkFailedTitle => 'Some checks didn\'t pass.';

  /// en: 'We couldn't confirm that voice works on this device.'
  String get checkVadInconclusive => 'We couldn\'t confirm that voice works on this device.';

  /// en: 'We couldn't check smart turn detection. Without it, the tutor waits for a short pause before it answers.'
  String get checkTurnInconclusive =>
      'We couldn\'t check smart turn detection. Without it, the tutor waits for a short pause before it answers.';

  /// en: 'Voice needs a quick check on this device before you can use it.'
  String get checkNeeded => 'Voice needs a quick check on this device before you can use it.';

  /// en: 'Check now'
  String get checkAction => 'Check now';

  /// en: 'Voice needs a quick check before the tutor can hear you.'
  String get checkNeededPrompt => 'Voice needs a quick check before the tutor can hear you.';

  /// en: 'Speech helpers'
  String get speechHelpersName => 'Speech helpers';

  /// en: 'Voice Activity Detector and Turn Detector. They tell when you start and stop speaking, so the tutor knows when to listen and when to answer.'
  String get speechHelpersDescription =>
      'Voice Activity Detector and Turn Detector. They tell when you start and stop speaking, so the tutor knows when to listen and when to answer.';

  /// en: 'Checking'
  String get onDeviceStateChecking => 'Checking';

  /// en: 'Unavailable'
  String get onDeviceStateUnavailable => 'Unavailable';

  /// en: 'Ready to download'
  String get onDeviceStateDownloadable => 'Ready to download';

  /// en: 'Downloading'
  String get onDeviceStateDownloading => 'Downloading';

  /// en: 'Ready'
  String get onDeviceStateReady => 'Ready';

  /// en: 'Failed'
  String get onDeviceStateFailed => 'Failed';

  /// en: 'Needs setup'
  String get onDeviceStateNeedsSetup => 'Needs setup';

  /// en: 'Availability depends on your operating system and device capability.'
  String get onDeviceUnavailableHint => 'Availability depends on your operating system and device capability.';
}

// Path: turn
class Translations$turn$en {
  Translations$turn$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Listening'
  String get listening => 'Listening';

  /// en: 'Hearing you'
  String get capturing => 'Hearing you';

  /// en: 'Sending'
  String get sending => 'Sending';

  /// en: 'Thinking'
  String get thinking => 'Thinking';

  /// en: 'Thinking: {heading}'
  String thinkingAbout({required Object heading}) => 'Thinking: ${heading}';

  /// en: 'Speaking'
  String get speaking => 'Speaking';

  /// en: 'Writing text'
  String get writingText => 'Writing text';

  /// en: 'Writing a math formula'
  String get writingMath => 'Writing a math formula';

  /// en: 'Plotting a function'
  String get plotting => 'Plotting a function';

  /// en: 'Drawing…'
  String get drawing => 'Drawing…';

  /// en: 'Editing the board'
  String get editing => 'Editing the board';

  /// en: 'Pointing'
  String get pointing => 'Pointing';

  /// en: 'Optimizing Session'
  String get optimizing => 'Optimizing Session';

  /// en: 'Microphone off'
  String get muted => 'Microphone off';

  /// en: 'Voice off'
  String get voiceOff => 'Voice off';

  /// en: 'Getting voice ready…'
  String get preparing => 'Getting voice ready…';

  /// en: 'Microphone access is off, so you can draw but the tutor can't hear you.'
  String get permissionDenied => 'Microphone access is off, so you can draw but the tutor can\'t hear you.';

  /// en: 'Turn on'
  String get permissionAction => 'Turn on';

  /// en: 'No microphone found. Connect one and try again. You can keep drawing.'
  String get micNoInputDevice => 'No microphone found. Connect one and try again. You can keep drawing.';

  /// en: 'The microphone needs a secure connection (HTTPS). You can keep drawing.'
  String get micInsecureContext => 'The microphone needs a secure connection (HTTPS). You can keep drawing.';

  /// en: 'The microphone couldn't start. You can keep drawing.'
  String get micOther => 'The microphone couldn\'t start. You can keep drawing.';

  /// en: 'Try again'
  String get micRetry => 'Try again';

  /// en: 'Voice isn't set up yet.'
  String get voiceUnavailable => 'Voice isn\'t set up yet.';

  /// en: 'Voice couldn't start, so the tutor can't hear you. You can keep drawing.'
  String get voiceStartFailed => 'Voice couldn\'t start, so the tutor can\'t hear you. You can keep drawing.';
}

// Path: session
class Translations$session$en {
  Translations$session$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'This session is open on another device, so you can read it here but not change it.'
  String get heldByOther => 'This session is open on another device, so you can read it here but not change it.';

  /// en: 'Take over'
  String get takeOver => 'Take over';

  /// en: 'Another device took over this session. You can still read it here.'
  String get takenOver => 'Another device took over this session. You can still read it here.';

  /// en: 'You are offline, so this session is read-only.'
  String get unreachable => 'You are offline, so this session is read-only.';

  /// en: 'Try again'
  String get retry => 'Try again';

  /// en: 'This session was made with a newer version of Dwino AI. Update the app to open it.'
  String get needsUpdate => 'This session was made with a newer version of Dwino AI. Update the app to open it.';

  /// en: 'This session couldn't be loaded.'
  String get loadFailed => 'This session couldn\'t be loaded.';

  /// en: 'Read-only'
  String get readOnly => 'Read-only';

  /// en: 'Turn the microphone off'
  String get mute => 'Turn the microphone off';

  /// en: 'Turn the microphone on'
  String get unmute => 'Turn the microphone on';

  /// en: 'Show captions'
  String get captionsOn => 'Show captions';

  /// en: 'Hide captions'
  String get captionsOff => 'Hide captions';

  /// en: 'Add files'
  String get upload => 'Add files';

  /// en: 'More'
  String get more => 'More';

  /// en: 'End session'
  String get endSession => 'End session';

  /// en: 'Leave the session'
  String get leave => 'Leave the session';

  /// en: 'Session controls'
  String get controls => 'Session controls';

  /// en: 'Full screen'
  String get fullscreen => 'Full screen';

  /// en: 'Exit full screen'
  String get exitFullscreen => 'Exit full screen';

  /// en: 'Stop'
  String get stop => 'Stop';

  /// en: 'Send again'
  String get sendAgain => 'Send again';

  /// en: 'Your last message wasn't answered yet.'
  String get unanswered => 'Your last message wasn\'t answered yet.';

  /// en: 'That turn was too long to send. Try saying less at a time.'
  String get rejectedTooLarge => 'That turn was too long to send. Try saying less at a time.';

  /// en: 'That turn couldn't be recorded. Please try again.'
  String get rejectedEncoder => 'That turn couldn\'t be recorded. Please try again.';

  /// en: 'That turn couldn't be saved. Please try again.'
  String get rejectedPersist => 'That turn couldn\'t be saved. Please try again.';

  /// en: 'Files for your next message'
  String get uploadTitle => 'Files for your next message';

  /// en: 'They are sent with your next message and then removed.'
  String get uploadHint => 'They are sent with your next message and then removed.';

  /// en: 'Choose files'
  String get uploadChoose => 'Choose files';

  /// en: 'Done'
  String get done => 'Done';

  /// en: 'Remove {name}'
  String uploadRemove({required Object name}) => 'Remove ${name}';

  /// en: 'No files chosen yet.'
  String get uploadEmpty => 'No files chosen yet.';

  /// en: 'Sent in this session'
  String get uploadSentTitle => 'Sent in this session';

  /// en: '{name} is too large to add.'
  String uploadTooLarge({required Object name}) => '${name} is too large to add.';

  /// en: 'You can add up to 5 files to one message.'
  String get uploadTooMany => 'You can add up to 5 files to one message.';

  /// en: '{name} can't be used. Use a PDF, plain text, PNG, JPEG, WebP or HEIC file.'
  String uploadUnsupported({required Object name}) =>
      '${name} can\'t be used. Use a PDF, plain text, PNG, JPEG, WebP or HEIC file.';

  /// en: '{name} has no content.'
  String uploadEmptyFile({required Object name}) => '${name} has no content.';

  /// en: '{name} is too big to send with your recording, even after making it smaller.'
  String uploadOverBudget({required Object name}) =>
      '${name} is too big to send with your recording, even after making it smaller.';

  /// en: 'The file couldn't be added. Please try another one.'
  String get uploadFailed => 'The file couldn\'t be added. Please try another one.';

  /// en: 'Sending again'
  String get retrying => 'Sending again';
}

// Path: theme
class Translations$theme$en {
  Translations$theme$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Theme'
  String get title => 'Theme';

  /// en: 'Light'
  String get light => 'Light';

  /// en: 'Dark'
  String get dark => 'Dark';

  /// en: 'System'
  String get system => 'System';

  /// en: '(dark now)'
  String get systemDarkSuffix => '(dark now)';

  /// en: '(light now)'
  String get systemLightSuffix => '(light now)';

  /// en: 'Brightness'
  String get brightness => 'Brightness';

  /// en: 'The spooky look is always dark, so the brightness is fixed. Your choice comes back when you switch to Standard.'
  String get alwaysDark =>
      'The spooky look is always dark, so the brightness is fixed. Your choice comes back when you switch to Standard.';
}

// Path: uiStyle
class Translations$uiStyle$en {
  Translations$uiStyle$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Look'
  String get title => 'Look';

  /// en: 'Standard'
  String get standard => 'Standard';

  /// en: 'Spooky'
  String get spooky => 'Spooky';

  /// en: 'The clean, everyday look of the app.'
  String get standardDescription => 'The clean, everyday look of the app.';

  /// en: 'Gothic type, torn edges, drifting fog and flickering light. Always dark.'
  String get spookyDescription => 'Gothic type, torn edges, drifting fog and flickering light. Always dark.';

  /// en: 'Spider companion'
  String get spiderTitle => 'Spider companion';

  /// en: 'A small spider wanders around the home page on its own. Right-click and it runs to a spot next to it.'
  String get spiderDescription =>
      'A small spider wanders around the home page on its own. Right-click and it runs to a spot next to it.';

  /// en: 'The spider won't be visible because animations are disabled in your system or browser.'
  String get spiderReducedMotion =>
      'The spider won\'t be visible because animations are disabled in your system or browser.';

  /// en: 'The look will change, but animations are disabled in your system or browser, so the movement won't show.'
  String get reducedMotionNote =>
      'The look will change, but animations are disabled in your system or browser, so the movement won\'t show.';

  /// en: 'Your look changed, but we couldn't save your choice. It may go back to the previous look next time.'
  String get saveFailed =>
      'Your look changed, but we couldn\'t save your choice. It may go back to the previous look next time.';
}

// Path: history
class Translations$history$en {
  Translations$history$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Session history'
  String get open => 'Session history';

  /// en: 'Session history'
  String get title => 'Session history';

  /// en: 'Nothing has been said in this session yet.'
  String get empty => 'Nothing has been said in this session yet.';

  /// en: 'The session history couldn't be loaded.'
  String get loadFailed => 'The session history couldn\'t be loaded.';

  /// en: 'You'
  String get you => 'You';

  /// en: 'Tutor'
  String get tutor => 'Tutor';

  /// en: 'Transcript not ready yet'
  String get transcriptPending => 'Transcript not ready yet';

  /// en: 'No transcript'
  String get transcriptMissing => 'No transcript';

  /// en: 'Drawing only, nothing said'
  String get drawingOnly => 'Drawing only, nothing said';

  /// en: 'Play the recording'
  String get playVideo => 'Play the recording';

  /// en: 'Play'
  String get play => 'Play';

  /// en: 'Pause'
  String get pause => 'Pause';

  /// en: 'This recording can't be played.'
  String get videoFailed => 'This recording can\'t be played.';

  /// en: 'This didn't work'
  String get failed => 'This didn\'t work';

  /// en: 'Said while drawing'
  String get said => 'Said while drawing';

  /// en: 'Show the plot larger'
  String get enlargePlot => 'Show the plot larger';

  /// en: 'Wrote text'
  String get wroteText => 'Wrote text';

  /// en: 'Wrote a formula'
  String get wroteMath => 'Wrote a formula';

  /// en: 'Drew a diagram'
  String get drewDiagram => 'Drew a diagram';

  /// en: 'Plotted a function'
  String get plottedFunction => 'Plotted a function';

  /// en: 'Marked points on a plot'
  String get markedLandmarks => 'Marked points on a plot';

  /// en: 'Changed something on the board'
  String get editedElement => 'Changed something on the board';

  /// en: 'Removed something from the board'
  String get removedElement => 'Removed something from the board';

  /// en: 'Pointed at the board'
  String get pointedAt => 'Pointed at the board';

  /// en: 'Moved the view'
  String get movedView => 'Moved the view';

  /// en: 'Did something on the board'
  String get otherAction => 'Did something on the board';
}

// Path: board
class Translations$board$en {
  Translations$board$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Whiteboard'
  String get canvasLabel => 'Whiteboard';

  /// en: 'Pen'
  String get toolPen => 'Pen';

  /// en: 'Straight line'
  String get toolLine => 'Straight line';

  /// en: 'Eraser'
  String get toolEraser => 'Eraser';

  /// en: 'Move the board'
  String get toolPan => 'Move the board';

  /// en: 'Pen colour'
  String get color => 'Pen colour';

  /// en: 'Black or white, matching the theme'
  String get colorInk => 'Black or white, matching the theme';

  /// en: 'Blue'
  String get colorBlue => 'Blue';

  /// en: 'Red'
  String get colorRed => 'Red';

  /// en: 'Green'
  String get colorGreen => 'Green';

  /// en: 'Orange'
  String get colorOrange => 'Orange';

  /// en: 'Undo'
  String get undo => 'Undo';

  /// en: 'Redo'
  String get redo => 'Redo';

  /// en: 'Clear the board'
  String get clear => 'Clear the board';

  /// en: 'Clear the whiteboard?'
  String get clearTitle => 'Clear the whiteboard?';

  /// en: 'Everything on the board is removed. You can undo this right after.'
  String get clearMessage => 'Everything on the board is removed. You can undo this right after.';

  /// en: 'Clear'
  String get clearConfirm => 'Clear';

  /// en: 'Whiteboard tools'
  String get toolbar => 'Whiteboard tools';

  /// en: 'Pen width'
  String get penWidth => 'Pen width';

  /// en: 'Eraser size'
  String get eraserWidth => 'Eraser size';

  /// en: 'More tools'
  String get moreTools => 'More tools';

  /// en: 'The board is read-only right now.'
  String get readOnly => 'The board is read-only right now.';
}

// Path: memory
class Translations$memory$en {
  Translations$memory$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Tutor memory'
  String get title => 'Tutor memory';

  /// en: 'The tutor keeps one short note about how you learn: your level, goals, preferences and what confused you. It uses the note in your personal sessions only, and nobody else can read it.'
  String get explanation =>
      'The tutor keeps one short note about how you learn: your level, goals, preferences and what confused you. It uses the note in your personal sessions only, and nobody else can read it.';

  /// en: 'The tutor hasn't noted anything about you yet.'
  String get empty => 'The tutor hasn\'t noted anything about you yet.';

  /// en: 'Clear memory'
  String get clear => 'Clear memory';

  /// en: 'Your tutor memory couldn't be loaded.'
  String get loadFailed => 'Your tutor memory couldn\'t be loaded.';

  /// en: 'Last updated {date}'
  String updated({required Object date}) => 'Last updated ${date}';

  /// en: 'Save'
  String get save => 'Save';

  /// en: 'Undo changes'
  String get discard => 'Undo changes';

  /// en: 'Tutor memory saved.'
  String get saved => 'Tutor memory saved.';

  /// en: 'Your changes to the tutor memory couldn't be saved.'
  String get saveFailed => 'Your changes to the tutor memory couldn\'t be saved.';

  /// en: 'Keep it under {limit} characters.'
  String tooLong({required Object limit}) => 'Keep it under ${limit} characters.';
}

// Path: settings
class Translations$settings$en {
  Translations$settings$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'The tutor always runs in the cloud. This choice is for companion tools and summaries.'
  String get inferenceIntro => 'The tutor always runs in the cloud. This choice is for companion tools and summaries.';

  /// en: 'Your choice couldn't be saved. Please try again.'
  String get inferenceSaveFailed => 'Your choice couldn\'t be saved. Please try again.';

  /// en: 'On-device language model'
  String get onDeviceModelTitle => 'On-device language model';

  /// en: 'Gemini Nano'
  String get geminiNano => 'Gemini Nano';

  /// en: 'Apple Foundation Model'
  String get appleFoundationModel => 'Apple Foundation Model';

  /// en: 'This is the on-device language model for companion tools and summaries. It is separate from the voice and search models.'
  String get onDeviceModelDescription =>
      'This is the on-device language model for companion tools and summaries. It is separate from the voice and search models.';

  /// en: 'Checking the on-device language model…'
  String get onDeviceChecking => 'Checking the on-device language model…';

  /// en: 'This device or browser has no on-device model, so the cloud is used.'
  String get onDeviceUnsupported => 'This device or browser has no on-device model, so the cloud is used.';

  /// en: 'This browser doesn't offer an on-device language model, so the cloud is used.'
  String get onDeviceNoPromptApi => 'This browser doesn\'t offer an on-device language model, so the cloud is used.';

  /// en: 'This device can't run the on-device language model, so the cloud is used.'
  String get onDeviceNotEligible => 'This device can\'t run the on-device language model, so the cloud is used.';

  /// en: 'This app build has no on-device language model for this platform, so the cloud is used.'
  String get onDeviceNoSdk => 'This app build has no on-device language model for this platform, so the cloud is used.';

  /// en: 'The on-device model isn't on this device yet. Download it so the first request doesn't wait.'
  String get onDeviceDownloadable =>
      'The on-device model isn\'t on this device yet. Download it so the first request doesn\'t wait.';

  /// en: 'Downloading the on-device model…'
  String get onDeviceDownloading => 'Downloading the on-device model…';

  /// en: 'The on-device model is ready.'
  String get onDeviceReady => 'The on-device model is ready.';

  /// en: 'The on-device model couldn't be prepared. Try again.'
  String get onDeviceFailed => 'The on-device model couldn\'t be prepared. Try again.';

  /// en: 'Download'
  String get onDevicePrepare => 'Download';

  /// en: 'Voice files'
  String get voiceFilesTitle => 'Voice files';

  /// en: 'On-device voice'
  String get localVoiceTitle => 'On-device voice';

  /// en: 'The tutor speaks with a voice that runs on your device, which is free. Without it the tutor uses cloud voice, which costs credits.'
  String get localVoiceDescription =>
      'The tutor speaks with a voice that runs on your device, which is free. Without it the tutor uses cloud voice, which costs credits.';

  /// en: 'Use on-device voice'
  String get localVoiceToggle => 'Use on-device voice';

  /// en: 'Download the voice'
  String get localVoiceDownload => 'Download the voice';

  /// en: 'Search by meaning'
  String get searchTitle => 'Search by meaning';

  /// en: 'Find past sessions by what they mean, not only by their words. Needs a {size} download.'
  String searchDescription({required Object size}) =>
      'Find past sessions by what they mean, not only by their words. Needs a ${size} download.';

  /// en: 'Use search by meaning'
  String get searchToggle => 'Use search by meaning';

  /// en: 'Turn on Apple Intelligence in Settings to use the on-device model. Until then the cloud is used.'
  String get onDeviceAppleIntelligence =>
      'Turn on Apple Intelligence in Settings to use the on-device model. Until then the cloud is used.';

  /// en: 'Checking that the search model works on this device…'
  String get searchVerifying => 'Checking that the search model works on this device…';

  /// en: 'Search by meaning isn't available on this device. Search by words works everywhere.'
  String get searchUnavailable =>
      'Search by meaning isn\'t available on this device. Search by words works everywhere.';

  /// en: 'Session processing'
  String get autoProcessTitle => 'Session processing';

  /// en: 'When you leave a session, the app can summarize it so you can search it and so the companion tools know what you studied. You can always process a session yourself from its menu.'
  String get autoProcessDescription =>
      'When you leave a session, the app can summarize it so you can search it and so the companion tools know what you studied. You can always process a session yourself from its menu.';

  /// en: 'Process sessions automatically'
  String get autoProcessToggle => 'Process sessions automatically';
}

// Path: processingIntro
class Translations$processingIntro$en {
  Translations$processingIntro$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Make your sessions searchable'
  String get title => 'Make your sessions searchable';

  /// en: 'After a session, Dwino AI can process it. Processing makes the session searchable and lets the companion tools adapt to what you studied.'
  String get body =>
      'After a session, Dwino AI can process it. Processing makes the session searchable and lets the companion tools adapt to what you studied.';

  /// en: 'Sessions are processed automatically when you leave them. You can turn this off with the switch "Process sessions automatically" in Settings, and still process a session yourself from its menu.'
  String get switchNote =>
      'Sessions are processed automatically when you leave them. You can turn this off with the switch "Process sessions automatically" in Settings, and still process a session yourself from its menu.';

  /// en: 'Got it'
  String get confirm => 'Got it';
}

// Path: processingGuard
class Translations$processingGuard$en {
  Translations$processingGuard$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'This session is being processed'
  String get title => 'This session is being processed';

  /// en: 'Dwino AI is writing the summary of "{title}". You can open it once processing is done, or cancel processing and open it now.'
  String body({required Object title}) =>
      'Dwino AI is writing the summary of "${title}". You can open it once processing is done, or cancel processing and open it now.';

  /// en: 'Cancel processing'
  String get cancelProcessing => 'Cancel processing';

  /// en: 'Continue processing'
  String get continueProcessing => 'Continue processing';
}

// Path: processingBar
class Translations$processingBar$en {
  Translations$processingBar$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Preparing'
  String get preparing => 'Preparing';

  /// en: 'Optimizing Session'
  String get optimizing => 'Optimizing Session';

  /// en: 'Summarizing'
  String get summarizing => 'Summarizing';

  /// en: 'Indexing'
  String get indexing => 'Indexing';

  /// en: '+{count} waiting'
  String waiting({required Object count}) => '+${count} waiting';

  /// en: 'Cancel'
  String get cancel => 'Cancel';

  /// en: 'Processing {title}: {stage}'
  String running({required Object title, required Object stage}) => 'Processing ${title}: ${stage}';

  /// en: 'Untitled session'
  String get untitled => 'Untitled session';

  /// en: 'Couldn't process {title}'
  String failedTitle({required Object title}) => 'Couldn\'t process ${title}';

  /// en: 'Try again'
  String get retry => 'Try again';

  /// en: 'Dismiss'
  String get dismiss => 'Dismiss';

  /// en: '{title} processed with {model}'
  String completed({required Object title, required Object model}) => '${title} processed with ${model}';

  /// en: 'OK'
  String get completedOk => 'OK';

  /// en: 'the on-device model'
  String get completedOnDeviceModel => 'the on-device model';

  /// en: 'the cloud model'
  String get completedCloudModel => 'the cloud model';

  /// en: 'You are offline and no on-device model is available. Connect and try again.'
  String get offline => 'You are offline and no on-device model is available. Connect and try again.';

  /// en: 'There are not enough credits in this workspace to process the session.'
  String get insufficientCredits => 'There are not enough credits in this workspace to process the session.';

  /// en: 'The model could not write the summary. Try again.'
  String get modelFailed => 'The model could not write the summary. Try again.';

  /// en: 'Processing took too long and was stopped.'
  String get timeout => 'Processing took too long and was stopped.';

  /// en: 'The summary could not be saved. Try again.'
  String get storageFailed => 'The summary could not be saved. Try again.';

  /// en: 'This session has nothing to process yet.'
  String get nothingToProcess => 'This session has nothing to process yet.';
}

// Path: search
class Translations$search$en {
  Translations$search$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Search'
  String get title => 'Search';

  /// en: 'Search your sessions'
  String get fieldLabel => 'Search your sessions';

  /// en: 'Clear search'
  String get clear => 'Clear search';

  /// en: 'Type a word or a question to find it in your past sessions, summaries and tool results.'
  String get prompt => 'Type a word or a question to find it in your past sessions, summaries and tool results.';

  /// en: 'Nothing found for "{query}".'
  String noResults({required Object query}) => 'Nothing found for "${query}".';

  /// en: 'Search didn't work. Try again.'
  String get failed => 'Search didn\'t work. Try again.';

  /// en: 'Session notes'
  String get kindObservation => 'Session notes';

  /// en: 'Summaries'
  String get kindSummary => 'Summaries';

  /// en: 'Tool results'
  String get kindCompanion => 'Tool results';

  /// en: 'Open session'
  String get openSession => 'Open session';

  /// en: 'By meaning'
  String get matchSemantic => 'By meaning';

  /// en: 'By words'
  String get matchKeyword => 'By words';

  /// en: 'Search by meaning'
  String get offerTitle => 'Search by meaning';

  /// en: 'Find sessions by what they mean, not only by their words. Search by words keeps working without the download.'
  String get offerMessage =>
      'Find sessions by what they mean, not only by their words. Search by words keeps working without the download.';

  /// en: 'Search by meaning is turned off.'
  String get optedOut => 'Search by meaning is turned off.';

  /// en: 'Turn on'
  String get turnOn => 'Turn on';

  /// en: 'Checking whether this device can search by meaning…'
  String get checking => 'Checking whether this device can search by meaning…';

  /// en: 'We couldn't check that search by meaning works here. Search by words keeps working.'
  String get couldNotVerify => 'We couldn\'t check that search by meaning works here. Search by words keeps working.';

  late final Translations$search$reason$en reason = Translations$search$reason$en.internal(_root);

  /// en: 'Search by meaning works in the Dwino AI app for iPhone, iPad and Mac. In the browser, search finds the words you type.'
  String get nativeAppHint =>
      'Search by meaning works in the Dwino AI app for iPhone, iPad and Mac. In the browser, search finds the words you type.';

  /// en: 'Search by meaning is not available in this browser, so search finds the words you type.'
  String get semanticUnavailableWebGpu =>
      'Search by meaning is not available in this browser, so search finds the words you type.';
}

// Path: companion
class Translations$companion$en {
  Translations$companion$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Companion tools and games'
  String get toolsTitle => 'Companion tools and games';

  /// en: 'Summarize'
  String get summarize => 'Summarize';

  /// en: 'Translate'
  String get translate => 'Translate';

  /// en: 'Quiz'
  String get quiz => 'Quiz';

  /// en: 'Paste your notes or choose a text file and get a short summary.'
  String get summarizeHint => 'Paste your notes or choose a text file and get a short summary.';

  /// en: 'Translate text, a text file or a photo of text into another language.'
  String get translateHint => 'Translate text, a text file or a photo of text into another language.';

  /// en: 'Practice with multiple-choice questions about a topic, your notes or a past session.'
  String get quizHint => 'Practice with multiple-choice questions about a topic, your notes or a past session.';

  /// en: 'True or False'
  String get game => 'True or False';

  /// en: 'Rounds of 10. Answer the Tutor's questions, or ask your own and catch the Tutor's wrong answers.'
  String get gameHint =>
      'Rounds of 10. Answer the Tutor\'s questions, or ask your own and catch the Tutor\'s wrong answers.';

  /// en: 'More study games are on the way.'
  String get moreGamesSoon => 'More study games are on the way.';

  /// en: 'This tool is turned off right now.'
  String get unavailableTitle => 'This tool is turned off right now.';

  /// en: 'You are offline.'
  String get offlineCloud => 'You are offline.';

  late final Translations$companion$input$en input = Translations$companion$input$en.internal(_root);
  late final Translations$companion$summary$en summary = Translations$companion$summary$en.internal(_root);
  late final Translations$companion$translation$en translation = Translations$companion$translation$en.internal(_root);
  late final Translations$companion$quizTool$en quizTool = Translations$companion$quizTool$en.internal(_root);
  late final Translations$companion$gameTool$en gameTool = Translations$companion$gameTool$en.internal(_root);
  late final Translations$companion$haunting$en haunting = Translations$companion$haunting$en.internal(_root);
  late final Translations$companion$studyContext$en studyContext = Translations$companion$studyContext$en.internal(
    _root,
  );
  late final Translations$companion$result$en result = Translations$companion$result$en.internal(_root);
  late final Translations$companion$saved$en saved = Translations$companion$saved$en.internal(_root);
  late final Translations$companion$languages$en languages = Translations$companion$languages$en.internal(_root);
}

// Path: core.widgets
class Translations$core$widgets$en {
  Translations$core$widgets$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Loading image…'
  String get networkImageLoading => 'Loading image…';

  late final Translations$core$widgets$sessionPicker$en sessionPicker =
      Translations$core$widgets$sessionPicker$en.internal(_root);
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

// Path: credits.reasons
class Translations$credits$reasons$en {
  Translations$credits$reasons$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Credits granted'
  String get grantRequest => 'Credits granted';

  /// en: 'Purchase'
  String get grantPurchase => 'Purchase';

  /// en: 'From your teacher'
  String get grantTeacher => 'From your teacher';

  /// en: 'Promotion'
  String get grantPromo => 'Promotion';

  /// en: 'Adjustment'
  String get grantAdjustment => 'Adjustment';

  /// en: 'Tutor reply'
  String get tutorTurn => 'Tutor reply';

  /// en: 'Transcription'
  String get transcription => 'Transcription';

  /// en: 'Session summary'
  String get summary => 'Session summary';

  /// en: 'Tutor voice'
  String get tts => 'Tutor voice';

  /// en: 'Summarize'
  String get companionSummarize => 'Summarize';

  /// en: 'Translate'
  String get companionTranslate => 'Translate';

  /// en: 'Quiz'
  String get companionQuiz => 'Quiz';

  /// en: 'True or false game'
  String get companionGame => 'True or false game';

  /// en: 'Released'
  String get release => 'Released';

  /// en: 'Unfinished request'
  String get expiryCharge => 'Unfinished request';

  /// en: 'Correction'
  String get lateAdjustment => 'Correction';

  /// en: 'Other'
  String get unknown => 'Other';
}

// Path: credits.request
class Translations$credits$request$en {
  Translations$credits$request$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Ask for credits'
  String get title => 'Ask for credits';

  /// en: 'Dwino AI is free during the beta. Tell us how you will use it and we will add credits to your workspace.'
  String get intro =>
      'Dwino AI is free during the beta. Tell us how you will use it and we will add credits to your workspace.';

  /// en: 'What will you use Dwino AI for?'
  String get purpose => 'What will you use Dwino AI for?';

  /// en: 'For example: homework help in maths and physics.'
  String get purposeHelp => 'For example: homework help in maths and physics.';

  /// en: 'Write 1 to 500 characters.'
  String get purposeInvalid => 'Write 1 to 500 characters.';

  /// en: 'School or organization (optional)'
  String get organization => 'School or organization (optional)';

  /// en: 'Use at most 120 characters.'
  String get organizationInvalid => 'Use at most 120 characters.';

  /// en: 'Send request'
  String get submit => 'Send request';

  /// en: 'Not now'
  String get later => 'Not now';

  /// en: 'Request sent. Credits appear here as soon as it is approved.'
  String get submitted => 'Request sent. Credits appear here as soon as it is approved.';

  /// en: 'We could not send the request. Try again.'
  String get failed => 'We could not send the request. Try again.';

  /// en: 'Your credit request is being reviewed.'
  String get pending => 'Your credit request is being reviewed.';

  /// en: 'Your request was approved and {amount} credits were added.'
  String approved({required Object amount}) => 'Your request was approved and ${amount} credits were added.';

  /// en: 'Your last request was not approved.'
  String get rejected => 'Your last request was not approved.';

  /// en: 'Note from our team: {note}'
  String rejectedNote({required Object note}) => 'Note from our team: ${note}';

  /// en: 'Send a new request'
  String get requestAgain => 'Send a new request';

  /// en: 'A parent or guardian must agree before you can ask for credits.'
  String get needsConsent => 'A parent or guardian must agree before you can ask for credits.';

  /// en: 'Credit requests are paused right now. Please try again later.'
  String get unavailable => 'Credit requests are paused right now. Please try again later.';

  /// en: 'You are offline. Connect to the internet to send a request.'
  String get offline => 'You are offline. Connect to the internet to send a request.';

  /// en: 'Ask for credits'
  String get open => 'Ask for credits';
}

// Path: capability.reason
class Translations$capability$reason$en {
  Translations$capability$reason$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'the test did not pass'
  String get failed => 'the test did not pass';

  /// en: 'the test hit an error'
  String get error => 'the test hit an error';

  /// en: 'the test took too long'
  String get timedOut => 'the test took too long';

  /// en: 'the test was skipped'
  String get skipped => 'the test was skipped';

  /// en: 'this device does not support it'
  String get unavailable => 'this device does not support it';
}

// Path: search.reason
class Translations$search$reason$en {
  Translations$search$reason$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'This browser has no hardware graphics acceleration for it.'
  String get noHardwareWebGpu => 'This browser has no hardware graphics acceleration for it.';

  /// en: 'The search model did not pass its test on this device.'
  String get qualityFailed => 'The search model did not pass its test on this device.';

  /// en: 'Search by meaning can't run on this device.'
  String get other => 'Search by meaning can\'t run on this device.';
}

// Path: companion.input
class Translations$companion$input$en {
  Translations$companion$input$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Your text'
  String get textLabel => 'Your text';

  /// en: 'Choose a file'
  String get chooseFile => 'Choose a file';

  /// en: 'Choose a text file'
  String get chooseFileText => 'Choose a text file';

  /// en: 'Choose a photo'
  String get chooseImage => 'Choose a photo';

  /// en: 'Remove {name}'
  String removeFile({required Object name}) => 'Remove ${name}';

  /// en: 'File: {name}'
  String fileChosen({required Object name}) => 'File: ${name}';

  /// en: 'Add some text first.'
  String get empty => 'Add some text first.';

  /// en: 'That is too long. Keep it under {limit} characters.'
  String tooLong({required Object limit}) => 'That is too long. Keep it under ${limit} characters.';

  /// en: '{name} has no content.'
  String emptyFile({required Object name}) => '${name} has no content.';

  /// en: '{name} is not a file this tool can read.'
  String unsupportedFile({required Object name}) => '${name} is not a file this tool can read.';

  /// en: '{name} is too large.'
  String fileTooLarge({required Object name}) => '${name} is too large.';

  /// en: 'This tool reads text only.'
  String get imageNotAllowed => 'This tool reads text only.';

  /// en: 'That file could not be read. Try another one.'
  String get readFailed => 'That file could not be read. Try another one.';
}

// Path: companion.summary
class Translations$companion$summary$en {
  Translations$companion$summary$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Summarize'
  String get run => 'Summarize';

  /// en: 'Summary'
  String get resultTitle => 'Summary';
}

// Path: companion.translation
class Translations$companion$translation$en {
  Translations$companion$translation$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Translate'
  String get run => 'Translate';

  /// en: 'Translate into'
  String get targetLabel => 'Translate into';

  /// en: 'Original'
  String get sourceTitle => 'Original';

  /// en: 'Translation'
  String get resultTitle => 'Translation';

  /// en: 'Photo'
  String get imageSourceTitle => 'Photo';

  /// en: 'Photos are read on this device when the on-device model is ready.'
  String get imageOnDevice => 'Photos are read on this device when the on-device model is ready.';

  /// en: 'Photos are read in the cloud on this device, which can use credits.'
  String get imageCloud => 'Photos are read in the cloud on this device, which can use credits.';
}

// Path: companion.quizTool
class Translations$companion$quizTool$en {
  Translations$companion$quizTool$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Make quiz'
  String get run => 'Make quiz';

  /// en: 'Quiz about'
  String get sourceLabel => 'Quiz about';

  /// en: 'A topic'
  String get sourceTopic => 'A topic';

  /// en: 'My text'
  String get sourceText => 'My text';

  /// en: 'A past session'
  String get sourceSummary => 'A past session';

  /// en: 'Topic'
  String get topicLabel => 'Topic';

  /// en: 'Questions: {count}'
  String countLabel({required Object count}) => 'Questions: ${count}';

  /// en: 'Question {current} of {total}'
  String questionOf({required Object current, required Object total}) => 'Question ${current} of ${total}';

  /// en: 'Next question'
  String get next => 'Next question';

  /// en: 'See my score'
  String get finish => 'See my score';

  /// en: 'You got {score} of {total} right.'
  String score({required Object score, required Object total}) => 'You got ${score} of ${total} right.';

  /// en: 'Your answer'
  String get yourAnswer => 'Your answer';

  /// en: 'Correct answer'
  String get correctAnswer => 'Correct answer';

  /// en: 'Correct'
  String get correct => 'Correct';

  /// en: 'Not quite'
  String get wrong => 'Not quite';

  /// en: 'Why: {text}'
  String explanation({required Object text}) => 'Why: ${text}';

  /// en: 'Only {valid} of {asked} questions were usable, so the quiz is shorter.'
  String shortQuiz({required Object valid, required Object asked}) =>
      'Only ${valid} of ${asked} questions were usable, so the quiz is shorter.';

  /// en: 'New quiz'
  String get again => 'New quiz';

  /// en: 'Try these again'
  String get restart => 'Try these again';
}

// Path: companion.gameTool
class Translations$companion$gameTool$en {
  Translations$companion$gameTool$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Score: {score}'
  String score({required Object score}) => 'Score: ${score}';

  /// en: 'Question {current} of {total}'
  String questionOf({required Object current, required Object total}) => 'Question ${current} of ${total}';

  /// en: 'Who asks?'
  String get modeLabel => 'Who asks?';

  /// en: 'Tutor asks'
  String get modeTutor => 'Tutor asks';

  /// en: 'The Tutor asks you questions.'
  String get modeTutorHint => 'The Tutor asks you questions.';

  /// en: 'You ask'
  String get modeStudent => 'You ask';

  /// en: 'You ask, the Tutor answers (sometimes wrong on purpose) and you judge.'
  String get modeStudentHint => 'You ask, the Tutor answers (sometimes wrong on purpose) and you judge.';

  /// en: 'Subject (optional)'
  String get subjectLabel => 'Subject (optional)';

  /// en: 'Or practice what you studied'
  String get sessionPickLabel => 'Or practice what you studied';

  /// en: 'Your question'
  String get questionLabel => 'Your question';

  /// en: 'Type a question first.'
  String get questionEmpty => 'Type a question first.';

  /// en: 'Start round'
  String get startRound => 'Start round';

  /// en: 'Next question'
  String get nextQuestion => 'Next question';

  /// en: 'Ask the Tutor'
  String get ask => 'Ask the Tutor';

  /// en: 'The Tutor is thinking…'
  String get thinking => 'The Tutor is thinking…';

  /// en: 'The Tutor asks'
  String get tutorQuestionTitle => 'The Tutor asks';

  /// en: 'The Tutor answers'
  String get tutorAnswerTitle => 'The Tutor answers';

  /// en: 'Your question'
  String get yourQuestion => 'Your question';

  /// en: 'Is this true or false?'
  String get trueFalsePrompt => 'Is this true or false?';

  /// en: 'Choose the answer you think is right.'
  String get choicePrompt => 'Choose the answer you think is right.';

  /// en: 'Is the Tutor's answer true or false?'
  String get judgePrompt => 'Is the Tutor\'s answer true or false?';

  /// en: 'True'
  String get isTrue => 'True';

  /// en: 'False'
  String get isFalse => 'False';

  /// en: 'Why is it false? (optional)'
  String get reasonLabel => 'Why is it false? (optional)';

  /// en: 'What is the correct answer? (optional)'
  String get actualLabel => 'What is the correct answer? (optional)';

  /// en: 'Submit'
  String get submit => 'Submit';

  /// en: 'Try again'
  String get retry => 'Try again';

  late final Translations$companion$gameTool$outcome$en outcome = Translations$companion$gameTool$outcome$en.internal(
    _root,
  );

  /// en: 'It was true.'
  String get wasTrue => 'It was true.';

  /// en: 'It was false.'
  String get wasFalse => 'It was false.';

  /// en: 'Your answer: {option}'
  String yourChoice({required Object option}) => 'Your answer: ${option}';

  /// en: 'Correct answer: {option}'
  String correctOption({required Object option}) => 'Correct answer: ${option}';

  /// en: '{points} points'
  String points({required Object points}) => '${points} points';

  /// en: 'Why: {text}'
  String explanation({required Object text}) => 'Why: ${text}';

  /// en: 'Round complete'
  String get roundDone => 'Round complete';

  /// en: 'You finished {total} questions. Your score is {score}.'
  String roundSummary({required Object total, required Object score}) =>
      'You finished ${total} questions. Your score is ${score}.';

  /// en: 'New round'
  String get newRound => 'New round';

  /// en: 'The round could not be saved.'
  String get saveFailed => 'The round could not be saved.';

  /// en: 'Save again'
  String get saveRetry => 'Save again';

  /// en: 'Round review'
  String get reviewTitle => 'Round review';

  /// en: 'Score after this round: {score}'
  String reviewSummary({required Object score}) => 'Score after this round: ${score}';
}

// Path: companion.haunting
class Translations$companion$haunting$en {
  Translations$companion$haunting$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Dread'
  String get meterLabel => 'Dread';

  late final Translations$companion$haunting$tierName$en tierName =
      Translations$companion$haunting$tierName$en.internal(_root);
  late final Translations$companion$haunting$verdict$en verdict = Translations$companion$haunting$verdict$en.internal(
    _root,
  );
}

// Path: companion.studyContext
class Translations$companion$studyContext$en {
  Translations$companion$studyContext$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Using your recent sessions as context: {titles}'
  String using({required Object titles}) => 'Using your recent sessions as context: ${titles}';

  /// en: 'No context is provided, so the questions may fit less well.'
  String get none => 'No context is provided, so the questions may fit less well.';

  /// en: 'They fit better after you complete and process a study session, so the AI knows your level and what you studied.'
  String get hint =>
      'They fit better after you complete and process a study session, so the AI knows your level and what you studied.';
}

// Path: companion.result
class Translations$companion$result$en {
  Translations$companion$result$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Made with On-Device Model'
  String get onDevice => 'Made with On-Device Model';

  /// en: 'Made in the cloud by {model}'
  String cloudModel({required Object model}) => 'Made in the cloud by ${model}';

  /// en: 'Made with Cloud Model'
  String get cloud => 'Made with Cloud Model';

  /// en: 'Saved when you are back online.'
  String get savePending => 'Saved when you are back online.';
}

// Path: companion.saved
class Translations$companion$saved$en {
  Translations$companion$saved$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Saved results'
  String get title => 'Saved results';

  /// en: 'Nothing saved yet.'
  String get none => 'Nothing saved yet.';

  /// en: 'Saved results could not be loaded.'
  String get failed => 'Saved results could not be loaded.';

  /// en: 'Open {input}'
  String open({required Object input}) => 'Open ${input}';

  /// en: 'This result cannot be shown in this version of the app.'
  String get unreadable => 'This result cannot be shown in this version of the app.';

  /// en: 'Back to the tool'
  String get back => 'Back to the tool';
}

// Path: companion.languages
class Translations$companion$languages$en {
  Translations$companion$languages$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'English'
  String get en => 'English';

  /// en: 'Spanish'
  String get es => 'Spanish';

  /// en: 'French'
  String get fr => 'French';

  /// en: 'German'
  String get de => 'German';

  /// en: 'Italian'
  String get it => 'Italian';

  /// en: 'Portuguese'
  String get pt => 'Portuguese';

  /// en: 'Russian'
  String get ru => 'Russian';

  /// en: 'Chinese'
  String get zh => 'Chinese';

  /// en: 'Japanese'
  String get ja => 'Japanese';

  /// en: 'Korean'
  String get ko => 'Korean';

  /// en: 'Arabic'
  String get ar => 'Arabic';

  /// en: 'Hindi'
  String get hi => 'Hindi';

  /// en: 'Turkish'
  String get tr => 'Turkish';

  /// en: 'Swahili'
  String get sw => 'Swahili';
}

// Path: core.widgets.sessionPicker
class Translations$core$widgets$sessionPicker$en {
  Translations$core$widgets$sessionPicker$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Choose a session'
  String get pick => 'Choose a session';

  /// en: 'Clear choice'
  String get clear => 'Clear choice';

  /// en: 'You have no processed sessions yet. A session is processed after you study with the Tutor.'
  String get none => 'You have no processed sessions yet. A session is processed after you study with the Tutor.';

  /// en: 'This session has no summary yet.'
  String get noSummary => 'This session has no summary yet.';

  /// en: 'The summary could not be loaded.'
  String get failed => 'The summary could not be loaded.';
}

// Path: companion.gameTool.outcome
class Translations$companion$gameTool$outcome$en {
  Translations$companion$gameTool$outcome$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Right!'
  String get correctAnswer => 'Right!';

  /// en: 'Not quite.'
  String get wrongAnswer => 'Not quite.';

  /// en: 'Well spotted. That answer was false.'
  String get flaggedFalse => 'Well spotted. That answer was false.';

  /// en: 'Well spotted, and your reason and answer are right.'
  String get flaggedFalseWithReason => 'Well spotted, and your reason and answer are right.';

  /// en: 'Right. That answer was true.'
  String get confirmedTrue => 'Right. That answer was true.';

  /// en: 'Not quite.'
  String get wrongJudgement => 'Not quite.';
}

// Path: companion.haunting.tierName
class Translations$companion$haunting$tierName$en {
  Translations$companion$haunting$tierName$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Serene'
  String get serene => 'Serene';

  /// en: 'Uneasy'
  String get uneasy => 'Uneasy';

  /// en: 'Haunted'
  String get haunted => 'Haunted';

  /// en: 'Possessed'
  String get possessed => 'Possessed';
}

// Path: companion.haunting.verdict
class Translations$companion$haunting$verdict$en {
  Translations$companion$haunting$verdict$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations
  late final Translations$companion$haunting$verdict$serene$en serene =
      Translations$companion$haunting$verdict$serene$en.internal(_root);
  late final Translations$companion$haunting$verdict$uneasy$en uneasy =
      Translations$companion$haunting$verdict$uneasy$en.internal(_root);
  late final Translations$companion$haunting$verdict$haunted$en haunted =
      Translations$companion$haunting$verdict$haunted$en.internal(_root);
  late final Translations$companion$haunting$verdict$possessed$en possessed =
      Translations$companion$haunting$verdict$possessed$en.internal(_root);
}

// Path: companion.haunting.verdict.serene
class Translations$companion$haunting$verdict$serene$en {
  Translations$companion$haunting$verdict$serene$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'The spirits are at peace'
  String get title => 'The spirits are at peace';

  /// en: 'The candles glow and the shadows keep their distance. Whatever lurked here has gone.'
  String get body => 'The candles glow and the shadows keep their distance. Whatever lurked here has gone.';
}

// Path: companion.haunting.verdict.uneasy
class Translations$companion$haunting$verdict$uneasy$en {
  Translations$companion$haunting$verdict$uneasy$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'Something stirs in the fog'
  String get title => 'Something stirs in the fog';

  /// en: 'The air is still and the candle flickers. The house is not convinced yet.'
  String get body => 'The air is still and the candle flickers. The house is not convinced yet.';
}

// Path: companion.haunting.verdict.haunted
class Translations$companion$haunting$verdict$haunted$en {
  Translations$companion$haunting$verdict$haunted$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'The house is watching'
  String get title => 'The house is watching';

  /// en: 'Cobwebs creep across the walls and eyes gleam in the dark. Every wrong answer feeds it.'
  String get body => 'Cobwebs creep across the walls and eyes gleam in the dark. Every wrong answer feeds it.';
}

// Path: companion.haunting.verdict.possessed
class Translations$companion$haunting$verdict$possessed$en {
  Translations$companion$haunting$verdict$possessed$en.internal(this._root);

  final Translations _root; // ignore: unused_field

  // Translations

  /// en: 'You are possessed'
  String get title => 'You are possessed';

  /// en: 'The walls bleed and the lights scream. Practise these again to drive it out.'
  String get body => 'The walls bleed and the lights scream. Practise these again to drive it out.';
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
          'common.workspaceSwitcher' => 'Switch workspace (Coming soon with Teacher features)',
          'common.downloadReady' => 'Ready',
          'common.downloadVerifying' => 'Verifying…',
          'common.downloadFailed' => 'Download failed',
          'common.creditsLow' => 'Low balance',
          'common.minutesAgo' =>
            ({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(
              count,
              one: '${count} minute ago',
              other: '${count} minutes ago',
            ),
          'common.languageName' => 'English',
          'core.widgets.networkImageLoading' => 'Loading image…',
          'core.widgets.sessionPicker.pick' => 'Choose a session',
          'core.widgets.sessionPicker.clear' => 'Clear choice',
          'core.widgets.sessionPicker.none' =>
            'You have no processed sessions yet. A session is processed after you study with the Tutor.',
          'core.widgets.sessionPicker.noSummary' => 'This session has no summary yet.',
          'core.widgets.sessionPicker.failed' => 'The summary could not be loaded.',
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
          'errors.cancelled' => 'Stopped.',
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
          'onboarding.birthMonth' => 'Month of birth',
          'onboarding.birthDateHelp' => 'We only ask for the month and year, to apply the right privacy rules.',
          'onboarding.tooYoungTitle' => 'You are too young for Dwino AI',
          'onboarding.tooYoungMessage' => ({
            required Object age,
          }) => 'You must be at least ${age} years old to create an account.',
          'onboarding.tooYoungAction' => 'Delete my sign-in and leave',
          'onboarding.preferencesTitle' => 'How should the tutor run?',
          'onboarding.cloudOnlyTitle' => 'Cloud only',
          'onboarding.cloudOnlyDescription' => 'Every request runs on our servers. Works on every device.',
          'onboarding.onDeviceTitle' => 'On this device first',
          'onboarding.onDeviceDescription' => 'Companion tools run on your device when possible, and use the cloud otherwise. On-device AI models are completely free but less powerful than cloud models.',
          'onboarding.language' => 'Language',
          'onboarding.consentTitle' => 'Your privacy',
          'onboarding.acceptLegal' => 'I accept the Terms of Service and the Privacy Policy',
          'onboarding.readTerms' => 'Read the Terms of Service',
          'onboarding.readPrivacy' => 'Read the Privacy Policy',
          'onboarding.analyticsTitle' => 'Help us improve Dwino AI',
          'onboarding.analyticsDescription' => 'Choose what you share. Neither ever contains your work, voice or name, and you can change your mind in settings.',
          'onboarding.usageDataTitle' => 'Usage statistics',
          'onboarding.usageDataDescription' => 'Which screens and features are used, so we know what to improve.',
          'onboarding.crashReportsTitle' => 'Crash reports',
          'onboarding.crashReportsDescription' => 'Technical details when the app crashes or fails, so we can fix it.',
          'onboarding.analyticsYes' => 'Share',
          'onboarding.analyticsNo' => 'Don\'t share',
          'onboarding.parentalTitle' => 'A parent or guardian must agree',
          'onboarding.parentalDescription' => ({
            required Object age,
          }) => 'You are under ${age}. Until a parent or guardian agrees, the tutor, companion tools and credit requests stay locked.',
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
          'system.detectedBrowser' => ({
            required Object browser,
            required Object version,
          }) => 'Your browser: ${browser} ${version}',
          'system.minimumVersionsTitle' => 'Supported browsers',
          'system.minimumVersion' => ({
            required Object browser,
            required Object version,
          }) => '${browser} ${version} or newer',
          'system.unknownBrowserWarning' => ({
            required Object browsers,
          }) => 'Dwino AI does not recognize this browser and may not work properly. For the best experience use ${browsers}, or the Dwino AI app for Android, iOS or macOS.',
          'system.updateRecommended' => 'A newer version of Dwino AI is available. Update when you can.',
          'system.newBuildAvailable' => 'A new version of Dwino AI is ready. Reload to use it.',
          'nav.home' => 'Home',
          'nav.search' => 'Search',
          'nav.credits' => 'Credits',
          'nav.settings' => 'Settings',
          'nav.collapse' => 'Fold the menu',
          'nav.expand' => 'Unfold the menu',
          'nav.signOut' => 'Sign out',
          'nav.account' => 'Account',
          'nav.accountDescription' => 'Sign-in methods, email, your data and deleting your account',
          'nav.inference' => 'Where AI runs',
          'nav.inferenceDescription' => 'Cloud only, or on this device first',
          'nav.models' => 'Voice and downloads',
          'nav.modelsDescription' => 'Voice files, on-device voice and search',
          'nav.memory' => 'Tutor memory',
          'nav.memoryDescription' => 'What the tutor remembers about you, which you can change or clear',
          'nav.back' => 'Back to settings',
          'modelVariant.cloud' => 'Cloud',
          'modelVariant.onDevice' => 'On device',
          'modelVariant.tutor' => 'Tutor model',
          'modelVariant.voice' => 'Voice',
          'modelVariant.model' => 'Model',
          'modelVariant.expected' => 'Expected model',
          'modelVariant.label' => ({required Object subject, required Object variant}) => '${subject}: ${variant}',
          'home.emptyMessage' => 'Your tutor sessions will appear here.',
          'home.noCredits' => 'You have no credits yet. Ask for credits to start learning with the tutor.',
          'home.newSession' => 'New session',
          'home.newSessionTitle' => 'New session',
          'home.today' => ({required Object time}) => 'Today ${time}',
          'home.yesterday' => ({required Object time}) => 'Yesterday ${time}',
          'home.untitled' => 'Untitled session',
          'home.sessionsLabel' => 'Sessions',
          'home.rename' => 'Rename',
          'home.renameTitle' => 'Rename session',
          'home.renameLabel' => 'Session name',
          'home.renameInvalid' => 'Use 1 to 120 characters.',
          'home.renameFailed' => 'The name couldn\'t be saved. Try again.',
          'home.delete' => 'Delete',
          'home.deleteTitle' => 'Delete this session?',
          'home.deleteMessage' => 'The session and everything in it will be deleted. This can\'t be undone.',
          'home.deleting' => ({required Object count}) => 'Deleting… ${count} items removed',
          'home.deleteFailed' =>
            'The session couldn\'t be deleted completely. Deletion continues the next time you open Dwino AI.',
          'home.loadFailed' => 'Your sessions couldn\'t be loaded.',
          'home.loadMore' => 'Show more',
          'home.createFailed' => 'The session couldn\'t be started. Try again.',
          'home.needsUpdate' => 'Made with a newer version. Update the app to open it.',
          'home.sessionActions' => 'Session actions',
          'home.process' => 'Process',
          'home.stateProcessing' => 'Processing',
          'home.stateProcessed' => 'Processed',
          'home.stateUnprocessed' => 'Not processed',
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
          'account.privacyTitle' => 'Usage and crash reports',
          'account.privacyDescription' => 'Choose what you share to help us improve Dwino AI.',
          'account.privacyMinor' =>
            'A parent or guardian must agree before anything is shared. Until then nothing is collected.',
          'account.privacySaveFailed' =>
            'Your choice applies on this device. We will save it to your account when you are back online.',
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
          'credits.title' => 'Credits',
          'credits.available' => 'Available balance',
          'credits.creditsAmount' => ({required Object amount}) => '${amount} credits',
          'credits.low' => ({
            required Object amount,
          }) => 'Your balance is low: ${amount} credits left. Ask for more before it runs out.',
          'credits.exhausted' => 'You have no credits left. The tutor stops answering until credits arrive. Drawing, your sessions and settings keep working.',
          'credits.topUpTitle' => 'Buy credits',
          'credits.topUpUnavailable' => 'Buying credits is not available yet. Send a credit request instead.',
          'credits.spendingTitle' => 'Your spending',
          'credits.today' => 'Today',
          'credits.thisWeek' => 'This week',
          'credits.thisMonth' => 'This month',
          'credits.byReason' => 'By activity',
          'credits.bySession' => 'By session',
          'credits.outsideSessions' => 'Outside sessions',
          'credits.sessionLabel' => ({required Object id}) => 'Session ${id}',
          'credits.noSpending' => 'Nothing spent yet.',
          'credits.historyTitle' => 'History',
          'credits.historyEmpty' => 'No credit activity yet.',
          'credits.loadMore' => 'Load more',
          'credits.loadFailed' => 'We could not load your credit history.',
          'credits.reasons.grantRequest' => 'Credits granted',
          'credits.reasons.grantPurchase' => 'Purchase',
          'credits.reasons.grantTeacher' => 'From your teacher',
          'credits.reasons.grantPromo' => 'Promotion',
          'credits.reasons.grantAdjustment' => 'Adjustment',
          'credits.reasons.tutorTurn' => 'Tutor reply',
          'credits.reasons.transcription' => 'Transcription',
          'credits.reasons.summary' => 'Session summary',
          'credits.reasons.tts' => 'Tutor voice',
          'credits.reasons.companionSummarize' => 'Summarize',
          'credits.reasons.companionTranslate' => 'Translate',
          'credits.reasons.companionQuiz' => 'Quiz',
          'credits.reasons.companionGame' => 'True or false game',
          'credits.reasons.release' => 'Released',
          'credits.reasons.expiryCharge' => 'Unfinished request',
          'credits.reasons.lateAdjustment' => 'Correction',
          'credits.reasons.unknown' => 'Other',
          'credits.confirmTitle' => 'Use credits?',
          'credits.confirmMessage' => ({
            required Object amount,
          }) => 'This request can cost up to ${amount} credits. You pay only for what it actually uses.',
          'credits.confirmAction' => 'Continue',
          'credits.insufficient' => ({
            required Object name,
            required Object required,
            required Object available,
          }) => '${name} does not have enough credits for this request. It needs up to ${required} credits and ${available} are left.',
          'credits.insufficientKept' => 'Your turn is kept. Send it when credits are available.',
          'credits.send' => 'Send',
          'credits.dailyCap' => ({required Object time}) => 'You reached today’s usage limit. It resets at ${time}.',
          'credits.request.title' => 'Ask for credits',
          'credits.request.intro' =>
            'Dwino AI is free during the beta. Tell us how you will use it and we will add credits to your workspace.',
          'credits.request.purpose' => 'What will you use Dwino AI for?',
          'credits.request.purposeHelp' => 'For example: homework help in maths and physics.',
          'credits.request.purposeInvalid' => 'Write 1 to 500 characters.',
          'credits.request.organization' => 'School or organization (optional)',
          'credits.request.organizationInvalid' => 'Use at most 120 characters.',
          'credits.request.submit' => 'Send request',
          'credits.request.later' => 'Not now',
          'credits.request.submitted' => 'Request sent. Credits appear here as soon as it is approved.',
          'credits.request.failed' => 'We could not send the request. Try again.',
          'credits.request.pending' => 'Your credit request is being reviewed.',
          'credits.request.approved' => ({
            required Object amount,
          }) => 'Your request was approved and ${amount} credits were added.',
          'credits.request.rejected' => 'Your last request was not approved.',
          'credits.request.rejectedNote' => ({required Object note}) => 'Note from our team: ${note}',
          'credits.request.requestAgain' => 'Send a new request',
          'credits.request.needsConsent' => 'A parent or guardian must agree before you can ask for credits.',
          'credits.request.unavailable' => 'Credit requests are paused right now. Please try again later.',
          'credits.request.offline' => 'You are offline. Connect to the internet to send a request.',
          'credits.request.open' => 'Ask for credits',
          'capability.fallbackVad' =>
            'Voice isn\'t available on this device, so you can draw on the board but the tutor can\'t hear you.',
          'capability.vadInconclusive' =>
            'We couldn\'t check whether voice works here. Try again; you can keep drawing meanwhile.',
          'capability.vadChecking' => 'Checking that voice works on this device…',
          'capability.fallbackTurnDetector' =>
            'Smart turn detection isn\'t available here, so the tutor waits for a short pause before it answers.',
          'capability.fallbackLocalTts' =>
            'On-device voice isn\'t available here, so the tutor uses cloud voice, which costs credits.',
          'capability.speechUnavailable' =>
            'The tutor\'s voice isn\'t available right now, so replies show as captions only.',
          'capability.fallbackVideoEncoder' => 'Tutor sessions record your voice and board as video, which this browser or device can\'t do. You can still draw on the board.',
          'capability.fallbackHybrid' => 'On-device AI isn\'t available here, so Dwino uses the cloud instead.',
          'capability.videoEncoderInconclusive' => 'We couldn\'t check whether this browser can record tutor sessions. Try again, or go on and we\'ll see if it works.',
          'capability.hybridInconclusive' =>
            'We couldn\'t check whether on-device AI works here. Try again, or go on and we\'ll see if it works.',
          'capability.retry' => 'Try again',
          'capability.localTtsCouldNotVerify' => 'We couldn\'t check whether on-device voice works here. Try again, or go on and the tutor uses cloud voice if it doesn\'t.',
          'capability.localTtsChecking' => 'Checking that on-device voice works on this device…',
          'capability.couldNotVerify' => 'We couldn\'t finish the check. Try again.',
          'capability.retryResult' => ({required Object reason}) => 'Check finished: ${reason}',
          'capability.retryNowReady' => 'Check finished. This now works.',
          'capability.reason.failed' => 'the test did not pass',
          'capability.reason.error' => 'the test hit an error',
          'capability.reason.timedOut' => 'the test took too long',
          'capability.reason.skipped' => 'the test was skipped',
          'capability.reason.unavailable' => 'this device does not support it',
          'capability.tutorUnavailableIos' => 'Tutor sessions aren\'t available in this browser on iPhone and iPad yet. Download the Dwino AI app for iOS to start a session. Everything else works here.',
          'capability.tutorUnavailableMacos' => 'Tutor sessions aren\'t available in this version of Safari yet. Download the Dwino AI app for macOS, or update Safari, to start a session. Everything else works here.',
          'localVoicePrompt.title' => 'Smoother sessions during the beta',
          'localVoicePrompt.tipTitle' => 'Find a quiet spot',
          'localVoicePrompt.tipBody' => 'Sit somewhere quiet and don\'t talk to other people while your microphone is on. The tutor can tell when you are not talking to it, but every voice it hears is another request, and that can reach the beta\'s rate limit quickly.',
          'localVoicePrompt.voiceTitle' => 'Use the on-device voice',
          'localVoicePrompt.voiceBody' => 'The tutor\'s thinking and voice use the same online service, which limits how many requests it accepts. The on-device voice speaks without that service, so your session is less likely to hit the limit, and it uses no credits.',
          'localVoicePrompt.downloadAndUse' => 'Download and use',
          'localVoicePrompt.closeWhileDownloading' => 'The download goes on if you close this.',
          'localVoicePrompt.notNow' => 'Not now',
          'localVoicePrompt.done' => 'Done',
          'localVoicePrompt.dontShowAgain' => 'Don\'t show this again',
          'localVoicePrompt.ready' => 'The on-device voice is ready. The tutor uses it now.',
          'models.setupTitle' => 'Set up voice',
          'models.setupMessage' =>
            'Voice needs two small files that are stored on your device. Drawing on the board works without them.',
          'models.setupPrompt' => 'Voice isn\'t set up yet.',
          'models.setupAction' => 'Set up',
          'models.download' => 'Download',
          'models.downloadTotal' => ({required Object size}) => '${size} to download',
          'models.allReady' => 'Voice is ready.',
          'models.notPersistent' =>
            'Your browser can\'t keep these files, so they download again next time you open Dwino AI.',
          'models.insufficientSpace' => ({required Object size}) => 'Not enough free storage. You need ${size} free.',
          'models.meteredTitle' => 'Use mobile data?',
          'models.meteredMessage' => ({required Object size}) => 'This download is ${size} and you are on mobile data.',
          'models.meteredConfirm' => 'Download anyway',
          'models.sizeOfTotal' => ({required Object received, required Object total}) => '${received} of ${total}',
          'models.speed' => ({required Object speed}) => '${speed}/s',
          'models.remaining' => ({required Object time}) => '${time} left',
          'models.optionalTitle' => 'Optional downloads',
          'models.localVoiceName' => 'On-device voice',
          'models.localVoiceOption' => ({
            required Object size,
          }) => 'The tutor speaks without using credits (English). ${size}',
          'models.embeddingName' => 'Search by meaning',
          'models.embeddingOption' => ({required Object size}) => 'Find past sessions by what they mean. ${size}',
          'models.checkingTitle' => 'Checking compatibility…',
          'models.checkingMessage' => 'Making sure voice works on this device. This can take a few seconds.',
          'models.checkPassed' => 'All set. Voice works on this device.',
          'models.checkFailedTitle' => 'Some checks didn\'t pass.',
          'models.checkVadInconclusive' => 'We couldn\'t confirm that voice works on this device.',
          'models.checkTurnInconclusive' =>
            'We couldn\'t check smart turn detection. Without it, the tutor waits for a short pause before it answers.',
          'models.checkNeeded' => 'Voice needs a quick check on this device before you can use it.',
          'models.checkAction' => 'Check now',
          'models.checkNeededPrompt' => 'Voice needs a quick check before the tutor can hear you.',
          'models.speechHelpersName' => 'Speech helpers',
          'models.speechHelpersDescription' => 'Voice Activity Detector and Turn Detector. They tell when you start and stop speaking, so the tutor knows when to listen and when to answer.',
          'models.onDeviceStateChecking' => 'Checking',
          'models.onDeviceStateUnavailable' => 'Unavailable',
          'models.onDeviceStateDownloadable' => 'Ready to download',
          'models.onDeviceStateDownloading' => 'Downloading',
          'models.onDeviceStateReady' => 'Ready',
          'models.onDeviceStateFailed' => 'Failed',
          'models.onDeviceStateNeedsSetup' => 'Needs setup',
          'models.onDeviceUnavailableHint' => 'Availability depends on your operating system and device capability.',
          'turn.listening' => 'Listening',
          'turn.capturing' => 'Hearing you',
          'turn.sending' => 'Sending',
          'turn.thinking' => 'Thinking',
          'turn.thinkingAbout' => ({required Object heading}) => 'Thinking: ${heading}',
          'turn.speaking' => 'Speaking',
          'turn.writingText' => 'Writing text',
          'turn.writingMath' => 'Writing a math formula',
          'turn.plotting' => 'Plotting a function',
          'turn.drawing' => 'Drawing…',
          'turn.editing' => 'Editing the board',
          'turn.pointing' => 'Pointing',
          'turn.optimizing' => 'Optimizing Session',
          'turn.muted' => 'Microphone off',
          'turn.voiceOff' => 'Voice off',
          'turn.preparing' => 'Getting voice ready…',
          'turn.permissionDenied' => 'Microphone access is off, so you can draw but the tutor can\'t hear you.',
          'turn.permissionAction' => 'Turn on',
          'turn.micNoInputDevice' => 'No microphone found. Connect one and try again. You can keep drawing.',
          'turn.micInsecureContext' => 'The microphone needs a secure connection (HTTPS). You can keep drawing.',
          'turn.micOther' => 'The microphone couldn\'t start. You can keep drawing.',
          'turn.micRetry' => 'Try again',
          'turn.voiceUnavailable' => 'Voice isn\'t set up yet.',
          'turn.voiceStartFailed' => 'Voice couldn\'t start, so the tutor can\'t hear you. You can keep drawing.',
          'session.heldByOther' => 'This session is open on another device, so you can read it here but not change it.',
          'session.takeOver' => 'Take over',
          'session.takenOver' => 'Another device took over this session. You can still read it here.',
          'session.unreachable' => 'You are offline, so this session is read-only.',
          'session.retry' => 'Try again',
          'session.needsUpdate' => 'This session was made with a newer version of Dwino AI. Update the app to open it.',
          'session.loadFailed' => 'This session couldn\'t be loaded.',
          'session.readOnly' => 'Read-only',
          'session.mute' => 'Turn the microphone off',
          'session.unmute' => 'Turn the microphone on',
          'session.captionsOn' => 'Show captions',
          'session.captionsOff' => 'Hide captions',
          'session.upload' => 'Add files',
          'session.more' => 'More',
          'session.endSession' => 'End session',
          'session.leave' => 'Leave the session',
          'session.controls' => 'Session controls',
          'session.fullscreen' => 'Full screen',
          'session.exitFullscreen' => 'Exit full screen',
          'session.stop' => 'Stop',
          'session.sendAgain' => 'Send again',
          'session.unanswered' => 'Your last message wasn\'t answered yet.',
          'session.rejectedTooLarge' => 'That turn was too long to send. Try saying less at a time.',
          'session.rejectedEncoder' => 'That turn couldn\'t be recorded. Please try again.',
          'session.rejectedPersist' => 'That turn couldn\'t be saved. Please try again.',
          'session.uploadTitle' => 'Files for your next message',
          'session.uploadHint' => 'They are sent with your next message and then removed.',
          'session.uploadChoose' => 'Choose files',
          'session.done' => 'Done',
          'session.uploadRemove' => ({required Object name}) => 'Remove ${name}',
          'session.uploadEmpty' => 'No files chosen yet.',
          'session.uploadSentTitle' => 'Sent in this session',
          'session.uploadTooLarge' => ({required Object name}) => '${name} is too large to add.',
          'session.uploadTooMany' => 'You can add up to 5 files to one message.',
          'session.uploadUnsupported' => ({
            required Object name,
          }) => '${name} can\'t be used. Use a PDF, plain text, PNG, JPEG, WebP or HEIC file.',
          'session.uploadEmptyFile' => ({required Object name}) => '${name} has no content.',
          'session.uploadOverBudget' => ({
            required Object name,
          }) => '${name} is too big to send with your recording, even after making it smaller.',
          'session.uploadFailed' => 'The file couldn\'t be added. Please try another one.',
          'session.retrying' => 'Sending again',
          'theme.title' => 'Theme',
          'theme.light' => 'Light',
          'theme.dark' => 'Dark',
          'theme.system' => 'System',
          'theme.systemDarkSuffix' => '(dark now)',
          'theme.systemLightSuffix' => '(light now)',
          'theme.brightness' => 'Brightness',
          'theme.alwaysDark' => 'The spooky look is always dark, so the brightness is fixed. Your choice comes back when you switch to Standard.',
          'uiStyle.title' => 'Look',
          'uiStyle.standard' => 'Standard',
          'uiStyle.spooky' => 'Spooky',
          'uiStyle.standardDescription' => 'The clean, everyday look of the app.',
          'uiStyle.spookyDescription' => 'Gothic type, torn edges, drifting fog and flickering light. Always dark.',
          'uiStyle.spiderTitle' => 'Spider companion',
          'uiStyle.spiderDescription' =>
            'A small spider wanders around the home page on its own. Right-click and it runs to a spot next to it.',
          'uiStyle.spiderReducedMotion' =>
            'The spider won\'t be visible because animations are disabled in your system or browser.',
          'uiStyle.reducedMotionNote' =>
            'The look will change, but animations are disabled in your system or browser, so the movement won\'t show.',
          'uiStyle.saveFailed' =>
            'Your look changed, but we couldn\'t save your choice. It may go back to the previous look next time.',
          'history.open' => 'Session history',
          'history.title' => 'Session history',
          'history.empty' => 'Nothing has been said in this session yet.',
          'history.loadFailed' => 'The session history couldn\'t be loaded.',
          'history.you' => 'You',
          'history.tutor' => 'Tutor',
          'history.transcriptPending' => 'Transcript not ready yet',
          'history.transcriptMissing' => 'No transcript',
          'history.drawingOnly' => 'Drawing only, nothing said',
          'history.playVideo' => 'Play the recording',
          'history.play' => 'Play',
          'history.pause' => 'Pause',
          'history.videoFailed' => 'This recording can\'t be played.',
          'history.failed' => 'This didn\'t work',
          'history.said' => 'Said while drawing',
          'history.enlargePlot' => 'Show the plot larger',
          'history.wroteText' => 'Wrote text',
          'history.wroteMath' => 'Wrote a formula',
          'history.drewDiagram' => 'Drew a diagram',
          'history.plottedFunction' => 'Plotted a function',
          'history.markedLandmarks' => 'Marked points on a plot',
          'history.editedElement' => 'Changed something on the board',
          'history.removedElement' => 'Removed something from the board',
          'history.pointedAt' => 'Pointed at the board',
          'history.movedView' => 'Moved the view',
          'history.otherAction' => 'Did something on the board',
          'board.canvasLabel' => 'Whiteboard',
          'board.toolPen' => 'Pen',
          'board.toolLine' => 'Straight line',
          'board.toolEraser' => 'Eraser',
          'board.toolPan' => 'Move the board',
          'board.color' => 'Pen colour',
          'board.colorInk' => 'Black or white, matching the theme',
          'board.colorBlue' => 'Blue',
          'board.colorRed' => 'Red',
          'board.colorGreen' => 'Green',
          'board.colorOrange' => 'Orange',
          'board.undo' => 'Undo',
          'board.redo' => 'Redo',
          'board.clear' => 'Clear the board',
          'board.clearTitle' => 'Clear the whiteboard?',
          'board.clearMessage' => 'Everything on the board is removed. You can undo this right after.',
          'board.clearConfirm' => 'Clear',
          'board.toolbar' => 'Whiteboard tools',
          'board.penWidth' => 'Pen width',
          'board.eraserWidth' => 'Eraser size',
          'board.moreTools' => 'More tools',
          'board.readOnly' => 'The board is read-only right now.',
          'memory.title' => 'Tutor memory',
          'memory.explanation' => 'The tutor keeps one short note about how you learn: your level, goals, preferences and what confused you. It uses the note in your personal sessions only, and nobody else can read it.',
          'memory.empty' => 'The tutor hasn\'t noted anything about you yet.',
          'memory.clear' => 'Clear memory',
          'memory.loadFailed' => 'Your tutor memory couldn\'t be loaded.',
          'memory.updated' => ({required Object date}) => 'Last updated ${date}',
          'memory.save' => 'Save',
          'memory.discard' => 'Undo changes',
          'memory.saved' => 'Tutor memory saved.',
          'memory.saveFailed' => 'Your changes to the tutor memory couldn\'t be saved.',
          'memory.tooLong' => ({required Object limit}) => 'Keep it under ${limit} characters.',
          'settings.inferenceIntro' =>
            'The tutor always runs in the cloud. This choice is for companion tools and summaries.',
          'settings.inferenceSaveFailed' => 'Your choice couldn\'t be saved. Please try again.',
          'settings.onDeviceModelTitle' => 'On-device language model',
          'settings.geminiNano' => 'Gemini Nano',
          'settings.appleFoundationModel' => 'Apple Foundation Model',
          'settings.onDeviceModelDescription' => 'This is the on-device language model for companion tools and summaries. It is separate from the voice and search models.',
          'settings.onDeviceChecking' => 'Checking the on-device language model…',
          'settings.onDeviceUnsupported' => 'This device or browser has no on-device model, so the cloud is used.',
          _ => null,
        } ??
        switch (path) {
          'settings.onDeviceNoPromptApi' =>
            'This browser doesn\'t offer an on-device language model, so the cloud is used.',
          'settings.onDeviceNotEligible' =>
            'This device can\'t run the on-device language model, so the cloud is used.',
          'settings.onDeviceNoSdk' =>
            'This app build has no on-device language model for this platform, so the cloud is used.',
          'settings.onDeviceDownloadable' =>
            'The on-device model isn\'t on this device yet. Download it so the first request doesn\'t wait.',
          'settings.onDeviceDownloading' => 'Downloading the on-device model…',
          'settings.onDeviceReady' => 'The on-device model is ready.',
          'settings.onDeviceFailed' => 'The on-device model couldn\'t be prepared. Try again.',
          'settings.onDevicePrepare' => 'Download',
          'settings.voiceFilesTitle' => 'Voice files',
          'settings.localVoiceTitle' => 'On-device voice',
          'settings.localVoiceDescription' => 'The tutor speaks with a voice that runs on your device, which is free. Without it the tutor uses cloud voice, which costs credits.',
          'settings.localVoiceToggle' => 'Use on-device voice',
          'settings.localVoiceDownload' => 'Download the voice',
          'settings.searchTitle' => 'Search by meaning',
          'settings.searchDescription' => ({
            required Object size,
          }) => 'Find past sessions by what they mean, not only by their words. Needs a ${size} download.',
          'settings.searchToggle' => 'Use search by meaning',
          'settings.onDeviceAppleIntelligence' =>
            'Turn on Apple Intelligence in Settings to use the on-device model. Until then the cloud is used.',
          'settings.searchVerifying' => 'Checking that the search model works on this device…',
          'settings.searchUnavailable' =>
            'Search by meaning isn\'t available on this device. Search by words works everywhere.',
          'settings.autoProcessTitle' => 'Session processing',
          'settings.autoProcessDescription' => 'When you leave a session, the app can summarize it so you can search it and so the companion tools know what you studied. You can always process a session yourself from its menu.',
          'settings.autoProcessToggle' => 'Process sessions automatically',
          'processingIntro.title' => 'Make your sessions searchable',
          'processingIntro.body' => 'After a session, Dwino AI can process it. Processing makes the session searchable and lets the companion tools adapt to what you studied.',
          'processingIntro.switchNote' => 'Sessions are processed automatically when you leave them. You can turn this off with the switch "Process sessions automatically" in Settings, and still process a session yourself from its menu.',
          'processingIntro.confirm' => 'Got it',
          'processingGuard.title' => 'This session is being processed',
          'processingGuard.body' => ({
            required Object title,
          }) => 'Dwino AI is writing the summary of "${title}". You can open it once processing is done, or cancel processing and open it now.',
          'processingGuard.cancelProcessing' => 'Cancel processing',
          'processingGuard.continueProcessing' => 'Continue processing',
          'processingBar.preparing' => 'Preparing',
          'processingBar.optimizing' => 'Optimizing Session',
          'processingBar.summarizing' => 'Summarizing',
          'processingBar.indexing' => 'Indexing',
          'processingBar.waiting' => ({required Object count}) => '+${count} waiting',
          'processingBar.cancel' => 'Cancel',
          'processingBar.running' => ({
            required Object title,
            required Object stage,
          }) => 'Processing ${title}: ${stage}',
          'processingBar.untitled' => 'Untitled session',
          'processingBar.failedTitle' => ({required Object title}) => 'Couldn\'t process ${title}',
          'processingBar.retry' => 'Try again',
          'processingBar.dismiss' => 'Dismiss',
          'processingBar.completed' => ({
            required Object title,
            required Object model,
          }) => '${title} processed with ${model}',
          'processingBar.completedOk' => 'OK',
          'processingBar.completedOnDeviceModel' => 'the on-device model',
          'processingBar.completedCloudModel' => 'the cloud model',
          'processingBar.offline' => 'You are offline and no on-device model is available. Connect and try again.',
          'processingBar.insufficientCredits' =>
            'There are not enough credits in this workspace to process the session.',
          'processingBar.modelFailed' => 'The model could not write the summary. Try again.',
          'processingBar.timeout' => 'Processing took too long and was stopped.',
          'processingBar.storageFailed' => 'The summary could not be saved. Try again.',
          'processingBar.nothingToProcess' => 'This session has nothing to process yet.',
          'search.title' => 'Search',
          'search.fieldLabel' => 'Search your sessions',
          'search.clear' => 'Clear search',
          'search.prompt' => 'Type a word or a question to find it in your past sessions, summaries and tool results.',
          'search.noResults' => ({required Object query}) => 'Nothing found for "${query}".',
          'search.failed' => 'Search didn\'t work. Try again.',
          'search.kindObservation' => 'Session notes',
          'search.kindSummary' => 'Summaries',
          'search.kindCompanion' => 'Tool results',
          'search.openSession' => 'Open session',
          'search.matchSemantic' => 'By meaning',
          'search.matchKeyword' => 'By words',
          'search.offerTitle' => 'Search by meaning',
          'search.offerMessage' => 'Find sessions by what they mean, not only by their words. Search by words keeps working without the download.',
          'search.optedOut' => 'Search by meaning is turned off.',
          'search.turnOn' => 'Turn on',
          'search.checking' => 'Checking whether this device can search by meaning…',
          'search.couldNotVerify' =>
            'We couldn\'t check that search by meaning works here. Search by words keeps working.',
          'search.reason.noHardwareWebGpu' => 'This browser has no hardware graphics acceleration for it.',
          'search.reason.qualityFailed' => 'The search model did not pass its test on this device.',
          'search.reason.other' => 'Search by meaning can\'t run on this device.',
          'search.nativeAppHint' => 'Search by meaning works in the Dwino AI app for iPhone, iPad and Mac. In the browser, search finds the words you type.',
          'search.semanticUnavailableWebGpu' =>
            'Search by meaning is not available in this browser, so search finds the words you type.',
          'companion.toolsTitle' => 'Companion tools and games',
          'companion.summarize' => 'Summarize',
          'companion.translate' => 'Translate',
          'companion.quiz' => 'Quiz',
          'companion.summarizeHint' => 'Paste your notes or choose a text file and get a short summary.',
          'companion.translateHint' => 'Translate text, a text file or a photo of text into another language.',
          'companion.quizHint' =>
            'Practice with multiple-choice questions about a topic, your notes or a past session.',
          'companion.game' => 'True or False',
          'companion.gameHint' =>
            'Rounds of 10. Answer the Tutor\'s questions, or ask your own and catch the Tutor\'s wrong answers.',
          'companion.moreGamesSoon' => 'More study games are on the way.',
          'companion.unavailableTitle' => 'This tool is turned off right now.',
          'companion.offlineCloud' => 'You are offline.',
          'companion.input.textLabel' => 'Your text',
          'companion.input.chooseFile' => 'Choose a file',
          'companion.input.chooseFileText' => 'Choose a text file',
          'companion.input.chooseImage' => 'Choose a photo',
          'companion.input.removeFile' => ({required Object name}) => 'Remove ${name}',
          'companion.input.fileChosen' => ({required Object name}) => 'File: ${name}',
          'companion.input.empty' => 'Add some text first.',
          'companion.input.tooLong' => ({
            required Object limit,
          }) => 'That is too long. Keep it under ${limit} characters.',
          'companion.input.emptyFile' => ({required Object name}) => '${name} has no content.',
          'companion.input.unsupportedFile' => ({required Object name}) => '${name} is not a file this tool can read.',
          'companion.input.fileTooLarge' => ({required Object name}) => '${name} is too large.',
          'companion.input.imageNotAllowed' => 'This tool reads text only.',
          'companion.input.readFailed' => 'That file could not be read. Try another one.',
          'companion.summary.run' => 'Summarize',
          'companion.summary.resultTitle' => 'Summary',
          'companion.translation.run' => 'Translate',
          'companion.translation.targetLabel' => 'Translate into',
          'companion.translation.sourceTitle' => 'Original',
          'companion.translation.resultTitle' => 'Translation',
          'companion.translation.imageSourceTitle' => 'Photo',
          'companion.translation.imageOnDevice' => 'Photos are read on this device when the on-device model is ready.',
          'companion.translation.imageCloud' => 'Photos are read in the cloud on this device, which can use credits.',
          'companion.quizTool.run' => 'Make quiz',
          'companion.quizTool.sourceLabel' => 'Quiz about',
          'companion.quizTool.sourceTopic' => 'A topic',
          'companion.quizTool.sourceText' => 'My text',
          'companion.quizTool.sourceSummary' => 'A past session',
          'companion.quizTool.topicLabel' => 'Topic',
          'companion.quizTool.countLabel' => ({required Object count}) => 'Questions: ${count}',
          'companion.quizTool.questionOf' => ({
            required Object current,
            required Object total,
          }) => 'Question ${current} of ${total}',
          'companion.quizTool.next' => 'Next question',
          'companion.quizTool.finish' => 'See my score',
          'companion.quizTool.score' => ({
            required Object score,
            required Object total,
          }) => 'You got ${score} of ${total} right.',
          'companion.quizTool.yourAnswer' => 'Your answer',
          'companion.quizTool.correctAnswer' => 'Correct answer',
          'companion.quizTool.correct' => 'Correct',
          'companion.quizTool.wrong' => 'Not quite',
          'companion.quizTool.explanation' => ({required Object text}) => 'Why: ${text}',
          'companion.quizTool.shortQuiz' => ({
            required Object valid,
            required Object asked,
          }) => 'Only ${valid} of ${asked} questions were usable, so the quiz is shorter.',
          'companion.quizTool.again' => 'New quiz',
          'companion.quizTool.restart' => 'Try these again',
          'companion.gameTool.score' => ({required Object score}) => 'Score: ${score}',
          'companion.gameTool.questionOf' => ({
            required Object current,
            required Object total,
          }) => 'Question ${current} of ${total}',
          'companion.gameTool.modeLabel' => 'Who asks?',
          'companion.gameTool.modeTutor' => 'Tutor asks',
          'companion.gameTool.modeTutorHint' => 'The Tutor asks you questions.',
          'companion.gameTool.modeStudent' => 'You ask',
          'companion.gameTool.modeStudentHint' =>
            'You ask, the Tutor answers (sometimes wrong on purpose) and you judge.',
          'companion.gameTool.subjectLabel' => 'Subject (optional)',
          'companion.gameTool.sessionPickLabel' => 'Or practice what you studied',
          'companion.gameTool.questionLabel' => 'Your question',
          'companion.gameTool.questionEmpty' => 'Type a question first.',
          'companion.gameTool.startRound' => 'Start round',
          'companion.gameTool.nextQuestion' => 'Next question',
          'companion.gameTool.ask' => 'Ask the Tutor',
          'companion.gameTool.thinking' => 'The Tutor is thinking…',
          'companion.gameTool.tutorQuestionTitle' => 'The Tutor asks',
          'companion.gameTool.tutorAnswerTitle' => 'The Tutor answers',
          'companion.gameTool.yourQuestion' => 'Your question',
          'companion.gameTool.trueFalsePrompt' => 'Is this true or false?',
          'companion.gameTool.choicePrompt' => 'Choose the answer you think is right.',
          'companion.gameTool.judgePrompt' => 'Is the Tutor\'s answer true or false?',
          'companion.gameTool.isTrue' => 'True',
          'companion.gameTool.isFalse' => 'False',
          'companion.gameTool.reasonLabel' => 'Why is it false? (optional)',
          'companion.gameTool.actualLabel' => 'What is the correct answer? (optional)',
          'companion.gameTool.submit' => 'Submit',
          'companion.gameTool.retry' => 'Try again',
          'companion.gameTool.outcome.correctAnswer' => 'Right!',
          'companion.gameTool.outcome.wrongAnswer' => 'Not quite.',
          'companion.gameTool.outcome.flaggedFalse' => 'Well spotted. That answer was false.',
          'companion.gameTool.outcome.flaggedFalseWithReason' => 'Well spotted, and your reason and answer are right.',
          'companion.gameTool.outcome.confirmedTrue' => 'Right. That answer was true.',
          'companion.gameTool.outcome.wrongJudgement' => 'Not quite.',
          'companion.gameTool.wasTrue' => 'It was true.',
          'companion.gameTool.wasFalse' => 'It was false.',
          'companion.gameTool.yourChoice' => ({required Object option}) => 'Your answer: ${option}',
          'companion.gameTool.correctOption' => ({required Object option}) => 'Correct answer: ${option}',
          'companion.gameTool.points' => ({required Object points}) => '${points} points',
          'companion.gameTool.explanation' => ({required Object text}) => 'Why: ${text}',
          'companion.gameTool.roundDone' => 'Round complete',
          'companion.gameTool.roundSummary' => ({
            required Object total,
            required Object score,
          }) => 'You finished ${total} questions. Your score is ${score}.',
          'companion.gameTool.newRound' => 'New round',
          'companion.gameTool.saveFailed' => 'The round could not be saved.',
          'companion.gameTool.saveRetry' => 'Save again',
          'companion.gameTool.reviewTitle' => 'Round review',
          'companion.gameTool.reviewSummary' => ({required Object score}) => 'Score after this round: ${score}',
          'companion.haunting.meterLabel' => 'Dread',
          'companion.haunting.tierName.serene' => 'Serene',
          'companion.haunting.tierName.uneasy' => 'Uneasy',
          'companion.haunting.tierName.haunted' => 'Haunted',
          'companion.haunting.tierName.possessed' => 'Possessed',
          'companion.haunting.verdict.serene.title' => 'The spirits are at peace',
          'companion.haunting.verdict.serene.body' =>
            'The candles glow and the shadows keep their distance. Whatever lurked here has gone.',
          'companion.haunting.verdict.uneasy.title' => 'Something stirs in the fog',
          'companion.haunting.verdict.uneasy.body' =>
            'The air is still and the candle flickers. The house is not convinced yet.',
          'companion.haunting.verdict.haunted.title' => 'The house is watching',
          'companion.haunting.verdict.haunted.body' =>
            'Cobwebs creep across the walls and eyes gleam in the dark. Every wrong answer feeds it.',
          'companion.haunting.verdict.possessed.title' => 'You are possessed',
          'companion.haunting.verdict.possessed.body' =>
            'The walls bleed and the lights scream. Practise these again to drive it out.',
          'companion.studyContext.using' => ({
            required Object titles,
          }) => 'Using your recent sessions as context: ${titles}',
          'companion.studyContext.none' => 'No context is provided, so the questions may fit less well.',
          'companion.studyContext.hint' => 'They fit better after you complete and process a study session, so the AI knows your level and what you studied.',
          'companion.result.onDevice' => 'Made with On-Device Model',
          'companion.result.cloudModel' => ({required Object model}) => 'Made in the cloud by ${model}',
          'companion.result.cloud' => 'Made with Cloud Model',
          'companion.result.savePending' => 'Saved when you are back online.',
          'companion.saved.title' => 'Saved results',
          'companion.saved.none' => 'Nothing saved yet.',
          'companion.saved.failed' => 'Saved results could not be loaded.',
          'companion.saved.open' => ({required Object input}) => 'Open ${input}',
          'companion.saved.unreadable' => 'This result cannot be shown in this version of the app.',
          'companion.saved.back' => 'Back to the tool',
          'companion.languages.en' => 'English',
          'companion.languages.es' => 'Spanish',
          'companion.languages.fr' => 'French',
          'companion.languages.de' => 'German',
          'companion.languages.it' => 'Italian',
          'companion.languages.pt' => 'Portuguese',
          'companion.languages.ru' => 'Russian',
          'companion.languages.zh' => 'Chinese',
          'companion.languages.ja' => 'Japanese',
          'companion.languages.ko' => 'Korean',
          'companion.languages.ar' => 'Arabic',
          'companion.languages.hi' => 'Hindi',
          'companion.languages.tr' => 'Turkish',
          'companion.languages.sw' => 'Swahili',
          _ => null,
        };
  }
}
