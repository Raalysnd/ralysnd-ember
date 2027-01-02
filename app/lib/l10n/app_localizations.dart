import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_az.dart';
import 'app_localizations_bn.dart';
import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_fa.dart';
import 'app_localizations_fr.dart';
import 'app_localizations_hu.dart';
import 'app_localizations_id.dart';
import 'app_localizations_pt.dart';
import 'app_localizations_ru.dart';
import 'app_localizations_tr.dart';
import 'app_localizations_vi.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ar'),
    Locale('az'),
    Locale('bn'),
    Locale('es'),
    Locale('fa'),
    Locale('fr'),
    Locale('hu'),
    Locale('id'),
    Locale('pt'),
    Locale('ru'),
    Locale('tr'),
    Locale('vi'),
    Locale('zh'),
    Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Ralysnd Ember'**
  String get appTitle;

  /// No description provided for @navOverview.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get navOverview;

  /// No description provided for @navAccounts.
  ///
  /// In en, this message translates to:
  /// **'Accounts'**
  String get navAccounts;

  /// No description provided for @navSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get navSettings;

  /// No description provided for @stateConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get stateConnected;

  /// No description provided for @stateConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting…'**
  String get stateConnecting;

  /// No description provided for @stateWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting'**
  String get stateWaiting;

  /// No description provided for @waitingForAccount.
  ///
  /// In en, this message translates to:
  /// **'Add a Firefox Account on the Accounts page to connect.'**
  String get waitingForAccount;

  /// Home hint while the proxy waits: accounts exist, but every one is turned off.
  ///
  /// In en, this message translates to:
  /// **'All accounts are turned off. Turn one on in Accounts.'**
  String get waitingForEnabledAccount;

  /// No description provided for @stateError.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get stateError;

  /// No description provided for @stateUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get stateUnknown;

  /// No description provided for @restartProxy.
  ///
  /// In en, this message translates to:
  /// **'Restart the proxy'**
  String get restartProxy;

  /// No description provided for @copied.
  ///
  /// In en, this message translates to:
  /// **'Copied {value}'**
  String copied(String value);

  /// No description provided for @activeAccount.
  ///
  /// In en, this message translates to:
  /// **'Active account'**
  String get activeAccount;

  /// No description provided for @noActiveAccount.
  ///
  /// In en, this message translates to:
  /// **'No active account'**
  String get noActiveAccount;

  /// No description provided for @quotaNotRead.
  ///
  /// In en, this message translates to:
  /// **'Quota not read yet'**
  String get quotaNotRead;

  /// No description provided for @unlimited.
  ///
  /// In en, this message translates to:
  /// **'Unlimited'**
  String get unlimited;

  /// No description provided for @usedOf.
  ///
  /// In en, this message translates to:
  /// **'{used} of {limit} used'**
  String usedOf(String used, String limit);

  /// No description provided for @resets.
  ///
  /// In en, this message translates to:
  /// **'resets {date}'**
  String resets(String date);

  /// No description provided for @switchAt.
  ///
  /// In en, this message translates to:
  /// **'Switches account at {percent}%'**
  String switchAt(int percent);

  /// No description provided for @publicIp.
  ///
  /// In en, this message translates to:
  /// **'Public IP'**
  String get publicIp;

  /// No description provided for @testConnection.
  ///
  /// In en, this message translates to:
  /// **'Test connection'**
  String get testConnection;

  /// No description provided for @testing.
  ///
  /// In en, this message translates to:
  /// **'Testing…'**
  String get testing;

  /// No description provided for @testFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get testFailed;

  /// No description provided for @milliseconds.
  ///
  /// In en, this message translates to:
  /// **'{value} ms'**
  String milliseconds(int value);

  /// No description provided for @justNow.
  ///
  /// In en, this message translates to:
  /// **'just now'**
  String get justNow;

  /// No description provided for @minutesAgo.
  ///
  /// In en, this message translates to:
  /// **'{n} min ago'**
  String minutesAgo(int n);

  /// No description provided for @hoursAgo.
  ///
  /// In en, this message translates to:
  /// **'{n} h ago'**
  String hoursAgo(int n);

  /// No description provided for @daysAgo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day ago} other{{count} days ago}}'**
  String daysAgo(int count);

  /// No description provided for @atTime.
  ///
  /// In en, this message translates to:
  /// **'at {time}'**
  String atTime(String time);

  /// No description provided for @accountsGuide.
  ///
  /// In en, this message translates to:
  /// **'Each Firefox Account has {size} of data a month. You can add several: when one runs out, the app moves to the next one by itself.'**
  String accountsGuide(String size);

  /// No description provided for @accountsOrderNote.
  ///
  /// In en, this message translates to:
  /// **'In the order of this list: each up to {percent}%, the last one until its data runs out.'**
  String accountsOrderNote(int percent);

  /// No description provided for @addAccount.
  ///
  /// In en, this message translates to:
  /// **'Add account'**
  String get addAccount;

  /// No description provided for @lowQuotaNotice.
  ///
  /// In en, this message translates to:
  /// **'The current account is running out of data ({left} left). Add another account to get {size} more.'**
  String lowQuotaNotice(String left, String size);

  /// No description provided for @noAccounts.
  ///
  /// In en, this message translates to:
  /// **'No accounts yet'**
  String get noAccounts;

  /// No description provided for @noAccountsHint.
  ///
  /// In en, this message translates to:
  /// **'Add a Firefox Account to connect.'**
  String get noAccountsHint;

  /// No description provided for @createAccountTitle.
  ///
  /// In en, this message translates to:
  /// **'Don\'t have a Firefox Account?'**
  String get createAccountTitle;

  /// No description provided for @createAccountHint.
  ///
  /// In en, this message translates to:
  /// **'Create one for free at accounts.firefox.com, then come back and press Add account.'**
  String get createAccountHint;

  /// No description provided for @moveUp.
  ///
  /// In en, this message translates to:
  /// **'Move up'**
  String get moveUp;

  /// No description provided for @moveDown.
  ///
  /// In en, this message translates to:
  /// **'Move down'**
  String get moveDown;

  /// No description provided for @statusActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get statusActive;

  /// No description provided for @statusReady.
  ///
  /// In en, this message translates to:
  /// **'Ready'**
  String get statusReady;

  /// No description provided for @statusNeedsSignIn.
  ///
  /// In en, this message translates to:
  /// **'Needs sign-in'**
  String get statusNeedsSignIn;

  /// No description provided for @statusReserved.
  ///
  /// In en, this message translates to:
  /// **'Reserved'**
  String get statusReserved;

  /// No description provided for @statusUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get statusUnavailable;

  /// No description provided for @statusUnavailableUntil.
  ///
  /// In en, this message translates to:
  /// **'Unavailable until {date}'**
  String statusUnavailableUntil(String date);

  /// No description provided for @statusDisabled.
  ///
  /// In en, this message translates to:
  /// **'Disabled'**
  String get statusDisabled;

  /// No description provided for @statusEnabled.
  ///
  /// In en, this message translates to:
  /// **'Enabled'**
  String get statusEnabled;

  /// No description provided for @useNow.
  ///
  /// In en, this message translates to:
  /// **'Use now'**
  String get useNow;

  /// No description provided for @signInAgain.
  ///
  /// In en, this message translates to:
  /// **'Sign in again'**
  String get signInAgain;

  /// An account set aside at the switch threshold (percent, the setting) while the next account is used.
  ///
  /// In en, this message translates to:
  /// **'Used {percent}% of its data, so the next account took over.'**
  String reasonQuotaThreshold(int percent);

  /// No description provided for @reasonQuotaExhausted.
  ///
  /// In en, this message translates to:
  /// **'This month\'s data is used up; it is used again after the monthly reset.'**
  String get reasonQuotaExhausted;

  /// No description provided for @reasonSignInRequired.
  ///
  /// In en, this message translates to:
  /// **'Sign in again to use this account.'**
  String get reasonSignInRequired;

  /// No description provided for @reasonSignInConfirm.
  ///
  /// In en, this message translates to:
  /// **'Mozilla asks to confirm the sign-in: press Sign in again (only the code is needed).'**
  String get reasonSignInConfirm;

  /// No description provided for @reasonSignInFailed.
  ///
  /// In en, this message translates to:
  /// **'Automatic sign-in failed ({detail}). Sign in again.'**
  String reasonSignInFailed(String detail);

  /// No description provided for @reasonSignInWait.
  ///
  /// In en, this message translates to:
  /// **'The last automatic sign-in stopped working soon after; the next try is at {time}.'**
  String reasonSignInWait(String time);

  /// No description provided for @reasonSignInRetry.
  ///
  /// In en, this message translates to:
  /// **'Automatic sign-in could not finish ({detail}); trying again at {time}.'**
  String reasonSignInRetry(String detail, String time);

  /// No description provided for @reasonNotEntitled.
  ///
  /// In en, this message translates to:
  /// **'Mozilla refused this account; trying again later.'**
  String get reasonNotEntitled;

  /// No description provided for @more.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get more;

  /// No description provided for @refreshQuota.
  ///
  /// In en, this message translates to:
  /// **'Refresh quota'**
  String get refreshQuota;

  /// No description provided for @remove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get remove;

  /// No description provided for @removeTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove account?'**
  String get removeTitle;

  /// No description provided for @removeBody.
  ///
  /// In en, this message translates to:
  /// **'{name} and its saved sign-in will be removed from this computer. You can add it again later.'**
  String removeBody(String name);

  /// No description provided for @unlimitedQuota.
  ///
  /// In en, this message translates to:
  /// **'Unlimited quota'**
  String get unlimitedQuota;

  /// No description provided for @signInTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signInTitle;

  /// No description provided for @signInIntro.
  ///
  /// In en, this message translates to:
  /// **'Sign in with a Firefox Account.'**
  String get signInIntro;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// No description provided for @emailInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter the account email'**
  String get emailInvalid;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @passwordEmpty.
  ///
  /// In en, this message translates to:
  /// **'Enter the password'**
  String get passwordEmpty;

  /// No description provided for @show.
  ///
  /// In en, this message translates to:
  /// **'Show'**
  String get show;

  /// No description provided for @hide.
  ///
  /// In en, this message translates to:
  /// **'Hide'**
  String get hide;

  /// No description provided for @signIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signIn;

  /// No description provided for @continueLabel.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueLabel;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @tryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get tryAgain;

  /// No description provided for @signingIn.
  ///
  /// In en, this message translates to:
  /// **'Signing in…'**
  String get signingIn;

  /// No description provided for @accountReady.
  ///
  /// In en, this message translates to:
  /// **'Account ready'**
  String get accountReady;

  /// No description provided for @accountReadyHint.
  ///
  /// In en, this message translates to:
  /// **'It joined the end of the account order.'**
  String get accountReadyHint;

  /// No description provided for @captchaLabel.
  ///
  /// In en, this message translates to:
  /// **'Characters in the image'**
  String get captchaLabel;

  /// No description provided for @codeLabel.
  ///
  /// In en, this message translates to:
  /// **'Code'**
  String get codeLabel;

  /// No description provided for @captchaBroken.
  ///
  /// In en, this message translates to:
  /// **'The CAPTCHA image could not be shown.'**
  String get captchaBroken;

  /// No description provided for @stepEmailCode.
  ///
  /// In en, this message translates to:
  /// **'Mozilla emailed a code to {email}. Enter it here.'**
  String stepEmailCode(String email);

  /// No description provided for @stepTotp.
  ///
  /// In en, this message translates to:
  /// **'Enter the code from your authenticator app.'**
  String get stepTotp;

  /// No description provided for @stepUnblockCode.
  ///
  /// In en, this message translates to:
  /// **'Mozilla finds this sign-in unusual and emailed an unblock code to {email}. Enter it here.'**
  String stepUnblockCode(String email);

  /// No description provided for @stepCaptcha.
  ///
  /// In en, this message translates to:
  /// **'Type the characters in the image.'**
  String get stepCaptcha;

  /// No description provided for @stepEmailLink.
  ///
  /// In en, this message translates to:
  /// **'Open the confirmation link Mozilla emailed to {email}. This continues by itself.'**
  String stepEmailLink(String email);

  /// No description provided for @signInFailed.
  ///
  /// In en, this message translates to:
  /// **'The account was not added.'**
  String get signInFailed;

  /// No description provided for @signInCancelled.
  ///
  /// In en, this message translates to:
  /// **'Sign-in cancelled.'**
  String get signInCancelled;

  /// No description provided for @signInNoAccount.
  ///
  /// In en, this message translates to:
  /// **'No Firefox Account exists for this email.'**
  String get signInNoAccount;

  /// No description provided for @signInNoAccountHint.
  ///
  /// In en, this message translates to:
  /// **'Check the email, or create a free Firefox Account with it on Mozilla\'s site, confirm it from your inbox, then add it here.'**
  String get signInNoAccountHint;

  /// No description provided for @createAccountButton.
  ///
  /// In en, this message translates to:
  /// **'Create a Firefox Account'**
  String get createAccountButton;

  /// No description provided for @signInWrongPassword.
  ///
  /// In en, this message translates to:
  /// **'Incorrect password.'**
  String get signInWrongPassword;

  /// Sign-in failed: the Firefox Account was made with Google or Apple sign-in and has no password (FxA errno 210).
  ///
  /// In en, this message translates to:
  /// **'This account has no password: it was made with Google or Apple sign-in. Set a password, then sign in here with it.'**
  String get signInNoPassword;

  /// Button in place of Try again after signInNoPassword; opens Mozilla's page to set a password.
  ///
  /// In en, this message translates to:
  /// **'Set a password'**
  String get setPasswordButton;

  /// No description provided for @signInTooManyAttempts.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Wait a while and try again.'**
  String get signInTooManyAttempts;

  /// No description provided for @signInUnblockRejected.
  ///
  /// In en, this message translates to:
  /// **'The unblock code was not accepted. Use the code from the latest email from Mozilla.'**
  String get signInUnblockRejected;

  /// No description provided for @signInWrongCode.
  ///
  /// In en, this message translates to:
  /// **'Wrong or expired code. Use the code from the latest email from Mozilla; an older code stops working when a new one is sent.'**
  String get signInWrongCode;

  /// No description provided for @signInWrongTotp.
  ///
  /// In en, this message translates to:
  /// **'Wrong code. Enter the code the authenticator app shows now.'**
  String get signInWrongTotp;

  /// No description provided for @signInTooManyCodes.
  ///
  /// In en, this message translates to:
  /// **'Too many wrong codes. Start the sign-in again.'**
  String get signInTooManyCodes;

  /// No description provided for @signInTimedOut.
  ///
  /// In en, this message translates to:
  /// **'The sign-in took too long. Start it again.'**
  String get signInTimedOut;

  /// No description provided for @signInNetwork.
  ///
  /// In en, this message translates to:
  /// **'Mozilla could not be reached. Check your internet and try again.'**
  String get signInNetwork;

  /// No description provided for @coreConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting to the core…'**
  String get coreConnecting;

  /// No description provided for @coreLost.
  ///
  /// In en, this message translates to:
  /// **'Lost the connection to the core. Retrying…'**
  String get coreLost;

  /// No description provided for @cantReachCore.
  ///
  /// In en, this message translates to:
  /// **'Can\'t reach the core'**
  String get cantReachCore;

  /// No description provided for @startingCore.
  ///
  /// In en, this message translates to:
  /// **'Starting the core…'**
  String get startingCore;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @errNoCore.
  ///
  /// In en, this message translates to:
  /// **'The core program was not found next to the app ({path}).'**
  String errNoCore(String path);

  /// No description provided for @errCoreExited.
  ///
  /// In en, this message translates to:
  /// **'The core stopped: {detail}'**
  String errCoreExited(String detail);

  /// No description provided for @errNotAnswering.
  ///
  /// In en, this message translates to:
  /// **'The core is not answering.'**
  String get errNotAnswering;

  /// No description provided for @errRefused.
  ///
  /// In en, this message translates to:
  /// **'The core refused the app; it may belong to another copy.'**
  String get errRefused;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @sectionGeneral.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get sectionGeneral;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @languageSystem.
  ///
  /// In en, this message translates to:
  /// **'System default'**
  String get languageSystem;

  /// No description provided for @theme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get theme;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @closeBehavior.
  ///
  /// In en, this message translates to:
  /// **'When closing the window'**
  String get closeBehavior;

  /// No description provided for @closeAsk.
  ///
  /// In en, this message translates to:
  /// **'Ask every time'**
  String get closeAsk;

  /// No description provided for @closeTray.
  ///
  /// In en, this message translates to:
  /// **'Minimize to the tray'**
  String get closeTray;

  /// No description provided for @closeQuit.
  ///
  /// In en, this message translates to:
  /// **'Quit the app'**
  String get closeQuit;

  /// No description provided for @sectionConnection.
  ///
  /// In en, this message translates to:
  /// **'Connection'**
  String get sectionConnection;

  /// No description provided for @localProxy.
  ///
  /// In en, this message translates to:
  /// **'Local proxy'**
  String get localProxy;

  /// No description provided for @systemProxy.
  ///
  /// In en, this message translates to:
  /// **'System proxy'**
  String get systemProxy;

  /// No description provided for @sectionRouting.
  ///
  /// In en, this message translates to:
  /// **'Routing'**
  String get sectionRouting;

  /// No description provided for @routingDirect.
  ///
  /// In en, this message translates to:
  /// **'Direct connection for local sites'**
  String get routingDirect;

  /// No description provided for @routingDirectHint.
  ///
  /// In en, this message translates to:
  /// **'Sites and IPs of the chosen country skip the VPN: they open faster and save quota.'**
  String get routingDirectHint;

  /// No description provided for @region.
  ///
  /// In en, this message translates to:
  /// **'Country'**
  String get region;

  /// No description provided for @regionIr.
  ///
  /// In en, this message translates to:
  /// **'Iran'**
  String get regionIr;

  /// No description provided for @regionCn.
  ///
  /// In en, this message translates to:
  /// **'China'**
  String get regionCn;

  /// No description provided for @regionRu.
  ///
  /// In en, this message translates to:
  /// **'Russia'**
  String get regionRu;

  /// No description provided for @regionAf.
  ///
  /// In en, this message translates to:
  /// **'Afghanistan'**
  String get regionAf;

  /// No description provided for @regionTr.
  ///
  /// In en, this message translates to:
  /// **'Turkey'**
  String get regionTr;

  /// No description provided for @regionId.
  ///
  /// In en, this message translates to:
  /// **'Indonesia'**
  String get regionId;

  /// No description provided for @regionBr.
  ///
  /// In en, this message translates to:
  /// **'Brazil'**
  String get regionBr;

  /// No description provided for @regionNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get regionNone;

  /// No description provided for @saved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get saved;

  /// No description provided for @dataFolder.
  ///
  /// In en, this message translates to:
  /// **'Data folder'**
  String get dataFolder;

  /// No description provided for @openFolder.
  ///
  /// In en, this message translates to:
  /// **'Open folder'**
  String get openFolder;

  /// No description provided for @unofficialNote.
  ///
  /// In en, this message translates to:
  /// **'Unofficial client. Not affiliated with Mozilla.'**
  String get unofficialNote;

  /// No description provided for @closeTitle.
  ///
  /// In en, this message translates to:
  /// **'Close the window?'**
  String get closeTitle;

  /// No description provided for @closeBody.
  ///
  /// In en, this message translates to:
  /// **'In the tray, the VPN stays connected. Quitting turns it off.'**
  String get closeBody;

  /// No description provided for @rememberChoice.
  ///
  /// In en, this message translates to:
  /// **'Remember my choice'**
  String get rememberChoice;

  /// No description provided for @minimizeToTray.
  ///
  /// In en, this message translates to:
  /// **'Minimize to tray'**
  String get minimizeToTray;

  /// No description provided for @quit.
  ///
  /// In en, this message translates to:
  /// **'Quit'**
  String get quit;

  /// No description provided for @trayOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get trayOpen;

  /// No description provided for @trayQuit.
  ///
  /// In en, this message translates to:
  /// **'Quit'**
  String get trayQuit;

  /// No description provided for @trayProxyOnly.
  ///
  /// In en, this message translates to:
  /// **'Proxy service only'**
  String get trayProxyOnly;

  /// No description provided for @traySetSystemProxy.
  ///
  /// In en, this message translates to:
  /// **'Set system proxy'**
  String get traySetSystemProxy;

  /// No description provided for @errPortInUse.
  ///
  /// In en, this message translates to:
  /// **'Port {port} is used by another program, so the app cannot reach its core.'**
  String errPortInUse(String port);

  /// No description provided for @proxyPortInUse.
  ///
  /// In en, this message translates to:
  /// **'Port {port} is used by another program, so the proxy cannot start.'**
  String proxyPortInUse(String port);

  /// No description provided for @changePort.
  ///
  /// In en, this message translates to:
  /// **'Change port'**
  String get changePort;

  /// No description provided for @portDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose a port'**
  String get portDialogTitle;

  /// No description provided for @portDialogBody.
  ///
  /// In en, this message translates to:
  /// **'Port {port} is taken. A free port is suggested below; you can type another one.'**
  String portDialogBody(String port);

  /// No description provided for @portChangeBody.
  ///
  /// In en, this message translates to:
  /// **'Apps connect to this port. Choose one from 1024 to 65535.'**
  String get portChangeBody;

  /// No description provided for @portLabel.
  ///
  /// In en, this message translates to:
  /// **'Port'**
  String get portLabel;

  /// No description provided for @portInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a port from 1024 to 65535'**
  String get portInvalid;

  /// No description provided for @portBusy.
  ///
  /// In en, this message translates to:
  /// **'This port is in use too'**
  String get portBusy;

  /// No description provided for @portInUse.
  ///
  /// In en, this message translates to:
  /// **'Another program uses this port'**
  String get portInUse;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @proxyPort.
  ///
  /// In en, this message translates to:
  /// **'Proxy port'**
  String get proxyPort;

  /// No description provided for @appPort.
  ///
  /// In en, this message translates to:
  /// **'App port'**
  String get appPort;

  /// No description provided for @welcomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome'**
  String get welcomeTitle;

  /// No description provided for @welcomeBody.
  ///
  /// In en, this message translates to:
  /// **'Choose your language and your country. Sites of your country open directly, without the VPN, which is faster and saves quota.'**
  String get welcomeBody;

  /// No description provided for @start.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get start;

  /// No description provided for @routingSuggestTitle.
  ///
  /// In en, this message translates to:
  /// **'Route {country} directly?'**
  String routingSuggestTitle(String country);

  /// No description provided for @routingSuggestBody.
  ///
  /// In en, this message translates to:
  /// **'Sites and IPs of {country} would open directly, without the VPN. You can change this in Routing.'**
  String routingSuggestBody(String country);

  /// No description provided for @yes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get yes;

  /// No description provided for @notNow.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get notNow;

  /// No description provided for @navServers.
  ///
  /// In en, this message translates to:
  /// **'Servers'**
  String get navServers;

  /// No description provided for @navLogs.
  ///
  /// In en, this message translates to:
  /// **'Logs'**
  String get navLogs;

  /// No description provided for @realDelay.
  ///
  /// In en, this message translates to:
  /// **'Real delay'**
  String get realDelay;

  /// No description provided for @noticePort.
  ///
  /// In en, this message translates to:
  /// **'Mozilla\'s proxy does not connect to port {port}. Only ports 80, 443, 8080 and 8443 go through the VPN.'**
  String noticePort(String port);

  /// No description provided for @noticeCommand.
  ///
  /// In en, this message translates to:
  /// **'An app asked for UDP (games, voice and video calls). Mozilla\'s proxy carries TCP only, so it cannot go through.'**
  String get noticeCommand;

  /// No description provided for @noticeTimes.
  ///
  /// In en, this message translates to:
  /// **'{count} times, last {time}'**
  String noticeTimes(int count, String time);

  /// No description provided for @dismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get dismiss;

  /// No description provided for @modeRecommended.
  ///
  /// In en, this message translates to:
  /// **'Recommended'**
  String get modeRecommended;

  /// No description provided for @modeFastest.
  ///
  /// In en, this message translates to:
  /// **'Fastest'**
  String get modeFastest;

  /// No description provided for @modeRecommendedHint.
  ///
  /// In en, this message translates to:
  /// **'Mozilla picks the location for you.'**
  String get modeRecommendedHint;

  /// No description provided for @modeFastestHint.
  ///
  /// In en, this message translates to:
  /// **'The location with the lowest delay at each connection.'**
  String get modeFastestHint;

  /// No description provided for @testDelay.
  ///
  /// In en, this message translates to:
  /// **'Test real delay'**
  String get testDelay;

  /// No description provided for @testingDelay.
  ///
  /// In en, this message translates to:
  /// **'Testing… this can take a minute'**
  String get testingDelay;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// No description provided for @noAnswer.
  ///
  /// In en, this message translates to:
  /// **'No answer'**
  String get noAnswer;

  /// No description provided for @testedAgo.
  ///
  /// In en, this message translates to:
  /// **'Tested {ago}'**
  String testedAgo(String ago);

  /// No description provided for @delaySummary.
  ///
  /// In en, this message translates to:
  /// **'{answered} of {total} answered'**
  String delaySummary(int answered, int total);

  /// No description provided for @noServers.
  ///
  /// In en, this message translates to:
  /// **'No servers yet. They appear once the core reaches Mozilla.'**
  String get noServers;

  /// No description provided for @levelAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get levelAll;

  /// No description provided for @filter.
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get filter;

  /// No description provided for @follow.
  ///
  /// In en, this message translates to:
  /// **'Auto-scroll'**
  String get follow;

  /// No description provided for @clear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clear;

  /// No description provided for @copyAll.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copyAll;

  /// No description provided for @logsCopied.
  ///
  /// In en, this message translates to:
  /// **'Logs copied'**
  String get logsCopied;

  /// No description provided for @noLogs.
  ///
  /// In en, this message translates to:
  /// **'No log lines yet.'**
  String get noLogs;

  /// No description provided for @sectionAccounts.
  ///
  /// In en, this message translates to:
  /// **'Account switching'**
  String get sectionAccounts;

  /// No description provided for @switchThreshold.
  ///
  /// In en, this message translates to:
  /// **'Switch account at'**
  String get switchThreshold;

  /// No description provided for @switchThresholdHint.
  ///
  /// In en, this message translates to:
  /// **'The next account takes over when this share of the quota is used.'**
  String get switchThresholdHint;

  /// No description provided for @sectionDns.
  ///
  /// In en, this message translates to:
  /// **'DNS'**
  String get sectionDns;

  /// No description provided for @dnsPreset.
  ///
  /// In en, this message translates to:
  /// **'DNS servers'**
  String get dnsPreset;

  /// No description provided for @dnsSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get dnsSystem;

  /// No description provided for @dnsAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto (Cloudflare, Google, Quad9)'**
  String get dnsAuto;

  /// No description provided for @dnsCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get dnsCustom;

  /// No description provided for @dnsCustomHint.
  ///
  /// In en, this message translates to:
  /// **'One per line: https://…/dns-query, tls://…, or an IP address.'**
  String get dnsCustomHint;

  /// No description provided for @dnsFallback.
  ///
  /// In en, this message translates to:
  /// **'Fall back to the system DNS'**
  String get dnsFallback;

  /// No description provided for @testDns.
  ///
  /// In en, this message translates to:
  /// **'Test DNS'**
  String get testDns;

  /// No description provided for @transport.
  ///
  /// In en, this message translates to:
  /// **'Protocol'**
  String get transport;

  /// No description provided for @transportH3.
  ///
  /// In en, this message translates to:
  /// **'HTTP/3 (QUIC)'**
  String get transportH3;

  /// No description provided for @transportH2.
  ///
  /// In en, this message translates to:
  /// **'HTTP/2 (TCP)'**
  String get transportH2;

  /// No description provided for @directRules.
  ///
  /// In en, this message translates to:
  /// **'Direct'**
  String get directRules;

  /// No description provided for @directRulesHint.
  ///
  /// In en, this message translates to:
  /// **'Sites and addresses in this list open without the VPN, straight through your own internet. The chosen country\'s rules are already here: add, change, or remove lines. Choosing another country replaces them with its own.'**
  String get directRulesHint;

  /// No description provided for @restoreRegionRules.
  ///
  /// In en, this message translates to:
  /// **'Restore the region\'s rules'**
  String get restoreRegionRules;

  /// No description provided for @blockRules.
  ///
  /// In en, this message translates to:
  /// **'Block'**
  String get blockRules;

  /// No description provided for @blockRulesHint.
  ///
  /// In en, this message translates to:
  /// **'Sites and addresses in this list do not open at all, neither directly nor through the VPN: for ads, or sites you never want reached.'**
  String get blockRulesHint;

  /// No description provided for @rulesTitle.
  ///
  /// In en, this message translates to:
  /// **'Rules'**
  String get rulesTitle;

  /// No description provided for @ruleSyntaxTitle.
  ///
  /// In en, this message translates to:
  /// **'How to write a rule'**
  String get ruleSyntaxTitle;

  /// No description provided for @resolveDomains.
  ///
  /// In en, this message translates to:
  /// **'Look up names for IP rules'**
  String get resolveDomains;

  /// No description provided for @routingLists.
  ///
  /// In en, this message translates to:
  /// **'Geo files'**
  String get routingLists;

  /// No description provided for @listSource.
  ///
  /// In en, this message translates to:
  /// **'List source'**
  String get listSource;

  /// No description provided for @listSourceCustom.
  ///
  /// In en, this message translates to:
  /// **'Set by hand'**
  String get listSourceCustom;

  /// No description provided for @listsUpdatedAgo.
  ///
  /// In en, this message translates to:
  /// **'Updated {ago}'**
  String listsUpdatedAgo(String ago);

  /// No description provided for @updateLists.
  ///
  /// In en, this message translates to:
  /// **'Update the geo files'**
  String get updateLists;

  /// No description provided for @listsUpdated.
  ///
  /// In en, this message translates to:
  /// **'The geo files were updated.'**
  String get listsUpdated;

  /// No description provided for @testDestination.
  ///
  /// In en, this message translates to:
  /// **'Test a destination'**
  String get testDestination;

  /// No description provided for @destinationHint.
  ///
  /// In en, this message translates to:
  /// **'A name, an address, or a URL'**
  String get destinationHint;

  /// No description provided for @check.
  ///
  /// In en, this message translates to:
  /// **'Check'**
  String get check;

  /// No description provided for @routeDirect.
  ///
  /// In en, this message translates to:
  /// **'Goes directly'**
  String get routeDirect;

  /// No description provided for @routeProxy.
  ///
  /// In en, this message translates to:
  /// **'Goes through the VPN'**
  String get routeProxy;

  /// No description provided for @routeBlock.
  ///
  /// In en, this message translates to:
  /// **'Blocked'**
  String get routeBlock;

  /// No description provided for @ruleMatched.
  ///
  /// In en, this message translates to:
  /// **'Rule: {rule}'**
  String ruleMatched(String rule);

  /// No description provided for @portRefusedNote.
  ///
  /// In en, this message translates to:
  /// **'Mozilla\'s proxy does not connect to this port.'**
  String get portRefusedNote;

  /// No description provided for @sectionAdvanced.
  ///
  /// In en, this message translates to:
  /// **'Advanced'**
  String get sectionAdvanced;

  /// No description provided for @listenAddress.
  ///
  /// In en, this message translates to:
  /// **'Listen on'**
  String get listenAddress;

  /// No description provided for @listenLocal.
  ///
  /// In en, this message translates to:
  /// **'127.0.0.1 · this device only'**
  String get listenLocal;

  /// No description provided for @listenAll.
  ///
  /// In en, this message translates to:
  /// **'0.0.0.0 · all networks (LAN)'**
  String get listenAll;

  /// No description provided for @proxyUsername.
  ///
  /// In en, this message translates to:
  /// **'Proxy username'**
  String get proxyUsername;

  /// No description provided for @proxyPassword.
  ///
  /// In en, this message translates to:
  /// **'Proxy password'**
  String get proxyPassword;

  /// No description provided for @proxyLoginHint.
  ///
  /// In en, this message translates to:
  /// **'Apps must sign in with these. Leave both empty for no login.'**
  String get proxyLoginHint;

  /// No description provided for @loginBothOrNone.
  ///
  /// In en, this message translates to:
  /// **'Fill in both, or leave both empty.'**
  String get loginBothOrNone;

  /// No description provided for @proxyLogin.
  ///
  /// In en, this message translates to:
  /// **'Proxy login'**
  String get proxyLogin;

  /// No description provided for @idleSleep.
  ///
  /// In en, this message translates to:
  /// **'Sleep when idle after'**
  String get idleSleep;

  /// No description provided for @sleepNever.
  ///
  /// In en, this message translates to:
  /// **'Never'**
  String get sleepNever;

  /// No description provided for @sleepMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count} minutes'**
  String sleepMinutes(int count);

  /// No description provided for @sleepHour.
  ///
  /// In en, this message translates to:
  /// **'1 hour'**
  String get sleepHour;

  /// No description provided for @showPublicIp.
  ///
  /// In en, this message translates to:
  /// **'Show the public IP'**
  String get showPublicIp;

  /// No description provided for @speedInNotification.
  ///
  /// In en, this message translates to:
  /// **'Show speed in the notification'**
  String get speedInNotification;

  /// No description provided for @liveTraffic.
  ///
  /// In en, this message translates to:
  /// **'Live traffic'**
  String get liveTraffic;

  /// No description provided for @totalTraffic.
  ///
  /// In en, this message translates to:
  /// **'Total traffic'**
  String get totalTraffic;

  /// No description provided for @verboseLogs.
  ///
  /// In en, this message translates to:
  /// **'Detailed logs'**
  String get verboseLogs;

  /// No description provided for @verboseLogsWarning.
  ///
  /// In en, this message translates to:
  /// **'Detailed logs record every destination you connect to.'**
  String get verboseLogsWarning;

  /// No description provided for @webDashboard.
  ///
  /// In en, this message translates to:
  /// **'Web dashboard'**
  String get webDashboard;

  /// No description provided for @webDashboardOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get webDashboardOpen;

  /// No description provided for @webDashboardHint.
  ///
  /// In en, this message translates to:
  /// **'Advanced settings and more tools'**
  String get webDashboardHint;

  /// No description provided for @numberInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a number from {min} to {max}'**
  String numberInvalid(int min, int max);

  /// No description provided for @notifySwitchedTitle.
  ///
  /// In en, this message translates to:
  /// **'Switched account'**
  String get notifySwitchedTitle;

  /// No description provided for @notifySwitchedBody.
  ///
  /// In en, this message translates to:
  /// **'Now using {name}.'**
  String notifySwitchedBody(String name);

  /// No description provided for @notifySignInTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign-in needed'**
  String get notifySignInTitle;

  /// No description provided for @notifySignInBody.
  ///
  /// In en, this message translates to:
  /// **'An account must be signed in again on the Accounts page.'**
  String get notifySignInBody;

  /// No description provided for @navAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get navAbout;

  /// No description provided for @appVersionLabel.
  ///
  /// In en, this message translates to:
  /// **'App version'**
  String get appVersionLabel;

  /// No description provided for @coreVersionLabel.
  ///
  /// In en, this message translates to:
  /// **'Core version'**
  String get coreVersionLabel;

  /// No description provided for @checkUpdates.
  ///
  /// In en, this message translates to:
  /// **'Check for updates'**
  String get checkUpdates;

  /// No description provided for @checkingUpdates.
  ///
  /// In en, this message translates to:
  /// **'Checking…'**
  String get checkingUpdates;

  /// No description provided for @upToDate.
  ///
  /// In en, this message translates to:
  /// **'You have the latest version.'**
  String get upToDate;

  /// No description provided for @updateAvailable.
  ///
  /// In en, this message translates to:
  /// **'Version {version} is available.'**
  String updateAvailable(String version);

  /// No description provided for @download.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get download;

  /// No description provided for @updateCheckFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not check for updates: {error}'**
  String updateCheckFailed(String error);

  /// No description provided for @updateNow.
  ///
  /// In en, this message translates to:
  /// **'Update'**
  String get updateNow;

  /// No description provided for @updateDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading version {version}…'**
  String updateDownloading(String version);

  /// No description provided for @updateReady.
  ///
  /// In en, this message translates to:
  /// **'Version {version} is ready to install.'**
  String updateReady(String version);

  /// No description provided for @updateInstalling.
  ///
  /// In en, this message translates to:
  /// **'Installing version {version}. The app will close and open again.'**
  String updateInstalling(String version);

  /// No description provided for @updateFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t update to version {version}.'**
  String updateFailed(String version);

  /// No description provided for @updateDone.
  ///
  /// In en, this message translates to:
  /// **'Updated to version {version}.'**
  String updateDone(String version);

  /// No description provided for @updateRolledBack.
  ///
  /// In en, this message translates to:
  /// **'The update to version {version} didn\'t finish, so the app went back to the previous version.'**
  String updateRolledBack(String version);

  /// No description provided for @autoUpdate.
  ///
  /// In en, this message translates to:
  /// **'Update automatically'**
  String get autoUpdate;

  /// No description provided for @autoUpdateHint.
  ///
  /// In en, this message translates to:
  /// **'New versions download in the background and install the next time the app opens.'**
  String get autoUpdateHint;

  /// No description provided for @repoNotSet.
  ///
  /// In en, this message translates to:
  /// **'The GitHub repository is not set yet.'**
  String get repoNotSet;

  /// No description provided for @sourceCode.
  ///
  /// In en, this message translates to:
  /// **'Source code'**
  String get sourceCode;

  /// No description provided for @tapToConnect.
  ///
  /// In en, this message translates to:
  /// **'Click to connect'**
  String get tapToConnect;

  /// No description provided for @tapToDisconnect.
  ///
  /// In en, this message translates to:
  /// **'Click to disconnect'**
  String get tapToDisconnect;

  /// No description provided for @startOnBoot.
  ///
  /// In en, this message translates to:
  /// **'Start on boot'**
  String get startOnBoot;

  /// No description provided for @connectOnStartup.
  ///
  /// In en, this message translates to:
  /// **'Connect on startup'**
  String get connectOnStartup;

  /// No description provided for @proxyServiceActive.
  ///
  /// In en, this message translates to:
  /// **'Proxy service active'**
  String get proxyServiceActive;

  /// No description provided for @stateOff.
  ///
  /// In en, this message translates to:
  /// **'Disconnected'**
  String get stateOff;

  /// No description provided for @tapToConnectPhone.
  ///
  /// In en, this message translates to:
  /// **'Tap to connect'**
  String get tapToConnectPhone;

  /// No description provided for @tapToDisconnectPhone.
  ///
  /// In en, this message translates to:
  /// **'Tap to disconnect'**
  String get tapToDisconnectPhone;

  /// No description provided for @lanAddress.
  ///
  /// In en, this message translates to:
  /// **'LAN {address}'**
  String lanAddress(String address);

  /// No description provided for @recommendedLocation.
  ///
  /// In en, this message translates to:
  /// **'Recommended location'**
  String get recommendedLocation;

  /// No description provided for @dataLeftOf.
  ///
  /// In en, this message translates to:
  /// **'of {limit}'**
  String dataLeftOf(String limit);

  /// No description provided for @homeLocation.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get homeLocation;

  /// No description provided for @connectedTo.
  ///
  /// In en, this message translates to:
  /// **'Connected to'**
  String get connectedTo;

  /// No description provided for @vpnNotAllowed.
  ///
  /// In en, this message translates to:
  /// **'The VPN needs your permission. Tap the button again and allow it.'**
  String get vpnNotAllowed;

  /// No description provided for @dataUsedTitle.
  ///
  /// In en, this message translates to:
  /// **'Data used'**
  String get dataUsedTitle;

  /// No description provided for @bypassApps.
  ///
  /// In en, this message translates to:
  /// **'Per-app proxy'**
  String get bypassApps;

  /// No description provided for @connectRetrying.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t connect. Check your internet.'**
  String get connectRetrying;

  /// No description provided for @failUnreachable.
  ///
  /// In en, this message translates to:
  /// **'Mozilla\'s servers are blocked on this internet. Try another internet connection.'**
  String get failUnreachable;

  /// No description provided for @failRefused.
  ///
  /// In en, this message translates to:
  /// **'Mozilla\'s server refused the connection. Try again in a few minutes.'**
  String get failRefused;

  /// No description provided for @failLocationRefused.
  ///
  /// In en, this message translates to:
  /// **'This country isn\'t open to your account. Choose another country.'**
  String get failLocationRefused;

  /// No description provided for @useRecommendedLocation.
  ///
  /// In en, this message translates to:
  /// **'Use the recommended location'**
  String get useRecommendedLocation;

  /// No description provided for @exitMismatch.
  ///
  /// In en, this message translates to:
  /// **'You chose {chosen}, but your IP is in {exit}.'**
  String exitMismatch(String exit, String chosen);

  /// No description provided for @failSignIn.
  ///
  /// In en, this message translates to:
  /// **'This account\'s sign-in has expired. Sign in again on the Accounts page.'**
  String get failSignIn;

  /// No description provided for @failQuota.
  ///
  /// In en, this message translates to:
  /// **'This month\'s data is used up. Add another account.'**
  String get failQuota;

  /// No description provided for @failNotEntitled.
  ///
  /// In en, this message translates to:
  /// **'Mozilla doesn\'t let this account use the VPN. Add another account.'**
  String get failNotEntitled;

  /// No description provided for @failRegion.
  ///
  /// In en, this message translates to:
  /// **'Mozilla doesn\'t offer its service in your country.'**
  String get failRegion;

  /// No description provided for @failServer.
  ///
  /// In en, this message translates to:
  /// **'Mozilla\'s service has a temporary problem. The app tries again by itself.'**
  String get failServer;

  /// No description provided for @failNoAccount.
  ///
  /// In en, this message translates to:
  /// **'No account is ready. Open the Accounts page.'**
  String get failNoAccount;

  /// No description provided for @failTestSite.
  ///
  /// In en, this message translates to:
  /// **'Connected to the server, but sites don\'t open. Try another country.'**
  String get failTestSite;

  /// No description provided for @failOther.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t connect. Try again.'**
  String get failOther;

  /// No description provided for @failNoInternet.
  ///
  /// In en, this message translates to:
  /// **'No internet. Check Wi-Fi or mobile data.'**
  String get failNoInternet;

  /// The home page while the core waits for a network before connecting (state code waiting_for_network).
  ///
  /// In en, this message translates to:
  /// **'Waiting for an internet connection…'**
  String get waitingForNetwork;

  /// The home page after the proxy failed to start on its port for a reason other than another program holding it, such as a port Windows reserves (state code start_failed), with a Change port button.
  ///
  /// In en, this message translates to:
  /// **'The proxy couldn\'t start on port {port}. Choose another port.'**
  String proxyStartFailed(String port);

  /// No description provided for @connectionSettings.
  ///
  /// In en, this message translates to:
  /// **'Connection settings'**
  String get connectionSettings;

  /// No description provided for @appModeExclude.
  ///
  /// In en, this message translates to:
  /// **'Bypass selected apps'**
  String get appModeExclude;

  /// No description provided for @appModeInclude.
  ///
  /// In en, this message translates to:
  /// **'Proxy selected apps'**
  String get appModeInclude;

  /// No description provided for @appModeExcludeHint.
  ///
  /// In en, this message translates to:
  /// **'Selected apps connect directly, not through the VPN: for example banking apps that refuse foreign addresses.'**
  String get appModeExcludeHint;

  /// No description provided for @appModeIncludeHint.
  ///
  /// In en, this message translates to:
  /// **'Only the selected apps go through the VPN; the others connect directly.'**
  String get appModeIncludeHint;

  /// No description provided for @fromRegionList.
  ///
  /// In en, this message translates to:
  /// **'Suggested: on the {region} list'**
  String fromRegionList(String region);

  /// No description provided for @modeProxy.
  ///
  /// In en, this message translates to:
  /// **'Proxy'**
  String get modeProxy;

  /// No description provided for @connectionMode.
  ///
  /// In en, this message translates to:
  /// **'Connection mode'**
  String get connectionMode;

  /// No description provided for @modeProxyHint.
  ///
  /// In en, this message translates to:
  /// **'Only apps set up to use the proxy go through it.'**
  String get modeProxyHint;

  /// No description provided for @modeSystemProxyHint.
  ///
  /// In en, this message translates to:
  /// **'Windows and most apps go through the proxy.'**
  String get modeSystemProxyHint;

  /// No description provided for @modeSystemProxyHintOther.
  ///
  /// In en, this message translates to:
  /// **'Browsers and most apps go through the proxy.'**
  String get modeSystemProxyHintOther;

  /// No description provided for @suggestedApps.
  ///
  /// In en, this message translates to:
  /// **'Suggested apps'**
  String get suggestedApps;

  /// No description provided for @showSystemApps.
  ///
  /// In en, this message translates to:
  /// **'Show system apps'**
  String get showSystemApps;

  /// No description provided for @suggestedAdded.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{The suggested apps are already selected} =1{1 suggested app selected} other{{count} suggested apps selected}}'**
  String suggestedAdded(int count);

  /// No description provided for @autoSection.
  ///
  /// In en, this message translates to:
  /// **'Automatic'**
  String get autoSection;

  /// No description provided for @locationsSection.
  ///
  /// In en, this message translates to:
  /// **'Locations'**
  String get locationsSection;

  /// No description provided for @dnsSummaryOk.
  ///
  /// In en, this message translates to:
  /// **'Encrypted DNS works'**
  String get dnsSummaryOk;

  /// No description provided for @dnsSummaryFailed.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 name did not resolve} other{{count} names did not resolve}}'**
  String dnsSummaryFailed(int count);

  /// No description provided for @dnsVia.
  ///
  /// In en, this message translates to:
  /// **'via {server}'**
  String dnsVia(String server);

  /// No description provided for @dnsSummaryDiffers.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Your network\'s DNS answered 1 name with a filtering address. This app does not use it for them.} other{Your network\'s DNS answered {count} names with a filtering address. This app does not use it for them.}}'**
  String dnsSummaryDiffers(int count);

  /// No description provided for @dnsAnswer.
  ///
  /// In en, this message translates to:
  /// **'Answer:'**
  String get dnsAnswer;

  /// No description provided for @dnsNetworkAnswer.
  ///
  /// In en, this message translates to:
  /// **'Network DNS:'**
  String get dnsNetworkAnswer;

  /// No description provided for @dnsFiltered.
  ///
  /// In en, this message translates to:
  /// **'filtered'**
  String get dnsFiltered;

  /// No description provided for @rulesSyntaxTitle.
  ///
  /// In en, this message translates to:
  /// **'One rule per line'**
  String get rulesSyntaxTitle;

  /// No description provided for @ruleDomain.
  ///
  /// In en, this message translates to:
  /// **'The site and its subdomains'**
  String get ruleDomain;

  /// No description provided for @ruleFull.
  ///
  /// In en, this message translates to:
  /// **'Exactly this name'**
  String get ruleFull;

  /// No description provided for @ruleKeyword.
  ///
  /// In en, this message translates to:
  /// **'Names that contain the word'**
  String get ruleKeyword;

  /// No description provided for @ruleGeosite.
  ///
  /// In en, this message translates to:
  /// **'Sites of a tag in the geo files'**
  String get ruleGeosite;

  /// No description provided for @ruleGeoip.
  ///
  /// In en, this message translates to:
  /// **'Addresses of a country in the geo files'**
  String get ruleGeoip;

  /// No description provided for @ruleIp.
  ///
  /// In en, this message translates to:
  /// **'An address or a network'**
  String get ruleIp;

  /// Phone connection mode: every app on the phone goes through the VPN.
  ///
  /// In en, this message translates to:
  /// **'VPN'**
  String get modeVpn;

  /// Phone connection mode: no VPN; only apps set up to use the local proxy. Also shown before the proxy address on the home page.
  ///
  /// In en, this message translates to:
  /// **'Proxy only'**
  String get modeProxyOnly;

  /// Shown at once, in red, when the phone has neither Wi-Fi nor mobile data.
  ///
  /// In en, this message translates to:
  /// **'No internet connection. Turn on Wi-Fi or mobile data.'**
  String get noNetwork;

  /// No description provided for @blockAds.
  ///
  /// In en, this message translates to:
  /// **'Block ads'**
  String get blockAds;

  /// The home page when another program (another VPN or proxy) replaced the system proxy the app set (status system_proxy_taken).
  ///
  /// In en, this message translates to:
  /// **'Another program set the system proxy to {address}, so traffic doesn\'t go through the VPN.'**
  String systemProxyTakenBy(String address);

  /// No description provided for @systemProxyTakenOff.
  ///
  /// In en, this message translates to:
  /// **'Another program turned the system proxy off, so traffic doesn\'t go through the VPN.'**
  String get systemProxyTakenOff;

  /// No description provided for @setSystemProxyAgain.
  ///
  /// In en, this message translates to:
  /// **'Set it again'**
  String get setSystemProxyAgain;

  /// The connection mode that sends every app through the VPN with a TUN adapter (system_proxy.mode tun).
  ///
  /// In en, this message translates to:
  /// **'TUN'**
  String get modeTun;

  /// Under the TUN mode on the home page; os is osWindows, osLinux, or osMacos.
  ///
  /// In en, this message translates to:
  /// **'All {os} traffic goes through the VPN.'**
  String modeTunHint(String os);

  /// No description provided for @osWindows.
  ///
  /// In en, this message translates to:
  /// **'Windows'**
  String get osWindows;

  /// No description provided for @osLinux.
  ///
  /// In en, this message translates to:
  /// **'Linux'**
  String get osLinux;

  /// No description provided for @osMacos.
  ///
  /// In en, this message translates to:
  /// **'macOS'**
  String get osMacos;

  /// No description provided for @tunInstallWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for permission to install the TUN service…'**
  String get tunInstallWaiting;

  /// No description provided for @tunInstallCancelled.
  ///
  /// In en, this message translates to:
  /// **'TUN mode needs administrator permission once. It wasn\'t given, so the mode didn\'t change.'**
  String get tunInstallCancelled;

  /// No description provided for @tunInstallFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t install the TUN service: {error}'**
  String tunInstallFailed(String error);

  /// No description provided for @tunStarting.
  ///
  /// In en, this message translates to:
  /// **'Starting TUN mode…'**
  String get tunStarting;

  /// No description provided for @tunFailed.
  ///
  /// In en, this message translates to:
  /// **'TUN mode couldn\'t start. Trying again…'**
  String get tunFailed;

  /// No description provided for @tunLost.
  ///
  /// In en, this message translates to:
  /// **'TUN mode stopped unexpectedly. Trying again…'**
  String get tunLost;

  /// No description provided for @tunNotRunning.
  ///
  /// In en, this message translates to:
  /// **'The TUN service isn\'t running. Trying again…'**
  String get tunNotRunning;

  /// No description provided for @tunMissing.
  ///
  /// In en, this message translates to:
  /// **'The TUN service isn\'t installed.'**
  String get tunMissing;

  /// No description provided for @tunOutdated.
  ///
  /// In en, this message translates to:
  /// **'The TUN service is older than this app. Install it again to use TUN mode.'**
  String get tunOutdated;

  /// No description provided for @tunAppOutdated.
  ///
  /// In en, this message translates to:
  /// **'The TUN service is newer than this app. Update the app to use TUN mode.'**
  String get tunAppOutdated;

  /// No description provided for @tunBusy.
  ///
  /// In en, this message translates to:
  /// **'Another copy of Firefox VPN is using TUN mode.'**
  String get tunBusy;

  /// No description provided for @tunInstall.
  ///
  /// In en, this message translates to:
  /// **'Install'**
  String get tunInstall;

  /// No description provided for @tunInstallAgain.
  ///
  /// In en, this message translates to:
  /// **'Install again'**
  String get tunInstallAgain;

  /// No description provided for @trayTunMode.
  ///
  /// In en, this message translates to:
  /// **'TUN mode (all apps)'**
  String get trayTunMode;

  /// No description provided for @removeTunService.
  ///
  /// In en, this message translates to:
  /// **'Remove the TUN service'**
  String get removeTunService;

  /// No description provided for @removeTunServiceHint.
  ///
  /// In en, this message translates to:
  /// **'Removes the system service that TUN mode uses. Choosing TUN again installs it again.'**
  String get removeTunServiceHint;

  /// No description provided for @tunServiceRemoved.
  ///
  /// In en, this message translates to:
  /// **'The TUN service was removed.'**
  String get tunServiceRemoved;

  /// macOS: the reason its administrator password prompt shows when the app installs the TUN mode's service.
  ///
  /// In en, this message translates to:
  /// **'Firefox VPN wants to install the service for TUN mode.'**
  String get tunInstallPrompt;

  /// macOS: the reason its administrator password prompt shows when the app removes the TUN mode's service while the service does not run.
  ///
  /// In en, this message translates to:
  /// **'Firefox VPN wants to remove the service for TUN mode.'**
  String get tunRemovePrompt;

  /// No description provided for @tunRemoveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t remove the TUN service: {error}'**
  String tunRemoveFailed(String error);

  /// The computer's settings section for TUN mode, after Routing.
  ///
  /// In en, this message translates to:
  /// **'TUN settings'**
  String get sectionTun;

  /// No description provided for @tunPrograms.
  ///
  /// In en, this message translates to:
  /// **'Programs that bypass the VPN'**
  String get tunPrograms;

  /// No description provided for @tunProgramsHint.
  ///
  /// In en, this message translates to:
  /// **'They connect directly, not through Mozilla. Only for programs that work without a VPN.'**
  String get tunProgramsHint;

  /// No description provided for @tunProgramsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No programs yet.'**
  String get tunProgramsEmpty;

  /// No description provided for @addProgram.
  ///
  /// In en, this message translates to:
  /// **'Add program'**
  String get addProgram;

  /// The kind of file the program picker shows (on Windows, .exe files).
  ///
  /// In en, this message translates to:
  /// **'Programs'**
  String get programFiles;

  /// No description provided for @tunProgramAll.
  ///
  /// In en, this message translates to:
  /// **'All traffic'**
  String get tunProgramAll;

  /// No description provided for @tunProgramAllHint.
  ///
  /// In en, this message translates to:
  /// **'The whole program connects directly.'**
  String get tunProgramAllHint;

  /// No description provided for @tunProgramUdp.
  ///
  /// In en, this message translates to:
  /// **'UDP only'**
  String get tunProgramUdp;

  /// No description provided for @tunProgramUdpHint.
  ///
  /// In en, this message translates to:
  /// **'Only its UDP connects directly; the rest goes through the VPN.'**
  String get tunProgramUdpHint;

  /// No description provided for @udpNoticeSetting.
  ///
  /// In en, this message translates to:
  /// **'Notice when UDP is blocked'**
  String get udpNoticeSetting;

  /// A card on the home page in TUN mode when a program's UDP was refused.
  ///
  /// In en, this message translates to:
  /// **'{program} tried to make a call or play online, but in TUN mode that traffic (UDP) can\'t go through the VPN.'**
  String udpNoticeBody(String program);

  /// No description provided for @udpNoticeAction.
  ///
  /// In en, this message translates to:
  /// **'Send its UDP directly'**
  String get udpNoticeAction;

  /// No description provided for @dontShowAgain.
  ///
  /// In en, this message translates to:
  /// **'Don\'t show again'**
  String get dontShowAgain;

  /// No description provided for @udpDirectAdded.
  ///
  /// In en, this message translates to:
  /// **'{program}: its UDP now connects directly.'**
  String udpDirectAdded(String program);

  /// TUN settings, Add program: the first of three ways (then a file, then a name).
  ///
  /// In en, this message translates to:
  /// **'From running programs'**
  String get addRunningProgram;

  /// No description provided for @addProgramFile.
  ///
  /// In en, this message translates to:
  /// **'Choose a file…'**
  String get addProgramFile;

  /// No description provided for @addProgramName.
  ///
  /// In en, this message translates to:
  /// **'Type a name…'**
  String get addProgramName;

  /// No description provided for @programNameHint.
  ///
  /// In en, this message translates to:
  /// **'A program\'s file name, such as steam.exe; * stands for any text (steam* is every Steam program).'**
  String get programNameHint;

  /// No description provided for @runningProgramsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No other programs are running.'**
  String get runningProgramsEmpty;

  /// No description provided for @tabLog.
  ///
  /// In en, this message translates to:
  /// **'Log'**
  String get tabLog;

  /// Logs page: the tab that lists the proxy's connections (GET /api/connections).
  ///
  /// In en, this message translates to:
  /// **'Connections'**
  String get tabConnections;

  /// No description provided for @connectionsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No connections yet.'**
  String get connectionsEmpty;

  /// No description provided for @connectionsOpen.
  ///
  /// In en, this message translates to:
  /// **'{count} open'**
  String connectionsOpen(int count);

  /// No description provided for @connTime.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get connTime;

  /// No description provided for @connRoute.
  ///
  /// In en, this message translates to:
  /// **'Rule'**
  String get connRoute;

  /// No description provided for @connDestination.
  ///
  /// In en, this message translates to:
  /// **'Destination'**
  String get connDestination;

  /// How the client came: SOCKS5, HTTP, or TUN.
  ///
  /// In en, this message translates to:
  /// **'Inbound'**
  String get connInbound;

  /// TCP or UDP.
  ///
  /// In en, this message translates to:
  /// **'Protocol'**
  String get connProtocol;

  /// No description provided for @connColumns.
  ///
  /// In en, this message translates to:
  /// **'Columns'**
  String get connColumns;

  /// No description provided for @connTraffic.
  ///
  /// In en, this message translates to:
  /// **'Traffic'**
  String get connTraffic;

  /// No description provided for @connDuration.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get connDuration;

  /// No description provided for @connRouteVpn.
  ///
  /// In en, this message translates to:
  /// **'Proxy'**
  String get connRouteVpn;

  /// No description provided for @connRouteDirect.
  ///
  /// In en, this message translates to:
  /// **'Direct'**
  String get connRouteDirect;

  /// No description provided for @connRouteBlocked.
  ///
  /// In en, this message translates to:
  /// **'Blocked'**
  String get connRouteBlocked;

  /// Mozilla's proxy connects to ports 80, 443, 8080, and 8443 only.
  ///
  /// In en, this message translates to:
  /// **'Port refused'**
  String get connRoutePort;

  /// No description provided for @connRouteFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get connRouteFailed;

  /// No description provided for @accountsTitle.
  ///
  /// In en, this message translates to:
  /// **'My accounts'**
  String get accountsTitle;

  /// No description provided for @activeBadge.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get activeBadge;

  /// No description provided for @addByPaste.
  ///
  /// In en, this message translates to:
  /// **'Add from clipboard'**
  String get addByPaste;

  /// No description provided for @addByQr.
  ///
  /// In en, this message translates to:
  /// **'Scan QR code'**
  String get addByQr;

  /// No description provided for @addFirefoxAccount.
  ///
  /// In en, this message translates to:
  /// **'Add Firefox account'**
  String get addFirefoxAccount;

  /// No description provided for @addManual.
  ///
  /// In en, this message translates to:
  /// **'Add manually'**
  String get addManual;

  /// No description provided for @addSubscription.
  ///
  /// In en, this message translates to:
  /// **'Add subscription'**
  String get addSubscription;

  /// No description provided for @addressRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter the server address.'**
  String get addressRequired;

  /// No description provided for @allSettings.
  ///
  /// In en, this message translates to:
  /// **'All settings'**
  String get allSettings;

  /// No description provided for @allowInsecure.
  ///
  /// In en, this message translates to:
  /// **'Allow insecure (name check only on Xray; pin for self-signed)'**
  String get allowInsecure;

  /// No description provided for @autoRotation.
  ///
  /// In en, this message translates to:
  /// **'Auto-rotation'**
  String get autoRotation;

  /// No description provided for @backupData.
  ///
  /// In en, this message translates to:
  /// **'Back up V2Ray data'**
  String get backupData;

  /// No description provided for @blockDomains.
  ///
  /// In en, this message translates to:
  /// **'Blocked domains (direct block list)'**
  String get blockDomains;

  /// No description provided for @closeAction.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get closeAction;

  /// No description provided for @connectionSection.
  ///
  /// In en, this message translates to:
  /// **'Connection'**
  String get connectionSection;

  /// No description provided for @copyLink.
  ///
  /// In en, this message translates to:
  /// **'Copy link'**
  String get copyLink;

  /// No description provided for @coreLogs.
  ///
  /// In en, this message translates to:
  /// **'Core logs'**
  String get coreLogs;

  /// No description provided for @customRules.
  ///
  /// In en, this message translates to:
  /// **'Custom routing rules'**
  String get customRules;

  /// No description provided for @daysLeft.
  ///
  /// In en, this message translates to:
  /// **'{days} days left'**
  String daysLeft(String days);

  /// No description provided for @delayTest.
  ///
  /// In en, this message translates to:
  /// **'Real delay test'**
  String get delayTest;

  /// No description provided for @deleteProfile.
  ///
  /// In en, this message translates to:
  /// **'Delete config'**
  String get deleteProfile;

  /// No description provided for @deleteSubscription.
  ///
  /// In en, this message translates to:
  /// **'Delete subscription'**
  String get deleteSubscription;

  /// No description provided for @directDomains.
  ///
  /// In en, this message translates to:
  /// **'Direct domains'**
  String get directDomains;

  /// No description provided for @directIps.
  ///
  /// In en, this message translates to:
  /// **'Direct IPs / CIDR'**
  String get directIps;

  /// No description provided for @dnsSection.
  ///
  /// In en, this message translates to:
  /// **'DNS'**
  String get dnsSection;

  /// No description provided for @doh.
  ///
  /// In en, this message translates to:
  /// **'Encrypted DNS (DoH)'**
  String get doh;

  /// No description provided for @dohSub.
  ///
  /// In en, this message translates to:
  /// **'Name lookups go over HTTPS through the tunnel'**
  String get dohSub;

  /// No description provided for @domainStrategy.
  ///
  /// In en, this message translates to:
  /// **'Domain strategy'**
  String get domainStrategy;

  /// No description provided for @duplicate.
  ///
  /// In en, this message translates to:
  /// **'Duplicate'**
  String get duplicate;

  /// No description provided for @editProfile.
  ///
  /// In en, this message translates to:
  /// **'Edit config'**
  String get editProfile;

  /// No description provided for @enableUdp.
  ///
  /// In en, this message translates to:
  /// **'UDP relay'**
  String get enableUdp;

  /// No description provided for @fakeDns.
  ///
  /// In en, this message translates to:
  /// **'FakeDNS'**
  String get fakeDns;

  /// No description provided for @fieldAddress.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get fieldAddress;

  /// No description provided for @fieldCongestion.
  ///
  /// In en, this message translates to:
  /// **'Congestion control'**
  String get fieldCongestion;

  /// No description provided for @fieldDownMbps.
  ///
  /// In en, this message translates to:
  /// **'Downlink (Mbps)'**
  String get fieldDownMbps;

  /// No description provided for @fieldHeaderType.
  ///
  /// In en, this message translates to:
  /// **'Header type'**
  String get fieldHeaderType;

  /// No description provided for @fieldKeepAlive.
  ///
  /// In en, this message translates to:
  /// **'Persistent keep-alive'**
  String get fieldKeepAlive;

  /// No description provided for @fieldLocalAddress.
  ///
  /// In en, this message translates to:
  /// **'Local address (e.g. 172.16.0.2/32)'**
  String get fieldLocalAddress;

  /// No description provided for @fieldMethod.
  ///
  /// In en, this message translates to:
  /// **'Encryption method'**
  String get fieldMethod;

  /// No description provided for @fieldMode.
  ///
  /// In en, this message translates to:
  /// **'Mode'**
  String get fieldMode;

  /// No description provided for @fieldName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get fieldName;

  /// No description provided for @fieldNetwork.
  ///
  /// In en, this message translates to:
  /// **'Transport'**
  String get fieldNetwork;

  /// No description provided for @fieldObfsPassword.
  ///
  /// In en, this message translates to:
  /// **'Obfs password'**
  String get fieldObfsPassword;

  /// No description provided for @fieldPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get fieldPassword;

  /// No description provided for @fieldPath.
  ///
  /// In en, this message translates to:
  /// **'Path'**
  String get fieldPath;

  /// No description provided for @fieldPeerPublicKey.
  ///
  /// In en, this message translates to:
  /// **'Peer public key'**
  String get fieldPeerPublicKey;

  /// No description provided for @fieldPlugin.
  ///
  /// In en, this message translates to:
  /// **'Plugin'**
  String get fieldPlugin;

  /// No description provided for @fieldPort.
  ///
  /// In en, this message translates to:
  /// **'Port'**
  String get fieldPort;

  /// No description provided for @fieldPreSharedKey.
  ///
  /// In en, this message translates to:
  /// **'Pre-shared key (optional)'**
  String get fieldPreSharedKey;

  /// No description provided for @fieldProtocol.
  ///
  /// In en, this message translates to:
  /// **'Protocol'**
  String get fieldProtocol;

  /// No description provided for @fieldPublicKey.
  ///
  /// In en, this message translates to:
  /// **'Public key (pbk)'**
  String get fieldPublicKey;

  /// No description provided for @fieldReserved.
  ///
  /// In en, this message translates to:
  /// **'Reserved (e.g. 0,0,0)'**
  String get fieldReserved;

  /// No description provided for @fieldSecretKey.
  ///
  /// In en, this message translates to:
  /// **'Private key'**
  String get fieldSecretKey;

  /// No description provided for @fieldSecurity.
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get fieldSecurity;

  /// No description provided for @fieldSeed.
  ///
  /// In en, this message translates to:
  /// **'Seed'**
  String get fieldSeed;

  /// No description provided for @fieldShortId.
  ///
  /// In en, this message translates to:
  /// **'Short ID (sid)'**
  String get fieldShortId;

  /// No description provided for @fieldUdpRelayMode.
  ///
  /// In en, this message translates to:
  /// **'UDP relay mode'**
  String get fieldUdpRelayMode;

  /// No description provided for @fieldUpMbps.
  ///
  /// In en, this message translates to:
  /// **'Uplink (Mbps)'**
  String get fieldUpMbps;

  /// No description provided for @filterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filterAll;

  /// No description provided for @fragment.
  ///
  /// In en, this message translates to:
  /// **'TLS fragmenting'**
  String get fragment;

  /// No description provided for @fragmentSub.
  ///
  /// In en, this message translates to:
  /// **'Splits the first TLS packet to slip past filters'**
  String get fragmentSub;

  /// No description provided for @generalSection.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get generalSection;

  /// No description provided for @httpPort.
  ///
  /// In en, this message translates to:
  /// **'Local HTTP port'**
  String get httpPort;

  /// No description provided for @importAction.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get importAction;

  /// No description provided for @importedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} configs added'**
  String importedCount(int count);

  /// No description provided for @ipv6Route.
  ///
  /// In en, this message translates to:
  /// **'IPv6 route'**
  String get ipv6Route;

  /// No description provided for @languageRow.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get languageRow;

  /// No description provided for @licenseNote.
  ///
  /// In en, this message translates to:
  /// **'Open source under GPLv3. Source: patterniha. The Xray engine is Xray-core (MPL-2.0) with a tun2socks bridge.'**
  String get licenseNote;

  /// No description provided for @linkCopied.
  ///
  /// In en, this message translates to:
  /// **'Link copied'**
  String get linkCopied;

  /// No description provided for @localDns.
  ///
  /// In en, this message translates to:
  /// **'Local DNS (for the VPN interface)'**
  String get localDns;

  /// No description provided for @modeMozilla.
  ///
  /// In en, this message translates to:
  /// **'Mozilla'**
  String get modeMozilla;

  /// No description provided for @msUnit.
  ///
  /// In en, this message translates to:
  /// **'ms'**
  String get msUnit;

  /// No description provided for @mux.
  ///
  /// In en, this message translates to:
  /// **'Mux'**
  String get mux;

  /// No description provided for @muxSub.
  ///
  /// In en, this message translates to:
  /// **'Multiplexes VLESS and VMess connections over one tunnel'**
  String get muxSub;

  /// No description provided for @noAccountsYet.
  ///
  /// In en, this message translates to:
  /// **'No accounts yet'**
  String get noAccountsYet;

  /// No description provided for @noProfileSelected.
  ///
  /// In en, this message translates to:
  /// **'Choose a config first'**
  String get noProfileSelected;

  /// No description provided for @noProfilesYet.
  ///
  /// In en, this message translates to:
  /// **'No configs yet. Paste links, scan a QR code or add a subscription.'**
  String get noProfilesYet;

  /// No description provided for @noServersFound.
  ///
  /// In en, this message translates to:
  /// **'No servers found'**
  String get noServersFound;

  /// No description provided for @noSubscriptionsYet.
  ///
  /// In en, this message translates to:
  /// **'No subscriptions yet'**
  String get noSubscriptionsYet;

  /// No description provided for @noUsageInfo.
  ///
  /// In en, this message translates to:
  /// **'No usage reported by this subscription'**
  String get noUsageInfo;

  /// No description provided for @nothingImported.
  ///
  /// In en, this message translates to:
  /// **'Nothing could be imported'**
  String get nothingImported;

  /// No description provided for @optimalChip.
  ///
  /// In en, this message translates to:
  /// **'Optimal'**
  String get optimalChip;

  /// No description provided for @pasteHint.
  ///
  /// In en, this message translates to:
  /// **'One or more share links (vless, vmess, trojan, ss, wireguard, hysteria2, tuic), an ember:// link, a subscription link (https://…), a SIP008 or sing-box JSON document, or a whole subscription body.'**
  String get pasteHint;

  /// No description provided for @perAppProxy.
  ///
  /// In en, this message translates to:
  /// **'Per-app routing'**
  String get perAppProxy;

  /// No description provided for @pingLabel.
  ///
  /// In en, this message translates to:
  /// **'Ping'**
  String get pingLabel;

  /// No description provided for @manualConfigsGroup.
  ///
  /// In en, this message translates to:
  /// **'Manual configs'**
  String get manualConfigsGroup;

  /// No description provided for @bestPingResult.
  ///
  /// In en, this message translates to:
  /// **'Best: {name} · {ms} ms'**
  String bestPingResult(String name, int ms);

  /// No description provided for @lastPingLabel.
  ///
  /// In en, this message translates to:
  /// **'Last ping: {when}'**
  String lastPingLabel(String when);

  /// No description provided for @notTestedYet.
  ///
  /// In en, this message translates to:
  /// **'Not tested yet'**
  String get notTestedYet;

  /// No description provided for @tabSummary.
  ///
  /// In en, this message translates to:
  /// **'{subs} subscriptions · {servers} servers'**
  String tabSummary(int subs, int servers);

  /// No description provided for @presetBypassIran.
  ///
  /// In en, this message translates to:
  /// **'Bypass Iran'**
  String get presetBypassIran;

  /// No description provided for @presetBypassLan.
  ///
  /// In en, this message translates to:
  /// **'Bypass LAN'**
  String get presetBypassLan;

  /// No description provided for @presetDirectAll.
  ///
  /// In en, this message translates to:
  /// **'All direct'**
  String get presetDirectAll;

  /// No description provided for @presetGlobal.
  ///
  /// In en, this message translates to:
  /// **'Global'**
  String get presetGlobal;

  /// No description provided for @profilesCount.
  ///
  /// In en, this message translates to:
  /// **'{count} configs'**
  String profilesCount(String count);

  /// No description provided for @proxyDomains.
  ///
  /// In en, this message translates to:
  /// **'Proxied domains'**
  String get proxyDomains;

  /// No description provided for @remainingGb.
  ///
  /// In en, this message translates to:
  /// **'{gb} GB remaining'**
  String remainingGb(String gb);

  /// No description provided for @remoteDns.
  ///
  /// In en, this message translates to:
  /// **'Remote DNS'**
  String get remoteDns;

  /// No description provided for @removeAccount.
  ///
  /// In en, this message translates to:
  /// **'Remove account'**
  String get removeAccount;

  /// No description provided for @restoreData.
  ///
  /// In en, this message translates to:
  /// **'Restore V2Ray data'**
  String get restoreData;

  /// No description provided for @restoreFailed.
  ///
  /// In en, this message translates to:
  /// **'That backup could not be restored'**
  String get restoreFailed;

  /// No description provided for @restoreOk.
  ///
  /// In en, this message translates to:
  /// **'Data restored'**
  String get restoreOk;

  /// No description provided for @routingPreset.
  ///
  /// In en, this message translates to:
  /// **'Routing preset'**
  String get routingPreset;

  /// No description provided for @saveAction.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get saveAction;

  /// No description provided for @savedNote.
  ///
  /// In en, this message translates to:
  /// **'Saved — applies to the next connection'**
  String get savedNote;

  /// No description provided for @searchConfig.
  ///
  /// In en, this message translates to:
  /// **'Search configs...'**
  String get searchConfig;

  /// No description provided for @searchCountry.
  ///
  /// In en, this message translates to:
  /// **'Search country...'**
  String get searchCountry;

  /// No description provided for @sectionBasic.
  ///
  /// In en, this message translates to:
  /// **'Server'**
  String get sectionBasic;

  /// No description provided for @sectionSecurity.
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get sectionSecurity;

  /// No description provided for @sectionTransport.
  ///
  /// In en, this message translates to:
  /// **'Transport'**
  String get sectionTransport;

  /// No description provided for @shareQr.
  ///
  /// In en, this message translates to:
  /// **'Show QR code'**
  String get shareQr;

  /// No description provided for @shareQrHint.
  ///
  /// In en, this message translates to:
  /// **'Scan this code in another app to import the config'**
  String get shareQrHint;

  /// No description provided for @signInNeeded.
  ///
  /// In en, this message translates to:
  /// **'Sign-in needed'**
  String get signInNeeded;

  /// No description provided for @smartPick.
  ///
  /// In en, this message translates to:
  /// **'Smart pick • fastest server'**
  String get smartPick;

  /// No description provided for @smartRouting.
  ///
  /// In en, this message translates to:
  /// **'Smart routing'**
  String get smartRouting;

  /// No description provided for @smartRoutingSub.
  ///
  /// In en, this message translates to:
  /// **'Regional sites go direct; when on, it saves quota'**
  String get smartRoutingSub;

  /// No description provided for @smartIranTitle.
  ///
  /// In en, this message translates to:
  /// **'Smart Iran Routing'**
  String get smartIranTitle;

  /// No description provided for @smartIranSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Iranian apps and sites go direct on covered methods'**
  String get smartIranSubtitle;

  /// No description provided for @smartIranExplain.
  ///
  /// In en, this message translates to:
  /// **'Coverage depends on the connection method. On V2Ray (including RegionHop, DNSTT and OLCRTC transports): (1) Iranian apps such as banks, Snapp, Divar, Bale and Rubika stay entirely outside the VPN; (2) Iran\'s IP ranges leave the tunnel; and (3) .ir domains and tens of thousands of other Iranian sites open directly. On the L3 bridge (only when the L3 bridge setting is on, for WireGuard/Tailscale profiles): (1) plus .ir domains only — no Iran IP ranges and no wider site list. On Mozilla, WARP and MASQUE, only (1) applies. Lantern, OpenVPN, Psiphon, URnetwork and standalone WireGuard are not covered. Applies from the next connect after you turn it on.'**
  String get smartIranExplain;

  /// No description provided for @smartIranLists.
  ///
  /// In en, this message translates to:
  /// **'Lists'**
  String get smartIranLists;

  /// No description provided for @smartIranIpRanges.
  ///
  /// In en, this message translates to:
  /// **'Iran\'s IP ranges (V2Ray only)'**
  String get smartIranIpRanges;

  /// No description provided for @smartIranDomains.
  ///
  /// In en, this message translates to:
  /// **'Iranian domains'**
  String get smartIranDomains;

  /// No description provided for @smartIranDomainsValue.
  ///
  /// In en, this message translates to:
  /// **'V2Ray: all .ir + ~57,000 sites · bridge: .ir only'**
  String get smartIranDomainsValue;

  /// No description provided for @smartIranListsNote.
  ///
  /// In en, this message translates to:
  /// **'Source: Chocolate4U/Iran-v2ray-rules, rebuilt daily. This build ships the lists from the build day; automatic refresh comes in a later build.'**
  String get smartIranListsNote;

  /// No description provided for @smartIranAppsOutside.
  ///
  /// In en, this message translates to:
  /// **'Apps that stay outside on covered methods'**
  String get smartIranAppsOutside;

  /// No description provided for @smartIranNoIranianApp.
  ///
  /// In en, this message translates to:
  /// **'No Iranian app found'**
  String get smartIranNoIranianApp;

  /// No description provided for @smartIranShowAll.
  ///
  /// In en, this message translates to:
  /// **'Show every app to add'**
  String get smartIranShowAll;

  /// No description provided for @smartIranIranianOnly.
  ///
  /// In en, this message translates to:
  /// **'Iranian apps only'**
  String get smartIranIranianOnly;

  /// No description provided for @smartIranSuggested.
  ///
  /// In en, this message translates to:
  /// **'Suggested'**
  String get smartIranSuggested;

  /// No description provided for @smartIranAppsNote.
  ///
  /// In en, this message translates to:
  /// **'On covered methods, Iranian apps are found automatically; you can switch any off or add another.'**
  String get smartIranAppsNote;

  /// No description provided for @smartIranNoApps.
  ///
  /// In en, this message translates to:
  /// **'Could not list installed apps.'**
  String get smartIranNoApps;

  /// No description provided for @smartIranIpRangesValue.
  ///
  /// In en, this message translates to:
  /// **'IPv4: {ipv4} · IPv6: {ipv6}'**
  String smartIranIpRangesValue(String ipv4, String ipv6);

  /// No description provided for @smartIranOutsideCount.
  ///
  /// In en, this message translates to:
  /// **'{count} app(s) will stay outside the VPN on covered methods once this is active.'**
  String smartIranOutsideCount(String count);

  /// No description provided for @sniffing.
  ///
  /// In en, this message translates to:
  /// **'Sniffing'**
  String get sniffing;

  /// No description provided for @socksPort.
  ///
  /// In en, this message translates to:
  /// **'Local SOCKS port'**
  String get socksPort;

  /// No description provided for @sortByDelay.
  ///
  /// In en, this message translates to:
  /// **'Sort by delay'**
  String get sortByDelay;

  /// No description provided for @sortByName.
  ///
  /// In en, this message translates to:
  /// **'Sort by name'**
  String get sortByName;

  /// No description provided for @speedTest.
  ///
  /// In en, this message translates to:
  /// **'Speed test'**
  String get speedTest;

  /// No description provided for @startFailed.
  ///
  /// In en, this message translates to:
  /// **'The tunnel did not start — check the core logs'**
  String get startFailed;

  /// No description provided for @statusConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get statusConnected;

  /// No description provided for @statusDisconnected.
  ///
  /// In en, this message translates to:
  /// **'Disconnected'**
  String get statusDisconnected;

  /// No description provided for @subAdded.
  ///
  /// In en, this message translates to:
  /// **'Subscription added'**
  String get subAdded;

  /// No description provided for @subAutoUpdate.
  ///
  /// In en, this message translates to:
  /// **'Auto-update'**
  String get subAutoUpdate;

  /// No description provided for @subNameHint.
  ///
  /// In en, this message translates to:
  /// **'Name (optional)'**
  String get subNameHint;

  /// No description provided for @subUsedOf.
  ///
  /// In en, this message translates to:
  /// **'{used} of {total} GB used'**
  String subUsedOf(String used, String total);

  /// No description provided for @subscriptionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Subscriptions'**
  String get subscriptionsTitle;

  /// No description provided for @unsupportedProtocol.
  ///
  /// In en, this message translates to:
  /// **'Core does not support this protocol'**
  String get unsupportedProtocol;

  /// No description provided for @updateAll.
  ///
  /// In en, this message translates to:
  /// **'Update all'**
  String get updateAll;

  /// No description provided for @updateOnLaunch.
  ///
  /// In en, this message translates to:
  /// **'Update on launch when stale'**
  String get updateOnLaunch;

  /// No description provided for @usedPercent.
  ///
  /// In en, this message translates to:
  /// **'{percent}٪ used'**
  String usedPercent(String percent);

  /// No description provided for @versionRow.
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get versionRow;

  /// No description provided for @working.
  ///
  /// In en, this message translates to:
  /// **'Working…'**
  String get working;

  /// No description provided for @subUpdateFailed.
  ///
  /// In en, this message translates to:
  /// **'Update failed'**
  String get subUpdateFailed;

  /// No description provided for @updateSubscriptions.
  ///
  /// In en, this message translates to:
  /// **'Update subscriptions'**
  String get updateSubscriptions;

  /// No description provided for @updateThisSubscription.
  ///
  /// In en, this message translates to:
  /// **'Update this subscription'**
  String get updateThisSubscription;

  /// No description provided for @manageSubscriptions.
  ///
  /// In en, this message translates to:
  /// **'Manage subscriptions'**
  String get manageSubscriptions;

  /// No description provided for @subNotUpdatedYet.
  ///
  /// In en, this message translates to:
  /// **'Not updated yet'**
  String get subNotUpdatedYet;

  /// No description provided for @subUpdateFailedAttempts.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Update failed (1 attempt)} other{Update failed ({count} attempts)}}'**
  String subUpdateFailedAttempts(int count);

  /// No description provided for @infoRow.
  ///
  /// In en, this message translates to:
  /// **'Info'**
  String get infoRow;

  /// No description provided for @connectAction.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get connectAction;

  /// No description provided for @resetStats.
  ///
  /// In en, this message translates to:
  /// **'Reset statistics'**
  String get resetStats;

  /// No description provided for @psiphonRegionAuto.
  ///
  /// In en, this message translates to:
  /// **'Automatic'**
  String get psiphonRegionAuto;

  /// No description provided for @psiphonExitRegion.
  ///
  /// In en, this message translates to:
  /// **'Exit region'**
  String get psiphonExitRegion;

  /// No description provided for @psiphonLocalProxies.
  ///
  /// In en, this message translates to:
  /// **'Local proxies'**
  String get psiphonLocalProxies;

  /// No description provided for @psiphonVpnMode.
  ///
  /// In en, this message translates to:
  /// **'VPN'**
  String get psiphonVpnMode;

  /// No description provided for @psiphonProxyOnly.
  ///
  /// In en, this message translates to:
  /// **'Proxy only'**
  String get psiphonProxyOnly;

  /// No description provided for @psiphonConnectionMode.
  ///
  /// In en, this message translates to:
  /// **'Connection mode'**
  String get psiphonConnectionMode;

  /// No description provided for @psiphonNextConnectHint.
  ///
  /// In en, this message translates to:
  /// **'Changes apply the next time you connect.'**
  String get psiphonNextConnectHint;

  /// No description provided for @psiphonUpstreamProxy.
  ///
  /// In en, this message translates to:
  /// **'Upstream proxy'**
  String get psiphonUpstreamProxy;

  /// No description provided for @psiphonUpstreamHint.
  ///
  /// In en, this message translates to:
  /// **'Psiphon connects through this proxy first (optional). A URL like http://user:pass@host:port or socks5://host:port.'**
  String get psiphonUpstreamHint;

  /// No description provided for @psiphonTransports.
  ///
  /// In en, this message translates to:
  /// **'Transports'**
  String get psiphonTransports;

  /// No description provided for @psiphonTransportsAuto.
  ///
  /// In en, this message translates to:
  /// **'Automatic'**
  String get psiphonTransportsAuto;

  /// No description provided for @psiphonNoAccount.
  ///
  /// In en, this message translates to:
  /// **'No account needed — Psiphon is free and anonymous.'**
  String get psiphonNoAccount;

  /// No description provided for @psiphonLogs.
  ///
  /// In en, this message translates to:
  /// **'Psiphon logs'**
  String get psiphonLogs;

  /// No description provided for @emberBuiltBy.
  ///
  /// In en, this message translates to:
  /// **'Built by Ralysnd'**
  String get emberBuiltBy;

  /// No description provided for @emberCheck.
  ///
  /// In en, this message translates to:
  /// **'Check'**
  String get emberCheck;

  /// No description provided for @emberInfoCheckUpdates.
  ///
  /// In en, this message translates to:
  /// **'Check for updates'**
  String get emberInfoCheckUpdates;

  /// No description provided for @emberInfoLatestBuild.
  ///
  /// In en, this message translates to:
  /// **'You are on the latest build'**
  String get emberInfoLatestBuild;

  /// No description provided for @emberInfoLicenses.
  ///
  /// In en, this message translates to:
  /// **'Open Source Licenses'**
  String get emberInfoLicenses;

  /// No description provided for @emberInfoSourceGithub.
  ///
  /// In en, this message translates to:
  /// **'Source on GitHub — {githubRepo}'**
  String emberInfoSourceGithub(String githubRepo);

  /// No description provided for @emberInfoUpdateAvailable.
  ///
  /// In en, this message translates to:
  /// **'Build {latDigits} is available'**
  String emberInfoUpdateAvailable(String latDigits);

  /// No description provided for @emberInfoVersionBuild.
  ///
  /// In en, this message translates to:
  /// **'{versionRow} {latDigits} • Build {latDigits2}'**
  String emberInfoVersionBuild(
    String versionRow,
    String latDigits,
    String latDigits2,
  );

  /// No description provided for @emberView.
  ///
  /// In en, this message translates to:
  /// **'View'**
  String get emberView;

  /// No description provided for @emberHome100.
  ///
  /// In en, this message translates to:
  /// **'{value} · {latDigits}/100'**
  String emberHome100(String value, String latDigits);

  /// No description provided for @emberHomeAConnectionFailedRun.
  ///
  /// In en, this message translates to:
  /// **'A connection failed. Run the DPI Strategy Lab to test which strategy carries traffic on this network.'**
  String get emberHomeAConnectionFailedRun;

  /// No description provided for @emberHomeAmneziawgHandshakeSAgo.
  ///
  /// In en, this message translates to:
  /// **'AmneziaWG · handshake {latDigits}s ago'**
  String emberHomeAmneziawgHandshakeSAgo(String latDigits);

  /// No description provided for @emberHomeAmneziawgWaitingForHandshake.
  ///
  /// In en, this message translates to:
  /// **'AmneziaWG · waiting for handshake…'**
  String get emberHomeAmneziawgWaitingForHandshake;

  /// No description provided for @emberHomeCheckAgain.
  ///
  /// In en, this message translates to:
  /// **'Check again'**
  String get emberHomeCheckAgain;

  /// No description provided for @emberHomeCheckExitIpQuality.
  ///
  /// In en, this message translates to:
  /// **'Check exit-IP quality'**
  String get emberHomeCheckExitIpQuality;

  /// No description provided for @emberHomeChecksTheSelectedServer.
  ///
  /// In en, this message translates to:
  /// **'Checks the selected server stage by stage and says what it finds, in plain language.'**
  String get emberHomeChecksTheSelectedServer;

  /// No description provided for @emberHomeCloudflareRefusedTheSaved.
  ///
  /// In en, this message translates to:
  /// **'Cloudflare refused the saved WARP identity.'**
  String get emberHomeCloudflareRefusedTheSaved;

  /// No description provided for @emberHomeConnect.
  ///
  /// In en, this message translates to:
  /// **'CONNECT'**
  String get emberHomeConnect;

  /// No description provided for @emberHomeConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get emberHomeConnected;

  /// No description provided for @emberHomeConnectedTheRunningConfig.
  ///
  /// In en, this message translates to:
  /// **'Connected — the running config is not in the list'**
  String get emberHomeConnectedTheRunningConfig;

  /// No description provided for @emberHomeConnectedThisSessionRuns.
  ///
  /// In en, this message translates to:
  /// **'Connected — this session runs over WARP.'**
  String get emberHomeConnectedThisSessionRuns;

  /// No description provided for @emberHomeConnecting.
  ///
  /// In en, this message translates to:
  /// **'CONNECTING'**
  String get emberHomeConnecting;

  /// No description provided for @emberHomeConnectionCheck.
  ///
  /// In en, this message translates to:
  /// **'Connection check'**
  String get emberHomeConnectionCheck;

  /// No description provided for @emberHomeCoreRestartedThisSession.
  ///
  /// In en, this message translates to:
  /// **'Core restarted {latDigits}× this session'**
  String emberHomeCoreRestartedThisSession(String latDigits);

  /// No description provided for @emberHomeCouldNotCheckThe.
  ///
  /// In en, this message translates to:
  /// **'Could not check the exit IP — the lookup service did not answer.'**
  String get emberHomeCouldNotCheckThe;

  /// No description provided for @emberHomeDatacenterIp.
  ///
  /// In en, this message translates to:
  /// **'Datacenter IP'**
  String get emberHomeDatacenterIp;

  /// No description provided for @emberHomeDelayMs.
  ///
  /// In en, this message translates to:
  /// **'Delay {latDigits} ms'**
  String emberHomeDelayMs(String latDigits);

  /// No description provided for @emberHomeDisconnected.
  ///
  /// In en, this message translates to:
  /// **'Disconnected'**
  String get emberHomeDisconnected;

  /// No description provided for @emberHomeDnsttSettings.
  ///
  /// In en, this message translates to:
  /// **'DNSTT settings'**
  String get emberHomeDnsttSettings;

  /// No description provided for @emberHomeEmberwarp.
  ///
  /// In en, this message translates to:
  /// **'EmberWarp'**
  String get emberHomeEmberwarp;

  /// No description provided for @emberHomeExitAnswering.
  ///
  /// In en, this message translates to:
  /// **'Exit answering'**
  String get emberHomeExitAnswering;

  /// No description provided for @emberHomeExitLeg.
  ///
  /// In en, this message translates to:
  /// **'Exit leg'**
  String get emberHomeExitLeg;

  /// No description provided for @emberHomeExitNotVerifiedYet.
  ///
  /// In en, this message translates to:
  /// **'Exit not verified yet'**
  String get emberHomeExitNotVerifiedYet;

  /// No description provided for @emberHomeFailed.
  ///
  /// In en, this message translates to:
  /// **'{pingLabel}: Failed'**
  String emberHomeFailed(String pingLabel);

  /// No description provided for @emberHomeGbLeft.
  ///
  /// In en, this message translates to:
  /// **'{fmtGigabytes} / {fmtGigabytes2} GB LEFT'**
  String emberHomeGbLeft(String fmtGigabytes, String fmtGigabytes2);

  /// No description provided for @emberHomeKnownProxy.
  ///
  /// In en, this message translates to:
  /// **'Known proxy'**
  String get emberHomeKnownProxy;

  /// No description provided for @emberHomeLastDelayTestFailed.
  ///
  /// In en, this message translates to:
  /// **'Last delay test failed'**
  String get emberHomeLastDelayTestFailed;

  /// No description provided for @emberHomeLastSessionEnded.
  ///
  /// In en, this message translates to:
  /// **'Last session ended: {lastTeardownReason}'**
  String emberHomeLastSessionEnded(String lastTeardownReason);

  /// No description provided for @emberHomeLeakWarning.
  ///
  /// In en, this message translates to:
  /// **'Leak warning: {leakWarning}'**
  String emberHomeLeakWarning(String leakWarning);

  /// No description provided for @emberHomeL3BridgeTo.
  ///
  /// In en, this message translates to:
  /// **'L3 bridge → {kind}'**
  String emberHomeL3BridgeTo(String kind);

  /// No description provided for @emberHomeMobileNetwork.
  ///
  /// In en, this message translates to:
  /// **'Mobile network'**
  String get emberHomeMobileNetwork;

  /// No description provided for @emberHomeMozillaIsNotAnswering.
  ///
  /// In en, this message translates to:
  /// **'Mozilla is not answering'**
  String get emberHomeMozillaIsNotAnswering;

  /// No description provided for @emberHomeMozillaNeedsAnAccount.
  ///
  /// In en, this message translates to:
  /// **'Mozilla needs an account'**
  String get emberHomeMozillaNeedsAnAccount;

  /// No description provided for @emberHomeMs.
  ///
  /// In en, this message translates to:
  /// **'{latDigits} MS'**
  String emberHomeMs(String latDigits);

  /// No description provided for @emberHomeNoWarpIdentityYet.
  ///
  /// In en, this message translates to:
  /// **'No WARP identity yet — the first connect registers one (free and anonymous).'**
  String get emberHomeNoWarpIdentityYet;

  /// No description provided for @emberHomeNotDelayTestedYet.
  ///
  /// In en, this message translates to:
  /// **'Not delay-tested yet'**
  String get emberHomeNotDelayTestedYet;

  /// No description provided for @emberHomeOlcrtcSettings.
  ///
  /// In en, this message translates to:
  /// **'OLCRTC settings'**
  String get emberHomeOlcrtcSettings;

  /// No description provided for @emberHomeOpenAccount.
  ///
  /// In en, this message translates to:
  /// **'Open Account'**
  String get emberHomeOpenAccount;

  /// No description provided for @emberHomePing.
  ///
  /// In en, this message translates to:
  /// **'PING'**
  String get emberHomePing;

  /// No description provided for @emberHomePluginNotApplied.
  ///
  /// In en, this message translates to:
  /// **'Plugin not applied'**
  String get emberHomePluginNotApplied;

  /// No description provided for @emberHomeProvingTraffic.
  ///
  /// In en, this message translates to:
  /// **'Proving traffic'**
  String get emberHomeProvingTraffic;

  /// No description provided for @emberHomeRenewWarpKey.
  ///
  /// In en, this message translates to:
  /// **'Renew WARP Key'**
  String get emberHomeRenewWarpKey;

  /// No description provided for @emberHomeRunCheck.
  ///
  /// In en, this message translates to:
  /// **'Run check'**
  String get emberHomeRunCheck;

  /// No description provided for @emberHomeSession.
  ///
  /// In en, this message translates to:
  /// **'SESSION'**
  String get emberHomeSession;

  /// No description provided for @emberHomeSession2.
  ///
  /// In en, this message translates to:
  /// **'Session'**
  String get emberHomeSession2;

  /// No description provided for @emberHomeSignInWithA.
  ///
  /// In en, this message translates to:
  /// **'Sign in with a Firefox account in Account to use Mozilla. If Mozilla is blocked in this region, tap Prepare now in Account to fetch its pass through another engine first — the tunnel itself then connects directly.'**
  String get emberHomeSignInWithA;

  /// No description provided for @emberHomeStartingMozilla.
  ///
  /// In en, this message translates to:
  /// **'Starting Mozilla…'**
  String get emberHomeStartingMozilla;

  /// No description provided for @emberHomeSubscription.
  ///
  /// In en, this message translates to:
  /// **'SUBSCRIPTION · {value}'**
  String emberHomeSubscription(String value);

  /// No description provided for @emberHomeTheConnectionToFailed.
  ///
  /// In en, this message translates to:
  /// **'The connection to {value} failed. Run the DPI Strategy Lab to test which strategy carries traffic on this network.'**
  String emberHomeTheConnectionToFailed(String value);

  /// No description provided for @emberHomeTheEmberwarpSessionCould.
  ///
  /// In en, this message translates to:
  /// **'The EmberWarp session could not start.'**
  String get emberHomeTheEmberwarpSessionCould;

  /// No description provided for @emberHomeTheMozillaCoreIs.
  ///
  /// In en, this message translates to:
  /// **'The Mozilla core is still loading.'**
  String get emberHomeTheMozillaCoreIs;

  /// No description provided for @emberHomeTheMozillaCoreStopped.
  ///
  /// In en, this message translates to:
  /// **'The Mozilla core stopped responding. Retry, or pick another engine above.'**
  String get emberHomeTheMozillaCoreStopped;

  /// No description provided for @emberHomeTheSavedIdentityIs.
  ///
  /// In en, this message translates to:
  /// **'The saved identity is dead. Renewing registers a fresh one — nothing else changes.'**
  String get emberHomeTheSavedIdentityIs;

  /// No description provided for @emberHomeThisSessionIsRunning.
  ///
  /// In en, this message translates to:
  /// **'This session is running over {value}.'**
  String emberHomeThisSessionIsRunning(String value);

  /// No description provided for @emberHomeThisSessionLeavesThrough.
  ///
  /// In en, this message translates to:
  /// **'This session leaves through EmberWarp after the proxy — sites see a WARP exit.'**
  String get emberHomeThisSessionLeavesThrough;

  /// No description provided for @emberHomeTraffic.
  ///
  /// In en, this message translates to:
  /// **'TRAFFIC'**
  String get emberHomeTraffic;

  /// No description provided for @emberHomeTunnelUp.
  ///
  /// In en, this message translates to:
  /// **'Tunnel up'**
  String get emberHomeTunnelUp;

  /// No description provided for @emberHomeUnderlay.
  ///
  /// In en, this message translates to:
  /// **'Underlay'**
  String get emberHomeUnderlay;

  /// No description provided for @emberHomeV2raySelectedConfig.
  ///
  /// In en, this message translates to:
  /// **'V2RAY · SELECTED CONFIG'**
  String get emberHomeV2raySelectedConfig;

  /// No description provided for @emberHomeV2raySessionsConnectDirectly.
  ///
  /// In en, this message translates to:
  /// **'V2Ray sessions connect directly.'**
  String get emberHomeV2raySessionsConnectDirectly;

  /// No description provided for @emberHomeV2raySessionsLeaveThrough.
  ///
  /// In en, this message translates to:
  /// **'V2Ray sessions leave through the proxy itself.'**
  String get emberHomeV2raySessionsLeaveThrough;

  /// No description provided for @emberHomeV2raySessionsWillConnect.
  ///
  /// In en, this message translates to:
  /// **'V2Ray sessions will connect through a DNS tunnel (DNSTT) underneath — it needs your dnstt-server running at the other end.'**
  String get emberHomeV2raySessionsWillConnect;

  /// No description provided for @emberHomeV2raySessionsWillConnect2.
  ///
  /// In en, this message translates to:
  /// **'V2Ray sessions will connect through a Psiphon tunnel underneath.'**
  String get emberHomeV2raySessionsWillConnect2;

  /// No description provided for @emberHomeV2raySessionsWillConnect3.
  ///
  /// In en, this message translates to:
  /// **'V2Ray sessions will connect through a WebRTC video-call tunnel (OLCRTC) underneath — it needs your olcrtc server in the same call room at the other end.'**
  String get emberHomeV2raySessionsWillConnect3;

  /// No description provided for @emberHomeV2raySessionsWillConnect4.
  ///
  /// In en, this message translates to:
  /// **'V2Ray sessions will connect through the EmberWarp core underneath.'**
  String get emberHomeV2raySessionsWillConnect4;

  /// No description provided for @emberHomeV2raySessionsWillConnect5.
  ///
  /// In en, this message translates to:
  /// **'V2Ray sessions will connect through the proxy first, then leave through the EmberWarp core — extra security: the sites see a WARP exit, the proxy only sees WARP traffic.'**
  String get emberHomeV2raySessionsWillConnect5;

  /// No description provided for @emberHomeViaMieru.
  ///
  /// In en, this message translates to:
  /// **'via Mieru'**
  String get emberHomeViaMieru;

  /// No description provided for @emberHomeViaSingBox.
  ///
  /// In en, this message translates to:
  /// **'via sing-box'**
  String get emberHomeViaSingBox;

  /// No description provided for @emberHomeWalksTheLiveTunnel.
  ///
  /// In en, this message translates to:
  /// **'Walks the live tunnel stage by stage and says what it finds, in plain language.'**
  String get emberHomeWalksTheLiveTunnel;

  /// No description provided for @emberHomeWarpThroughCloudflareS.
  ///
  /// In en, this message translates to:
  /// **'WARP through Cloudflare’s MASQUE / WireGuard gateways.'**
  String get emberHomeWarpThroughCloudflareS;

  /// No description provided for @emberSettingsAConfigThatFails.
  ///
  /// In en, this message translates to:
  /// **'A config that fails 3 times on this network is badged and skipped by automatic picks until restored'**
  String get emberSettingsAConfigThatFails;

  /// No description provided for @emberSettingsAConnectStartsFrom.
  ///
  /// In en, this message translates to:
  /// **'A connect starts from the fastest tested member of the config\'s group instead of the tapped one; failover still walks the group if it fails. Off: the tapped config starts, as before.'**
  String get emberSettingsAConnectStartsFrom;

  /// No description provided for @emberSettingsADifferentBrowserFingerprint.
  ///
  /// In en, this message translates to:
  /// **'A different browser fingerprint (Chrome, Firefox, Safari, iOS) on each new connection, for configs that do not set their own'**
  String get emberSettingsADifferentBrowserFingerprint;

  /// No description provided for @emberSettingsAFailedSubscriptionFetch.
  ///
  /// In en, this message translates to:
  /// **'If a subscription download fails direct, it is retried once through the local proxy of the running tunnel (only when that proxy answers). The provider then sees your VPN exit address instead of your real one. Off by default.'**
  String get emberSettingsAFailedSubscriptionFetch;

  /// No description provided for @emberSettingsAFixedHttpProxy.
  ///
  /// In en, this message translates to:
  /// **'A fixed HTTP proxy on 127.0.0.1:{browserPort} while connected. Point your browser at it yourself — nothing is configured for you.'**
  String emberSettingsAFixedHttpProxy(String browserPort);

  /// No description provided for @emberSettingsANewRuleIn.
  ///
  /// In en, this message translates to:
  /// **'A new rule in the visual builder'**
  String get emberSettingsANewRuleIn;

  /// No description provided for @emberSettingsASingleDelayTest.
  ///
  /// In en, this message translates to:
  /// **'A single delay test also measures a second round while the test connection is still open, and the server list shows that warm value beside the cold one'**
  String get emberSettingsASingleDelayTest;

  /// No description provided for @emberSettingsAccountsHostedProxiesAnd.
  ///
  /// In en, this message translates to:
  /// **'Accounts, hosted proxies and balances'**
  String get emberSettingsAccountsHostedProxiesAnd;

  /// No description provided for @emberSettingsAddRule.
  ///
  /// In en, this message translates to:
  /// **'Add rule'**
  String get emberSettingsAddRule;

  /// No description provided for @emberSettingsAfterASubscriptionUpdate.
  ///
  /// In en, this message translates to:
  /// **'After a subscription update, its servers\' names are resolved right away and the answers kept, so a name that stops resolving is spotted at update time, not at connect time'**
  String get emberSettingsAfterASubscriptionUpdate;

  /// No description provided for @emberSettingsAllApps.
  ///
  /// In en, this message translates to:
  /// **'All apps'**
  String get emberSettingsAllApps;

  /// No description provided for @emberSettingsAllDnsPresets.
  ///
  /// In en, this message translates to:
  /// **'All DNS presets'**
  String get emberSettingsAllDnsPresets;

  /// No description provided for @emberSettingsAppLock.
  ///
  /// In en, this message translates to:
  /// **'App lock'**
  String get emberSettingsAppLock;

  /// No description provided for @emberSettingsAppUpdates.
  ///
  /// In en, this message translates to:
  /// **'App updates'**
  String get emberSettingsAppUpdates;

  /// No description provided for @emberSettingsAppliesAtNextConnect.
  ///
  /// In en, this message translates to:
  /// **'Applies at next connect.'**
  String get emberSettingsAppliesAtNextConnect;

  /// No description provided for @emberSettingsAppliesTheFragmentSplit.
  ///
  /// In en, this message translates to:
  /// **'Applies the fragment split inside the connection (FinalMask) instead of through a chained dialer — the newer core mechanism. Off: the chained dialer, as before.'**
  String get emberSettingsAppliesTheFragmentSplit;

  /// No description provided for @emberSettingsAppliesThePacketSize.
  ///
  /// In en, this message translates to:
  /// **'Applies the packet-size band a gecko config carries in its link (gecko min/max packet size) through the sing-box engine. Off: gecko configs connect without the size band, as before.'**
  String get emberSettingsAppliesThePacketSize;

  /// No description provided for @emberSettingsAppliesToVlessVmess.
  ///
  /// In en, this message translates to:
  /// **'{muxSub} Applies to VLESS and VMess configs.'**
  String emberSettingsAppliesToVlessVmess(String muxSub);

  /// No description provided for @emberSettingsAppliesToWireguardLantern.
  ///
  /// In en, this message translates to:
  /// **'Applies to WireGuard, Lantern and Psiphon tunnels. The V2Ray core uses the remote DNS above.'**
  String get emberSettingsAppliesToWireguardLantern;

  /// No description provided for @emberSettingsAsIs.
  ///
  /// In en, this message translates to:
  /// **'As is'**
  String get emberSettingsAsIs;

  /// No description provided for @emberSettingsAssistantAllowChanges.
  ///
  /// In en, this message translates to:
  /// **'Assistant: allow changes'**
  String get emberSettingsAssistantAllowChanges;

  /// No description provided for @emberSettingsAssistantAllowChecks.
  ///
  /// In en, this message translates to:
  /// **'Assistant: allow checks'**
  String get emberSettingsAssistantAllowChecks;

  /// No description provided for @emberSettingsAssistantDiagnostics.
  ///
  /// In en, this message translates to:
  /// **'Assistant diagnostics'**
  String get emberSettingsAssistantDiagnostics;

  /// No description provided for @emberSettingsAttributeEachSessionS.
  ///
  /// In en, this message translates to:
  /// **'Attribute each session\'s battery drain to the engine that was connected (an estimate)'**
  String get emberSettingsAttributeEachSessionS;

  /// No description provided for @emberSettingsAutoFastestGroup.
  ///
  /// In en, this message translates to:
  /// **'Auto-fastest group'**
  String get emberSettingsAutoFastestGroup;

  /// No description provided for @emberSettingsAutoMtuDiscovery.
  ///
  /// In en, this message translates to:
  /// **'Auto MTU discovery'**
  String get emberSettingsAutoMtuDiscovery;

  /// No description provided for @emberSettingsAutomaticPicksPreferThe.
  ///
  /// In en, this message translates to:
  /// **'Automatic picks prefer the protocol shape this network answers, learned from past connects. Off: picks are protocol-blind, as before.'**
  String get emberSettingsAutomaticPicksPreferThe;

  /// No description provided for @emberSettingsAutomationDiagnostics.
  ///
  /// In en, this message translates to:
  /// **'Automation & diagnostics'**
  String get emberSettingsAutomationDiagnostics;

  /// No description provided for @emberSettingsBackupSavedToA.
  ///
  /// In en, this message translates to:
  /// **'Backup saved to a file'**
  String get emberSettingsBackupSavedToA;

  /// No description provided for @emberSettingsBalancerGroupsQuarantineMembers.
  ///
  /// In en, this message translates to:
  /// **'Balancer groups quarantine members that keep failing and promote reserves in their place. Off: groups are built exactly as before.'**
  String get emberSettingsBalancerGroupsQuarantineMembers;

  /// No description provided for @emberSettingsBatteryReport.
  ///
  /// In en, this message translates to:
  /// **'Battery report'**
  String get emberSettingsBatteryReport;

  /// No description provided for @emberSettingsBatteryUsageReport.
  ///
  /// In en, this message translates to:
  /// **'Battery usage report'**
  String get emberSettingsBatteryUsageReport;

  /// No description provided for @emberSettingsBeforeAV2rayConnect.
  ///
  /// In en, this message translates to:
  /// **'Before a V2Ray connect, warn about other VPN or filtering apps and VPN setups that can interfere with the tunnel. The warning never blocks the connect.'**
  String get emberSettingsBeforeAV2rayConnect;

  /// No description provided for @emberSettingsBetaNewestReleaseIncluding.
  ///
  /// In en, this message translates to:
  /// **'Beta — newest release, including pre-releases'**
  String get emberSettingsBetaNewestReleaseIncluding;

  /// No description provided for @emberSettingsBlockAdsTrackers.
  ///
  /// In en, this message translates to:
  /// **'Block ads & trackers'**
  String get emberSettingsBlockAdsTrackers;

  /// No description provided for @emberSettingsBlockAllTrafficWhile.
  ///
  /// In en, this message translates to:
  /// **'Block all traffic while the tunnel is down, including the auto-reconnect wait. Psiphon, Lantern, OpenVPN and URnetwork sessions are covered too; Mozilla and AmneziaWG are not.'**
  String get emberSettingsBlockAllTrafficWhile;

  /// No description provided for @emberSettingsBlockAllTrafficWhile2.
  ///
  /// In en, this message translates to:
  /// **'Block all traffic while the tunnel is down, including the auto-reconnect wait.'**
  String get emberSettingsBlockAllTrafficWhile2;

  /// No description provided for @emberSettingsBlockQuicAllUdp.
  ///
  /// In en, this message translates to:
  /// **'Block QUIC (all UDP/443)'**
  String get emberSettingsBlockQuicAllUdp;

  /// No description provided for @emberSettingsBrowserPort.
  ///
  /// In en, this message translates to:
  /// **'Browser port'**
  String get emberSettingsBrowserPort;

  /// No description provided for @emberSettingsBrowserSignInFallback.
  ///
  /// In en, this message translates to:
  /// **'Browser sign-in fallback'**
  String get emberSettingsBrowserSignInFallback;

  /// No description provided for @emberSettingsBuildATwoHop.
  ///
  /// In en, this message translates to:
  /// **'Build a two-hop route: an underlay engine under one of your configs'**
  String get emberSettingsBuildATwoHop;

  /// No description provided for @emberSettingsBuildRoutingRulesAs.
  ///
  /// In en, this message translates to:
  /// **'Build routing rules as condition cards instead of raw lists'**
  String get emberSettingsBuildRoutingRulesAs;

  /// No description provided for @emberSettingsByedpiDesyncHop.
  ///
  /// In en, this message translates to:
  /// **'ByeDPI desync hop'**
  String get emberSettingsByedpiDesyncHop;

  /// No description provided for @emberSettingsBypassChina.
  ///
  /// In en, this message translates to:
  /// **'Bypass China'**
  String get emberSettingsBypassChina;

  /// No description provided for @emberSettingsBypassIran.
  ///
  /// In en, this message translates to:
  /// **'Bypass Iran'**
  String get emberSettingsBypassIran;

  /// No description provided for @emberSettingsBypassLan.
  ///
  /// In en, this message translates to:
  /// **'Bypass LAN'**
  String get emberSettingsBypassLan;

  /// No description provided for @emberSettingsCamouflageIcon.
  ///
  /// In en, this message translates to:
  /// **'Camouflage icon'**
  String get emberSettingsCamouflageIcon;

  /// No description provided for @emberSettingsCancel.
  ///
  /// In en, this message translates to:
  /// **'CANCEL'**
  String get emberSettingsCancel;

  /// No description provided for @emberSettingsCancelDownload.
  ///
  /// In en, this message translates to:
  /// **'Cancel download'**
  String get emberSettingsCancelDownload;

  /// No description provided for @emberSettingsChangesCouldNotBe.
  ///
  /// In en, this message translates to:
  /// **'Changes could not be saved to disk'**
  String get emberSettingsChangesCouldNotBe;

  /// No description provided for @emberSettingsCheckTheseLines.
  ///
  /// In en, this message translates to:
  /// **'Check these lines: {value}'**
  String emberSettingsCheckTheseLines(String value);

  /// No description provided for @emberSettingsCheckingGithub.
  ///
  /// In en, this message translates to:
  /// **'Checking GitHub…'**
  String get emberSettingsCheckingGithub;

  /// No description provided for @emberSettingsClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get emberSettingsClear;

  /// No description provided for @emberSettingsConcurrentStreamsPerConnection.
  ///
  /// In en, this message translates to:
  /// **'Concurrent streams per connection'**
  String get emberSettingsConcurrentStreamsPerConnection;

  /// No description provided for @emberSettingsConfigMixins.
  ///
  /// In en, this message translates to:
  /// **'Config mixins'**
  String get emberSettingsConfigMixins;

  /// No description provided for @emberSettingsConfigSCutRestore.
  ///
  /// In en, this message translates to:
  /// **'{length} config(s) cut — restore them here'**
  String emberSettingsConfigSCutRestore(String length);

  /// No description provided for @emberSettingsConflictWarnings.
  ///
  /// In en, this message translates to:
  /// **'Conflict warnings'**
  String get emberSettingsConflictWarnings;

  /// No description provided for @emberSettingsConnectToWiFi.
  ///
  /// In en, this message translates to:
  /// **'Connect to Wi-Fi to see the address.'**
  String get emberSettingsConnectToWiFi;

  /// No description provided for @emberSettingsConnectedButBlockedAlert.
  ///
  /// In en, this message translates to:
  /// **'Connected-but-blocked alert'**
  String get emberSettingsConnectedButBlockedAlert;

  /// No description provided for @emberSettingsAutoFreezeDiagnostics.
  ///
  /// In en, this message translates to:
  /// **'Automatic freeze & tunnel diagnostics'**
  String get emberSettingsAutoFreezeDiagnostics;

  /// No description provided for @emberSettingsAutoFreezeDiagnosticsSub.
  ///
  /// In en, this message translates to:
  /// **'Journal a freeze finding and probe 4 fixed sites through the tunnel when a proof fails. Off: nothing runs automatically; manual checks still work'**
  String get emberSettingsAutoFreezeDiagnosticsSub;

  /// No description provided for @emberSettingsConnectionColumns.
  ///
  /// In en, this message translates to:
  /// **'Connection columns'**
  String get emberSettingsConnectionColumns;

  /// No description provided for @emberSettingsCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied.'**
  String get emberSettingsCopied;

  /// No description provided for @emberSettingsCoreCrashAutoRecovery.
  ///
  /// In en, this message translates to:
  /// **'Core crash auto-recovery'**
  String get emberSettingsCoreCrashAutoRecovery;

  /// No description provided for @emberSettingsCoreEngineAndCrash.
  ///
  /// In en, this message translates to:
  /// **'Core, engine and crash logs for every engine'**
  String get emberSettingsCoreEngineAndCrash;

  /// No description provided for @emberSettingsCoreSettings.
  ///
  /// In en, this message translates to:
  /// **'Core settings'**
  String get emberSettingsCoreSettings;

  /// No description provided for @emberSettingsCoresTestingAtOnceWhen.
  ///
  /// In en, this message translates to:
  /// **'Cores testing at once when pinging a subscription or group'**
  String get emberSettingsCoresTestingAtOnceWhen;

  /// No description provided for @emberSettingsCouldNotBeRead.
  ///
  /// In en, this message translates to:
  /// **'Could not be read from the core — tap to retry'**
  String get emberSettingsCouldNotBeRead;

  /// No description provided for @emberSettingsCreatedOnTheNext.
  ///
  /// In en, this message translates to:
  /// **'Created on the next fetch'**
  String get emberSettingsCreatedOnTheNext;

  /// No description provided for @emberSettingsCurrentVersion.
  ///
  /// In en, this message translates to:
  /// **'Current version'**
  String get emberSettingsCurrentVersion;

  /// No description provided for @emberSettingsCustomChains.
  ///
  /// In en, this message translates to:
  /// **'Custom chains'**
  String get emberSettingsCustomChains;

  /// No description provided for @emberSettingsCustomDnsHosts.
  ///
  /// In en, this message translates to:
  /// **'Custom DNS hosts'**
  String get emberSettingsCustomDnsHosts;

  /// No description provided for @emberSettingsCutAfterConsecutiveUnanswered.
  ///
  /// In en, this message translates to:
  /// **'Cut after {pingSweepFailStrikes} consecutive unanswered sweeps'**
  String emberSettingsCutAfterConsecutiveUnanswered(
    String pingSweepFailStrikes,
  );

  /// No description provided for @emberSettingsDailyProblemReport.
  ///
  /// In en, this message translates to:
  /// **'Daily problem report'**
  String get emberSettingsDailyProblemReport;

  /// No description provided for @emberSettingsDedicatedBrowserPort.
  ///
  /// In en, this message translates to:
  /// **'Dedicated browser port'**
  String get emberSettingsDedicatedBrowserPort;

  /// No description provided for @emberSettingsDelayBetweenFragmentsMs.
  ///
  /// In en, this message translates to:
  /// **'Delay between fragments (ms)'**
  String get emberSettingsDelayBetweenFragmentsMs;

  /// No description provided for @emberSettingsDelayTestTimeout.
  ///
  /// In en, this message translates to:
  /// **'Delay test timeout'**
  String get emberSettingsDelayTestTimeout;

  /// No description provided for @emberSettingsDelayTestsTheStarred.
  ///
  /// In en, this message translates to:
  /// **'Delay-tests the starred configs on an interval so dead favourites are visible before you need them'**
  String get emberSettingsDelayTestsTheStarred;

  /// No description provided for @emberSettingsDestinationOverrideForHttp.
  ///
  /// In en, this message translates to:
  /// **'Destination override for HTTP traffic'**
  String get emberSettingsDestinationOverrideForHttp;

  /// No description provided for @emberSettingsDestinationOverrideForQuic.
  ///
  /// In en, this message translates to:
  /// **'Destination override for QUIC traffic'**
  String get emberSettingsDestinationOverrideForQuic;

  /// No description provided for @emberSettingsDestinationOverrideForTls.
  ///
  /// In en, this message translates to:
  /// **'Destination override for TLS (SNI)'**
  String get emberSettingsDestinationOverrideForTls;

  /// No description provided for @emberSettingsDeviceHwidHeader.
  ///
  /// In en, this message translates to:
  /// **'Device HWID header'**
  String get emberSettingsDeviceHwidHeader;

  /// No description provided for @emberSettingsDeviceId.
  ///
  /// In en, this message translates to:
  /// **'Device ID'**
  String get emberSettingsDeviceId;

  /// No description provided for @emberSettingsDeviceIdCopied.
  ///
  /// In en, this message translates to:
  /// **'Device ID copied'**
  String get emberSettingsDeviceIdCopied;

  /// No description provided for @emberSettingsDiagnosticsPullByQr.
  ///
  /// In en, this message translates to:
  /// **'Diagnostics pull by QR'**
  String get emberSettingsDiagnosticsPullByQr;

  /// No description provided for @emberSettingsDialThroughTheByedpi.
  ///
  /// In en, this message translates to:
  /// **'Dial through the ByeDPI desync proxy in front of the proxy server — the DPI Lab’s zap strategies, picked by hand. Applies at next connect.'**
  String get emberSettingsDialThroughTheByedpi;

  /// No description provided for @emberSettingsDisableDnsCache.
  ///
  /// In en, this message translates to:
  /// **'Disable DNS cache'**
  String get emberSettingsDisableDnsCache;

  /// No description provided for @emberSettingsDisconnectsAtPerSession.
  ///
  /// In en, this message translates to:
  /// **'Disconnects at {latDigits} per session (warns at 80%)'**
  String emberSettingsDisconnectsAtPerSession(String latDigits);

  /// No description provided for @emberSettingsDisconnectsTheRunningEngine.
  ///
  /// In en, this message translates to:
  /// **'Disconnects the running engine when the device sleeps, instead of holding the tunnel overnight. Acts while the app process is alive. Off: sleep behaviour is unchanged.'**
  String get emberSettingsDisconnectsTheRunningEngine;

  /// No description provided for @emberSettingsDiscoverWorkingEndpointsWith.
  ///
  /// In en, this message translates to:
  /// **'Discover working endpoints with the SenPaiScanner engine; import the top results as profiles'**
  String get emberSettingsDiscoverWorkingEndpointsWith;

  /// No description provided for @emberSettingsDnsFallback.
  ///
  /// In en, this message translates to:
  /// **'DNS fallback'**
  String get emberSettingsDnsFallback;

  /// No description provided for @emberSettingsDnsGroup.
  ///
  /// In en, this message translates to:
  /// **'DNS group'**
  String get emberSettingsDnsGroup;

  /// No description provided for @emberSettingsDnsTcpTlsFirst.
  ///
  /// In en, this message translates to:
  /// **'DNS → TCP → TLS → first request, with the remedy for the first failed rung'**
  String get emberSettingsDnsTcpTlsFirst;

  /// No description provided for @emberSettingsDownloadedReadyToInstall.
  ///
  /// In en, this message translates to:
  /// **'Downloaded — ready to install · UNVERIFIED (the feed published no checksum)'**
  String get emberSettingsDownloadedReadyToInstall;

  /// No description provided for @emberSettingsDownloadedReadyToInstall2.
  ///
  /// In en, this message translates to:
  /// **'Downloaded — ready to install · checksum verified'**
  String get emberSettingsDownloadedReadyToInstall2;

  /// No description provided for @emberSettingsDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading… {latDigits}%'**
  String emberSettingsDownloading(String latDigits);

  /// No description provided for @emberSettingsDpiLabRacing.
  ///
  /// In en, this message translates to:
  /// **'DPI Lab racing'**
  String get emberSettingsDpiLabRacing;

  /// No description provided for @emberSettingsDpiStrategyLab.
  ///
  /// In en, this message translates to:
  /// **'DPI Strategy Lab'**
  String get emberSettingsDpiStrategyLab;

  /// No description provided for @emberSettingsDropsEveryUdpPacket.
  ///
  /// In en, this message translates to:
  /// **'Drops every UDP packet to port 443, QUIC or not, so apps fall back to TCP. V2Ray sessions only — it does not cover DNS-over-QUIC, which resolves on the local endpoint.'**
  String get emberSettingsDropsEveryUdpPacket;

  /// No description provided for @emberSettingsDynamicProtocolSelection.
  ///
  /// In en, this message translates to:
  /// **'Dynamic protocol selection (V2Ray only)'**
  String get emberSettingsDynamicProtocolSelection;

  /// No description provided for @emberSettingsEmberBackup.
  ///
  /// In en, this message translates to:
  /// **'Ember backup'**
  String get emberSettingsEmberBackup;

  /// No description provided for @emberSettingsEmberKeptACopy.
  ///
  /// In en, this message translates to:
  /// **'Ember kept a copy of the damaged file and started from defaults. Your app lock PIN and GitHub sync sign-in did not survive — set them up again here.'**
  String get emberSettingsEmberKeptACopy;

  /// No description provided for @emberSettingsEnablesTheScanPage.
  ///
  /// In en, this message translates to:
  /// **'Enables the scan page: real TLS handshakes to candidate fronts, ranked by answer time'**
  String get emberSettingsEnablesTheScanPage;

  /// No description provided for @emberSettingsEncryptedBackupOfYour.
  ///
  /// In en, this message translates to:
  /// **'Encrypted backup of your configs in your own GitHub'**
  String get emberSettingsEncryptedBackupOfYour;

  /// No description provided for @emberSettingsEngineLogs.
  ///
  /// In en, this message translates to:
  /// **'Engine logs'**
  String get emberSettingsEngineLogs;

  /// No description provided for @emberSettingsEnterAPassword.
  ///
  /// In en, this message translates to:
  /// **'Enter a password.'**
  String get emberSettingsEnterAPassword;

  /// No description provided for @emberSettingsEnterAPortBetween.
  ///
  /// In en, this message translates to:
  /// **'Enter a port between 1024 and 65535.'**
  String get emberSettingsEnterAPortBetween;

  /// No description provided for @emberSettingsEnterAPortNumber.
  ///
  /// In en, this message translates to:
  /// **'Enter a port number.'**
  String get emberSettingsEnterAPortNumber;

  /// No description provided for @emberSettingsEnterAUsername.
  ///
  /// In en, this message translates to:
  /// **'Enter a username.'**
  String get emberSettingsEnterAUsername;

  /// No description provided for @emberSettingsEnterAUsernameAnd.
  ///
  /// In en, this message translates to:
  /// **'Enter a username and password — until then the local proxies have no login.'**
  String get emberSettingsEnterAUsernameAnd;

  /// No description provided for @emberSettingsEnterAUsernameAnd2.
  ///
  /// In en, this message translates to:
  /// **'Enter a username and password — until then sharing stays on this device only.'**
  String get emberSettingsEnterAUsernameAnd2;

  /// No description provided for @emberSettingsEveryMinutes.
  ///
  /// In en, this message translates to:
  /// **'Every {scheduledTestIntervalMin} minutes'**
  String emberSettingsEveryMinutes(String scheduledTestIntervalMin);

  /// No description provided for @emberSettingsExcludedExitCountries.
  ///
  /// In en, this message translates to:
  /// **'Excluded exit countries'**
  String get emberSettingsExcludedExitCountries;

  /// No description provided for @emberSettingsExitMonitor.
  ///
  /// In en, this message translates to:
  /// **'Exit monitor'**
  String get emberSettingsExitMonitor;

  /// No description provided for @emberSettingsExperimentalMozillaSServers.
  ///
  /// In en, this message translates to:
  /// **'Experimental: Mozilla\'s servers may not accept HTTP/1.1. If the connection fails, switch back to HTTP/2.'**
  String get emberSettingsExperimentalMozillaSServers;

  /// No description provided for @emberSettingsFallbackChain.
  ///
  /// In en, this message translates to:
  /// **'Fallback chain'**
  String get emberSettingsFallbackChain;

  /// No description provided for @emberSettingsFallbackDns.
  ///
  /// In en, this message translates to:
  /// **'Fallback DNS'**
  String get emberSettingsFallbackDns;

  /// No description provided for @emberSettingsFallbackGroups.
  ///
  /// In en, this message translates to:
  /// **'Fallback groups'**
  String get emberSettingsFallbackGroups;

  /// No description provided for @emberSettingsFastFailover.
  ///
  /// In en, this message translates to:
  /// **'Fast failover'**
  String get emberSettingsFastFailover;

  /// No description provided for @emberSettingsFetchARemoteRule.
  ///
  /// In en, this message translates to:
  /// **'Fetch a remote rule-set and merge it into the custom rule lists above'**
  String get emberSettingsFetchARemoteRule;

  /// No description provided for @emberSettingsFetchViaTunnel.
  ///
  /// In en, this message translates to:
  /// **'Fetch via tunnel'**
  String get emberSettingsFetchViaTunnel;

  /// No description provided for @emberSettingsFetchedThroughAnotherEngine.
  ///
  /// In en, this message translates to:
  /// **'Fetched through another engine; tap Prepare to refresh it'**
  String get emberSettingsFetchedThroughAnotherEngine;

  /// No description provided for @emberSettingsFilteringProbe.
  ///
  /// In en, this message translates to:
  /// **'Filtering probe'**
  String get emberSettingsFilteringProbe;

  /// No description provided for @emberSettingsFindingTheLocalAddress.
  ///
  /// In en, this message translates to:
  /// **'Finding the local address…'**
  String get emberSettingsFindingTheLocalAddress;

  /// No description provided for @emberSettingsFindsWhichFrontsThis.
  ///
  /// In en, this message translates to:
  /// **'Finds which fronts this network lets through'**
  String get emberSettingsFindsWhichFrontsThis;

  /// No description provided for @emberSettingsFixedPerEngineV2ray.
  ///
  /// In en, this message translates to:
  /// **'Fixed per engine: V2Ray and WARP offer Pause and Switch server; Psiphon, Lantern and OpenVPN offer Disconnect.'**
  String get emberSettingsFixedPerEngineV2ray;

  /// No description provided for @emberSettingsForTheDomainsIn.
  ///
  /// In en, this message translates to:
  /// **'For the domains in your rules, the sing-box engine shows a filter a fake TLS hello with a decoy name before the real handshake. Off: no fake hellos, as before.'**
  String get emberSettingsForTheDomainsIn;

  /// No description provided for @emberSettingsFragmentInterval.
  ///
  /// In en, this message translates to:
  /// **'Fragment interval'**
  String get emberSettingsFragmentInterval;

  /// No description provided for @emberSettingsFragmentLength.
  ///
  /// In en, this message translates to:
  /// **'Fragment length'**
  String get emberSettingsFragmentLength;

  /// No description provided for @emberSettingsFragmentPackets.
  ///
  /// In en, this message translates to:
  /// **'Fragment packets'**
  String get emberSettingsFragmentPackets;

  /// No description provided for @emberSettingsFragmentViaFinalmask.
  ///
  /// In en, this message translates to:
  /// **'Fragment via FinalMask'**
  String get emberSettingsFragmentViaFinalmask;

  /// No description provided for @emberSettingsGatherConfigsIntoGroups.
  ///
  /// In en, this message translates to:
  /// **'Gather configs into groups by your own rules (protocol, name, latency, …)'**
  String get emberSettingsGatherConfigsIntoGroups;

  /// No description provided for @emberSettingsGeckoPacketSizesHysteria2.
  ///
  /// In en, this message translates to:
  /// **'Gecko packet sizes (Hysteria2)'**
  String get emberSettingsGeckoPacketSizesHysteria2;

  /// No description provided for @emberSettingsGlobalAndIranianResolvers.
  ///
  /// In en, this message translates to:
  /// **'Global and Iranian resolvers — fills the remote DNS field'**
  String get emberSettingsGlobalAndIranianResolvers;

  /// No description provided for @emberSettingsGlobalAndIranianResolvers2.
  ///
  /// In en, this message translates to:
  /// **'Global and Iranian resolvers — fills the local DNS field'**
  String get emberSettingsGlobalAndIranianResolvers2;

  /// No description provided for @emberSettingsGoogleCloudflareAndQuad9.
  ///
  /// In en, this message translates to:
  /// **'Google, Cloudflare and Quad9 asked in turn; the working one sticks'**
  String get emberSettingsGoogleCloudflareAndQuad9;

  /// No description provided for @emberSettingsGuardianPass.
  ///
  /// In en, this message translates to:
  /// **'Guardian pass'**
  String get emberSettingsGuardianPass;

  /// No description provided for @emberSettingsGuidedDiagnosis.
  ///
  /// In en, this message translates to:
  /// **'Guided diagnosis'**
  String get emberSettingsGuidedDiagnosis;

  /// No description provided for @emberSettingsHealthTestInterval.
  ///
  /// In en, this message translates to:
  /// **'Health test interval'**
  String get emberSettingsHealthTestInterval;

  /// No description provided for @emberSettingsHiddenTapToChoose.
  ///
  /// In en, this message translates to:
  /// **'{latDigits} hidden — tap to choose what the connections view shows'**
  String emberSettingsHiddenTapToChoose(String latDigits);

  /// No description provided for @emberSettingsHoursBetweenAutomaticSubscription.
  ///
  /// In en, this message translates to:
  /// **'Hours between automatic subscription updates'**
  String get emberSettingsHoursBetweenAutomaticSubscription;

  /// No description provided for @emberSettingsHowLongEachTest.
  ///
  /// In en, this message translates to:
  /// **'How long each test request waits for an answer'**
  String get emberSettingsHowLongEachTest;

  /// No description provided for @emberSettingsHowOftenTheScheduled.
  ///
  /// In en, this message translates to:
  /// **'How often the scheduled test may run'**
  String get emberSettingsHowOftenTheScheduled;

  /// No description provided for @emberSettingsHowThisNetworkTreats.
  ///
  /// In en, this message translates to:
  /// **'How this network treats UDP, DNS and TLS names'**
  String get emberSettingsHowThisNetworkTreats;

  /// No description provided for @emberSettingsHowTunnelPacketsReach.
  ///
  /// In en, this message translates to:
  /// **'How tunnel packets reach the V2Ray core. Hev is the new bridge; Legacy tunlink is the pre-2155 one. Applies at next connect.'**
  String get emberSettingsHowTunnelPacketsReach;

  /// No description provided for @emberSettingsIfAConnectedConfig.
  ///
  /// In en, this message translates to:
  /// **'If a connected config dies, move to the next in its group automatically — a manual connect always tries exactly the config you picked'**
  String get emberSettingsIfAConnectedConfig;

  /// No description provided for @emberSettingsIfASidecarEngine.
  ///
  /// In en, this message translates to:
  /// **'If a sidecar engine (sing-box, Mieru, Sudoku) stops mid-session, restart just that engine once — the tunnel stays up — before falling back to reconnecting the whole session'**
  String get emberSettingsIfASidecarEngine;

  /// No description provided for @emberSettingsIfNoMatch.
  ///
  /// In en, this message translates to:
  /// **'If no match'**
  String get emberSettingsIfNoMatch;

  /// No description provided for @emberSettingsIfTheTunnelDrops.
  ///
  /// In en, this message translates to:
  /// **'If the tunnel drops by itself, reconnect automatically. A manual disconnect never reconnects.'**
  String get emberSettingsIfTheTunnelDrops;

  /// No description provided for @emberSettingsIfTheTunnelFreezes.
  ///
  /// In en, this message translates to:
  /// **'If the tunnel freezes, switch shapes and then configs automatically'**
  String get emberSettingsIfTheTunnelFreezes;

  /// No description provided for @emberSettingsIfTheV2rayCore.
  ///
  /// In en, this message translates to:
  /// **'If the V2Ray core itself crashes mid-session, restart it in place (up to the restart budget) instead of closing the VPN at once; when it cannot be revived the session still closes and says why'**
  String get emberSettingsIfTheV2rayCore;

  /// No description provided for @emberSettingsImportRuleSetFrom.
  ///
  /// In en, this message translates to:
  /// **'Import rule-set from URL'**
  String get emberSettingsImportRuleSetFrom;

  /// No description provided for @emberSettingsImportSafetyFilter.
  ///
  /// In en, this message translates to:
  /// **'Import safety filter'**
  String get emberSettingsImportSafetyFilter;

  /// No description provided for @emberSettingsImportedEntriesFromRule.
  ///
  /// In en, this message translates to:
  /// **'Imported {convertedValues} entries from {convertedEntries} rule(s).{value}'**
  String emberSettingsImportedEntriesFromRule(
    String convertedValues,
    String convertedEntries,
    String value,
  );

  /// No description provided for @emberSettingsInstallUnverified.
  ///
  /// In en, this message translates to:
  /// **'Install — UNVERIFIED'**
  String get emberSettingsInstallUnverified;

  /// No description provided for @emberSettingsInterfaceMtuForEvery.
  ///
  /// In en, this message translates to:
  /// **'Interface MTU for every engine — smaller values help on networks that fragment packets. Applies at next connect.'**
  String get emberSettingsInterfaceMtuForEvery;

  /// No description provided for @emberSettingsIpVersionForMozilla.
  ///
  /// In en, this message translates to:
  /// **'IP version for Mozilla servers'**
  String get emberSettingsIpVersionForMozilla;

  /// No description provided for @emberSettingsIranFeatures2147.
  ///
  /// In en, this message translates to:
  /// **'Iran features (2147)'**
  String get emberSettingsIranFeatures2147;

  /// No description provided for @emberSettingsIsoCountryCodesE.
  ///
  /// In en, this message translates to:
  /// **'ISO country codes (e.g. IR, CN, RU). Automatic selection skips configs that exit there; tapping one yourself still connects it.'**
  String get emberSettingsIsoCountryCodesE;

  /// No description provided for @emberSettingsJournalAPlainWarning.
  ///
  /// In en, this message translates to:
  /// **'Journal a plain warning when a connected session carries no traffic'**
  String get emberSettingsJournalAPlainWarning;

  /// No description provided for @emberSettingsKeepAReadingOf.
  ///
  /// In en, this message translates to:
  /// **'Keep a reading of your direct address while no session runs, and warn if a connected session\'s exit turns out to be that same address — the sign traffic is escaping the tunnel'**
  String get emberSettingsKeepAReadingOf;

  /// No description provided for @emberSettingsKeys.
  ///
  /// In en, this message translates to:
  /// **'{latDigits} keys'**
  String emberSettingsKeys(String latDigits);

  /// No description provided for @emberSettingsKillSwitch.
  ///
  /// In en, this message translates to:
  /// **'Kill switch'**
  String get emberSettingsKillSwitch;

  /// No description provided for @emberSettingsLanSharing.
  ///
  /// In en, this message translates to:
  /// **'LAN sharing'**
  String get emberSettingsLanSharing;

  /// No description provided for @emberSettingsLauncherShortcuts.
  ///
  /// In en, this message translates to:
  /// **'Launcher shortcuts'**
  String get emberSettingsLauncherShortcuts;

  /// No description provided for @emberSettingsLeakDetectionWarnings.
  ///
  /// In en, this message translates to:
  /// **'Leak detection warnings'**
  String get emberSettingsLeakDetectionWarnings;

  /// No description provided for @emberSettingsLeakTest.
  ///
  /// In en, this message translates to:
  /// **'Leak test'**
  String get emberSettingsLeakTest;

  /// No description provided for @emberSettingsLegacyTunlink.
  ///
  /// In en, this message translates to:
  /// **'Legacy tunlink'**
  String get emberSettingsLegacyTunlink;

  /// No description provided for @emberSettingsLiveUpDownRates.
  ///
  /// In en, this message translates to:
  /// **'Live up/down rates in the VPN notification'**
  String get emberSettingsLiveUpDownRates;

  /// No description provided for @emberSettingsLocalDnsPresets.
  ///
  /// In en, this message translates to:
  /// **'Local DNS presets'**
  String get emberSettingsLocalDnsPresets;

  /// No description provided for @emberSettingsLocalProxy.
  ///
  /// In en, this message translates to:
  /// **'Local proxy'**
  String get emberSettingsLocalProxy;

  /// No description provided for @emberSettingsLongPressTheApp.
  ///
  /// In en, this message translates to:
  /// **'Long-press the app icon to connect straight to a starred config'**
  String get emberSettingsLongPressTheApp;

  /// No description provided for @emberSettingsMuxConcurrency.
  ///
  /// In en, this message translates to:
  /// **'Mux concurrency'**
  String get emberSettingsMuxConcurrency;

  /// No description provided for @emberSettingsNamesUnsupportedProtocolsAt.
  ///
  /// In en, this message translates to:
  /// **'Names unsupported protocols at import and warns about local endpoints and tracker-shaped link payloads. Warns — never blocks'**
  String get emberSettingsNamesUnsupportedProtocolsAt;

  /// No description provided for @emberSettingsNoConfigSelected.
  ///
  /// In en, this message translates to:
  /// **'No config selected'**
  String get emberSettingsNoConfigSelected;

  /// No description provided for @emberSettingsNoProblemsRecordedToday.
  ///
  /// In en, this message translates to:
  /// **'No problems recorded today'**
  String get emberSettingsNoProblemsRecordedToday;

  /// No description provided for @emberSettingsNoiseDecoyHysteria2.
  ///
  /// In en, this message translates to:
  /// **'Noise decoy (Hysteria2)'**
  String get emberSettingsNoiseDecoyHysteria2;

  /// No description provided for @emberSettingsNotCheckedYet.
  ///
  /// In en, this message translates to:
  /// **'Not checked yet'**
  String get emberSettingsNotCheckedYet;

  /// No description provided for @emberSettingsNotDownloadedYetUntil.
  ///
  /// In en, this message translates to:
  /// **'Not downloaded yet — until they arrive, every destination rides the proxy. The app retries automatically.'**
  String get emberSettingsNotDownloadedYetUntil;

  /// No description provided for @emberSettingsNothingQuarantined.
  ///
  /// In en, this message translates to:
  /// **'Nothing quarantined'**
  String get emberSettingsNothingQuarantined;

  /// No description provided for @emberSettingsNotificationActions.
  ///
  /// In en, this message translates to:
  /// **'Notification actions'**
  String get emberSettingsNotificationActions;

  /// No description provided for @emberSettingsOffAFailedConnect.
  ///
  /// In en, this message translates to:
  /// **'Off — a failed connect stays failed'**
  String get emberSettingsOffAFailedConnect;

  /// No description provided for @emberSettingsOffNothingIsRecorded.
  ///
  /// In en, this message translates to:
  /// **'Off — nothing is recorded'**
  String get emberSettingsOffNothingIsRecorded;

  /// No description provided for @emberSettingsOffSessionsAreNot.
  ///
  /// In en, this message translates to:
  /// **'Off — sessions are not capped'**
  String get emberSettingsOffSessionsAreNot;

  /// No description provided for @emberSettingsOffSetADonor.
  ///
  /// In en, this message translates to:
  /// **'Off — set a donor in Account to fetch the pass'**
  String get emberSettingsOffSetADonor;

  /// No description provided for @emberSettingsOffSetAPin.
  ///
  /// In en, this message translates to:
  /// **'Off — set a PIN to gate the app'**
  String get emberSettingsOffSetAPin;

  /// No description provided for @emberSettingsOffTheLauncherShows.
  ///
  /// In en, this message translates to:
  /// **'Off — the launcher shows the Ember icon'**
  String get emberSettingsOffTheLauncherShows;

  /// No description provided for @emberSettingsOn.
  ///
  /// In en, this message translates to:
  /// **'On — {value}'**
  String emberSettingsOn(String value);

  /// No description provided for @emberSettingsOnAFailedConnect.
  ///
  /// In en, this message translates to:
  /// **'On a failed connect, try the next server in the same location right away'**
  String get emberSettingsOnAFailedConnect;

  /// No description provided for @emberSettingsOnAPinIs.
  ///
  /// In en, this message translates to:
  /// **'On — a PIN is asked when the app opens'**
  String get emberSettingsOnAPinIs;

  /// No description provided for @emberSettingsOnBootUntrustedWi.
  ///
  /// In en, this message translates to:
  /// **'On — boot, untrusted Wi-Fi, network change'**
  String get emberSettingsOnBootUntrustedWi;

  /// No description provided for @emberSettingsOnDemand.
  ///
  /// In en, this message translates to:
  /// **'On demand'**
  String get emberSettingsOnDemand;

  /// No description provided for @emberSettingsOnMobileData.
  ///
  /// In en, this message translates to:
  /// **'On mobile data'**
  String get emberSettingsOnMobileData;

  /// No description provided for @emberSettingsOnPinOrBiometrics.
  ///
  /// In en, this message translates to:
  /// **'On — PIN or biometrics asked when the app opens'**
  String get emberSettingsOnPinOrBiometrics;

  /// No description provided for @emberSettingsOnProblemsAreJournaled.
  ///
  /// In en, this message translates to:
  /// **'On — problems are journaled for the daily digest'**
  String get emberSettingsOnProblemsAreJournaled;

  /// No description provided for @emberSettingsOnTheLauncherShows.
  ///
  /// In en, this message translates to:
  /// **'On — the launcher shows a plain \"Notes\" icon'**
  String get emberSettingsOnTheLauncherShows;

  /// No description provided for @emberSettingsOnWiFi.
  ///
  /// In en, this message translates to:
  /// **'On Wi-Fi'**
  String get emberSettingsOnWiFi;

  /// No description provided for @emberSettingsOnePerLineName.
  ///
  /// In en, this message translates to:
  /// **'One per line: name = IP. Answered by the tunnel’s DNS before any resolver is asked.'**
  String get emberSettingsOnePerLineName;

  /// No description provided for @emberSettingsOneTapRoutingExceptions.
  ///
  /// In en, this message translates to:
  /// **'One-tap routing exceptions for known services'**
  String get emberSettingsOneTapRoutingExceptions;

  /// No description provided for @emberSettingsOpenTheSenpaiScanner.
  ///
  /// In en, this message translates to:
  /// **'Open the Senpai scanner'**
  String get emberSettingsOpenTheSenpaiScanner;

  /// No description provided for @emberSettingsOpenTheStrategyLab.
  ///
  /// In en, this message translates to:
  /// **'Open the Strategy Lab'**
  String get emberSettingsOpenTheStrategyLab;

  /// No description provided for @emberSettingsOtherDevicesMustLog.
  ///
  /// In en, this message translates to:
  /// **'Other devices must log in to use the tunnel'**
  String get emberSettingsOtherDevicesMustLog;

  /// No description provided for @emberSettingsOtherDevicesOnYour.
  ///
  /// In en, this message translates to:
  /// **'Other devices on your Wi-Fi can use this tunnel as a proxy. Applies at next connect.'**
  String get emberSettingsOtherDevicesOnYour;

  /// No description provided for @emberSettingsPanelLocationsExitsAnd.
  ///
  /// In en, this message translates to:
  /// **'Panel locations, exits and connect'**
  String get emberSettingsPanelLocationsExitsAnd;

  /// No description provided for @emberSettingsPanelsWillSeeA.
  ///
  /// In en, this message translates to:
  /// **'Panels will see a new device'**
  String get emberSettingsPanelsWillSeeA;

  /// No description provided for @emberSettingsPerServiceExceptions.
  ///
  /// In en, this message translates to:
  /// **'Per-service exceptions'**
  String get emberSettingsPerServiceExceptions;

  /// No description provided for @emberSettingsPingSweepAutoCut.
  ///
  /// In en, this message translates to:
  /// **'Ping sweep & auto-cut'**
  String get emberSettingsPingSweepAutoCut;

  /// No description provided for @emberSettingsPreResolveSubscriptionServers.
  ///
  /// In en, this message translates to:
  /// **'Pre-resolve subscription servers'**
  String get emberSettingsPreResolveSubscriptionServers;

  /// No description provided for @emberSettingsPriorityFailover.
  ///
  /// In en, this message translates to:
  /// **'Priority failover: {name}'**
  String emberSettingsPriorityFailover(String name);

  /// No description provided for @emberSettingsPrivacySync.
  ///
  /// In en, this message translates to:
  /// **'Privacy & sync'**
  String get emberSettingsPrivacySync;

  /// No description provided for @emberSettingsProbesLabCandidatesFour.
  ///
  /// In en, this message translates to:
  /// **'Probes Lab candidates four at a time instead of one by one — faster, and the cores contend'**
  String get emberSettingsProbesLabCandidatesFour;

  /// No description provided for @emberSettingsProbesThePathBefore.
  ///
  /// In en, this message translates to:
  /// **'Probes the path before connecting and uses the largest MTU that answers'**
  String get emberSettingsProbesThePathBefore;

  /// No description provided for @emberSettingsProbesThePathBefore2.
  ///
  /// In en, this message translates to:
  /// **'Probes the path before connecting and uses the largest MTU that answers — last found {autoMtuFound}'**
  String emberSettingsProbesThePathBefore2(String autoMtuFound);

  /// No description provided for @emberSettingsProblemRecordedToday.
  ///
  /// In en, this message translates to:
  /// **'{latDigits} problem{value} recorded today'**
  String emberSettingsProblemRecordedToday(String latDigits, String value);

  /// No description provided for @emberSettingsProfilesInside.
  ///
  /// In en, this message translates to:
  /// **'Profiles inside'**
  String get emberSettingsProfilesInside;

  /// No description provided for @emberSettingsProviderDnsForServers.
  ///
  /// In en, this message translates to:
  /// **'Provider DNS for servers'**
  String get emberSettingsProviderDnsForServers;

  /// No description provided for @emberSettingsQuarantineList.
  ///
  /// In en, this message translates to:
  /// **'Quarantine list'**
  String get emberSettingsQuarantineList;

  /// No description provided for @emberSettingsRaceTheFallbackGroup.
  ///
  /// In en, this message translates to:
  /// **'Race the fallback group\'s endpoints in parallel and dial the first that answers'**
  String get emberSettingsRaceTheFallbackGroup;

  /// No description provided for @emberSettingsRalysndEmberBuild.
  ///
  /// In en, this message translates to:
  /// **'Ralysnd Ember {appVersion} • build {latDigits}'**
  String emberSettingsRalysndEmberBuild(String appVersion, String latDigits);

  /// No description provided for @emberSettingsRandomizedFragmentGeometry.
  ///
  /// In en, this message translates to:
  /// **'Randomized fragment geometry'**
  String get emberSettingsRandomizedFragmentGeometry;

  /// No description provided for @emberSettingsReChecksTheExit.
  ///
  /// In en, this message translates to:
  /// **'Re-checks the exit every minute while connected and journals a mid-session exit move'**
  String get emberSettingsReChecksTheExit;

  /// No description provided for @emberSettingsReTestEveryConfig.
  ///
  /// In en, this message translates to:
  /// **'Re-test the selected subscription with the real delay test on a schedule while the app runs'**
  String get emberSettingsReTestEveryConfig;

  /// No description provided for @emberSettingsReceiveFromAnotherDevice.
  ///
  /// In en, this message translates to:
  /// **'Receive from another device'**
  String get emberSettingsReceiveFromAnotherDevice;

  /// No description provided for @emberSettingsReconnectAttempts.
  ///
  /// In en, this message translates to:
  /// **'Reconnect attempts'**
  String get emberSettingsReconnectAttempts;

  /// No description provided for @emberSettingsReconnectDelay.
  ///
  /// In en, this message translates to:
  /// **'Reconnect delay'**
  String get emberSettingsReconnectDelay;

  /// No description provided for @emberSettingsRecordEachConfigS.
  ///
  /// In en, this message translates to:
  /// **'Record each config\'s traffic by the hour, for the chart below'**
  String get emberSettingsRecordEachConfigS;

  /// No description provided for @emberSettingsRegenerateDeviceId.
  ///
  /// In en, this message translates to:
  /// **'Regenerate device ID'**
  String get emberSettingsRegenerateDeviceId;

  /// No description provided for @emberSettingsRegionhopServerPsiphonExits.
  ///
  /// In en, this message translates to:
  /// **'RegionHop (server Psiphon exits)'**
  String get emberSettingsRegionhopServerPsiphonExits;

  /// No description provided for @emberSettingsReleaseIsPublishedBut.
  ///
  /// In en, this message translates to:
  /// **'Release {value} is published, but its version tag has no build number to compare with yours'**
  String emberSettingsReleaseIsPublishedBut(String value);

  /// No description provided for @emberSettingsRequireALoginOn.
  ///
  /// In en, this message translates to:
  /// **'Require a login on this device'**
  String get emberSettingsRequireALoginOn;

  /// No description provided for @emberSettingsRequireUsernameAndPassword.
  ///
  /// In en, this message translates to:
  /// **'Require username and password'**
  String get emberSettingsRequireUsernameAndPassword;

  /// No description provided for @emberSettingsResidentialExitsAddAn.
  ///
  /// In en, this message translates to:
  /// **'Residential exits — add an account'**
  String get emberSettingsResidentialExitsAddAn;

  /// No description provided for @emberSettingsResilientSubscriptionDownload.
  ///
  /// In en, this message translates to:
  /// **'Resilient subscription download'**
  String get emberSettingsResilientSubscriptionDownload;

  /// No description provided for @emberSettingsResolutionOrder.
  ///
  /// In en, this message translates to:
  /// **'Resolution order: {primaryResolver}{value}'**
  String emberSettingsResolutionOrder(String primaryResolver, String value);

  /// No description provided for @emberSettingsResolveASubscriptionS.
  ///
  /// In en, this message translates to:
  /// **'Resolve a subscription\'s server names through the DNS set on that subscription (in its editor), not the network\'s resolver'**
  String get emberSettingsResolveASubscriptionS;

  /// No description provided for @emberSettingsResolveThroughAdguardS.
  ///
  /// In en, this message translates to:
  /// **'Resolve through AdGuard’s filtering DNS'**
  String get emberSettingsResolveThroughAdguardS;

  /// No description provided for @emberSettingsResumeDownload.
  ///
  /// In en, this message translates to:
  /// **'Resume download'**
  String get emberSettingsResumeDownload;

  /// No description provided for @emberSettingsRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get emberSettingsRetry;

  /// No description provided for @emberSettingsReuseTunOnReconnect.
  ///
  /// In en, this message translates to:
  /// **'Reuse TUN on reconnect'**
  String get emberSettingsReuseTunOnReconnect;

  /// No description provided for @emberSettingsL3Bridge.
  ///
  /// In en, this message translates to:
  /// **'L3 bridge (WireGuard / Tailscale)'**
  String get emberSettingsL3Bridge;

  /// No description provided for @emberSettingsL3BridgeOnlyWireguardTailscale.
  ///
  /// In en, this message translates to:
  /// **'WireGuard / Tailscale only — forwards TUN traffic at L3, no SOCKS hop'**
  String get emberSettingsL3BridgeOnlyWireguardTailscale;

  /// No description provided for @emberSettingsRotateTlsFingerprint.
  ///
  /// In en, this message translates to:
  /// **'Rotate TLS fingerprint'**
  String get emberSettingsRotateTlsFingerprint;

  /// No description provided for @emberSettingsRoutingByNetworkType.
  ///
  /// In en, this message translates to:
  /// **'Routing by network type'**
  String get emberSettingsRoutingByNetworkType;

  /// No description provided for @emberSettingsRoutingLists.
  ///
  /// In en, this message translates to:
  /// **'Routing lists'**
  String get emberSettingsRoutingLists;

  /// No description provided for @emberSettingsRoutingPresetForMobile.
  ///
  /// In en, this message translates to:
  /// **'Routing preset for mobile networks'**
  String get emberSettingsRoutingPresetForMobile;

  /// No description provided for @emberSettingsRoutingPresetForWi.
  ///
  /// In en, this message translates to:
  /// **'Routing preset for Wi-Fi networks'**
  String get emberSettingsRoutingPresetForWi;

  /// No description provided for @emberSettingsRule.
  ///
  /// In en, this message translates to:
  /// **'{length} rule{value}'**
  String emberSettingsRule(String length, String value);

  /// No description provided for @emberSettingsRuleSetImport.
  ///
  /// In en, this message translates to:
  /// **'Rule-set import'**
  String get emberSettingsRuleSetImport;

  /// No description provided for @emberSettingsRunDiscoverySeeRemembered.
  ///
  /// In en, this message translates to:
  /// **'Run discovery, see remembered networks'**
  String get emberSettingsRunDiscoverySeeRemembered;

  /// No description provided for @emberSettingsRunSniScan.
  ///
  /// In en, this message translates to:
  /// **'Run SNI scan'**
  String get emberSettingsRunSniScan;

  /// No description provided for @emberSettingsSave.
  ///
  /// In en, this message translates to:
  /// **'SAVE'**
  String get emberSettingsSave;

  /// No description provided for @emberSettingsSaveCancelled.
  ///
  /// In en, this message translates to:
  /// **'Save cancelled'**
  String get emberSettingsSaveCancelled;

  /// No description provided for @emberSettingsSaveToFile.
  ///
  /// In en, this message translates to:
  /// **'Save to file'**
  String get emberSettingsSaveToFile;

  /// No description provided for @emberSettingsSavedChain.
  ///
  /// In en, this message translates to:
  /// **'{latDigits} saved chain{value}'**
  String emberSettingsSavedChain(String latDigits, String value);

  /// No description provided for @emberSettingsScanResumeImportTop.
  ///
  /// In en, this message translates to:
  /// **'Scan, resume, import top results'**
  String get emberSettingsScanResumeImportTop;

  /// No description provided for @emberSettingsScheduledConfigHealthTest.
  ///
  /// In en, this message translates to:
  /// **'Scheduled config health test'**
  String get emberSettingsScheduledConfigHealthTest;

  /// No description provided for @emberSettingsScheduledTestInterval.
  ///
  /// In en, this message translates to:
  /// **'Scheduled test interval'**
  String get emberSettingsScheduledTestInterval;

  /// No description provided for @emberSettingsScheduledTestIntervalMinutes.
  ///
  /// In en, this message translates to:
  /// **'Scheduled test interval (minutes)'**
  String get emberSettingsScheduledTestIntervalMinutes;

  /// No description provided for @emberSettingsScheduledTests.
  ///
  /// In en, this message translates to:
  /// **'Scheduled tests'**
  String get emberSettingsScheduledTests;

  /// No description provided for @emberSettingsSecondsWithoutDownlinkBefore.
  ///
  /// In en, this message translates to:
  /// **'{stallFailoverSeconds} seconds without downlink before the move'**
  String emberSettingsSecondsWithoutDownlinkBefore(String stallFailoverSeconds);

  /// No description provided for @emberSettingsSelected.
  ///
  /// In en, this message translates to:
  /// **'SELECTED'**
  String get emberSettingsSelected;

  /// No description provided for @emberSettingsSelectedOnly.
  ///
  /// In en, this message translates to:
  /// **'Selected only'**
  String get emberSettingsSelectedOnly;

  /// No description provided for @emberSettingsSelfHealingBalancerPools.
  ///
  /// In en, this message translates to:
  /// **'Self-healing balancer pools'**
  String get emberSettingsSelfHealingBalancerPools;

  /// No description provided for @emberSettingsSendThisDeviceS.
  ///
  /// In en, this message translates to:
  /// **'Send this device\'s stable ID (x-hwid) when fetching subscriptions — some panels require it'**
  String get emberSettingsSendThisDeviceS;

  /// No description provided for @emberSettingsSendsMatchesTo.
  ///
  /// In en, this message translates to:
  /// **'Sends matches to {outboundTag}{value}'**
  String emberSettingsSendsMatchesTo(String outboundTag, String value);

  /// No description provided for @emberSettingsSendsRandomDecoyPackets.
  ///
  /// In en, this message translates to:
  /// **'Sends random decoy packets on the Hysteria2 socket just before the real handshake, so a filter\'s first read is noise. Off: no decoy packets, as before.'**
  String get emberSettingsSendsRandomDecoyPackets;

  /// No description provided for @emberSettingsSenpaiScanner.
  ///
  /// In en, this message translates to:
  /// **'Senpai scanner'**
  String get emberSettingsSenpaiScanner;

  /// No description provided for @emberSettingsServesShadowsocksConfigsWhose.
  ///
  /// In en, this message translates to:
  /// **'Serves Shadowsocks configs whose link carries a shadow-tls plugin through the sing-box engine, with the TLS front applied (TCP only — ShadowTLS cannot relay UDP). Off: those configs connect without the plugin, as before.'**
  String get emberSettingsServesShadowsocksConfigsWhose;

  /// No description provided for @emberSettingsServesSshConfigsThrough.
  ///
  /// In en, this message translates to:
  /// **'Serves ssh:// configs through the sidecar (TCP only). Off: an SSH config refuses in plain words'**
  String get emberSettingsServesSshConfigsThrough;

  /// No description provided for @emberSettingsServesSudokuProfilesThrough.
  ///
  /// In en, this message translates to:
  /// **'Serves Sudoku profiles through the bundled Sudoku engine. Sudoku exists only in Hiddify\'s sing-box fork, so it rides its own engine binary. Off: a Sudoku profile will not connect.'**
  String get emberSettingsServesSudokuProfilesThrough;

  /// No description provided for @emberSettingsSessionDataBudget.
  ///
  /// In en, this message translates to:
  /// **'Session data budget'**
  String get emberSettingsSessionDataBudget;

  /// No description provided for @emberSettingsSetUpEncryptedBackup.
  ///
  /// In en, this message translates to:
  /// **'Set up — encrypted backup in your own gist'**
  String get emberSettingsSetUpEncryptedBackup;

  /// No description provided for @emberSettingsSetUpThePanel.
  ///
  /// In en, this message translates to:
  /// **'Set up the panel connection'**
  String get emberSettingsSetUpThePanel;

  /// No description provided for @emberSettingsSettings.
  ///
  /// In en, this message translates to:
  /// **'{name} settings'**
  String emberSettingsSettings(String name);

  /// No description provided for @emberSettingsSettingsAreKeptOnly.
  ///
  /// In en, this message translates to:
  /// **'Settings are kept only until the app closes. ({saveError})'**
  String emberSettingsSettingsAreKeptOnly(String saveError);

  /// No description provided for @emberSettingsSettingsNotSaving.
  ///
  /// In en, this message translates to:
  /// **'Settings not saving'**
  String get emberSettingsSettingsNotSaving;

  /// No description provided for @emberSettingsSettingsProtected.
  ///
  /// In en, this message translates to:
  /// **'Settings protected'**
  String get emberSettingsSettingsProtected;

  /// No description provided for @emberSettingsSettingsRecovered.
  ///
  /// In en, this message translates to:
  /// **'Settings recovered'**
  String get emberSettingsSettingsRecovered;

  /// No description provided for @emberSettingsShadowtlsFrontingShadowsocks.
  ///
  /// In en, this message translates to:
  /// **'ShadowTLS fronting (Shadowsocks)'**
  String get emberSettingsShadowtlsFrontingShadowsocks;

  /// No description provided for @emberSettingsShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get emberSettingsShare;

  /// No description provided for @emberSettingsShareOnLocalNetwork.
  ///
  /// In en, this message translates to:
  /// **'Share on local network'**
  String get emberSettingsShareOnLocalNetwork;

  /// No description provided for @emberSettingsShowLess.
  ///
  /// In en, this message translates to:
  /// **'Show less'**
  String get emberSettingsShowLess;

  /// No description provided for @emberSettingsShowMore.
  ///
  /// In en, this message translates to:
  /// **'Show more'**
  String get emberSettingsShowMore;

  /// No description provided for @emberSettingsSidecarFaultIsolation.
  ///
  /// In en, this message translates to:
  /// **'Sidecar fault isolation'**
  String get emberSettingsSidecarFaultIsolation;

  /// No description provided for @emberSettingsSmartDialRacing.
  ///
  /// In en, this message translates to:
  /// **'Smart dial racing'**
  String get emberSettingsSmartDialRacing;

  /// No description provided for @emberSettingsSmartGroupRules.
  ///
  /// In en, this message translates to:
  /// **'Smart group rules'**
  String get emberSettingsSmartGroupRules;

  /// No description provided for @emberSettingsSmartGroups.
  ///
  /// In en, this message translates to:
  /// **'Smart groups'**
  String get emberSettingsSmartGroups;

  /// No description provided for @emberSettingsSniSpoofingRules.
  ///
  /// In en, this message translates to:
  /// **'SNI spoofing rules'**
  String get emberSettingsSniSpoofingRules;

  /// No description provided for @emberSettingsSniSpoofingSingBox.
  ///
  /// In en, this message translates to:
  /// **'SNI spoofing (sing-box engine)'**
  String get emberSettingsSniSpoofingSingBox;

  /// No description provided for @emberSettingsSniffHttp.
  ///
  /// In en, this message translates to:
  /// **'Sniff HTTP'**
  String get emberSettingsSniffHttp;

  /// No description provided for @emberSettingsSniffQuic.
  ///
  /// In en, this message translates to:
  /// **'Sniff QUIC'**
  String get emberSettingsSniffQuic;

  /// No description provided for @emberSettingsSniffRouteOnly.
  ///
  /// In en, this message translates to:
  /// **'Sniff for routing only (battery)'**
  String get emberSettingsSniffRouteOnly;

  /// No description provided for @emberSettingsSniffRouteOnlySub.
  ///
  /// In en, this message translates to:
  /// **'Domain routing still sees the sniffed name, but dialing keeps the original IP instead of re-resolving every flow; off by default'**
  String get emberSettingsSniffRouteOnlySub;

  /// No description provided for @emberSettingsSniffTls.
  ///
  /// In en, this message translates to:
  /// **'Sniff TLS'**
  String get emberSettingsSniffTls;

  /// No description provided for @emberSettingsSniffGuard.
  ///
  /// In en, this message translates to:
  /// **'Sniff guard'**
  String get emberSettingsSniffGuard;

  /// No description provided for @emberSettingsSniffGuardCaption.
  ///
  /// In en, this message translates to:
  /// **'Hide the first TLS and QUIC handshake packet from relays that redirect by SNI, learning per path which relays need it; off by default'**
  String get emberSettingsSniffGuardCaption;

  /// No description provided for @emberSettingsSniffGuardRememberRelays.
  ///
  /// In en, this message translates to:
  /// **'Remember guarded relays'**
  String get emberSettingsSniffGuardRememberRelays;

  /// No description provided for @emberSettingsSniffGuardRememberCaption.
  ///
  /// In en, this message translates to:
  /// **'Keep the learned list of guarded relays across restarts; off by default'**
  String get emberSettingsSniffGuardRememberCaption;

  /// No description provided for @emberSettingsSniffGuardMaskedSniOnly.
  ///
  /// In en, this message translates to:
  /// **'Only masked-SNI profiles'**
  String get emberSettingsSniffGuardMaskedSniOnly;

  /// No description provided for @emberSettingsSniffGuardMaskedSniOnlyCaption.
  ///
  /// In en, this message translates to:
  /// **'Apply the guard only to profiles whose SNI is set and differs from the server address; on by default'**
  String get emberSettingsSniffGuardMaskedSniOnlyCaption;

  /// No description provided for @emberSettingsSpeedInNotification.
  ///
  /// In en, this message translates to:
  /// **'Speed in notification'**
  String get emberSettingsSpeedInNotification;

  /// No description provided for @emberSettingsSplitLengthInBytes.
  ///
  /// In en, this message translates to:
  /// **'Split length in bytes'**
  String get emberSettingsSplitLengthInBytes;

  /// No description provided for @emberSettingsSplitsTheTlsHello.
  ///
  /// In en, this message translates to:
  /// **'Splits the TLS hello across fragments on handshakes the sing-box engine terminates (TUIC, AnyTLS, Snell, Naive and diverted configs). Off: those hellos travel whole, as before.'**
  String get emberSettingsSplitsTheTlsHello;

  /// No description provided for @emberSettingsSshEngine.
  ///
  /// In en, this message translates to:
  /// **'SSH engine'**
  String get emberSettingsSshEngine;

  /// No description provided for @emberSettingsStableTheLatestFinished.
  ///
  /// In en, this message translates to:
  /// **'Stable — the latest finished release'**
  String get emberSettingsStableTheLatestFinished;

  /// No description provided for @emberSettingsStagedChecksWithThe.
  ///
  /// In en, this message translates to:
  /// **'Staged checks with the remedy for the first failed step'**
  String get emberSettingsStagedChecksWithThe;

  /// No description provided for @emberSettingsStallFailover.
  ///
  /// In en, this message translates to:
  /// **'Stall failover'**
  String get emberSettingsStallFailover;

  /// No description provided for @emberSettingsStallFailoverWindow.
  ///
  /// In en, this message translates to:
  /// **'Stall failover window'**
  String get emberSettingsStallFailoverWindow;

  /// No description provided for @emberSettingsStallFailoverWindowSeconds.
  ///
  /// In en, this message translates to:
  /// **'Stall failover window (seconds)'**
  String get emberSettingsStallFailoverWindowSeconds;

  /// No description provided for @emberSettingsStallWatchdog.
  ///
  /// In en, this message translates to:
  /// **'Stall watchdog'**
  String get emberSettingsStallWatchdog;

  /// No description provided for @emberSettingsStopVpnWhenThe.
  ///
  /// In en, this message translates to:
  /// **'Stop VPN when the screen turns off'**
  String get emberSettingsStopVpnWhenThe;

  /// No description provided for @emberSettingsStunNatTest.
  ///
  /// In en, this message translates to:
  /// **'STUN / NAT test'**
  String get emberSettingsStunNatTest;

  /// No description provided for @emberSettingsSubscriptionRefresh.
  ///
  /// In en, this message translates to:
  /// **'Subscription refresh'**
  String get emberSettingsSubscriptionRefresh;

  /// No description provided for @emberSettingsSubscriptionRefreshesTheApp.
  ///
  /// In en, this message translates to:
  /// **'Subscription refreshes, the app update check and RegionHop panel calls ride the running tunnel instead of the open network'**
  String get emberSettingsSubscriptionRefreshesTheApp;

  /// No description provided for @emberSettingsSubscriptionsInside.
  ///
  /// In en, this message translates to:
  /// **'Subscriptions inside'**
  String get emberSettingsSubscriptionsInside;

  /// No description provided for @emberSettingsSudokuHiddifyEngine.
  ///
  /// In en, this message translates to:
  /// **'Sudoku (Hiddify engine)'**
  String get emberSettingsSudokuHiddifyEngine;

  /// No description provided for @emberSettingsSweepCutThreshold.
  ///
  /// In en, this message translates to:
  /// **'Sweep cut threshold'**
  String get emberSettingsSweepCutThreshold;

  /// No description provided for @emberSettingsSweepCutThresholdSweeps.
  ///
  /// In en, this message translates to:
  /// **'Sweep cut threshold (sweeps)'**
  String get emberSettingsSweepCutThresholdSweeps;

  /// No description provided for @emberSettingsSweepsADelayTest.
  ///
  /// In en, this message translates to:
  /// **'Sweeps a delay test over every config (hourly while on); configs that keep not answering are cut to the quarantine list — restorable, never deleted'**
  String get emberSettingsSweepsADelayTest;

  /// No description provided for @emberSettingsSyncViaGithub.
  ///
  /// In en, this message translates to:
  /// **'Sync via GitHub'**
  String get emberSettingsSyncViaGithub;

  /// No description provided for @emberSettingsGroupPingParallelism.
  ///
  /// In en, this message translates to:
  /// **'Group ping parallelism'**
  String get emberSettingsGroupPingParallelism;

  /// No description provided for @emberSettingsTestWhichEvasionStrategy.
  ///
  /// In en, this message translates to:
  /// **'Test which evasion strategy carries traffic on this network, remember the winner per network, and dial it first there'**
  String get emberSettingsTestWhichEvasionStrategy;

  /// No description provided for @emberSettingsText.
  ///
  /// In en, this message translates to:
  /// **'{restoreOk} {value}{value2}'**
  String emberSettingsText(String restoreOk, String value, String value2);

  /// No description provided for @emberSettingsThatIsNotAn.
  ///
  /// In en, this message translates to:
  /// **'That is not an http(s) URL.'**
  String get emberSettingsThatIsNotAn;

  /// No description provided for @emberSettingsTheAssistantMayAlso.
  ///
  /// In en, this message translates to:
  /// **'The assistant may also act on what it finds (for example switch the exit) — off, it only reports'**
  String get emberSettingsTheAssistantMayAlso;

  /// No description provided for @emberSettingsTheAssistantMayRun.
  ///
  /// In en, this message translates to:
  /// **'The assistant may run read-only diagnostics (DNS, TCP, TLS and exit checks)'**
  String get emberSettingsTheAssistantMayRun;

  /// No description provided for @emberSettingsTheBackupCouldNot.
  ///
  /// In en, this message translates to:
  /// **'The backup could not be created.'**
  String get emberSettingsTheBackupCouldNot;

  /// No description provided for @emberSettingsTheConnectionModeDid.
  ///
  /// In en, this message translates to:
  /// **'The connection mode did not change: {value}'**
  String emberSettingsTheConnectionModeDid(String value);

  /// No description provided for @emberSettingsTheCoreDidNot.
  ///
  /// In en, this message translates to:
  /// **'The core did not accept that change: {value}'**
  String emberSettingsTheCoreDidNot(String value);

  /// No description provided for @emberSettingsTheCoreReResolves.
  ///
  /// In en, this message translates to:
  /// **'The core re-resolves every name instead of serving its cache'**
  String get emberSettingsTheCoreReResolves;

  /// No description provided for @emberSettingsTheFileIsStill.
  ///
  /// In en, this message translates to:
  /// **'The file is still there, so Ember is not overwriting it — your settings are safe, but changes will not be saved until the app restarts and can read the file.'**
  String get emberSettingsTheFileIsStill;

  /// No description provided for @emberSettingsTheFragmentLengthAnd.
  ///
  /// In en, this message translates to:
  /// **'The fragment length and interval above become ranges (half to double); the core picks a fresh cut per connection. Off: the fixed values are used, as before.'**
  String get emberSettingsTheFragmentLengthAnd;

  /// No description provided for @emberSettingsTheGuardianPassIs.
  ///
  /// In en, this message translates to:
  /// **'The Guardian pass is ready'**
  String get emberSettingsTheGuardianPassIs;

  /// No description provided for @emberSettingsTheGuidedConnectionCheck.
  ///
  /// In en, this message translates to:
  /// **'The guided connection check also asks two public STUN servers for the mapped address through a throwaway core and classifies the NAT (cone, symmetric, or UDP-blocked)'**
  String get emberSettingsTheGuidedConnectionCheck;

  /// No description provided for @emberSettingsTheLocalSocksAnd.
  ///
  /// In en, this message translates to:
  /// **'The local SOCKS and HTTP proxies ask for a username and password. The LAN sharing login above stays separate.'**
  String get emberSettingsTheLocalSocksAnd;

  /// No description provided for @emberSettingsTheLogsPageOffers.
  ///
  /// In en, this message translates to:
  /// **'The Logs page offers a row that serves the problem report (never raw logs) on this network behind a one-time QR code, only while its dialog is open'**
  String get emberSettingsTheLogsPageOffers;

  /// No description provided for @emberSettingsTheNotificationSettingDid.
  ///
  /// In en, this message translates to:
  /// **'The notification setting did not change'**
  String get emberSettingsTheNotificationSettingDid;

  /// No description provided for @emberSettingsThePassCouldNot.
  ///
  /// In en, this message translates to:
  /// **'The pass could not be fetched'**
  String get emberSettingsThePassCouldNot;

  /// No description provided for @emberSettingsTheRuleSetCould.
  ///
  /// In en, this message translates to:
  /// **'The rule-set could not be imported: {value}'**
  String emberSettingsTheRuleSetCould(String value);

  /// No description provided for @emberSettingsTheRuleSetServer.
  ///
  /// In en, this message translates to:
  /// **'The rule-set server answered HTTP {statusCode}.'**
  String emberSettingsTheRuleSetServer(String statusCode);

  /// No description provided for @emberSettingsTheWarpPageOffers.
  ///
  /// In en, this message translates to:
  /// **'The WARP page offers a Quick start button that registers both WARP slots, scans their endpoints and pins the winners in one go'**
  String get emberSettingsTheWarpPageOffers;

  /// No description provided for @emberSettingsTheseSectionsCouldNot.
  ///
  /// In en, this message translates to:
  /// **'{restoreOk} These sections could not be applied: {value}.'**
  String emberSettingsTheseSectionsCouldNot(String restoreOk, String value);

  /// No description provided for @emberSettingsThisGroupConnectsIn.
  ///
  /// In en, this message translates to:
  /// **'This group connects in list order — the first listed member that connects is used — and a running session moves back to an earlier member when it recovers'**
  String get emberSettingsThisGroupConnectsIn;

  /// No description provided for @emberSettingsTlsFragmentationSingBox.
  ///
  /// In en, this message translates to:
  /// **'TLS fragmentation (sing-box engine)'**
  String get emberSettingsTlsFragmentationSingBox;

  /// No description provided for @emberSettingsTodayu2019sProblemReport.
  ///
  /// In en, this message translates to:
  /// **'Today’s problem report'**
  String get emberSettingsTodayu2019sProblemReport;

  /// No description provided for @emberSettingsTrafficChart.
  ///
  /// In en, this message translates to:
  /// **'Traffic chart'**
  String get emberSettingsTrafficChart;

  /// No description provided for @emberSettingsTrafficGroups.
  ///
  /// In en, this message translates to:
  /// **'Traffic & groups'**
  String get emberSettingsTrafficGroups;

  /// No description provided for @emberSettingsTrafficHistory.
  ///
  /// In en, this message translates to:
  /// **'Traffic history'**
  String get emberSettingsTrafficHistory;

  /// No description provided for @emberSettingsTransferToAnotherDevice.
  ///
  /// In en, this message translates to:
  /// **'Transfer to another device'**
  String get emberSettingsTransferToAnotherDevice;

  /// No description provided for @emberSettingsTriesBeforeGivingUp.
  ///
  /// In en, this message translates to:
  /// **'Tries before giving up and waiting for you'**
  String get emberSettingsTriesBeforeGivingUp;

  /// No description provided for @emberSettingsTunnelBridge.
  ///
  /// In en, this message translates to:
  /// **'Tunnel bridge'**
  String get emberSettingsTunnelBridge;

  /// No description provided for @emberSettingsTunnelMtu.
  ///
  /// In en, this message translates to:
  /// **'Tunnel MTU'**
  String get emberSettingsTunnelMtu;

  /// No description provided for @emberSettingsUdpNotice.
  ///
  /// In en, this message translates to:
  /// **'UDP notice'**
  String get emberSettingsUdpNotice;

  /// No description provided for @emberSettingsUnnamedRule.
  ///
  /// In en, this message translates to:
  /// **'Unnamed rule'**
  String get emberSettingsUnnamedRule;

  /// No description provided for @emberSettingsUpdateChannel.
  ///
  /// In en, this message translates to:
  /// **'Update channel'**
  String get emberSettingsUpdateChannel;

  /// No description provided for @emberSettingsUseADifferentRouting.
  ///
  /// In en, this message translates to:
  /// **'Use a different routing preset on Wi-Fi and on mobile data'**
  String get emberSettingsUseADifferentRouting;

  /// No description provided for @emberSettingsUseAllPeersOf.
  ///
  /// In en, this message translates to:
  /// **'Use all peers of a WireGuard config'**
  String get emberSettingsUseAllPeersOf;

  /// No description provided for @emberSettingsUsedOnlyWhenThe.
  ///
  /// In en, this message translates to:
  /// **'Used only when the main resolver fails'**
  String get emberSettingsUsedOnlyWhenThe;

  /// No description provided for @emberSettingsV4Only.
  ///
  /// In en, this message translates to:
  /// **'V4 only'**
  String get emberSettingsV4Only;

  /// No description provided for @emberSettingsV6First.
  ///
  /// In en, this message translates to:
  /// **'V6 first'**
  String get emberSettingsV6First;

  /// No description provided for @emberSettingsV6Only.
  ///
  /// In en, this message translates to:
  /// **'V6 only'**
  String get emberSettingsV6Only;

  /// No description provided for @emberSettingsVisualRuleBuilder.
  ///
  /// In en, this message translates to:
  /// **'Visual rule builder'**
  String get emberSettingsVisualRuleBuilder;

  /// No description provided for @emberSettingsVisualRules.
  ///
  /// In en, this message translates to:
  /// **'Visual rules'**
  String get emberSettingsVisualRules;

  /// No description provided for @emberSettingsWaitBetweenTheDrop.
  ///
  /// In en, this message translates to:
  /// **'Wait between the drop and the next try'**
  String get emberSettingsWaitBetweenTheDrop;

  /// No description provided for @emberSettingsWarmLatencyTest.
  ///
  /// In en, this message translates to:
  /// **'Warm latency test'**
  String get emberSettingsWarmLatencyTest;

  /// No description provided for @emberSettingsWarnWhenAnApp.
  ///
  /// In en, this message translates to:
  /// **'Warn when an app is picked that cannot use the tunnel’s UDP'**
  String get emberSettingsWarnWhenAnApp;

  /// No description provided for @emberSettingsWarpDeepSearch.
  ///
  /// In en, this message translates to:
  /// **'WARP deep search'**
  String get emberSettingsWarpDeepSearch;

  /// No description provided for @emberSettingsWarpPerNetworkLearning.
  ///
  /// In en, this message translates to:
  /// **'WARP per-network learning'**
  String get emberSettingsWarpPerNetworkLearning;

  /// No description provided for @emberSettingsWarpQuickStart.
  ///
  /// In en, this message translates to:
  /// **'WARP quick start'**
  String get emberSettingsWarpQuickStart;

  /// No description provided for @emberSettingsWhatEachConfigMoved.
  ///
  /// In en, this message translates to:
  /// **'What each config moved, by the hour'**
  String get emberSettingsWhatEachConfigMoved;

  /// No description provided for @emberSettingsWhatNeverTravelsIn.
  ///
  /// In en, this message translates to:
  /// **'What never travels in this backup: OpenVPN usernames and passwords (they stay in this device\'s own vault), your Mozilla account, pass and core settings, Aether identity and scan results, the Lantern server list, the selected OpenVPN profile, traffic history, the battery log and the GitHub token.'**
  String get emberSettingsWhatNeverTravelsIn;

  /// No description provided for @emberSettingsWhatTheOutsideWorld.
  ///
  /// In en, this message translates to:
  /// **'What the outside world sees while you are connected'**
  String get emberSettingsWhatTheOutsideWorld;

  /// No description provided for @emberSettingsWhenAConfFile.
  ///
  /// In en, this message translates to:
  /// **'When a .conf file has several peers, connect with every peer in it'**
  String get emberSettingsWhenAConfFile;

  /// No description provided for @emberSettingsWhenAMozillaSign.
  ///
  /// In en, this message translates to:
  /// **'When a Mozilla sign-in is refused, offer signing in with the browser on the failure screen'**
  String get emberSettingsWhenAMozillaSign;

  /// No description provided for @emberSettingsWhenNothingHasProven.
  ///
  /// In en, this message translates to:
  /// **'When nothing has proven itself on this network yet, a connect first races up to four connection methods (shapes and Lab candidates) through test cores and dials the first that answers and holds; Zapret and sidecar methods never race'**
  String get emberSettingsWhenNothingHasProven;

  /// No description provided for @emberSettingsWhichPacketsToSplit.
  ///
  /// In en, this message translates to:
  /// **'Which packets to split'**
  String get emberSettingsWhichPacketsToSplit;

  /// No description provided for @emberSettingsWhileOnADropped.
  ///
  /// In en, this message translates to:
  /// **'While on, a dropped or failed tunnel blocks all traffic until it reconnects or you disconnect. This covers every engine: V2Ray/WARP, Psiphon, Lantern, OpenVPN, Mozilla, AmneziaWG and URnetwork.'**
  String get emberSettingsWhileOnADropped;

  /// No description provided for @emberSettingsWhitelistSniScan.
  ///
  /// In en, this message translates to:
  /// **'Whitelist SNI scan'**
  String get emberSettingsWhitelistSniScan;

  /// No description provided for @emberSettingsYourOwnJsonMerged.
  ///
  /// In en, this message translates to:
  /// **'Your own JSON, merged into the tunnel config last. Maps merge, lists are added, other values replace. Applies at next connect.'**
  String get emberSettingsYourOwnJsonMerged;

  /// No description provided for @emberSettingsYourOwnServeru2019sPsiphon.
  ///
  /// In en, this message translates to:
  /// **'Your own server’s Psiphon exits, managed from its panel and reached through authenticated relays on the same box. Off: the app never contacts the panel.'**
  String get emberSettingsYourOwnServeru2019sPsiphon;

  /// No description provided for @emberSettingsYourSettingsFileCould.
  ///
  /// In en, this message translates to:
  /// **'Your settings file could not be read'**
  String get emberSettingsYourSettingsFileCould;

  /// No description provided for @emberSettingsYourSettingsFileWas.
  ///
  /// In en, this message translates to:
  /// **'Your settings file was damaged'**
  String get emberSettingsYourSettingsFileWas;

  /// No description provided for @emberShellAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get emberShellAccount;

  /// No description provided for @emberShellActiveConfig.
  ///
  /// In en, this message translates to:
  /// **'ACTIVE CONFIG'**
  String get emberShellActiveConfig;

  /// No description provided for @emberShellAnActionQueuedBehind.
  ///
  /// In en, this message translates to:
  /// **'An action queued behind the lock was skipped — the config you opened comes first.'**
  String get emberShellAnActionQueuedBehind;

  /// No description provided for @emberShellBack.
  ///
  /// In en, this message translates to:
  /// **'BACK'**
  String get emberShellBack;

  /// No description provided for @emberShellBestAvailable.
  ///
  /// In en, this message translates to:
  /// **'Best Available'**
  String get emberShellBestAvailable;

  /// No description provided for @emberShellBootstrapFailed.
  ///
  /// In en, this message translates to:
  /// **'Bootstrap failed'**
  String get emberShellBootstrapFailed;

  /// No description provided for @emberShellCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get emberShellCancel;

  /// No description provided for @emberShellConnectedNotAnswering.
  ///
  /// In en, this message translates to:
  /// **'Connected — not answering'**
  String get emberShellConnectedNotAnswering;

  /// No description provided for @emberShellConnectedVia.
  ///
  /// In en, this message translates to:
  /// **'Connected via {value}'**
  String emberShellConnectedVia(String value);

  /// No description provided for @emberShellEngineSwitchRestartsTunnel.
  ///
  /// In en, this message translates to:
  /// **'Switching engines is a full restart — the current tunnel stops and the new engine connects from scratch.'**
  String get emberShellEngineSwitchRestartsTunnel;

  /// No description provided for @emberShellConnectedViaLantern.
  ///
  /// In en, this message translates to:
  /// **'Connected via Lantern'**
  String get emberShellConnectedViaLantern;

  /// No description provided for @emberShellConnectedViaOpenvpn.
  ///
  /// In en, this message translates to:
  /// **'Connected via OpenVPN'**
  String get emberShellConnectedViaOpenvpn;

  /// No description provided for @emberShellConnectedViaPsiphon.
  ///
  /// In en, this message translates to:
  /// **'Connected via Psiphon'**
  String get emberShellConnectedViaPsiphon;

  /// No description provided for @emberShellConnectedViaUrnetwork.
  ///
  /// In en, this message translates to:
  /// **'Connected via URnetwork'**
  String get emberShellConnectedViaUrnetwork;

  /// No description provided for @emberShellCouldNotDownloadThat.
  ///
  /// In en, this message translates to:
  /// **'Could not download that OpenVPN profile'**
  String get emberShellCouldNotDownloadThat;

  /// No description provided for @emberShellDataBudgetOfMb.
  ///
  /// In en, this message translates to:
  /// **'Data budget: {fmtBytes} of {latDigits} MB used this session'**
  String emberShellDataBudgetOfMb(String fmtBytes, String latDigits);

  /// No description provided for @emberShellDataBudgetReachedDisconnecting.
  ///
  /// In en, this message translates to:
  /// **'Data budget reached — disconnecting.'**
  String get emberShellDataBudgetReachedDisconnecting;

  /// No description provided for @emberShellEmber.
  ///
  /// In en, this message translates to:
  /// **'EMBER'**
  String get emberShellEmber;

  /// No description provided for @emberShellEmergencyConnect.
  ///
  /// In en, this message translates to:
  /// **'Emergency connect'**
  String get emberShellEmergencyConnect;

  /// No description provided for @emberShellEmergencyConnectNeedsEvery.
  ///
  /// In en, this message translates to:
  /// **'Emergency connect needs every engine off — disconnect the running one first.'**
  String get emberShellEmergencyConnectNeedsEvery;

  /// No description provided for @emberShellExit.
  ///
  /// In en, this message translates to:
  /// **'EXIT • {regionName}'**
  String emberShellExit(String regionName);

  /// No description provided for @emberShellExit2.
  ///
  /// In en, this message translates to:
  /// **'EXIT • {value}'**
  String emberShellExit2(String value);

  /// No description provided for @emberShellExitIp.
  ///
  /// In en, this message translates to:
  /// **'EXIT IP'**
  String get emberShellExitIp;

  /// No description provided for @emberShellExitRegion.
  ///
  /// In en, this message translates to:
  /// **'EXIT REGION'**
  String get emberShellExitRegion;

  /// No description provided for @emberShellFallbackChainConnectedVia.
  ///
  /// In en, this message translates to:
  /// **'Fallback chain: connected via {_engineLabel}'**
  String emberShellFallbackChainConnectedVia(String _engineLabel);

  /// No description provided for @emberShellFallbackChainEveryEngine.
  ///
  /// In en, this message translates to:
  /// **'Fallback chain: every engine failed on this network'**
  String get emberShellFallbackChainEveryEngine;

  /// No description provided for @emberShellFallbackChainTryingOf.
  ///
  /// In en, this message translates to:
  /// **'Fallback chain: trying {_engineLabel} ({latDigits} of {latDigits2}) — {value}'**
  String emberShellFallbackChainTryingOf(
    String _engineLabel,
    String latDigits,
    String latDigits2,
    String value,
  );

  /// No description provided for @emberShellHomeIran.
  ///
  /// In en, this message translates to:
  /// **'HOME • IRAN'**
  String get emberShellHomeIran;

  /// No description provided for @emberShellImportedProfile.
  ///
  /// In en, this message translates to:
  /// **'Imported profile'**
  String get emberShellImportedProfile;

  /// No description provided for @emberShellLastTestMs.
  ///
  /// In en, this message translates to:
  /// **'LAST TEST {latDigits}ms • {value}'**
  String emberShellLastTestMs(String latDigits, String value);

  /// No description provided for @emberShellLatencyMsMozilla.
  ///
  /// In en, this message translates to:
  /// **'LATENCY {latDigits}ms • MOZILLA'**
  String emberShellLatencyMsMozilla(String latDigits);

  /// No description provided for @emberShellMasque.
  ///
  /// In en, this message translates to:
  /// **'MASQUE • {value}'**
  String emberShellMasque(String value);

  /// No description provided for @emberShellMozillaPassRefreshedBefore.
  ///
  /// In en, this message translates to:
  /// **'Mozilla pass refreshed before connecting — the stored pass was close to expiry.'**
  String get emberShellMozillaPassRefreshedBefore;

  /// No description provided for @emberShellNoEngineConnectedCheck.
  ///
  /// In en, this message translates to:
  /// **'No engine connected — check your configs and the network.'**
  String get emberShellNoEngineConnectedCheck;

  /// No description provided for @emberShellNoInternetConnection.
  ///
  /// In en, this message translates to:
  /// **'No internet connection'**
  String get emberShellNoInternetConnection;

  /// No description provided for @emberShellNoOtherServerIn.
  ///
  /// In en, this message translates to:
  /// **'No other server in this group'**
  String get emberShellNoOtherServerIn;

  /// No description provided for @emberShellNoPeerOfThis.
  ///
  /// In en, this message translates to:
  /// **'No peer of this config carried traffic'**
  String get emberShellNoPeerOfThis;

  /// No description provided for @emberShellNotConnected.
  ///
  /// In en, this message translates to:
  /// **'Not connected'**
  String get emberShellNotConnected;

  /// No description provided for @emberShellNotProtected.
  ///
  /// In en, this message translates to:
  /// **'NOT PROTECTED'**
  String get emberShellNotProtected;

  /// No description provided for @emberShellOk.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get emberShellOk;

  /// No description provided for @emberShellPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get emberShellPause;

  /// No description provided for @emberShellPauseConnection.
  ///
  /// In en, this message translates to:
  /// **'Pause connection'**
  String get emberShellPauseConnection;

  /// No description provided for @emberShellPauseFor15Minutes.
  ///
  /// In en, this message translates to:
  /// **'Pause for 15 minutes'**
  String get emberShellPauseFor15Minutes;

  /// No description provided for @emberShellPauseFor1Hour.
  ///
  /// In en, this message translates to:
  /// **'Pause for 1 hour'**
  String get emberShellPauseFor1Hour;

  /// No description provided for @emberShellPauseFor30Minutes.
  ///
  /// In en, this message translates to:
  /// **'Pause for 30 minutes'**
  String get emberShellPauseFor30Minutes;

  /// No description provided for @emberShellPauseFor5Minutes.
  ///
  /// In en, this message translates to:
  /// **'Pause for 5 minutes'**
  String get emberShellPauseFor5Minutes;

  /// No description provided for @emberShellPausedResumesIn.
  ///
  /// In en, this message translates to:
  /// **'Paused · resumes in {_pauseCountdown}'**
  String emberShellPausedResumesIn(String _pauseCountdown);

  /// No description provided for @emberShellPossibleInterference.
  ///
  /// In en, this message translates to:
  /// **'Possible interference'**
  String get emberShellPossibleInterference;

  /// No description provided for @emberShellResumeNow.
  ///
  /// In en, this message translates to:
  /// **'Resume now'**
  String get emberShellResumeNow;

  /// No description provided for @emberShellSelectAWireguardConfig.
  ///
  /// In en, this message translates to:
  /// **'Select a WireGuard config first'**
  String get emberShellSelectAWireguardConfig;

  /// No description provided for @emberShellServerSwitchingIsNot.
  ///
  /// In en, this message translates to:
  /// **'Server switching is not available for this session'**
  String get emberShellServerSwitchingIsNot;

  /// No description provided for @emberShellSshIsOffEnable.
  ///
  /// In en, this message translates to:
  /// **'SSH is off — enable it in Settings to connect this profile.'**
  String get emberShellSshIsOffEnable;

  /// No description provided for @emberShellSudokuIsOffEnable.
  ///
  /// In en, this message translates to:
  /// **'Sudoku is off — enable it in Settings to connect this profile.'**
  String get emberShellSudokuIsOffEnable;

  /// No description provided for @emberShellThatLinkIsNot.
  ///
  /// In en, this message translates to:
  /// **'That link is not an OpenVPN profile link'**
  String get emberShellThatLinkIsNot;

  /// No description provided for @emberShellTheDataBudgetCannot.
  ///
  /// In en, this message translates to:
  /// **'The data budget cannot be measured on {value} — the cap will not apply to this session.'**
  String emberShellTheDataBudgetCannot(String value);

  /// No description provided for @emberShellTheZapretDesyncProxy.
  ///
  /// In en, this message translates to:
  /// **'The Zapret desync proxy could not start — this connection needs it (a DPI Lab strategy won on this network).'**
  String get emberShellTheZapretDesyncProxy;

  /// No description provided for @emberShellThisConfigIsQuarantined.
  ///
  /// In en, this message translates to:
  /// **'This config is quarantined — restore it from the quarantine list in Settings to connect it again.'**
  String get emberShellThisConfigIsQuarantined;

  /// No description provided for @emberShellThisConfigUsesThe.
  ///
  /// In en, this message translates to:
  /// **'This config uses the network gateway as its server address, but this network has no default gateway.'**
  String get emberShellThisConfigUsesThe;

  /// No description provided for @emberShellThisFailureLooksLike.
  ///
  /// In en, this message translates to:
  /// **'This failure looks like blocking — another engine may pass.'**
  String get emberShellThisFailureLooksLike;

  /// No description provided for @emberShellTryingPsiphonIsSkipped.
  ///
  /// In en, this message translates to:
  /// **'Trying {value}…\nPsiphon is skipped — its connection work is parked.'**
  String emberShellTryingPsiphonIsSkipped(String value);

  /// No description provided for @emberShellUnknownMode.
  ///
  /// In en, this message translates to:
  /// **'unknown mode {mode}'**
  String emberShellUnknownMode(String mode);

  /// No description provided for @emberShellDisconnect.
  ///
  /// In en, this message translates to:
  /// **'DISCONNECT'**
  String get emberShellDisconnect;

  /// No description provided for @emberSettingsAnAutomaticReconnectReuses.
  ///
  /// In en, this message translates to:
  /// **'An automatic reconnect reuses the tunnel interface instead of tearing it down and building a new one'**
  String get emberSettingsAnAutomaticReconnectReuses;

  /// No description provided for @emberSettingsDirectAll.
  ///
  /// In en, this message translates to:
  /// **'Direct all'**
  String get emberSettingsDirectAll;

  /// No description provided for @emberSettingsParallelMethodRacing.
  ///
  /// In en, this message translates to:
  /// **'Parallel method racing'**
  String get emberSettingsParallelMethodRacing;

  /// No description provided for @emberSettingsWarpAndMasqueConnects.
  ///
  /// In en, this message translates to:
  /// **'WARP and MASQUE connects remember which parameters worked on each network and try them first there. Off: every connect starts from the stored settings, as before.'**
  String get emberSettingsWarpAndMasqueConnects;

  /// No description provided for @emberSettingsWhenAWarpOr.
  ///
  /// In en, this message translates to:
  /// **'When a WARP or MASQUE search finds no working endpoint, offer a longer, deeper search. Off: a failed search just reports the failure.'**
  String get emberSettingsWhenAWarpOr;

  /// No description provided for @emberSettingsWhenTheDownlinkStops.
  ///
  /// In en, this message translates to:
  /// **'When the downlink stops moving, move the session to the next config in its group instead of only changing shape'**
  String get emberSettingsWhenTheDownlinkStops;

  /// No description provided for @emberSettingsDnsDoqSuffix.
  ///
  /// In en, this message translates to:
  /// **' • DoQ is local-egress: its queries leave the device directly, not through the tunnel'**
  String get emberSettingsDnsDoqSuffix;

  /// No description provided for @emberSettingsDnsCryptSuffix.
  ///
  /// In en, this message translates to:
  /// **' • DNSCrypt runs through the app\'s local dnscrypt-proxy (127.0.0.1:20530); its signed resolver list downloads on first use'**
  String get emberSettingsDnsCryptSuffix;

  /// No description provided for @emberSettingsDnsProviderSuffix.
  ///
  /// In en, this message translates to:
  /// **' • server names resolve through the provider DNS, never the local one'**
  String get emberSettingsDnsProviderSuffix;

  /// No description provided for @emberSettingsDnsGroupPrefix.
  ///
  /// In en, this message translates to:
  /// **' → group: {members}'**
  String emberSettingsDnsGroupPrefix(String members);

  /// No description provided for @emberSettingsSkippedRules.
  ///
  /// In en, this message translates to:
  /// **'\n\nSkipped {count} rule(s):\n{list}'**
  String emberSettingsSkippedRules(String count, String list);

  /// No description provided for @emberHomeAnUnderlayTunnel.
  ///
  /// In en, this message translates to:
  /// **'an underlay tunnel'**
  String get emberHomeAnUnderlayTunnel;

  /// No description provided for @emberHomeQualityLine.
  ///
  /// In en, this message translates to:
  /// **'{value} · {value2} {value3} · {value4} — per ipwho.is{_cachedAgeSuffix}'**
  String emberHomeQualityLine(
    String value,
    String value2,
    String value3,
    String value4,
    String _cachedAgeSuffix,
  );

  /// No description provided for @emberSettingsDamagedSkippedFull.
  ///
  /// In en, this message translates to:
  /// **'{restoreOk} {skipped} damaged {value} skipped.{value2}{value3}'**
  String emberSettingsDamagedSkippedFull(
    String restoreOk,
    String skipped,
    String value,
    String value2,
    String value3,
  );

  /// No description provided for @emberSettingsEntryWas.
  ///
  /// In en, this message translates to:
  /// **'entry was'**
  String get emberSettingsEntryWas;

  /// No description provided for @emberSettingsEntriesWere.
  ///
  /// In en, this message translates to:
  /// **'entries were'**
  String get emberSettingsEntriesWere;

  /// No description provided for @emberSettingsOffSuffix.
  ///
  /// In en, this message translates to:
  /// **' · off'**
  String get emberSettingsOffSuffix;

  /// No description provided for @emberSettingsDownloadWithSize.
  ///
  /// In en, this message translates to:
  /// **'Download ({fmtBytes})'**
  String emberSettingsDownloadWithSize(String fmtBytes);

  /// No description provided for @emberShellThisEngine.
  ///
  /// In en, this message translates to:
  /// **'this engine'**
  String get emberShellThisEngine;

  /// No description provided for @emberSettingsSectionsNotApplied.
  ///
  /// In en, this message translates to:
  /// **'These sections could not be applied: {value}.'**
  String emberSettingsSectionsNotApplied(String value);

  /// No description provided for @emberProfileEditor64HexCharactersPer.
  ///
  /// In en, this message translates to:
  /// **'64 hex characters per pin, comma-separated for several — the server cert must match one'**
  String get emberProfileEditor64HexCharactersPer;

  /// No description provided for @emberProfileEditorARequestByName.
  ///
  /// In en, this message translates to:
  /// **'A request by name crossed this config — its DNS resolves inside the tunnel.'**
  String get emberProfileEditorARequestByName;

  /// No description provided for @emberProfileEditorAWireguardConfigNeeds.
  ///
  /// In en, this message translates to:
  /// **'A WireGuard config needs its private key, the peer public key and the peer endpoint.'**
  String get emberProfileEditorAWireguardConfigNeeds;

  /// No description provided for @emberProfileEditorAddressMode.
  ///
  /// In en, this message translates to:
  /// **'Address mode'**
  String get emberProfileEditorAddressMode;

  /// No description provided for @emberProfileEditorAddressTheCurrentNetwork.
  ///
  /// In en, this message translates to:
  /// **'Address: the current network\'s gateway is used, with this profile\'s port below. Warning: if this profile has a SOCKS username and password, they will be sent to that gateway host — only use this mode on networks you trust.'**
  String get emberProfileEditorAddressTheCurrentNetwork;

  /// No description provided for @emberProfileEditorAeadMethod.
  ///
  /// In en, this message translates to:
  /// **'AEAD method'**
  String get emberProfileEditorAeadMethod;

  /// No description provided for @emberProfileEditorAllowUnencrypted.
  ///
  /// In en, this message translates to:
  /// **'Allow unencrypted'**
  String get emberProfileEditorAllowUnencrypted;

  /// No description provided for @emberProfileEditorAllowedIpsApplied.
  ///
  /// In en, this message translates to:
  /// **'Allowed IPs (applied)'**
  String get emberProfileEditorAllowedIpsApplied;

  /// No description provided for @emberProfileEditorAlterId.
  ///
  /// In en, this message translates to:
  /// **'Alter ID'**
  String get emberProfileEditorAlterId;

  /// No description provided for @emberProfileEditorAlterId0None.
  ///
  /// In en, this message translates to:
  /// **'Alter ID (0 = none)'**
  String get emberProfileEditorAlterId0None;

  /// No description provided for @emberProfileEditorAnytlsConnectsThroughThe.
  ///
  /// In en, this message translates to:
  /// **'AnyTLS connects through the sing-box engine built into the app.'**
  String get emberProfileEditorAnytlsConnectsThroughThe;

  /// No description provided for @emberProfileEditorAuthKey.
  ///
  /// In en, this message translates to:
  /// **'Auth key'**
  String get emberProfileEditorAuthKey;

  /// No description provided for @emberProfileEditorAuthorityEmptyServerName.
  ///
  /// In en, this message translates to:
  /// **'Authority (empty = server name)'**
  String get emberProfileEditorAuthorityEmptyServerName;

  /// No description provided for @emberProfileEditorBbrAggressive.
  ///
  /// In en, this message translates to:
  /// **'BBR — Aggressive'**
  String get emberProfileEditorBbrAggressive;

  /// No description provided for @emberProfileEditorBbrConservative.
  ///
  /// In en, this message translates to:
  /// **'BBR — Conservative'**
  String get emberProfileEditorBbrConservative;

  /// No description provided for @emberProfileEditorBbrStandard.
  ///
  /// In en, this message translates to:
  /// **'BBR — Standard'**
  String get emberProfileEditorBbrStandard;

  /// No description provided for @emberProfileEditorCertificateCheckCannotBe.
  ///
  /// In en, this message translates to:
  /// **'Certificate check cannot be skipped — the core removed that option. To trust a specific certificate, set its SHA-256 pin above.'**
  String get emberProfileEditorCertificateCheckCannotBe;

  /// No description provided for @emberProfileEditorCertificatePinMustBe.
  ///
  /// In en, this message translates to:
  /// **'Certificate pin must be one or more SHA-256 hashes (64 hex characters each, comma-separated for several) — fix it or clear the field.'**
  String get emberProfileEditorCertificatePinMustBe;

  /// No description provided for @emberProfileEditorCertificatePinSha256.
  ///
  /// In en, this message translates to:
  /// **'Certificate pin (SHA-256; empty = off)'**
  String get emberProfileEditorCertificatePinSha256;

  /// No description provided for @emberProfileEditorCheckDns.
  ///
  /// In en, this message translates to:
  /// **'Check DNS'**
  String get emberProfileEditorCheckDns;

  /// No description provided for @emberProfileEditorCipherAutoDefault.
  ///
  /// In en, this message translates to:
  /// **'Cipher (auto = default)'**
  String get emberProfileEditorCipherAutoDefault;

  /// No description provided for @emberProfileEditorCipherSuites.
  ///
  /// In en, this message translates to:
  /// **'Cipher suites'**
  String get emberProfileEditorCipherSuites;

  /// No description provided for @emberProfileEditorCipherSuitesIanaNames.
  ///
  /// In en, this message translates to:
  /// **'Cipher suites (IANA names, colon-separated)'**
  String get emberProfileEditorCipherSuitesIanaNames;

  /// No description provided for @emberProfileEditorConfigValidationUnavailable.
  ///
  /// In en, this message translates to:
  /// **'config validation unavailable'**
  String get emberProfileEditorConfigValidationUnavailable;

  /// No description provided for @emberProfileEditorCongestionControl.
  ///
  /// In en, this message translates to:
  /// **'Congestion control'**
  String get emberProfileEditorCongestionControl;

  /// No description provided for @emberProfileEditorConnectedViaThisNode.
  ///
  /// In en, this message translates to:
  /// **'Connected via this node'**
  String get emberProfileEditorConnectedViaThisNode;

  /// No description provided for @emberProfileEditorCoreRejectedTheShaped.
  ///
  /// In en, this message translates to:
  /// **'Core rejected the shaped config: {rejection}'**
  String emberProfileEditorCoreRejectedTheShaped(String rejection);

  /// No description provided for @emberProfileEditorCustomTableAdvanced.
  ///
  /// In en, this message translates to:
  /// **'Custom table (advanced)'**
  String get emberProfileEditorCustomTableAdvanced;

  /// No description provided for @emberProfileEditorDefaultBbrStandard.
  ///
  /// In en, this message translates to:
  /// **'Default (BBR standard)'**
  String get emberProfileEditorDefaultBbrStandard;

  /// No description provided for @emberProfileEditorDefaultChacha20Poly1305.
  ///
  /// In en, this message translates to:
  /// **'Default (chacha20-poly1305)'**
  String get emberProfileEditorDefaultChacha20Poly1305;

  /// No description provided for @emberProfileEditorDefaultLegacy.
  ///
  /// In en, this message translates to:
  /// **'Default (legacy)'**
  String get emberProfileEditorDefaultLegacy;

  /// No description provided for @emberProfileEditorDefaultOn.
  ///
  /// In en, this message translates to:
  /// **'Default (on)'**
  String get emberProfileEditorDefaultOn;

  /// No description provided for @emberProfileEditorDefaultPreferEntropy.
  ///
  /// In en, this message translates to:
  /// **'Default (prefer_entropy)'**
  String get emberProfileEditorDefaultPreferEntropy;

  /// No description provided for @emberProfileEditorDialModeAppendsOne.
  ///
  /// In en, this message translates to:
  /// **'Dial mode shapes the dial’s first writes: Decoy222.<domain> (SNI-spoofing decoy), ttl.<n> (TTL desync), oob.<byte>,… (one urgent byte per leading write; “_” leaves that write untouched). Both fields are checked by the core before they can be saved.'**
  String get emberProfileEditorDialModeAppendsOne;

  /// No description provided for @emberProfileEditorDialModeExactText.
  ///
  /// In en, this message translates to:
  /// **'Dial mode (exact text)'**
  String get emberProfileEditorDialModeExactText;

  /// No description provided for @emberProfileEditorDnsServers.
  ///
  /// In en, this message translates to:
  /// **'DNS servers'**
  String get emberProfileEditorDnsServers;

  /// No description provided for @emberProfileEditorDnsStoredWithThe.
  ///
  /// In en, this message translates to:
  /// **'DNS (stored with the config)'**
  String get emberProfileEditorDnsStoredWithThe;

  /// No description provided for @emberProfileEditorDownloadSpeed.
  ///
  /// In en, this message translates to:
  /// **'Download speed'**
  String get emberProfileEditorDownloadSpeed;

  /// No description provided for @emberProfileEditorEchConfigListFrom.
  ///
  /// In en, this message translates to:
  /// **'ECH config list (from the link’s ech parameter)'**
  String get emberProfileEditorEchConfigListFrom;

  /// No description provided for @emberProfileEditorEchConfigListHides.
  ///
  /// In en, this message translates to:
  /// **'ECH config list (hides the SNI; empty = off)'**
  String get emberProfileEditorEchConfigListHides;

  /// No description provided for @emberProfileEditorEchEncryptedClienthello.
  ///
  /// In en, this message translates to:
  /// **'ECH (encrypted ClientHello)'**
  String get emberProfileEditorEchEncryptedClienthello;

  /// No description provided for @emberProfileEditorEffectiveJson.
  ///
  /// In en, this message translates to:
  /// **'Effective JSON'**
  String get emberProfileEditorEffectiveJson;

  /// No description provided for @emberProfileEditorEmptyUsernameAndPassword.
  ///
  /// In en, this message translates to:
  /// **'Empty username and password = no authentication.'**
  String get emberProfileEditorEmptyUsernameAndPassword;

  /// No description provided for @emberProfileEditorExceptionJ1J3Are.
  ///
  /// In en, this message translates to:
  /// **'Exception: J1–J3 are NOT applied — this engine does not support them. They are kept in the profile and written back on export (other clients can use them), but a profile whose only AmneziaWG values are J1–J3 connects as plain WireGuard.'**
  String get emberProfileEditorExceptionJ1J3Are;

  /// No description provided for @emberProfileEditorFallbackEndpointsHostPort.
  ///
  /// In en, this message translates to:
  /// **'Fallback endpoints (host:port, comma-separated)'**
  String get emberProfileEditorFallbackEndpointsHostPort;

  /// No description provided for @emberProfileEditorFinalmaskJson.
  ///
  /// In en, this message translates to:
  /// **'Finalmask (JSON)'**
  String get emberProfileEditorFinalmaskJson;

  /// No description provided for @emberProfileEditorFinalmaskTransportsMkcp.
  ///
  /// In en, this message translates to:
  /// **'FinalMask transports (mKCP)'**
  String get emberProfileEditorFinalmaskTransportsMkcp;

  /// No description provided for @emberProfileEditorFingerprintUtls.
  ///
  /// In en, this message translates to:
  /// **'Fingerprint (uTLS)'**
  String get emberProfileEditorFingerprintUtls;

  /// No description provided for @emberProfileEditorFixedAddress.
  ///
  /// In en, this message translates to:
  /// **'Fixed address'**
  String get emberProfileEditorFixedAddress;

  /// No description provided for @emberProfileEditorFromThisConfigu2019sGenerated.
  ///
  /// In en, this message translates to:
  /// **'From this config’s generated core config — what the core will use, in order.'**
  String get emberProfileEditorFromThisConfigu2019sGenerated;

  /// No description provided for @emberProfileEditorH1InitPacketMagic.
  ///
  /// In en, this message translates to:
  /// **'H1 — init packet magic header'**
  String get emberProfileEditorH1InitPacketMagic;

  /// No description provided for @emberProfileEditorH2ResponsePacketMagic.
  ///
  /// In en, this message translates to:
  /// **'H2 — response packet magic header'**
  String get emberProfileEditorH2ResponsePacketMagic;

  /// No description provided for @emberProfileEditorH3UnderloadPacketMagic.
  ///
  /// In en, this message translates to:
  /// **'H3 — underload packet magic header'**
  String get emberProfileEditorH3UnderloadPacketMagic;

  /// No description provided for @emberProfileEditorH4TransportPacketMagic.
  ///
  /// In en, this message translates to:
  /// **'H4 — transport packet magic header'**
  String get emberProfileEditorH4TransportPacketMagic;

  /// No description provided for @emberProfileEditorHostKeyPinSha256.
  ///
  /// In en, this message translates to:
  /// **'Host key pin (SHA256:…)'**
  String get emberProfileEditorHostKeyPinSha256;

  /// No description provided for @emberProfileEditorHowTheQuicHandshake.
  ///
  /// In en, this message translates to:
  /// **'How the QUIC handshake shares the link. Conservative is steadier on lossy mobile data; aggressive pushes harder on clean links; Reno is the plain transport default.'**
  String get emberProfileEditorHowTheQuicHandshake;

  /// No description provided for @emberProfileEditorHttpCamouflage.
  ///
  /// In en, this message translates to:
  /// **'HTTP camouflage'**
  String get emberProfileEditorHttpCamouflage;

  /// No description provided for @emberProfileEditorHttpMask.
  ///
  /// In en, this message translates to:
  /// **'HTTP mask'**
  String get emberProfileEditorHttpMask;

  /// No description provided for @emberProfileEditorI1SignaturePacketBefore.
  ///
  /// In en, this message translates to:
  /// **'I1 — signature packet before the handshake'**
  String get emberProfileEditorI1SignaturePacketBefore;

  /// No description provided for @emberProfileEditorI2SignaturePacketResponse.
  ///
  /// In en, this message translates to:
  /// **'I2 — signature packet (response side)'**
  String get emberProfileEditorI2SignaturePacketResponse;

  /// No description provided for @emberProfileEditorI3SignaturePacketUnderload.
  ///
  /// In en, this message translates to:
  /// **'I3 — signature packet (underload)'**
  String get emberProfileEditorI3SignaturePacketUnderload;

  /// No description provided for @emberProfileEditorI4SignaturePacketTransport.
  ///
  /// In en, this message translates to:
  /// **'I4 — signature packet (transport)'**
  String get emberProfileEditorI4SignaturePacketTransport;

  /// No description provided for @emberProfileEditorI5SignaturePacketExtra.
  ///
  /// In en, this message translates to:
  /// **'I5 — signature packet (extra)'**
  String get emberProfileEditorI5SignaturePacketExtra;

  /// No description provided for @emberProfileEditorIsRequired.
  ///
  /// In en, this message translates to:
  /// **'{label} is required.'**
  String emberProfileEditorIsRequired(String label);

  /// No description provided for @emberProfileEditorJ1ControlledJunkPacket.
  ///
  /// In en, this message translates to:
  /// **'J1 — controlled junk packet'**
  String get emberProfileEditorJ1ControlledJunkPacket;

  /// No description provided for @emberProfileEditorJ2ControlledJunkPacket.
  ///
  /// In en, this message translates to:
  /// **'J2 — controlled junk packet'**
  String get emberProfileEditorJ2ControlledJunkPacket;

  /// No description provided for @emberProfileEditorJ3ControlledJunkPacket.
  ///
  /// In en, this message translates to:
  /// **'J3 — controlled junk packet'**
  String get emberProfileEditorJ3ControlledJunkPacket;

  /// No description provided for @emberProfileEditorJcJunkPacketsBefore.
  ///
  /// In en, this message translates to:
  /// **'Jc — junk packets before the handshake'**
  String get emberProfileEditorJcJunkPacketsBefore;

  /// No description provided for @emberProfileEditorJmaxLargestJunkPacket.
  ///
  /// In en, this message translates to:
  /// **'Jmax — largest junk packet (bytes)'**
  String get emberProfileEditorJmaxLargestJunkPacket;

  /// No description provided for @emberProfileEditorJminSmallestJunkPacket.
  ///
  /// In en, this message translates to:
  /// **'Jmin — smallest junk packet (bytes)'**
  String get emberProfileEditorJminSmallestJunkPacket;

  /// No description provided for @emberProfileEditorKeyPassphrase.
  ///
  /// In en, this message translates to:
  /// **'Key passphrase'**
  String get emberProfileEditorKeyPassphrase;

  /// No description provided for @emberProfileEditorKeyPasswordOrKeypair.
  ///
  /// In en, this message translates to:
  /// **'Key (password or keypair)'**
  String get emberProfileEditorKeyPasswordOrKeypair;

  /// No description provided for @emberProfileEditorLeaveSniEmptyTo.
  ///
  /// In en, this message translates to:
  /// **'Leave SNI empty to use the server address. The connection is HTTPS-shaped by design.'**
  String get emberProfileEditorLeaveSniEmptyTo;

  /// No description provided for @emberProfileEditorMaskHost.
  ///
  /// In en, this message translates to:
  /// **'Mask host'**
  String get emberProfileEditorMaskHost;

  /// No description provided for @emberProfileEditorMaskMode.
  ///
  /// In en, this message translates to:
  /// **'Mask mode'**
  String get emberProfileEditorMaskMode;

  /// No description provided for @emberProfileEditorMaskPathRoot.
  ///
  /// In en, this message translates to:
  /// **'Mask path root'**
  String get emberProfileEditorMaskPathRoot;

  /// No description provided for @emberProfileEditorMergePreset.
  ///
  /// In en, this message translates to:
  /// **'Merge preset'**
  String get emberProfileEditorMergePreset;

  /// No description provided for @emberProfileEditorMixedCaseSni.
  ///
  /// In en, this message translates to:
  /// **'Mixed-case SNI'**
  String get emberProfileEditorMixedCaseSni;

  /// No description provided for @emberProfileEditorMlkem768x25519plusNative0rttFrom.
  ///
  /// In en, this message translates to:
  /// **'mlkem768x25519plus.native.0rtt.… — from the link; empty = none'**
  String get emberProfileEditorMlkem768x25519plusNative0rttFrom;

  /// No description provided for @emberProfileEditorMustBeAWhole.
  ///
  /// In en, this message translates to:
  /// **'{label} must be a whole number.'**
  String emberProfileEditorMustBeAWhole(String label);

  /// No description provided for @emberProfileEditorMustBeBetweenAnd.
  ///
  /// In en, this message translates to:
  /// **'{label} must be between {min} and {max}.'**
  String emberProfileEditorMustBeBetweenAnd(
    String label,
    String min,
    String max,
  );

  /// No description provided for @emberProfileEditorMuxThisConfig.
  ///
  /// In en, this message translates to:
  /// **'Mux (this config)'**
  String get emberProfileEditorMuxThisConfig;

  /// No description provided for @emberProfileEditorNaiveproxyViaSingBox.
  ///
  /// In en, this message translates to:
  /// **'NaiveProxy (via sing-box)'**
  String get emberProfileEditorNaiveproxyViaSingBox;

  /// No description provided for @emberProfileEditorNetworkGateway.
  ///
  /// In en, this message translates to:
  /// **'Network gateway'**
  String get emberProfileEditorNetworkGateway;

  /// No description provided for @emberProfileEditorNoEncryptionThisConnection.
  ///
  /// In en, this message translates to:
  /// **'No encryption: this connection is visible to the network — anyone on the path can read it. The patched core accepts such profiles only because some servers still use them.'**
  String get emberProfileEditorNoEncryptionThisConnection;

  /// No description provided for @emberProfileEditorNoServerIsNeeded.
  ///
  /// In en, this message translates to:
  /// **'No server is needed: the key joins this device to your tailnet, and the tunnel exits through the exit node you pick in Tailscale. The key is stored with the profile.'**
  String get emberProfileEditorNoServerIsNeeded;

  /// No description provided for @emberProfileEditorNoneInTheGenerated.
  ///
  /// In en, this message translates to:
  /// **'None in the generated config.'**
  String get emberProfileEditorNoneInTheGenerated;

  /// No description provided for @emberProfileEditorNotTested.
  ///
  /// In en, this message translates to:
  /// **'Not tested'**
  String get emberProfileEditorNotTested;

  /// No description provided for @emberProfileEditorObfsHost.
  ///
  /// In en, this message translates to:
  /// **'Obfs host'**
  String get emberProfileEditorObfsHost;

  /// No description provided for @emberProfileEditorOffForThisConfig.
  ///
  /// In en, this message translates to:
  /// **'Off for this config'**
  String get emberProfileEditorOffForThisConfig;

  /// No description provided for @emberProfileEditorOnForThisConfig.
  ///
  /// In en, this message translates to:
  /// **'On for this config'**
  String get emberProfileEditorOnForThisConfig;

  /// No description provided for @emberProfileEditorOpenconnectViaSingBox.
  ///
  /// In en, this message translates to:
  /// **'OpenConnect (via sing-box)'**
  String get emberProfileEditorOpenconnectViaSingBox;

  /// No description provided for @emberProfileEditorPacketUp.
  ///
  /// In en, this message translates to:
  /// **'Packet up'**
  String get emberProfileEditorPacketUp;

  /// No description provided for @emberProfileEditorPaddingMaxEmpty30.
  ///
  /// In en, this message translates to:
  /// **'Padding max (empty = 30)'**
  String get emberProfileEditorPaddingMaxEmpty30;

  /// No description provided for @emberProfileEditorPaddingMinEmpty10.
  ///
  /// In en, this message translates to:
  /// **'Padding min (empty = 10)'**
  String get emberProfileEditorPaddingMinEmpty10;

  /// No description provided for @emberProfileEditorPatchedCore.
  ///
  /// In en, this message translates to:
  /// **'Patched core'**
  String get emberProfileEditorPatchedCore;

  /// No description provided for @emberProfileEditorPerServerPingThrough.
  ///
  /// In en, this message translates to:
  /// **'Per-server ping through this config · tested {value}-{two}-{two2} {two3}:{two4}'**
  String emberProfileEditorPerServerPingThrough(
    String value,
    String two,
    String two2,
    String two3,
    String two4,
  );

  /// No description provided for @emberProfileEditorPinCurrentCertificate.
  ///
  /// In en, this message translates to:
  /// **'PIN CURRENT CERTIFICATE'**
  String get emberProfileEditorPinCurrentCertificate;

  /// No description provided for @emberProfileEditorPortMustBeBetween.
  ///
  /// In en, this message translates to:
  /// **'Port must be between 1 and 65535.'**
  String get emberProfileEditorPortMustBeBetween;

  /// No description provided for @emberProfileEditorPqVerifyKeyPqv.
  ///
  /// In en, this message translates to:
  /// **'PQ verify key (pqv; empty = off)'**
  String get emberProfileEditorPqVerifyKeyPqv;

  /// No description provided for @emberProfileEditorPrivateKeyPem.
  ///
  /// In en, this message translates to:
  /// **'Private key (PEM)'**
  String get emberProfileEditorPrivateKeyPem;

  /// No description provided for @emberProfileEditorPureDownlink.
  ///
  /// In en, this message translates to:
  /// **'Pure downlink'**
  String get emberProfileEditorPureDownlink;

  /// No description provided for @emberProfileEditorRunSpeedTest.
  ///
  /// In en, this message translates to:
  /// **'Run speed test'**
  String get emberProfileEditorRunSpeedTest;

  /// No description provided for @emberProfileEditorS1HandshakeInitPadding.
  ///
  /// In en, this message translates to:
  /// **'S1 — handshake init padding (bytes)'**
  String get emberProfileEditorS1HandshakeInitPadding;

  /// No description provided for @emberProfileEditorS2HandshakeResponsePadding.
  ///
  /// In en, this message translates to:
  /// **'S2 — handshake response padding (bytes)'**
  String get emberProfileEditorS2HandshakeResponsePadding;

  /// No description provided for @emberProfileEditorS3CookieReplyPadding.
  ///
  /// In en, this message translates to:
  /// **'S3 — cookie reply padding (bytes)'**
  String get emberProfileEditorS3CookieReplyPadding;

  /// No description provided for @emberProfileEditorS4DataPacketPadding.
  ///
  /// In en, this message translates to:
  /// **'S4 — data packet padding (bytes)'**
  String get emberProfileEditorS4DataPacketPadding;

  /// No description provided for @emberProfileEditorSaveTheNodeTo.
  ///
  /// In en, this message translates to:
  /// **'Save the node to connect it'**
  String get emberProfileEditorSaveTheNodeTo;

  /// No description provided for @emberProfileEditorSelectedNotConnected.
  ///
  /// In en, this message translates to:
  /// **'Selected — not connected'**
  String get emberProfileEditorSelectedNotConnected;

  /// No description provided for @emberProfileEditorServedByTheBundled.
  ///
  /// In en, this message translates to:
  /// **'Served by the bundled Mieru client. The username and password are in the basic section above.'**
  String get emberProfileEditorServedByTheBundled;

  /// No description provided for @emberProfileEditorServedByTheBundled2.
  ///
  /// In en, this message translates to:
  /// **'Served by the bundled Sudoku engine (Hiddify\'s sing-box fork) when the Sudoku switch in Settings is on. The key is in the basic section above.'**
  String get emberProfileEditorServedByTheBundled2;

  /// No description provided for @emberProfileEditorServerNameYourLabel.
  ///
  /// In en, this message translates to:
  /// **'Server name: {name} — your label survives subscription refreshes.'**
  String emberProfileEditorServerNameYourLabel(String name);

  /// No description provided for @emberProfileEditorShapedConfigsAreChecked.
  ///
  /// In en, this message translates to:
  /// **'Shaped configs are checked by the core before they can be saved.'**
  String get emberProfileEditorShapedConfigsAreChecked;

  /// No description provided for @emberProfileEditorShareAsQrLink.
  ///
  /// In en, this message translates to:
  /// **'Share as QR / link'**
  String get emberProfileEditorShareAsQrLink;

  /// No description provided for @emberProfileEditorSnellVersion.
  ///
  /// In en, this message translates to:
  /// **'Snell version'**
  String get emberProfileEditorSnellVersion;

  /// No description provided for @emberProfileEditorSnellViaSingBox.
  ///
  /// In en, this message translates to:
  /// **'Snell (via sing-box)'**
  String get emberProfileEditorSnellViaSingBox;

  /// No description provided for @emberProfileEditorSshTunnelsTcpOnly.
  ///
  /// In en, this message translates to:
  /// **'SSH tunnels TCP only — UDP traffic is not carried. A password or a private key is required; the host key pin is optional but recommended.'**
  String get emberProfileEditorSshTunnelsTcpOnly;

  /// No description provided for @emberProfileEditorSshViaSingBox.
  ///
  /// In en, this message translates to:
  /// **'SSH (via sing-box)'**
  String get emberProfileEditorSshViaSingBox;

  /// No description provided for @emberProfileEditorStreamOne.
  ///
  /// In en, this message translates to:
  /// **'Stream one'**
  String get emberProfileEditorStreamOne;

  /// No description provided for @emberProfileEditorStreamUp.
  ///
  /// In en, this message translates to:
  /// **'Stream up'**
  String get emberProfileEditorStreamUp;

  /// No description provided for @emberProfileEditorTableType.
  ///
  /// In en, this message translates to:
  /// **'Table type'**
  String get emberProfileEditorTableType;

  /// No description provided for @emberProfileEditorTailscaleViaSingBox.
  ///
  /// In en, this message translates to:
  /// **'Tailscale (via sing-box)'**
  String get emberProfileEditorTailscaleViaSingBox;

  /// No description provided for @emberProfileEditorTcpHeaderType.
  ///
  /// In en, this message translates to:
  /// **'TCP header type'**
  String get emberProfileEditorTcpHeaderType;

  /// No description provided for @emberProfileEditorTcpNoisePackets.
  ///
  /// In en, this message translates to:
  /// **'TCP noise packets'**
  String get emberProfileEditorTcpNoisePackets;

  /// No description provided for @emberProfileEditorTestDns.
  ///
  /// In en, this message translates to:
  /// **'Test DNS'**
  String get emberProfileEditorTestDns;

  /// No description provided for @emberProfileEditorTestThisNode.
  ///
  /// In en, this message translates to:
  /// **'Test this node'**
  String get emberProfileEditorTestThisNode;

  /// No description provided for @emberProfileEditorTheCheckDidNot.
  ///
  /// In en, this message translates to:
  /// **'The check did not complete: {error}'**
  String emberProfileEditorTheCheckDidNot(String error);

  /// No description provided for @emberProfileEditorTheCheckSendsOne.
  ///
  /// In en, this message translates to:
  /// **'The check sends one request by name through a test core of this config. The full leak test for the connected config is in Settings.'**
  String get emberProfileEditorTheCheckSendsOne;

  /// No description provided for @emberProfileEditorTheCoreRejectedThis.
  ///
  /// In en, this message translates to:
  /// **'The core rejected this config — the shaping details are in the diagnostics log.'**
  String get emberProfileEditorTheCoreRejectedThis;

  /// No description provided for @emberProfileEditorTheDnsAboveTravels.
  ///
  /// In en, this message translates to:
  /// **'The DNS above travels with this config; the tunnel itself uses the DNS from Settings.'**
  String get emberProfileEditorTheDnsAboveTravels;

  /// No description provided for @emberProfileEditorTheFinalmaskMustBe.
  ///
  /// In en, this message translates to:
  /// **'The finalmask must be a JSON object.'**
  String get emberProfileEditorTheFinalmaskMustBe;

  /// No description provided for @emberProfileEditorTheServerAndPort.
  ///
  /// In en, this message translates to:
  /// **'The server and port are in the basic section above, with the username and password. AnyConnect / ocserv servers are the usual targets.'**
  String get emberProfileEditorTheServerAndPort;

  /// No description provided for @emberProfileEditorTheServerDidNot.
  ///
  /// In en, this message translates to:
  /// **'The server did not present a certificate — check the address and port.'**
  String get emberProfileEditorTheServerDidNot;

  /// No description provided for @emberProfileEditorTheseShapeTheWireguard.
  ///
  /// In en, this message translates to:
  /// **'These shape the WireGuard handshake so it does not match the plain protocol signature. They are applied by the AmneziaWG engine on connect and written back on export. The server must be an AmneziaWG server with matching values — against a plain WireGuard server, leave them empty; if the obfuscated tunnel cannot reach the server, Ember falls back to plain WireGuard.'**
  String get emberProfileEditorTheseShapeTheWireguard;

  /// No description provided for @emberProfileEditorThisPluginIsNot.
  ///
  /// In en, this message translates to:
  /// **'This plugin is not applied — the core has no plugin support. The profile connects without it.'**
  String get emberProfileEditorThisPluginIsNot;

  /// No description provided for @emberProfileEditorThisProfileHasNo.
  ///
  /// In en, this message translates to:
  /// **'This profile has no encryption. Turn on “Allow unencrypted” in the Security section to save it.'**
  String get emberProfileEditorThisProfileHasNo;

  /// No description provided for @emberProfileEditorTlsFragmentation.
  ///
  /// In en, this message translates to:
  /// **'TLS fragmentation'**
  String get emberProfileEditorTlsFragmentation;

  /// No description provided for @emberProfileEditorTlsShapingNeedsSecurity.
  ///
  /// In en, this message translates to:
  /// **'TLS shaping needs security set to TLS. TCP noise below works with any security.'**
  String get emberProfileEditorTlsShapingNeedsSecurity;

  /// No description provided for @emberProfileEditorTuicConnectsThroughThe.
  ///
  /// In en, this message translates to:
  /// **'TUIC connects through the sing-box engine built into the app.'**
  String get emberProfileEditorTuicConnectsThroughThe;

  /// No description provided for @emberProfileEditorUnfilterSniShape.
  ///
  /// In en, this message translates to:
  /// **'Unfilter SNI shape'**
  String get emberProfileEditorUnfilterSniShape;

  /// No description provided for @emberProfileEditorUploadSpeed.
  ///
  /// In en, this message translates to:
  /// **'Upload speed'**
  String get emberProfileEditorUploadSpeed;

  /// No description provided for @emberProfileEditorUseTheGlobalSetting.
  ///
  /// In en, this message translates to:
  /// **'Use the global setting'**
  String get emberProfileEditorUseTheGlobalSetting;

  /// No description provided for @emberProfileEditorVersion4IsWhat.
  ///
  /// In en, this message translates to:
  /// **'Version 4 is what the bundled engine accepts; version 5 is refused by it.'**
  String get emberProfileEditorVersion4IsWhat;

  /// No description provided for @emberProfileEditorVlessEncryptionMlkem768Empty.
  ///
  /// In en, this message translates to:
  /// **'VLESS encryption (mlkem768…; empty = none)'**
  String get emberProfileEditorVlessEncryptionMlkem768Empty;

  /// No description provided for @emberProfileEditorVlessEncryptionMustLook.
  ///
  /// In en, this message translates to:
  /// **'VLESS encryption must look like mlkem768x25519plus.native.0rtt.… — fix it or clear the field.'**
  String get emberProfileEditorVlessEncryptionMustLook;

  /// No description provided for @emberProfileEditorXdnsNeedsADomain.
  ///
  /// In en, this message translates to:
  /// **'XDNS needs a domain whose NS records point at an XDNS-capable server. XICMP is experimental: many kernels and carriers drop echo payloads, so a profile can pass every check and still carry nothing — if it connects but nothing loads, turn it off.'**
  String get emberProfileEditorXdnsNeedsADomain;

  /// No description provided for @emberProfileEditorXdnsResolverHostOr.
  ///
  /// In en, this message translates to:
  /// **'XDNS resolver (host or host:port)'**
  String get emberProfileEditorXdnsResolverHostOr;

  /// No description provided for @emberProfileEditorXdnsTunnelDomain.
  ///
  /// In en, this message translates to:
  /// **'XDNS tunnel domain'**
  String get emberProfileEditorXdnsTunnelDomain;

  /// No description provided for @emberProfileEditorXhttpMode.
  ///
  /// In en, this message translates to:
  /// **'XHTTP mode'**
  String get emberProfileEditorXhttpMode;

  /// No description provided for @emberProfileEditorXicmpDatagramMode.
  ///
  /// In en, this message translates to:
  /// **'XICMP datagram mode'**
  String get emberProfileEditorXicmpDatagramMode;

  /// No description provided for @emberProfileEditorYourOwnLabelFor.
  ///
  /// In en, this message translates to:
  /// **'Your own label for this config — it survives subscription refreshes. The server name stays on the share link.'**
  String get emberProfileEditorYourOwnLabelFor;

  /// No description provided for @emberProfileRow1Day.
  ///
  /// In en, this message translates to:
  /// **'1 day'**
  String get emberProfileRow1Day;

  /// No description provided for @emberProfileRow1Hour.
  ///
  /// In en, this message translates to:
  /// **'1 hour'**
  String get emberProfileRow1Hour;

  /// No description provided for @emberProfileRow1Week.
  ///
  /// In en, this message translates to:
  /// **'1 week'**
  String get emberProfileRow1Week;

  /// No description provided for @emberProfileRow30Days.
  ///
  /// In en, this message translates to:
  /// **'30 days'**
  String get emberProfileRow30Days;

  /// No description provided for @emberProfileRowActive.
  ///
  /// In en, this message translates to:
  /// **'ACTIVE'**
  String get emberProfileRowActive;

  /// No description provided for @emberProfileRowAddToFavorites.
  ///
  /// In en, this message translates to:
  /// **'Add to favorites'**
  String get emberProfileRowAddToFavorites;

  /// No description provided for @emberProfileRowCheckServices.
  ///
  /// In en, this message translates to:
  /// **'Check services'**
  String get emberProfileRowCheckServices;

  /// No description provided for @emberProfileRowConfigName.
  ///
  /// In en, this message translates to:
  /// **'Config name'**
  String get emberProfileRowConfigName;

  /// No description provided for @emberProfileRowCopyLink.
  ///
  /// In en, this message translates to:
  /// **'Copy link'**
  String get emberProfileRowCopyLink;

  /// No description provided for @emberProfileRowCopyProtectedLinku2026.
  ///
  /// In en, this message translates to:
  /// **'Copy protected link…'**
  String get emberProfileRowCopyProtectedLinku2026;

  /// No description provided for @emberProfileRowDeleteProfile.
  ///
  /// In en, this message translates to:
  /// **'Delete profile?'**
  String get emberProfileRowDeleteProfile;

  /// No description provided for @emberProfileRowDeleteThisCannotBe.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{displayName}\"? This cannot be undone. If it is connected, it is disconnected first.'**
  String emberProfileRowDeleteThisCannotBe(String displayName);

  /// No description provided for @emberProfileRowDisconnect.
  ///
  /// In en, this message translates to:
  /// **'Disconnect'**
  String get emberProfileRowDisconnect;

  /// No description provided for @emberProfileRowDown.
  ///
  /// In en, this message translates to:
  /// **'{speedTest}: {value}Down {fmtRate}{value2}'**
  String emberProfileRowDown(
    String speedTest,
    String value,
    String fmtRate,
    String value2,
  );

  /// No description provided for @emberProfileRowExpiresIn.
  ///
  /// In en, this message translates to:
  /// **'Expires in'**
  String get emberProfileRowExpiresIn;

  /// No description provided for @emberProfileRowLastSpeedTest.
  ///
  /// In en, this message translates to:
  /// **'Last speed test {fmtRate}'**
  String emberProfileRowLastSpeedTest(String fmtRate);

  /// No description provided for @emberProfileRowNotSecure.
  ///
  /// In en, this message translates to:
  /// **'Not secure'**
  String get emberProfileRowNotSecure;

  /// No description provided for @emberProfileRowNotSecureThisIs.
  ///
  /// In en, this message translates to:
  /// **'Not secure — this is {insecureProxyReason}. Anyone on the network path can read the traffic through it.'**
  String emberProfileRowNotSecureThisIs(String insecureProxyReason);

  /// No description provided for @emberProfileRowProtectedLink.
  ///
  /// In en, this message translates to:
  /// **'Protected link'**
  String get emberProfileRowProtectedLink;

  /// No description provided for @emberProfileRowProtectedLinkCopiedIt.
  ///
  /// In en, this message translates to:
  /// **'Protected link copied — it clears itself in a minute.'**
  String get emberProfileRowProtectedLinkCopiedIt;

  /// No description provided for @emberProfileRowRemoveFromFavorites.
  ///
  /// In en, this message translates to:
  /// **'Remove from favorites'**
  String get emberProfileRowRemoveFromFavorites;

  /// No description provided for @emberProfileRowRename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get emberProfileRowRename;

  /// No description provided for @emberProfileRowRenameConfig.
  ///
  /// In en, this message translates to:
  /// **'Rename config'**
  String get emberProfileRowRenameConfig;

  /// No description provided for @emberProfileRowRenameu2026.
  ///
  /// In en, this message translates to:
  /// **'Rename…'**
  String get emberProfileRowRenameu2026;

  /// No description provided for @emberProfileRowSandboxTest.
  ///
  /// In en, this message translates to:
  /// **'Sandbox test'**
  String get emberProfileRowSandboxTest;

  /// No description provided for @emberProfileRowSidecarBusy.
  ///
  /// In en, this message translates to:
  /// **'Sidecar busy'**
  String get emberProfileRowSidecarBusy;

  /// No description provided for @emberProfileRowSpeedTestDownUp.
  ///
  /// In en, this message translates to:
  /// **'Speed test Down {fmtRate} · Up {fmtRate2}'**
  String emberProfileRowSpeedTestDownUp(String fmtRate, String fmtRate2);

  /// No description provided for @emberProfileRowTcpConnectFailed.
  ///
  /// In en, this message translates to:
  /// **'TCP connect failed'**
  String get emberProfileRowTcpConnectFailed;

  /// No description provided for @emberProfileRowTcpConnectFailedThe.
  ///
  /// In en, this message translates to:
  /// **'TCP connect failed — the endpoint did not answer.'**
  String get emberProfileRowTcpConnectFailedThe;

  /// No description provided for @emberProfileRowTcpConnectMs.
  ///
  /// In en, this message translates to:
  /// **'TCP connect {latDigits} ms'**
  String emberProfileRowTcpConnectMs(String latDigits);

  /// No description provided for @emberProfileRowTcpConnectMs2.
  ///
  /// In en, this message translates to:
  /// **'TCP connect: {latDigits} ms'**
  String emberProfileRowTcpConnectMs2(String latDigits);

  /// No description provided for @emberProfileRowTcpPing.
  ///
  /// In en, this message translates to:
  /// **'TCP ping'**
  String get emberProfileRowTcpPing;

  /// No description provided for @emberProfileRowText.
  ///
  /// In en, this message translates to:
  /// **'{delayTest}: {latDigits} {msUnit}'**
  String emberProfileRowText(String delayTest, String latDigits, String msUnit);

  /// No description provided for @emberProfileRowTheLinkIsEncrypted.
  ///
  /// In en, this message translates to:
  /// **'The link is encrypted with this password and carries an expiry. Share the password separately.'**
  String get emberProfileRowTheLinkIsEncrypted;

  /// No description provided for @emberProfileRowTheTunnelDidNot.
  ///
  /// In en, this message translates to:
  /// **'The tunnel did not start — check the core logs'**
  String get emberProfileRowTheTunnelDidNot;

  /// No description provided for @emberProfileRowUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get emberProfileRowUnknown;

  /// No description provided for @emberProfileRowWarmMs.
  ///
  /// In en, this message translates to:
  /// **'warm {latDigits}ms'**
  String emberProfileRowWarmMs(String latDigits);

  /// No description provided for @emberServers1SubscriptionCouldNot.
  ///
  /// In en, this message translates to:
  /// **'1 subscription could not refresh automatically — its list may be out of date.'**
  String get emberServers1SubscriptionCouldNot;

  /// No description provided for @emberServersAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get emberServersAdd;

  /// No description provided for @emberServersAllConfigs.
  ///
  /// In en, this message translates to:
  /// **'All configs'**
  String get emberServersAllConfigs;

  /// No description provided for @emberServersByCountry.
  ///
  /// In en, this message translates to:
  /// **'By country'**
  String get emberServersByCountry;

  /// No description provided for @emberServersCfCleanIp.
  ///
  /// In en, this message translates to:
  /// **'CF clean IP'**
  String get emberServersCfCleanIp;

  /// No description provided for @emberServersCheckingTlsHandshakes.
  ///
  /// In en, this message translates to:
  /// **'Checking TLS handshakes'**
  String get emberServersCheckingTlsHandshakes;

  /// No description provided for @emberServersClearSearch.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get emberServersClearSearch;

  /// No description provided for @emberServersClearSelection.
  ///
  /// In en, this message translates to:
  /// **'Clear selection'**
  String get emberServersClearSelection;

  /// No description provided for @emberServersCloudflareEndpoints.
  ///
  /// In en, this message translates to:
  /// **'Cloudflare endpoints'**
  String get emberServersCloudflareEndpoints;

  /// No description provided for @emberServersConfigsFromASubscription.
  ///
  /// In en, this message translates to:
  /// **'Configs from a subscription can come back on its next refresh; hand-added configs are gone for good.'**
  String get emberServersConfigsFromASubscription;

  /// No description provided for @emberServersCouldNotLoadLocations.
  ///
  /// In en, this message translates to:
  /// **'Could not load locations.'**
  String get emberServersCouldNotLoadLocations;

  /// No description provided for @emberServersDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get emberServersDelete;

  /// No description provided for @emberServersDeleteConfigs.
  ///
  /// In en, this message translates to:
  /// **'Delete {length} configs?'**
  String emberServersDeleteConfigs(String length);

  /// No description provided for @emberServersEveryConfigWhoseLast.
  ///
  /// In en, this message translates to:
  /// **'Every config whose last delay test failed will be removed. Configs that were never tested stay.'**
  String get emberServersEveryConfigWhoseLast;

  /// No description provided for @emberServersFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get emberServersFailed;

  /// No description provided for @emberServersStalePing.
  ///
  /// In en, this message translates to:
  /// **'stale ping, old measurement'**
  String get emberServersStalePing;

  /// No description provided for @emberServersStaleWord.
  ///
  /// In en, this message translates to:
  /// **'stale'**
  String get emberServersStaleWord;

  /// No description provided for @emberServersKeepFastestN.
  ///
  /// In en, this message translates to:
  /// **'Keep fastest N…'**
  String get emberServersKeepFastestN;

  /// No description provided for @emberServersKeepOnlyWorking.
  ///
  /// In en, this message translates to:
  /// **'Keep only working?'**
  String get emberServersKeepOnlyWorking;

  /// No description provided for @emberServersKeepWorkingOnly.
  ///
  /// In en, this message translates to:
  /// **'Keep working only'**
  String get emberServersKeepWorkingOnly;

  /// No description provided for @emberServersMozillaLocations.
  ///
  /// In en, this message translates to:
  /// **'Mozilla Locations'**
  String get emberServersMozillaLocations;

  /// No description provided for @emberServersNoConfigsMatchThe.
  ///
  /// In en, this message translates to:
  /// **'No configs match the search.'**
  String get emberServersNoConfigsMatchThe;

  /// No description provided for @emberServersNothingToRemove.
  ///
  /// In en, this message translates to:
  /// **'Nothing to remove'**
  String get emberServersNothingToRemove;

  /// No description provided for @emberServersProbingEndpoints.
  ///
  /// In en, this message translates to:
  /// **'Probing endpoints'**
  String get emberServersProbingEndpoints;

  /// No description provided for @emberServersQrScan.
  ///
  /// In en, this message translates to:
  /// **'QR Scan'**
  String get emberServersQrScan;

  /// No description provided for @emberServersRecentlyDeleted.
  ///
  /// In en, this message translates to:
  /// **'Recently deleted ({latDigits})'**
  String emberServersRecentlyDeleted(String latDigits);

  /// No description provided for @emberServersRemoveFailed.
  ///
  /// In en, this message translates to:
  /// **'Remove failed'**
  String get emberServersRemoveFailed;

  /// No description provided for @emberServersRemovedFailedConfig.
  ///
  /// In en, this message translates to:
  /// **'Removed {latDigits} failed config{value}'**
  String emberServersRemovedFailedConfig(String latDigits, String value);

  /// No description provided for @emberServersRemovedSlowerConfig.
  ///
  /// In en, this message translates to:
  /// **'Removed {latDigits} slower config{value}'**
  String emberServersRemovedSlowerConfig(String latDigits, String value);

  /// No description provided for @emberServersSelected.
  ///
  /// In en, this message translates to:
  /// **'{latDigits} selected'**
  String emberServersSelected(String latDigits);

  /// No description provided for @emberServersShownConfigs.
  ///
  /// In en, this message translates to:
  /// **'Shown configs'**
  String get emberServersShownConfigs;

  /// No description provided for @emberServersStar.
  ///
  /// In en, this message translates to:
  /// **'Star'**
  String get emberServersStar;

  /// No description provided for @emberServersStopPing.
  ///
  /// In en, this message translates to:
  /// **'Stop ping'**
  String get emberServersStopPing;

  /// No description provided for @emberServersStoppingPreviousScanTapAgain.
  ///
  /// In en, this message translates to:
  /// **'Stopping the previous scan — tap again to ping'**
  String get emberServersStoppingPreviousScanTapAgain;

  /// No description provided for @emberServersSubscriptionsCouldNotRefresh.
  ///
  /// In en, this message translates to:
  /// **'{failing} subscriptions could not refresh automatically — their lists may be out of date.'**
  String emberServersSubscriptionsCouldNotRefresh(String failing);

  /// No description provided for @emberServersTest.
  ///
  /// In en, this message translates to:
  /// **'Test'**
  String get emberServersTest;

  /// No description provided for @emberServersTestingTunnels.
  ///
  /// In en, this message translates to:
  /// **'Testing tunnels'**
  String get emberServersTestingTunnels;

  /// No description provided for @emberServersTheLocationDidNot.
  ///
  /// In en, this message translates to:
  /// **'The location did not change: {value}'**
  String emberServersTheLocationDidNot(String value);

  /// No description provided for @emberServersTheSelectedConfigsAre.
  ///
  /// In en, this message translates to:
  /// **'The selected configs are removed. A config that is connected is disconnected first.'**
  String get emberServersTheSelectedConfigsAre;

  /// No description provided for @emberServersUnknownExit.
  ///
  /// In en, this message translates to:
  /// **'Unknown exit'**
  String get emberServersUnknownExit;

  /// No description provided for @emberServersV2ray.
  ///
  /// In en, this message translates to:
  /// **'V2Ray'**
  String get emberServersV2ray;

  /// No description provided for @emberServersWorkingCount.
  ///
  /// In en, this message translates to:
  /// **'{base} · {latDigits} working'**
  String emberServersWorkingCount(String base, String latDigits);

  /// No description provided for @emberProfileRowUpRate.
  ///
  /// In en, this message translates to:
  /// **' · Up {fmtRate}'**
  String emberProfileRowUpRate(String fmtRate);

  /// No description provided for @emberLanternPagesAddYourLanternServer.
  ///
  /// In en, this message translates to:
  /// **'Add your Lantern server'**
  String get emberLanternPagesAddYourLanternServer;

  /// No description provided for @emberLanternPagesDeleteTheSavedLantern.
  ///
  /// In en, this message translates to:
  /// **'Delete the saved Lantern logs?'**
  String get emberLanternPagesDeleteTheSavedLantern;

  /// No description provided for @emberLanternPagesLantern.
  ///
  /// In en, this message translates to:
  /// **'Lantern'**
  String get emberLanternPagesLantern;

  /// No description provided for @emberLanternPagesLanternChoosesTheFastest.
  ///
  /// In en, this message translates to:
  /// **'Lantern chooses the fastest exit itself.'**
  String get emberLanternPagesLanternChoosesTheFastest;

  /// No description provided for @emberLanternPagesLanternLogs.
  ///
  /// In en, this message translates to:
  /// **'Lantern logs'**
  String get emberLanternPagesLanternLogs;

  /// No description provided for @emberLanternPagesLanternSendsTheServices.
  ///
  /// In en, this message translates to:
  /// **'Lantern sends the services on its own list direct, outside the tunnel.'**
  String get emberLanternPagesLanternSendsTheServices;

  /// No description provided for @emberLanternPagesNoAccountLanternConnects.
  ///
  /// In en, this message translates to:
  /// **'No account — Lantern connects anonymously.'**
  String get emberLanternPagesNoAccountLanternConnects;

  /// No description provided for @emberLanternPagesNoListCachedYet.
  ///
  /// In en, this message translates to:
  /// **'No list cached yet.'**
  String get emberLanternPagesNoListCachedYet;

  /// No description provided for @emberLanternPagesNoServerKeyYet.
  ///
  /// In en, this message translates to:
  /// **'No server key yet — paste the lantern:// link your server manager prints.'**
  String get emberLanternPagesNoServerKeyYet;

  /// No description provided for @emberLanternPagesNoServerListYet.
  ///
  /// In en, this message translates to:
  /// **'No server list yet — the core fetches one when it connects, or fetch it now.'**
  String get emberLanternPagesNoServerListYet;

  /// No description provided for @emberLanternPagesNotConnected.
  ///
  /// In en, this message translates to:
  /// **'NOT CONNECTED'**
  String get emberLanternPagesNotConnected;

  /// No description provided for @emberLanternPagesPasteKey.
  ///
  /// In en, this message translates to:
  /// **'Paste key'**
  String get emberLanternPagesPasteKey;

  /// No description provided for @emberLanternPagesPasteTheLanternKey.
  ///
  /// In en, this message translates to:
  /// **'Paste the lantern:// key your server manager prints. It is registered with the Lantern core as your private server — not added to the V2Ray configs.'**
  String get emberLanternPagesPasteTheLanternKey;

  /// No description provided for @emberLanternPagesPrivateServer.
  ///
  /// In en, this message translates to:
  /// **'PRIVATE SERVER'**
  String get emberLanternPagesPrivateServer;

  /// No description provided for @emberLanternPagesRefreshList.
  ///
  /// In en, this message translates to:
  /// **'Refresh list'**
  String get emberLanternPagesRefreshList;

  /// No description provided for @emberLanternPagesRemoveKey.
  ///
  /// In en, this message translates to:
  /// **'Remove key'**
  String get emberLanternPagesRemoveKey;

  /// No description provided for @emberLanternPagesReplaceKey.
  ///
  /// In en, this message translates to:
  /// **'Replace key'**
  String get emberLanternPagesReplaceKey;

  /// No description provided for @emberLanternPagesSaveKey.
  ///
  /// In en, this message translates to:
  /// **'Save key'**
  String get emberLanternPagesSaveKey;

  /// No description provided for @emberLanternPagesServerKeySaved.
  ///
  /// In en, this message translates to:
  /// **'Server key saved.'**
  String get emberLanternPagesServerKeySaved;

  /// No description provided for @emberLanternPagesServerList.
  ///
  /// In en, this message translates to:
  /// **'Server list'**
  String get emberLanternPagesServerList;

  /// No description provided for @emberLanternPagesServerListUpdatedServers.
  ///
  /// In en, this message translates to:
  /// **'Server list updated — {latDigits} servers'**
  String emberLanternPagesServerListUpdatedServers(String latDigits);

  /// No description provided for @emberLanternPagesServerMode.
  ///
  /// In en, this message translates to:
  /// **'Server mode'**
  String get emberLanternPagesServerMode;

  /// No description provided for @emberLanternPagesServers.
  ///
  /// In en, this message translates to:
  /// **'Servers: {latDigits}'**
  String emberLanternPagesServers(String latDigits);

  /// No description provided for @emberLanternPagesServersCached.
  ///
  /// In en, this message translates to:
  /// **'{latDigits} servers cached.'**
  String emberLanternPagesServersCached(String latDigits);

  /// No description provided for @emberLanternPagesServersInTheCurrent.
  ///
  /// In en, this message translates to:
  /// **'{latDigits} servers in the current list'**
  String emberLanternPagesServersInTheCurrent(String latDigits);

  /// No description provided for @emberLanternPagesServersInTheCurrent2.
  ///
  /// In en, this message translates to:
  /// **'{latDigits} servers in the current list. Automatic lets the core pick the fastest exit; picking a server pins the connection to it — while connected the switch happens right away, while disconnected the pick applies at the next connect.'**
  String emberLanternPagesServersInTheCurrent2(String latDigits);

  /// No description provided for @emberLanternPagesSmartRouting.
  ///
  /// In en, this message translates to:
  /// **'Smart routing'**
  String get emberLanternPagesSmartRouting;

  /// No description provided for @emberLanternPagesThatTextCarriesNo.
  ///
  /// In en, this message translates to:
  /// **'That text carries no lantern:// private-server key.'**
  String get emberLanternPagesThatTextCarriesNo;

  /// No description provided for @emberLanternPagesTheCoreChoosesThe.
  ///
  /// In en, this message translates to:
  /// **'The core chooses the fastest exit'**
  String get emberLanternPagesTheCoreChoosesThe;

  /// No description provided for @emberLanternPagesTheEngineReportedAn.
  ///
  /// In en, this message translates to:
  /// **'The engine reported an error — the detail is in the engine logs.'**
  String get emberLanternPagesTheEngineReportedAn;

  /// No description provided for @emberLanternPagesTheLanternCoreIs.
  ///
  /// In en, this message translates to:
  /// **'The Lantern core is not included in this build (it ships for arm64 phones).'**
  String get emberLanternPagesTheLanternCoreIs;

  /// No description provided for @emberLanternPagesTheLanternEngineFailed.
  ///
  /// In en, this message translates to:
  /// **'The Lantern engine failed to start'**
  String get emberLanternPagesTheLanternEngineFailed;

  /// No description provided for @emberLanternPagesTheListHasNot.
  ///
  /// In en, this message translates to:
  /// **'The list has not arrived yet — try again in a moment'**
  String get emberLanternPagesTheListHasNot;

  /// No description provided for @emberLanternPagesYourOwnServerIn.
  ///
  /// In en, this message translates to:
  /// **'Your own server — in Private mode it is registered with the Lantern core itself before connecting, and the connection is pinned to it. Its country shows here after the first registration.'**
  String get emberLanternPagesYourOwnServerIn;

  /// No description provided for @emberLanternPagesYourOwnServerRegistered.
  ///
  /// In en, this message translates to:
  /// **'Your own server ({privateName}) — registered with the Lantern core itself in Private mode, and the connection is pinned to it: this server, or no connection.'**
  String emberLanternPagesYourOwnServerRegistered(String privateName);

  /// No description provided for @emberMozillaBootstrapBootstrapFailed.
  ///
  /// In en, this message translates to:
  /// **'Bootstrap failed.'**
  String get emberMozillaBootstrapBootstrapFailed;

  /// No description provided for @emberMozillaBootstrapBootstrapVia.
  ///
  /// In en, this message translates to:
  /// **'Bootstrap via {donorName}…'**
  String emberMozillaBootstrapBootstrapVia(String donorName);

  /// No description provided for @emberMozillaBootstrapBootstrapVia2.
  ///
  /// In en, this message translates to:
  /// **'Bootstrap via'**
  String get emberMozillaBootstrapBootstrapVia2;

  /// No description provided for @emberMozillaBootstrapBootstrapViaCloudflareRelay.
  ///
  /// In en, this message translates to:
  /// **'Bootstrap via Cloudflare relay on next connect'**
  String get emberMozillaBootstrapBootstrapViaCloudflareRelay;

  /// No description provided for @emberMozillaBootstrapBootstrapViaCouldNot.
  ///
  /// In en, this message translates to:
  /// **'Bootstrap via {donorName} could not start.'**
  String emberMozillaBootstrapBootstrapViaCouldNot(String donorName);

  /// No description provided for @emberMozillaBootstrapBootstrapViaFailed.
  ///
  /// In en, this message translates to:
  /// **'Bootstrap via {donorName} failed.'**
  String emberMozillaBootstrapBootstrapViaFailed(String donorName);

  /// No description provided for @emberMozillaBootstrapBootstrapViaOnNext.
  ///
  /// In en, this message translates to:
  /// **'Bootstrap via {donorName} on next connect'**
  String emberMozillaBootstrapBootstrapViaOnNext(String donorName);

  /// No description provided for @emberMozillaBootstrapBootstrapViaTimedOut.
  ///
  /// In en, this message translates to:
  /// **'Bootstrap via {donorName} timed out — the donor did not come up.'**
  String emberMozillaBootstrapBootstrapViaTimedOut(String donorName);

  /// No description provided for @emberMozillaBootstrapCloudflareRelay.
  ///
  /// In en, this message translates to:
  /// **'Cloudflare relay'**
  String get emberMozillaBootstrapCloudflareRelay;

  /// No description provided for @emberMozillaBootstrapControlPlaneRelay.
  ///
  /// In en, this message translates to:
  /// **'Control-plane relay'**
  String get emberMozillaBootstrapControlPlaneRelay;

  /// No description provided for @emberMozillaBootstrapKeySavedTypeTo.
  ///
  /// In en, this message translates to:
  /// **'Key saved — type to replace it'**
  String get emberMozillaBootstrapKeySavedTypeTo;

  /// No description provided for @emberMozillaBootstrapNoV2rayConfigIs.
  ///
  /// In en, this message translates to:
  /// **'No V2Ray config is selected to bootstrap through.'**
  String get emberMozillaBootstrapNoV2rayConfigIs;

  /// No description provided for @emberMozillaBootstrapOnlyMozillaSignIn.
  ///
  /// In en, this message translates to:
  /// **'Only Mozilla sign-in and pass requests cross the relay — never tunnel traffic.'**
  String get emberMozillaBootstrapOnlyMozillaSignIn;

  /// No description provided for @emberMozillaBootstrapPassReady.
  ///
  /// In en, this message translates to:
  /// **'Pass ready'**
  String get emberMozillaBootstrapPassReady;

  /// No description provided for @emberMozillaBootstrapPassReadyU2014Mozilla.
  ///
  /// In en, this message translates to:
  /// **'Pass ready — Mozilla can connect directly now.'**
  String get emberMozillaBootstrapPassReadyU2014Mozilla;

  /// No description provided for @emberMozillaBootstrapPrepareNow.
  ///
  /// In en, this message translates to:
  /// **'Prepare now'**
  String get emberMozillaBootstrapPrepareNow;

  /// No description provided for @emberMozillaBootstrapRelayBaseUrl.
  ///
  /// In en, this message translates to:
  /// **'Relay base URL'**
  String get emberMozillaBootstrapRelayBaseUrl;

  /// No description provided for @emberMozillaBootstrapRelayKey.
  ///
  /// In en, this message translates to:
  /// **'Relay key'**
  String get emberMozillaBootstrapRelayKey;

  /// No description provided for @emberMozillaBootstrapRelaySaved.
  ///
  /// In en, this message translates to:
  /// **'Relay saved.'**
  String get emberMozillaBootstrapRelaySaved;

  /// No description provided for @emberMozillaBootstrapSaveRelay.
  ///
  /// In en, this message translates to:
  /// **'Save relay'**
  String get emberMozillaBootstrapSaveRelay;

  /// No description provided for @emberMozillaBootstrapTheRelayCouldNot.
  ///
  /// In en, this message translates to:
  /// **'The relay could not be saved — check the URL and key.'**
  String get emberMozillaBootstrapTheRelayCouldNot;

  /// No description provided for @emberMozillaBootstrapTheRelayKeySecret.
  ///
  /// In en, this message translates to:
  /// **'The RELAY_KEY secret of your Worker'**
  String get emberMozillaBootstrapTheRelayKeySecret;

  /// No description provided for @emberMozillaBootstrapApiRelaySub.
  ///
  /// In en, this message translates to:
  /// **'Route Mozilla sign-in requests through the saved relay when the direct path is blocked.'**
  String get emberMozillaBootstrapApiRelaySub;

  /// No description provided for @emberMozillaBootstrapApiRelayToggle.
  ///
  /// In en, this message translates to:
  /// **'Use the relay for control-plane requests'**
  String get emberMozillaBootstrapApiRelayToggle;

  /// No description provided for @emberMozillaBootstrapCopyReport.
  ///
  /// In en, this message translates to:
  /// **'Copy report'**
  String get emberMozillaBootstrapCopyReport;

  /// No description provided for @emberMozillaBootstrapRelayTestCoreUnreachable.
  ///
  /// In en, this message translates to:
  /// **'The core could not be reached.'**
  String get emberMozillaBootstrapRelayTestCoreUnreachable;

  /// No description provided for @emberMozillaBootstrapRelayTestFailed.
  ///
  /// In en, this message translates to:
  /// **'Relay test failed'**
  String get emberMozillaBootstrapRelayTestFailed;

  /// No description provided for @emberMozillaBootstrapRelayTestPassed.
  ///
  /// In en, this message translates to:
  /// **'Relay test passed'**
  String get emberMozillaBootstrapRelayTestPassed;

  /// No description provided for @emberMozillaBootstrapReportCopied.
  ///
  /// In en, this message translates to:
  /// **'Report copied'**
  String get emberMozillaBootstrapReportCopied;

  /// No description provided for @emberMozillaBootstrapSharedRelay.
  ///
  /// In en, this message translates to:
  /// **'Shared relay'**
  String get emberMozillaBootstrapSharedRelay;

  /// No description provided for @emberMozillaBootstrapSharedRelayCouldNot.
  ///
  /// In en, this message translates to:
  /// **'The shared relay could not be turned on.'**
  String get emberMozillaBootstrapSharedRelayCouldNot;

  /// No description provided for @emberMozillaBootstrapSharedRelayNoHost.
  ///
  /// In en, this message translates to:
  /// **'Shared relay: no relay host configured — the pool has no nodes yet.'**
  String get emberMozillaBootstrapSharedRelayNoHost;

  /// No description provided for @emberMozillaBootstrapTestRelay.
  ///
  /// In en, this message translates to:
  /// **'Test relay'**
  String get emberMozillaBootstrapTestRelay;

  /// No description provided for @emberMozillaBootstrapTesting.
  ///
  /// In en, this message translates to:
  /// **'Testing…'**
  String get emberMozillaBootstrapTesting;

  /// No description provided for @emberMozillaBootstrapWarpBackup.
  ///
  /// In en, this message translates to:
  /// **'WARP backup when Mozilla fails'**
  String get emberMozillaBootstrapWarpBackup;

  /// No description provided for @emberMozillaBootstrapWarpBackupFailed.
  ///
  /// In en, this message translates to:
  /// **'Mozilla failed, and the WARP backup failed too.'**
  String get emberMozillaBootstrapWarpBackupFailed;

  /// No description provided for @emberMozillaBootstrapWarpBackupOn.
  ///
  /// In en, this message translates to:
  /// **'Mozilla failed — connected via WARP'**
  String get emberMozillaBootstrapWarpBackupOn;

  /// No description provided for @emberMozillaBootstrapWarpBackupSub.
  ///
  /// In en, this message translates to:
  /// **'If Mozilla fails to connect, connect with WARP instead. Off by default.'**
  String get emberMozillaBootstrapWarpBackupSub;

  /// No description provided for @emberMozillaBootstrapWhenMozillaIsBlocked.
  ///
  /// In en, this message translates to:
  /// **'When Mozilla is blocked in this region (HTTP 451), one sign-in handoff through another route fetches the pass Mozilla needs; the tunnel itself always connects directly.'**
  String get emberMozillaBootstrapWhenMozillaIsBlocked;

  /// No description provided for @emberOpenvpnPagesChange.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get emberOpenvpnPagesChange;

  /// No description provided for @emberOpenvpnPagesClearLogs.
  ///
  /// In en, this message translates to:
  /// **'Clear logs'**
  String get emberOpenvpnPagesClearLogs;

  /// No description provided for @emberOpenvpnPagesClearLogs2.
  ///
  /// In en, this message translates to:
  /// **'Clear logs?'**
  String get emberOpenvpnPagesClearLogs2;

  /// No description provided for @emberOpenvpnPagesCouldNotSaveThe.
  ///
  /// In en, this message translates to:
  /// **'Could not save the credentials on this device'**
  String get emberOpenvpnPagesCouldNotSaveThe;

  /// No description provided for @emberOpenvpnPagesCouldNotSaveThe2.
  ///
  /// In en, this message translates to:
  /// **'Could not save the credentials'**
  String get emberOpenvpnPagesCouldNotSaveThe2;

  /// No description provided for @emberOpenvpnPagesCredentialsAreKeptIn.
  ///
  /// In en, this message translates to:
  /// **'Credentials are kept in the system keystore and never leave the device.'**
  String get emberOpenvpnPagesCredentialsAreKeptIn;

  /// No description provided for @emberOpenvpnPagesCredentialsSavedFor.
  ///
  /// In en, this message translates to:
  /// **'Credentials saved for {name}'**
  String emberOpenvpnPagesCredentialsSavedFor(String name);

  /// No description provided for @emberOpenvpnPagesCredentialsSavedOnThis.
  ///
  /// In en, this message translates to:
  /// **'Credentials saved on this device (keystore).'**
  String get emberOpenvpnPagesCredentialsSavedOnThis;

  /// No description provided for @emberOpenvpnPagesDeleteProfile.
  ///
  /// In en, this message translates to:
  /// **'Delete profile'**
  String get emberOpenvpnPagesDeleteProfile;

  /// No description provided for @emberOpenvpnPagesDeleteTheSavedOpenvpn.
  ///
  /// In en, this message translates to:
  /// **'Delete the saved OpenVPN logs?'**
  String get emberOpenvpnPagesDeleteTheSavedOpenvpn;

  /// No description provided for @emberOpenvpnPagesDeleteThisCannotBe.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\"? This cannot be undone. If it is connected, it is disconnected first.'**
  String emberOpenvpnPagesDeleteThisCannotBe(String name);

  /// No description provided for @emberOpenvpnPagesEngineLog.
  ///
  /// In en, this message translates to:
  /// **'Engine log'**
  String get emberOpenvpnPagesEngineLog;

  /// No description provided for @emberOpenvpnPagesEngineLogLastLines.
  ///
  /// In en, this message translates to:
  /// **'Engine log (last lines)'**
  String get emberOpenvpnPagesEngineLogLastLines;

  /// No description provided for @emberOpenvpnPagesExit.
  ///
  /// In en, this message translates to:
  /// **'Exit: {exitLine}'**
  String emberOpenvpnPagesExit(String exitLine);

  /// No description provided for @emberOpenvpnPagesImportAOvpnFile.
  ///
  /// In en, this message translates to:
  /// **'Import a .ovpn file from storage, or paste one. The profile lands in this engine’s list, selected and ready to connect.'**
  String get emberOpenvpnPagesImportAOvpnFile;

  /// No description provided for @emberOpenvpnPagesImportFailed.
  ///
  /// In en, this message translates to:
  /// **'Import failed — {ovpnImportErrorText}{ovpnImportErrorText2}'**
  String emberOpenvpnPagesImportFailed(
    String ovpnImportErrorText,
    String ovpnImportErrorText2,
  );

  /// No description provided for @emberOpenvpnPagesImportPaste.
  ///
  /// In en, this message translates to:
  /// **'Import paste'**
  String get emberOpenvpnPagesImportPaste;

  /// No description provided for @emberOpenvpnPagesImported.
  ///
  /// In en, this message translates to:
  /// **'Imported {name}'**
  String emberOpenvpnPagesImported(String name);

  /// No description provided for @emberOpenvpnPagesImportedProfileS.
  ///
  /// In en, this message translates to:
  /// **'{latDigits} imported profile(s)'**
  String emberOpenvpnPagesImportedProfileS(String latDigits);

  /// No description provided for @emberOpenvpnPagesImportedProfileSOpenvpn.
  ///
  /// In en, this message translates to:
  /// **'{latDigits} imported profile(s). OpenVPN is a plain client — import your own .ovpn files in the Servers tab.'**
  String emberOpenvpnPagesImportedProfileSOpenvpn(String latDigits);

  /// No description provided for @emberOpenvpnPagesIpv6IsNotCaptured.
  ///
  /// In en, this message translates to:
  /// **'IPv6 is not captured by this session — IPv6 traffic stays outside the tunnel and keeps your current IP address.'**
  String get emberOpenvpnPagesIpv6IsNotCaptured;

  /// No description provided for @emberOpenvpnPagesItStoppedAtStage.
  ///
  /// In en, this message translates to:
  /// **'It stopped at stage \"{lastStage}\" with no clean shutdown — the full trail is in the engine log.'**
  String emberOpenvpnPagesItStoppedAtStage(String lastStage);

  /// No description provided for @emberOpenvpnPagesKillSwitchHoldingThe.
  ///
  /// In en, this message translates to:
  /// **'Kill switch holding: the session dropped, and its tunnel is being held so traffic stays blocked instead of going direct. Reconnect or disconnect to clear it.'**
  String get emberOpenvpnPagesKillSwitchHoldingThe;

  /// No description provided for @emberOpenvpnPagesLastSessionEndedUnexpectedly.
  ///
  /// In en, this message translates to:
  /// **'Last session ended unexpectedly'**
  String get emberOpenvpnPagesLastSessionEndedUnexpectedly;

  /// No description provided for @emberOpenvpnPagesLastSessionStage.
  ///
  /// In en, this message translates to:
  /// **'Last session stage: {lastStage}{value}'**
  String emberOpenvpnPagesLastSessionStage(String lastStage, String value);

  /// No description provided for @emberOpenvpnPagesMeasureLatency.
  ///
  /// In en, this message translates to:
  /// **'Measure latency'**
  String get emberOpenvpnPagesMeasureLatency;

  /// No description provided for @emberOpenvpnPagesNoProfileMatchesThe.
  ///
  /// In en, this message translates to:
  /// **'No profile matches the search.'**
  String get emberOpenvpnPagesNoProfileMatchesThe;

  /// No description provided for @emberOpenvpnPagesNoProfileSelected.
  ///
  /// In en, this message translates to:
  /// **'No profile selected.'**
  String get emberOpenvpnPagesNoProfileSelected;

  /// No description provided for @emberOpenvpnPagesNoProfilesYetImport.
  ///
  /// In en, this message translates to:
  /// **'No profiles yet — import a .ovpn file to get started.'**
  String get emberOpenvpnPagesNoProfilesYetImport;

  /// No description provided for @emberOpenvpnPagesNoSavedCredentialsFor.
  ///
  /// In en, this message translates to:
  /// **'No saved credentials for this profile.'**
  String get emberOpenvpnPagesNoSavedCredentialsFor;

  /// No description provided for @emberOpenvpnPagesNotHonouredOnA.
  ///
  /// In en, this message translates to:
  /// **'Not honoured on a phone: {value}'**
  String emberOpenvpnPagesNotHonouredOnA(String value);

  /// No description provided for @emberOpenvpnPagesOpenvpn.
  ///
  /// In en, this message translates to:
  /// **'OpenVPN'**
  String get emberOpenvpnPagesOpenvpn;

  /// No description provided for @emberOpenvpnPagesOpenvpnHereIsA.
  ///
  /// In en, this message translates to:
  /// **'OpenVPN here is a plain client for your own .ovpn profiles — manage them and their saved credentials in the Servers tab.'**
  String get emberOpenvpnPagesOpenvpnHereIsA;

  /// No description provided for @emberOpenvpnPagesOpenvpnLogs.
  ///
  /// In en, this message translates to:
  /// **'OpenVPN logs'**
  String get emberOpenvpnPagesOpenvpnLogs;

  /// No description provided for @emberOpenvpnPagesOpenvpnProfiles.
  ///
  /// In en, this message translates to:
  /// **'OpenVPN profiles'**
  String get emberOpenvpnPagesOpenvpnProfiles;

  /// No description provided for @emberOpenvpnPagesPasteAOvpnProfile.
  ///
  /// In en, this message translates to:
  /// **'Paste a .ovpn profile'**
  String get emberOpenvpnPagesPasteAOvpnProfile;

  /// No description provided for @emberOpenvpnPagesProfile.
  ///
  /// In en, this message translates to:
  /// **'Profile: {name}'**
  String emberOpenvpnPagesProfile(String name);

  /// No description provided for @emberOpenvpnPagesProfileName.
  ///
  /// In en, this message translates to:
  /// **'Profile name'**
  String get emberOpenvpnPagesProfileName;

  /// No description provided for @emberOpenvpnPagesProfiles.
  ///
  /// In en, this message translates to:
  /// **'Profiles'**
  String get emberOpenvpnPagesProfiles;

  /// No description provided for @emberOpenvpnPagesRemoveSaved.
  ///
  /// In en, this message translates to:
  /// **'Remove saved'**
  String get emberOpenvpnPagesRemoveSaved;

  /// No description provided for @emberOpenvpnPagesRenameProfile.
  ///
  /// In en, this message translates to:
  /// **'Rename profile'**
  String get emberOpenvpnPagesRenameProfile;

  /// No description provided for @emberOpenvpnPagesSaveOnThisDevice.
  ///
  /// In en, this message translates to:
  /// **'Save on this device (keystore)'**
  String get emberOpenvpnPagesSaveOnThisDevice;

  /// No description provided for @emberOpenvpnPagesSavedCredentials.
  ///
  /// In en, this message translates to:
  /// **'Saved credentials'**
  String get emberOpenvpnPagesSavedCredentials;

  /// No description provided for @emberOpenvpnPagesSavedCredentialsCouldNot.
  ///
  /// In en, this message translates to:
  /// **'Saved credentials could not be read on this device. Set them again to replace the entry.'**
  String get emberOpenvpnPagesSavedCredentialsCouldNot;

  /// No description provided for @emberOpenvpnPagesSavedCredentialsRemovedFor.
  ///
  /// In en, this message translates to:
  /// **'Saved credentials removed for {name}'**
  String emberOpenvpnPagesSavedCredentialsRemovedFor(String name);

  /// No description provided for @emberOpenvpnPagesSearchProfiles.
  ///
  /// In en, this message translates to:
  /// **'Search profiles'**
  String get emberOpenvpnPagesSearchProfiles;

  /// No description provided for @emberOpenvpnPagesSessionTrail.
  ///
  /// In en, this message translates to:
  /// **'Session trail'**
  String get emberOpenvpnPagesSessionTrail;

  /// No description provided for @emberOpenvpnPagesSetCredentials.
  ///
  /// In en, this message translates to:
  /// **'Set credentials'**
  String get emberOpenvpnPagesSetCredentials;

  /// No description provided for @emberOpenvpnPagesStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get emberOpenvpnPagesStatus;

  /// No description provided for @emberOpenvpnPagesThatProfileCouldNot.
  ///
  /// In en, this message translates to:
  /// **'that profile could not be imported'**
  String get emberOpenvpnPagesThatProfileCouldNot;

  /// No description provided for @emberOpenvpnPagesThatTextIsNot.
  ///
  /// In en, this message translates to:
  /// **'that text is not an OpenVPN client profile'**
  String get emberOpenvpnPagesThatTextIsNot;

  /// No description provided for @emberOpenvpnPagesTheCoreRejectedIt.
  ///
  /// In en, this message translates to:
  /// **'the core rejected it'**
  String get emberOpenvpnPagesTheCoreRejectedIt;

  /// No description provided for @emberOpenvpnPagesTheLogsCouldNot.
  ///
  /// In en, this message translates to:
  /// **'The logs could not be loaded.'**
  String get emberOpenvpnPagesTheLogsCouldNot;

  /// No description provided for @emberOpenvpnPagesTheOpenvpnCoreIs.
  ///
  /// In en, this message translates to:
  /// **'The OpenVPN core is not included in this build (it ships for arm64 phones).'**
  String get emberOpenvpnPagesTheOpenvpnCoreIs;

  /// No description provided for @emberOpenvpnPagesTheOpenvpnEngineFailed.
  ///
  /// In en, this message translates to:
  /// **'The OpenVPN engine failed'**
  String get emberOpenvpnPagesTheOpenvpnEngineFailed;

  /// No description provided for @emberOpenvpnPagesTheSavedCredentialsCould.
  ///
  /// In en, this message translates to:
  /// **'The saved credentials could not be read on this device — enter them again to replace them.'**
  String get emberOpenvpnPagesTheSavedCredentialsCould;

  /// No description provided for @emberOpenvpnPagesTheSavedCredentialsFor.
  ///
  /// In en, this message translates to:
  /// **'The saved credentials for {name} did not work. Re-enter them? The saved pair is replaced.'**
  String emberOpenvpnPagesTheSavedCredentialsFor(String name);

  /// No description provided for @emberOpenvpnPagesTheServerRejectedThe.
  ///
  /// In en, this message translates to:
  /// **'The server rejected the saved password'**
  String get emberOpenvpnPagesTheServerRejectedThe;

  /// No description provided for @emberOpenvpnPagesUsernameEmail.
  ///
  /// In en, this message translates to:
  /// **'Username / email'**
  String get emberOpenvpnPagesUsernameEmail;

  /// No description provided for @emberOpenvpnPagesYourOwnOvpnProfiles.
  ///
  /// In en, this message translates to:
  /// **'Your own .ovpn profiles — import one, tap to select, connect from Home. Long-press a profile to manage its saved credentials.'**
  String get emberOpenvpnPagesYourOwnOvpnProfiles;

  /// No description provided for @emberOpenvpnPagesYourOwnProfiles.
  ///
  /// In en, this message translates to:
  /// **'Your own profiles'**
  String get emberOpenvpnPagesYourOwnProfiles;

  /// No description provided for @emberPsiphonPagesAddCdnEdge.
  ///
  /// In en, this message translates to:
  /// **'Add CDN edge'**
  String get emberPsiphonPagesAddCdnEdge;

  /// No description provided for @emberPsiphonPagesAddCustomEdge.
  ///
  /// In en, this message translates to:
  /// **'Add custom edge'**
  String get emberPsiphonPagesAddCustomEdge;

  /// No description provided for @emberPsiphonPagesAggressiveTunnelEstablishmentAttempts.
  ///
  /// In en, this message translates to:
  /// **'Aggressive tunnel establishment attempts'**
  String get emberPsiphonPagesAggressiveTunnelEstablishmentAttempts;

  /// No description provided for @emberPsiphonPagesBridgeMode.
  ///
  /// In en, this message translates to:
  /// **'Bridge mode'**
  String get emberPsiphonPagesBridgeMode;

  /// No description provided for @emberPsiphonPagesBridgesOnly.
  ///
  /// In en, this message translates to:
  /// **'Bridges only'**
  String get emberPsiphonPagesBridgesOnly;

  /// No description provided for @emberPsiphonPagesCdnEdges.
  ///
  /// In en, this message translates to:
  /// **'CDN edges'**
  String get emberPsiphonPagesCdnEdges;

  /// No description provided for @emberPsiphonPagesCdnFronting.
  ///
  /// In en, this message translates to:
  /// **'CDN fronting'**
  String get emberPsiphonPagesCdnFronting;

  /// No description provided for @emberPsiphonPagesChainThroughTheUpstream.
  ///
  /// In en, this message translates to:
  /// **'Chain through the upstream proxy set below'**
  String get emberPsiphonPagesChainThroughTheUpstream;

  /// No description provided for @emberPsiphonPagesConnectionMethod.
  ///
  /// In en, this message translates to:
  /// **'Connection method'**
  String get emberPsiphonPagesConnectionMethod;

  /// No description provided for @emberPsiphonPagesConnectionStrategy.
  ///
  /// In en, this message translates to:
  /// **'Connection strategy'**
  String get emberPsiphonPagesConnectionStrategy;

  /// No description provided for @emberPsiphonPagesCustomEdgesAreTest.
  ///
  /// In en, this message translates to:
  /// **'Custom edges are test-only'**
  String get emberPsiphonPagesCustomEdgesAreTest;

  /// No description provided for @emberPsiphonPagesCustomTestOnlySni.
  ///
  /// In en, this message translates to:
  /// **'custom · test only · SNI {value}'**
  String emberPsiphonPagesCustomTestOnlySni(String value);

  /// No description provided for @emberPsiphonPagesDeleteTheSavedPsiphon.
  ///
  /// In en, this message translates to:
  /// **'Delete the saved Psiphon logs?'**
  String get emberPsiphonPagesDeleteTheSavedPsiphon;

  /// No description provided for @emberPsiphonPagesDisableTimeouts.
  ///
  /// In en, this message translates to:
  /// **'Disable timeouts'**
  String get emberPsiphonPagesDisableTimeouts;

  /// No description provided for @emberPsiphonPagesEachEntryIsTested.
  ///
  /// In en, this message translates to:
  /// **'Each entry is tested with a real TCP + TLS handshake; the number is that handshake\'s latency. Only built-in Akamai/Fastly edges feed the core — custom edges are a test-only watchlist.'**
  String get emberPsiphonPagesEachEntryIsTested;

  /// No description provided for @emberPsiphonPagesEdges.
  ///
  /// In en, this message translates to:
  /// **'{latDigits} edges'**
  String emberPsiphonPagesEdges(String latDigits);

  /// No description provided for @emberPsiphonPagesEnginePsiphon.
  ///
  /// In en, this message translates to:
  /// **'ENGINE · PSIPHON'**
  String get emberPsiphonPagesEnginePsiphon;

  /// No description provided for @emberPsiphonPagesEveryProtocolDirectNo.
  ///
  /// In en, this message translates to:
  /// **'Every protocol, direct — no fronting, no in-proxy'**
  String get emberPsiphonPagesEveryProtocolDirectNo;

  /// No description provided for @emberPsiphonPagesExitRegion.
  ///
  /// In en, this message translates to:
  /// **'Exit Region'**
  String get emberPsiphonPagesExitRegion;

  /// No description provided for @emberPsiphonPagesFeedTheFastestReachable.
  ///
  /// In en, this message translates to:
  /// **'Feed the fastest reachable edges to the core'**
  String get emberPsiphonPagesFeedTheFastestReachable;

  /// No description provided for @emberPsiphonPagesFrontedMeekAimedAt.
  ///
  /// In en, this message translates to:
  /// **'Fronted meek aimed at the tested clean edge IPs'**
  String get emberPsiphonPagesFrontedMeekAimedAt;

  /// No description provided for @emberPsiphonPagesIpOrHostname.
  ///
  /// In en, this message translates to:
  /// **'IP or hostname'**
  String get emberPsiphonPagesIpOrHostname;

  /// No description provided for @emberPsiphonPagesLastWinnerOnThis.
  ///
  /// In en, this message translates to:
  /// **'Last winner on this network: {psiphonMethodName}'**
  String emberPsiphonPagesLastWinnerOnThis(String psiphonMethodName);

  /// No description provided for @emberPsiphonPagesMeekThroughCdnFront.
  ///
  /// In en, this message translates to:
  /// **'Meek through CDN front domains, with scanned + tested edges'**
  String get emberPsiphonPagesMeekThroughCdnFront;

  /// No description provided for @emberPsiphonPagesNoBridges.
  ///
  /// In en, this message translates to:
  /// **'No bridges'**
  String get emberPsiphonPagesNoBridges;

  /// No description provided for @emberPsiphonPagesNoEdgesYetThe.
  ///
  /// In en, this message translates to:
  /// **'No edges yet — the built-in list loads with the engine, or add a custom edge below.'**
  String get emberPsiphonPagesNoEdgesYetThe;

  /// No description provided for @emberPsiphonPagesOnlyThroughYourPaired.
  ///
  /// In en, this message translates to:
  /// **'Only through your paired personal Conduit station'**
  String get emberPsiphonPagesOnlyThroughYourPaired;

  /// No description provided for @emberPsiphonPagesPaired.
  ///
  /// In en, this message translates to:
  /// **'Paired: {value}'**
  String emberPsiphonPagesPaired(String value);

  /// No description provided for @emberPsiphonPagesPasteAFriendS.
  ///
  /// In en, this message translates to:
  /// **'Paste a friend\'s psiphon://pair/ link to use their private Conduit station.'**
  String get emberPsiphonPagesPasteAFriendS;

  /// No description provided for @emberPsiphonPagesPersonalConduitPairing.
  ///
  /// In en, this message translates to:
  /// **'Personal Conduit pairing'**
  String get emberPsiphonPagesPersonalConduitPairing;

  /// No description provided for @emberPsiphonPagesPinThisEdge.
  ///
  /// In en, this message translates to:
  /// **'Pin this edge'**
  String get emberPsiphonPagesPinThisEdge;

  /// No description provided for @emberPsiphonPagesProbeTheEdgeList.
  ///
  /// In en, this message translates to:
  /// **'Probe the edge list with a TLS handshake at connect, so fresh results feed the core'**
  String get emberPsiphonPagesProbeTheEdgeList;

  /// No description provided for @emberPsiphonPagesPsiphon.
  ///
  /// In en, this message translates to:
  /// **'Psiphon'**
  String get emberPsiphonPagesPsiphon;

  /// No description provided for @emberPsiphonPagesPublicShirokhorshidServerSet.
  ///
  /// In en, this message translates to:
  /// **'Public Shirokhorshid server set instead of the built-in one'**
  String get emberPsiphonPagesPublicShirokhorshidServerSet;

  /// No description provided for @emberPsiphonPagesRemoveEdge.
  ///
  /// In en, this message translates to:
  /// **'Remove edge?'**
  String get emberPsiphonPagesRemoveEdge;

  /// No description provided for @emberPsiphonPagesRemovePairing.
  ///
  /// In en, this message translates to:
  /// **'Remove pairing'**
  String get emberPsiphonPagesRemovePairing;

  /// No description provided for @emberPsiphonPagesRemoveTheCustomEdge.
  ///
  /// In en, this message translates to:
  /// **'Remove the custom edge {value}?'**
  String emberPsiphonPagesRemoveTheCustomEdge(String value);

  /// No description provided for @emberPsiphonPagesSavePairing.
  ///
  /// In en, this message translates to:
  /// **'Save pairing'**
  String get emberPsiphonPagesSavePairing;

  /// No description provided for @emberPsiphonPagesScanCdnEdgesBefore.
  ///
  /// In en, this message translates to:
  /// **'Scan CDN edges before connecting'**
  String get emberPsiphonPagesScanCdnEdgesBefore;

  /// No description provided for @emberPsiphonPagesScannedTestedEdgesCarry.
  ///
  /// In en, this message translates to:
  /// **'Scanned + tested edges carry the fronted rung'**
  String get emberPsiphonPagesScannedTestedEdgesCarry;

  /// No description provided for @emberPsiphonPagesShiroBootstrap.
  ///
  /// In en, this message translates to:
  /// **'Shiro bootstrap'**
  String get emberPsiphonPagesShiroBootstrap;

  /// No description provided for @emberPsiphonPagesSlowerAttemptsFewerEarly.
  ///
  /// In en, this message translates to:
  /// **'Slower attempts, fewer early give-ups'**
  String get emberPsiphonPagesSlowerAttemptsFewerEarly;

  /// No description provided for @emberPsiphonPagesSni.
  ///
  /// In en, this message translates to:
  /// **'{value} · SNI {value2}'**
  String emberPsiphonPagesSni(String value, String value2);

  /// No description provided for @emberPsiphonPagesSniHostname.
  ///
  /// In en, this message translates to:
  /// **'SNI hostname'**
  String get emberPsiphonPagesSniHostname;

  /// No description provided for @emberPsiphonPagesSocks12700.
  ///
  /// In en, this message translates to:
  /// **'SOCKS 127.0.0.1:{latDigits}'**
  String emberPsiphonPagesSocks12700(String latDigits);

  /// No description provided for @emberPsiphonPagesStrongMode.
  ///
  /// In en, this message translates to:
  /// **'Strong mode'**
  String get emberPsiphonPagesStrongMode;

  /// No description provided for @emberPsiphonPagesTestAll.
  ///
  /// In en, this message translates to:
  /// **'Test all'**
  String get emberPsiphonPagesTestAll;

  /// No description provided for @emberPsiphonPagesThisIsNotA.
  ///
  /// In en, this message translates to:
  /// **'This is not a Conduit pairing link — it starts with psiphon://pair/'**
  String get emberPsiphonPagesThisIsNotA;

  /// No description provided for @emberPsiphonPagesTriesEachMethodIn.
  ///
  /// In en, this message translates to:
  /// **'Tries each method in order; the winner on this network goes first next time'**
  String get emberPsiphonPagesTriesEachMethodIn;

  /// No description provided for @emberPsiphonPagesTunnelThroughOtherUsers.
  ///
  /// In en, this message translates to:
  /// **'Tunnel through other users\' Conduit stations (WebRTC)'**
  String get emberPsiphonPagesTunnelThroughOtherUsers;

  /// No description provided for @emberPsiphonPagesUseFastestAutomatically.
  ///
  /// In en, this message translates to:
  /// **'Use fastest automatically'**
  String get emberPsiphonPagesUseFastestAutomatically;

  /// No description provided for @emberRegionhopPageBridgeCredentials.
  ///
  /// In en, this message translates to:
  /// **'Bridge credentials'**
  String get emberRegionhopPageBridgeCredentials;

  /// No description provided for @emberRegionhopPageConnectToPanel.
  ///
  /// In en, this message translates to:
  /// **'Connect to panel'**
  String get emberRegionhopPageConnectToPanel;

  /// No description provided for @emberRegionhopPageConnected.
  ///
  /// In en, this message translates to:
  /// **'CONNECTED · {value}'**
  String emberRegionhopPageConnected(String value);

  /// No description provided for @emberRegionhopPageCouldNotLoadThe.
  ///
  /// In en, this message translates to:
  /// **'Could not load the locations — {value}'**
  String emberRegionhopPageCouldNotLoadThe(String value);

  /// No description provided for @emberRegionhopPageEditPanelDetails.
  ///
  /// In en, this message translates to:
  /// **'Edit panel details'**
  String get emberRegionhopPageEditPanelDetails;

  /// No description provided for @emberRegionhopPageExit.
  ///
  /// In en, this message translates to:
  /// **'Exit {ip}'**
  String emberRegionhopPageExit(String ip);

  /// No description provided for @emberRegionhopPageExit2.
  ///
  /// In en, this message translates to:
  /// **'Exit {exitRegion}'**
  String emberRegionhopPageExit2(String exitRegion);

  /// No description provided for @emberRegionhopPageLoadingLocations.
  ///
  /// In en, this message translates to:
  /// **'LOADING LOCATIONS'**
  String get emberRegionhopPageLoadingLocations;

  /// No description provided for @emberRegionhopPageNoExitMeasuredYet.
  ///
  /// In en, this message translates to:
  /// **'No exit measured yet'**
  String get emberRegionhopPageNoExitMeasuredYet;

  /// No description provided for @emberRegionhopPageNoLocationsOnThis.
  ///
  /// In en, this message translates to:
  /// **'No locations on this panel yet — add them in the web panel.'**
  String get emberRegionhopPageNoLocationsOnThis;

  /// No description provided for @emberRegionhopPageOneLinePerLocation.
  ///
  /// In en, this message translates to:
  /// **'One line per location: name port user password'**
  String get emberRegionhopPageOneLinePerLocation;

  /// No description provided for @emberRegionhopPagePanel.
  ///
  /// In en, this message translates to:
  /// **'PANEL · {latDigits} {value}'**
  String emberRegionhopPagePanel(String latDigits, String value);

  /// No description provided for @emberRegionhopPagePanelNotConnected.
  ///
  /// In en, this message translates to:
  /// **'PANEL · NOT CONNECTED'**
  String get emberRegionhopPagePanelNotConnected;

  /// No description provided for @emberRegionhopPagePanelPassword.
  ///
  /// In en, this message translates to:
  /// **'Panel password'**
  String get emberRegionhopPagePanelPassword;

  /// No description provided for @emberRegionhopPagePanelUnreachable.
  ///
  /// In en, this message translates to:
  /// **'PANEL UNREACHABLE'**
  String get emberRegionhopPagePanelUnreachable;

  /// No description provided for @emberRegionhopPagePanelUrl.
  ///
  /// In en, this message translates to:
  /// **'Panel URL'**
  String get emberRegionhopPagePanelUrl;

  /// No description provided for @emberRegionhopPageRegionhop.
  ///
  /// In en, this message translates to:
  /// **'RegionHop'**
  String get emberRegionhopPageRegionhop;

  /// No description provided for @emberRegionhopPageRegionhopIsYourOwn.
  ///
  /// In en, this message translates to:
  /// **'RegionHop is your own server’s Psiphon exits: each location is a tunnel on the server, reached through an authenticated relay on the same box. Nothing here contacts the panel until you tap Connect.'**
  String get emberRegionhopPageRegionhopIsYourOwn;

  /// No description provided for @emberRegionhopPageSelfHostedPsiphonPanel.
  ///
  /// In en, this message translates to:
  /// **'Self-hosted Psiphon panel'**
  String get emberRegionhopPageSelfHostedPsiphonPanel;

  /// No description provided for @emberRegionhopPageTheFullPanelAddress.
  ///
  /// In en, this message translates to:
  /// **'The full panel address, including its path'**
  String get emberRegionhopPageTheFullPanelAddress;

  /// No description provided for @emberRegionhopPageThePanelReportedToo.
  ///
  /// In en, this message translates to:
  /// **'the panel reported too many login attempts'**
  String get emberRegionhopPageThePanelReportedToo;

  /// No description provided for @emberRegionhopPageTheTunnelIsUp.
  ///
  /// In en, this message translates to:
  /// **'The tunnel is up but the relay did not answer — check regionhop-relay@{name} on the server.'**
  String emberRegionhopPageTheTunnelIsUp(String name);

  /// No description provided for @emberUrnetworkEnginePagesAccount.
  ///
  /// In en, this message translates to:
  /// **'Account: {label}{value}'**
  String emberUrnetworkEnginePagesAccount(String label, String value);

  /// No description provided for @emberUrnetworkEnginePagesAppliesToTheNext.
  ///
  /// In en, this message translates to:
  /// **'Applies to the next connect'**
  String get emberUrnetworkEnginePagesAppliesToTheNext;

  /// No description provided for @emberUrnetworkEnginePagesBestAvailableIsThe.
  ///
  /// In en, this message translates to:
  /// **'Best Available is the default'**
  String get emberUrnetworkEnginePagesBestAvailableIsThe;

  /// No description provided for @emberUrnetworkEnginePagesBestAvailableUrnetworkPicks.
  ///
  /// In en, this message translates to:
  /// **'Best Available — URnetwork picks the strongest exit itself.'**
  String get emberUrnetworkEnginePagesBestAvailableUrnetworkPicks;

  /// No description provided for @emberUrnetworkEnginePagesConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected{value}'**
  String emberUrnetworkEnginePagesConnected(String value);

  /// No description provided for @emberUrnetworkEnginePagesConnectsWith.
  ///
  /// In en, this message translates to:
  /// **'Connects with: {label}'**
  String emberUrnetworkEnginePagesConnectsWith(String label);

  /// No description provided for @emberUrnetworkEnginePagesDeleteTheSavedUrnetwork.
  ///
  /// In en, this message translates to:
  /// **'Delete the saved URnetwork logs?'**
  String get emberUrnetworkEnginePagesDeleteTheSavedUrnetwork;

  /// No description provided for @emberUrnetworkEnginePagesEngine.
  ///
  /// In en, this message translates to:
  /// **'Engine'**
  String get emberUrnetworkEnginePagesEngine;

  /// No description provided for @emberUrnetworkEnginePagesLoadingLocations.
  ///
  /// In en, this message translates to:
  /// **'Loading locations…'**
  String get emberUrnetworkEnginePagesLoadingLocations;

  /// No description provided for @emberUrnetworkEnginePagesLocation.
  ///
  /// In en, this message translates to:
  /// **'Location: {reqName}'**
  String emberUrnetworkEnginePagesLocation(String reqName);

  /// No description provided for @emberUrnetworkEnginePagesLocation2.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get emberUrnetworkEnginePagesLocation2;

  /// No description provided for @emberUrnetworkEnginePagesLocation3.
  ///
  /// In en, this message translates to:
  /// **'Location: {locationName}'**
  String emberUrnetworkEnginePagesLocation3(String locationName);

  /// No description provided for @emberUrnetworkEnginePagesLocationBestAvailable.
  ///
  /// In en, this message translates to:
  /// **'Location: Best Available'**
  String get emberUrnetworkEnginePagesLocationBestAvailable;

  /// No description provided for @emberUrnetworkEnginePagesNoAccountYetAccounts.
  ///
  /// In en, this message translates to:
  /// **'No account yet. Accounts and hosted proxies live on the URnetwork page in Settings.'**
  String get emberUrnetworkEnginePagesNoAccountYetAccounts;

  /// No description provided for @emberUrnetworkEnginePagesNoLogsYet.
  ///
  /// In en, this message translates to:
  /// **'No logs yet.'**
  String get emberUrnetworkEnginePagesNoLogsYet;

  /// No description provided for @emberUrnetworkEnginePagesNoUrnetworkAccountAdd.
  ///
  /// In en, this message translates to:
  /// **'No URnetwork account — add one under Settings → URnetwork.'**
  String get emberUrnetworkEnginePagesNoUrnetworkAccountAdd;

  /// No description provided for @emberUrnetworkEnginePagesNoUrnetworkAccountYet.
  ///
  /// In en, this message translates to:
  /// **'No URnetwork account yet — add one under Settings → URnetwork.'**
  String get emberUrnetworkEnginePagesNoUrnetworkAccountYet;

  /// No description provided for @emberUrnetworkEnginePagesProviders.
  ///
  /// In en, this message translates to:
  /// **'Providers: {latDigits}'**
  String emberUrnetworkEnginePagesProviders(String latDigits);

  /// No description provided for @emberUrnetworkEnginePagesTheStrongestExitChosen.
  ///
  /// In en, this message translates to:
  /// **'The strongest exit, chosen by URnetwork'**
  String get emberUrnetworkEnginePagesTheStrongestExitChosen;

  /// No description provided for @emberUrnetworkEnginePagesTheUrnetworkCoreIs.
  ///
  /// In en, this message translates to:
  /// **'The URnetwork core is not included in this build (it ships for arm64 phones).'**
  String get emberUrnetworkEnginePagesTheUrnetworkCoreIs;

  /// No description provided for @emberUrnetworkEnginePagesTheUrnetworkEngineFailed.
  ///
  /// In en, this message translates to:
  /// **'The URnetwork engine failed to start'**
  String get emberUrnetworkEnginePagesTheUrnetworkEngineFailed;

  /// No description provided for @emberUrnetworkEnginePagesUrnetworkLogs.
  ///
  /// In en, this message translates to:
  /// **'URnetwork logs'**
  String get emberUrnetworkEnginePagesUrnetworkLogs;

  /// No description provided for @emberUrnetworkPageAddAccount.
  ///
  /// In en, this message translates to:
  /// **'Add account'**
  String get emberUrnetworkPageAddAccount;

  /// No description provided for @emberUrnetworkPageAddProxy.
  ///
  /// In en, this message translates to:
  /// **'Add proxy'**
  String get emberUrnetworkPageAddProxy;

  /// No description provided for @emberUrnetworkPageAnyProviderOnThe.
  ///
  /// In en, this message translates to:
  /// **'Any provider on the network'**
  String get emberUrnetworkPageAnyProviderOnThe;

  /// No description provided for @emberUrnetworkPageApiKey.
  ///
  /// In en, this message translates to:
  /// **'API key'**
  String get emberUrnetworkPageApiKey;

  /// No description provided for @emberUrnetworkPageApiKeyUrn.
  ///
  /// In en, this message translates to:
  /// **'API key (urn_…)'**
  String get emberUrnetworkPageApiKeyUrn;

  /// No description provided for @emberUrnetworkPageBalanceLeft.
  ///
  /// In en, this message translates to:
  /// **'Balance · {urFormatBytes} left'**
  String emberUrnetworkPageBalanceLeft(String urFormatBytes);

  /// No description provided for @emberUrnetworkPageBestAvailable.
  ///
  /// In en, this message translates to:
  /// **'Best available'**
  String get emberUrnetworkPageBestAvailable;

  /// No description provided for @emberUrnetworkPageConfigs.
  ///
  /// In en, this message translates to:
  /// **'{profileCount} configs'**
  String emberUrnetworkPageConfigs(String profileCount);

  /// No description provided for @emberUrnetworkPageDeleteProxy.
  ///
  /// In en, this message translates to:
  /// **'Delete proxy'**
  String get emberUrnetworkPageDeleteProxy;

  /// No description provided for @emberUrnetworkPageDeleteThisHostedProxy.
  ///
  /// In en, this message translates to:
  /// **'Delete this hosted proxy from the account? Its profiles are removed and the proxy stops working everywhere it was used.'**
  String get emberUrnetworkPageDeleteThisHostedProxy;

  /// No description provided for @emberUrnetworkPageExitReplacing.
  ///
  /// In en, this message translates to:
  /// **'exit replacing'**
  String get emberUrnetworkPageExitReplacing;

  /// No description provided for @emberUrnetworkPageLabelOptional.
  ///
  /// In en, this message translates to:
  /// **'Label (optional)'**
  String get emberUrnetworkPageLabelOptional;

  /// No description provided for @emberUrnetworkPageLeft.
  ///
  /// In en, this message translates to:
  /// **'{label} · {urFormatBytes} left{value}'**
  String emberUrnetworkPageLeft(
    String label,
    String urFormatBytes,
    String value,
  );

  /// No description provided for @emberUrnetworkPageNewHostedProxy.
  ///
  /// In en, this message translates to:
  /// **'New hosted proxy'**
  String get emberUrnetworkPageNewHostedProxy;

  /// No description provided for @emberUrnetworkPageNoConfigsYet.
  ///
  /// In en, this message translates to:
  /// **'No configs yet'**
  String get emberUrnetworkPageNoConfigsYet;

  /// No description provided for @emberUrnetworkPageNoHostedProxiesOn.
  ///
  /// In en, this message translates to:
  /// **'No hosted proxies on this account yet — add one to get its configs.'**
  String get emberUrnetworkPageNoHostedProxiesOn;

  /// No description provided for @emberUrnetworkPageNoUrnetworkAccountsYet.
  ///
  /// In en, this message translates to:
  /// **'No URnetwork accounts yet. Add an account with its API key and its hosted proxies appear as configs, named by their exit country.'**
  String get emberUrnetworkPageNoUrnetworkAccountsYet;

  /// No description provided for @emberUrnetworkPageNotRefreshedYet.
  ///
  /// In en, this message translates to:
  /// **'Not refreshed yet'**
  String get emberUrnetworkPageNotRefreshedYet;

  /// No description provided for @emberUrnetworkPageOneProvideru2019sExitYours.
  ///
  /// In en, this message translates to:
  /// **'One provider’s exit, yours alone, reporting its country. Off: a shared exit in the country.'**
  String get emberUrnetworkPageOneProvideru2019sExitYours;

  /// No description provided for @emberUrnetworkPageProviders.
  ///
  /// In en, this message translates to:
  /// **'{providerCount} providers'**
  String emberUrnetworkPageProviders(String providerCount);

  /// No description provided for @emberUrnetworkPageRefreshed.
  ///
  /// In en, this message translates to:
  /// **'Refreshed {_timeOf}'**
  String emberUrnetworkPageRefreshed(String _timeOf);

  /// No description provided for @emberUrnetworkPageRemoveAccount.
  ///
  /// In en, this message translates to:
  /// **'Remove account'**
  String get emberUrnetworkPageRemoveAccount;

  /// No description provided for @emberUrnetworkPageRemoveItsApiKey.
  ///
  /// In en, this message translates to:
  /// **'Remove {displayName}? Its API key is deleted from the vault and its managed profiles are removed. The account itself at URnetwork is not touched.'**
  String emberUrnetworkPageRemoveItsApiKey(String displayName);

  /// No description provided for @emberUrnetworkPageResidentialExitsFromYour.
  ///
  /// In en, this message translates to:
  /// **'Residential exits from your URnetwork accounts'**
  String get emberUrnetworkPageResidentialExitsFromYour;

  /// No description provided for @emberUrnetworkPageSharedExit.
  ///
  /// In en, this message translates to:
  /// **'Shared exit'**
  String get emberUrnetworkPageSharedExit;

  /// No description provided for @emberUrnetworkPageTheKeyIsStored.
  ///
  /// In en, this message translates to:
  /// **'The key is stored in the device vault only — never in the app’s settings or backups.'**
  String get emberUrnetworkPageTheKeyIsStored;

  /// No description provided for @emberUrnetworkPageUniqueExit.
  ///
  /// In en, this message translates to:
  /// **'unique exit'**
  String get emberUrnetworkPageUniqueExit;

  /// No description provided for @emberUrnetworkPageUniqueExitUrPro.
  ///
  /// In en, this message translates to:
  /// **'Unique exit (UR Pro)'**
  String get emberUrnetworkPageUniqueExitUrPro;

  /// No description provided for @emberUrnetworkPageUrPro.
  ///
  /// In en, this message translates to:
  /// **'UR Pro'**
  String get emberUrnetworkPageUrPro;

  /// No description provided for @emberUrnetworkPageUrnetwork.
  ///
  /// In en, this message translates to:
  /// **'URnetwork'**
  String get emberUrnetworkPageUrnetwork;

  /// No description provided for @emberUrnetworkPageUrnetworkAnsweredInAn.
  ///
  /// In en, this message translates to:
  /// **'URnetwork answered in an unexpected way.'**
  String get emberUrnetworkPageUrnetworkAnsweredInAn;

  /// No description provided for @emberUrnetworkPageWaitingForAnExit.
  ///
  /// In en, this message translates to:
  /// **'waiting for an exit'**
  String get emberUrnetworkPageWaitingForAnExit;

  /// No description provided for @emberWarpSettingsPageAFreshWarpIdentity.
  ///
  /// In en, this message translates to:
  /// **'A fresh WARP identity is saved.'**
  String get emberWarpSettingsPageAFreshWarpIdentity;

  /// No description provided for @emberWarpSettingsPageAWarpIdentityIs.
  ///
  /// In en, this message translates to:
  /// **'A WARP identity is saved on this device. It is never re-registered silently — only the Renew button below replaces it.'**
  String get emberWarpSettingsPageAWarpIdentityIs;

  /// No description provided for @emberWarpSettingsPageChainExitShaping.
  ///
  /// In en, this message translates to:
  /// **'Chain exit shaping'**
  String get emberWarpSettingsPageChainExitShaping;

  /// No description provided for @emberWarpSettingsPageCoreLogTail.
  ///
  /// In en, this message translates to:
  /// **'Core log (tail)'**
  String get emberWarpSettingsPageCoreLogTail;

  /// No description provided for @emberWarpSettingsPageEchLookupResolverDoh.
  ///
  /// In en, this message translates to:
  /// **'ECH lookup resolver (DoH)'**
  String get emberWarpSettingsPageEchLookupResolverDoh;

  /// No description provided for @emberWarpSettingsPageEmberwarpSettings.
  ///
  /// In en, this message translates to:
  /// **'EmberWarp settings'**
  String get emberWarpSettingsPageEmberwarpSettings;

  /// No description provided for @emberWarpSettingsPageExitDialModeExact.
  ///
  /// In en, this message translates to:
  /// **'Exit dial mode (exact text)'**
  String get emberWarpSettingsPageExitDialModeExact;

  /// No description provided for @emberWarpSettingsPageExitFinalmaskJson.
  ///
  /// In en, this message translates to:
  /// **'Exit finalmask (JSON)'**
  String get emberWarpSettingsPageExitFinalmaskJson;

  /// No description provided for @emberWarpSettingsPageExitLocationEmptyAny.
  ///
  /// In en, this message translates to:
  /// **'Exit location (empty = any)'**
  String get emberWarpSettingsPageExitLocationEmptyAny;

  /// No description provided for @emberWarpSettingsPageFragmentTheFirstFlight.
  ///
  /// In en, this message translates to:
  /// **'Fragment the first flight (H2)'**
  String get emberWarpSettingsPageFragmentTheFirstFlight;

  /// No description provided for @emberWarpSettingsPageGatewayScan.
  ///
  /// In en, this message translates to:
  /// **'Gateway scan'**
  String get emberWarpSettingsPageGatewayScan;

  /// No description provided for @emberWarpSettingsPageGoolWgOverMasque.
  ///
  /// In en, this message translates to:
  /// **'Gool (WG over MASQUE)'**
  String get emberWarpSettingsPageGoolWgOverMasque;

  /// No description provided for @emberWarpSettingsPageHttp2Tcp.
  ///
  /// In en, this message translates to:
  /// **'HTTP/2 (TCP)'**
  String get emberWarpSettingsPageHttp2Tcp;

  /// No description provided for @emberWarpSettingsPageInTunnelDnsEmpty.
  ///
  /// In en, this message translates to:
  /// **'In-tunnel DNS (empty = core default)'**
  String get emberWarpSettingsPageInTunnelDnsEmpty;

  /// No description provided for @emberWarpSettingsPageIpVersion.
  ///
  /// In en, this message translates to:
  /// **'IP version'**
  String get emberWarpSettingsPageIpVersion;

  /// No description provided for @emberWarpSettingsPageKnownEndpoints.
  ///
  /// In en, this message translates to:
  /// **'Known endpoints'**
  String get emberWarpSettingsPageKnownEndpoints;

  /// No description provided for @emberWarpSettingsPageMasqueSni.
  ///
  /// In en, this message translates to:
  /// **'MASQUE SNI'**
  String get emberWarpSettingsPageMasqueSni;

  /// No description provided for @emberWarpSettingsPageMimMasqueOverMasque.
  ///
  /// In en, this message translates to:
  /// **'MiM (MASQUE over MASQUE)'**
  String get emberWarpSettingsPageMimMasqueOverMasque;

  /// No description provided for @emberWarpSettingsPageNoIdentityYetThe.
  ///
  /// In en, this message translates to:
  /// **'No identity yet: the first connect registers one anonymously with Cloudflare.'**
  String get emberWarpSettingsPageNoIdentityYetThe;

  /// No description provided for @emberWarpSettingsPagePinnedGatewayHostPort.
  ///
  /// In en, this message translates to:
  /// **'Pinned gateway (host:port, empty = scan)'**
  String get emberWarpSettingsPagePinnedGatewayHostPort;

  /// No description provided for @emberWarpSettingsPagePinningSetsTheGateway.
  ///
  /// In en, this message translates to:
  /// **'Pinning sets the gateway above; clearing it hands the search back to the core scan.'**
  String get emberWarpSettingsPagePinningSetsTheGateway;

  /// No description provided for @emberWarpSettingsPageQuicH3.
  ///
  /// In en, this message translates to:
  /// **'QUIC (H3)'**
  String get emberWarpSettingsPageQuicH3;

  /// No description provided for @emberWarpSettingsPageResetIdentity.
  ///
  /// In en, this message translates to:
  /// **'Reset identity'**
  String get emberWarpSettingsPageResetIdentity;

  /// No description provided for @emberWarpSettingsPageResetIdentity2.
  ///
  /// In en, this message translates to:
  /// **'Reset identity?'**
  String get emberWarpSettingsPageResetIdentity2;

  /// No description provided for @emberWarpSettingsPageTheRenewalDidNot.
  ///
  /// In en, this message translates to:
  /// **'The renewal did not complete — check the connection and try again.'**
  String get emberWarpSettingsPageTheRenewalDidNot;

  /// No description provided for @emberWarpSettingsPageTheSavedWarpIdentity.
  ///
  /// In en, this message translates to:
  /// **'The saved WARP identity is discarded. The next connect registers a fresh one.'**
  String get emberWarpSettingsPageTheSavedWarpIdentity;

  /// No description provided for @emberWarpSettingsPageTheUnderlayEveryV2ray.
  ///
  /// In en, this message translates to:
  /// **'The underlay every V2Ray session dials through. Applies to the next session.'**
  String get emberWarpSettingsPageTheUnderlayEveryV2ray;

  /// No description provided for @emberWarpSettingsPageTheseTwoShapeThe.
  ///
  /// In en, this message translates to:
  /// **'These two shape the exit hop when EmberWarp runs as the V2Ray underlay: the exit-node is the hop that really dials. In standalone EmberWarp mode there is no Xray in the path, so they rest.'**
  String get emberWarpSettingsPageTheseTwoShapeThe;

  /// No description provided for @emberWarpSettingsPageWithEchOnThe.
  ///
  /// In en, this message translates to:
  /// **'With ECH on, the gateway lookup always uses an encrypted resolver — never plain DNS.'**
  String get emberWarpSettingsPageWithEchOnThe;

  /// No description provided for @emberWgScanPageConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting…'**
  String get emberWgScanPageConnecting;

  /// No description provided for @emberWgScanPageCurrentEndpoint.
  ///
  /// In en, this message translates to:
  /// **'Current endpoint: {address}:{port}'**
  String emberWgScanPageCurrentEndpoint(String address, String port);

  /// No description provided for @emberWgScanPageDisconnectBeforeScanningThe.
  ///
  /// In en, this message translates to:
  /// **'Disconnect before scanning — the probes must travel directly, not through the running tunnel.'**
  String get emberWgScanPageDisconnectBeforeScanningThe;

  /// No description provided for @emberWgScanPageEndpointScanningProbesCloudflare.
  ///
  /// In en, this message translates to:
  /// **'Endpoint scanning probes Cloudflare WARP endpoints — this config’s peer is not a WARP peer, so a scan could never find an answer for it.'**
  String get emberWgScanPageEndpointScanningProbesCloudflare;

  /// No description provided for @emberWgScanPageHandshakeMs.
  ///
  /// In en, this message translates to:
  /// **'handshake {latDigits} ms'**
  String emberWgScanPageHandshakeMs(String latDigits);

  /// No description provided for @emberWgScanPageNoEndpointAnsweredThe.
  ///
  /// In en, this message translates to:
  /// **'No endpoint answered the handshake. The network may be filtering WireGuard, or the sampled endpoints are down.'**
  String get emberWgScanPageNoEndpointAnsweredThe;

  /// No description provided for @emberWgScanPageProbedOfEndpoints.
  ///
  /// In en, this message translates to:
  /// **'Probed {latDigits} of {latDigits2} endpoints…'**
  String emberWgScanPageProbedOfEndpoints(String latDigits, String latDigits2);

  /// No description provided for @emberWgScanPageScanAgain.
  ///
  /// In en, this message translates to:
  /// **'Scan again'**
  String get emberWgScanPageScanAgain;

  /// No description provided for @emberWgScanPageScanEndpoints.
  ///
  /// In en, this message translates to:
  /// **'Scan endpoints'**
  String get emberWgScanPageScanEndpoints;

  /// No description provided for @emberWgScanPageStartScan.
  ///
  /// In en, this message translates to:
  /// **'Start scan'**
  String get emberWgScanPageStartScan;

  /// No description provided for @emberWgScanPageThatEndpointAnsweredThe.
  ///
  /// In en, this message translates to:
  /// **'That endpoint answered the scan but the tunnel did not start — check the core logs.'**
  String get emberWgScanPageThatEndpointAnsweredThe;

  /// No description provided for @emberWgScanPageTheScanCouldNot.
  ///
  /// In en, this message translates to:
  /// **'The scan could not run. Try again.'**
  String get emberWgScanPageTheScanCouldNot;

  /// No description provided for @emberWgScanPageTheScanSamplesEndpoints.
  ///
  /// In en, this message translates to:
  /// **'The scan samples endpoints from Cloudflare’s WARP ranges and probes each with a real WireGuard handshake using this config’s own keys and AmneziaWG parameters. Only endpoints that answer the handshake are listed, with the handshake time.'**
  String get emberWgScanPageTheScanSamplesEndpoints;

  /// No description provided for @emberWgScanPageThisConfigu2019sKeysOr.
  ///
  /// In en, this message translates to:
  /// **'This config’s keys or AmneziaWG values could not be used for a handshake probe. Check the config in the editor first.'**
  String get emberWgScanPageThisConfigu2019sKeysOr;

  /// No description provided for @emberWgScanPageWorkingEndpointTapOne.
  ///
  /// In en, this message translates to:
  /// **'{latDigits} working endpoint{value} — tap one to use it and connect.'**
  String emberWgScanPageWorkingEndpointTapOne(String latDigits, String value);

  /// No description provided for @emberWireguardPagesAddManually.
  ///
  /// In en, this message translates to:
  /// **'Add manually'**
  String get emberWireguardPagesAddManually;

  /// No description provided for @emberWireguardPagesAllowedIps.
  ///
  /// In en, this message translates to:
  /// **'ALLOWED IPS'**
  String get emberWireguardPagesAllowedIps;

  /// No description provided for @emberWireguardPagesAmneziawg20.
  ///
  /// In en, this message translates to:
  /// **'AmneziaWG 2.0'**
  String get emberWireguardPagesAmneziawg20;

  /// No description provided for @emberWireguardPagesAmneziawgFailedRunningPlain.
  ///
  /// In en, this message translates to:
  /// **'AmneziaWG failed — running plain WireGuard'**
  String get emberWireguardPagesAmneziawgFailedRunningPlain;

  /// No description provided for @emberWireguardPagesAmneziawgRunsObfuscated.
  ///
  /// In en, this message translates to:
  /// **'AmneziaWG — runs obfuscated'**
  String get emberWireguardPagesAmneziawgRunsObfuscated;

  /// No description provided for @emberWireguardPagesAppsAllAppsUse.
  ///
  /// In en, this message translates to:
  /// **'Apps: all apps use this tunnel'**
  String get emberWireguardPagesAppsAllAppsUse;

  /// No description provided for @emberWireguardPagesAppsAppsBypassThis.
  ///
  /// In en, this message translates to:
  /// **'Apps: {latDigits} apps bypass this tunnel'**
  String emberWireguardPagesAppsAppsBypassThis(String latDigits);

  /// No description provided for @emberWireguardPagesAppsOnlySelectedApps.
  ///
  /// In en, this message translates to:
  /// **'Apps: only {latDigits} selected apps use this tunnel'**
  String emberWireguardPagesAppsOnlySelectedApps(String latDigits);

  /// No description provided for @emberWireguardPagesBringYourOwnConfig.
  ///
  /// In en, this message translates to:
  /// **'Bring your own config'**
  String get emberWireguardPagesBringYourOwnConfig;

  /// No description provided for @emberWireguardPagesCarriesThePeeru2019sUdp.
  ///
  /// In en, this message translates to:
  /// **'Carries the peer’s UDP inside a WebSocket tunnel (wstunnel) — for networks where the WireGuard endpoint is blocked but a ws/wss endpoint passes. A wstunnel server must run at the other end; it dials the real peer. Applies to WireGuard configs on the V2Ray engine; AmneziaWG-engine sessions are not wrapped.'**
  String get emberWireguardPagesCarriesThePeeru2019sUdp;

  /// No description provided for @emberWireguardPagesConfigFileSaved.
  ///
  /// In en, this message translates to:
  /// **'Config file saved'**
  String get emberWireguardPagesConfigFileSaved;

  /// No description provided for @emberWireguardPagesConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected: {displayName}'**
  String emberWireguardPagesConnected(String displayName);

  /// No description provided for @emberWireguardPagesCopyAConfFileu2019s.
  ///
  /// In en, this message translates to:
  /// **'Copy a .conf file’s text first, then tap import'**
  String get emberWireguardPagesCopyAConfFileu2019s;

  /// No description provided for @emberWireguardPagesCopyAWireguardLink.
  ///
  /// In en, this message translates to:
  /// **'Copy a wireguard:// link first, then tap import'**
  String get emberWireguardPagesCopyAWireguardLink;

  /// No description provided for @emberWireguardPagesCouldNotReadThat.
  ///
  /// In en, this message translates to:
  /// **'Could not read that file'**
  String get emberWireguardPagesCouldNotReadThat;

  /// No description provided for @emberWireguardPagesCouldNotReadThe.
  ///
  /// In en, this message translates to:
  /// **'Could not read the clipboard'**
  String get emberWireguardPagesCouldNotReadThe;

  /// No description provided for @emberWireguardPagesDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete {displayName}?'**
  String emberWireguardPagesDelete(String displayName);

  /// No description provided for @emberWireguardPagesEndpoint.
  ///
  /// In en, this message translates to:
  /// **'ENDPOINT {address}:{port}'**
  String emberWireguardPagesEndpoint(String address, String port);

  /// No description provided for @emberWireguardPagesEngineWireguard.
  ///
  /// In en, this message translates to:
  /// **'ENGINE · WIREGUARD'**
  String get emberWireguardPagesEngineWireguard;

  /// No description provided for @emberWireguardPagesEnterTheWstunnelServer.
  ///
  /// In en, this message translates to:
  /// **'Enter the wstunnel server URL.'**
  String get emberWireguardPagesEnterTheWstunnelServer;

  /// No description provided for @emberWireguardPagesExit.
  ///
  /// In en, this message translates to:
  /// **'Exit: {value}'**
  String emberWireguardPagesExit(String value);

  /// No description provided for @emberWireguardPagesExit2.
  ///
  /// In en, this message translates to:
  /// **'Exit {exitIp}{value}'**
  String emberWireguardPagesExit2(String exitIp, String value);

  /// No description provided for @emberWireguardPagesExitUnverified.
  ///
  /// In en, this message translates to:
  /// **'Exit: unverified'**
  String get emberWireguardPagesExitUnverified;

  /// No description provided for @emberWireguardPagesExitVerifiedThroughThe.
  ///
  /// In en, this message translates to:
  /// **'Exit verified through the tunnel'**
  String get emberWireguardPagesExitVerifiedThroughThe;

  /// No description provided for @emberWireguardPagesExportConf.
  ///
  /// In en, this message translates to:
  /// **'Export .conf'**
  String get emberWireguardPagesExportConf;

  /// No description provided for @emberWireguardPagesFindAFasterEndpoint.
  ///
  /// In en, this message translates to:
  /// **'Find a faster endpoint'**
  String get emberWireguardPagesFindAFasterEndpoint;

  /// No description provided for @emberWireguardPagesHandshakeSAgo.
  ///
  /// In en, this message translates to:
  /// **'Handshake {latDigits}s ago'**
  String emberWireguardPagesHandshakeSAgo(String latDigits);

  /// No description provided for @emberWireguardPagesHowItRuns.
  ///
  /// In en, this message translates to:
  /// **'How it runs'**
  String get emberWireguardPagesHowItRuns;

  /// No description provided for @emberWireguardPagesImportConfFile.
  ///
  /// In en, this message translates to:
  /// **'Import .conf file'**
  String get emberWireguardPagesImportConfFile;

  /// No description provided for @emberWireguardPagesImportFile.
  ///
  /// In en, this message translates to:
  /// **'Import file'**
  String get emberWireguardPagesImportFile;

  /// No description provided for @emberWireguardPagesImportedConfig.
  ///
  /// In en, this message translates to:
  /// **'Imported {latDigits} config{value}{value2}{value3}{value4}'**
  String emberWireguardPagesImportedConfig(
    String latDigits,
    String value,
    String value2,
    String value3,
    String value4,
  );

  /// No description provided for @emberWireguardPagesImportedConfig2.
  ///
  /// In en, this message translates to:
  /// **'Imported {latDigits} config{value}'**
  String emberWireguardPagesImportedConfig2(String latDigits, String value);

  /// No description provided for @emberWireguardPagesJ1J3NotSupported.
  ///
  /// In en, this message translates to:
  /// **'J1–J3 not supported by this engine — ignored'**
  String get emberWireguardPagesJ1J3NotSupported;

  /// No description provided for @emberWireguardPagesLastHandshake.
  ///
  /// In en, this message translates to:
  /// **'LAST HANDSHAKE'**
  String get emberWireguardPagesLastHandshake;

  /// No description provided for @emberWireguardPagesLinkCopied.
  ///
  /// In en, this message translates to:
  /// **'Link copied'**
  String get emberWireguardPagesLinkCopied;

  /// No description provided for @emberWireguardPagesNameForTheImported.
  ///
  /// In en, this message translates to:
  /// **'Name for the imported config'**
  String get emberWireguardPagesNameForTheImported;

  /// No description provided for @emberWireguardPagesNoHandshakeYetThe.
  ///
  /// In en, this message translates to:
  /// **'No handshake yet — the peer has not answered.'**
  String get emberWireguardPagesNoHandshakeYetThe;

  /// No description provided for @emberWireguardPagesNoPeerOfThis.
  ///
  /// In en, this message translates to:
  /// **'No peer of this config carried traffic — the endpoints may be filtered or down'**
  String get emberWireguardPagesNoPeerOfThis;

  /// No description provided for @emberWireguardPagesNoResponseYet.
  ///
  /// In en, this message translates to:
  /// **'No response yet'**
  String get emberWireguardPagesNoResponseYet;

  /// No description provided for @emberWireguardPagesNoWireguardConfigsYet.
  ///
  /// In en, this message translates to:
  /// **'No WireGuard configs yet — import a .conf file or a wireguard:// link in the configurations panel.'**
  String get emberWireguardPagesNoWireguardConfigsYet;

  /// No description provided for @emberWireguardPagesNothingHereYetImport.
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet. Import a .conf file from storage, or paste its text; several peers in one file become a fallback group.'**
  String get emberWireguardPagesNothingHereYetImport;

  /// No description provided for @emberWireguardPagesNothingImportableInThe.
  ///
  /// In en, this message translates to:
  /// **'Nothing importable in the clipboard'**
  String get emberWireguardPagesNothingImportableInThe;

  /// No description provided for @emberWireguardPagesPasteConf.
  ///
  /// In en, this message translates to:
  /// **'Paste .conf'**
  String get emberWireguardPagesPasteConf;

  /// No description provided for @emberWireguardPagesPasteLink.
  ///
  /// In en, this message translates to:
  /// **'Paste link'**
  String get emberWireguardPagesPasteLink;

  /// No description provided for @emberWireguardPagesPeersFallbackOn.
  ///
  /// In en, this message translates to:
  /// **'{latDigits} peers · fallback on'**
  String emberWireguardPagesPeersFallbackOn(String latDigits);

  /// No description provided for @emberWireguardPagesPing.
  ///
  /// In en, this message translates to:
  /// **'Ping —'**
  String get emberWireguardPagesPing;

  /// No description provided for @emberWireguardPagesPingFailed.
  ///
  /// In en, this message translates to:
  /// **'Ping failed'**
  String get emberWireguardPagesPingFailed;

  /// No description provided for @emberWireguardPagesPingMs.
  ///
  /// In en, this message translates to:
  /// **'Ping {latDigits}ms'**
  String emberWireguardPagesPingMs(String latDigits);

  /// No description provided for @emberWireguardPagesSAgo.
  ///
  /// In en, this message translates to:
  /// **'s ago'**
  String get emberWireguardPagesSAgo;

  /// No description provided for @emberWireguardPagesSaveUrl.
  ///
  /// In en, this message translates to:
  /// **'Save URL'**
  String get emberWireguardPagesSaveUrl;

  /// No description provided for @emberWireguardPagesScanCloudflareWarpEndpoints.
  ///
  /// In en, this message translates to:
  /// **'Scan Cloudflare WARP endpoints with this config’s own handshake.'**
  String get emberWireguardPagesScanCloudflareWarpEndpoints;

  /// No description provided for @emberWireguardPagesScanQr.
  ///
  /// In en, this message translates to:
  /// **'Scan QR'**
  String get emberWireguardPagesScanQr;

  /// No description provided for @emberWireguardPagesSelectAWireguardConfig.
  ///
  /// In en, this message translates to:
  /// **'Select a WireGuard config first, then scan for its fastest endpoint.'**
  String get emberWireguardPagesSelectAWireguardConfig;

  /// No description provided for @emberWireguardPagesSessionsForwardThroughThis.
  ///
  /// In en, this message translates to:
  /// **'Sessions forward through this server.'**
  String get emberWireguardPagesSessionsForwardThroughThis;

  /// No description provided for @emberWireguardPagesThatFileIsNot.
  ///
  /// In en, this message translates to:
  /// **'That file is not a valid WireGuard config'**
  String get emberWireguardPagesThatFileIsNot;

  /// No description provided for @emberWireguardPagesThatFileIsToo.
  ///
  /// In en, this message translates to:
  /// **'That file is too large to import (4 MB max)'**
  String get emberWireguardPagesThatFileIsToo;

  /// No description provided for @emberWireguardPagesThatTextIsNot.
  ///
  /// In en, this message translates to:
  /// **'That text is not a WireGuard config — no [Interface] section'**
  String get emberWireguardPagesThatTextIsNot;

  /// No description provided for @emberWireguardPagesTheUrlMustStart.
  ///
  /// In en, this message translates to:
  /// **'The URL must start with ws:// or wss:// — nothing was saved.'**
  String get emberWireguardPagesTheUrlMustStart;

  /// No description provided for @emberWireguardPagesTheUrlMustStart2.
  ///
  /// In en, this message translates to:
  /// **'The URL must start with ws:// or wss://.'**
  String get emberWireguardPagesTheUrlMustStart2;

  /// No description provided for @emberWireguardPagesThisRemovesTheConfig.
  ///
  /// In en, this message translates to:
  /// **'This removes the config and its stored traffic totals. If it is connected, it is disconnected first.'**
  String get emberWireguardPagesThisRemovesTheConfig;

  /// No description provided for @emberWireguardPagesTrafficIsFlowing.
  ///
  /// In en, this message translates to:
  /// **'Traffic is flowing'**
  String get emberWireguardPagesTrafficIsFlowing;

  /// No description provided for @emberWireguardPagesTunnelIsUpBut.
  ///
  /// In en, this message translates to:
  /// **'Tunnel is up, but the peer has not answered yet — no traffic has flowed and the exit is unverified.'**
  String get emberWireguardPagesTunnelIsUpBut;

  /// No description provided for @emberWireguardPagesTunnelUp.
  ///
  /// In en, this message translates to:
  /// **'Tunnel up: {displayName}'**
  String emberWireguardPagesTunnelUp(String displayName);

  /// No description provided for @emberWireguardPagesWireguard.
  ///
  /// In en, this message translates to:
  /// **'WireGuard'**
  String get emberWireguardPagesWireguard;

  /// No description provided for @emberWireguardPagesWireguardConfigInThe.
  ///
  /// In en, this message translates to:
  /// **'{latDigits} WireGuard config{value} in the store'**
  String emberWireguardPagesWireguardConfigInThe(
    String latDigits,
    String value,
  );

  /// No description provided for @emberWireguardPagesWireguardConfigPickOne.
  ///
  /// In en, this message translates to:
  /// **'{latDigits} WireGuard config{value} — pick one in the configurations panel.'**
  String emberWireguardPagesWireguardConfigPickOne(
    String latDigits,
    String value,
  );

  /// No description provided for @emberWireguardPagesWireguardConfigurations.
  ///
  /// In en, this message translates to:
  /// **'WireGuard configurations'**
  String get emberWireguardPagesWireguardConfigurations;

  /// No description provided for @emberWireguardPagesWireguardOverWebsocket.
  ///
  /// In en, this message translates to:
  /// **'WireGuard over WebSocket'**
  String get emberWireguardPagesWireguardOverWebsocket;

  /// No description provided for @emberWireguardPagesWireguardRidesTheV2ray.
  ///
  /// In en, this message translates to:
  /// **'WireGuard rides the V2Ray engine’s core as an outbound — the same tunnel, stats and routing as every other config. A config with several peers tries them in order until one carries traffic (peer fallback). A config with AmneziaWG parameters runs on Ember’s AmneziaWG engine instead, with the obfuscation applied for real; a peer the obfuscated tunnel cannot reach falls back to plain WireGuard.'**
  String get emberWireguardPagesWireguardRidesTheV2ray;

  /// No description provided for @emberWireguardPagesWstunnelServerUrl.
  ///
  /// In en, this message translates to:
  /// **'wstunnel server URL'**
  String get emberWireguardPagesWstunnelServerUrl;

  /// No description provided for @emberWireguardPagesYourOwnConfigsNo.
  ///
  /// In en, this message translates to:
  /// **'Your own configs, no account'**
  String get emberWireguardPagesYourOwnConfigsNo;

  /// No description provided for @emberMozillaBootstrapOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get emberMozillaBootstrapOff;

  /// No description provided for @emberMozillaBootstrapDirect.
  ///
  /// In en, this message translates to:
  /// **'Direct'**
  String get emberMozillaBootstrapDirect;

  /// No description provided for @emberPsiphonPagesAutoFrontedAndPlain.
  ///
  /// In en, this message translates to:
  /// **'Auto — fronted and plain rungs alternate'**
  String get emberPsiphonPagesAutoFrontedAndPlain;

  /// No description provided for @emberPsiphonPagesBridgesOnlyNoPlain.
  ///
  /// In en, this message translates to:
  /// **'Bridges only — no plain direct rung'**
  String get emberPsiphonPagesBridgesOnlyNoPlain;

  /// No description provided for @emberPsiphonPagesNoBridgesDirectAnd.
  ///
  /// In en, this message translates to:
  /// **'No bridges — direct and relayed only'**
  String get emberPsiphonPagesNoBridgesDirectAnd;

  /// No description provided for @emberWireguardPagesImportNoteAwg.
  ///
  /// In en, this message translates to:
  /// **' — AmneziaWG parameters found: runs with AmneziaWG obfuscation (falls back to plain WireGuard if the obfuscated tunnel cannot reach the server)'**
  String get emberWireguardPagesImportNoteAwg;

  /// No description provided for @emberWireguardPagesImportNoteJ.
  ///
  /// In en, this message translates to:
  /// **' — note: J1–J3 parameters are not supported by this engine and are ignored'**
  String get emberWireguardPagesImportNoteJ;

  /// No description provided for @emberWireguardPagesImportNoteFamily.
  ///
  /// In en, this message translates to:
  /// **' — note: {familyNote}'**
  String emberWireguardPagesImportNoteFamily(String familyNote);

  /// No description provided for @emberLanternServersLine.
  ///
  /// In en, this message translates to:
  /// **'{latDigits} SERVERS · {mode}'**
  String emberLanternServersLine(String latDigits, String mode);

  /// No description provided for @emberLanternModePrivate.
  ///
  /// In en, this message translates to:
  /// **'PRIVATE'**
  String get emberLanternModePrivate;

  /// No description provided for @emberLanternModeAutomatic.
  ///
  /// In en, this message translates to:
  /// **'AUTOMATIC'**
  String get emberLanternModeAutomatic;

  /// No description provided for @emberLanternModePinned.
  ///
  /// In en, this message translates to:
  /// **'PINNED'**
  String get emberLanternModePinned;

  /// No description provided for @emberOpenvpnPagesNoCleanStop.
  ///
  /// In en, this message translates to:
  /// **' (no clean stop)'**
  String get emberOpenvpnPagesNoCleanStop;

  /// No description provided for @emberPsiphonPagesAStation.
  ///
  /// In en, this message translates to:
  /// **'a station'**
  String get emberPsiphonPagesAStation;

  /// No description provided for @emberAccountsAddAnyway.
  ///
  /// In en, this message translates to:
  /// **'Add anyway'**
  String get emberAccountsAddAnyway;

  /// No description provided for @emberAccountsUnencryptedSubscription.
  ///
  /// In en, this message translates to:
  /// **'Unencrypted subscription'**
  String get emberAccountsUnencryptedSubscription;

  /// No description provided for @emberBatteryReportLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get emberBatteryReportLoading;

  /// No description provided for @emberEmergencyTryWarp.
  ///
  /// In en, this message translates to:
  /// **'Try WARP'**
  String get emberEmergencyTryWarp;

  /// No description provided for @emberFastestPruneSheetAndMore.
  ///
  /// In en, this message translates to:
  /// **'{keptNames} · and {latDigits} more'**
  String emberFastestPruneSheetAndMore(String keptNames, String latDigits);

  /// No description provided for @emberFastestPruneSheetConfigs.
  ///
  /// In en, this message translates to:
  /// **'{scopeName} · {latDigits} configs'**
  String emberFastestPruneSheetConfigs(String scopeName, String latDigits);

  /// No description provided for @emberFastestPruneSheetConfigs2.
  ///
  /// In en, this message translates to:
  /// **'{latDigits} configs'**
  String emberFastestPruneSheetConfigs2(String latDigits);

  /// No description provided for @emberFastestPruneSheetIsTheActiveConfig.
  ///
  /// In en, this message translates to:
  /// **'\"{value}\" is the active config — it stays even though it is outside the fastest {latDigits}.'**
  String emberFastestPruneSheetIsTheActiveConfig(
    String value,
    String latDigits,
  );

  /// No description provided for @emberFastestPruneSheetKeepOnlyTheFastest.
  ///
  /// In en, this message translates to:
  /// **'Keep only the fastest'**
  String get emberFastestPruneSheetKeepOnlyTheFastest;

  /// No description provided for @emberFastestPruneSheetNoTestResultsYet.
  ///
  /// In en, this message translates to:
  /// **'No test results yet in this scope — run Test All to measure every config first. Pruning without results would delete configs blind.'**
  String get emberFastestPruneSheetNoTestResultsYet;

  /// No description provided for @emberFastestPruneSheetOfThemNeverTested.
  ///
  /// In en, this message translates to:
  /// **'{latDigits} of them never tested'**
  String emberFastestPruneSheetOfThemNeverTested(String latDigits);

  /// No description provided for @emberFastestPruneSheetOnlyConfigsInThis.
  ///
  /// In en, this message translates to:
  /// **'Only {latDigits} configs in this scope — already within the fastest {latDigits2}.'**
  String emberFastestPruneSheetOnlyConfigsInThis(
    String latDigits,
    String latDigits2,
  );

  /// No description provided for @emberFastestPruneSheetOnlyOfConfigsHave.
  ///
  /// In en, this message translates to:
  /// **'Only {latDigits} of {latDigits2} configs have test results — the fastest {latDigits3} cannot be picked from that alone. Run Test All to measure the rest first.'**
  String emberFastestPruneSheetOnlyOfConfigsHave(
    String latDigits,
    String latDigits2,
    String latDigits3,
  );

  /// No description provided for @emberFastestPruneSheetOnlyTestedConfigsCan.
  ///
  /// In en, this message translates to:
  /// **'Only {latDigits} tested configs can be kept — the rest exit in excluded countries, so there is nothing to prune.'**
  String emberFastestPruneSheetOnlyTestedConfigsCan(String latDigits);

  /// No description provided for @emberFastestPruneSheetRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove {latDigits}'**
  String emberFastestPruneSheetRemove(String latDigits);

  /// No description provided for @emberFastestPruneSheetRunTestAll.
  ///
  /// In en, this message translates to:
  /// **'Run Test All'**
  String get emberFastestPruneSheetRunTestAll;

  /// No description provided for @emberFastestPruneSheetThisDeletesTheRemoved.
  ///
  /// In en, this message translates to:
  /// **'This deletes the removed profiles from this device and cannot be undone.{value}'**
  String emberFastestPruneSheetThisDeletesTheRemoved(String value);

  /// No description provided for @emberLeakTestPageCannotBeMeasuredFrom.
  ///
  /// In en, this message translates to:
  /// **'Cannot be measured from the app: only the resolver knows where it answers from. What the app controls is WHICH resolver is used (above).'**
  String get emberLeakTestPageCannotBeMeasuredFrom;

  /// No description provided for @emberLeakTestPageCheckWhetherThisResolver.
  ///
  /// In en, this message translates to:
  /// **'{dnsEndpoint} — check whether this resolver is reached through the tunnel.'**
  String emberLeakTestPageCheckWhetherThisResolver(String dnsEndpoint);

  /// No description provided for @emberLeakTestPageCouldNotBeRead.
  ///
  /// In en, this message translates to:
  /// **'Could not be read for this engine yet — give the session a few seconds.'**
  String get emberLeakTestPageCouldNotBeRead;

  /// No description provided for @emberLeakTestPageDnsCountryVsExit.
  ///
  /// In en, this message translates to:
  /// **'DNS country vs exit country'**
  String get emberLeakTestPageDnsCountryVsExit;

  /// No description provided for @emberLeakTestPageEncryptCopy.
  ///
  /// In en, this message translates to:
  /// **'ENCRYPT & COPY'**
  String get emberLeakTestPageEncryptCopy;

  /// No description provided for @emberLeakTestPageEncryptDiagnostics.
  ///
  /// In en, this message translates to:
  /// **'Encrypt diagnostics'**
  String get emberLeakTestPageEncryptDiagnostics;

  /// No description provided for @emberLeakTestPageEncryptedDiagnosticsCopiedThe.
  ///
  /// In en, this message translates to:
  /// **'Encrypted diagnostics copied — the password is the only way back in; Ember does not keep it.'**
  String get emberLeakTestPageEncryptedDiagnosticsCopiedThe;

  /// No description provided for @emberLeakTestPageExitCountry.
  ///
  /// In en, this message translates to:
  /// **'Exit country'**
  String get emberLeakTestPageExitCountry;

  /// No description provided for @emberLeakTestPageExitIp.
  ///
  /// In en, this message translates to:
  /// **'Exit IP'**
  String get emberLeakTestPageExitIp;

  /// No description provided for @emberLeakTestPageExportEncrypted.
  ///
  /// In en, this message translates to:
  /// **'EXPORT ENCRYPTED'**
  String get emberLeakTestPageExportEncrypted;

  /// No description provided for @emberLeakTestPageExportLog.
  ///
  /// In en, this message translates to:
  /// **'EXPORT LOG'**
  String get emberLeakTestPageExportLog;

  /// No description provided for @emberLeakTestPageLiveJournal.
  ///
  /// In en, this message translates to:
  /// **'LIVE JOURNAL'**
  String get emberLeakTestPageLiveJournal;

  /// No description provided for @emberLeakTestPageNotReadYet.
  ///
  /// In en, this message translates to:
  /// **'Not read yet.'**
  String get emberLeakTestPageNotReadYet;

  /// No description provided for @emberLeakTestPageNothingIsConnectedConnect.
  ///
  /// In en, this message translates to:
  /// **'Nothing is connected — connect first, then run the test.'**
  String get emberLeakTestPageNothingIsConnectedConnect;

  /// No description provided for @emberLeakTestPageRepeatThePassword.
  ///
  /// In en, this message translates to:
  /// **'Repeat the password'**
  String get emberLeakTestPageRepeatThePassword;

  /// No description provided for @emberLeakTestPageRunAgain.
  ///
  /// In en, this message translates to:
  /// **'Run again'**
  String get emberLeakTestPageRunAgain;

  /// No description provided for @emberLeakTestPageRunAllChecks.
  ///
  /// In en, this message translates to:
  /// **'RUN ALL CHECKS'**
  String get emberLeakTestPageRunAllChecks;

  /// No description provided for @emberLeakTestPageTheAddressTheInternet.
  ///
  /// In en, this message translates to:
  /// **'{exitIp} — the address the internet sees. Ember has no pre-VPN reading of your real address to compare it with, so this row cannot prove the tunnel is carrying you.'**
  String emberLeakTestPageTheAddressTheInternet(String exitIp);

  /// No description provided for @emberLeakTestPageTheInAppWebrtc.
  ///
  /// In en, this message translates to:
  /// **'The in-app WebRTC probe gathered no ICE host candidates — WebRTC exposes no local address from inside the app right now.'**
  String get emberLeakTestPageTheInAppWebrtc;

  /// No description provided for @emberLeakTestPageTheInAppWebrtc2.
  ///
  /// In en, this message translates to:
  /// **'The in-app WebRTC probe saw {length} ICE host candidate(s): {value}. The tunnel interface\'s own address is expected here; an address from your home or office LAN in this list is what a WebRTC leak looks like to a page that asks.'**
  String emberLeakTestPageTheInAppWebrtc2(String length, String value);

  /// No description provided for @emberLeakTestPageThePasswordsDoNot.
  ///
  /// In en, this message translates to:
  /// **'The passwords do not match.'**
  String get emberLeakTestPageThePasswordsDoNot;

  /// No description provided for @emberLeakTestPageThisEngineManagesIts.
  ///
  /// In en, this message translates to:
  /// **'This engine manages its own DNS; the app cannot see which resolver answers.'**
  String get emberLeakTestPageThisEngineManagesIts;

  /// No description provided for @emberLeakTestPageThisSessionIsConfigured.
  ///
  /// In en, this message translates to:
  /// **'{dnsEndpoint} — this session is configured to reach its resolver through the tunnel, encrypted. That is the configuration; the app cannot watch the queries themselves.'**
  String emberLeakTestPageThisSessionIsConfigured(String dnsEndpoint);

  /// No description provided for @emberLeakTestPageUseAtLeast8.
  ///
  /// In en, this message translates to:
  /// **'Use at least 8 characters.'**
  String get emberLeakTestPageUseAtLeast8;

  /// No description provided for @emberLeakTestPageWebrtcInAppProbe.
  ///
  /// In en, this message translates to:
  /// **'WebRTC (in-app probe)'**
  String get emberLeakTestPageWebrtcInAppProbe;

  /// No description provided for @emberLeakTestPageWebrtcLivesInBrowsers.
  ///
  /// In en, this message translates to:
  /// **'WebRTC lives in browsers and calling apps, not in the tunnel — the app cannot measure it. While connected, a browser leak-test page shows what WebRTC reveals; with the VPN up it should show the exit IP, not your real one.'**
  String get emberLeakTestPageWebrtcLivesInBrowsers;

  /// No description provided for @emberLeakTestPageWhatTheOutsideWorld.
  ///
  /// In en, this message translates to:
  /// **'What the outside world sees while you are connected — and what no app can measure from the phone itself.'**
  String get emberLeakTestPageWhatTheOutsideWorld;

  /// No description provided for @emberLicensesPageCcBySa4.
  ///
  /// In en, this message translates to:
  /// **'CC BY-SA 4.0'**
  String get emberLicensesPageCcBySa4;

  /// No description provided for @emberLicensesPageDnsttClient.
  ///
  /// In en, this message translates to:
  /// **'dnstt client'**
  String get emberLicensesPageDnsttClient;

  /// No description provided for @emberLicensesPageEmberwarpCore.
  ///
  /// In en, this message translates to:
  /// **'EmberWarp core'**
  String get emberLicensesPageEmberwarpCore;

  /// No description provided for @emberLicensesPageGeoipDataNotice.
  ///
  /// In en, this message translates to:
  /// **'GeoIP data notice'**
  String get emberLicensesPageGeoipDataNotice;

  /// No description provided for @emberLicensesPageGnuAfferoGeneralPublic.
  ///
  /// In en, this message translates to:
  /// **'GNU Affero General Public License 3.0'**
  String get emberLicensesPageGnuAfferoGeneralPublic;

  /// No description provided for @emberLicensesPageGnuAgpl30.
  ///
  /// In en, this message translates to:
  /// **'GNU AGPL-3.0'**
  String get emberLicensesPageGnuAgpl30;

  /// No description provided for @emberLicensesPageGnuGpl30.
  ///
  /// In en, this message translates to:
  /// **'GNU GPL-3.0'**
  String get emberLicensesPageGnuGpl30;

  /// No description provided for @emberLicensesPageGnuGpl302.
  ///
  /// In en, this message translates to:
  /// **'GNU GPL-3.0-or-later'**
  String get emberLicensesPageGnuGpl302;

  /// No description provided for @emberLicensesPageMitLicense.
  ///
  /// In en, this message translates to:
  /// **'MIT License'**
  String get emberLicensesPageMitLicense;

  /// No description provided for @emberLicensesPageMozillaPublicLicense2.
  ///
  /// In en, this message translates to:
  /// **'Mozilla Public License 2.0'**
  String get emberLicensesPageMozillaPublicLicense2;

  /// No description provided for @emberLicensesPageOfflineCountryDataV2fly.
  ///
  /// In en, this message translates to:
  /// **'Offline country data (v2fly/geoip)'**
  String get emberLicensesPageOfflineCountryDataV2fly;

  /// No description provided for @emberLicensesPageOpenvpn3Core.
  ///
  /// In en, this message translates to:
  /// **'OpenVPN3 core'**
  String get emberLicensesPageOpenvpn3Core;

  /// No description provided for @emberLicensesPagePsiphonCore.
  ///
  /// In en, this message translates to:
  /// **'Psiphon core'**
  String get emberLicensesPagePsiphonCore;

  /// No description provided for @emberLicensesPagePublicDomainCc0.
  ///
  /// In en, this message translates to:
  /// **'Public domain (CC0)'**
  String get emberLicensesPagePublicDomainCc0;

  /// No description provided for @emberLicensesPageReadTheAgpl3.
  ///
  /// In en, this message translates to:
  /// **'Read the AGPL-3.0 text'**
  String get emberLicensesPageReadTheAgpl3;

  /// No description provided for @emberLicensesPageReadTheCcBy.
  ///
  /// In en, this message translates to:
  /// **'Read the CC BY-SA 4.0 text'**
  String get emberLicensesPageReadTheCcBy;

  /// No description provided for @emberLicensesPageReadTheDataNotice.
  ///
  /// In en, this message translates to:
  /// **'Read the data notice'**
  String get emberLicensesPageReadTheDataNotice;

  /// No description provided for @emberLicensesPageReadTheGpl3.
  ///
  /// In en, this message translates to:
  /// **'Read the GPL-3.0 text'**
  String get emberLicensesPageReadTheGpl3;

  /// No description provided for @emberLicensesPageReadTheMitText.
  ///
  /// In en, this message translates to:
  /// **'Read the MIT text'**
  String get emberLicensesPageReadTheMitText;

  /// No description provided for @emberLicensesPageShirokhorshidBootstrap.
  ///
  /// In en, this message translates to:
  /// **'Shirokhorshid bootstrap'**
  String get emberLicensesPageShirokhorshidBootstrap;

  /// No description provided for @emberLicensesPageSourceErebeWstunnel.
  ///
  /// In en, this message translates to:
  /// **'Source: erebe/wstunnel'**
  String get emberLicensesPageSourceErebeWstunnel;

  /// No description provided for @emberLicensesPageSourceMatinsenpaiSenpaiscanner.
  ///
  /// In en, this message translates to:
  /// **'Source: matinsenpai/senpaiscanner'**
  String get emberLicensesPageSourceMatinsenpaiSenpaiscanner;

  /// No description provided for @emberLicensesPageSourceMygodDnstt.
  ///
  /// In en, this message translates to:
  /// **'Source: Mygod/dnstt'**
  String get emberLicensesPageSourceMygodDnstt;

  /// No description provided for @emberLicensesPageSourceOpenvpnOpenvpn3.
  ///
  /// In en, this message translates to:
  /// **'Source: OpenVPN/openvpn3'**
  String get emberLicensesPageSourceOpenvpnOpenvpn3;

  /// No description provided for @emberLicensesPageSourcePatternihaAether.
  ///
  /// In en, this message translates to:
  /// **'Source: patterniha/Aether'**
  String get emberLicensesPageSourcePatternihaAether;

  /// No description provided for @emberLicensesPageSourcePsiphonLabsPsiphon.
  ///
  /// In en, this message translates to:
  /// **'Source: Psiphon-Labs/psiphon-tunnel-core'**
  String get emberLicensesPageSourcePsiphonLabsPsiphon;

  /// No description provided for @emberLicensesPageSourceShirokhorshidShirokhorshidAndroid.
  ///
  /// In en, this message translates to:
  /// **'Source: shirokhorshid/shirokhorshid-android'**
  String get emberLicensesPageSourceShirokhorshidShirokhorshidAndroid;

  /// No description provided for @emberLicensesPageSourceV2flyGeoip.
  ///
  /// In en, this message translates to:
  /// **'Source: v2fly/geoip'**
  String get emberLicensesPageSourceV2flyGeoip;

  /// No description provided for @emberLicensesPageSourceWgtunnelAndroid.
  ///
  /// In en, this message translates to:
  /// **'Source: wgtunnel/android'**
  String get emberLicensesPageSourceWgtunnelAndroid;

  /// No description provided for @emberLicensesPageSourceWgtunnelCore.
  ///
  /// In en, this message translates to:
  /// **'Source: wgtunnel/core'**
  String get emberLicensesPageSourceWgtunnelCore;

  /// No description provided for @emberLicensesPageSourceXtlsXrayCore.
  ///
  /// In en, this message translates to:
  /// **'Source: XTLS/Xray-core'**
  String get emberLicensesPageSourceXtlsXrayCore;

  /// No description provided for @emberLicensesPageTheAmneziawgEngineThe.
  ///
  /// In en, this message translates to:
  /// **'The AmneziaWG engine: the tunnel backend, its Android JNI bridge and its config parser, from the WG Tunnel project by Zane Schepke and contributors. Its tunnel library is built on amneziawg-go by the Amnezia VPN team (MIT License), its config parser embeds a Curve25519 implementation (Apache License 2.0), and the backend links hev-socks5-tunnel, Copyright (c) hev and contributors (MIT License), per the core’s NOTICE file.'**
  String get emberLicensesPageTheAmneziawgEngineThe;

  /// No description provided for @emberLicensesPageTheDnsttUnderlayu2019sTunnel.
  ///
  /// In en, this message translates to:
  /// **'The DNSTT underlay’s tunnel client, by David Fifield and contributors — DNS tunnel transport for the V2Ray chain.'**
  String get emberLicensesPageTheDnsttUnderlayu2019sTunnel;

  /// No description provided for @emberLicensesPageTheLicenseTextCould.
  ///
  /// In en, this message translates to:
  /// **'The license text could not be loaded.'**
  String get emberLicensesPageTheLicenseTextCould;

  /// No description provided for @emberLicensesPageTheNoticeTextCould.
  ///
  /// In en, this message translates to:
  /// **'The notice text could not be loaded.'**
  String get emberLicensesPageTheNoticeTextCould;

  /// No description provided for @emberLicensesPageTheOfflineCountryTables.
  ///
  /// In en, this message translates to:
  /// **'The offline country tables the app consults when an exit lookup cannot name a country: adapted from the v2fly/geoip release 202610050438 — country ranges converted to sorted, merged IP ranges, with private, test and unspecified groups omitted. The v2fly project also credits free IP geolocation data by DB-IP (CC BY 4.0).'**
  String get emberLicensesPageTheOfflineCountryTables;

  /// No description provided for @emberLicensesPageTheOpenvpnEngineS.
  ///
  /// In en, this message translates to:
  /// **'The OpenVPN engine’s protocol core.'**
  String get emberLicensesPageTheOpenvpnEngineS;

  /// No description provided for @emberLicensesPageTheOptionalShiroBootstrap.
  ///
  /// In en, this message translates to:
  /// **'The optional Shiro bootstrap in Psiphon settings: the public partner bootstrap from the Shirokhorshid project (Shirokhorshid/MehrON) — identity set, embedded server list and fronting overrides, used only when the toggle is on.'**
  String get emberLicensesPageTheOptionalShiroBootstrap;

  /// No description provided for @emberLicensesPageThePsiphonEngineu2019sTunnel.
  ///
  /// In en, this message translates to:
  /// **'The Psiphon engine’s tunnel core (psiphon-tunnel-core, by Psiphon Inc. and contributors), run through its Android host library.'**
  String get emberLicensesPageThePsiphonEngineu2019sTunnel;

  /// No description provided for @emberLicensesPageTheSenpaiEndpointScanner.
  ///
  /// In en, this message translates to:
  /// **'The Senpai endpoint scanner in the DPI Lab, by matinsenpai and contributors — the binary ships unmodified from the LML release, under the MIT License.'**
  String get emberLicensesPageTheSenpaiEndpointScanner;

  /// No description provided for @emberLicensesPageTheV2rayEngineWith.
  ///
  /// In en, this message translates to:
  /// **'The V2Ray engine, with the dialMode / Finalmask / +one patches from the patterniha fork of XTLS/Xray-core.'**
  String get emberLicensesPageTheV2rayEngineWith;

  /// No description provided for @emberLicensesPageTheWarpEngineIs.
  ///
  /// In en, this message translates to:
  /// **'The WARP engine is built from the Aether client by patterniha (source at commit d58f9d5), renamed as its trademark policy requires. Under the AGPL, the complete corresponding source is available at the link below, and the full license text ships with the app.'**
  String get emberLicensesPageTheWarpEngineIs;

  /// No description provided for @emberLicensesPageTheWireguardOverWebsocket.
  ///
  /// In en, this message translates to:
  /// **'The WireGuard-over-WebSocket forwarder, by erebe and contributors.'**
  String get emberLicensesPageTheWireguardOverWebsocket;

  /// No description provided for @emberLicensesPageWgTunnelBackend.
  ///
  /// In en, this message translates to:
  /// **'WG Tunnel backend'**
  String get emberLicensesPageWgTunnelBackend;

  /// No description provided for @emberLicensesPageWstunnelClient.
  ///
  /// In en, this message translates to:
  /// **'wstunnel client'**
  String get emberLicensesPageWstunnelClient;

  /// No description provided for @emberLicensesPageXrayCorePatched.
  ///
  /// In en, this message translates to:
  /// **'Xray core (patched)'**
  String get emberLicensesPageXrayCorePatched;

  /// No description provided for @emberPairingAllCodesReceivedEnter.
  ///
  /// In en, this message translates to:
  /// **'All codes received — enter the password.'**
  String get emberPairingAllCodesReceivedEnter;

  /// No description provided for @emberPairingClearedPointTheCamera.
  ///
  /// In en, this message translates to:
  /// **'Cleared — point the camera at the transfer codes.'**
  String get emberPairingClearedPointTheCamera;

  /// No description provided for @emberPairingCodeOfScanThem.
  ///
  /// In en, this message translates to:
  /// **'Code {value} of {length} — scan them in any order on the other device.'**
  String emberPairingCodeOfScanThem(String value, String length);

  /// No description provided for @emberPairingCreateTransferCodes.
  ///
  /// In en, this message translates to:
  /// **'Create transfer codes'**
  String get emberPairingCreateTransferCodes;

  /// No description provided for @emberPairingFromGallery.
  ///
  /// In en, this message translates to:
  /// **'From gallery'**
  String get emberPairingFromGallery;

  /// No description provided for @emberPairingGotOfCodes.
  ///
  /// In en, this message translates to:
  /// **'Got {received} of {total} codes…'**
  String emberPairingGotOfCodes(String received, String total);

  /// No description provided for @emberPairingNoTransferCodeFound.
  ///
  /// In en, this message translates to:
  /// **'No transfer code found in that image.'**
  String get emberPairingNoTransferCodeFound;

  /// No description provided for @emberPairingPointTheCameraAt.
  ///
  /// In en, this message translates to:
  /// **'Point the camera at the transfer codes.'**
  String get emberPairingPointTheCameraAt;

  /// No description provided for @emberPairingSendToAnotherDevice.
  ///
  /// In en, this message translates to:
  /// **'Send to another device'**
  String get emberPairingSendToAnotherDevice;

  /// No description provided for @emberPairingStartOver.
  ///
  /// In en, this message translates to:
  /// **'Start over'**
  String get emberPairingStartOver;

  /// No description provided for @emberPairingThatCodeBelongsTo.
  ///
  /// In en, this message translates to:
  /// **'That code belongs to a different transfer ({received} of {total} collected here). Start over to receive that one instead.'**
  String emberPairingThatCodeBelongsTo(String received, String total);

  /// No description provided for @emberPairingThatPayloadIsNot.
  ///
  /// In en, this message translates to:
  /// **'That payload is not an Ember backup.'**
  String get emberPairingThatPayloadIsNot;

  /// No description provided for @emberPairingTheSavedDataCould.
  ///
  /// In en, this message translates to:
  /// **'The saved data could not be read, so there is nothing to send.'**
  String get emberPairingTheSavedDataCould;

  /// No description provided for @emberPairingTransferPassword.
  ///
  /// In en, this message translates to:
  /// **'Transfer password'**
  String get emberPairingTransferPassword;

  /// No description provided for @emberPairingTransferredConfigsSubscriptions.
  ///
  /// In en, this message translates to:
  /// **'Transferred: {profiles} configs, {subscriptions} subscriptions{value}{value2}{value3}'**
  String emberPairingTransferredConfigsSubscriptions(
    String profiles,
    String subscriptions,
    String value,
    String value2,
    String value3,
  );

  /// No description provided for @emberPairingUseAPasswordOf.
  ///
  /// In en, this message translates to:
  /// **'Use a password of at least 4 characters.'**
  String get emberPairingUseAPasswordOf;

  /// No description provided for @emberPairingWrongPasswordOrThe.
  ///
  /// In en, this message translates to:
  /// **'Wrong password, or the codes are damaged.'**
  String get emberPairingWrongPasswordOrThe;

  /// No description provided for @emberPairingYourConfigsAndSubscriptions.
  ///
  /// In en, this message translates to:
  /// **'Your configs and subscriptions are sealed with a password only you know — the QR codes alone reveal nothing. On the other device: Settings → Restore → Receive from another device.'**
  String get emberPairingYourConfigsAndSubscriptions;

  /// No description provided for @emberQrPagesCouldNotImportThat.
  ///
  /// In en, this message translates to:
  /// **'Could not import that text.'**
  String get emberQrPagesCouldNotImportThat;

  /// No description provided for @emberQrPagesCouldNotReadThat.
  ///
  /// In en, this message translates to:
  /// **'Could not read that file.'**
  String get emberQrPagesCouldNotReadThat;

  /// No description provided for @emberQrPagesImportFromAFile.
  ///
  /// In en, this message translates to:
  /// **'Import from a file'**
  String get emberQrPagesImportFromAFile;

  /// No description provided for @emberQrPagesNoQrCodeFound.
  ///
  /// In en, this message translates to:
  /// **'No QR code found in that image'**
  String get emberQrPagesNoQrCodeFound;

  /// No description provided for @emberQrPagesNoteThisLinkWas.
  ///
  /// In en, this message translates to:
  /// **'Note: this link was past its expiry — imported anyway (expiry is advisory).'**
  String get emberQrPagesNoteThisLinkWas;

  /// No description provided for @emberQrPagesPointTheCameraAt.
  ///
  /// In en, this message translates to:
  /// **'Point the camera at a QR code — a config link or a subscription URL.'**
  String get emberQrPagesPointTheCameraAt;

  /// No description provided for @emberQrPagesScanWithEmberOn.
  ///
  /// In en, this message translates to:
  /// **'Scan with Ember on another device to add this subscription there.'**
  String get emberQrPagesScanWithEmberOn;

  /// No description provided for @emberQrPagesSubscriptionAddedConfig.
  ///
  /// In en, this message translates to:
  /// **'Subscription \"{name}\" added ({configs} config{value})'**
  String emberQrPagesSubscriptionAddedConfig(
    String name,
    String configs,
    String value,
  );

  /// No description provided for @emberQrPagesThatPasswordDidNot.
  ///
  /// In en, this message translates to:
  /// **'That password did not open the protected link.'**
  String get emberQrPagesThatPasswordDidNot;

  /// No description provided for @emberQrPagesThisShareLinkIs.
  ///
  /// In en, this message translates to:
  /// **'This share link is protected with a password.'**
  String get emberQrPagesThisShareLinkIs;

  /// No description provided for @emberQrPagesThisSubscriptionAddressUses.
  ///
  /// In en, this message translates to:
  /// **'This subscription address uses plain http, not https. The address itself is a private key, and anyone on the network path could read it and the configs it returns, or replace them. Add it only if you trust this network.'**
  String get emberQrPagesThisSubscriptionAddressUses;

  /// No description provided for @emberQrPagesTorchOff.
  ///
  /// In en, this message translates to:
  /// **'Torch off'**
  String get emberQrPagesTorchOff;

  /// No description provided for @emberQrPagesTorchOn.
  ///
  /// In en, this message translates to:
  /// **'Torch on'**
  String get emberQrPagesTorchOn;

  /// No description provided for @emberQrPagesUnlock.
  ///
  /// In en, this message translates to:
  /// **'Unlock'**
  String get emberQrPagesUnlock;

  /// No description provided for @emberRecycleBinPageDeletePermanently.
  ///
  /// In en, this message translates to:
  /// **'Delete permanently?'**
  String get emberRecycleBinPageDeletePermanently;

  /// No description provided for @emberRecycleBinPageDeletePermanently2.
  ///
  /// In en, this message translates to:
  /// **'Delete permanently'**
  String get emberRecycleBinPageDeletePermanently2;

  /// No description provided for @emberRecycleBinPageDeletedConfig.
  ///
  /// In en, this message translates to:
  /// **'{latDigits} deleted config{value}'**
  String emberRecycleBinPageDeletedConfig(String latDigits, String value);

  /// No description provided for @emberRecycleBinPageNothingHereConfigsYou.
  ///
  /// In en, this message translates to:
  /// **'Nothing here. Configs you delete from a subscription wait here until you restore or permanently delete them.'**
  String get emberRecycleBinPageNothingHereConfigsYou;

  /// No description provided for @emberRecycleBinPageRecentlyDeleted.
  ///
  /// In en, this message translates to:
  /// **'Recently deleted'**
  String get emberRecycleBinPageRecentlyDeleted;

  /// No description provided for @emberRecycleBinPageRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get emberRecycleBinPageRestore;

  /// No description provided for @emberRecycleBinPageRestoringAConfigBrings.
  ///
  /// In en, this message translates to:
  /// **'Restoring a config brings it straight back. Entries deleted before this build return the next time their subscription refreshes.'**
  String get emberRecycleBinPageRestoringAConfigBrings;

  /// No description provided for @emberRecycleBinPageWillLeaveThisList.
  ///
  /// In en, this message translates to:
  /// **'{label} will leave this list for good. It will still stay deleted — a refresh of {name} will not bring it back — but it can never be restored from here.'**
  String emberRecycleBinPageWillLeaveThisList(String label, String name);

  /// No description provided for @emberRuleBuilderPageSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get emberRuleBuilderPageSave;

  /// No description provided for @emberSmartGroupsPageASmartGroupGathers.
  ///
  /// In en, this message translates to:
  /// **'A smart group gathers the configs a rule matches into one section of the config list. A config keeps its subscription too — the group is a second home, not a move.'**
  String get emberSmartGroupsPageASmartGroupGathers;

  /// No description provided for @emberSmartGroupsPageConfig.
  ///
  /// In en, this message translates to:
  /// **'{_memberCount} config{_memberCount2}'**
  String emberSmartGroupsPageConfig(String _memberCount, String _memberCount2);

  /// No description provided for @emberSmartGroupsPageGroupNameOptional.
  ///
  /// In en, this message translates to:
  /// **'Group name (optional)'**
  String get emberSmartGroupsPageGroupNameOptional;

  /// No description provided for @emberSmartGroupsPageNoRulesYetAdd.
  ///
  /// In en, this message translates to:
  /// **'No rules yet. Add one — for example, all VLESS configs, or every config under 150 ms.'**
  String get emberSmartGroupsPageNoRulesYetAdd;

  /// No description provided for @emberSmartGroupsPageProtocolVlessVmessTrojan.
  ///
  /// In en, this message translates to:
  /// **'Protocol (vless, vmess, trojan, …)'**
  String get emberSmartGroupsPageProtocolVlessVmessTrojan;

  /// No description provided for @emberSmartGroupsPageTextToMatch.
  ///
  /// In en, this message translates to:
  /// **'Text to match'**
  String get emberSmartGroupsPageTextToMatch;

  /// No description provided for @emberSniSpoofPageAddARule.
  ///
  /// In en, this message translates to:
  /// **'Add a rule'**
  String get emberSniSpoofPageAddARule;

  /// No description provided for @emberSniSpoofPageDeleteRule.
  ///
  /// In en, this message translates to:
  /// **'Delete rule'**
  String get emberSniSpoofPageDeleteRule;

  /// No description provided for @emberSniSpoofPageEditRule.
  ///
  /// In en, this message translates to:
  /// **'Edit rule'**
  String get emberSniSpoofPageEditRule;

  /// No description provided for @emberTrafficHistoryPage24Hours.
  ///
  /// In en, this message translates to:
  /// **'24 hours'**
  String get emberTrafficHistoryPage24Hours;

  /// No description provided for @emberTrafficHistoryPage7Days.
  ///
  /// In en, this message translates to:
  /// **'7 days'**
  String get emberTrafficHistoryPage7Days;

  /// No description provided for @emberTrafficHistoryPageDeletedConfig.
  ///
  /// In en, this message translates to:
  /// **'Deleted config'**
  String get emberTrafficHistoryPageDeletedConfig;

  /// No description provided for @emberTrafficHistoryPageInTheLast.
  ///
  /// In en, this message translates to:
  /// **'{formatBytes} in the last {label}'**
  String emberTrafficHistoryPageInTheLast(String formatBytes, String label);

  /// No description provided for @emberTrafficHistoryPageNothingRecordedYetTraffic.
  ///
  /// In en, this message translates to:
  /// **'Nothing recorded yet. Traffic is recorded while the Traffic history switch is on and a session moves data; older sessions were never recorded.'**
  String get emberTrafficHistoryPageNothingRecordedYetTraffic;

  /// No description provided for @emberTrafficHistoryPageUpDown.
  ///
  /// In en, this message translates to:
  /// **'Up {formatBytes} · Down {formatBytes2}'**
  String emberTrafficHistoryPageUpDown(String formatBytes, String formatBytes2);

  /// No description provided for @emberXrayLogsPageAppliesOnTheNext.
  ///
  /// In en, this message translates to:
  /// **'Applies on the next connect.'**
  String get emberXrayLogsPageAppliesOnTheNext;

  /// No description provided for @emberXrayLogsPageClearAllCoreLogs.
  ///
  /// In en, this message translates to:
  /// **'Clear all core logs? This cannot be undone.'**
  String get emberXrayLogsPageClearAllCoreLogs;

  /// No description provided for @emberXrayLogsPageCoreLogLevel.
  ///
  /// In en, this message translates to:
  /// **'Core log level'**
  String get emberXrayLogsPageCoreLogLevel;

  /// No description provided for @emberXrayLogsPageDraftRule.
  ///
  /// In en, this message translates to:
  /// **'Draft rule'**
  String get emberXrayLogsPageDraftRule;

  /// No description provided for @emberXrayLogsPageEmberDiagnosticsBundle.
  ///
  /// In en, this message translates to:
  /// **'Ember diagnostics bundle'**
  String get emberXrayLogsPageEmberDiagnosticsBundle;

  /// No description provided for @emberXrayLogsPageNoLogsYet.
  ///
  /// In en, this message translates to:
  /// **'No logs yet'**
  String get emberXrayLogsPageNoLogsYet;

  /// No description provided for @emberXrayLogsPageNoTargetFoundIn.
  ///
  /// In en, this message translates to:
  /// **'No target found in that line.'**
  String get emberXrayLogsPageNoTargetFoundIn;

  /// No description provided for @emberXrayLogsPagePasteALogLine.
  ///
  /// In en, this message translates to:
  /// **'Paste a log line'**
  String get emberXrayLogsPagePasteALogLine;

  /// No description provided for @emberXrayLogsPageRuleFromLogLine.
  ///
  /// In en, this message translates to:
  /// **'Rule from log line'**
  String get emberXrayLogsPageRuleFromLogLine;

  /// No description provided for @emberXrayLogsPageRuleSavedVisualRules.
  ///
  /// In en, this message translates to:
  /// **'Rule saved. Visual rules are off — enable them in Settings to apply it.'**
  String get emberXrayLogsPageRuleSavedVisualRules;

  /// No description provided for @emberXrayLogsPageScrollLongLinesSideways.
  ///
  /// In en, this message translates to:
  /// **'Scroll long lines sideways'**
  String get emberXrayLogsPageScrollLongLinesSideways;

  /// No description provided for @emberXrayLogsPageTheLogsCouldNot.
  ///
  /// In en, this message translates to:
  /// **'The logs could not be read. Try Refresh.'**
  String get emberXrayLogsPageTheLogsCouldNot;

  /// No description provided for @emberXrayLogsPageWrapLines.
  ///
  /// In en, this message translates to:
  /// **'Wrap lines'**
  String get emberXrayLogsPageWrapLines;

  /// No description provided for @emberDpiLabPageChooseAConfig.
  ///
  /// In en, this message translates to:
  /// **'Choose a config'**
  String get emberDpiLabPageChooseAConfig;

  /// No description provided for @emberDpiLabPageTheRunWasStopped.
  ///
  /// In en, this message translates to:
  /// **'The run was stopped before the first test.'**
  String get emberDpiLabPageTheRunWasStopped;

  /// No description provided for @emberDpiLabPageTheRunDidNot.
  ///
  /// In en, this message translates to:
  /// **'The run did not start — the Lab may be off, or another Lab run may still be finishing.'**
  String get emberDpiLabPageTheRunDidNot;

  /// No description provided for @emberDpiLabPageTheLabRunCould.
  ///
  /// In en, this message translates to:
  /// **'The Lab run could not finish.'**
  String get emberDpiLabPageTheLabRunCould;

  /// No description provided for @emberDpiLabPageTheWinnerCouldNot.
  ///
  /// In en, this message translates to:
  /// **'The winner could not be saved.'**
  String get emberDpiLabPageTheWinnerCouldNot;

  /// No description provided for @emberDpiLabPageNothingWasRememberedThe.
  ///
  /// In en, this message translates to:
  /// **'Nothing was remembered — the win could not be recorded for this network.'**
  String get emberDpiLabPageNothingWasRememberedThe;

  /// No description provided for @emberDpiLabPageThatPickCouldNot.
  ///
  /// In en, this message translates to:
  /// **'That pick could not be saved.'**
  String get emberDpiLabPageThatPickCouldNot;

  /// No description provided for @emberDpiLabPageNothingWasFiledThe.
  ///
  /// In en, this message translates to:
  /// **'Nothing was filed — the pick could not be recorded for this network.'**
  String get emberDpiLabPageNothingWasFiledThe;

  /// No description provided for @emberDpiLabPageThatConfigIsNo.
  ///
  /// In en, this message translates to:
  /// **'That config is no longer in your list — pick another config to connect.'**
  String get emberDpiLabPageThatConfigIsNo;

  /// No description provided for @emberDpiLabPageAConnectionIsAlready.
  ///
  /// In en, this message translates to:
  /// **'A connection is already in progress.'**
  String get emberDpiLabPageAConnectionIsAlready;

  /// No description provided for @emberDpiLabPageASessionIsPaused.
  ///
  /// In en, this message translates to:
  /// **'A session is paused — resume or disconnect it first, then connect.'**
  String get emberDpiLabPageASessionIsPaused;

  /// No description provided for @emberDpiLabPageAlreadyConnectedToThis.
  ///
  /// In en, this message translates to:
  /// **'Already connected to this config — the remembered strategy applies from the next connect.'**
  String get emberDpiLabPageAlreadyConnectedToThis;

  /// No description provided for @emberDpiLabPageAnotherEngineSessionIs.
  ///
  /// In en, this message translates to:
  /// **'Another engine session is live — disconnect it first, then connect.'**
  String get emberDpiLabPageAnotherEngineSessionIs;

  /// No description provided for @emberDpiLabPageConnectFailed.
  ///
  /// In en, this message translates to:
  /// **'Connect failed: {value}'**
  String emberDpiLabPageConnectFailed(String value);

  /// No description provided for @emberDpiLabPageTheConnectionWasCancelled.
  ///
  /// In en, this message translates to:
  /// **'The connection was cancelled.'**
  String get emberDpiLabPageTheConnectionWasCancelled;

  /// No description provided for @emberDpiLabPageJustNow.
  ///
  /// In en, this message translates to:
  /// **'just now'**
  String get emberDpiLabPageJustNow;

  /// No description provided for @emberDpiLabPageMinAgo.
  ///
  /// In en, this message translates to:
  /// **'{value} min ago'**
  String emberDpiLabPageMinAgo(String value);

  /// No description provided for @emberDpiLabPageHAgo.
  ///
  /// In en, this message translates to:
  /// **'{value} h ago'**
  String emberDpiLabPageHAgo(String value);

  /// No description provided for @emberDpiLabPageDAgo.
  ///
  /// In en, this message translates to:
  /// **'{value} d ago'**
  String emberDpiLabPageDAgo(String value);

  /// No description provided for @emberDpiLabPageStrategyLab.
  ///
  /// In en, this message translates to:
  /// **'‹ STRATEGY LAB'**
  String get emberDpiLabPageStrategyLab;

  /// No description provided for @emberDpiLabPageTestResultsForThe.
  ///
  /// In en, this message translates to:
  /// **'Test results for the selected config'**
  String get emberDpiLabPageTestResultsForThe;

  /// No description provided for @emberDpiLabPageTarget.
  ///
  /// In en, this message translates to:
  /// **'TARGET · {label} · {address}:{latDigits}'**
  String emberDpiLabPageTarget(String label, String address, String latDigits);

  /// No description provided for @emberDpiLabPageAboutTheLab.
  ///
  /// In en, this message translates to:
  /// **'About the Lab'**
  String get emberDpiLabPageAboutTheLab;

  /// No description provided for @emberDpiLabPageClose.
  ///
  /// In en, this message translates to:
  /// **'CLOSE'**
  String get emberDpiLabPageClose;

  /// No description provided for @emberDpiLabPageNetwork.
  ///
  /// In en, this message translates to:
  /// **'Network: {dpiLabNetworkLabel}'**
  String emberDpiLabPageNetwork(String dpiLabNetworkLabel);

  /// No description provided for @emberDpiLabPageASessionIsLive.
  ///
  /// In en, this message translates to:
  /// **'A session is live — discovery uses throwaway test cores and never touches it.'**
  String get emberDpiLabPageASessionIsLive;

  /// No description provided for @emberDpiLabPageABulkDelayTest.
  ///
  /// In en, this message translates to:
  /// **'A bulk delay test is running — Lab tests queue behind it and may take longer.'**
  String get emberDpiLabPageABulkDelayTest;

  /// No description provided for @emberDpiLabPageConfigToTest.
  ///
  /// In en, this message translates to:
  /// **'Config to test'**
  String get emberDpiLabPageConfigToTest;

  /// No description provided for @emberDpiLabPageNoConfigTheLab.
  ///
  /// In en, this message translates to:
  /// **'No config the Lab can test. Its strategies shape the Xray core\'s TLS layer: WireGuard, Hysteria2 and QUIC configs build their own connection layer (QUIC is removed from the core), and sidecar-engine configs are dialed by their own engines — none of those can be shaped or graded honestly here.'**
  String get emberDpiLabPageNoConfigTheLab;

  /// No description provided for @emberDpiLabPageTestsRunOneAt.
  ///
  /// In en, this message translates to:
  /// **'Tests run one at a time — Stop takes effect after the current test finishes (up to ~15 s).'**
  String get emberDpiLabPageTestsRunOneAt;

  /// No description provided for @emberDpiLabPageThePreviousConfigIs.
  ///
  /// In en, this message translates to:
  /// **'The previous config is no longer available — pick another.'**
  String get emberDpiLabPageThePreviousConfigIs;

  /// No description provided for @emberDpiLabPageConfigNotListedWireguard.
  ///
  /// In en, this message translates to:
  /// **'{excluded} config{value} not listed: WireGuard, Hysteria2, QUIC and sidecar-engine configs, which the Lab cannot shape.'**
  String emberDpiLabPageConfigNotListedWireguard(String excluded, String value);

  /// No description provided for @emberDpiLabPageRunDiscovery.
  ///
  /// In en, this message translates to:
  /// **'Run discovery'**
  String get emberDpiLabPageRunDiscovery;

  /// No description provided for @emberDpiLabPageSelectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get emberDpiLabPageSelectAll;

  /// No description provided for @emberDpiLabPageSelectNone.
  ///
  /// In en, this message translates to:
  /// **'Select none'**
  String get emberDpiLabPageSelectNone;

  /// No description provided for @emberDpiLabPageTestOnlyThis.
  ///
  /// In en, this message translates to:
  /// **'Test only this'**
  String get emberDpiLabPageTestOnlyThis;

  /// No description provided for @emberDpiLabPageSoloNoTrafficHeading.
  ///
  /// In en, this message translates to:
  /// **'This strategy carried no traffic'**
  String get emberDpiLabPageSoloNoTrafficHeading;

  /// No description provided for @emberDpiLabPageSoloNoTrafficBody.
  ///
  /// In en, this message translates to:
  /// **'Only {label} was tested in this run — the other strategies were not probed, so this result says nothing about them.'**
  String emberDpiLabPageSoloNoTrafficBody(String label);

  /// No description provided for @emberDpiLabPageTickAtLeastOne.
  ///
  /// In en, this message translates to:
  /// **'Tick at least one strategy below to run.'**
  String get emberDpiLabPageTickAtLeastOne;

  /// No description provided for @emberDpiLabPageTestsAllStrategiesBelow.
  ///
  /// In en, this message translates to:
  /// **'Tests all {length} strategies below.'**
  String emberDpiLabPageTestsAllStrategiesBelow(String length);

  /// No description provided for @emberDpiLabPageTestsOfStrategiesUnticked.
  ///
  /// In en, this message translates to:
  /// **'Tests {labTicked} of {length} strategies — unticked ones keep their saved results.'**
  String emberDpiLabPageTestsOfStrategiesUnticked(
    String labTicked,
    String length,
  );

  /// No description provided for @emberDpiLabPageStrategiesOnThisNetwork.
  ///
  /// In en, this message translates to:
  /// **'Strategies on this network'**
  String get emberDpiLabPageStrategiesOnThisNetwork;

  /// No description provided for @emberDpiLabPageTickTheStrategiesA.
  ///
  /// In en, this message translates to:
  /// **'Tick the strategies a run tests. A result stays saved for this config until its strategy is re-tested.'**
  String get emberDpiLabPageTickTheStrategiesA;

  /// No description provided for @emberDpiLabPageTheZapretEngineRows.
  ///
  /// In en, this message translates to:
  /// **'The “Zapret engine” rows run the real Zapret desync engine (ciadpi) as a local proxy. Its packet-forging techniques — bad-checksum fakes, sequence overlap, RST injection, IP fragmentation and QUIC splitting — need root on Android and are not included.'**
  String get emberDpiLabPageTheZapretEngineRows;

  /// No description provided for @emberDpiLabPageNoEvasionNeededHere.
  ///
  /// In en, this message translates to:
  /// **'No evasion needed here'**
  String get emberDpiLabPageNoEvasionNeededHere;

  /// No description provided for @emberDpiLabPageWhatWorksHere.
  ///
  /// In en, this message translates to:
  /// **'What works here: {label}'**
  String emberDpiLabPageWhatWorksHere(String label);

  /// No description provided for @emberDpiLabPageConfirmedWithAReal.
  ///
  /// In en, this message translates to:
  /// **'{detail} Confirmed with a real check: YouTube loaded through the tunnel in {realMs} ms{value}. The quick test answered in {ms} ms (probes {p0} / {p1} / {p2} ms) — the quick test alone never confirms a strategy.'**
  String emberDpiLabPageConfirmedWithAReal(
    String detail,
    String realMs,
    String value,
    String ms,
    String p0,
    String p1,
    String p2,
  );

  /// No description provided for @emberDpiLabPageRememberedForConnectsOn.
  ///
  /// In en, this message translates to:
  /// **'Remembered for {filedLabel} — connects on this network dial it first.'**
  String emberDpiLabPageRememberedForConnectsOn(String filedLabel);

  /// No description provided for @emberDpiLabPageConnectNow.
  ///
  /// In en, this message translates to:
  /// **'Connect now'**
  String get emberDpiLabPageConnectNow;

  /// No description provided for @emberDpiLabPageRunStopped.
  ///
  /// In en, this message translates to:
  /// **'Run stopped'**
  String get emberDpiLabPageRunStopped;

  /// No description provided for @emberDpiLabPageNoStrategyCarriedTraffic.
  ///
  /// In en, this message translates to:
  /// **'No strategy carried traffic'**
  String get emberDpiLabPageNoStrategyCarriedTraffic;

  /// No description provided for @emberDpiLabPageTheRunWasStopped2.
  ///
  /// In en, this message translates to:
  /// **'The run was stopped before every strategy was tested, so this is not a verdict on the untested ones. Nothing tested before the stop passed the real check.'**
  String get emberDpiLabPageTheRunWasStopped2;

  /// No description provided for @emberDpiLabPageNothingTestedHerePassed.
  ///
  /// In en, this message translates to:
  /// **'Nothing tested here passed the real check on this network. A strategy that answers and then freezes is listed above as exactly that — it is not remembered as a winner. The server may be down, or this network may block the server\'s address itself, which no handshake shape can fix. A strategy above that answered can still be filed from its row as your own pick — recorded as a pick, not as a win.'**
  String get emberDpiLabPageNothingTestedHerePassed;

  /// No description provided for @emberDpiLabPageRememberedNetworks.
  ///
  /// In en, this message translates to:
  /// **'Remembered networks'**
  String get emberDpiLabPageRememberedNetworks;

  /// No description provided for @emberDpiLabPageForgetAll.
  ///
  /// In en, this message translates to:
  /// **'Forget all'**
  String get emberDpiLabPageForgetAll;

  /// No description provided for @emberDpiLabPageStrategyUpdates.
  ///
  /// In en, this message translates to:
  /// **'Strategy updates'**
  String get emberDpiLabPageStrategyUpdates;

  /// No description provided for @emberDpiLabPageNoCommunityStrategiesInstalled.
  ///
  /// In en, this message translates to:
  /// **'No community strategies installed yet. New strategies can arrive from the community feed — no app update needed — and join the list above.'**
  String get emberDpiLabPageNoCommunityStrategiesInstalled;

  /// No description provided for @emberDpiLabPageCommunityStrategInstalledListed.
  ///
  /// In en, this message translates to:
  /// **'{length} community strateg{value} installed{value2}. Listed above; used only while the Lab is on.'**
  String emberDpiLabPageCommunityStrategInstalledListed(
    String length,
    String value,
    String value2,
  );

  /// No description provided for @emberDpiLabPageFindWorkingEndpointsOn.
  ///
  /// In en, this message translates to:
  /// **'Find working endpoints on this network with the SenPaiScanner engine (its own Xray core, anti-DPI probes, neighbour scan). Top results import as ordinary profiles through a template you pick, and are re-checked with the real check — YouTube through the tunnel — before they are shown as working.'**
  String get emberDpiLabPageFindWorkingEndpointsOn;

  /// No description provided for @emberDpiLabPageWorksMs.
  ///
  /// In en, this message translates to:
  /// **'Works · {realMs} ms'**
  String emberDpiLabPageWorksMs(String realMs);

  /// No description provided for @emberDpiLabPageFailedTheRealCheck.
  ///
  /// In en, this message translates to:
  /// **'Failed the real check — YouTube did not load'**
  String get emberDpiLabPageFailedTheRealCheck;

  /// No description provided for @emberDpiLabPageAnsweredTheRealCheck.
  ///
  /// In en, this message translates to:
  /// **'Answered — the real check could not run'**
  String get emberDpiLabPageAnsweredTheRealCheck;

  /// No description provided for @emberDpiLabPageAnswersThenTheSession.
  ///
  /// In en, this message translates to:
  /// **'Answers, then the session freezes'**
  String get emberDpiLabPageAnswersThenTheSession;

  /// No description provided for @emberDpiLabPageAnswersConfirmationCouldNot.
  ///
  /// In en, this message translates to:
  /// **'Answers — confirmation could not run'**
  String get emberDpiLabPageAnswersConfirmationCouldNot;

  /// No description provided for @emberDpiLabPageNotInThisRun.
  ///
  /// In en, this message translates to:
  /// **'Not in this run'**
  String get emberDpiLabPageNotInThisRun;

  /// No description provided for @emberDpiLabPageSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved {ageLabel}{value}'**
  String emberDpiLabPageSaved(String ageLabel, String value);

  /// No description provided for @emberDpiLabPageYourPick.
  ///
  /// In en, this message translates to:
  /// **'Your pick'**
  String get emberDpiLabPageYourPick;

  /// No description provided for @emberDpiLabPageUseThis.
  ///
  /// In en, this message translates to:
  /// **'Use this'**
  String get emberDpiLabPageUseThis;

  /// No description provided for @emberDpiLabPageSortedByPing.
  ///
  /// In en, this message translates to:
  /// **'Sorted by ping — fastest confirmed first.'**
  String get emberDpiLabPageSortedByPing;

  /// No description provided for @emberDpiLabPageDisabledWhileRunning.
  ///
  /// In en, this message translates to:
  /// **'Not available while a Lab run is in progress — stop the run first.'**
  String get emberDpiLabPageDisabledWhileRunning;

  /// No description provided for @emberDpiLabPageRealFailedStage.
  ///
  /// In en, this message translates to:
  /// **'Failed the real check at the {stage} stage — YouTube did not load'**
  String emberDpiLabPageRealFailedStage(String stage);

  /// No description provided for @emberDpiLabPageQuickMs.
  ///
  /// In en, this message translates to:
  /// **'quick test {ms} ms'**
  String emberDpiLabPageQuickMs(String ms);

  /// No description provided for @emberDpiLabPageBlockedUseThis.
  ///
  /// In en, this message translates to:
  /// **'This strategy never answered, so there is nothing to use. Test it again or pick one that answered.'**
  String get emberDpiLabPageBlockedUseThis;

  /// No description provided for @emberDpiLabPageRealChecking.
  ///
  /// In en, this message translates to:
  /// **'Real check: loading YouTube through this strategy…'**
  String get emberDpiLabPageRealChecking;

  /// No description provided for @emberDpiLabPageHeldForRealCheck.
  ///
  /// In en, this message translates to:
  /// **'Passed the quick test — waiting for the real check'**
  String get emberDpiLabPageHeldForRealCheck;

  /// No description provided for @emberDpiLabPageRealCheckPhase.
  ///
  /// In en, this message translates to:
  /// **'Real check: each strategy that passed now loads YouTube through its own test core. The VPN stays exactly as it is — nothing connects by itself.'**
  String get emberDpiLabPageRealCheckPhase;

  /// No description provided for @emberSenpaiPageTheScannerIsNot.
  ///
  /// In en, this message translates to:
  /// **'The scanner is not available.'**
  String get emberSenpaiPageTheScannerIsNot;

  /// No description provided for @emberSenpaiPageScanFirstThereIs.
  ///
  /// In en, this message translates to:
  /// **'Scan first — there is nothing to speed-test.'**
  String get emberSenpaiPageScanFirstThereIs;

  /// No description provided for @emberSenpaiPageTheScannerDidNot.
  ///
  /// In en, this message translates to:
  /// **'The scanner did not start — see its state below.'**
  String get emberSenpaiPageTheScannerDidNot;

  /// No description provided for @emberSenpaiPageSenpai.
  ///
  /// In en, this message translates to:
  /// **'Senpai {endpoint}'**
  String emberSenpaiPageSenpai(String endpoint);

  /// No description provided for @emberSenpaiPageNothingWasImportedThe.
  ///
  /// In en, this message translates to:
  /// **'Nothing was imported — the generated links did not parse.'**
  String get emberSenpaiPageNothingWasImportedThe;

  /// No description provided for @emberSenpaiPageImportedProfileNowRunning.
  ///
  /// In en, this message translates to:
  /// **'Imported {added} profile{value} — now running the real check on them…'**
  String emberSenpaiPageImportedProfileNowRunning(String added, String value);

  /// No description provided for @emberSenpaiPageImportedProfileEmberReal.
  ///
  /// In en, this message translates to:
  /// **'Imported {length} profile{value}: Ember real-checked: {working} working{value2}{value3}. Checked with real test connections through the tunnel.'**
  String emberSenpaiPageImportedProfileEmberReal(
    String length,
    String value,
    String working,
    String value2,
    String value3,
  );

  /// No description provided for @emberSenpaiPageOffByDefaultWhen.
  ///
  /// In en, this message translates to:
  /// **'Off by default. When on, the SenPaiScanner engine scans this network for answering endpoints (public IP sources, neighbour scan, anti-DPI probes with its own Xray core). A long scan lives with the app: if the app is killed mid-scan, the scan’s saved state makes it resumable here — it never dies silently.'**
  String get emberSenpaiPageOffByDefaultWhen;

  /// No description provided for @emberSenpaiPageScan.
  ///
  /// In en, this message translates to:
  /// **'Scan'**
  String get emberSenpaiPageScan;

  /// No description provided for @emberSenpaiPageCandidatesToTry.
  ///
  /// In en, this message translates to:
  /// **'Candidates to try'**
  String get emberSenpaiPageCandidatesToTry;

  /// No description provided for @emberSenpaiPageTimeoutSeconds.
  ///
  /// In en, this message translates to:
  /// **'Timeout (seconds)'**
  String get emberSenpaiPageTimeoutSeconds;

  /// No description provided for @emberSenpaiPagePortsCommaSeparated.
  ///
  /// In en, this message translates to:
  /// **'Ports (comma separated)'**
  String get emberSenpaiPagePortsCommaSeparated;

  /// No description provided for @emberSenpaiPageTargetsOptionalOnePer.
  ///
  /// In en, this message translates to:
  /// **'Targets (optional, one per line)'**
  String get emberSenpaiPageTargetsOptionalOnePer;

  /// No description provided for @emberSenpaiPageTopResultsToKeep.
  ///
  /// In en, this message translates to:
  /// **'Top results to keep'**
  String get emberSenpaiPageTopResultsToKeep;

  /// No description provided for @emberSenpaiPageSpeedTestSizeKib.
  ///
  /// In en, this message translates to:
  /// **'Speed-test size (KiB)'**
  String get emberSenpaiPageSpeedTestSizeKib;

  /// No description provided for @emberSenpaiPageMinimumSpeedMbitS.
  ///
  /// In en, this message translates to:
  /// **'Minimum speed (Mbit/s)'**
  String get emberSenpaiPageMinimumSpeedMbitS;

  /// No description provided for @emberSenpaiPageGentleMode.
  ///
  /// In en, this message translates to:
  /// **'Gentle mode'**
  String get emberSenpaiPageGentleMode;

  /// No description provided for @emberSenpaiPageRequireWebsocket.
  ///
  /// In en, this message translates to:
  /// **'Require WebSocket'**
  String get emberSenpaiPageRequireWebsocket;

  /// No description provided for @emberSenpaiPageNeighbourScan.
  ///
  /// In en, this message translates to:
  /// **'Neighbour scan'**
  String get emberSenpaiPageNeighbourScan;

  /// No description provided for @emberSenpaiPageDirectOnlyTargetsRequired.
  ///
  /// In en, this message translates to:
  /// **'Direct only (targets required)'**
  String get emberSenpaiPageDirectOnlyTargetsRequired;

  /// No description provided for @emberSenpaiPageAntiDpiProbesFinalmask.
  ///
  /// In en, this message translates to:
  /// **'Anti-DPI probes (finalmask + uTLS shaping)'**
  String get emberSenpaiPageAntiDpiProbesFinalmask;

  /// No description provided for @emberSenpaiPageSpeedTestResults.
  ///
  /// In en, this message translates to:
  /// **'Speed-test results'**
  String get emberSenpaiPageSpeedTestResults;

  /// No description provided for @emberSenpaiPageStopSavesState.
  ///
  /// In en, this message translates to:
  /// **'Stop (saves state)'**
  String get emberSenpaiPageStopSavesState;

  /// No description provided for @emberSenpaiPageMeasuringDirectSpeed.
  ///
  /// In en, this message translates to:
  /// **'measuring direct speed'**
  String get emberSenpaiPageMeasuringDirectSpeed;

  /// No description provided for @emberSenpaiPageCheckingAddresses.
  ///
  /// In en, this message translates to:
  /// **'checking addresses'**
  String get emberSenpaiPageCheckingAddresses;

  /// No description provided for @emberSenpaiPageStageTestedHealthyResults.
  ///
  /// In en, this message translates to:
  /// **'Stage: {stage}{value} · tested {tested}/{total} · healthy {healthy} · results {rowsTotal}{value2}{value3}'**
  String emberSenpaiPageStageTestedHealthyResults(
    String stage,
    String value,
    String tested,
    String total,
    String healthy,
    String rowsTotal,
    String value2,
    String value3,
  );

  /// No description provided for @emberSenpaiPageTheScannerBinaryIs.
  ///
  /// In en, this message translates to:
  /// **'The scanner binary is not available in this build.'**
  String get emberSenpaiPageTheScannerBinaryIs;

  /// No description provided for @emberSenpaiPageResults.
  ///
  /// In en, this message translates to:
  /// **'Results'**
  String get emberSenpaiPageResults;

  /// No description provided for @emberSenpaiPageMeasuredByTheScanneru2019s.
  ///
  /// In en, this message translates to:
  /// **'Measured by the scanner’s own Xray — candidates, not verdicts. Import re-checks them with Ember’s real check.'**
  String get emberSenpaiPageMeasuredByTheScanneru2019s;

  /// No description provided for @emberSenpaiPageImportAsProfilesOf.
  ///
  /// In en, this message translates to:
  /// **'Import as profiles of'**
  String get emberSenpaiPageImportAsProfilesOf;

  /// No description provided for @emberSenpaiPageNoTlsVlessVmess.
  ///
  /// In en, this message translates to:
  /// **'No TLS VLESS/VMess/Trojan profile to use as a template yet — import or create one first.'**
  String get emberSenpaiPageNoTlsVlessVmess;

  /// No description provided for @emberSenpaiPageImportTopResults.
  ///
  /// In en, this message translates to:
  /// **'Import top results'**
  String get emberSenpaiPageImportTopResults;

  /// No description provided for @emberSenpaiPageRealCheckPending.
  ///
  /// In en, this message translates to:
  /// **'Real check: pending'**
  String get emberSenpaiPageRealCheckPending;

  /// No description provided for @emberSenpaiPageRealCheckCouldNot.
  ///
  /// In en, this message translates to:
  /// **'Real check: could not run'**
  String get emberSenpaiPageRealCheckCouldNot;

  /// No description provided for @emberSenpaiPageRealCheckMs.
  ///
  /// In en, this message translates to:
  /// **'Real check: {value} ms'**
  String emberSenpaiPageRealCheckMs(String value);

  /// No description provided for @emberSenpaiPageRealCheckFailed.
  ///
  /// In en, this message translates to:
  /// **'Real check: failed'**
  String get emberSenpaiPageRealCheckFailed;

  /// No description provided for @emberCfScannerPageTheHostDidNot.
  ///
  /// In en, this message translates to:
  /// **'The host did not resolve over DoH; probing the curated edges with its name as SNI.'**
  String get emberCfScannerPageTheHostDidNot;

  /// No description provided for @emberCfScannerPageProbingItsResolvedAddresses.
  ///
  /// In en, this message translates to:
  /// **'Probing its {latDigits} resolved addresses plus the curated edges.'**
  String emberCfScannerPageProbingItsResolvedAddresses(String latDigits);

  /// No description provided for @emberCfScannerPageTheScanFailedCheck.
  ///
  /// In en, this message translates to:
  /// **'The scan failed — check the connection and try again.'**
  String get emberCfScannerPageTheScanFailedCheck;

  /// No description provided for @emberCfScannerPageNoEdgeAnsweredFor.
  ///
  /// In en, this message translates to:
  /// **'No edge answered for {host} on this network.'**
  String emberCfScannerPageNoEdgeAnsweredFor(String host);

  /// No description provided for @emberCfScannerPageUse.
  ///
  /// In en, this message translates to:
  /// **'Use {ip}…'**
  String emberCfScannerPageUse(String ip);

  /// No description provided for @emberCfScannerPageAsTheWarpEndpoint.
  ///
  /// In en, this message translates to:
  /// **'As the WARP endpoint'**
  String get emberCfScannerPageAsTheWarpEndpoint;

  /// No description provided for @emberCfScannerPageAsTheMasqueEndpoint.
  ///
  /// In en, this message translates to:
  /// **'As the MASQUE endpoint'**
  String get emberCfScannerPageAsTheMasqueEndpoint;

  /// No description provided for @emberCfScannerPagePinsThisEngineS.
  ///
  /// In en, this message translates to:
  /// **'Pins this engine\'s endpoint to {ip}:2408'**
  String emberCfScannerPagePinsThisEngineS(String ip);

  /// No description provided for @emberCfScannerPageAsTheEmberwarpGateway.
  ///
  /// In en, this message translates to:
  /// **'As the EmberWarp gateway'**
  String get emberCfScannerPageAsTheEmberwarpGateway;

  /// No description provided for @emberCfScannerPagePinsTheEmberwarpGateway.
  ///
  /// In en, this message translates to:
  /// **'Pins the EmberWarp gateway to {ip}:2408'**
  String emberCfScannerPagePinsTheEmberwarpGateway(String ip);

  /// No description provided for @emberCfScannerPageAsAPsiphonCdn.
  ///
  /// In en, this message translates to:
  /// **'As a Psiphon CDN edge'**
  String get emberCfScannerPageAsAPsiphonCdn;

  /// No description provided for @emberCfScannerPageSniOnThePsiphon.
  ///
  /// In en, this message translates to:
  /// **'SNI {host}, on the Psiphon edge list'**
  String emberCfScannerPageSniOnThePsiphon(String host);

  /// No description provided for @emberCfScannerPageCreateANewConfig.
  ///
  /// In en, this message translates to:
  /// **'Create a new config with this address'**
  String get emberCfScannerPageCreateANewConfig;

  /// No description provided for @emberCfScannerPageOpensTheEditorWith.
  ///
  /// In en, this message translates to:
  /// **'Opens the editor with {ip} filled in'**
  String emberCfScannerPageOpensTheEditorWith(String ip);

  /// No description provided for @emberCfScannerPageAsTheAddressOf.
  ///
  /// In en, this message translates to:
  /// **'As the address of a config (SNI and Host stay as they are):'**
  String get emberCfScannerPageAsTheAddressOf;

  /// No description provided for @emberCfScannerPageEndpointPinnedTo2408.
  ///
  /// In en, this message translates to:
  /// **'{value} endpoint pinned to {ip}:2408. Clear it in the engine options to go back to the scan.'**
  String emberCfScannerPageEndpointPinnedTo2408(String value, String ip);

  /// No description provided for @emberCfScannerPageCf.
  ///
  /// In en, this message translates to:
  /// **'CF {ip}'**
  String emberCfScannerPageCf(String ip);

  /// No description provided for @emberCfScannerPageEmberwarpGatewayPinnedTo.
  ///
  /// In en, this message translates to:
  /// **'EmberWarp gateway pinned to {ip}:2408. Clear it in EmberWarp settings to go back to the core scan.'**
  String emberCfScannerPageEmberwarpGatewayPinnedTo(String ip);

  /// No description provided for @emberCfScannerPageAddedToThePsiphon.
  ///
  /// In en, this message translates to:
  /// **'{ip} added to the Psiphon CDN edges.'**
  String emberCfScannerPageAddedToThePsiphon(String ip);

  /// No description provided for @emberCfScannerPageNowUsesItsSni.
  ///
  /// In en, this message translates to:
  /// **'{name} now uses {ip} — its SNI and Host are unchanged.'**
  String emberCfScannerPageNowUsesItsSni(String name, String ip);

  /// No description provided for @emberCfScannerPageCloudflareCleanIp.
  ///
  /// In en, this message translates to:
  /// **'Cloudflare clean IP'**
  String get emberCfScannerPageCloudflareCleanIp;

  /// No description provided for @emberCfScannerPageFindsCloudflareEdgeIps.
  ///
  /// In en, this message translates to:
  /// **'Finds Cloudflare edge IPs that answer from this network, for your own Cloudflare-fronted configs. An edge answers when it takes a TLS handshake for the host and replies to a HEAD request.'**
  String get emberCfScannerPageFindsCloudflareEdgeIps;

  /// No description provided for @emberCfScannerPageSniHost.
  ///
  /// In en, this message translates to:
  /// **'SNI / HOST'**
  String get emberCfScannerPageSniHost;

  /// No description provided for @emberCfScannerPageHostSni.
  ///
  /// In en, this message translates to:
  /// **'Host (SNI)'**
  String get emberCfScannerPageHostSni;

  /// No description provided for @emberCfScannerPageResults.
  ///
  /// In en, this message translates to:
  /// **'RESULTS'**
  String get emberCfScannerPageResults;

  /// No description provided for @emberCfScannerPageNoAnsweringEdgesOn.
  ///
  /// In en, this message translates to:
  /// **'No answering edges on this network.'**
  String get emberCfScannerPageNoAnsweringEdgesOn;

  /// No description provided for @emberCfScannerPageNoEdgeIpsTested.
  ///
  /// In en, this message translates to:
  /// **'No edge IPs tested yet'**
  String get emberCfScannerPageNoEdgeIpsTested;

  /// No description provided for @emberCfScannerPageTapOneToUse.
  ///
  /// In en, this message translates to:
  /// **'Tap one to use it as a profile\'s address. Only the address changes — the SNI and Host stay as they are.'**
  String get emberCfScannerPageTapOneToUse;

  /// No description provided for @emberChainBuilderPageEmberwarpWarp.
  ///
  /// In en, this message translates to:
  /// **'EmberWarp (WARP)'**
  String get emberChainBuilderPageEmberwarpWarp;

  /// No description provided for @emberChainBuilderPageDnsttDnsTunnel.
  ///
  /// In en, this message translates to:
  /// **'DNSTT (DNS tunnel)'**
  String get emberChainBuilderPageDnsttDnsTunnel;

  /// No description provided for @emberChainBuilderPageOlcrtcVideoCallTunnel.
  ///
  /// In en, this message translates to:
  /// **'OLCRTC (video-call tunnel)'**
  String get emberChainBuilderPageOlcrtcVideoCallTunnel;

  /// No description provided for @emberChainBuilderPageGiveTheChainA.
  ///
  /// In en, this message translates to:
  /// **'Give the chain a name.'**
  String get emberChainBuilderPageGiveTheChainA;

  /// No description provided for @emberChainBuilderPageTheFirstHopMust.
  ///
  /// In en, this message translates to:
  /// **'The first hop must be an engine (EmberWarp, Psiphon, DNSTT or OLCRTC) — a config cannot carry another config in this machinery.'**
  String get emberChainBuilderPageTheFirstHopMust;

  /// No description provided for @emberChainBuilderPagePickTheExitConfig.
  ///
  /// In en, this message translates to:
  /// **'Pick the exit config.'**
  String get emberChainBuilderPagePickTheExitConfig;

  /// No description provided for @emberChainBuilderPageThatConfigIsServed.
  ///
  /// In en, this message translates to:
  /// **'That config is served by the sidecar core — a chain underlay cannot carry it. Pick a config the Xray core serves directly.'**
  String get emberChainBuilderPageThatConfigIsServed;

  /// No description provided for @emberChainBuilderPageThatConfigDependsOn.
  ///
  /// In en, this message translates to:
  /// **'That config depends on UDP (WireGuard / QUIC / KCP) — the Psiphon hop cannot carry UDP, so the chain would connect and then silently drop its traffic.'**
  String get emberChainBuilderPageThatConfigDependsOn;

  /// No description provided for @emberChainBuilderPageThatWireguardConfigAlready.
  ///
  /// In en, this message translates to:
  /// **'That WireGuard config already tunnels over a websocket (wstunnel) — stacking the underlay under it is not supported.'**
  String get emberChainBuilderPageThatWireguardConfigAlready;

  /// No description provided for @emberChainBuilderPageChainSaved.
  ///
  /// In en, this message translates to:
  /// **'Chain saved'**
  String get emberChainBuilderPageChainSaved;

  /// No description provided for @emberChainBuilderPageTheExitConfigNo.
  ///
  /// In en, this message translates to:
  /// **'The exit config no longer exists — delete this chain.'**
  String get emberChainBuilderPageTheExitConfigNo;

  /// No description provided for @emberChainBuilderPageChainAppliedForThe.
  ///
  /// In en, this message translates to:
  /// **'Chain applied for the next session — the running session is not chained. Reconnect to use it.'**
  String get emberChainBuilderPageChainAppliedForThe;

  /// No description provided for @emberChainBuilderPageChainAppliedUnderConnect.
  ///
  /// In en, this message translates to:
  /// **'Chain applied: {value} under {name} — connect from Home.'**
  String emberChainBuilderPageChainAppliedUnderConnect(
    String value,
    String name,
  );

  /// No description provided for @emberChainBuilderPageAChainSendsYour.
  ///
  /// In en, this message translates to:
  /// **'A chain sends your traffic through an underlay engine first, then out of the exit config. The first hop must be an engine — the cores cannot stack one config under another.'**
  String get emberChainBuilderPageAChainSendsYour;

  /// No description provided for @emberChainBuilderPageNewChain.
  ///
  /// In en, this message translates to:
  /// **'New chain'**
  String get emberChainBuilderPageNewChain;

  /// No description provided for @emberChainBuilderPageChainName.
  ///
  /// In en, this message translates to:
  /// **'Chain name'**
  String get emberChainBuilderPageChainName;

  /// No description provided for @emberChainBuilderPageFirstHopUnderlayEngine.
  ///
  /// In en, this message translates to:
  /// **'First hop (underlay engine)'**
  String get emberChainBuilderPageFirstHopUnderlayEngine;

  /// No description provided for @emberChainBuilderPageExitConfig.
  ///
  /// In en, this message translates to:
  /// **'Exit config'**
  String get emberChainBuilderPageExitConfig;

  /// No description provided for @emberChainBuilderPagePickAConfig.
  ///
  /// In en, this message translates to:
  /// **'Pick a config'**
  String get emberChainBuilderPagePickAConfig;

  /// No description provided for @emberChainBuilderPageSaveChain.
  ///
  /// In en, this message translates to:
  /// **'Save chain'**
  String get emberChainBuilderPageSaveChain;

  /// No description provided for @emberChainBuilderPageNoSavedChainsYet.
  ///
  /// In en, this message translates to:
  /// **'No saved chains yet.'**
  String get emberChainBuilderPageNoSavedChainsYet;

  /// No description provided for @emberChainBuilderPageDeleteChain.
  ///
  /// In en, this message translates to:
  /// **'Delete chain'**
  String get emberChainBuilderPageDeleteChain;

  /// No description provided for @emberRuleBuilderPageRuleBuilder.
  ///
  /// In en, this message translates to:
  /// **'Rule builder'**
  String get emberRuleBuilderPageRuleBuilder;

  /// No description provided for @emberRuleBuilderPageRuleName.
  ///
  /// In en, this message translates to:
  /// **'Rule name'**
  String get emberRuleBuilderPageRuleName;

  /// No description provided for @emberRuleBuilderPageSendMatchesTo.
  ///
  /// In en, this message translates to:
  /// **'Send matches to'**
  String get emberRuleBuilderPageSendMatchesTo;

  /// No description provided for @emberRuleBuilderPageThisRuleTargetsBypass.
  ///
  /// In en, this message translates to:
  /// **'This rule targets Bypass WARP, but the WARP overlay is off, so the rule is inactive and is not sent to the core.'**
  String get emberRuleBuilderPageThisRuleTargetsBypass;

  /// No description provided for @emberRuleBuilderPageBlockHttpsSvcbLookups.
  ///
  /// In en, this message translates to:
  /// **'Block HTTPS/SVCB lookups'**
  String get emberRuleBuilderPageBlockHttpsSvcbLookups;

  /// No description provided for @emberRuleBuilderPageNotSupportedByThe.
  ///
  /// In en, this message translates to:
  /// **'Not supported by the Xray core yet — HTTPS/SVCB queries cannot be filtered per rule.'**
  String get emberRuleBuilderPageNotSupportedByThe;

  /// No description provided for @emberRuleBuilderPageCompiledRules.
  ///
  /// In en, this message translates to:
  /// **'Compiled rules'**
  String get emberRuleBuilderPageCompiledRules;

  /// No description provided for @emberRuleBuilderPageNoConditionsYetThis.
  ///
  /// In en, this message translates to:
  /// **'No conditions yet — this rule matches nothing.'**
  String get emberRuleBuilderPageNoConditionsYetThis;

  /// No description provided for @emberRuleBuilderPageAllAnd.
  ///
  /// In en, this message translates to:
  /// **'All (AND)'**
  String get emberRuleBuilderPageAllAnd;

  /// No description provided for @emberRuleBuilderPageAnyOr.
  ///
  /// In en, this message translates to:
  /// **'Any (OR)'**
  String get emberRuleBuilderPageAnyOr;

  /// No description provided for @emberRuleBuilderPageNot.
  ///
  /// In en, this message translates to:
  /// **'NOT'**
  String get emberRuleBuilderPageNot;

  /// No description provided for @emberRuleBuilderPageAddCondition.
  ///
  /// In en, this message translates to:
  /// **'Add condition'**
  String get emberRuleBuilderPageAddCondition;

  /// No description provided for @emberRuleBuilderPageAddGroup.
  ///
  /// In en, this message translates to:
  /// **'Add group'**
  String get emberRuleBuilderPageAddGroup;

  /// No description provided for @emberRuleBuilderPageRemoveCondition.
  ///
  /// In en, this message translates to:
  /// **'Remove condition'**
  String get emberRuleBuilderPageRemoveCondition;

  /// No description provided for @emberDnsPresetsPageDnsPresets.
  ///
  /// In en, this message translates to:
  /// **'DNS presets'**
  String get emberDnsPresetsPageDnsPresets;

  /// No description provided for @emberDnsPresetsPageTapAPresetTo.
  ///
  /// In en, this message translates to:
  /// **'Tap a preset to fill the remote DNS field. Providers with a published DoH address fill that URL; the rest fill both addresses. Nothing changes until you tap, and the field itself stays editable for your own value.'**
  String get emberDnsPresetsPageTapAPresetTo;

  /// No description provided for @emberDnsPresetsPageTapAPresetTo2.
  ///
  /// In en, this message translates to:
  /// **'Tap a preset to fill the local DNS field with its first address. Nothing changes until you tap, and the field itself stays editable for your own value.'**
  String get emberDnsPresetsPageTapAPresetTo2;

  /// No description provided for @emberDnsPresetsPageProbedThroughTheCurrent.
  ///
  /// In en, this message translates to:
  /// **'Probed through the current connection.'**
  String get emberDnsPresetsPageProbedThroughTheCurrent;

  /// No description provided for @emberDnsPresetsPageProbedDirectlyNoConnection.
  ///
  /// In en, this message translates to:
  /// **'Probed directly — no connection is up.'**
  String get emberDnsPresetsPageProbedDirectlyNoConnection;

  /// No description provided for @emberDnsPresetsPageProbedDirectlyBridgeUp.
  ///
  /// In en, this message translates to:
  /// **'Probed directly — an L3 bridge session is up, but it has no proxy port to probe through.'**
  String get emberDnsPresetsPageProbedDirectlyBridgeUp;

  /// No description provided for @emberDnsPresetsPageAntiSanctionsResolversRun.
  ///
  /// In en, this message translates to:
  /// **'Anti-sanctions resolvers run from inside Iran. They answer on Iranian networks; the private 10.202 addresses never answer from abroad.'**
  String get emberDnsPresetsPageAntiSanctionsResolversRun;

  /// No description provided for @emberDnsttSettingsPageFillInTheResolver.
  ///
  /// In en, this message translates to:
  /// **'Fill in the resolver, the tunnel domain and a valid server public key (64 hex digits) first.'**
  String get emberDnsttSettingsPageFillInTheResolver;

  /// No description provided for @emberDnsttSettingsPageTheDnsttClientIs.
  ///
  /// In en, this message translates to:
  /// **'The DNSTT client is not available in this build.'**
  String get emberDnsttSettingsPageTheDnsttClientIs;

  /// No description provided for @emberDnsttSettingsPageClientRunningListeningOn.
  ///
  /// In en, this message translates to:
  /// **'Client running — listening on 127.0.0.1:{latDigits}.'**
  String emberDnsttSettingsPageClientRunningListeningOn(String latDigits);

  /// No description provided for @emberDnsttSettingsPageClientIsStarting.
  ///
  /// In en, this message translates to:
  /// **'Client is starting…'**
  String get emberDnsttSettingsPageClientIsStarting;

  /// No description provided for @emberDnsttSettingsPageClientStoppedUnexpectedly.
  ///
  /// In en, this message translates to:
  /// **'Client stopped unexpectedly.'**
  String get emberDnsttSettingsPageClientStoppedUnexpectedly;

  /// No description provided for @emberDnsttSettingsPageClientIsNotRunning.
  ///
  /// In en, this message translates to:
  /// **'Client is not running. It starts with the next V2Ray session while DNSTT is the underlay.'**
  String get emberDnsttSettingsPageClientIsNotRunning;

  /// No description provided for @emberDnsttSettingsPageHowDnsttWorks.
  ///
  /// In en, this message translates to:
  /// **'How DNSTT works'**
  String get emberDnsttSettingsPageHowDnsttWorks;

  /// No description provided for @emberDnsttSettingsPageDnsttTunnelsThroughDns.
  ///
  /// In en, this message translates to:
  /// **'DNSTT tunnels through DNS queries to your own server. A dnstt-server must run there with the same tunnel domain and key, forwarding to a SOCKS proxy on that server — the client alone does nothing. Ember runs the client on 127.0.0.1:{latDigits} and dials the V2Ray session through it.'**
  String emberDnsttSettingsPageDnsttTunnelsThroughDns(String latDigits);

  /// No description provided for @emberDnsttSettingsPageResolverTransport.
  ///
  /// In en, this message translates to:
  /// **'Resolver transport'**
  String get emberDnsttSettingsPageResolverTransport;

  /// No description provided for @emberDnsttSettingsPageDnsOverHttps.
  ///
  /// In en, this message translates to:
  /// **'DNS over HTTPS'**
  String get emberDnsttSettingsPageDnsOverHttps;

  /// No description provided for @emberDnsttSettingsPageDnsOverTls.
  ///
  /// In en, this message translates to:
  /// **'DNS over TLS'**
  String get emberDnsttSettingsPageDnsOverTls;

  /// No description provided for @emberDnsttSettingsPagePlainUdpDns.
  ///
  /// In en, this message translates to:
  /// **'Plain UDP DNS'**
  String get emberDnsttSettingsPagePlainUdpDns;

  /// No description provided for @emberDnsttSettingsPageTunnelDomain.
  ///
  /// In en, this message translates to:
  /// **'Tunnel domain'**
  String get emberDnsttSettingsPageTunnelDomain;

  /// No description provided for @emberDnsttSettingsPageServerPublicKey.
  ///
  /// In en, this message translates to:
  /// **'Server public key'**
  String get emberDnsttSettingsPageServerPublicKey;

  /// No description provided for @emberDnsttSettingsPage64HexDigitsFrom.
  ///
  /// In en, this message translates to:
  /// **'64 hex digits, from dnstt-server -gen-key'**
  String get emberDnsttSettingsPage64HexDigitsFrom;

  /// No description provided for @emberDnsttSettingsPageThePublicKeyIs.
  ///
  /// In en, this message translates to:
  /// **'The public key is required — the client refuses to start without it.'**
  String get emberDnsttSettingsPageThePublicKeyIs;

  /// No description provided for @emberDnsttSettingsPagePublicKeyLooksValid.
  ///
  /// In en, this message translates to:
  /// **'Public key looks valid.'**
  String get emberDnsttSettingsPagePublicKeyLooksValid;

  /// No description provided for @emberDnsttSettingsPageNotAValidKey.
  ///
  /// In en, this message translates to:
  /// **'Not a valid key yet: it must be exactly 64 hex digits.'**
  String get emberDnsttSettingsPageNotAValidKey;

  /// No description provided for @emberDnsttSettingsPageClientLogCopied.
  ///
  /// In en, this message translates to:
  /// **'Client log copied'**
  String get emberDnsttSettingsPageClientLogCopied;

  /// No description provided for @emberDnsttSettingsPageCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get emberDnsttSettingsPageCopy;

  /// No description provided for @emberDnsttSettingsPageReadyTheNextV2ray.
  ///
  /// In en, this message translates to:
  /// **'Ready: the next V2Ray session with the DNSTT underlay will start this client.'**
  String get emberDnsttSettingsPageReadyTheNextV2ray;

  /// No description provided for @emberDnsttSettingsPageFillInAllThree.
  ///
  /// In en, this message translates to:
  /// **'Fill in all three server fields to use the DNSTT underlay.'**
  String get emberDnsttSettingsPageFillInAllThree;

  /// No description provided for @emberSniSpoofPageForADomainIn.
  ///
  /// In en, this message translates to:
  /// **'For a domain in this list, the sing-box engine sends a fake TLS hello with the decoy name before the real handshake, so a filter that reads the name sees the decoy. The rule covers the domain and its subdomains. It applies to configs the sing-box engine serves (TUIC, AnyTLS, Snell, Naive and diverted configs).'**
  String get emberSniSpoofPageForADomainIn;

  /// No description provided for @emberSniSpoofPageNoRulesYetAdd.
  ///
  /// In en, this message translates to:
  /// **'No rules yet. Add one — a domain a filter blocks by name, and a harmless name to show it instead.'**
  String get emberSniSpoofPageNoRulesYetAdd;

  /// No description provided for @emberSniSpoofPageCoreDefaultMethod.
  ///
  /// In en, this message translates to:
  /// **'Core default method'**
  String get emberSniSpoofPageCoreDefaultMethod;

  /// No description provided for @emberSniSpoofPageMethod.
  ///
  /// In en, this message translates to:
  /// **'Method: {value}'**
  String emberSniSpoofPageMethod(String value);

  /// No description provided for @emberSniSpoofPageDomainEGExample.
  ///
  /// In en, this message translates to:
  /// **'Domain (e.g. example.com)'**
  String get emberSniSpoofPageDomainEGExample;

  /// No description provided for @emberSniSpoofPageDecoyNameEG.
  ///
  /// In en, this message translates to:
  /// **'Decoy name (e.g. cdn.example.net)'**
  String get emberSniSpoofPageDecoyNameEG;

  /// No description provided for @emberSniSpoofPageCoreDefault.
  ///
  /// In en, this message translates to:
  /// **'Core default'**
  String get emberSniSpoofPageCoreDefault;

  /// No description provided for @emberOlcrtcSettingsPageThatIsNotA.
  ///
  /// In en, this message translates to:
  /// **'That is not a complete olcrtc:// link — it needs a provider, a transport, a room and the 64-hex key.'**
  String get emberOlcrtcSettingsPageThatIsNotA;

  /// No description provided for @emberOlcrtcSettingsPageLinkAppliedReviewAnd.
  ///
  /// In en, this message translates to:
  /// **'Link applied — review and save.'**
  String get emberOlcrtcSettingsPageLinkAppliedReviewAnd;

  /// No description provided for @emberOlcrtcSettingsPageFillInTheRoom.
  ///
  /// In en, this message translates to:
  /// **'Fill in the room and a valid key first.'**
  String get emberOlcrtcSettingsPageFillInTheRoom;

  /// No description provided for @emberOlcrtcSettingsPageOlcrtcLinkCopied.
  ///
  /// In en, this message translates to:
  /// **'olcrtc:// link copied'**
  String get emberOlcrtcSettingsPageOlcrtcLinkCopied;

  /// No description provided for @emberOlcrtcSettingsPageFillInTheRoom2.
  ///
  /// In en, this message translates to:
  /// **'Fill in the room and a valid shared key (64 hex digits) first.'**
  String get emberOlcrtcSettingsPageFillInTheRoom2;

  /// No description provided for @emberOlcrtcSettingsPageFullRoomUrlE.
  ///
  /// In en, this message translates to:
  /// **'Full room URL, e.g. https://meet.jit.si/myroom'**
  String get emberOlcrtcSettingsPageFullRoomUrlE;

  /// No description provided for @emberOlcrtcSettingsPageRoomIdOrLink.
  ///
  /// In en, this message translates to:
  /// **'Room ID or link from Telemost'**
  String get emberOlcrtcSettingsPageRoomIdOrLink;

  /// No description provided for @emberOlcrtcSettingsPageRoomIdFromWbstream.
  ///
  /// In en, this message translates to:
  /// **'Room ID from WBStream'**
  String get emberOlcrtcSettingsPageRoomIdFromWbstream;

  /// No description provided for @emberOlcrtcSettingsPageTheOlcrtcClientIs.
  ///
  /// In en, this message translates to:
  /// **'The OLCRTC client is not available in this build.'**
  String get emberOlcrtcSettingsPageTheOlcrtcClientIs;

  /// No description provided for @emberOlcrtcSettingsPageClientRunningTheCall.
  ///
  /// In en, this message translates to:
  /// **'Client running — the call link is up, listening on 127.0.0.1:{latDigits}.'**
  String emberOlcrtcSettingsPageClientRunningTheCall(String latDigits);

  /// No description provided for @emberOlcrtcSettingsPageClientIsStartingJoining.
  ///
  /// In en, this message translates to:
  /// **'Client is starting (joining the call)…'**
  String get emberOlcrtcSettingsPageClientIsStartingJoining;

  /// No description provided for @emberOlcrtcSettingsPageClientIsNotRunning.
  ///
  /// In en, this message translates to:
  /// **'Client is not running. It starts with the next V2Ray session while OLCRTC is the underlay.'**
  String get emberOlcrtcSettingsPageClientIsNotRunning;

  /// No description provided for @emberOlcrtcSettingsPageHowOlcrtcWorks.
  ///
  /// In en, this message translates to:
  /// **'How OLCRTC works'**
  String get emberOlcrtcSettingsPageHowOlcrtcWorks;

  /// No description provided for @emberOlcrtcSettingsPageOlcrtcHidesTheTunnel.
  ///
  /// In en, this message translates to:
  /// **'OLCRTC hides the tunnel inside a video call. This phone and your server both join the same call room with the same shared key, and the traffic rides the call\'s data/video channels, encrypted end to end. An olcrtc server (the same program in srv mode) must run on your host — the client alone does nothing. Ember runs the client on 127.0.0.1:{latDigits} and dials the V2Ray session through it. Jitsi + Data channel is upstream\'s recommended combination.'**
  String emberOlcrtcSettingsPageOlcrtcHidesTheTunnel(String latDigits);

  /// No description provided for @emberOlcrtcSettingsPageShareLink.
  ///
  /// In en, this message translates to:
  /// **'Share link'**
  String get emberOlcrtcSettingsPageShareLink;

  /// No description provided for @emberOlcrtcSettingsPageOlcrtcLink.
  ///
  /// In en, this message translates to:
  /// **'olcrtc:// link'**
  String get emberOlcrtcSettingsPageOlcrtcLink;

  /// No description provided for @emberOlcrtcSettingsPagePasteALinkTo.
  ///
  /// In en, this message translates to:
  /// **'Paste a link to fill the form below'**
  String get emberOlcrtcSettingsPagePasteALinkTo;

  /// No description provided for @emberOlcrtcSettingsPageApplyLink.
  ///
  /// In en, this message translates to:
  /// **'Apply link'**
  String get emberOlcrtcSettingsPageApplyLink;

  /// No description provided for @emberOlcrtcSettingsPageCopyMyLink.
  ///
  /// In en, this message translates to:
  /// **'Copy my link'**
  String get emberOlcrtcSettingsPageCopyMyLink;

  /// No description provided for @emberOlcrtcSettingsPageCopyBuildsTheLink.
  ///
  /// In en, this message translates to:
  /// **'Copy builds the link from the values in this form.'**
  String get emberOlcrtcSettingsPageCopyBuildsTheLink;

  /// No description provided for @emberOlcrtcSettingsPageYandexTelemost.
  ///
  /// In en, this message translates to:
  /// **'Yandex Telemost'**
  String get emberOlcrtcSettingsPageYandexTelemost;

  /// No description provided for @emberOlcrtcSettingsPageDataChannel.
  ///
  /// In en, this message translates to:
  /// **'Data channel'**
  String get emberOlcrtcSettingsPageDataChannel;

  /// No description provided for @emberOlcrtcSettingsPageVp8VideoChannel.
  ///
  /// In en, this message translates to:
  /// **'VP8 video channel'**
  String get emberOlcrtcSettingsPageVp8VideoChannel;

  /// No description provided for @emberOlcrtcSettingsPageSeiVideoChannel.
  ///
  /// In en, this message translates to:
  /// **'SEI video channel'**
  String get emberOlcrtcSettingsPageSeiVideoChannel;

  /// No description provided for @emberOlcrtcSettingsPageVideoChannelQrTile.
  ///
  /// In en, this message translates to:
  /// **'Video channel (QR/tile)'**
  String get emberOlcrtcSettingsPageVideoChannelQrTile;

  /// No description provided for @emberOlcrtcSettingsPageSharedKey.
  ///
  /// In en, this message translates to:
  /// **'Shared key'**
  String get emberOlcrtcSettingsPageSharedKey;

  /// No description provided for @emberOlcrtcSettingsPage64HexDigitsSame.
  ///
  /// In en, this message translates to:
  /// **'64 hex digits, same as the server'**
  String get emberOlcrtcSettingsPage64HexDigitsSame;

  /// No description provided for @emberOlcrtcSettingsPageTheSharedKeyIs.
  ///
  /// In en, this message translates to:
  /// **'The shared key is required — the client refuses to start without it. Generate one with: openssl rand -hex 32'**
  String get emberOlcrtcSettingsPageTheSharedKeyIs;

  /// No description provided for @emberOlcrtcSettingsPageSharedKeyLooksValid.
  ///
  /// In en, this message translates to:
  /// **'Shared key looks valid.'**
  String get emberOlcrtcSettingsPageSharedKeyLooksValid;

  /// No description provided for @emberOlcrtcSettingsPageProviderTokenOptional.
  ///
  /// In en, this message translates to:
  /// **'Provider token (optional)'**
  String get emberOlcrtcSettingsPageProviderTokenOptional;

  /// No description provided for @emberOlcrtcSettingsPageOnlyForAccountsThat.
  ///
  /// In en, this message translates to:
  /// **'Only for accounts that issue one (WBStream)'**
  String get emberOlcrtcSettingsPageOnlyForAccountsThat;

  /// No description provided for @emberOlcrtcSettingsPageResolverForTheCall.
  ///
  /// In en, this message translates to:
  /// **'Resolver for the call service'**
  String get emberOlcrtcSettingsPageResolverForTheCall;

  /// No description provided for @emberOlcrtcSettingsPageVp8Channel.
  ///
  /// In en, this message translates to:
  /// **'VP8 channel'**
  String get emberOlcrtcSettingsPageVp8Channel;

  /// No description provided for @emberOlcrtcSettingsPageFpsBlankDefault.
  ///
  /// In en, this message translates to:
  /// **'FPS (blank = default)'**
  String get emberOlcrtcSettingsPageFpsBlankDefault;

  /// No description provided for @emberOlcrtcSettingsPageFramesPerTickBlank.
  ///
  /// In en, this message translates to:
  /// **'Frames per tick (blank = default)'**
  String get emberOlcrtcSettingsPageFramesPerTickBlank;

  /// No description provided for @emberOlcrtcSettingsPageSeiChannel.
  ///
  /// In en, this message translates to:
  /// **'SEI channel'**
  String get emberOlcrtcSettingsPageSeiChannel;

  /// No description provided for @emberOlcrtcSettingsPageFragmentSizeBytesBlank.
  ///
  /// In en, this message translates to:
  /// **'Fragment size, bytes (blank = default)'**
  String get emberOlcrtcSettingsPageFragmentSizeBytesBlank;

  /// No description provided for @emberOlcrtcSettingsPageAckTimeoutMsBlank.
  ///
  /// In en, this message translates to:
  /// **'ACK timeout, ms (blank = default)'**
  String get emberOlcrtcSettingsPageAckTimeoutMsBlank;

  /// No description provided for @emberOlcrtcSettingsPageVideoChannel.
  ///
  /// In en, this message translates to:
  /// **'Video channel'**
  String get emberOlcrtcSettingsPageVideoChannel;

  /// No description provided for @emberOlcrtcSettingsPageWidthPxBlankDefault.
  ///
  /// In en, this message translates to:
  /// **'Width, px (blank = default)'**
  String get emberOlcrtcSettingsPageWidthPxBlankDefault;

  /// No description provided for @emberOlcrtcSettingsPageHeightPxBlankDefault.
  ///
  /// In en, this message translates to:
  /// **'Height, px (blank = default)'**
  String get emberOlcrtcSettingsPageHeightPxBlankDefault;

  /// No description provided for @emberOlcrtcSettingsPageCodecQrcodeOrTile.
  ///
  /// In en, this message translates to:
  /// **'Codec: qrcode or tile (blank = default)'**
  String get emberOlcrtcSettingsPageCodecQrcodeOrTile;

  /// No description provided for @emberOlcrtcSettingsPageQrFragmentSizeBlank.
  ///
  /// In en, this message translates to:
  /// **'QR fragment size (blank = default)'**
  String get emberOlcrtcSettingsPageQrFragmentSizeBlank;

  /// No description provided for @emberOlcrtcSettingsPageQrRecoveryLowMedium.
  ///
  /// In en, this message translates to:
  /// **'QR recovery: low/medium/high/highest'**
  String get emberOlcrtcSettingsPageQrRecoveryLowMedium;

  /// No description provided for @emberOlcrtcSettingsPageTileSizePxTile.
  ///
  /// In en, this message translates to:
  /// **'Tile size, px (tile only)'**
  String get emberOlcrtcSettingsPageTileSizePxTile;

  /// No description provided for @emberOlcrtcSettingsPageTileParityTileOnly.
  ///
  /// In en, this message translates to:
  /// **'Tile parity % (tile only)'**
  String get emberOlcrtcSettingsPageTileParityTileOnly;

  /// No description provided for @emberOlcrtcSettingsPageReadyTheNextV2ray.
  ///
  /// In en, this message translates to:
  /// **'Ready: the next V2Ray session with the OLCRTC underlay will start this client.'**
  String get emberOlcrtcSettingsPageReadyTheNextV2ray;

  /// No description provided for @emberOlcrtcSettingsPageFillInTheRoom3.
  ///
  /// In en, this message translates to:
  /// **'Fill in the room and the shared key to use the OLCRTC underlay.'**
  String get emberOlcrtcSettingsPageFillInTheRoom3;

  /// No description provided for @emberIranPages2147ConfigsCutByThe.
  ///
  /// In en, this message translates to:
  /// **'Configs cut by the quarantine rule or the ping sweep live here — disabled, never deleted. Restoring one clears its strike count; it can connect again immediately.'**
  String get emberIranPages2147ConfigsCutByThe;

  /// No description provided for @emberIranPages2147NothingIsQuarantined.
  ///
  /// In en, this message translates to:
  /// **'Nothing is quarantined.'**
  String get emberIranPages2147NothingIsQuarantined;

  /// No description provided for @emberIranPages2147Restore.
  ///
  /// In en, this message translates to:
  /// **'RESTORE'**
  String get emberIranPages2147Restore;

  /// No description provided for @emberIranPages2147TlsHandshakeCompleted.
  ///
  /// In en, this message translates to:
  /// **'TLS handshake completed'**
  String get emberIranPages2147TlsHandshakeCompleted;

  /// No description provided for @emberIranPages2147NoAnswer.
  ///
  /// In en, this message translates to:
  /// **'No answer ({value})'**
  String emberIranPages2147NoAnswer(String value);

  /// No description provided for @emberIranPages2147HandshakeFailed.
  ///
  /// In en, this message translates to:
  /// **'Handshake failed'**
  String get emberIranPages2147HandshakeFailed;

  /// No description provided for @emberIranPages2147ProbingCandidateFronts.
  ///
  /// In en, this message translates to:
  /// **'Probing {length} candidate fronts…'**
  String emberIranPages2147ProbingCandidateFronts(String length);

  /// No description provided for @emberIranPages2147OfFrontsAnsweredA.
  ///
  /// In en, this message translates to:
  /// **'{pass} of {length} fronts answered a TLS handshake on this network. Tap a passer to copy it — paste it as a config\'s SNI in its editor.'**
  String emberIranPages2147OfFrontsAnsweredA(String pass, String length);

  /// No description provided for @emberIranPages2147OnWhitelistStyleFiltering.
  ///
  /// In en, this message translates to:
  /// **'On whitelist-style filtering, only approved names pass. This scan tries a real TLS handshake with each candidate front FROM this network and ranks the ones that answer.'**
  String get emberIranPages2147OnWhitelistStyleFiltering;

  /// No description provided for @emberIranPages2147RunScan.
  ///
  /// In en, this message translates to:
  /// **'RUN SCAN'**
  String get emberIranPages2147RunScan;

  /// No description provided for @emberIranPages2147CopiedPasteItAs.
  ///
  /// In en, this message translates to:
  /// **'{host} copied — paste it as the SNI in a config\'s editor.'**
  String emberIranPages2147CopiedPasteItAs(String host);

  /// No description provided for @emberIranPages2147Blocked.
  ///
  /// In en, this message translates to:
  /// **'Blocked'**
  String get emberIranPages2147Blocked;

  /// No description provided for @emberIranPages2147RealRequest.
  ///
  /// In en, this message translates to:
  /// **'real request'**
  String get emberIranPages2147RealRequest;

  /// No description provided for @emberIranPages2147DnsResolvesTheServer.
  ///
  /// In en, this message translates to:
  /// **'DNS resolves the server name'**
  String get emberIranPages2147DnsResolvesTheServer;

  /// No description provided for @emberIranPages2147DidNotResolve.
  ///
  /// In en, this message translates to:
  /// **'{address} did not resolve.'**
  String emberIranPages2147DidNotResolve(String address);

  /// No description provided for @emberIranPages2147ResolvedTo.
  ///
  /// In en, this message translates to:
  /// **'{address} resolved to {address2}.'**
  String emberIranPages2147ResolvedTo(String address, String address2);

  /// No description provided for @emberIranPages2147WalksTheRunningTunnel.
  ///
  /// In en, this message translates to:
  /// **'Walks the running tunnel rung by rung and names the remedy for the first rung that fails.'**
  String get emberIranPages2147WalksTheRunningTunnel;

  /// No description provided for @emberIranPages2147WalksTheSelectedConfig.
  ///
  /// In en, this message translates to:
  /// **'Walks the selected config rung by rung — DNS, TCP, TLS, first request — and names the remedy for the first rung that fails.'**
  String get emberIranPages2147WalksTheSelectedConfig;

  /// No description provided for @emberIranPages2147RunDiagnosis.
  ///
  /// In en, this message translates to:
  /// **'RUN DIAGNOSIS'**
  String get emberIranPages2147RunDiagnosis;

  /// No description provided for @emberIranPages2147Remedy.
  ///
  /// In en, this message translates to:
  /// **'Remedy: {remedy}'**
  String emberIranPages2147Remedy(String remedy);

  /// No description provided for @emberAutomationPagesEngine.
  ///
  /// In en, this message translates to:
  /// **'Engine {m}'**
  String emberAutomationPagesEngine(String m);

  /// No description provided for @emberAutomationPagesAtLeastOneEngine.
  ///
  /// In en, this message translates to:
  /// **'At least one engine must stay in the chain.'**
  String get emberAutomationPagesAtLeastOneEngine;

  /// No description provided for @emberAutomationPagesCrossEngineFallback.
  ///
  /// In en, this message translates to:
  /// **'Cross-engine fallback'**
  String get emberAutomationPagesCrossEngineFallback;

  /// No description provided for @emberAutomationPagesWhenTheSelectedEngine.
  ///
  /// In en, this message translates to:
  /// **'When the selected engine cannot connect, try the next engine in this order automatically'**
  String get emberAutomationPagesWhenTheSelectedEngine;

  /// No description provided for @emberAutomationPagesTheChainOnlyAdvances.
  ///
  /// In en, this message translates to:
  /// **'The chain only advances when a connect FAILS. A tunnel that connects and later drops is handled by auto-reconnect and the kill switch, not by the chain. Each engine gets its own bounded try; the run stops at the first engine that connects.'**
  String get emberAutomationPagesTheChainOnlyAdvances;

  /// No description provided for @emberAutomationPagesMoveUp.
  ///
  /// In en, this message translates to:
  /// **'Move up'**
  String get emberAutomationPagesMoveUp;

  /// No description provided for @emberAutomationPagesMoveDown.
  ///
  /// In en, this message translates to:
  /// **'Move down'**
  String get emberAutomationPagesMoveDown;

  /// No description provided for @emberAutomationPagesEnginesInTheChain.
  ///
  /// In en, this message translates to:
  /// **'Engines in the chain'**
  String get emberAutomationPagesEnginesInTheChain;

  /// No description provided for @emberAutomationPagesConnectByItselfWhen.
  ///
  /// In en, this message translates to:
  /// **'Connect by itself when a trigger fires below'**
  String get emberAutomationPagesConnectByItselfWhen;

  /// No description provided for @emberAutomationPagesAfterAReboot.
  ///
  /// In en, this message translates to:
  /// **'After a reboot'**
  String get emberAutomationPagesAfterAReboot;

  /// No description provided for @emberAutomationPagesConnectsWhenTheApp.
  ///
  /// In en, this message translates to:
  /// **'Connects when the app next runs after the phone restarts (Android cannot start a VPN before that)'**
  String get emberAutomationPagesConnectsWhenTheApp;

  /// No description provided for @emberAutomationPagesOnUntrustedWiFi.
  ///
  /// In en, this message translates to:
  /// **'On untrusted Wi-Fi'**
  String get emberAutomationPagesOnUntrustedWiFi;

  /// No description provided for @emberAutomationPagesAWiFiNetwork.
  ///
  /// In en, this message translates to:
  /// **'A Wi-Fi network not in the trusted list below counts as untrusted; a network whose name Android does not expose counts as untrusted too'**
  String get emberAutomationPagesAWiFiNetwork;

  /// No description provided for @emberAutomationPagesOnNetworkChange.
  ///
  /// In en, this message translates to:
  /// **'On network change'**
  String get emberAutomationPagesOnNetworkChange;

  /// No description provided for @emberAutomationPagesWhenThePhoneMoves.
  ///
  /// In en, this message translates to:
  /// **'When the phone moves to a different network and nothing is connected. Suppressed on trusted Wi-Fi; mobile-data changes count too.'**
  String get emberAutomationPagesWhenThePhoneMoves;

  /// No description provided for @emberAutomationPagesTrustedWiFiNetworks.
  ///
  /// In en, this message translates to:
  /// **'Trusted Wi-Fi networks'**
  String get emberAutomationPagesTrustedWiFiNetworks;

  /// No description provided for @emberAutomationPagesWiFiNameSsid.
  ///
  /// In en, this message translates to:
  /// **'Wi-Fi name (SSID)'**
  String get emberAutomationPagesWiFiNameSsid;

  /// No description provided for @emberAutomationPagesTheChecksCouldNot.
  ///
  /// In en, this message translates to:
  /// **'The checks could not run on this network.'**
  String get emberAutomationPagesTheChecksCouldNot;

  /// No description provided for @emberAutomationPagesMeasuresHowThisNetwork.
  ///
  /// In en, this message translates to:
  /// **'Measures how this network treats traffic: UDP, DNS answers, TLS names (SNI) and IPv6. Read-only — nothing is changed.'**
  String get emberAutomationPagesMeasuresHowThisNetwork;

  /// No description provided for @emberAutomationPagesRetryChecks.
  ///
  /// In en, this message translates to:
  /// **'Retry checks'**
  String get emberAutomationPagesRetryChecks;

  /// No description provided for @emberAutomationPagesRunChecks.
  ///
  /// In en, this message translates to:
  /// **'Run checks'**
  String get emberAutomationPagesRunChecks;

  /// No description provided for @emberAppLockRalysndEmberIsLocked.
  ///
  /// In en, this message translates to:
  /// **'Ralysnd Ember is locked'**
  String get emberAppLockRalysndEmberIsLocked;

  /// No description provided for @emberAppLockTooManyWrongPins.
  ///
  /// In en, this message translates to:
  /// **'Too many wrong PINs — wait {_cooldownLeft} s'**
  String emberAppLockTooManyWrongPins(String _cooldownLeft);

  /// No description provided for @emberAppLockWrongPinTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Wrong PIN — try again'**
  String get emberAppLockWrongPinTryAgain;

  /// No description provided for @emberAppLockEnterYourPin4.
  ///
  /// In en, this message translates to:
  /// **'Enter your PIN (4–6 digits) to continue'**
  String get emberAppLockEnterYourPin4;

  /// No description provided for @emberAppLockConfirmPin.
  ///
  /// In en, this message translates to:
  /// **'Confirm PIN'**
  String get emberAppLockConfirmPin;

  /// No description provided for @emberAppLockDigit.
  ///
  /// In en, this message translates to:
  /// **'Digit {key}'**
  String emberAppLockDigit(String key);

  /// No description provided for @emberAppLockUseFingerprintOrFace.
  ///
  /// In en, this message translates to:
  /// **'Use fingerprint or face'**
  String get emberAppLockUseFingerprintOrFace;

  /// No description provided for @emberAppLockBiometricDidnTMatch.
  ///
  /// In en, this message translates to:
  /// **'Biometric didn\'t match — enter your PIN'**
  String get emberAppLockBiometricDidnTMatch;

  /// No description provided for @emberAppLockIfYouForgetThe.
  ///
  /// In en, this message translates to:
  /// **'If you forget the PIN, reinstalling the app clears it — your configs live in the app data and are removed with it.'**
  String get emberAppLockIfYouForgetThe;

  /// No description provided for @emberAppLockTheCurrentPinIs.
  ///
  /// In en, this message translates to:
  /// **'The current PIN is wrong — too many attempts; wait for the lock cooldown to pass.'**
  String get emberAppLockTheCurrentPinIs;

  /// No description provided for @emberAppLockTheCurrentPinIs2.
  ///
  /// In en, this message translates to:
  /// **'The current PIN is wrong.'**
  String get emberAppLockTheCurrentPinIs2;

  /// No description provided for @emberAppLockAPinAskedWhen.
  ///
  /// In en, this message translates to:
  /// **'A PIN asked when the app opens. It keeps casual hands out of the app — it is not a vault: anyone with the phone and enough time can clear the app\'s data and start over. Only the PIN\'s hash is stored, never the PIN. Fingerprint or face unlock is available below once a PIN is set — the PIN always still works if biometrics fail.'**
  String get emberAppLockAPinAskedWhen;

  /// No description provided for @emberAppLockCurrentPin.
  ///
  /// In en, this message translates to:
  /// **'Current PIN'**
  String get emberAppLockCurrentPin;

  /// No description provided for @emberAppLockNewPin46.
  ///
  /// In en, this message translates to:
  /// **'New PIN (4–6 digits)'**
  String get emberAppLockNewPin46;

  /// No description provided for @emberAppLockPin46Digits.
  ///
  /// In en, this message translates to:
  /// **'PIN (4–6 digits)'**
  String get emberAppLockPin46Digits;

  /// No description provided for @emberAppLockChangePin.
  ///
  /// In en, this message translates to:
  /// **'Change PIN'**
  String get emberAppLockChangePin;

  /// No description provided for @emberAppLockSetPin.
  ///
  /// In en, this message translates to:
  /// **'Set PIN'**
  String get emberAppLockSetPin;

  /// No description provided for @emberAppLockTooManyWrongPins2.
  ///
  /// In en, this message translates to:
  /// **'Too many wrong PINs — wait for the lock cooldown to pass.'**
  String get emberAppLockTooManyWrongPins2;

  /// No description provided for @emberAppLockAPinIs4.
  ///
  /// In en, this message translates to:
  /// **'A PIN is 4 to 6 digits, digits only.'**
  String get emberAppLockAPinIs4;

  /// No description provided for @emberAppLockPinSetItIs.
  ///
  /// In en, this message translates to:
  /// **'PIN set. It is asked when the app opens.'**
  String get emberAppLockPinSetItIs;

  /// No description provided for @emberAppLockRemovePin.
  ///
  /// In en, this message translates to:
  /// **'Remove PIN'**
  String get emberAppLockRemovePin;

  /// No description provided for @emberAppLockAppLockRemoved.
  ///
  /// In en, this message translates to:
  /// **'App lock removed.'**
  String get emberAppLockAppLockRemoved;

  /// No description provided for @emberAppLockBiometricUnlock.
  ///
  /// In en, this message translates to:
  /// **'Biometric unlock'**
  String get emberAppLockBiometricUnlock;

  /// No description provided for @emberAppLockCheckingThisDevice.
  ///
  /// In en, this message translates to:
  /// **'Checking this device…'**
  String get emberAppLockCheckingThisDevice;

  /// No description provided for @emberAppLockFingerprintOrFaceInstead.
  ///
  /// In en, this message translates to:
  /// **'Fingerprint or face instead of the PIN when the app opens. The PIN always still works.'**
  String get emberAppLockFingerprintOrFaceInstead;

  /// No description provided for @emberAppLockBiometricsArenTAvailable.
  ///
  /// In en, this message translates to:
  /// **'Biometrics aren\'t available on this device — set up a fingerprint or face in Android Settings first.'**
  String get emberAppLockBiometricsArenTAvailable;

  /// No description provided for @emberAetherPagesWarpInWarp.
  ///
  /// In en, this message translates to:
  /// **'WARP in WARP'**
  String get emberAetherPagesWarpInWarp;

  /// No description provided for @emberAetherPagesMasqueInMasque.
  ///
  /// In en, this message translates to:
  /// **'MASQUE in MASQUE'**
  String get emberAetherPagesMasqueInMasque;

  /// No description provided for @emberAetherPagesCloudflareWarp.
  ///
  /// In en, this message translates to:
  /// **'CLOUDFLARE · WARP'**
  String get emberAetherPagesCloudflareWarp;

  /// No description provided for @emberAetherPagesCloudflareMasque.
  ///
  /// In en, this message translates to:
  /// **'CLOUDFLARE · MASQUE'**
  String get emberAetherPagesCloudflareMasque;

  /// No description provided for @emberAetherPagesCloudflareWireguard.
  ///
  /// In en, this message translates to:
  /// **'CLOUDFLARE · WIREGUARD'**
  String get emberAetherPagesCloudflareWireguard;

  /// No description provided for @emberAetherPagesCloudflareWarpInWarp.
  ///
  /// In en, this message translates to:
  /// **'CLOUDFLARE · WARP IN WARP'**
  String get emberAetherPagesCloudflareWarpInWarp;

  /// No description provided for @emberAetherPagesCloudflareMasqueInMasque.
  ///
  /// In en, this message translates to:
  /// **'CLOUDFLARE · MASQUE IN MASQUE'**
  String get emberAetherPagesCloudflareMasqueInMasque;

  /// No description provided for @emberAetherPagesEndpoint.
  ///
  /// In en, this message translates to:
  /// **'Endpoint {server}{value}'**
  String emberAetherPagesEndpoint(String server, String value);

  /// No description provided for @emberAetherPagesIdentityReadyTheEngine.
  ///
  /// In en, this message translates to:
  /// **'Identity ready — the engine scans and picks an endpoint when it connects.'**
  String get emberAetherPagesIdentityReadyTheEngine;

  /// No description provided for @emberAetherPagesNoIdentityYetThe.
  ///
  /// In en, this message translates to:
  /// **'No identity yet — the first connect registers one (free and anonymous).'**
  String get emberAetherPagesNoIdentityYetThe;

  /// No description provided for @emberAetherPagesObfuscation.
  ///
  /// In en, this message translates to:
  /// **'Obfuscation: {profile}'**
  String emberAetherPagesObfuscation(String profile);

  /// No description provided for @emberAetherPagesMostProbesFailedWith.
  ///
  /// In en, this message translates to:
  /// **'Most probes failed with: {probeTopReason}'**
  String emberAetherPagesMostProbesFailedWith(String probeTopReason);

  /// No description provided for @emberAetherPagesTheEngineStillReports.
  ///
  /// In en, this message translates to:
  /// **'The engine still reports this session up, but repeated checks through it are failing — the tunnel may have stopped carrying traffic.'**
  String get emberAetherPagesTheEngineStillReports;

  /// No description provided for @emberAetherPagesDeepSearch.
  ///
  /// In en, this message translates to:
  /// **'Deep search'**
  String get emberAetherPagesDeepSearch;

  /// No description provided for @emberAetherPagesExitUnverified.
  ///
  /// In en, this message translates to:
  /// **'Exit unverified'**
  String get emberAetherPagesExitUnverified;

  /// No description provided for @emberAetherPagesWarp.
  ///
  /// In en, this message translates to:
  /// **'WARP ?'**
  String get emberAetherPagesWarp;

  /// No description provided for @emberAetherPagesTheTunnelIsCarrying.
  ///
  /// In en, this message translates to:
  /// **'The tunnel is carrying your traffic, but the exit check did not answer, so the exit is not confirmed as WARP.'**
  String get emberAetherPagesTheTunnelIsCarrying;

  /// No description provided for @emberAetherPagesLastCheck.
  ///
  /// In en, this message translates to:
  /// **'Last check: {error}'**
  String emberAetherPagesLastCheck(String error);

  /// No description provided for @emberAetherPagesTheEngineReportedAn.
  ///
  /// In en, this message translates to:
  /// **'The engine reported an error — the detail is in the engine log.'**
  String get emberAetherPagesTheEngineReportedAn;

  /// No description provided for @emberAetherPagesShowAll.
  ///
  /// In en, this message translates to:
  /// **'Show all'**
  String get emberAetherPagesShowAll;

  /// No description provided for @emberAetherPagesRegisterBothWarpSlots.
  ///
  /// In en, this message translates to:
  /// **'Register both WARP slots, scan their endpoints and pin the winners in one go.'**
  String get emberAetherPagesRegisterBothWarpSlots;

  /// No description provided for @emberAetherPagesQuickStartRunning.
  ///
  /// In en, this message translates to:
  /// **'Quick start running…'**
  String get emberAetherPagesQuickStartRunning;

  /// No description provided for @emberAetherPagesQuickStart.
  ///
  /// In en, this message translates to:
  /// **'Quick start'**
  String get emberAetherPagesQuickStart;

  /// No description provided for @emberAetherPagesQuickStartFinished.
  ///
  /// In en, this message translates to:
  /// **'Quick start finished'**
  String get emberAetherPagesQuickStartFinished;

  /// No description provided for @emberAetherPagesQuickStartCouldNot.
  ///
  /// In en, this message translates to:
  /// **'Quick start could not run'**
  String get emberAetherPagesQuickStartCouldNot;

  /// No description provided for @emberAetherPagesCloudflareWarp2.
  ///
  /// In en, this message translates to:
  /// **'Cloudflare WARP'**
  String get emberAetherPagesCloudflareWarp2;

  /// No description provided for @emberAetherPagesWarpRunsOverWireguard.
  ///
  /// In en, this message translates to:
  /// **'WARP runs over WireGuard — there is no carrier transport to choose for this slot.'**
  String get emberAetherPagesWarpRunsOverWireguard;

  /// No description provided for @emberAetherPagesScanProfile.
  ///
  /// In en, this message translates to:
  /// **'Scan profile'**
  String get emberAetherPagesScanProfile;

  /// No description provided for @emberAetherPagesNoiseProfile.
  ///
  /// In en, this message translates to:
  /// **'Noise profile'**
  String get emberAetherPagesNoiseProfile;

  /// No description provided for @emberAetherPagesAddressFamily.
  ///
  /// In en, this message translates to:
  /// **'Address family'**
  String get emberAetherPagesAddressFamily;

  /// No description provided for @emberAetherPagesPinnedEndpoint.
  ///
  /// In en, this message translates to:
  /// **'Pinned endpoint {peer}'**
  String emberAetherPagesPinnedEndpoint(String peer);

  /// No description provided for @emberAetherPagesBestEndpoint.
  ///
  /// In en, this message translates to:
  /// **'Best endpoint: {server}{value}'**
  String emberAetherPagesBestEndpoint(String server, String value);

  /// No description provided for @emberAetherPagesTheScanFinished.
  ///
  /// In en, this message translates to:
  /// **'The scan finished'**
  String get emberAetherPagesTheScanFinished;

  /// No description provided for @emberAetherPagesTheScanFailed.
  ///
  /// In en, this message translates to:
  /// **'The scan failed'**
  String get emberAetherPagesTheScanFailed;

  /// No description provided for @emberAetherPagesPinScannedEndpoint.
  ///
  /// In en, this message translates to:
  /// **'Pin scanned endpoint'**
  String get emberAetherPagesPinScannedEndpoint;

  /// No description provided for @emberAetherPagesTheRegisteredWarpIdentity.
  ///
  /// In en, this message translates to:
  /// **'The registered WARP identity is discarded. The next connect registers a fresh one.'**
  String get emberAetherPagesTheRegisteredWarpIdentity;

  /// No description provided for @emberAetherPagesIdentityClearedTheNext.
  ///
  /// In en, this message translates to:
  /// **'Identity cleared — the next connect registers a fresh one'**
  String get emberAetherPagesIdentityClearedTheNext;

  /// No description provided for @emberAetherPagesProtocol.
  ///
  /// In en, this message translates to:
  /// **'Protocol'**
  String get emberAetherPagesProtocol;

  /// No description provided for @emberAetherPagesCloudflareWarpOverWireguard.
  ///
  /// In en, this message translates to:
  /// **'Cloudflare WARP over WireGuard, scanned endpoints.'**
  String get emberAetherPagesCloudflareWarpOverWireguard;

  /// No description provided for @emberAetherPagesTwoNestedWarpTunnels.
  ///
  /// In en, this message translates to:
  /// **'Two nested WARP tunnels — the inner one hides the outer one’s exit.'**
  String get emberAetherPagesTwoNestedWarpTunnels;

  /// No description provided for @emberAetherPagesTwoNestedMasqueTunnels.
  ///
  /// In en, this message translates to:
  /// **'Two nested MASQUE tunnels on the one carrier — a different exit address.'**
  String get emberAetherPagesTwoNestedMasqueTunnels;

  /// No description provided for @emberAetherPagesCloudflareWarpOverMasque.
  ///
  /// In en, this message translates to:
  /// **'Cloudflare WARP over MASQUE (HTTP/3 or HTTP/2), with the firewall noise profile.'**
  String get emberAetherPagesCloudflareWarpOverMasque;

  /// No description provided for @emberAetherPagesTransport.
  ///
  /// In en, this message translates to:
  /// **'Transport'**
  String get emberAetherPagesTransport;

  /// No description provided for @emberAetherPagesRemembersTheCarrierThat.
  ///
  /// In en, this message translates to:
  /// **'Remembers the carrier that worked on this network — HTTP/2 where that is what connected, HTTP/3 otherwise.'**
  String get emberAetherPagesRemembersTheCarrierThat;

  /// No description provided for @emberAetherPagesFragmentTheHttp2.
  ///
  /// In en, this message translates to:
  /// **'Fragment the HTTP/2 handshake'**
  String get emberAetherPagesFragmentTheHttp2;

  /// No description provided for @emberAetherPagesKeepaliveSeconds.
  ///
  /// In en, this message translates to:
  /// **'Keepalive (seconds)'**
  String get emberAetherPagesKeepaliveSeconds;

  /// No description provided for @emberAetherPagesResetIdentities.
  ///
  /// In en, this message translates to:
  /// **'Reset identities'**
  String get emberAetherPagesResetIdentities;

  /// No description provided for @emberAetherPagesResetIdentities2.
  ///
  /// In en, this message translates to:
  /// **'Reset identities?'**
  String get emberAetherPagesResetIdentities2;

  /// No description provided for @emberAetherPagesTheRegisteredIdentitiesAre.
  ///
  /// In en, this message translates to:
  /// **'The registered identities are discarded. The next connect registers fresh ones.'**
  String get emberAetherPagesTheRegisteredIdentitiesAre;

  /// No description provided for @emberAetherPagesIdentitiesClearedTheNext.
  ///
  /// In en, this message translates to:
  /// **'Identities cleared — the next connect registers fresh ones'**
  String get emberAetherPagesIdentitiesClearedTheNext;

  /// No description provided for @emberAetherPagesEchEncryptedClientHello.
  ///
  /// In en, this message translates to:
  /// **'ECH (Encrypted Client Hello)'**
  String get emberAetherPagesEchEncryptedClientHello;

  /// No description provided for @emberAetherPagesHandedToTheEngine.
  ///
  /// In en, this message translates to:
  /// **'Handed to the engine as-is. Leave empty for the engine default.'**
  String get emberAetherPagesHandedToTheEngine;

  /// No description provided for @emberAetherPagesEngineDefault.
  ///
  /// In en, this message translates to:
  /// **'Engine default'**
  String get emberAetherPagesEngineDefault;

  /// No description provided for @emberAetherPagesWarpOptions.
  ///
  /// In en, this message translates to:
  /// **'WARP options'**
  String get emberAetherPagesWarpOptions;

  /// No description provided for @emberAetherPagesMasqueOptions.
  ///
  /// In en, this message translates to:
  /// **'MASQUE options'**
  String get emberAetherPagesMasqueOptions;

  /// No description provided for @emberAetherPagesFragmentAppliesWhenA.
  ///
  /// In en, this message translates to:
  /// **'Fragment applies when a fixed HTTP/2 transport is chosen — Auto walks its own ladder.'**
  String get emberAetherPagesFragmentAppliesWhenA;

  /// No description provided for @emberAetherPagesCustomValueSet.
  ///
  /// In en, this message translates to:
  /// **'Custom value set'**
  String get emberAetherPagesCustomValueSet;

  /// No description provided for @emberAetherPagesEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get emberAetherPagesEdit;

  /// No description provided for @emberAetherPagesCleanIpScanner.
  ///
  /// In en, this message translates to:
  /// **'Clean-IP scanner'**
  String get emberAetherPagesCleanIpScanner;

  /// No description provided for @emberAetherPagesFindACloudflareEdge.
  ///
  /// In en, this message translates to:
  /// **'Find a Cloudflare edge that answers from this network and pin it as this engine\'s endpoint.'**
  String get emberAetherPagesFindACloudflareEdge;

  /// No description provided for @emberAetherPagesOpenTheCfScanner.
  ///
  /// In en, this message translates to:
  /// **'Open the CF scanner'**
  String get emberAetherPagesOpenTheCfScanner;

  /// No description provided for @emberAetherPagesEmberwarpProfile.
  ///
  /// In en, this message translates to:
  /// **'EmberWarp profile'**
  String get emberAetherPagesEmberwarpProfile;

  /// No description provided for @emberAetherPagesADifferentSlotThe.
  ///
  /// In en, this message translates to:
  /// **'A different slot: the standalone EmberWarp card and the V2Ray underlay. Its settings live on their own page.'**
  String get emberAetherPagesADifferentSlotThe;

  /// No description provided for @emberAetherPagesOpenEmberwarpSettings.
  ///
  /// In en, this message translates to:
  /// **'Open EmberWarp settings'**
  String get emberAetherPagesOpenEmberwarpSettings;

  /// No description provided for @emberAetherPagesWarpEndpoints.
  ///
  /// In en, this message translates to:
  /// **'WARP endpoints'**
  String get emberAetherPagesWarpEndpoints;

  /// No description provided for @emberAetherPagesCurrentEndpoint.
  ///
  /// In en, this message translates to:
  /// **'Current endpoint: {server}{value}'**
  String emberAetherPagesCurrentEndpoint(String server, String value);

  /// No description provided for @emberAetherPagesLastScanPicked.
  ///
  /// In en, this message translates to:
  /// **'Last scan picked {server}{value}'**
  String emberAetherPagesLastScanPicked(String server, String value);

  /// No description provided for @emberAetherPagesNoEndpointYetThe.
  ///
  /// In en, this message translates to:
  /// **'No endpoint yet — the engine scans Cloudflare’s edge when it connects, and keeps the fastest that carries traffic.'**
  String get emberAetherPagesNoEndpointYetThe;

  /// No description provided for @emberAetherPagesScanningTriesModeOver.
  ///
  /// In en, this message translates to:
  /// **'Scanning tries {_scanLabel} mode over {value}{value2}.'**
  String emberAetherPagesScanningTriesModeOver(
    String _scanLabel,
    String value,
    String value2,
  );

  /// No description provided for @emberAetherPagesScanNow.
  ///
  /// In en, this message translates to:
  /// **'Scan now'**
  String get emberAetherPagesScanNow;

  /// No description provided for @emberAetherPagesBestEndpoint2.
  ///
  /// In en, this message translates to:
  /// **'Best endpoint: {server}'**
  String emberAetherPagesBestEndpoint2(String server);

  /// No description provided for @emberAetherPagesDisconnectBeforeScanning.
  ///
  /// In en, this message translates to:
  /// **'disconnect before scanning'**
  String get emberAetherPagesDisconnectBeforeScanning;

  /// No description provided for @emberAetherPagesDisconnectBeforeScanning2.
  ///
  /// In en, this message translates to:
  /// **'Disconnect before scanning'**
  String get emberAetherPagesDisconnectBeforeScanning2;

  /// No description provided for @emberAetherPagesPinThisEndpoint.
  ///
  /// In en, this message translates to:
  /// **'Pin this endpoint'**
  String get emberAetherPagesPinThisEndpoint;

  /// No description provided for @emberAetherPagesUnpinEndpoint.
  ///
  /// In en, this message translates to:
  /// **'Unpin endpoint'**
  String get emberAetherPagesUnpinEndpoint;

  /// No description provided for @emberAetherPagesCloudflareWarpFree.
  ///
  /// In en, this message translates to:
  /// **'Cloudflare WARP • free'**
  String get emberAetherPagesCloudflareWarpFree;

  /// No description provided for @emberAetherPagesNoAccountTheEngine.
  ///
  /// In en, this message translates to:
  /// **'No account — the engine registers an anonymous WARP identity on this device and keeps it. The identity lives on this device only: it cannot be exported or transferred, and a new device registers a fresh one.'**
  String get emberAetherPagesNoAccountTheEngine;

  /// No description provided for @emberAetherPagesIdentityRegisteredOnThis.
  ///
  /// In en, this message translates to:
  /// **'Identity: registered on this device'**
  String get emberAetherPagesIdentityRegisteredOnThis;

  /// No description provided for @emberAetherPagesIdentityNotRegisteredYet.
  ///
  /// In en, this message translates to:
  /// **'Identity: not registered yet'**
  String get emberAetherPagesIdentityNotRegisteredYet;

  /// No description provided for @emberAetherPagesExit.
  ///
  /// In en, this message translates to:
  /// **'Exit: {value}{value2}{value3}'**
  String emberAetherPagesExit(String value, String value2, String value3);

  /// No description provided for @emberAssistantPageAssistantReadsAreOn.
  ///
  /// In en, this message translates to:
  /// **'Assistant reads are ON: an assistant may run the checks below.'**
  String get emberAssistantPageAssistantReadsAreOn;

  /// No description provided for @emberAssistantPageAssistantReadsAreOff.
  ///
  /// In en, this message translates to:
  /// **'Assistant reads are OFF: an assistant cannot check anything. Turn on \"Assistant can check\" in Settings to allow it.'**
  String get emberAssistantPageAssistantReadsAreOff;

  /// No description provided for @emberAssistantPageAssistantChangesAreOn.
  ///
  /// In en, this message translates to:
  /// **'Assistant changes are ON: an assistant may switch the exit.'**
  String get emberAssistantPageAssistantChangesAreOn;

  /// No description provided for @emberAssistantPageAssistantChangesAreOff.
  ///
  /// In en, this message translates to:
  /// **'Assistant changes are OFF: an assistant cannot switch the exit. Turn on \"Assistant can switch exits\" in Settings to allow it.'**
  String get emberAssistantPageAssistantChangesAreOff;

  /// No description provided for @emberAssistantPageHostToCheck.
  ///
  /// In en, this message translates to:
  /// **'Host to check'**
  String get emberAssistantPageHostToCheck;

  /// No description provided for @emberAssistantPageCheckAddress.
  ///
  /// In en, this message translates to:
  /// **'Check address'**
  String get emberAssistantPageCheckAddress;

  /// No description provided for @emberAssistantPageThroughTheTunnel.
  ///
  /// In en, this message translates to:
  /// **'Through the tunnel: {value}'**
  String emberAssistantPageThroughTheTunnel(String value);

  /// No description provided for @emberAssistantPageDirect.
  ///
  /// In en, this message translates to:
  /// **'Direct: {value}'**
  String emberAssistantPageDirect(String value);

  /// No description provided for @emberAssistantPageExitInfo.
  ///
  /// In en, this message translates to:
  /// **'Exit info'**
  String get emberAssistantPageExitInfo;

  /// No description provided for @emberAssistantPageNoExits.
  ///
  /// In en, this message translates to:
  /// **'No exits.'**
  String get emberAssistantPageNoExits;

  /// No description provided for @emberAssistantPageListExits.
  ///
  /// In en, this message translates to:
  /// **'List exits'**
  String get emberAssistantPageListExits;

  /// No description provided for @emberBatteryReportMin.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min'**
  String emberBatteryReportMin(String minutes);

  /// No description provided for @emberBatteryReportH.
  ///
  /// In en, this message translates to:
  /// **'{hours} h'**
  String emberBatteryReportH(String hours);

  /// No description provided for @emberBatteryReportHMin.
  ///
  /// In en, this message translates to:
  /// **'{hours} h {rest} min'**
  String emberBatteryReportHMin(String hours, String rest);

  /// No description provided for @emberBatteryReportBatteryUsage.
  ///
  /// In en, this message translates to:
  /// **'Battery usage'**
  String get emberBatteryReportBatteryUsage;

  /// No description provided for @emberBatteryReportAndroidDoesNotTell.
  ///
  /// In en, this message translates to:
  /// **'Android does not tell an app how much battery the app itself used. What this report measures is the device\'s battery level when each session started and ended — since Ember runs one engine at a time, that drain is attributed to the engine that was connected. The screen, other apps and the radios share the same window, so treat these numbers as an estimate for comparing engines, not a meter reading.'**
  String get emberBatteryReportAndroidDoesNotTell;

  /// No description provided for @emberBatteryReportNoSessionsRecordedYet.
  ///
  /// In en, this message translates to:
  /// **'No sessions recorded yet. Sessions of 30 seconds or longer are recorded while this report is on.'**
  String get emberBatteryReportNoSessionsRecordedYet;

  /// No description provided for @emberBatteryReportClearHistory.
  ///
  /// In en, this message translates to:
  /// **'Clear history'**
  String get emberBatteryReportClearHistory;

  /// No description provided for @emberBatteryReportSessionConnected.
  ///
  /// In en, this message translates to:
  /// **'{sessions} session{value} · {formatBatteryDuration} connected'**
  String emberBatteryReportSessionConnected(
    String sessions,
    String value,
    String formatBatteryDuration,
  );

  /// No description provided for @emberBatteryReportBatteryLevelWasNot.
  ///
  /// In en, this message translates to:
  /// **'Battery level was not readable for these sessions.'**
  String get emberBatteryReportBatteryLevelWasNot;

  /// No description provided for @emberBatteryReportBatteryDrainedInThese.
  ///
  /// In en, this message translates to:
  /// **'Battery drained in these windows: {drainedPct}%{value}'**
  String emberBatteryReportBatteryDrainedInThese(
    String drainedPct,
    String value,
  );

  /// No description provided for @emberDailyReportPageProblemsRecordedTodayThe.
  ///
  /// In en, this message translates to:
  /// **'Problems recorded today ({year}-{value}-{value2}). The journal keeps a rolling 7 days and never records addresses, links or credentials — only what kind of problem, on which named config, and why.'**
  String emberDailyReportPageProblemsRecordedTodayThe(
    String year,
    String value,
    String value2,
  );

  /// No description provided for @emberDailyReportPageSendProblemReport.
  ///
  /// In en, this message translates to:
  /// **'Send problem report'**
  String get emberDailyReportPageSendProblemReport;

  /// No description provided for @emberDailyReportPageEmberProblemReport.
  ///
  /// In en, this message translates to:
  /// **'Ember problem report'**
  String get emberDailyReportPageEmberProblemReport;

  /// No description provided for @emberDailyReportPageNoProblemsRecordedToday.
  ///
  /// In en, this message translates to:
  /// **'No problems recorded today.'**
  String get emberDailyReportPageNoProblemsRecordedToday;

  /// No description provided for @emberDailyReportPageShareReport.
  ///
  /// In en, this message translates to:
  /// **'Share report'**
  String get emberDailyReportPageShareReport;

  /// No description provided for @emberDailyReportPageEmberDailyProblemReport.
  ///
  /// In en, this message translates to:
  /// **'Ember daily problem report'**
  String get emberDailyReportPageEmberDailyProblemReport;

  /// No description provided for @emberDailyReportPageChasingAProblemRight.
  ///
  /// In en, this message translates to:
  /// **'Chasing a problem right now? Collect detailed logs for 10 minutes: the core log level goes to debug (from the next connect) while the journal records, then send the report above.'**
  String get emberDailyReportPageChasingAProblemRight;

  /// No description provided for @emberDailyReportPageCollectDetailedLogsFor.
  ///
  /// In en, this message translates to:
  /// **'Collect detailed logs for 10 minutes'**
  String get emberDailyReportPageCollectDetailedLogsFor;

  /// No description provided for @emberDailyReportPageDetailedLoggingOnLeft.
  ///
  /// In en, this message translates to:
  /// **'Detailed logging on — {mmss} left. Reproduce the problem now; its events land in the report.'**
  String emberDailyReportPageDetailedLoggingOnLeft(String mmss);

  /// No description provided for @emberDailyReportPageSendReportNow.
  ///
  /// In en, this message translates to:
  /// **'Send report now'**
  String get emberDailyReportPageSendReportNow;

  /// No description provided for @emberDiagnosticsQrDialogNoLocalNetworkAddress.
  ///
  /// In en, this message translates to:
  /// **'No local network address was found.'**
  String get emberDiagnosticsQrDialogNoLocalNetworkAddress;

  /// No description provided for @emberDiagnosticsQrDialogTheDiagnosticsServerCould.
  ///
  /// In en, this message translates to:
  /// **'The diagnostics server could not start.'**
  String get emberDiagnosticsQrDialogTheDiagnosticsServerCould;

  /// No description provided for @emberDiagnosticsQrDialogPullDiagnostics.
  ///
  /// In en, this message translates to:
  /// **'Pull diagnostics'**
  String get emberDiagnosticsQrDialogPullDiagnostics;

  /// No description provided for @emberDiagnosticsQrDialogScanThisCodeFrom.
  ///
  /// In en, this message translates to:
  /// **'Scan this code from another device on the same network to pull the problem report. The report includes your profile names and failure reasons (never raw logs, addresses or passwords), and it is shared over the local network in clear text while this dialog is open — for at most 4 downloads or 10 minutes.'**
  String get emberDiagnosticsQrDialogScanThisCodeFrom;

  /// No description provided for @emberDiagnosticsQrDialogClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get emberDiagnosticsQrDialogClose;

  /// No description provided for @emberEffectiveJsonPageWhatTheCoreActually.
  ///
  /// In en, this message translates to:
  /// **'What the core actually runs for this profile, diffed against what is stored.'**
  String get emberEffectiveJsonPageWhatTheCoreActually;

  /// No description provided for @emberEffectiveJsonPageChangesNone.
  ///
  /// In en, this message translates to:
  /// **'Changes: none'**
  String get emberEffectiveJsonPageChangesNone;

  /// No description provided for @emberEffectiveJsonPageChanges.
  ///
  /// In en, this message translates to:
  /// **'Changes ({length})'**
  String emberEffectiveJsonPageChanges(String length);

  /// No description provided for @emberEffectiveJsonPageTheEffectiveConfigMatches.
  ///
  /// In en, this message translates to:
  /// **'The effective config matches the stored JSON field for field.'**
  String get emberEffectiveJsonPageTheEffectiveConfigMatches;

  /// No description provided for @emberEffectiveJsonPageEffectiveConfig.
  ///
  /// In en, this message translates to:
  /// **'Effective config'**
  String get emberEffectiveJsonPageEffectiveConfig;

  /// No description provided for @emberEffectiveJsonPageStoredProfileJson.
  ///
  /// In en, this message translates to:
  /// **'Stored profile JSON'**
  String get emberEffectiveJsonPageStoredProfileJson;

  /// No description provided for @emberEffectiveJsonPageFrom.
  ///
  /// In en, this message translates to:
  /// **'from: {summarizeChangeValue}'**
  String emberEffectiveJsonPageFrom(String summarizeChangeValue);

  /// No description provided for @emberEffectiveJsonPageTo.
  ///
  /// In en, this message translates to:
  /// **'to: {summarizeChangeValue}'**
  String emberEffectiveJsonPageTo(String summarizeChangeValue);

  /// No description provided for @emberEffectiveJsonPageReason.
  ///
  /// In en, this message translates to:
  /// **'reason: {reason}'**
  String emberEffectiveJsonPageReason(String reason);

  /// No description provided for @emberAccountsAccountsAreSavedBut.
  ///
  /// In en, this message translates to:
  /// **'Accounts are saved, but all are turned off'**
  String get emberAccountsAccountsAreSavedBut;

  /// No description provided for @emberAccountsTheMozillaCoreIs.
  ///
  /// In en, this message translates to:
  /// **'The Mozilla core is not ready yet — try again in a moment.'**
  String get emberAccountsTheMozillaCoreIs;

  /// No description provided for @emberAccountsTurnedOff.
  ///
  /// In en, this message translates to:
  /// **'Turned off'**
  String get emberAccountsTurnedOff;

  /// No description provided for @emberAccountsRemoveTheAccountSigns.
  ///
  /// In en, this message translates to:
  /// **'Remove {email}? The account signs out on this device.'**
  String emberAccountsRemoveTheAccountSigns(String email);

  /// No description provided for @emberAccountsTurnOff.
  ///
  /// In en, this message translates to:
  /// **'Turn off'**
  String get emberAccountsTurnOff;

  /// No description provided for @emberAccountsTurnOn.
  ///
  /// In en, this message translates to:
  /// **'Turn on'**
  String get emberAccountsTurnOn;

  /// No description provided for @emberAccountsQuotaNotReadYet.
  ///
  /// In en, this message translates to:
  /// **'Quota not read yet — refresh it from the ⋯ menu.'**
  String get emberAccountsQuotaNotReadYet;

  /// No description provided for @emberAccountsUnlimitedPlan.
  ///
  /// In en, this message translates to:
  /// **'Unlimited plan'**
  String get emberAccountsUnlimitedPlan;

  /// No description provided for @emberAccountsOfUsed.
  ///
  /// In en, this message translates to:
  /// **'{fmtGigabytes} of {fmtGigabytes2} used{value}'**
  String emberAccountsOfUsed(
    String fmtGigabytes,
    String fmtGigabytes2,
    String value,
  );

  /// No description provided for @emberAccountsARefreshOfThis.
  ///
  /// In en, this message translates to:
  /// **'A refresh of this subscription can bring removed configs back.'**
  String get emberAccountsARefreshOfThis;

  /// No description provided for @emberAccountsRemovedConfig.
  ///
  /// In en, this message translates to:
  /// **'Removed {latDigits} config{value}'**
  String emberAccountsRemovedConfig(String latDigits, String value);

  /// No description provided for @emberAccountsDeleteAndRemoveIts.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\" and remove its configs? This cannot be undone.'**
  String emberAccountsDeleteAndRemoveIts(String name);

  /// No description provided for @emberAccountsSubscriptionUrlCopied.
  ///
  /// In en, this message translates to:
  /// **'Subscription URL copied'**
  String get emberAccountsSubscriptionUrlCopied;

  /// No description provided for @emberAccountsThisGroupHasNo.
  ///
  /// In en, this message translates to:
  /// **'This group has no configs to export'**
  String get emberAccountsThisGroupHasNo;

  /// No description provided for @emberAccountsExportedToTheClipboard.
  ///
  /// In en, this message translates to:
  /// **'Exported {latDigits} {value} to the clipboard'**
  String emberAccountsExportedToTheClipboard(String latDigits, String value);

  /// No description provided for @emberAccountsAllSubscriptionsUpdated.
  ///
  /// In en, this message translates to:
  /// **'All {latDigits} subscriptions updated'**
  String emberAccountsAllSubscriptionsUpdated(String latDigits);

  /// No description provided for @emberAccountsUpdatedFailed.
  ///
  /// In en, this message translates to:
  /// **'{latDigits} updated, {latDigits2} failed'**
  String emberAccountsUpdatedFailed(String latDigits, String latDigits2);

  /// No description provided for @emberAccountsAdd.
  ///
  /// In en, this message translates to:
  /// **'+ Add'**
  String get emberAccountsAdd;

  /// No description provided for @emberAccountsUpdatedJustNow.
  ///
  /// In en, this message translates to:
  /// **'Updated just now'**
  String get emberAccountsUpdatedJustNow;

  /// No description provided for @emberAccountsUpdatedMinAgo.
  ///
  /// In en, this message translates to:
  /// **'Updated {latDigits} min ago'**
  String emberAccountsUpdatedMinAgo(String latDigits);

  /// No description provided for @emberAccountsUpdatedHAgo.
  ///
  /// In en, this message translates to:
  /// **'Updated {latDigits} h ago'**
  String emberAccountsUpdatedHAgo(String latDigits);

  /// No description provided for @emberAccountsUpdatedDAgo.
  ///
  /// In en, this message translates to:
  /// **'Updated {latDigits} d ago'**
  String emberAccountsUpdatedDAgo(String latDigits);

  /// No description provided for @emberAccountsNodes.
  ///
  /// In en, this message translates to:
  /// **'{latDigits} nodes'**
  String emberAccountsNodes(String latDigits);

  /// No description provided for @emberAccountsKeepOnlyTheFastestu2026.
  ///
  /// In en, this message translates to:
  /// **'Keep only the fastest…'**
  String get emberAccountsKeepOnlyTheFastestu2026;

  /// No description provided for @emberAccountsShareAsQrCode.
  ///
  /// In en, this message translates to:
  /// **'Share as QR code'**
  String get emberAccountsShareAsQrCode;

  /// No description provided for @emberAccountsEditSubscriptionu2026.
  ///
  /// In en, this message translates to:
  /// **'Edit subscription…'**
  String get emberAccountsEditSubscriptionu2026;

  /// No description provided for @emberAccountsCopySubscriptionUrl.
  ///
  /// In en, this message translates to:
  /// **'Copy subscription URL'**
  String get emberAccountsCopySubscriptionUrl;

  /// No description provided for @emberAccountsExportThisGroup.
  ///
  /// In en, this message translates to:
  /// **'Export this group…'**
  String get emberAccountsExportThisGroup;

  /// No description provided for @emberAccountsNoWorkingNodesEvery.
  ///
  /// In en, this message translates to:
  /// **'No working nodes — every tested config failed'**
  String get emberAccountsNoWorkingNodesEvery;

  /// No description provided for @emberAccountsOfTestedNodesWorking.
  ///
  /// In en, this message translates to:
  /// **'{latDigits} of {latDigits2} tested nodes working'**
  String emberAccountsOfTestedNodesWorking(String latDigits, String latDigits2);

  /// No description provided for @emberAccountsExpiresToday.
  ///
  /// In en, this message translates to:
  /// **'Expires today'**
  String get emberAccountsExpiresToday;

  /// No description provided for @emberAccountsOfUsedLeft.
  ///
  /// In en, this message translates to:
  /// **'{fmtBytes} of {fmtBytes2} used · {fmtBytes3} left{value}'**
  String emberAccountsOfUsedLeft(
    String fmtBytes,
    String fmtBytes2,
    String fmtBytes3,
    String value,
  );

  /// No description provided for @emberAccountsRunningLowRenewOr.
  ///
  /// In en, this message translates to:
  /// **'Running low — renew or switch before it runs out.'**
  String get emberAccountsRunningLowRenewOr;

  /// No description provided for @emberAccountsExpires.
  ///
  /// In en, this message translates to:
  /// **'Expires {value}'**
  String emberAccountsExpires(String value);

  /// No description provided for @emberAccountsUpdate.
  ///
  /// In en, this message translates to:
  /// **'Update'**
  String get emberAccountsUpdate;

  /// No description provided for @emberAccountsPrune.
  ///
  /// In en, this message translates to:
  /// **'Prune'**
  String get emberAccountsPrune;

  /// No description provided for @emberAccountsBalancer.
  ///
  /// In en, this message translates to:
  /// **'Balancer'**
  String get emberAccountsBalancer;

  /// No description provided for @emberAccountsThisSubscriptionAddressUses.
  ///
  /// In en, this message translates to:
  /// **'This subscription address uses plain http, not https. The address itself is a private key, and anyone on the network path — including the carrier — could read it and the configs it returns, or replace them. Add it only if you trust the network you are on.'**
  String get emberAccountsThisSubscriptionAddressUses;

  /// No description provided for @emberAccountsEditSubscription.
  ///
  /// In en, this message translates to:
  /// **'Edit subscription'**
  String get emberAccountsEditSubscription;

  /// No description provided for @emberAccountsAdvancedU25b4.
  ///
  /// In en, this message translates to:
  /// **'Advanced ▴'**
  String get emberAccountsAdvancedU25b4;

  /// No description provided for @emberAccountsAdvancedU25be.
  ///
  /// In en, this message translates to:
  /// **'Advanced ▾'**
  String get emberAccountsAdvancedU25be;

  /// No description provided for @emberAccountsDeviceIdHwidOnly.
  ///
  /// In en, this message translates to:
  /// **'Device ID (HWID) — only if the panel asks for one'**
  String get emberAccountsDeviceIdHwidOnly;

  /// No description provided for @emberAccountsFallbackUrlTriedWhen.
  ///
  /// In en, this message translates to:
  /// **'Fallback URL — tried when the main one fails'**
  String get emberAccountsFallbackUrlTriedWhen;

  /// No description provided for @emberAccountsExtraHeadersOnePer.
  ///
  /// In en, this message translates to:
  /// **'Extra headers — one per line, Name: value'**
  String get emberAccountsExtraHeadersOnePer;

  /// No description provided for @emberAccountsCertificatePinSha256.
  ///
  /// In en, this message translates to:
  /// **'Certificate pin (SHA-256) — optional'**
  String get emberAccountsCertificatePinSha256;

  /// No description provided for @emberAccountsProviderDnsForThis.
  ///
  /// In en, this message translates to:
  /// **'Provider DNS — for this subscription\'s server names (optional)'**
  String get emberAccountsProviderDnsForThis;

  /// No description provided for @emberAccountsCertificateSha256.
  ///
  /// In en, this message translates to:
  /// **'Certificate SHA-256: {offeredPin}'**
  String emberAccountsCertificateSha256(String offeredPin);

  /// No description provided for @emberAccountsTrustThisCertificateAnd.
  ///
  /// In en, this message translates to:
  /// **'Trust this certificate and retry'**
  String get emberAccountsTrustThisCertificateAnd;

  /// No description provided for @emberAccountsSubscriptionUpdated.
  ///
  /// In en, this message translates to:
  /// **'Subscription updated'**
  String get emberAccountsSubscriptionUpdated;

  /// No description provided for @emberAccountsFreeVerifiedPoolsV2go.
  ///
  /// In en, this message translates to:
  /// **'Free verified pools (v2go)'**
  String get emberAccountsFreeVerifiedPoolsV2go;

  /// No description provided for @emberAccountsPublicConfigsTheV2go.
  ///
  /// In en, this message translates to:
  /// **'Public configs the v2go project live-tests every hour and republishes only while they carry traffic. The servers belong to unknown third parties — fine for getting online, never for anything private. Tap one to fill the form; nothing is added until you confirm.'**
  String get emberAccountsPublicConfigsTheV2go;

  /// No description provided for @emberAccountsV2goU2014.
  ///
  /// In en, this message translates to:
  /// **'v2go — '**
  String get emberAccountsV2goU2014;

  /// No description provided for @emberAccountsSaveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save changes'**
  String get emberAccountsSaveChanges;

  /// No description provided for @emberAccountsEnterTheSubscriptionUrl.
  ///
  /// In en, this message translates to:
  /// **'Enter the subscription URL first.'**
  String get emberAccountsEnterTheSubscriptionUrl;

  /// No description provided for @emberLogsPageLogs.
  ///
  /// In en, this message translates to:
  /// **'Logs'**
  String get emberLogsPageLogs;

  /// No description provided for @emberLogsPageV2rayWireguard.
  ///
  /// In en, this message translates to:
  /// **'V2Ray & WireGuard'**
  String get emberLogsPageV2rayWireguard;

  /// No description provided for @emberLogsPageCoreLogTunnelLog.
  ///
  /// In en, this message translates to:
  /// **'Core log, tunnel log and the native crash record'**
  String get emberLogsPageCoreLogTunnelLog;

  /// No description provided for @emberLogsPageSessionLogAndConnection.
  ///
  /// In en, this message translates to:
  /// **'Session log and connection trail'**
  String get emberLogsPageSessionLogAndConnection;

  /// No description provided for @emberLogsPageCoreLog.
  ///
  /// In en, this message translates to:
  /// **'Core log'**
  String get emberLogsPageCoreLog;

  /// No description provided for @emberLogsPageDiagnosticsPull.
  ///
  /// In en, this message translates to:
  /// **'Diagnostics pull'**
  String get emberLogsPageDiagnosticsPull;

  /// No description provided for @emberLogsPagePullDiagnosticsByQr.
  ///
  /// In en, this message translates to:
  /// **'Pull diagnostics by QR code'**
  String get emberLogsPagePullDiagnosticsByQr;

  /// No description provided for @emberLogsPageServeTheProblemReport.
  ///
  /// In en, this message translates to:
  /// **'Serve the problem report on this network behind a one-time code — no raw logs'**
  String get emberLogsPageServeTheProblemReport;

  /// No description provided for @emberLogsPageIfTheAppOr.
  ///
  /// In en, this message translates to:
  /// **'If the app or an engine misbehaves, the V2Ray & WireGuard log is the first place to look — it ends with the native crash record whenever one was written.'**
  String get emberLogsPageIfTheAppOr;

  /// No description provided for @emberSyncPsiphonSettings.
  ///
  /// In en, this message translates to:
  /// **'Psiphon settings'**
  String get emberSyncPsiphonSettings;

  /// No description provided for @emberSyncTheSyncResponseIs.
  ///
  /// In en, this message translates to:
  /// **'The sync response is too large to accept safely.'**
  String get emberSyncTheSyncResponseIs;

  /// No description provided for @emberSyncGithubRejectedTheToken.
  ///
  /// In en, this message translates to:
  /// **'GitHub rejected the token. Check it is a personal access token with the \"gist\" scope.'**
  String get emberSyncGithubRejectedTheToken;

  /// No description provided for @emberSyncTheSyncGistWas.
  ///
  /// In en, this message translates to:
  /// **'The sync gist was not found. Push from the device that has your configs first.'**
  String get emberSyncTheSyncGistWas;

  /// No description provided for @emberSyncGithubAnsweredWithAn.
  ///
  /// In en, this message translates to:
  /// **'GitHub answered with an error ({status}).'**
  String emberSyncGithubAnsweredWithAn(String status);

  /// No description provided for @emberSyncPasteAGithubToken.
  ///
  /// In en, this message translates to:
  /// **'Paste a GitHub token first.'**
  String get emberSyncPasteAGithubToken;

  /// No description provided for @emberSyncRalysndEmberEncryptedConfig.
  ///
  /// In en, this message translates to:
  /// **'Ralysnd Ember — encrypted config sync'**
  String get emberSyncRalysndEmberEncryptedConfig;

  /// No description provided for @emberSyncCouldNotReachGithub.
  ///
  /// In en, this message translates to:
  /// **'Could not reach GitHub. Check the connection and try again.'**
  String get emberSyncCouldNotReachGithub;

  /// No description provided for @emberSyncNoSyncGistIs.
  ///
  /// In en, this message translates to:
  /// **'No sync gist is set on this device yet. Push from another device first, or paste its gist id below.'**
  String get emberSyncNoSyncGistIs;

  /// No description provided for @emberSyncTheGistHoldsNo.
  ///
  /// In en, this message translates to:
  /// **'The gist holds no Ember backup file.'**
  String get emberSyncTheGistHoldsNo;

  /// No description provided for @emberSyncTheBackupCouldNot.
  ///
  /// In en, this message translates to:
  /// **'The backup could not be opened — the sync password is wrong, or the file is damaged.'**
  String get emberSyncTheBackupCouldNot;

  /// No description provided for @emberSyncSomethingWentWrongTry.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Try again.'**
  String get emberSyncSomethingWentWrongTry;

  /// No description provided for @emberSyncYourConfigsSubscriptionsAnd.
  ///
  /// In en, this message translates to:
  /// **'Your configs, subscriptions and V2Ray settings, encrypted with a password only you know, stored in a secret gist in your own GitHub account. Push from one device, pull on another. The password is never stored; the token is kept in this device\'s secure keystore vault and sent only to api.github.com.'**
  String get emberSyncYourConfigsSubscriptionsAnd;

  /// No description provided for @emberSyncOpenvpnProfilesPsiphonSettings.
  ///
  /// In en, this message translates to:
  /// **'OpenVPN profiles, Psiphon settings and WARP/MASQUE options travel too. What never travels: OpenVPN usernames and passwords (they stay in each device\'s own vault), your Mozilla account, pass and core settings, Aether identity and scan results, the Lantern server list, the selected OpenVPN profile, traffic history, the battery log and the GitHub token.'**
  String get emberSyncOpenvpnProfilesPsiphonSettings;

  /// No description provided for @emberSyncGithubTokenGistScope.
  ///
  /// In en, this message translates to:
  /// **'GitHub token (gist scope)'**
  String get emberSyncGithubTokenGistScope;

  /// No description provided for @emberSyncTheSecureVaultRefused.
  ///
  /// In en, this message translates to:
  /// **'The secure vault refused this token — it is not saved and will be gone at the next launch. Paste it again.'**
  String get emberSyncTheSecureVaultRefused;

  /// No description provided for @emberSyncGistIdSetBy.
  ///
  /// In en, this message translates to:
  /// **'Gist id (set by the first push)'**
  String get emberSyncGistIdSetBy;

  /// No description provided for @emberSyncPasteAGistId.
  ///
  /// In en, this message translates to:
  /// **'Paste a gist id to pull from it'**
  String get emberSyncPasteAGistId;

  /// No description provided for @emberSyncSyncPassword.
  ///
  /// In en, this message translates to:
  /// **'Sync password'**
  String get emberSyncSyncPassword;

  /// No description provided for @emberSyncTheSamePasswordOn.
  ///
  /// In en, this message translates to:
  /// **'The same password on every device'**
  String get emberSyncTheSamePasswordOn;

  /// No description provided for @emberSyncPushToGithub.
  ///
  /// In en, this message translates to:
  /// **'Push to GitHub'**
  String get emberSyncPushToGithub;

  /// No description provided for @emberSyncEnterASyncPassword.
  ///
  /// In en, this message translates to:
  /// **'Enter a sync password first.'**
  String get emberSyncEnterASyncPassword;

  /// No description provided for @emberSyncTheSavedDataCould.
  ///
  /// In en, this message translates to:
  /// **'The saved data could not be read, so nothing was pushed.'**
  String get emberSyncTheSavedDataCould;

  /// No description provided for @emberSyncPushedYourOtherDevices.
  ///
  /// In en, this message translates to:
  /// **'Pushed. Your other devices can pull now.'**
  String get emberSyncPushedYourOtherDevices;

  /// No description provided for @emberSyncPullFromGithub.
  ///
  /// In en, this message translates to:
  /// **'Pull from GitHub'**
  String get emberSyncPullFromGithub;

  /// No description provided for @emberSyncReplaceThisDeviceS.
  ///
  /// In en, this message translates to:
  /// **'Replace this device\'s configs?'**
  String get emberSyncReplaceThisDeviceS;

  /// No description provided for @emberSyncPullingReplacesTheConfigs.
  ///
  /// In en, this message translates to:
  /// **'Pulling replaces the configs, subscriptions and V2Ray settings on this device with the synced copy.'**
  String get emberSyncPullingReplacesTheConfigs;

  /// No description provided for @emberSyncPulledAndRestored.
  ///
  /// In en, this message translates to:
  /// **'Pulled and restored.'**
  String get emberSyncPulledAndRestored;

  /// No description provided for @emberSyncPulledAndRestoredBut.
  ///
  /// In en, this message translates to:
  /// **'Pulled and restored — but these sections could not be applied: {value}.'**
  String emberSyncPulledAndRestoredBut(String value);

  /// No description provided for @emberSyncTheSyncedFileIs.
  ///
  /// In en, this message translates to:
  /// **'The synced file is not a backup this build can read.'**
  String get emberSyncTheSyncedFileIs;

  /// No description provided for @emberSyncLastSync.
  ///
  /// In en, this message translates to:
  /// **'Last sync: {_syncStamp}'**
  String emberSyncLastSync(String _syncStamp);

  /// No description provided for @emberUpdaterBuild.
  ///
  /// In en, this message translates to:
  /// **'Build {build}'**
  String emberUpdaterBuild(String build);

  /// No description provided for @emberUpdaterRelease.
  ///
  /// In en, this message translates to:
  /// **'Release {tag}'**
  String emberUpdaterRelease(String tag);

  /// No description provided for @emberUpdaterNoUpdateInformationCame.
  ///
  /// In en, this message translates to:
  /// **'No update information came back from GitHub. Try again later.'**
  String get emberUpdaterNoUpdateInformationCame;

  /// No description provided for @emberUpdaterThisAppSOwn.
  ///
  /// In en, this message translates to:
  /// **'This app\'s own build number could not be read, so the check cannot say whether an update exists.'**
  String get emberUpdaterThisAppSOwn;

  /// No description provided for @emberUpdaterCouldNotReachGithub.
  ///
  /// In en, this message translates to:
  /// **'Could not reach GitHub. Check your connection and try again.'**
  String get emberUpdaterCouldNotReachGithub;

  /// No description provided for @emberUpdaterGithubTookTooLong.
  ///
  /// In en, this message translates to:
  /// **'GitHub took too long to answer. Try again.'**
  String get emberUpdaterGithubTookTooLong;

  /// No description provided for @emberUpdaterTheUpdateCheckFailed.
  ///
  /// In en, this message translates to:
  /// **'The update check failed. Try again.'**
  String get emberUpdaterTheUpdateCheckFailed;

  /// No description provided for @emberUpdaterFeedAnsweredWithAn.
  ///
  /// In en, this message translates to:
  /// **'feed answered with an error'**
  String get emberUpdaterFeedAnsweredWithAn;

  /// No description provided for @emberUpdaterFeedResponseTooLarge.
  ///
  /// In en, this message translates to:
  /// **'feed response too large'**
  String get emberUpdaterFeedResponseTooLarge;

  /// No description provided for @emberUpdaterTheDownloadAddressWas.
  ///
  /// In en, this message translates to:
  /// **'the download address was refused'**
  String get emberUpdaterTheDownloadAddressWas;

  /// No description provided for @emberUpdaterDownloadAnsweredWithAn.
  ///
  /// In en, this message translates to:
  /// **'download answered with an error'**
  String get emberUpdaterDownloadAnsweredWithAn;

  /// No description provided for @emberUpdaterTheUpdateSDownload.
  ///
  /// In en, this message translates to:
  /// **'The update\'s download address was not a GitHub address, so it was refused.'**
  String get emberUpdaterTheUpdateSDownload;

  /// No description provided for @emberUpdaterTheDownloadGrewPast.
  ///
  /// In en, this message translates to:
  /// **'The download grew past the release\'s size and was discarded.'**
  String get emberUpdaterTheDownloadGrewPast;

  /// No description provided for @emberUpdaterTheDownloadWasIncomplete.
  ///
  /// In en, this message translates to:
  /// **'The download was incomplete — the part already fetched is kept, and Download will resume it.'**
  String get emberUpdaterTheDownloadWasIncomplete;

  /// No description provided for @emberUpdaterTheDownloadedUpdateDid.
  ///
  /// In en, this message translates to:
  /// **'The downloaded update did not match the checksum the feed published for it, so it was discarded. Try again.'**
  String get emberUpdaterTheDownloadedUpdateDid;

  /// No description provided for @emberUpdaterTheDownloadedUpdateWas.
  ///
  /// In en, this message translates to:
  /// **'The downloaded update was not signed with this app\'s release key, so it was discarded. It did not come from this app\'s releases.'**
  String get emberUpdaterTheDownloadedUpdateWas;

  /// No description provided for @emberUpdaterTheDownloadWasInterrupted.
  ///
  /// In en, this message translates to:
  /// **'The download was interrupted. Check your connection and try again — the part already fetched is kept, and Download will resume it.'**
  String get emberUpdaterTheDownloadWasInterrupted;

  /// No description provided for @emberUpdaterTheDownloadStalledAnd.
  ///
  /// In en, this message translates to:
  /// **'The download stalled and was stopped. The part already fetched is kept, and Download will resume it.'**
  String get emberUpdaterTheDownloadStalledAnd;

  /// No description provided for @emberUpdaterTheDownloadFailedThe.
  ///
  /// In en, this message translates to:
  /// **'The download failed. The part already fetched is kept, and Download will resume it.'**
  String get emberUpdaterTheDownloadFailedThe;

  /// No description provided for @emberUpdaterTheDownloadedFileNo.
  ///
  /// In en, this message translates to:
  /// **'The downloaded file no longer matches the checksum the feed published for it, so it was discarded instead of installed. Download it again.'**
  String get emberUpdaterTheDownloadedFileNo;

  /// No description provided for @emberUpdaterAndroidCouldNotOpen.
  ///
  /// In en, this message translates to:
  /// **'Android could not open the installer. The downloaded file is kept — try again.'**
  String get emberUpdaterAndroidCouldNotOpen;

  /// No description provided for @emberEmergencyTryAV2rayConfig.
  ///
  /// In en, this message translates to:
  /// **'Try a V2Ray config'**
  String get emberEmergencyTryAV2rayConfig;

  /// No description provided for @emberSmartGroupsPageProtocolIs.
  ///
  /// In en, this message translates to:
  /// **'Protocol is'**
  String get emberSmartGroupsPageProtocolIs;

  /// No description provided for @emberSmartGroupsPageNameContains.
  ///
  /// In en, this message translates to:
  /// **'Name contains'**
  String get emberSmartGroupsPageNameContains;

  /// No description provided for @emberSmartGroupsPageServerContains.
  ///
  /// In en, this message translates to:
  /// **'Server contains'**
  String get emberSmartGroupsPageServerContains;

  /// No description provided for @emberSmartGroupsPageSubscriptionNameContains.
  ///
  /// In en, this message translates to:
  /// **'Subscription name contains'**
  String get emberSmartGroupsPageSubscriptionNameContains;

  /// No description provided for @emberSmartGroupsPageLatencyAtMostMs.
  ///
  /// In en, this message translates to:
  /// **'Latency at most (ms)'**
  String get emberSmartGroupsPageLatencyAtMostMs;

  /// No description provided for @emberAutomationVerdictPresent.
  ///
  /// In en, this message translates to:
  /// **'Present'**
  String get emberAutomationVerdictPresent;

  /// No description provided for @emberAutomationVerdictAbsent.
  ///
  /// In en, this message translates to:
  /// **'Absent'**
  String get emberAutomationVerdictAbsent;

  /// No description provided for @emberAutomationVerdictDifferent.
  ///
  /// In en, this message translates to:
  /// **'Different'**
  String get emberAutomationVerdictDifferent;

  /// No description provided for @emberDpiLabPageIntroShort.
  ///
  /// In en, this message translates to:
  /// **'On a filtered network, the TLS handshake shape decides whether a config connects. The Lab tests your ticked strategies with quick probes; only the real check confirms one.'**
  String get emberDpiLabPageIntroShort;

  /// No description provided for @emberDpiLabPageIntroFull.
  ///
  /// In en, this message translates to:
  /// **'On a filtered network, a config\'s TLS handshake shape can decide whether it connects. The Lab tests the strategies you tick with quick probes on this network — none of the ticked ones skipped, even after one works — and a strategy is confirmed only by the real check: YouTube loading through the tunnel. Any that answered can be remembered for this network. Without TLS, only Stock, TCP noise and the Zapret engine\'s byte-level modes apply.'**
  String get emberDpiLabPageIntroFull;

  /// No description provided for @emberDpiLabPageSeeDiagnostics.
  ///
  /// In en, this message translates to:
  /// **'see Diagnostics'**
  String get emberDpiLabPageSeeDiagnostics;

  /// No description provided for @emberDpiLabPageWithExit.
  ///
  /// In en, this message translates to:
  /// **' with exit {country}'**
  String emberDpiLabPageWithExit(String country);

  /// No description provided for @emberDpiLabPageCandidateLine.
  ///
  /// In en, this message translates to:
  /// **'{label} · {ms} ms · through {profile} · {age}'**
  String emberDpiLabPageCandidateLine(
    String label,
    String ms,
    String profile,
    String age,
  );

  /// No description provided for @emberDpiLabPageUpdatedSuffix.
  ///
  /// In en, this message translates to:
  /// **' · updated {age}'**
  String emberDpiLabPageUpdatedSuffix(String age);

  /// No description provided for @emberDpiLabPageExitSuffix.
  ///
  /// In en, this message translates to:
  /// **' · exit {country}'**
  String emberDpiLabPageExitSuffix(String country);

  /// No description provided for @emberSenpaiPageFailedRealCheckSuffix.
  ///
  /// In en, this message translates to:
  /// **', {count} failed the real check'**
  String emberSenpaiPageFailedRealCheckSuffix(String count);

  /// No description provided for @emberSenpaiPageUncheckedSuffix.
  ///
  /// In en, this message translates to:
  /// **', {count} could not be checked'**
  String emberSenpaiPageUncheckedSuffix(String count);

  /// No description provided for @emberSenpaiPageResumableSuffix.
  ///
  /// In en, this message translates to:
  /// **' · resumable'**
  String get emberSenpaiPageResumableSuffix;

  /// No description provided for @emberSenpaiPageStoppedByYouSuffix.
  ///
  /// In en, this message translates to:
  /// **' · stopped by you'**
  String get emberSenpaiPageStoppedByYouSuffix;

  /// No description provided for @emberSenpaiPageColoSuffix.
  ///
  /// In en, this message translates to:
  /// **' · {colo}'**
  String emberSenpaiPageColoSuffix(String colo);

  /// No description provided for @emberSenpaiPageSpeedSuffix.
  ///
  /// In en, this message translates to:
  /// **' · {mbps} Mbit/s'**
  String emberSenpaiPageSpeedSuffix(String mbps);

  /// No description provided for @emberSenpaiPageSpeedFailedSuffix.
  ///
  /// In en, this message translates to:
  /// **' · speed failed'**
  String get emberSenpaiPageSpeedFailedSuffix;

  /// No description provided for @emberSenpaiPageRowLine.
  ///
  /// In en, this message translates to:
  /// **'{ms} ms{colo}{speed}'**
  String emberSenpaiPageRowLine(String ms, String colo, String speed);

  /// No description provided for @emberCfScannerPageProbedLine.
  ///
  /// In en, this message translates to:
  /// **'{done}/{total} probed · {found} answering'**
  String emberCfScannerPageProbedLine(String done, String total, String found);

  /// No description provided for @emberAccountsAccountLabel.
  ///
  /// In en, this message translates to:
  /// **'ACCOUNT'**
  String get emberAccountsAccountLabel;

  /// No description provided for @emberAccountsManageLabel.
  ///
  /// In en, this message translates to:
  /// **'MANAGE'**
  String get emberAccountsManageLabel;

  /// No description provided for @emberAccountsStatusLabel.
  ///
  /// In en, this message translates to:
  /// **'STATUS'**
  String get emberAccountsStatusLabel;

  /// No description provided for @emberAccountsRemainingLabel.
  ///
  /// In en, this message translates to:
  /// **'REMAINING'**
  String get emberAccountsRemainingLabel;

  /// No description provided for @emberAccountsResetsSuffix.
  ///
  /// In en, this message translates to:
  /// **' · resets {date}'**
  String emberAccountsResetsSuffix(String date);

  /// No description provided for @emberAccountsExpiresSuffix.
  ///
  /// In en, this message translates to:
  /// **' · expires {date}'**
  String emberAccountsExpiresSuffix(String date);

  /// No description provided for @emberAetherPagesLocalProxySocks.
  ///
  /// In en, this message translates to:
  /// **'Local proxy  SOCKS 127.0.0.1:{port}'**
  String emberAetherPagesLocalProxySocks(String port);

  /// No description provided for @emberAetherPagesPinnedEndpointSuffix.
  ///
  /// In en, this message translates to:
  /// **'; a pinned endpoint ({peer}) overrides the scan'**
  String emberAetherPagesPinnedEndpointSuffix(String peer);

  /// No description provided for @emberAssistantPageNotMeasured.
  ///
  /// In en, this message translates to:
  /// **'not measured'**
  String get emberAssistantPageNotMeasured;

  /// No description provided for @emberAssistantPageActiveSuffix.
  ///
  /// In en, this message translates to:
  /// **' (active)'**
  String get emberAssistantPageActiveSuffix;

  /// No description provided for @emberBatteryReportAboutPerHour.
  ///
  /// In en, this message translates to:
  /// **' · about {value}% per hour'**
  String emberBatteryReportAboutPerHour(String value);

  /// No description provided for @emberOlcrtcSettingsPageDnsHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. 8.8.8.8:53 — used by the client itself'**
  String get emberOlcrtcSettingsPageDnsHint;

  /// No description provided for @emberPairingSkippedSuffix.
  ///
  /// In en, this message translates to:
  /// **' ({count} skipped)'**
  String emberPairingSkippedSuffix(String count);

  /// No description provided for @emberPairingSectionsNotApplied.
  ///
  /// In en, this message translates to:
  /// **' These sections could not be applied: {sections}.'**
  String emberPairingSectionsNotApplied(String sections);

  /// No description provided for @emberChainBuilderPageConfigGone.
  ///
  /// In en, this message translates to:
  /// **'(config gone)'**
  String get emberChainBuilderPageConfigGone;

  /// No description provided for @emberDnsttSettingsPageDelegatedHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. t.example.com (delegated to your server)'**
  String get emberDnsttSettingsPageDelegatedHint;

  /// No description provided for @emberAboutPageGithub.
  ///
  /// In en, this message translates to:
  /// **'GitHub'**
  String get emberAboutPageGithub;

  /// No description provided for @emberAboutPageText.
  ///
  /// In en, this message translates to:
  /// **'{value}'**
  String emberAboutPageText(String value);

  /// No description provided for @emberAccountsPageText.
  ///
  /// In en, this message translates to:
  /// **'{position}'**
  String emberAccountsPageText(String position);

  /// No description provided for @emberAppText.
  ///
  /// In en, this message translates to:
  /// **'{needsAttention}'**
  String emberAppText(String needsAttention);

  /// No description provided for @emberBrowserSigninPageSignInWithMozilla.
  ///
  /// In en, this message translates to:
  /// **'Sign in with Mozilla'**
  String get emberBrowserSigninPageSignInWithMozilla;

  /// No description provided for @emberBrowserSigninPageTheSignInPage.
  ///
  /// In en, this message translates to:
  /// **'The sign-in page could not be loaded. Check the connection and try again.'**
  String get emberBrowserSigninPageTheSignInPage;

  /// No description provided for @emberBypassAppsPageNoAppsMatch.
  ///
  /// In en, this message translates to:
  /// **'No apps match “{q}”.'**
  String emberBypassAppsPageNoAppsMatch(String q);

  /// No description provided for @emberBypassAppsPageTheInstalledAppsCould.
  ///
  /// In en, this message translates to:
  /// **'The installed apps could not be loaded.'**
  String get emberBypassAppsPageTheInstalledAppsCould;

  /// No description provided for @emberConnectionsViewDownUp.
  ///
  /// In en, this message translates to:
  /// **'Down {formatBytes} · Up {formatBytes2}'**
  String emberConnectionsViewDownUp(String formatBytes, String formatBytes2);

  /// No description provided for @emberConnectionsViewS.
  ///
  /// In en, this message translates to:
  /// **'{inSeconds}s'**
  String emberConnectionsViewS(String inSeconds);

  /// No description provided for @emberConnectionsViewText.
  ///
  /// In en, this message translates to:
  /// **'{formatTime}:{value}'**
  String emberConnectionsViewText(String formatTime, String value);

  /// No description provided for @emberConnectionsViewText2.
  ///
  /// In en, this message translates to:
  /// **'{inHours}:{two}:{two2}'**
  String emberConnectionsViewText2(String inHours, String two, String two2);

  /// No description provided for @emberConnectionsViewText3.
  ///
  /// In en, this message translates to:
  /// **'{inMinutes}:{two}'**
  String emberConnectionsViewText3(String inMinutes, String two);

  /// No description provided for @emberFormatText.
  ///
  /// In en, this message translates to:
  /// **'{day} {value}'**
  String emberFormatText(String day, String value);

  /// No description provided for @emberFormatText4.
  ///
  /// In en, this message translates to:
  /// **'{value} {formatTime}'**
  String emberFormatText4(String value, String formatTime);

  /// No description provided for @emberFormatText7.
  ///
  /// In en, this message translates to:
  /// **'{year}/{month}/{day} {formatTime}'**
  String emberFormatText7(
    String year,
    String month,
    String day,
    String formatTime,
  );

  /// No description provided for @emberLogsPageClearTheLogLines.
  ///
  /// In en, this message translates to:
  /// **'Clear the log lines shown here?'**
  String get emberLogsPageClearTheLogLines;

  /// No description provided for @emberLogsPageNoLinesMatchThe.
  ///
  /// In en, this message translates to:
  /// **'No lines match the filter.'**
  String get emberLogsPageNoLinesMatchThe;

  /// No description provided for @emberLogsPageText.
  ///
  /// In en, this message translates to:
  /// **'{formatTime}:{value}  '**
  String emberLogsPageText(String formatTime, String value);

  /// No description provided for @emberLogsPageText3.
  ///
  /// In en, this message translates to:
  /// **'{value}  '**
  String emberLogsPageText3(String value);

  /// No description provided for @emberOverviewPageText2.
  ///
  /// In en, this message translates to:
  /// **'{modeProxyOnly} {ltr}'**
  String emberOverviewPageText2(String modeProxyOnly, String ltr);

  /// No description provided for @emberOverviewPageText3.
  ///
  /// In en, this message translates to:
  /// **'{proxyServiceActive} · {listen}'**
  String emberOverviewPageText3(String proxyServiceActive, String listen);

  /// No description provided for @emberOverviewPageText4.
  ///
  /// In en, this message translates to:
  /// **'{publicIp} {ltr}'**
  String emberOverviewPageText4(String publicIp, String ltr);

  /// No description provided for @emberOverviewPageText5.
  ///
  /// In en, this message translates to:
  /// **'{realDelay} · {testConnection}'**
  String emberOverviewPageText5(String realDelay, String testConnection);

  /// No description provided for @emberOverviewPageText6.
  ///
  /// In en, this message translates to:
  /// **'{value}%'**
  String emberOverviewPageText6(String value);

  /// No description provided for @emberQuickPresetsNoConfigYetRun.
  ///
  /// In en, this message translates to:
  /// **'No {what} config yet — run Test all first'**
  String emberQuickPresetsNoConfigYetRun(String what);

  /// No description provided for @emberQuickPresetsNoPeerOfThat.
  ///
  /// In en, this message translates to:
  /// **'No peer of that config carried traffic.'**
  String get emberQuickPresetsNoPeerOfThat;

  /// No description provided for @emberQuickPresetsOneTapNoList.
  ///
  /// In en, this message translates to:
  /// **'One tap, no list digging.'**
  String get emberQuickPresetsOneTapNoList;

  /// No description provided for @emberQuickPresetsQuickConnect.
  ///
  /// In en, this message translates to:
  /// **'Quick connect'**
  String get emberQuickPresetsQuickConnect;

  /// No description provided for @emberQuickPresetsThatConfigCouldNot.
  ///
  /// In en, this message translates to:
  /// **'That config could not start — trying another is safe.'**
  String get emberQuickPresetsThatConfigCouldNot;

  /// No description provided for @emberSandboxTestSheet3Probes.
  ///
  /// In en, this message translates to:
  /// **'{latDigits}/3 probes'**
  String emberSandboxTestSheet3Probes(String latDigits);

  /// No description provided for @emberSandboxTestSheetConnectionHold.
  ///
  /// In en, this message translates to:
  /// **'Connection hold'**
  String get emberSandboxTestSheetConnectionHold;

  /// No description provided for @emberSandboxTestSheetMs.
  ///
  /// In en, this message translates to:
  /// **'{latDigits} ms'**
  String emberSandboxTestSheetMs(String latDigits);

  /// No description provided for @emberSandboxTestSheetMs2.
  ///
  /// In en, this message translates to:
  /// **'{ms} · {ms2} · {ms3} ms'**
  String emberSandboxTestSheetMs2(String ms, String ms2, String ms3);

  /// No description provided for @emberServiceCheckSheetIsolatedTestTheLive.
  ///
  /// In en, this message translates to:
  /// **'Isolated test — the live tunnel is untouched.'**
  String get emberServiceCheckSheetIsolatedTestTheLive;

  /// No description provided for @emberServiceCheckSheetMs.
  ///
  /// In en, this message translates to:
  /// **'{latDigits} ms · {latDigits2}'**
  String emberServiceCheckSheetMs(String latDigits, String latDigits2);

  /// No description provided for @emberServiceCheckSheetNoAnswer.
  ///
  /// In en, this message translates to:
  /// **'No answer'**
  String get emberServiceCheckSheetNoAnswer;

  /// No description provided for @emberServiceCheckSheetNoServicesWereChecked.
  ///
  /// In en, this message translates to:
  /// **'No services were checked.'**
  String get emberServiceCheckSheetNoServicesWereChecked;

  /// No description provided for @emberServiceCheckSheetServicesThroughThisNode.
  ///
  /// In en, this message translates to:
  /// **'Services through this node'**
  String get emberServiceCheckSheetServicesThroughThisNode;

  /// No description provided for @emberSettingsPageHidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get emberSettingsPageHidePassword;

  /// No description provided for @emberSettingsPageShowPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get emberSettingsPageShowPassword;

  /// No description provided for @emberSettingsPageText.
  ///
  /// In en, this message translates to:
  /// **'+{value}'**
  String emberSettingsPageText(String value);

  /// No description provided for @emberSettingsPageText2.
  ///
  /// In en, this message translates to:
  /// **'{dnsAnswer} {error}'**
  String emberSettingsPageText2(String dnsAnswer, String error);

  /// No description provided for @emberSettingsPageText3.
  ///
  /// In en, this message translates to:
  /// **'{dnsAnswer} {ltr}'**
  String emberSettingsPageText3(String dnsAnswer, String ltr);

  /// No description provided for @emberSettingsPageText4.
  ///
  /// In en, this message translates to:
  /// **'{dnsNetworkAnswer} {ltr}'**
  String emberSettingsPageText4(String dnsNetworkAnswer, String ltr);

  /// No description provided for @emberSettingsPageText5.
  ///
  /// In en, this message translates to:
  /// **'{portOf}'**
  String emberSettingsPageText5(String portOf);

  /// No description provided for @emberSettingsPageText6.
  ///
  /// In en, this message translates to:
  /// **'→ {resolved}'**
  String emberSettingsPageText6(String resolved);

  /// No description provided for @emberSettingsPageTheSettingsCouldNot.
  ///
  /// In en, this message translates to:
  /// **'The settings could not be loaded.'**
  String get emberSettingsPageTheSettingsCouldNot;

  /// No description provided for @emberSigninDialogFinishTheSignIn.
  ///
  /// In en, this message translates to:
  /// **'Finish the sign-in on Mozilla’s page in the browser window.'**
  String get emberSigninDialogFinishTheSignIn;

  /// No description provided for @emberSigninDialogMozillaSPageAsks.
  ///
  /// In en, this message translates to:
  /// **'Mozilla’s page asks for everything, including any security code — nothing is typed here.'**
  String get emberSigninDialogMozillaSPageAsks;

  /// No description provided for @emberSigninDialogOpenTheSignIn.
  ///
  /// In en, this message translates to:
  /// **'Open the sign-in page'**
  String get emberSigninDialogOpenTheSignIn;

  /// No description provided for @emberSigninDialogOrWithYourPassword.
  ///
  /// In en, this message translates to:
  /// **'or with your password'**
  String get emberSigninDialogOrWithYourPassword;

  /// No description provided for @emberSigninDialogSignInWithBrowser.
  ///
  /// In en, this message translates to:
  /// **'Sign in with browser'**
  String get emberSigninDialogSignInWithBrowser;

  /// No description provided for @emberSigninDialogSignInWithBrowser2.
  ///
  /// In en, this message translates to:
  /// **'Sign in with browser instead'**
  String get emberSigninDialogSignInWithBrowser2;

  /// No description provided for @emberQuickPresetsNoConfigIsSelected.
  ///
  /// In en, this message translates to:
  /// **'No config is selected.'**
  String get emberQuickPresetsNoConfigIsSelected;

  /// No description provided for @emberQuickPresetsThatConfigCannotRun.
  ///
  /// In en, this message translates to:
  /// **'That config cannot run on this build.'**
  String get emberQuickPresetsThatConfigCannotRun;

  /// No description provided for @emberQuickPresetsThatConfigNeedsThe.
  ///
  /// In en, this message translates to:
  /// **'That config needs the network gateway, and this network has none.'**
  String get emberQuickPresetsThatConfigNeedsThe;

  /// No description provided for @emberLabelRunning.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get emberLabelRunning;

  /// No description provided for @emberLabelUnverified.
  ///
  /// In en, this message translates to:
  /// **'Unverified'**
  String get emberLabelUnverified;

  /// No description provided for @emberLabelConfig.
  ///
  /// In en, this message translates to:
  /// **'Config'**
  String get emberLabelConfig;

  /// No description provided for @emberLabelNode.
  ///
  /// In en, this message translates to:
  /// **'Node'**
  String get emberLabelNode;

  /// No description provided for @emberLabelExit.
  ///
  /// In en, this message translates to:
  /// **'Exit'**
  String get emberLabelExit;

  /// No description provided for @emberLabelSort.
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get emberLabelSort;

  /// No description provided for @emberLabelTesting.
  ///
  /// In en, this message translates to:
  /// **'Testing'**
  String get emberLabelTesting;

  /// No description provided for @emberLabelOrder.
  ///
  /// In en, this message translates to:
  /// **'Order'**
  String get emberLabelOrder;

  /// No description provided for @emberLabelTriggers.
  ///
  /// In en, this message translates to:
  /// **'Triggers'**
  String get emberLabelTriggers;

  /// No description provided for @emberLabelAutoConnect.
  ///
  /// In en, this message translates to:
  /// **'Auto-connect'**
  String get emberLabelAutoConnect;

  /// No description provided for @emberLabelStop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get emberLabelStop;

  /// No description provided for @emberLabelStopping.
  ///
  /// In en, this message translates to:
  /// **'Stopping…'**
  String get emberLabelStopping;

  /// No description provided for @emberLabelBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get emberLabelBack;

  /// No description provided for @emberLabelRemember.
  ///
  /// In en, this message translates to:
  /// **'Remember'**
  String get emberLabelRemember;

  /// No description provided for @emberLabelWorks.
  ///
  /// In en, this message translates to:
  /// **'Works'**
  String get emberLabelWorks;

  /// No description provided for @emberLabelEffective.
  ///
  /// In en, this message translates to:
  /// **'Effective'**
  String get emberLabelEffective;

  /// No description provided for @emberLabelOriginal.
  ///
  /// In en, this message translates to:
  /// **'Original'**
  String get emberLabelOriginal;

  /// No description provided for @emberLabelExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get emberLabelExpired;

  /// No description provided for @emberLabelAssistant.
  ///
  /// In en, this message translates to:
  /// **'Assistant'**
  String get emberLabelAssistant;

  /// No description provided for @emberLabelEndpoint.
  ///
  /// In en, this message translates to:
  /// **'Endpoint'**
  String get emberLabelEndpoint;

  /// No description provided for @emberLabelPrepare.
  ///
  /// In en, this message translates to:
  /// **'Prepare'**
  String get emberLabelPrepare;

  /// No description provided for @emberLabelAutoReconnect.
  ///
  /// In en, this message translates to:
  /// **'Auto-reconnect'**
  String get emberLabelAutoReconnect;

  /// No description provided for @emberLabelUsername.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get emberLabelUsername;

  /// No description provided for @emberLabelStable.
  ///
  /// In en, this message translates to:
  /// **'Stable'**
  String get emberLabelStable;

  /// No description provided for @emberLabelBeta.
  ///
  /// In en, this message translates to:
  /// **'Beta'**
  String get emberLabelBeta;

  /// No description provided for @emberLabelQuarantine.
  ///
  /// In en, this message translates to:
  /// **'Quarantine'**
  String get emberLabelQuarantine;

  /// No description provided for @emberLabelPull.
  ///
  /// In en, this message translates to:
  /// **'Pull'**
  String get emberLabelPull;

  /// No description provided for @emberLabelKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep'**
  String get emberLabelKeep;

  /// No description provided for @emberLabelTested.
  ///
  /// In en, this message translates to:
  /// **'Tested'**
  String get emberLabelTested;

  /// No description provided for @emberLabelQuarantined.
  ///
  /// In en, this message translates to:
  /// **'Quarantined'**
  String get emberLabelQuarantined;

  /// No description provided for @emberLabelStopped.
  ///
  /// In en, this message translates to:
  /// **'Stopped.'**
  String get emberLabelStopped;

  /// No description provided for @emberLabelSmart.
  ///
  /// In en, this message translates to:
  /// **'Smart'**
  String get emberLabelSmart;

  /// No description provided for @emberLabelPrivate.
  ///
  /// In en, this message translates to:
  /// **'Private'**
  String get emberLabelPrivate;

  /// No description provided for @emberLabelCall.
  ///
  /// In en, this message translates to:
  /// **'Call'**
  String get emberLabelCall;

  /// No description provided for @emberLabelProvider.
  ///
  /// In en, this message translates to:
  /// **'Provider'**
  String get emberLabelProvider;

  /// No description provided for @emberLabelRoom.
  ///
  /// In en, this message translates to:
  /// **'Room'**
  String get emberLabelRoom;

  /// No description provided for @emberLabelClient.
  ///
  /// In en, this message translates to:
  /// **'Client'**
  String get emberLabelClient;

  /// No description provided for @emberLabelResolver.
  ///
  /// In en, this message translates to:
  /// **'Resolver'**
  String get emberLabelResolver;

  /// No description provided for @emberLabelReEnter.
  ///
  /// In en, this message translates to:
  /// **'Re-enter'**
  String get emberLabelReEnter;

  /// No description provided for @emberLabelReplace.
  ///
  /// In en, this message translates to:
  /// **'Replace'**
  String get emberLabelReplace;

  /// No description provided for @emberLabelPrevious.
  ///
  /// In en, this message translates to:
  /// **'Previous'**
  String get emberLabelPrevious;

  /// No description provided for @emberLabelNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get emberLabelNext;

  /// No description provided for @emberLabelKeepAlive.
  ///
  /// In en, this message translates to:
  /// **'Keep-alive'**
  String get emberLabelKeepAlive;

  /// No description provided for @emberLabelDiagnostics.
  ///
  /// In en, this message translates to:
  /// **'Diagnostics'**
  String get emberLabelDiagnostics;

  /// No description provided for @emberLabelDelay.
  ///
  /// In en, this message translates to:
  /// **'Delay'**
  String get emberLabelDelay;

  /// No description provided for @emberLabelUpload.
  ///
  /// In en, this message translates to:
  /// **'Upload'**
  String get emberLabelUpload;

  /// No description provided for @emberLabelFlow.
  ///
  /// In en, this message translates to:
  /// **'Flow'**
  String get emberLabelFlow;

  /// No description provided for @emberLabelHost.
  ///
  /// In en, this message translates to:
  /// **'Host'**
  String get emberLabelHost;

  /// No description provided for @emberLabelFingerprint.
  ///
  /// In en, this message translates to:
  /// **'Fingerprint'**
  String get emberLabelFingerprint;

  /// No description provided for @emberLabelUser.
  ///
  /// In en, this message translates to:
  /// **'User'**
  String get emberLabelUser;

  /// No description provided for @emberLabelObfs.
  ///
  /// In en, this message translates to:
  /// **'Obfs'**
  String get emberLabelObfs;

  /// No description provided for @emberLabelAntiFilter.
  ///
  /// In en, this message translates to:
  /// **'Anti-filter'**
  String get emberLabelAntiFilter;

  /// No description provided for @emberLabelConditions.
  ///
  /// In en, this message translates to:
  /// **'Conditions'**
  String get emberLabelConditions;

  /// No description provided for @emberLabelWorkers.
  ///
  /// In en, this message translates to:
  /// **'Workers'**
  String get emberLabelWorkers;

  /// No description provided for @emberLabelResume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get emberLabelResume;

  /// No description provided for @emberLabelReachable.
  ///
  /// In en, this message translates to:
  /// **'Reachable'**
  String get emberLabelReachable;

  /// No description provided for @emberLabelMilliseconds.
  ///
  /// In en, this message translates to:
  /// **'Milliseconds'**
  String get emberLabelMilliseconds;

  /// No description provided for @emberLabelLabel.
  ///
  /// In en, this message translates to:
  /// **'Label'**
  String get emberLabelLabel;

  /// No description provided for @emberLabelWarning.
  ///
  /// In en, this message translates to:
  /// **'Warning'**
  String get emberLabelWarning;

  /// No description provided for @emberLabelDebug.
  ///
  /// In en, this message translates to:
  /// **'Debug'**
  String get emberLabelDebug;

  /// No description provided for @emberLabelEndpoints.
  ///
  /// In en, this message translates to:
  /// **'Endpoints'**
  String get emberLabelEndpoints;

  /// No description provided for @emberLabelBoth.
  ///
  /// In en, this message translates to:
  /// **'Both'**
  String get emberLabelBoth;

  /// No description provided for @emberLabelDefault.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get emberLabelDefault;

  /// No description provided for @emberLabelFirewall.
  ///
  /// In en, this message translates to:
  /// **'Firewall'**
  String get emberLabelFirewall;

  /// No description provided for @emberLabelAggressive.
  ///
  /// In en, this message translates to:
  /// **'Aggressive'**
  String get emberLabelAggressive;

  /// No description provided for @emberLabelBalanced.
  ///
  /// In en, this message translates to:
  /// **'Balanced'**
  String get emberLabelBalanced;

  /// No description provided for @emberLabelThorough.
  ///
  /// In en, this message translates to:
  /// **'Thorough'**
  String get emberLabelThorough;

  /// No description provided for @emberLabelStealth.
  ///
  /// In en, this message translates to:
  /// **'Stealth'**
  String get emberLabelStealth;

  /// No description provided for @emberLabelIronclad.
  ///
  /// In en, this message translates to:
  /// **'Ironclad'**
  String get emberLabelIronclad;

  /// No description provided for @emberLabelTurbo.
  ///
  /// In en, this message translates to:
  /// **'Turbo'**
  String get emberLabelTurbo;

  /// No description provided for @emberLabelPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Privacy'**
  String get emberLabelPrivacy;

  /// No description provided for @emberLabelIdentity.
  ///
  /// In en, this message translates to:
  /// **'Identity'**
  String get emberLabelIdentity;

  /// No description provided for @emberLabelObfuscation.
  ///
  /// In en, this message translates to:
  /// **'Obfuscation'**
  String get emberLabelObfuscation;

  /// No description provided for @emberLabelPerformance.
  ///
  /// In en, this message translates to:
  /// **'Performance'**
  String get emberLabelPerformance;

  /// No description provided for @emberLabelRandom.
  ///
  /// In en, this message translates to:
  /// **'Random'**
  String get emberLabelRandom;

  /// No description provided for @emberLabelDual.
  ///
  /// In en, this message translates to:
  /// **'Dual'**
  String get emberLabelDual;

  /// No description provided for @emberLabelReset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get emberLabelReset;

  /// No description provided for @emberLabelReload.
  ///
  /// In en, this message translates to:
  /// **'Reload'**
  String get emberLabelReload;

  /// No description provided for @emberLabelRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get emberLabelRefresh;

  /// No description provided for @emberLabelSubscription.
  ///
  /// In en, this message translates to:
  /// **'Subscription'**
  String get emberLabelSubscription;

  /// No description provided for @emberLabelPinned.
  ///
  /// In en, this message translates to:
  /// **'Pinned'**
  String get emberLabelPinned;

  /// No description provided for @emberLabelPanel.
  ///
  /// In en, this message translates to:
  /// **'Panel'**
  String get emberLabelPanel;

  /// No description provided for @emberLabelReconnect.
  ///
  /// In en, this message translates to:
  /// **'Reconnect'**
  String get emberLabelReconnect;

  /// No description provided for @emberLabelRotate.
  ///
  /// In en, this message translates to:
  /// **'Rotate'**
  String get emberLabelRotate;

  /// No description provided for @emberLabelSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving…'**
  String get emberLabelSaving;

  /// No description provided for @emberLabelAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get emberLabelAuto;

  /// No description provided for @emberLabelRoute.
  ///
  /// In en, this message translates to:
  /// **'Route'**
  String get emberLabelRoute;

  /// No description provided for @emberLabelNumber.
  ///
  /// In en, this message translates to:
  /// **'Number'**
  String get emberLabelNumber;

  /// No description provided for @emberLabelOn.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get emberLabelOn;

  /// No description provided for @emberLabelApply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get emberLabelApply;

  /// No description provided for @emberDailyReportProblemConnectFailure.
  ///
  /// In en, this message translates to:
  /// **'Connect failure'**
  String get emberDailyReportProblemConnectFailure;

  /// No description provided for @emberDailyReportProblemProofUnverified.
  ///
  /// In en, this message translates to:
  /// **'Adopted without proof'**
  String get emberDailyReportProblemProofUnverified;

  /// No description provided for @emberDailyReportProblemDnsFailure.
  ///
  /// In en, this message translates to:
  /// **'DNS resolution failure'**
  String get emberDailyReportProblemDnsFailure;

  /// No description provided for @emberDailyReportProblemHandshakeTimeout.
  ///
  /// In en, this message translates to:
  /// **'Handshake timeout'**
  String get emberDailyReportProblemHandshakeTimeout;

  /// No description provided for @emberDailyReportProblemCoreStartFailure.
  ///
  /// In en, this message translates to:
  /// **'Core start failure'**
  String get emberDailyReportProblemCoreStartFailure;

  /// No description provided for @emberDailyReportProblemPreviousSessionCrash.
  ///
  /// In en, this message translates to:
  /// **'Previous session ended abruptly'**
  String get emberDailyReportProblemPreviousSessionCrash;

  /// No description provided for @emberDailyReportProblemImportRejection.
  ///
  /// In en, this message translates to:
  /// **'Import rejected'**
  String get emberDailyReportProblemImportRejection;

  /// No description provided for @emberDailyReportProblemSidecarFailure.
  ///
  /// In en, this message translates to:
  /// **'Sidecar start failure'**
  String get emberDailyReportProblemSidecarFailure;

  /// No description provided for @emberDailyReportProblemRegionhopLockout.
  ///
  /// In en, this message translates to:
  /// **'RegionHop panel lockout'**
  String get emberDailyReportProblemRegionhopLockout;

  /// No description provided for @emberDailyReportProblemLeakWarning.
  ///
  /// In en, this message translates to:
  /// **'Possible traffic leak'**
  String get emberDailyReportProblemLeakWarning;

  /// No description provided for @emberFilteringProbeUdpTraffic.
  ///
  /// In en, this message translates to:
  /// **'UDP traffic'**
  String get emberFilteringProbeUdpTraffic;

  /// No description provided for @emberFilteringProbeDnsAnswers.
  ///
  /// In en, this message translates to:
  /// **'DNS answers'**
  String get emberFilteringProbeDnsAnswers;

  /// No description provided for @emberFilteringProbeSniName.
  ///
  /// In en, this message translates to:
  /// **'SNI: {host}'**
  String emberFilteringProbeSniName(String host);

  /// No description provided for @emberFilteringProbeUdpOk.
  ///
  /// In en, this message translates to:
  /// **'A DNS query to 8.8.8.8 over UDP was answered in {ms} ms.'**
  String emberFilteringProbeUdpOk(String ms);

  /// No description provided for @emberFilteringProbeUdpBlocked.
  ///
  /// In en, this message translates to:
  /// **'No answer to a UDP DNS query — UDP is filtered or dropped on this network, so UDP-based tunnels struggle here.'**
  String get emberFilteringProbeUdpBlocked;

  /// No description provided for @emberFilteringProbeDnsInconclusive.
  ///
  /// In en, this message translates to:
  /// **'One of the two lookups failed, so the answers cannot be compared on this network.'**
  String get emberFilteringProbeDnsInconclusive;

  /// No description provided for @emberFilteringProbeDnsOk.
  ///
  /// In en, this message translates to:
  /// **'The system resolver and a clean DoH resolver agree on www.google.com.'**
  String get emberFilteringProbeDnsOk;

  /// No description provided for @emberFilteringProbeDnsDifferent.
  ///
  /// In en, this message translates to:
  /// **'The system resolver answers www.google.com with addresses a clean resolver never returns ({addresses}) — DNS is being intercepted or poisoned here.'**
  String emberFilteringProbeDnsDifferent(String addresses);

  /// No description provided for @emberFilteringProbeSniOk.
  ///
  /// In en, this message translates to:
  /// **'A TLS handshake naming {host} completed in {ms} ms.'**
  String emberFilteringProbeSniOk(String host, String ms);

  /// No description provided for @emberFilteringProbeSniBlocked.
  ///
  /// In en, this message translates to:
  /// **'The TLS handshake naming {host} failed — the name itself is likely filtered on this network.'**
  String emberFilteringProbeSniBlocked(String host);

  /// No description provided for @emberFilteringProbeIpv6Present.
  ///
  /// In en, this message translates to:
  /// **'This device has a routable IPv6 address on this network.'**
  String get emberFilteringProbeIpv6Present;

  /// No description provided for @emberFilteringProbeIpv6Absent.
  ///
  /// In en, this message translates to:
  /// **'No routable IPv6 address on this network — IPv4 only, which is what the tunnels assume.'**
  String get emberFilteringProbeIpv6Absent;

  /// No description provided for @emberAutomationVerdictInconclusive.
  ///
  /// In en, this message translates to:
  /// **'Inconclusive'**
  String get emberAutomationVerdictInconclusive;

  /// No description provided for @emberWireguardUncoveredIpv6OnlyNote.
  ///
  /// In en, this message translates to:
  /// **'IPv6-only profile — IPv4 traffic stays outside the tunnel and keeps your current IP address.'**
  String get emberWireguardUncoveredIpv6OnlyNote;

  /// No description provided for @emberWireguardUncoveredIpv4OnlyNote.
  ///
  /// In en, this message translates to:
  /// **'IPv4-only profile — IPv6 traffic stays outside the tunnel and keeps your current IP address.'**
  String get emberWireguardUncoveredIpv4OnlyNote;

  /// No description provided for @emberWireguardUncoveredIpv6OnlyChip.
  ///
  /// In en, this message translates to:
  /// **'IPv6-only — IPv4 stays outside'**
  String get emberWireguardUncoveredIpv6OnlyChip;

  /// No description provided for @emberWireguardUncoveredIpv4OnlyChip.
  ///
  /// In en, this message translates to:
  /// **'IPv4-only — IPv6 stays outside'**
  String get emberWireguardUncoveredIpv4OnlyChip;

  /// No description provided for @emberRegionhopConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting'**
  String get emberRegionhopConnecting;

  /// No description provided for @emberRegionhopFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get emberRegionhopFailed;

  /// No description provided for @emberRegionhopStopped.
  ///
  /// In en, this message translates to:
  /// **'Stopped'**
  String get emberRegionhopStopped;

  /// No description provided for @emberRegionhopErrorUnreachable.
  ///
  /// In en, this message translates to:
  /// **'Panel unreachable — check the server and the panel URL.'**
  String get emberRegionhopErrorUnreachable;

  /// No description provided for @emberRegionhopErrorNotFound.
  ///
  /// In en, this message translates to:
  /// **'Panel not found at this address — paste the full panel URL, including its path.'**
  String get emberRegionhopErrorNotFound;

  /// No description provided for @emberRegionhopErrorLoginFailed.
  ///
  /// In en, this message translates to:
  /// **'Panel login failed — check the password.'**
  String get emberRegionhopErrorLoginFailed;

  /// No description provided for @emberRegionhopErrorLockout.
  ///
  /// In en, this message translates to:
  /// **'Too many failed logins — the panel locks for 5 minutes. Wait, then try once.'**
  String get emberRegionhopErrorLockout;

  /// No description provided for @emberRegionhopErrorBadResponse.
  ///
  /// In en, this message translates to:
  /// **'The panel answered in an unexpected way.'**
  String get emberRegionhopErrorBadResponse;

  /// No description provided for @emberRegionhopBlockNoBridge.
  ///
  /// In en, this message translates to:
  /// **'Bridge not set up for this location — paste its credentials line.'**
  String get emberRegionhopBlockNoBridge;

  /// No description provided for @emberRegionhopBlockPortMismatch.
  ///
  /// In en, this message translates to:
  /// **'Bridge credentials don\'t match the panel\'s port for this location — paste the line from the latest setup.'**
  String get emberRegionhopBlockPortMismatch;

  /// No description provided for @emberRegionhopBlockConnecting.
  ///
  /// In en, this message translates to:
  /// **'Tunnel is still connecting…'**
  String get emberRegionhopBlockConnecting;

  /// No description provided for @emberRegionhopBlockFailed.
  ///
  /// In en, this message translates to:
  /// **'Tunnel failed — Start it to try again.'**
  String get emberRegionhopBlockFailed;

  /// No description provided for @emberRegionhopBlockStopped.
  ///
  /// In en, this message translates to:
  /// **'Tunnel is stopped — Start it first.'**
  String get emberRegionhopBlockStopped;

  /// No description provided for @emberRegionhopRelayLineShape.
  ///
  /// In en, this message translates to:
  /// **'Line {line}: expected \"name port user password\".'**
  String emberRegionhopRelayLineShape(String line);

  /// No description provided for @emberRegionhopRelayLinePort.
  ///
  /// In en, this message translates to:
  /// **'Line {line}: \"{value}\" is not a port.'**
  String emberRegionhopRelayLinePort(String line, String value);

  /// No description provided for @emberRegionhopRelayLineDuplicate.
  ///
  /// In en, this message translates to:
  /// **'Line {line}: a second entry for \"{name}\" — the first entry wins; delete the duplicate.'**
  String emberRegionhopRelayLineDuplicate(String line, String name);

  /// No description provided for @warpCountryTitle.
  ///
  /// In en, this message translates to:
  /// **'Warp country'**
  String get warpCountryTitle;

  /// No description provided for @warpCountryAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto (nearest)'**
  String get warpCountryAuto;

  /// No description provided for @warpCountryFastest.
  ///
  /// In en, this message translates to:
  /// **'Fastest measured'**
  String get warpCountryFastest;

  /// No description provided for @warpCountryPinging.
  ///
  /// In en, this message translates to:
  /// **'Pinging…'**
  String get warpCountryPinging;

  /// No description provided for @warpCountryNotMeasured.
  ///
  /// In en, this message translates to:
  /// **'Not measured'**
  String get warpCountryNotMeasured;

  /// No description provided for @warpCountryDead.
  ///
  /// In en, this message translates to:
  /// **'Dead'**
  String get warpCountryDead;

  /// No description provided for @warpCountryNoIpv6.
  ///
  /// In en, this message translates to:
  /// **'This network has no IPv6 route, so NAT64 Warp exits cannot be measured or used here.'**
  String get warpCountryNoIpv6;

  /// No description provided for @warpCountryExit.
  ///
  /// In en, this message translates to:
  /// **'Exit'**
  String get warpCountryExit;

  /// No description provided for @warpCountryCustomGateway.
  ///
  /// In en, this message translates to:
  /// **'Custom gateway'**
  String get warpCountryCustomGateway;

  /// No description provided for @warpCountrySelected.
  ///
  /// In en, this message translates to:
  /// **'Selected'**
  String get warpCountrySelected;

  /// No description provided for @cloudflareTitle.
  ///
  /// In en, this message translates to:
  /// **'Cloudflare'**
  String get cloudflareTitle;

  /// No description provided for @cloudflareAccounts.
  ///
  /// In en, this message translates to:
  /// **'Accounts'**
  String get cloudflareAccounts;

  /// No description provided for @cloudflareNoAccount.
  ///
  /// In en, this message translates to:
  /// **'No account added yet.'**
  String get cloudflareNoAccount;

  /// No description provided for @cloudflareAddAccount.
  ///
  /// In en, this message translates to:
  /// **'Add account'**
  String get cloudflareAddAccount;

  /// No description provided for @cloudflareEmail.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get cloudflareEmail;

  /// No description provided for @cloudflareApiToken.
  ///
  /// In en, this message translates to:
  /// **'API token'**
  String get cloudflareApiToken;

  /// No description provided for @cloudflareAddAccountHint.
  ///
  /// In en, this message translates to:
  /// **'Enter your Cloudflare account\'s API token or Global API Key. The token is stored sealed and is never shown.'**
  String get cloudflareAddAccountHint;

  /// No description provided for @cloudflareScheme.
  ///
  /// In en, this message translates to:
  /// **'Auth scheme'**
  String get cloudflareScheme;

  /// No description provided for @cloudflareUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get cloudflareUnknown;

  /// No description provided for @cloudflareVerified.
  ///
  /// In en, this message translates to:
  /// **'Verified'**
  String get cloudflareVerified;

  /// No description provided for @cloudflareUnverified.
  ///
  /// In en, this message translates to:
  /// **'Unverified'**
  String get cloudflareUnverified;

  /// No description provided for @cloudflareRelayTitle.
  ///
  /// In en, this message translates to:
  /// **'Warp identity relay'**
  String get cloudflareRelayTitle;

  /// No description provided for @cloudflareRelayNotDeployed.
  ///
  /// In en, this message translates to:
  /// **'Relay not deployed yet.'**
  String get cloudflareRelayNotDeployed;

  /// No description provided for @cloudflareVersion.
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get cloudflareVersion;

  /// No description provided for @cloudflareDeployRelay.
  ///
  /// In en, this message translates to:
  /// **'Deploy relay'**
  String get cloudflareDeployRelay;

  /// No description provided for @cloudflareDeployers.
  ///
  /// In en, this message translates to:
  /// **'Deployers'**
  String get cloudflareDeployers;

  /// No description provided for @cloudflareNeedAccount.
  ///
  /// In en, this message translates to:
  /// **'Add an account first to deploy.'**
  String get cloudflareNeedAccount;

  /// No description provided for @cloudflareUsage.
  ///
  /// In en, this message translates to:
  /// **'Usage'**
  String get cloudflareUsage;

  /// No description provided for @cloudflareNoUsage.
  ///
  /// In en, this message translates to:
  /// **'No usage in the last 7 days.'**
  String get cloudflareNoUsage;

  /// No description provided for @cloudflareUpdateAvailable.
  ///
  /// In en, this message translates to:
  /// **'Update available'**
  String get cloudflareUpdateAvailable;

  /// No description provided for @cloudGroupReceivedConfigs.
  ///
  /// In en, this message translates to:
  /// **'Received configs'**
  String get cloudGroupReceivedConfigs;

  /// No description provided for @cloudGroupShowAll.
  ///
  /// In en, this message translates to:
  /// **'All ({count})'**
  String cloudGroupShowAll(int count);

  /// No description provided for @cloudGroupShowLess.
  ///
  /// In en, this message translates to:
  /// **'Show less'**
  String get cloudGroupShowLess;

  /// No description provided for @cloudGroupFooter.
  ///
  /// In en, this message translates to:
  /// **'Open a group to send it to V2Ray, combine it with a clean IP, or delete it. The number on each row is how many configs it holds.'**
  String get cloudGroupFooter;

  /// No description provided for @cloudGroupConfigs.
  ///
  /// In en, this message translates to:
  /// **'Configs'**
  String get cloudGroupConfigs;

  /// No description provided for @cloudGroupSpeedBoost.
  ///
  /// In en, this message translates to:
  /// **'Speed boost'**
  String get cloudGroupSpeedBoost;

  /// No description provided for @cloudGroupCombine.
  ///
  /// In en, this message translates to:
  /// **'Combine with a fixed IP'**
  String get cloudGroupCombine;

  /// No description provided for @cloudGroupCombineSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Find a clean IP and ride these configs on it'**
  String get cloudGroupCombineSubtitle;

  /// No description provided for @cloudGroupCombineFooter.
  ///
  /// In en, this message translates to:
  /// **'These configs leave through whatever address Cloudflare hands out at that moment. Combining means first finding clean IPs and then riding these same configs on them — usually several times faster. The step-by-step assistant comes with you and does the combining, testing and transferring itself.'**
  String get cloudGroupCombineFooter;

  /// No description provided for @cloudGroupConnectionPage.
  ///
  /// In en, this message translates to:
  /// **'Connection page'**
  String get cloudGroupConnectionPage;

  /// No description provided for @cloudGroupMoveToV2Ray.
  ///
  /// In en, this message translates to:
  /// **'Move {count} configs to the connection page'**
  String cloudGroupMoveToV2Ray(int count);

  /// No description provided for @cloudGroupAllOnConnectionPage.
  ///
  /// In en, this message translates to:
  /// **'All of them are on the connection page'**
  String get cloudGroupAllOnConnectionPage;

  /// No description provided for @cloudGroupSentResult.
  ///
  /// In en, this message translates to:
  /// **'{sent} sent, {already} already there'**
  String cloudGroupSentResult(int sent, int already);

  /// No description provided for @cloudGroupSentResultBad.
  ///
  /// In en, this message translates to:
  /// **'{sent} sent, {already} already there, {bad} could not be read'**
  String cloudGroupSentResultBad(int sent, int already, int bad);

  /// No description provided for @cloudGroupCopyAll.
  ///
  /// In en, this message translates to:
  /// **'Copy all'**
  String get cloudGroupCopyAll;

  /// No description provided for @cloudGroupCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get cloudGroupCopied;

  /// No description provided for @cloudGroupAndMore.
  ///
  /// In en, this message translates to:
  /// **'and {count} more configs.'**
  String cloudGroupAndMore(int count);

  /// No description provided for @cloudGroupDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete this group'**
  String get cloudGroupDelete;

  /// No description provided for @cloudGroupDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Are you sure? Tap again to delete'**
  String get cloudGroupDeleteConfirm;

  /// No description provided for @cloudGroupDeleteFooter.
  ///
  /// In en, this message translates to:
  /// **'Deleting the group only clears this list. Configs you have already moved to the connection page stay where they are.'**
  String get cloudGroupDeleteFooter;

  /// No description provided for @cloudGroupManage.
  ///
  /// In en, this message translates to:
  /// **'Manage'**
  String get cloudGroupManage;

  /// No description provided for @cfnetDoctorTitle.
  ///
  /// In en, this message translates to:
  /// **'Cloudflare Doctor'**
  String get cfnetDoctorTitle;

  /// No description provided for @cfnetDoctorSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Find where the line to Cloudflare breaks.'**
  String get cfnetDoctorSubtitle;

  /// No description provided for @cfnetDiagnosisOnly.
  ///
  /// In en, this message translates to:
  /// **'Diagnosis only — nothing here changes a connection. The strategy learning stays off.'**
  String get cfnetDiagnosisOnly;

  /// No description provided for @cfnetRunDiagnosis.
  ///
  /// In en, this message translates to:
  /// **'Run diagnosis'**
  String get cfnetRunDiagnosis;

  /// No description provided for @cfnetStop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get cfnetStop;

  /// No description provided for @cfnetVerdicts.
  ///
  /// In en, this message translates to:
  /// **'Verdicts'**
  String get cfnetVerdicts;

  /// No description provided for @cfnetEvidence.
  ///
  /// In en, this message translates to:
  /// **'Evidence'**
  String get cfnetEvidence;

  /// No description provided for @cfnetNoEvidence.
  ///
  /// In en, this message translates to:
  /// **'No evidence rows yet.'**
  String get cfnetNoEvidence;

  /// No description provided for @cfnetCopyReport.
  ///
  /// In en, this message translates to:
  /// **'Copy report'**
  String get cfnetCopyReport;

  /// No description provided for @cfnetCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied.'**
  String get cfnetCopied;

  /// No description provided for @cfnetNetwork.
  ///
  /// In en, this message translates to:
  /// **'Network'**
  String get cfnetNetwork;

  /// No description provided for @cfnetStrategiesTitle.
  ///
  /// In en, this message translates to:
  /// **'CFNet strategies'**
  String get cfnetStrategiesTitle;

  /// No description provided for @cfnetStrategiesCount.
  ///
  /// In en, this message translates to:
  /// **'{count} strategies in the catalog'**
  String cfnetStrategiesCount(Object count);

  /// No description provided for @cfnetMethodsSkipped.
  ///
  /// In en, this message translates to:
  /// **'Methods are not measured in this build — no throwaway-core measure is wired, so they report SKIPPED.'**
  String get cfnetMethodsSkipped;

  /// No description provided for @cfnetNoLearned.
  ///
  /// In en, this message translates to:
  /// **'Nothing learned on this network yet — run a diagnosis first.'**
  String get cfnetNoLearned;

  /// No description provided for @emberXraySwitchKeepsTunnelRestartsConnections.
  ///
  /// In en, this message translates to:
  /// **'Switching keeps the tunnel up, but current connections restart.'**
  String get emberXraySwitchKeepsTunnelRestartsConnections;

  /// No description provided for @ember2196PanelTitle.
  ///
  /// In en, this message translates to:
  /// **'New features (2196)'**
  String get ember2196PanelTitle;

  /// No description provided for @ember2230PanelTitle.
  ///
  /// In en, this message translates to:
  /// **'New features (2230)'**
  String get ember2230PanelTitle;

  /// No description provided for @ember2230FailClosed.
  ///
  /// In en, this message translates to:
  /// **'Fail-closed profile apply'**
  String get ember2230FailClosed;

  /// No description provided for @ember2230FailClosedSub.
  ///
  /// In en, this message translates to:
  /// **'A routing rule naming a missing exit is blocked, never sent direct'**
  String get ember2230FailClosedSub;

  /// No description provided for @ember2230ExitNeverDirect.
  ///
  /// In en, this message translates to:
  /// **'Exit never dialed direct'**
  String get ember2230ExitNeverDirect;

  /// No description provided for @ember2230ExitNeverDirectSub.
  ///
  /// In en, this message translates to:
  /// **'WARP entry first; exits that cannot chain are refused, direct ping is off'**
  String get ember2230ExitNeverDirectSub;

  /// No description provided for @ember2230DnsMode.
  ///
  /// In en, this message translates to:
  /// **'DNS interception'**
  String get ember2230DnsMode;

  /// No description provided for @ember2230DnsModeSub.
  ///
  /// In en, this message translates to:
  /// **'Auto (today), Hijack (all port-53 into the core), or Disabled'**
  String get ember2230DnsModeSub;

  /// No description provided for @ember2230StrictFetch.
  ///
  /// In en, this message translates to:
  /// **'Strict fetch policy'**
  String get ember2230StrictFetch;

  /// No description provided for @ember2230StrictFetchSub.
  ///
  /// In en, this message translates to:
  /// **'Subscription fetches run only through the tunnel, never direct'**
  String get ember2230StrictFetchSub;

  /// No description provided for @ember2233PanelTitle.
  ///
  /// In en, this message translates to:
  /// **'New features (2233)'**
  String get ember2233PanelTitle;

  /// No description provided for @ember2233Disorder.
  ///
  /// In en, this message translates to:
  /// **'Disorder TLS fragmentation'**
  String get ember2233Disorder;

  /// No description provided for @ember2233DisorderSub.
  ///
  /// In en, this message translates to:
  /// **'ClientHello segments delivered out of order via the proven desync hop'**
  String get ember2233DisorderSub;

  /// No description provided for @ember2233Resumption.
  ///
  /// In en, this message translates to:
  /// **'TLS session resumption'**
  String get ember2233Resumption;

  /// No description provided for @ember2233ResumptionSub.
  ///
  /// In en, this message translates to:
  /// **'enableSessionResumption in tlsSettings; standard TLS and QUIC honour it, uTLS awaits the upstream fix'**
  String get ember2233ResumptionSub;

  /// No description provided for @ember2233ZeroRtt.
  ///
  /// In en, this message translates to:
  /// **'VLESS 0-RTT ticket retry'**
  String get ember2233ZeroRtt;

  /// No description provided for @ember2233ZeroRttSub.
  ///
  /// In en, this message translates to:
  /// **'A 0-RTT session carrying no traffic retries once with a full handshake'**
  String get ember2233ZeroRttSub;

  /// No description provided for @ember2233FpMemory.
  ///
  /// In en, this message translates to:
  /// **'TLS fingerprint memory'**
  String get ember2233FpMemory;

  /// No description provided for @ember2233FpMemorySub.
  ///
  /// In en, this message translates to:
  /// **'Remember the fingerprint that carried traffic per profile; cycle on failure'**
  String get ember2233FpMemorySub;

  /// No description provided for @ember2234PanelTitle.
  ///
  /// In en, this message translates to:
  /// **'New features (2234)'**
  String get ember2234PanelTitle;

  /// No description provided for @ember2234StallProbe.
  ///
  /// In en, this message translates to:
  /// **'Stall-triggered switch'**
  String get ember2234StallProbe;

  /// No description provided for @ember2234StallProbeSub.
  ///
  /// In en, this message translates to:
  /// **'Probe through the tunnel every minute; two failures test the group and switch'**
  String get ember2234StallProbeSub;

  /// No description provided for @ember2234BridgeFallback.
  ///
  /// In en, this message translates to:
  /// **'Bridge traffic-proof fallback'**
  String get ember2234BridgeFallback;

  /// No description provided for @ember2234BridgeFallbackSub.
  ///
  /// In en, this message translates to:
  /// **'Connected but no traffic: try the next bridge transport automatically'**
  String get ember2234BridgeFallbackSub;

  /// No description provided for @ember2234PerNode.
  ///
  /// In en, this message translates to:
  /// **'Per-node engine bridging'**
  String get ember2234PerNode;

  /// No description provided for @ember2234PerNodeSub.
  ///
  /// In en, this message translates to:
  /// **'Sing-box-only nodes in a balancer group are bridged in automatically'**
  String get ember2234PerNodeSub;

  /// No description provided for @ember2234HotSwap.
  ///
  /// In en, this message translates to:
  /// **'Hot-swap outbounds'**
  String get ember2234HotSwap;

  /// No description provided for @ember2234HotSwapSub.
  ///
  /// In en, this message translates to:
  /// **'Subscription refresh replaces the live session exits without dropping the tunnel'**
  String get ember2234HotSwapSub;

  /// No description provided for @ember2235PanelTitle.
  ///
  /// In en, this message translates to:
  /// **'New features (2235)'**
  String get ember2235PanelTitle;

  /// No description provided for @ember2235MultiPort.
  ///
  /// In en, this message translates to:
  /// **'Multi-port loss scanner'**
  String get ember2235MultiPort;

  /// No description provided for @ember2235MultiPortSub.
  ///
  /// In en, this message translates to:
  /// **'WARP scan crosses 6 ports and ranks by packet loss, not latency alone'**
  String get ember2235MultiPortSub;

  /// No description provided for @ember2235PacketSize.
  ///
  /// In en, this message translates to:
  /// **'Packet-size discovery'**
  String get ember2235PacketSize;

  /// No description provided for @ember2235PacketSizeSub.
  ///
  /// In en, this message translates to:
  /// **'Find the largest datagram the path carries and the MTU it suggests'**
  String get ember2235PacketSizeSub;

  /// No description provided for @ember2235Loss.
  ///
  /// In en, this message translates to:
  /// **'loss {percent}%'**
  String ember2235Loss(Object percent);

  /// No description provided for @ember2235Discover.
  ///
  /// In en, this message translates to:
  /// **'Discover packet sizes'**
  String get ember2235Discover;

  /// No description provided for @ember2235Discovering.
  ///
  /// In en, this message translates to:
  /// **'Probing packet sizes...'**
  String get ember2235Discovering;

  /// No description provided for @ember2235PacketResult.
  ///
  /// In en, this message translates to:
  /// **'Largest carried {largest} bytes; suggested MTU {mtu}. Dropped: {dropped}'**
  String ember2235PacketResult(Object dropped, Object largest, Object mtu);

  /// No description provided for @ember2235ApplyMtu.
  ///
  /// In en, this message translates to:
  /// **'Apply MTU {mtu}'**
  String ember2235ApplyMtu(Object mtu);

  /// No description provided for @ember2196ImportQuarantine.
  ///
  /// In en, this message translates to:
  /// **'Quarantine unsupported import items'**
  String get ember2196ImportQuarantine;

  /// No description provided for @ember2196ImportQuarantineSub.
  ///
  /// In en, this message translates to:
  /// **'Bad subscription items are set aside with a visible warning instead of failing or vanishing'**
  String get ember2196ImportQuarantineSub;

  /// No description provided for @ember2196ImportQuarantinePage.
  ///
  /// In en, this message translates to:
  /// **'Import warnings'**
  String get ember2196ImportQuarantinePage;

  /// No description provided for @ember2196ImportQuarantinePageSub.
  ///
  /// In en, this message translates to:
  /// **'What the last refreshes set aside, and why'**
  String get ember2196ImportQuarantinePageSub;

  /// No description provided for @ember2196UsageRanking.
  ///
  /// In en, this message translates to:
  /// **'Usage ranking'**
  String get ember2196UsageRanking;

  /// No description provided for @ember2196UsageRankingSub.
  ///
  /// In en, this message translates to:
  /// **'Nodes ranked by traffic totals (app/domain use is never recorded)'**
  String get ember2196UsageRankingSub;

  /// No description provided for @ember2196UsageRankingPage.
  ///
  /// In en, this message translates to:
  /// **'Open usage ranking'**
  String get ember2196UsageRankingPage;

  /// No description provided for @ember2196UsageRankingPageSub.
  ///
  /// In en, this message translates to:
  /// **'Day, week, month and all-time node totals with share'**
  String get ember2196UsageRankingPageSub;

  /// No description provided for @ember2196StreamingDelay.
  ///
  /// In en, this message translates to:
  /// **'Streaming delay results'**
  String get ember2196StreamingDelay;

  /// No description provided for @ember2196StreamingDelaySub.
  ///
  /// In en, this message translates to:
  /// **'Ping results appear row by row as they arrive in large groups'**
  String get ember2196StreamingDelaySub;

  /// No description provided for @ember2196ProtectEdits.
  ///
  /// In en, this message translates to:
  /// **'Protect local edits'**
  String get ember2196ProtectEdits;

  /// No description provided for @ember2196ProtectEditsSub.
  ///
  /// In en, this message translates to:
  /// **'Subscription updates never overwrite configs you edited locally'**
  String get ember2196ProtectEditsSub;

  /// No description provided for @ember2196OutboundQuality.
  ///
  /// In en, this message translates to:
  /// **'Outbound quality dashboard'**
  String get ember2196OutboundQuality;

  /// No description provided for @ember2196OutboundQualitySub.
  ///
  /// In en, this message translates to:
  /// **'Per-node success rate, delay and jitter from test history'**
  String get ember2196OutboundQualitySub;

  /// No description provided for @ember2196OutboundQualityPage.
  ///
  /// In en, this message translates to:
  /// **'Open quality dashboard'**
  String get ember2196OutboundQualityPage;

  /// No description provided for @ember2196OutboundQualityPageSub.
  ///
  /// In en, this message translates to:
  /// **'Best nodes first, from recorded delay tests'**
  String get ember2196OutboundQualityPageSub;

  /// No description provided for @ember2196ResolverPool.
  ///
  /// In en, this message translates to:
  /// **'Smart DNS-tunnel resolver pool'**
  String get ember2196ResolverPool;

  /// No description provided for @ember2196ResolverPoolSub.
  ///
  /// In en, this message translates to:
  /// **'DNSTT picks the best-scored resolver from your pool (DNSTT settings)'**
  String get ember2196ResolverPoolSub;

  /// No description provided for @ember2196ResolverPoolField.
  ///
  /// In en, this message translates to:
  /// **'Resolver pool (comma-separated)'**
  String get ember2196ResolverPoolField;

  /// No description provided for @ember2196ResolverPoolHint.
  ///
  /// In en, this message translates to:
  /// **'Extra resolvers, same transport as above'**
  String get ember2196ResolverPoolHint;

  /// No description provided for @ember2196GrpcPath.
  ///
  /// In en, this message translates to:
  /// **'Preserve custom gRPC paths'**
  String get ember2196GrpcPath;

  /// No description provided for @ember2196GrpcPathSub.
  ///
  /// In en, this message translates to:
  /// **'Xray-style /service/stream paths from links are honoured'**
  String get ember2196GrpcPathSub;

  /// No description provided for @ember2196RoutingHash.
  ///
  /// In en, this message translates to:
  /// **'Routing-data hash check'**
  String get ember2196RoutingHash;

  /// No description provided for @ember2196RoutingHashSub.
  ///
  /// In en, this message translates to:
  /// **'Geo files are verified by SHA-256; unchanged files are not rewritten'**
  String get ember2196RoutingHashSub;

  /// No description provided for @ember2196RoutingHashUpToDate.
  ///
  /// In en, this message translates to:
  /// **'Routing data is already up to date'**
  String get ember2196RoutingHashUpToDate;

  /// No description provided for @ember2196RoutingHashUpdated.
  ///
  /// In en, this message translates to:
  /// **'Routing data was updated'**
  String get ember2196RoutingHashUpdated;

  /// No description provided for @ember2196WindowDay.
  ///
  /// In en, this message translates to:
  /// **'Day'**
  String get ember2196WindowDay;

  /// No description provided for @ember2196WindowWeek.
  ///
  /// In en, this message translates to:
  /// **'Week'**
  String get ember2196WindowWeek;

  /// No description provided for @ember2196WindowMonth.
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get ember2196WindowMonth;

  /// No description provided for @ember2196WindowAllTime.
  ///
  /// In en, this message translates to:
  /// **'All time'**
  String get ember2196WindowAllTime;

  /// No description provided for @ember2196NoUsageYet.
  ///
  /// In en, this message translates to:
  /// **'No traffic recorded yet — connect through a node and its totals will rank here.'**
  String get ember2196NoUsageYet;

  /// No description provided for @ember2196NoUsageInWindow.
  ///
  /// In en, this message translates to:
  /// **'No traffic recorded in this window. Bounded windows need Traffic history on.'**
  String get ember2196NoUsageInWindow;

  /// No description provided for @ember2196NoQualityYet.
  ///
  /// In en, this message translates to:
  /// **'No delay tests recorded yet — ping a group and its quality will rank here.'**
  String get ember2196NoQualityYet;

  /// No description provided for @ember2196QualityLine.
  ///
  /// In en, this message translates to:
  /// **'{tests} tests · mean {mean} ms · best {best} · worst {worst} · jitter {jitter}'**
  String ember2196QualityLine(
    String tests,
    String mean,
    String best,
    String worst,
    String jitter,
  );

  /// No description provided for @ember2196NothingSetAside.
  ///
  /// In en, this message translates to:
  /// **'Nothing has been set aside. Unsupported or damaged items from a refresh will be listed here.'**
  String get ember2196NothingSetAside;

  /// No description provided for @ember2196Subscription.
  ///
  /// In en, this message translates to:
  /// **'Subscription'**
  String get ember2196Subscription;

  /// No description provided for @emberShellConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting…'**
  String get emberShellConnecting;

  /// No description provided for @emberShellProtected.
  ///
  /// In en, this message translates to:
  /// **'PROTECTED'**
  String get emberShellProtected;

  /// No description provided for @emberShellNotProven.
  ///
  /// In en, this message translates to:
  /// **'NOT PROVEN'**
  String get emberShellNotProven;

  /// No description provided for @emberShellTunnelUpNotProven.
  ///
  /// In en, this message translates to:
  /// **'Tunnel up — traffic not proven'**
  String get emberShellTunnelUpNotProven;

  /// No description provided for @emberShellLocation.
  ///
  /// In en, this message translates to:
  /// **'LOCATION'**
  String get emberShellLocation;

  /// No description provided for @emberShellUp.
  ///
  /// In en, this message translates to:
  /// **'UP'**
  String get emberShellUp;

  /// No description provided for @emberShellDown.
  ///
  /// In en, this message translates to:
  /// **'DOWN'**
  String get emberShellDown;

  /// No description provided for @emberShellServers.
  ///
  /// In en, this message translates to:
  /// **'SERVERS'**
  String get emberShellServers;

  /// No description provided for @emberShellProfile.
  ///
  /// In en, this message translates to:
  /// **'PROFILE'**
  String get emberShellProfile;

  /// No description provided for @emberBatteryReportMeasuredOf.
  ///
  /// In en, this message translates to:
  /// **'Measured in {measured} of {sessions} sessions'**
  String emberBatteryReportMeasuredOf(String measured, String sessions);

  /// No description provided for @emberBatteryReportChargingExcluded.
  ///
  /// In en, this message translates to:
  /// **'{count} charging session(s) excluded from drain'**
  String emberBatteryReportChargingExcluded(String count);

  /// No description provided for @emberBatteryReportIncompleteSessions.
  ///
  /// In en, this message translates to:
  /// **'{count} incomplete session(s) (app stopped)'**
  String emberBatteryReportIncompleteSessions(String count);

  /// No description provided for @emberBatteryReportLastSession.
  ///
  /// In en, this message translates to:
  /// **'Last session {date}'**
  String emberBatteryReportLastSession(String date);

  /// No description provided for @emberBatteryReportRateNeedsMore.
  ///
  /// In en, this message translates to:
  /// **'Per-hour rate appears after 30 min of measured sessions'**
  String get emberBatteryReportRateNeedsMore;

  /// No description provided for @emberBatteryReportHistoryWindow.
  ///
  /// In en, this message translates to:
  /// **'History keeps the last 90 days (up to 200 sessions).'**
  String get emberBatteryReportHistoryWindow;

  /// No description provided for @emberProfileRowMoreActions.
  ///
  /// In en, this message translates to:
  /// **'More actions for {name}'**
  String emberProfileRowMoreActions(String name);

  /// No description provided for @emberStageStartingCore.
  ///
  /// In en, this message translates to:
  /// **'Starting the core…'**
  String get emberStageStartingCore;

  /// No description provided for @emberStageFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get emberStageFailed;

  /// No description provided for @emberStageVerifyingTunnel.
  ///
  /// In en, this message translates to:
  /// **'Verifying the tunnel…'**
  String get emberStageVerifyingTunnel;

  /// No description provided for @emberStageReconnecting.
  ///
  /// In en, this message translates to:
  /// **'Reconnecting…'**
  String get emberStageReconnecting;

  /// No description provided for @emberStageOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get emberStageOff;

  /// No description provided for @emberStageStartingEngine.
  ///
  /// In en, this message translates to:
  /// **'Starting the engine'**
  String get emberStageStartingEngine;

  /// No description provided for @emberStageIdentity.
  ///
  /// In en, this message translates to:
  /// **'Identity'**
  String get emberStageIdentity;

  /// No description provided for @emberStageCheckingPreviousServer.
  ///
  /// In en, this message translates to:
  /// **'Checking the previous server'**
  String get emberStageCheckingPreviousServer;

  /// No description provided for @emberStageScanningForServer.
  ///
  /// In en, this message translates to:
  /// **'Scanning for a server'**
  String get emberStageScanningForServer;

  /// No description provided for @emberStageServerSelected.
  ///
  /// In en, this message translates to:
  /// **'Server selected'**
  String get emberStageServerSelected;

  /// No description provided for @emberStageHandshake.
  ///
  /// In en, this message translates to:
  /// **'Handshake'**
  String get emberStageHandshake;

  /// No description provided for @emberStageEstablishingTunnel.
  ///
  /// In en, this message translates to:
  /// **'Establishing the tunnel'**
  String get emberStageEstablishingTunnel;

  /// No description provided for @emberStageValidatingDataFlow.
  ///
  /// In en, this message translates to:
  /// **'Validating data flow'**
  String get emberStageValidatingDataFlow;

  /// No description provided for @emberStageDroppedReconnecting.
  ///
  /// In en, this message translates to:
  /// **'Dropped — reconnecting'**
  String get emberStageDroppedReconnecting;

  /// No description provided for @emberStageStopped.
  ///
  /// In en, this message translates to:
  /// **'Stopped'**
  String get emberStageStopped;

  /// No description provided for @emberStageEngineCrashed.
  ///
  /// In en, this message translates to:
  /// **'Engine crashed'**
  String get emberStageEngineCrashed;

  /// No description provided for @emberStageEngineExited.
  ///
  /// In en, this message translates to:
  /// **'Engine exited (code {code})'**
  String emberStageEngineExited(String code);

  /// No description provided for @emberSettingsAutomaticRefresh.
  ///
  /// In en, this message translates to:
  /// **'Automatic refresh'**
  String get emberSettingsAutomaticRefresh;

  /// No description provided for @emberSettingsAutomaticRefreshSub.
  ///
  /// In en, this message translates to:
  /// **'Master switch: periodically refresh subscriptions (and URnetwork accounts) while the app is open; missed refreshes catch up when you return. Off means nothing refreshes on its own.'**
  String get emberSettingsAutomaticRefreshSub;

  /// No description provided for @emberSettingsSubPipeline.
  ///
  /// In en, this message translates to:
  /// **'Subscription update pipeline'**
  String get emberSettingsSubPipeline;

  /// No description provided for @emberSettingsSubPipelineSub.
  ///
  /// In en, this message translates to:
  /// **'After each refresh: test the new configs, delete the dead ones, sort by delay, and drop duplicate copies.'**
  String get emberSettingsSubPipelineSub;

  /// No description provided for @emberImportFromLinkTitle.
  ///
  /// In en, this message translates to:
  /// **'Import from link?'**
  String get emberImportFromLinkTitle;

  /// No description provided for @emberImportFromLinkMessage.
  ///
  /// In en, this message translates to:
  /// **'Another app sent Ember a {scheme} link{hostPart}{countPart}. Import it? Nothing connects automatically.'**
  String emberImportFromLinkMessage(
    String scheme,
    String hostPart,
    String countPart,
  );

  /// No description provided for @emberImportLinkHostPart.
  ///
  /// In en, this message translates to:
  /// **' for {host}'**
  String emberImportLinkHostPart(String host);

  /// No description provided for @emberImportLinkCountPart.
  ///
  /// In en, this message translates to:
  /// **' ({count} profile(s))'**
  String emberImportLinkCountPart(String count);

  /// No description provided for @emberImportThisFileTitle.
  ///
  /// In en, this message translates to:
  /// **'Import this file?'**
  String get emberImportThisFileTitle;

  /// No description provided for @emberImportThisFileMessage.
  ///
  /// In en, this message translates to:
  /// **'Another app sent Ember \"{name}\". Import it? Nothing connects automatically.'**
  String emberImportThisFileMessage(String name);

  /// No description provided for @emberImportInsecureWarning.
  ///
  /// In en, this message translates to:
  /// **'{count} imported config(s) disable TLS certificate verification (allowInsecure) — anyone on the path could impersonate those servers.'**
  String emberImportInsecureWarning(String count);

  /// No description provided for @emberServersDirectScan.
  ///
  /// In en, this message translates to:
  /// **'Direct scan'**
  String get emberServersDirectScan;

  /// No description provided for @emberProbeExposureWarning.
  ///
  /// In en, this message translates to:
  /// **'This scan connects directly, outside the tunnel: your network can see the server addresses and names being tested.'**
  String get emberProbeExposureWarning;

  /// No description provided for @emberAccountsBalancerReserves.
  ///
  /// In en, this message translates to:
  /// **'Balancer reserves'**
  String get emberAccountsBalancerReserves;

  /// No description provided for @emberAccountsBalancerReservesSub.
  ///
  /// In en, this message translates to:
  /// **'Held back from the pool. A reserve takes over when a member is quarantined after repeated failures. At least 2 configs stay in the pool.'**
  String get emberAccountsBalancerReservesSub;

  /// No description provided for @emberAccountsReservesNone.
  ///
  /// In en, this message translates to:
  /// **'Reserves: none held back'**
  String get emberAccountsReservesNone;

  /// No description provided for @emberAccountsReservesHeldBack.
  ///
  /// In en, this message translates to:
  /// **'Reserves: {count} held back'**
  String emberAccountsReservesHeldBack(String count);

  /// No description provided for @emberAccountsPickReserves.
  ///
  /// In en, this message translates to:
  /// **'Pick reserves'**
  String get emberAccountsPickReserves;

  /// No description provided for @emberRegionhopLocationWord.
  ///
  /// In en, this message translates to:
  /// **'LOCATION'**
  String get emberRegionhopLocationWord;

  /// No description provided for @emberRegionhopLocationsWord.
  ///
  /// In en, this message translates to:
  /// **'LOCATIONS'**
  String get emberRegionhopLocationsWord;

  /// No description provided for @emberSettingsRulesetImportGate.
  ///
  /// In en, this message translates to:
  /// **'Rule-set import'**
  String get emberSettingsRulesetImportGate;

  /// No description provided for @emberSettingsRulesetImportGateSub.
  ///
  /// In en, this message translates to:
  /// **'Show the row that imports a remote rule-set from a URL.'**
  String get emberSettingsRulesetImportGateSub;

  /// No description provided for @emberSettingsEffectiveJsonGate.
  ///
  /// In en, this message translates to:
  /// **'Effective JSON'**
  String get emberSettingsEffectiveJsonGate;

  /// No description provided for @emberSettingsEffectiveJsonGateSub.
  ///
  /// In en, this message translates to:
  /// **'Show the Effective JSON row in a profile\'s diagnostics — what the core actually runs for it.'**
  String get emberSettingsEffectiveJsonGateSub;

  /// No description provided for @emberDailyDetailedLogWarning.
  ///
  /// In en, this message translates to:
  /// **'While it runs, the core log records connection destinations. Clear the logs after sending the report if you do not want them kept.'**
  String get emberDailyDetailedLogWarning;

  /// No description provided for @arenaPreparation.
  ///
  /// In en, this message translates to:
  /// **'Preparation'**
  String get arenaPreparation;

  /// No description provided for @arenaWillInstall.
  ///
  /// In en, this message translates to:
  /// **'For this race, the race will install:'**
  String get arenaWillInstall;

  /// No description provided for @arenaWillUpdate.
  ///
  /// In en, this message translates to:
  /// **'For this race, the race will update:'**
  String get arenaWillUpdate;

  /// No description provided for @arenaAndUpdate.
  ///
  /// In en, this message translates to:
  /// **'And update:'**
  String get arenaAndUpdate;

  /// No description provided for @arenaInstallSuffix.
  ///
  /// In en, this message translates to:
  /// **'{name} — Install'**
  String arenaInstallSuffix(String name);

  /// No description provided for @arenaUpdateSuffix.
  ///
  /// In en, this message translates to:
  /// **'{name} — Update'**
  String arenaUpdateSuffix(String name);

  /// No description provided for @arenaPrepNote.
  ///
  /// In en, this message translates to:
  /// **'Everything goes on your own Cloudflare account. A panel that fails to install sits out and the others go on.'**
  String get arenaPrepNote;

  /// No description provided for @arenaPrepareAndStart.
  ///
  /// In en, this message translates to:
  /// **'Prepare and start'**
  String get arenaPrepareAndStart;

  /// No description provided for @arenaPanelRace.
  ///
  /// In en, this message translates to:
  /// **'Panel race'**
  String get arenaPanelRace;

  /// No description provided for @arenaPanelRaceSub.
  ///
  /// In en, this message translates to:
  /// **'Every panel on one clean IP — the best one wins.'**
  String get arenaPanelRaceSub;

  /// No description provided for @arenaIntro.
  ///
  /// In en, this message translates to:
  /// **'Every installed panel, one clean IP, measured for real. The race compares panels — not the addresses each one hands out — and the best one wins.'**
  String get arenaIntro;

  /// No description provided for @arenaLastWinner.
  ///
  /// In en, this message translates to:
  /// **'Last winner: {name}'**
  String arenaLastWinner(String name);

  /// No description provided for @arenaFullRace.
  ///
  /// In en, this message translates to:
  /// **'Full race: adds speed and stability rounds.'**
  String get arenaFullRace;

  /// No description provided for @arenaQuickRace.
  ///
  /// In en, this message translates to:
  /// **'Quick race: qualify, latency and reach.'**
  String get arenaQuickRace;

  /// No description provided for @arenaRunRace.
  ///
  /// In en, this message translates to:
  /// **'Run the race'**
  String get arenaRunRace;

  /// No description provided for @arenaLanes.
  ///
  /// In en, this message translates to:
  /// **'Lanes'**
  String get arenaLanes;

  /// No description provided for @arenaWinnerSuffix.
  ///
  /// In en, this message translates to:
  /// **'{name} — Winner'**
  String arenaWinnerSuffix(String name);

  /// No description provided for @arenaRedeployed.
  ///
  /// In en, this message translates to:
  /// **'Redeployed — run the race again.'**
  String get arenaRedeployed;

  /// No description provided for @arenaRedeploying.
  ///
  /// In en, this message translates to:
  /// **'Redeploying…'**
  String get arenaRedeploying;

  /// No description provided for @arenaRedeploy.
  ///
  /// In en, this message translates to:
  /// **'Redeploy {name}'**
  String arenaRedeploy(String name);

  /// No description provided for @arenaResults.
  ///
  /// In en, this message translates to:
  /// **'Results'**
  String get arenaResults;

  /// No description provided for @arenaRacedOnCleanIp.
  ///
  /// In en, this message translates to:
  /// **'Raced on one clean IP: {ip}'**
  String arenaRacedOnCleanIp(String ip);

  /// No description provided for @arenaNoCleanIp.
  ///
  /// In en, this message translates to:
  /// **'No clean IP held steady; each panel raced on its own address.'**
  String get arenaNoCleanIp;

  /// No description provided for @arenaBestPanel.
  ///
  /// In en, this message translates to:
  /// **'Best panel: {name}'**
  String arenaBestPanel(String name);

  /// No description provided for @arenaScore.
  ///
  /// In en, this message translates to:
  /// **'Score {score} / 100'**
  String arenaScore(String score);

  /// No description provided for @arenaMedianSuffix.
  ///
  /// In en, this message translates to:
  /// **' · median {ms}ms'**
  String arenaMedianSuffix(String ms);

  /// No description provided for @arenaCopyWinnerConfig.
  ///
  /// In en, this message translates to:
  /// **'Copy winner config'**
  String get arenaCopyWinnerConfig;

  /// No description provided for @arenaSaveWinnerConnect.
  ///
  /// In en, this message translates to:
  /// **'Save winner & connect'**
  String get arenaSaveWinnerConnect;

  /// No description provided for @arenaSavedConnected.
  ///
  /// In en, this message translates to:
  /// **'Saved & connected'**
  String get arenaSavedConnected;

  /// No description provided for @arenaCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get arenaCopied;

  /// No description provided for @arenaNoWinner.
  ///
  /// In en, this message translates to:
  /// **'No winner — no panel finished the race.'**
  String get arenaNoWinner;

  /// No description provided for @arenaPhaseIdle.
  ///
  /// In en, this message translates to:
  /// **'Idle'**
  String get arenaPhaseIdle;

  /// No description provided for @arenaPhasePreparing.
  ///
  /// In en, this message translates to:
  /// **'Preparing'**
  String get arenaPhasePreparing;

  /// No description provided for @arenaPhaseGettingConfigs.
  ///
  /// In en, this message translates to:
  /// **'Getting configs'**
  String get arenaPhaseGettingConfigs;

  /// No description provided for @arenaPhaseCleanIp.
  ///
  /// In en, this message translates to:
  /// **'Clean IP'**
  String get arenaPhaseCleanIp;

  /// No description provided for @arenaPhaseQualifying.
  ///
  /// In en, this message translates to:
  /// **'Qualifying'**
  String get arenaPhaseQualifying;

  /// No description provided for @arenaPhaseLatency.
  ///
  /// In en, this message translates to:
  /// **'Latency'**
  String get arenaPhaseLatency;

  /// No description provided for @arenaPhaseReach.
  ///
  /// In en, this message translates to:
  /// **'Reach'**
  String get arenaPhaseReach;

  /// No description provided for @arenaPhaseSpeed.
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get arenaPhaseSpeed;

  /// No description provided for @arenaPhaseStability.
  ///
  /// In en, this message translates to:
  /// **'Stability'**
  String get arenaPhaseStability;

  /// No description provided for @arenaPhaseDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get arenaPhaseDone;

  /// No description provided for @arenaLaneWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting'**
  String get arenaLaneWaiting;

  /// No description provided for @arenaLaneInstalling.
  ///
  /// In en, this message translates to:
  /// **'Installing'**
  String get arenaLaneInstalling;

  /// No description provided for @arenaLaneReady.
  ///
  /// In en, this message translates to:
  /// **'Ready'**
  String get arenaLaneReady;

  /// No description provided for @arenaLaneRacing.
  ///
  /// In en, this message translates to:
  /// **'Racing'**
  String get arenaLaneRacing;

  /// No description provided for @arenaLaneOut.
  ///
  /// In en, this message translates to:
  /// **'Out'**
  String get arenaLaneOut;

  /// No description provided for @arenaLaneFinished.
  ///
  /// In en, this message translates to:
  /// **'Finished'**
  String get arenaLaneFinished;

  /// No description provided for @arenaErrorNoAccount.
  ///
  /// In en, this message translates to:
  /// **'No Cloudflare account — add one on the Cloudflare page first.'**
  String get arenaErrorNoAccount;

  /// No description provided for @arenaErrorNotStarted.
  ///
  /// In en, this message translates to:
  /// **'The race did not start.'**
  String get arenaErrorNotStarted;

  /// No description provided for @arenaErrorNoResult.
  ///
  /// In en, this message translates to:
  /// **'The race ended with no result — no panel produced a result.'**
  String get arenaErrorNoResult;

  /// No description provided for @arenaErrorFailed.
  ///
  /// In en, this message translates to:
  /// **'The race failed: {error}'**
  String arenaErrorFailed(String error);

  /// No description provided for @arenaErrorNoInstaller.
  ///
  /// In en, this message translates to:
  /// **'No installer for {code}.'**
  String arenaErrorNoInstaller(String code);

  /// No description provided for @arenaErrorFetchConfigs.
  ///
  /// In en, this message translates to:
  /// **'Could not fetch configs.'**
  String get arenaErrorFetchConfigs;

  /// No description provided for @emberSettingsUnencryptedRuleset.
  ///
  /// In en, this message translates to:
  /// **'Unencrypted rule-set'**
  String get emberSettingsUnencryptedRuleset;

  /// No description provided for @emberSettingsThisRulesetAddressUses.
  ///
  /// In en, this message translates to:
  /// **'This rule-set address uses plain http, not https. Anyone on the network path could replace the routing rules it returns. Import it only if you trust this network.'**
  String get emberSettingsThisRulesetAddressUses;

  /// No description provided for @emberA11yRefreshLogs.
  ///
  /// In en, this message translates to:
  /// **'Refresh logs'**
  String get emberA11yRefreshLogs;

  /// No description provided for @emberA11yBusy.
  ///
  /// In en, this message translates to:
  /// **'busy, please wait'**
  String get emberA11yBusy;

  /// No description provided for @emberA11yDecreaseCount.
  ///
  /// In en, this message translates to:
  /// **'Decrease count'**
  String get emberA11yDecreaseCount;

  /// No description provided for @emberA11yIncreaseCount.
  ///
  /// In en, this message translates to:
  /// **'Increase count'**
  String get emberA11yIncreaseCount;

  /// No description provided for @emberProfileRowSelectMultiple.
  ///
  /// In en, this message translates to:
  /// **'Select multiple'**
  String get emberProfileRowSelectMultiple;

  /// No description provided for @emberSettingsTrustTunnelEngine.
  ///
  /// In en, this message translates to:
  /// **'TrustTunnel engine'**
  String get emberSettingsTrustTunnelEngine;

  /// No description provided for @emberSettingsServesTrustTunnelProfilesThrough.
  ///
  /// In en, this message translates to:
  /// **'Serves TrustTunnel (tt://) profiles through the bundled TrustTunnel engine (HTTP/2 and HTTP/3). Off: a TrustTunnel profile will not connect.'**
  String get emberSettingsServesTrustTunnelProfilesThrough;

  /// No description provided for @emberSettingsConcordEngine.
  ///
  /// In en, this message translates to:
  /// **'Concord engine'**
  String get emberSettingsConcordEngine;

  /// No description provided for @emberSettingsDialV2rayProfilesThrough.
  ///
  /// In en, this message translates to:
  /// **'On by default. Dial V2Ray profiles through the Concord Rust core (concord-net) instead of the Xray core. Profiles it cannot express keep their normal engine. If Concord cannot start or carry traffic, the session falls back to the normal engine and says so. Off: profiles use their normal engine.'**
  String get emberSettingsDialV2rayProfilesThrough;

  /// No description provided for @emberSettingsDoqQuicDirect.
  ///
  /// In en, this message translates to:
  /// **'DoQ (QUIC, direct)'**
  String get emberSettingsDoqQuicDirect;

  /// No description provided for @emberSettingsTcpPort53.
  ///
  /// In en, this message translates to:
  /// **'TCP (port 53)'**
  String get emberSettingsTcpPort53;

  /// No description provided for @emberLeakTestPageLeaks.
  ///
  /// In en, this message translates to:
  /// **'LEAKS'**
  String get emberLeakTestPageLeaks;

  /// No description provided for @emberLeakTestPageProven.
  ///
  /// In en, this message translates to:
  /// **'PROVEN'**
  String get emberLeakTestPageProven;

  /// No description provided for @busyRefreshing.
  ///
  /// In en, this message translates to:
  /// **'Refreshing…'**
  String get busyRefreshing;

  /// No description provided for @busyRunning.
  ///
  /// In en, this message translates to:
  /// **'Running…'**
  String get busyRunning;

  /// No description provided for @busyRemoving.
  ///
  /// In en, this message translates to:
  /// **'Removing…'**
  String get busyRemoving;

  /// No description provided for @busyRestoring.
  ///
  /// In en, this message translates to:
  /// **'Restoring…'**
  String get busyRestoring;

  /// No description provided for @busyScanning.
  ///
  /// In en, this message translates to:
  /// **'Scanning…'**
  String get busyScanning;

  /// No description provided for @busyImporting.
  ///
  /// In en, this message translates to:
  /// **'Importing…'**
  String get busyImporting;

  /// No description provided for @busyOpening.
  ///
  /// In en, this message translates to:
  /// **'Opening…'**
  String get busyOpening;

  /// No description provided for @busyStarting.
  ///
  /// In en, this message translates to:
  /// **'Starting…'**
  String get busyStarting;

  /// No description provided for @busyRenewing.
  ///
  /// In en, this message translates to:
  /// **'Renewing…'**
  String get busyRenewing;

  /// No description provided for @busyResetting.
  ///
  /// In en, this message translates to:
  /// **'Resetting…'**
  String get busyResetting;

  /// No description provided for @busyReadingCaps.
  ///
  /// In en, this message translates to:
  /// **'READING…'**
  String get busyReadingCaps;

  /// No description provided for @busyRunningCaps.
  ///
  /// In en, this message translates to:
  /// **'RUNNING…'**
  String get busyRunningCaps;

  /// No description provided for @cloudflareGetConfigs.
  ///
  /// In en, this message translates to:
  /// **'Get configs'**
  String get cloudflareGetConfigs;

  /// No description provided for @cloudflareGettingConfigs.
  ///
  /// In en, this message translates to:
  /// **'Getting the configs…'**
  String get cloudflareGettingConfigs;

  /// No description provided for @profileShadowTlsUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This ShadowTLS plugin cannot be fronted (unsupported version) — the profile connects without it.'**
  String get profileShadowTlsUnsupported;

  /// No description provided for @profileShadowTlsNoHost.
  ///
  /// In en, this message translates to:
  /// **'This ShadowTLS plugin has no host= value — it cannot be fronted until one is set.'**
  String get profileShadowTlsNoHost;

  /// No description provided for @profileShadowTlsNoPassword.
  ///
  /// In en, this message translates to:
  /// **'This ShadowTLS v{version} plugin has no password= value — it cannot be fronted until one is set.'**
  String profileShadowTlsNoPassword(String version);

  /// No description provided for @profileShadowTlsFrontOn.
  ///
  /// In en, this message translates to:
  /// **'ShadowTLS v{version} front (host {host}) — applied by the sing-box engine while ShadowTLS fronting is on in Settings. TCP only.'**
  String profileShadowTlsFrontOn(String version, String host);

  /// No description provided for @profileShadowTlsFrontOff.
  ///
  /// In en, this message translates to:
  /// **'ShadowTLS v{version} front (host {host}) — NOT applied while ShadowTLS fronting is off in Settings; the profile connects without it.'**
  String profileShadowTlsFrontOff(String version, String host);

  /// No description provided for @profileEchConfigListBase64.
  ///
  /// In en, this message translates to:
  /// **'ECH config list (base64)'**
  String get profileEchConfigListBase64;

  /// No description provided for @profileSkipCertVerification.
  ///
  /// In en, this message translates to:
  /// **'Skip certificate verification (insecure)'**
  String get profileSkipCertVerification;

  /// No description provided for @profileNotAppliedByEngine.
  ///
  /// In en, this message translates to:
  /// **'Not applied by the engine: {fields}.'**
  String profileNotAppliedByEngine(String fields);

  /// No description provided for @profileNaiveUnapplied.
  ///
  /// In en, this message translates to:
  /// **'Link parameters the engine cannot apply: {fields}. They are kept and shared, but the session runs without them.'**
  String profileNaiveUnapplied(String fields);

  /// No description provided for @profileTrustTunnelSni.
  ///
  /// In en, this message translates to:
  /// **'SNI (server name)'**
  String get profileTrustTunnelSni;

  /// No description provided for @profileTrustTunnelAntiDpi.
  ///
  /// In en, this message translates to:
  /// **'Anti-DPI (TLS fragment)'**
  String get profileTrustTunnelAntiDpi;

  /// No description provided for @profileTrustTunnelAntiDpiHttp3.
  ///
  /// In en, this message translates to:
  /// **'Anti-DPI fragmentation does not apply to HTTP/3 (QUIC has no TLS records to fragment).'**
  String get profileTrustTunnelAntiDpiHttp3;

  /// No description provided for @profileTrustTunnelServedNote.
  ///
  /// In en, this message translates to:
  /// **'Served by the TrustTunnel engine while its switch is on in Settings. Leave SNI empty to use the server address.'**
  String get profileTrustTunnelServedNote;

  /// No description provided for @profileTrustTunnelProbeNote.
  ///
  /// In en, this message translates to:
  /// **'The TrustTunnel engine runs one connectivity probe through the server when a session starts (its monitoring cannot be switched off; the periodic repeat is silenced).'**
  String get profileTrustTunnelProbeNote;

  /// No description provided for @aetherEchInvalid.
  ///
  /// In en, this message translates to:
  /// **'Use empty (default), auto, or a base64 ECH config.'**
  String get aetherEchInvalid;

  /// No description provided for @aetherMasqueSniBody.
  ///
  /// In en, this message translates to:
  /// **'Empty lets the app test the known candidates and use the fastest that answers on this network. A hostname you set is tested first.'**
  String get aetherMasqueSniBody;

  /// No description provided for @aetherTestedAutomatically.
  ///
  /// In en, this message translates to:
  /// **'Tested automatically'**
  String get aetherTestedAutomatically;

  /// No description provided for @cloudflareNoConfigsCameBack.
  ///
  /// In en, this message translates to:
  /// **'No configs came back.'**
  String get cloudflareNoConfigsCameBack;

  /// No description provided for @cloudflareConfigsReceived.
  ///
  /// In en, this message translates to:
  /// **'{count} configs received'**
  String cloudflareConfigsReceived(String count);

  /// No description provided for @cloudflareUsageLine.
  ///
  /// In en, this message translates to:
  /// **'{script}: {requests} requests, {errors} errors'**
  String cloudflareUsageLine(String script, String requests, String errors);

  /// No description provided for @cloudflareUsageBreakdown.
  ///
  /// In en, this message translates to:
  /// **'{status}: {requests} requests, {errors} errors · {subrequests} subrequests · CPU p99 {cpu} ms'**
  String cloudflareUsageBreakdown(
    String status,
    String requests,
    String errors,
    String subrequests,
    String cpu,
  );

  /// No description provided for @cloudflareErrorsLast24.
  ///
  /// In en, this message translates to:
  /// **'Errors in the last 24 hours: {total} (worst hour {hour}: {worst})'**
  String cloudflareErrorsLast24(String total, String hour, String worst);

  /// No description provided for @cloudflareUpdateOnCloudflare.
  ///
  /// In en, this message translates to:
  /// **'Update on Cloudflare'**
  String get cloudflareUpdateOnCloudflare;

  /// No description provided for @cloudflareInstallOnCloudflare.
  ///
  /// In en, this message translates to:
  /// **'Install on Cloudflare'**
  String get cloudflareInstallOnCloudflare;

  /// No description provided for @iranStopCaps.
  ///
  /// In en, this message translates to:
  /// **'STOP'**
  String get iranStopCaps;

  /// No description provided for @iranRetryLowerMtu.
  ///
  /// In en, this message translates to:
  /// **'Retry with lower MTU ({mtu})'**
  String iranRetryLowerMtu(String mtu);

  /// No description provided for @warpPingIdentityError.
  ///
  /// In en, this message translates to:
  /// **'The Warp ping identity could not be made — Ping needs one before it can measure. Check the connection and try again.'**
  String get warpPingIdentityError;

  /// No description provided for @warpPingCountry.
  ///
  /// In en, this message translates to:
  /// **'Ping {country}'**
  String warpPingCountry(String country);

  /// No description provided for @dpiBestCaps.
  ///
  /// In en, this message translates to:
  /// **'BEST'**
  String get dpiBestCaps;

  /// No description provided for @dpiQuickMs.
  ///
  /// In en, this message translates to:
  /// **'quick ms'**
  String get dpiQuickMs;

  /// No description provided for @dpiForgetNetwork.
  ///
  /// In en, this message translates to:
  /// **'Forget {network}'**
  String dpiForgetNetwork(String network);

  /// No description provided for @appLockBackspace.
  ///
  /// In en, this message translates to:
  /// **'Backspace'**
  String get appLockBackspace;

  /// No description provided for @shellTrustTunnelOff.
  ///
  /// In en, this message translates to:
  /// **'TrustTunnel is off. Enable the TrustTunnel engine in Settings to connect this config.'**
  String get shellTrustTunnelOff;

  /// No description provided for @psiphonMethodAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto (ladder)'**
  String get psiphonMethodAuto;

  /// No description provided for @psiphonMethodCdnFronting.
  ///
  /// In en, this message translates to:
  /// **'CDN fronting'**
  String get psiphonMethodCdnFronting;

  /// No description provided for @psiphonMethodCleanIp.
  ///
  /// In en, this message translates to:
  /// **'Clean IP'**
  String get psiphonMethodCleanIp;

  /// No description provided for @psiphonMethodDirect.
  ///
  /// In en, this message translates to:
  /// **'Direct (all protocols)'**
  String get psiphonMethodDirect;

  /// No description provided for @psiphonMethodConduit.
  ///
  /// In en, this message translates to:
  /// **'Conduit (via other users)'**
  String get psiphonMethodConduit;

  /// No description provided for @psiphonMethodPersonalConduit.
  ///
  /// In en, this message translates to:
  /// **'Personal Conduit'**
  String get psiphonMethodPersonalConduit;

  /// No description provided for @psiphonMethodProxyServer.
  ///
  /// In en, this message translates to:
  /// **'Proxy server'**
  String get psiphonMethodProxyServer;

  /// No description provided for @psiphonTransportSsh.
  ///
  /// In en, this message translates to:
  /// **'SSH'**
  String get psiphonTransportSsh;

  /// No description provided for @psiphonTransportObfuscatedSsh.
  ///
  /// In en, this message translates to:
  /// **'Obfuscated SSH'**
  String get psiphonTransportObfuscatedSsh;

  /// No description provided for @psiphonTransportTlsObfuscatedSsh.
  ///
  /// In en, this message translates to:
  /// **'TLS Obfuscated SSH'**
  String get psiphonTransportTlsObfuscatedSsh;

  /// No description provided for @psiphonTransportShadowsocksSsh.
  ///
  /// In en, this message translates to:
  /// **'Shadowsocks SSH'**
  String get psiphonTransportShadowsocksSsh;

  /// No description provided for @psiphonTransportQuic.
  ///
  /// In en, this message translates to:
  /// **'QUIC'**
  String get psiphonTransportQuic;

  /// No description provided for @psiphonTransportMeekFronted.
  ///
  /// In en, this message translates to:
  /// **'Meek (fronted)'**
  String get psiphonTransportMeekFronted;

  /// No description provided for @psiphonTransportMeekFrontedHttp.
  ///
  /// In en, this message translates to:
  /// **'Meek (fronted HTTP)'**
  String get psiphonTransportMeekFrontedHttp;

  /// No description provided for @psiphonTransportMeekFrontedQuic.
  ///
  /// In en, this message translates to:
  /// **'Meek (fronted QUIC)'**
  String get psiphonTransportMeekFrontedQuic;

  /// No description provided for @psiphonTransportMeekUnfronted.
  ///
  /// In en, this message translates to:
  /// **'Meek (unfronted)'**
  String get psiphonTransportMeekUnfronted;

  /// No description provided for @psiphonTransportMeekUnfrontedHttps.
  ///
  /// In en, this message translates to:
  /// **'Meek (unfronted HTTPS)'**
  String get psiphonTransportMeekUnfrontedHttps;

  /// No description provided for @psiphonTransportMeekUnfrontedSessionTicket.
  ///
  /// In en, this message translates to:
  /// **'Meek (unfronted, session ticket)'**
  String get psiphonTransportMeekUnfrontedSessionTicket;

  /// No description provided for @psiphonTransportConjure.
  ///
  /// In en, this message translates to:
  /// **'Conjure'**
  String get psiphonTransportConjure;

  /// No description provided for @combineOfferTitle.
  ///
  /// In en, this message translates to:
  /// **'Combine these configs with clean IPs?'**
  String get combineOfferTitle;

  /// No description provided for @combineOfferBody.
  ///
  /// In en, this message translates to:
  /// **'Combining means riding these same configs on clean Cloudflare IPs — usually several times faster than the raw configs. You can leave at any step; nothing is filed or transferred until combinations have actually been measured working.'**
  String get combineOfferBody;

  /// No description provided for @combineYesStart.
  ///
  /// In en, this message translates to:
  /// **'Yes, start'**
  String get combineYesStart;

  /// No description provided for @combineTitle.
  ///
  /// In en, this message translates to:
  /// **'Combine with clean IPs'**
  String get combineTitle;

  /// No description provided for @combineStepCount.
  ///
  /// In en, this message translates to:
  /// **'Count'**
  String get combineStepCount;

  /// No description provided for @combineStepScanIps.
  ///
  /// In en, this message translates to:
  /// **'Scan IPs'**
  String get combineStepScanIps;

  /// No description provided for @combineStepMeasure.
  ///
  /// In en, this message translates to:
  /// **'Measure'**
  String get combineStepMeasure;

  /// No description provided for @combineHowMany.
  ///
  /// In en, this message translates to:
  /// **'How many clean IPs to try?'**
  String get combineHowMany;

  /// No description provided for @combineHowManyBody.
  ///
  /// In en, this message translates to:
  /// **'Each IP is tried for real through the base config. More IPs take longer but find a working address more often.'**
  String get combineHowManyBody;

  /// No description provided for @combineStartScan.
  ///
  /// In en, this message translates to:
  /// **'Start scan'**
  String get combineStartScan;

  /// No description provided for @combineScanning.
  ///
  /// In en, this message translates to:
  /// **'Scanning clean Cloudflare IPs…'**
  String get combineScanning;

  /// No description provided for @combineScanningProgress.
  ///
  /// In en, this message translates to:
  /// **'Scanning clean Cloudflare IPs… {done} of {total}'**
  String combineScanningProgress(String done, String total);

  /// No description provided for @combineBuilding.
  ///
  /// In en, this message translates to:
  /// **'Building combinations…'**
  String get combineBuilding;

  /// No description provided for @combineMeasuring.
  ///
  /// In en, this message translates to:
  /// **'Measuring combinations…'**
  String get combineMeasuring;

  /// No description provided for @combineMeasuringProgress.
  ///
  /// In en, this message translates to:
  /// **'Measuring combinations… {done} of {total}'**
  String combineMeasuringProgress(String done, String total);

  /// No description provided for @combineFiling.
  ///
  /// In en, this message translates to:
  /// **'Filing the healthy ones…'**
  String get combineFiling;

  /// No description provided for @combineDoneStatus.
  ///
  /// In en, this message translates to:
  /// **'Done.'**
  String get combineDoneStatus;

  /// No description provided for @combineFailedStatus.
  ///
  /// In en, this message translates to:
  /// **'Failed.'**
  String get combineFailedStatus;

  /// No description provided for @combineNoNetwork.
  ///
  /// In en, this message translates to:
  /// **'No network connection — the phone reports no transport at all. Reconnect and try again.'**
  String get combineNoNetwork;

  /// No description provided for @combineStopped.
  ///
  /// In en, this message translates to:
  /// **'Stopped — nothing was filed or transferred.'**
  String get combineStopped;

  /// No description provided for @combineNothingBuilt.
  ///
  /// In en, this message translates to:
  /// **'Nothing was built — try once more.'**
  String get combineNothingBuilt;

  /// No description provided for @combineStoppedUnexpected.
  ///
  /// In en, this message translates to:
  /// **'The combine stopped unexpectedly — nothing was filed or transferred. Try again.'**
  String get combineStoppedUnexpected;

  /// No description provided for @combineCombinedMeasured.
  ///
  /// In en, this message translates to:
  /// **'Combined and measured'**
  String get combineCombinedMeasured;

  /// No description provided for @combineCleanIpsAnswered.
  ///
  /// In en, this message translates to:
  /// **'Clean IPs that answered'**
  String get combineCleanIpsAnswered;

  /// No description provided for @combineAnsweredOfTried.
  ///
  /// In en, this message translates to:
  /// **'{answered} of {tried} tried'**
  String combineAnsweredOfTried(String answered, String tried);

  /// No description provided for @combineCombinationsBuilt.
  ///
  /// In en, this message translates to:
  /// **'Combinations built'**
  String get combineCombinationsBuilt;

  /// No description provided for @combineHealthyFiled.
  ///
  /// In en, this message translates to:
  /// **'Healthy — filed and transferred'**
  String get combineHealthyFiled;

  /// No description provided for @combineCombinedGroup.
  ///
  /// In en, this message translates to:
  /// **'Combined group'**
  String get combineCombinedGroup;

  /// No description provided for @combineMoreCount.
  ///
  /// In en, this message translates to:
  /// **'+{count} more'**
  String combineMoreCount(String count);

  /// No description provided for @combineDelayMs.
  ///
  /// In en, this message translates to:
  /// **'{ms}ms'**
  String combineDelayMs(String ms);

  /// No description provided for @combineOpenConnectionList.
  ///
  /// In en, this message translates to:
  /// **'Open connection list'**
  String get combineOpenConnectionList;

  /// No description provided for @combineNothingToCombine.
  ///
  /// In en, this message translates to:
  /// **'Nothing to combine'**
  String get combineNothingToCombine;

  /// No description provided for @combineDiagEmptyBase.
  ///
  /// In en, this message translates to:
  /// **'The base config is empty — pick a config first.'**
  String get combineDiagEmptyBase;

  /// No description provided for @combineDiagUnparsableBase.
  ///
  /// In en, this message translates to:
  /// **'The base config could not be parsed.'**
  String get combineDiagUnparsableBase;

  /// No description provided for @combineDiagLocalBase.
  ///
  /// In en, this message translates to:
  /// **'This config already points at the local machine (127.0.0.1) — combining it makes no sense. Pick a direct config.'**
  String get combineDiagLocalBase;

  /// No description provided for @combineDiagTunnelRunning.
  ///
  /// In en, this message translates to:
  /// **'A tunnel is up, and scanning from inside it measures the tunnel, not the line. Disconnect and scan again.'**
  String get combineDiagTunnelRunning;

  /// No description provided for @combineDiagNoneTested.
  ///
  /// In en, this message translates to:
  /// **'No IP was tested — check the device connection and try again.'**
  String get combineDiagNoneTested;

  /// No description provided for @combineDiagNoneAnswered.
  ///
  /// In en, this message translates to:
  /// **'None of the {count} IPs tested answered. The line may have just blocked the Cloudflare range — try again, or raise the count so a working address is found.'**
  String combineDiagNoneAnswered(String count);

  /// No description provided for @combineDiagNoCombinations.
  ///
  /// In en, this message translates to:
  /// **'Working IPs were found, but no combination could be built — the group had no configs to combine.'**
  String get combineDiagNoCombinations;

  /// No description provided for @combineDiagNoneHealthy.
  ///
  /// In en, this message translates to:
  /// **'{count} combinations were built, but none answered. The base config itself probably does not work on this line — check it, then try again.'**
  String combineDiagNoneHealthy(String count);

  /// No description provided for @engineText0001.
  ///
  /// In en, this message translates to:
  /// **'State refresh failed: {a}'**
  String engineText0001(String a);

  /// No description provided for @engineText0002.
  ///
  /// In en, this message translates to:
  /// **'Another engine did not stop, so this engine was not started. Disconnect it first, then connect again.'**
  String get engineText0002;

  /// No description provided for @engineText0003.
  ///
  /// In en, this message translates to:
  /// **'all WARP protocols were recently blocked on this network; try again later'**
  String get engineText0003;

  /// No description provided for @engineText0004.
  ///
  /// In en, this message translates to:
  /// **'a WARP identity could not be made on this network'**
  String get engineText0004;

  /// No description provided for @engineText0005.
  ///
  /// In en, this message translates to:
  /// **'the engine did not connect in time'**
  String get engineText0005;

  /// No description provided for @engineText0006.
  ///
  /// In en, this message translates to:
  /// **'the engine could not start'**
  String get engineText0006;

  /// No description provided for @engineText0007.
  ///
  /// In en, this message translates to:
  /// **'the engine said this tunnel was validated, but no data passed this app\'s own check and the exit check never answered — the connection was not started'**
  String get engineText0007;

  /// No description provided for @engineText0008.
  ///
  /// In en, this message translates to:
  /// **'the VPN tunnel did not come up'**
  String get engineText0008;

  /// No description provided for @engineText0009.
  ///
  /// In en, this message translates to:
  /// **'{a} — the saved identity was refused; use Reset identity on this page to register a fresh one.'**
  String engineText0009(String a);

  /// No description provided for @engineText0010.
  ///
  /// In en, this message translates to:
  /// **'the engine failed ({a})'**
  String engineText0010(String a);

  /// No description provided for @engineText0011.
  ///
  /// In en, this message translates to:
  /// **'the engine exited before connecting'**
  String get engineText0011;

  /// No description provided for @engineText0012.
  ///
  /// In en, this message translates to:
  /// **'the tunnel answered, but not through WARP (warp=off)'**
  String get engineText0012;

  /// No description provided for @engineText0013.
  ///
  /// In en, this message translates to:
  /// **'the engine exited before its data could be proven'**
  String get engineText0013;

  /// No description provided for @engineText0014.
  ///
  /// In en, this message translates to:
  /// **'The VPN tunnel did not stop: {a}'**
  String engineText0014(String a);

  /// No description provided for @engineText0015.
  ///
  /// In en, this message translates to:
  /// **'The engine did not stop: {a}'**
  String engineText0015(String a);

  /// No description provided for @engineText0016.
  ///
  /// In en, this message translates to:
  /// **'Disconnect did not finish — the session may still be running. Try Disconnect again.'**
  String get engineText0016;

  /// No description provided for @engineText0017.
  ///
  /// In en, this message translates to:
  /// **'disconnect before scanning'**
  String get engineText0017;

  /// No description provided for @engineText0018.
  ///
  /// In en, this message translates to:
  /// **'aether state unavailable'**
  String get engineText0018;

  /// No description provided for @engineText0019.
  ///
  /// In en, this message translates to:
  /// **'version {a} is not published yet'**
  String engineText0019(String a);

  /// No description provided for @engineText0020.
  ///
  /// In en, this message translates to:
  /// **'HTTP {a}'**
  String engineText0020(String a);

  /// No description provided for @engineText0021.
  ///
  /// In en, this message translates to:
  /// **'The settings file could not be read, so the restore was not applied.'**
  String get engineText0021;

  /// No description provided for @engineText0022.
  ///
  /// In en, this message translates to:
  /// **'settings file unreadable — saves are paused so the original is not overwritten'**
  String get engineText0022;

  /// No description provided for @engineText0023.
  ///
  /// In en, this message translates to:
  /// **'Pinging {a} Cloudflare IPs…'**
  String engineText0023(String a);

  /// No description provided for @engineText0024.
  ///
  /// In en, this message translates to:
  /// **'Real test of {a} IPs with the base config…'**
  String engineText0024(String a);

  /// No description provided for @engineText0025.
  ///
  /// In en, this message translates to:
  /// **'Speed of the top {a}…'**
  String engineText0025(String a);

  /// No description provided for @engineText0026.
  ///
  /// In en, this message translates to:
  /// **'Installing…'**
  String get engineText0026;

  /// No description provided for @engineText0027.
  ///
  /// In en, this message translates to:
  /// **'Getting configs…'**
  String get engineText0027;

  /// No description provided for @engineText0028.
  ///
  /// In en, this message translates to:
  /// **'Retrying…'**
  String get engineText0028;

  /// No description provided for @engineText0029.
  ///
  /// In en, this message translates to:
  /// **'Config fetch failed.'**
  String get engineText0029;

  /// No description provided for @engineText0030.
  ///
  /// In en, this message translates to:
  /// **'{a} configs'**
  String engineText0030(String a);

  /// No description provided for @engineText0031.
  ///
  /// In en, this message translates to:
  /// **'No config answered on the clean IP; everyone races on their own address.'**
  String get engineText0031;

  /// No description provided for @engineText0032.
  ///
  /// In en, this message translates to:
  /// **'Finding a clean IP…'**
  String get engineText0032;

  /// No description provided for @engineText0033.
  ///
  /// In en, this message translates to:
  /// **'Choosing a test config…'**
  String get engineText0033;

  /// No description provided for @engineText0034.
  ///
  /// In en, this message translates to:
  /// **'No clean IP held steady; each panel races on its own address.'**
  String get engineText0034;

  /// No description provided for @engineText0035.
  ///
  /// In en, this message translates to:
  /// **'Qualifying…'**
  String get engineText0035;

  /// No description provided for @engineText0036.
  ///
  /// In en, this message translates to:
  /// **'Could not be installed'**
  String get engineText0036;

  /// No description provided for @engineText0037.
  ///
  /// In en, this message translates to:
  /// **'Gave no config'**
  String get engineText0037;

  /// No description provided for @engineText0038.
  ///
  /// In en, this message translates to:
  /// **'Invalid configuration'**
  String get engineText0038;

  /// No description provided for @engineText0039.
  ///
  /// In en, this message translates to:
  /// **'Server unreachable'**
  String get engineText0039;

  /// No description provided for @engineText0040.
  ///
  /// In en, this message translates to:
  /// **'TLS handshake refused'**
  String get engineText0040;

  /// No description provided for @engineText0041.
  ///
  /// In en, this message translates to:
  /// **'No response through the tunnel'**
  String get engineText0041;

  /// No description provided for @engineText0042.
  ///
  /// In en, this message translates to:
  /// **'Not testable in this build'**
  String get engineText0042;

  /// No description provided for @engineText0043.
  ///
  /// In en, this message translates to:
  /// **'Best overall'**
  String get engineText0043;

  /// No description provided for @engineText0044.
  ///
  /// In en, this message translates to:
  /// **'Lowest latency'**
  String get engineText0044;

  /// No description provided for @engineText0045.
  ///
  /// In en, this message translates to:
  /// **'Most stable'**
  String get engineText0045;

  /// No description provided for @engineText0046.
  ///
  /// In en, this message translates to:
  /// **'Best reach'**
  String get engineText0046;

  /// No description provided for @engineText0047.
  ///
  /// In en, this message translates to:
  /// **'No answer from the race plugin.'**
  String get engineText0047;

  /// No description provided for @engineText0048.
  ///
  /// In en, this message translates to:
  /// **'Deploy failed.'**
  String get engineText0048;

  /// No description provided for @engineText0049.
  ///
  /// In en, this message translates to:
  /// **'No MLM worker on this account — deploy MLM first.'**
  String get engineText0049;

  /// No description provided for @engineText0050.
  ///
  /// In en, this message translates to:
  /// **'MLM is not deployed as a full panel on this account.'**
  String get engineText0050;

  /// No description provided for @engineText0051.
  ///
  /// In en, this message translates to:
  /// **'The MLM panel did not answer.'**
  String get engineText0051;

  /// No description provided for @engineText0052.
  ///
  /// In en, this message translates to:
  /// **'Config Studio is not set up on this account.'**
  String get engineText0052;

  /// No description provided for @engineText0053.
  ///
  /// In en, this message translates to:
  /// **'Config Studio: not_configured — no API key on this account.'**
  String get engineText0053;

  /// No description provided for @engineText0054.
  ///
  /// In en, this message translates to:
  /// **'Config Studio: malformed_response.'**
  String get engineText0054;

  /// No description provided for @engineText0055.
  ///
  /// In en, this message translates to:
  /// **'Config Studio: no config made for the arena user.'**
  String get engineText0055;

  /// No description provided for @engineText0056.
  ///
  /// In en, this message translates to:
  /// **'Config Studio: the arena user’s subscription had no config.'**
  String get engineText0056;

  /// No description provided for @engineText0057.
  ///
  /// In en, this message translates to:
  /// **'Config Studio: http_{a}.'**
  String engineText0057(String a);

  /// No description provided for @engineText0058.
  ///
  /// In en, this message translates to:
  /// **'Config Studio: network — the worker did not answer.'**
  String get engineText0058;

  /// No description provided for @engineText0059.
  ///
  /// In en, this message translates to:
  /// **'The MLM panel answered HTTP {a}.'**
  String engineText0059(String a);

  /// No description provided for @engineText0060.
  ///
  /// In en, this message translates to:
  /// **'The MLM panel refused the arena user.'**
  String get engineText0060;

  /// No description provided for @engineText0061.
  ///
  /// In en, this message translates to:
  /// **'The MLM panel gave the arena user no config.'**
  String get engineText0061;

  /// No description provided for @engineText0062.
  ///
  /// In en, this message translates to:
  /// **'Unknown panel.'**
  String get engineText0062;

  /// No description provided for @engineText0063.
  ///
  /// In en, this message translates to:
  /// **'No {a} worker on this account.'**
  String engineText0063(String a);

  /// No description provided for @engineText0064.
  ///
  /// In en, this message translates to:
  /// **'No BPB worker or subscription path on this account.'**
  String get engineText0064;

  /// No description provided for @engineText0065.
  ///
  /// In en, this message translates to:
  /// **'Subscription answered HTTP {a}.'**
  String engineText0065(String a);

  /// No description provided for @engineText0066.
  ///
  /// In en, this message translates to:
  /// **'Subscription fetch failed.'**
  String get engineText0066;

  /// No description provided for @engineText0067.
  ///
  /// In en, this message translates to:
  /// **'No Edge worker or UUID on this account.'**
  String get engineText0067;

  /// No description provided for @engineText0068.
  ///
  /// In en, this message translates to:
  /// **'No Nahan worker on this account.'**
  String get engineText0068;

  /// No description provided for @engineText0069.
  ///
  /// In en, this message translates to:
  /// **'No Netra worker or subscription path on this account.'**
  String get engineText0069;

  /// No description provided for @engineText0070.
  ///
  /// In en, this message translates to:
  /// **'{a} is reachable: DNS, TCP, TLS and HTTP all passed.'**
  String engineText0070(String a);

  /// No description provided for @engineText0071.
  ///
  /// In en, this message translates to:
  /// **'{a} failed at the {b} stage: {c}'**
  String engineText0071(String a, String b, String c);

  /// No description provided for @engineText0072.
  ///
  /// In en, this message translates to:
  /// **'The assistant is not allowed to read Ember\'s state. Turn on \"Assistant can check\" in Settings to allow {a}.'**
  String engineText0072(String a);

  /// No description provided for @engineText0073.
  ///
  /// In en, this message translates to:
  /// **'The assistant is not allowed to change Ember\'s connection. Turn on \"Assistant can switch exits\" in Settings to allow {a}.'**
  String engineText0073(String a);

  /// No description provided for @engineText0074.
  ///
  /// In en, this message translates to:
  /// **'the name resolves'**
  String get engineText0074;

  /// No description provided for @engineText0075.
  ///
  /// In en, this message translates to:
  /// **'the name does not resolve'**
  String get engineText0075;

  /// No description provided for @engineText0076.
  ///
  /// In en, this message translates to:
  /// **'a TCP connection to port {a} opens'**
  String engineText0076(String a);

  /// No description provided for @engineText0077.
  ///
  /// In en, this message translates to:
  /// **'no TCP connection to port {a}'**
  String engineText0077(String a);

  /// No description provided for @engineText0078.
  ///
  /// In en, this message translates to:
  /// **'the TLS handshake completes'**
  String get engineText0078;

  /// No description provided for @engineText0079.
  ///
  /// In en, this message translates to:
  /// **'the TLS handshake fails'**
  String get engineText0079;

  /// No description provided for @engineText0080.
  ///
  /// In en, this message translates to:
  /// **'the server answers HTTP {a}'**
  String engineText0080(String a);

  /// No description provided for @engineText0081.
  ///
  /// In en, this message translates to:
  /// **'no HTTP response arrives'**
  String get engineText0081;

  /// No description provided for @engineText0082.
  ///
  /// In en, this message translates to:
  /// **'Switched the exit to {a}.'**
  String engineText0082(String a);

  /// No description provided for @engineText0083.
  ///
  /// In en, this message translates to:
  /// **'The engine did not accept the switch to {a}.'**
  String engineText0083(String a);

  /// No description provided for @engineText0084.
  ///
  /// In en, this message translates to:
  /// **'Could not save to disk — changes are kept only until the app closes.'**
  String get engineText0084;

  /// No description provided for @engineText0085.
  ///
  /// In en, this message translates to:
  /// **'The saved data was damaged and could not be read, so this section started fresh. The damaged file was kept aside.'**
  String get engineText0085;

  /// No description provided for @engineText0086.
  ///
  /// In en, this message translates to:
  /// **'The saved data could not be read, so changes are kept in memory only — the original file is not overwritten.'**
  String get engineText0086;

  /// No description provided for @engineText0087.
  ///
  /// In en, this message translates to:
  /// **'The device vault could not store your credentials, so changes are not being saved to disk (no unencrypted fallback). Saving again will retry the vault.'**
  String get engineText0087;

  /// No description provided for @engineText0088.
  ///
  /// In en, this message translates to:
  /// **'bad DNS query: {a}/{b}'**
  String engineText0088(String a, String b);

  /// No description provided for @engineText0089.
  ///
  /// In en, this message translates to:
  /// **'bad DNS label: {a}'**
  String engineText0089(String a);

  /// No description provided for @engineText0090.
  ///
  /// In en, this message translates to:
  /// **'bad DNS name'**
  String get engineText0090;

  /// No description provided for @engineText0091.
  ///
  /// In en, this message translates to:
  /// **'bad DNS pointer'**
  String get engineText0091;

  /// No description provided for @engineText0092.
  ///
  /// In en, this message translates to:
  /// **'bad DNS label'**
  String get engineText0092;

  /// No description provided for @engineText0093.
  ///
  /// In en, this message translates to:
  /// **'No connectivity at all on this network — check the line before Cloudflare.'**
  String get engineText0093;

  /// No description provided for @engineText0094.
  ///
  /// In en, this message translates to:
  /// **'DNS answers look poisoned here — a clean resolver or a proven edge may help.'**
  String get engineText0094;

  /// No description provided for @engineText0095.
  ///
  /// In en, this message translates to:
  /// **'The server name is filtered — split ClientHello / fragment routes are the ones to try.'**
  String get engineText0095;

  /// No description provided for @engineText0096.
  ///
  /// In en, this message translates to:
  /// **'Cloudflare addresses do not answer from here — try a tunnel first, then the panel deploy.'**
  String get engineText0096;

  /// No description provided for @engineText0097.
  ///
  /// In en, this message translates to:
  /// **'The Cloudflare credential was rejected — check the token in the Cloud tab.'**
  String get engineText0097;

  /// No description provided for @engineText0098.
  ///
  /// In en, this message translates to:
  /// **'Cloudflare is reachable but something on the path fails — see the stage verdicts.'**
  String get engineText0098;

  /// No description provided for @engineText0099.
  ///
  /// In en, this message translates to:
  /// **'Cloudflare mostly works here; the degraded stages name what is flaky.'**
  String get engineText0099;

  /// No description provided for @engineText0100.
  ///
  /// In en, this message translates to:
  /// **'Cloudflare looks fine from here.'**
  String get engineText0100;

  /// No description provided for @engineText0101.
  ///
  /// In en, this message translates to:
  /// **'account gone'**
  String get engineText0101;

  /// No description provided for @engineText0102.
  ///
  /// In en, this message translates to:
  /// **'CONTROL strategy must carry a RouteSpec and nothing else'**
  String get engineText0102;

  /// No description provided for @engineText0103.
  ///
  /// In en, this message translates to:
  /// **'DATA strategy must carry a ShapeSpec and nothing else'**
  String get engineText0103;

  /// No description provided for @engineText0104.
  ///
  /// In en, this message translates to:
  /// **'a result is ok iff it has no failure class'**
  String get engineText0104;

  /// No description provided for @engineText0105.
  ///
  /// In en, this message translates to:
  /// **'no account added'**
  String get engineText0105;

  /// No description provided for @engineText0106.
  ///
  /// In en, this message translates to:
  /// **'no workers.dev subdomain'**
  String get engineText0106;

  /// No description provided for @engineText0107.
  ///
  /// In en, this message translates to:
  /// **'config is not an object'**
  String get engineText0107;

  /// No description provided for @engineText0108.
  ///
  /// In en, this message translates to:
  /// **'config does not parse'**
  String get engineText0108;

  /// No description provided for @engineText0109.
  ///
  /// In en, this message translates to:
  /// **'DATA stages need a core measure, not a CONTROL validator'**
  String get engineText0109;

  /// No description provided for @engineText0110.
  ///
  /// In en, this message translates to:
  /// **'no DATA measure wired'**
  String get engineText0110;

  /// No description provided for @engineText0111.
  ///
  /// In en, this message translates to:
  /// **'CFNet is off (diagnosis only, DEFAULT OFF)'**
  String get engineText0111;

  /// No description provided for @engineText0112.
  ///
  /// In en, this message translates to:
  /// **'GraphQL: {a}'**
  String engineText0112(String a);

  /// No description provided for @engineText0113.
  ///
  /// In en, this message translates to:
  /// **'This account has no workers.dev subdomain yet.'**
  String get engineText0113;

  /// No description provided for @engineText0114.
  ///
  /// In en, this message translates to:
  /// **'Could not create a workers.dev subdomain. Create one in the Cloudflare dashboard.'**
  String get engineText0114;

  /// No description provided for @engineText0115.
  ///
  /// In en, this message translates to:
  /// **'{a} for \"{b}\".'**
  String engineText0115(String a, String b);

  /// No description provided for @engineText0116.
  ///
  /// In en, this message translates to:
  /// **'{a} for \"{b}\" ({c}).'**
  String engineText0116(String a, String b, String c);

  /// No description provided for @engineText0117.
  ///
  /// In en, this message translates to:
  /// **'Could not write the KV value (HTTP {a}): {b}'**
  String engineText0117(String a, String b);

  /// No description provided for @engineText0118.
  ///
  /// In en, this message translates to:
  /// **'Uploading the Worker failed (HTTP {a}): {b}'**
  String engineText0118(String a, String b);

  /// No description provided for @engineText0119.
  ///
  /// In en, this message translates to:
  /// **'Could not enable the Worker address (HTTP {a})'**
  String engineText0119(String a);

  /// No description provided for @engineText0120.
  ///
  /// In en, this message translates to:
  /// **'HTTP {a}: {b}'**
  String engineText0120(String a, String b);

  /// No description provided for @engineText0121.
  ///
  /// In en, this message translates to:
  /// **'Token is empty'**
  String get engineText0121;

  /// No description provided for @engineText0122.
  ///
  /// In en, this message translates to:
  /// **'Cloudflare could not be reached reliably. This network may be blocked or slow.'**
  String get engineText0122;

  /// No description provided for @engineText0123.
  ///
  /// In en, this message translates to:
  /// **'The credentials were rejected. If you entered a Global API Key, add the account email too.'**
  String get engineText0123;

  /// No description provided for @engineText0124.
  ///
  /// In en, this message translates to:
  /// **'The credentials were rejected. Check the token and try again.'**
  String get engineText0124;

  /// No description provided for @engineText0125.
  ///
  /// In en, this message translates to:
  /// **'No Cloudflare account was found for these credentials.'**
  String get engineText0125;

  /// No description provided for @engineText0126.
  ///
  /// In en, this message translates to:
  /// **'This Cloudflare account is already added.'**
  String get engineText0126;

  /// No description provided for @engineText0127.
  ///
  /// In en, this message translates to:
  /// **'Secure device storage is unavailable.'**
  String get engineText0127;

  /// No description provided for @engineText0128.
  ///
  /// In en, this message translates to:
  /// **'Cloudflare error {a}'**
  String engineText0128(String a);

  /// No description provided for @engineText0129.
  ///
  /// In en, this message translates to:
  /// **'Could not fetch {a} (HTTP {b}).'**
  String engineText0129(String a, String b);

  /// No description provided for @engineText0130.
  ///
  /// In en, this message translates to:
  /// **'Response from {a} is larger than the {b}-byte cap.'**
  String engineText0130(String a, String b);

  /// No description provided for @engineText0131.
  ///
  /// In en, this message translates to:
  /// **'No commits for {a}/{b} {c}.'**
  String engineText0131(String a, String b, String c);

  /// No description provided for @engineText0132.
  ///
  /// In en, this message translates to:
  /// **'The latest {a}/{b} release has no {c}.'**
  String engineText0132(String a, String b, String c);

  /// No description provided for @engineText0133.
  ///
  /// In en, this message translates to:
  /// **'no asset loader for {a}'**
  String engineText0133(String a);

  /// No description provided for @engineText0134.
  ///
  /// In en, this message translates to:
  /// **'Your Cloudflare account has reached its D1 database limit (max 10 on the Free plan), and none of the existing ones belong to {a}, so a new one can\'t be created.\n\nExisting databases on this account:\n{b}\n\nDelete one you don\'t need at dash.cloudflare.com -> Workers & Pages -> D1, then try deploying again.'**
  String engineText0134(String a, String b);

  /// No description provided for @engineText0135.
  ///
  /// In en, this message translates to:
  /// **'This MLM panel is managed by Config Studio; deploy it from Studio, not here.'**
  String get engineText0135;

  /// No description provided for @engineText0136.
  ///
  /// In en, this message translates to:
  /// **'Spider\'s new code no longer has a place for {a} — not installed.'**
  String engineText0136(String a);

  /// No description provided for @engineText0137.
  ///
  /// In en, this message translates to:
  /// **'The code received is not Spider\'s Worker.'**
  String get engineText0137;

  /// No description provided for @engineText0138.
  ///
  /// In en, this message translates to:
  /// **'The code received is not Nova.'**
  String get engineText0138;

  /// No description provided for @engineText0139.
  ///
  /// In en, this message translates to:
  /// **'Nova\'s code does not match the developer\'s own SHA-256; not installed.'**
  String get engineText0139;

  /// No description provided for @engineText0140.
  ///
  /// In en, this message translates to:
  /// **'Nova did not take a password after the install ({a})'**
  String engineText0140(String a);

  /// No description provided for @engineText0141.
  ///
  /// In en, this message translates to:
  /// **'The code received is not Netra.'**
  String get engineText0141;

  /// No description provided for @engineText0142.
  ///
  /// In en, this message translates to:
  /// **'The code received is not Gozargah.'**
  String get engineText0142;

  /// No description provided for @engineText0143.
  ///
  /// In en, this message translates to:
  /// **'Gozargah did not answer after the install. ({a})'**
  String engineText0143(String a);

  /// No description provided for @engineText0144.
  ///
  /// In en, this message translates to:
  /// **'Could not secure the Gozargah panel (HTTP {a}).'**
  String engineText0144(String a);

  /// No description provided for @engineText0145.
  ///
  /// In en, this message translates to:
  /// **'Could not upload the Gemini exit worker.'**
  String get engineText0145;

  /// No description provided for @engineText0146.
  ///
  /// In en, this message translates to:
  /// **'Could not upload the Gemini exit worker ({a}).'**
  String engineText0146(String a);

  /// No description provided for @engineText0147.
  ///
  /// In en, this message translates to:
  /// **'The gateway id is not valid.'**
  String get engineText0147;

  /// No description provided for @engineText0148.
  ///
  /// In en, this message translates to:
  /// **'The Worker address is not valid.'**
  String get engineText0148;

  /// No description provided for @engineText0149.
  ///
  /// In en, this message translates to:
  /// **'The tunnel path is not valid.'**
  String get engineText0149;

  /// No description provided for @engineText0150.
  ///
  /// In en, this message translates to:
  /// **'The port is not valid.'**
  String get engineText0150;

  /// No description provided for @engineText0151.
  ///
  /// In en, this message translates to:
  /// **'The gateway is not installed on this account.'**
  String get engineText0151;

  /// No description provided for @engineText0152.
  ///
  /// In en, this message translates to:
  /// **'Zeus has no deployer in Ember, so there is no install to fetch configs from.'**
  String get engineText0152;

  /// No description provided for @engineText0153.
  ///
  /// In en, this message translates to:
  /// **'No config fetch for panel {a}.'**
  String engineText0153(String a);

  /// No description provided for @engineText0154.
  ///
  /// In en, this message translates to:
  /// **'Gateway fetch is blocked: Ember holds no shared gateway record (no registry key GW, no wsPath, no connected-panel ids), so the donor pull that builds {a} links has nothing to read.'**
  String engineText0154(String a);

  /// No description provided for @engineText0155.
  ///
  /// In en, this message translates to:
  /// **'No configs came back.'**
  String get engineText0155;

  /// No description provided for @engineText0156.
  ///
  /// In en, this message translates to:
  /// **'The Netra panel is not installed on this account.'**
  String get engineText0156;

  /// No description provided for @engineText0157.
  ///
  /// In en, this message translates to:
  /// **'Netra\'s subscription was empty.'**
  String get engineText0157;

  /// No description provided for @engineText0158.
  ///
  /// In en, this message translates to:
  /// **'Gozargah returned no session cookie.'**
  String get engineText0158;

  /// No description provided for @engineText0159.
  ///
  /// In en, this message translates to:
  /// **'The Gozargah panel is not installed on this account.'**
  String get engineText0159;

  /// No description provided for @engineText0160.
  ///
  /// In en, this message translates to:
  /// **'The arena user could not be made in Gozargah.'**
  String get engineText0160;

  /// No description provided for @engineText0161.
  ///
  /// In en, this message translates to:
  /// **'Gozargah gave no subscription token.'**
  String get engineText0161;

  /// No description provided for @engineText0162.
  ///
  /// In en, this message translates to:
  /// **'Gozargah\'s subscription was empty.'**
  String get engineText0162;

  /// No description provided for @engineText0163.
  ///
  /// In en, this message translates to:
  /// **'Could not sign in to Nova (HTTP {a}).'**
  String engineText0163(String a);

  /// No description provided for @engineText0164.
  ///
  /// In en, this message translates to:
  /// **'The Nova panel is not installed on this account.'**
  String get engineText0164;

  /// No description provided for @engineText0165.
  ///
  /// In en, this message translates to:
  /// **'Nova\'s subscription was empty.'**
  String get engineText0165;

  /// No description provided for @engineText0166.
  ///
  /// In en, this message translates to:
  /// **'The Spider panel is not installed on this account.'**
  String get engineText0166;

  /// No description provided for @engineText0167.
  ///
  /// In en, this message translates to:
  /// **'Registry read failed (HTTP {a}): {b}'**
  String engineText0167(String a, String b);

  /// No description provided for @engineText0168.
  ///
  /// In en, this message translates to:
  /// **'Could not create the panel registry namespace.'**
  String get engineText0168;

  /// No description provided for @engineText0169.
  ///
  /// In en, this message translates to:
  /// **'Registry write failed (HTTP {a}): {b}'**
  String engineText0169(String a, String b);

  /// No description provided for @engineText0170.
  ///
  /// In en, this message translates to:
  /// **'unknown account URL field: {a}'**
  String engineText0170(String a);

  /// No description provided for @engineText0171.
  ///
  /// In en, this message translates to:
  /// **'Checking the subdomain…'**
  String get engineText0171;

  /// No description provided for @engineText0172.
  ///
  /// In en, this message translates to:
  /// **'Uploading the worker…'**
  String get engineText0172;

  /// No description provided for @engineText0173.
  ///
  /// In en, this message translates to:
  /// **'Uploading the worker failed (HTTP {a}).'**
  String engineText0173(String a);

  /// No description provided for @engineText0174.
  ///
  /// In en, this message translates to:
  /// **'Enabling the address…'**
  String get engineText0174;

  /// No description provided for @engineText0175.
  ///
  /// In en, this message translates to:
  /// **'Could not enable the worker address (HTTP {a}).'**
  String engineText0175(String a);

  /// No description provided for @engineText0176.
  ///
  /// In en, this message translates to:
  /// **'Ready. From now on the WireGuard, WARP-in-WARP and MASQUE identity is made through your own worker.'**
  String get engineText0176;

  /// No description provided for @engineText0177.
  ///
  /// In en, this message translates to:
  /// **'Cloudflare rate-limited this request (HTTP {a}). Try again in a minute.'**
  String engineText0177(String a);

  /// No description provided for @engineText0178.
  ///
  /// In en, this message translates to:
  /// **'Worker setup failed.'**
  String get engineText0178;

  /// No description provided for @engineText0179.
  ///
  /// In en, this message translates to:
  /// **'Bad answer from the WARP API'**
  String get engineText0179;

  /// No description provided for @engineText0180.
  ///
  /// In en, this message translates to:
  /// **'no device id in the answer'**
  String get engineText0180;

  /// No description provided for @engineText0181.
  ///
  /// In en, this message translates to:
  /// **'no token in the answer'**
  String get engineText0181;

  /// No description provided for @engineText0182.
  ///
  /// In en, this message translates to:
  /// **'no config in the answer'**
  String get engineText0182;

  /// No description provided for @engineText0183.
  ///
  /// In en, this message translates to:
  /// **'no peer in the answer'**
  String get engineText0183;

  /// No description provided for @engineText0184.
  ///
  /// In en, this message translates to:
  /// **'Cloudflare rate-limits WARP registration through Workers (error 1015), and the direct route is filtered here'**
  String get engineText0184;

  /// No description provided for @engineText0185.
  ///
  /// In en, this message translates to:
  /// **'the core did not start'**
  String get engineText0185;

  /// No description provided for @engineText0186.
  ///
  /// In en, this message translates to:
  /// **'settings without config'**
  String get engineText0186;

  /// No description provided for @engineText0187.
  ///
  /// In en, this message translates to:
  /// **'no sign-in link'**
  String get engineText0187;

  /// No description provided for @engineText0188.
  ///
  /// In en, this message translates to:
  /// **'the TUN mode is not available here'**
  String get engineText0188;

  /// No description provided for @engineText0189.
  ///
  /// In en, this message translates to:
  /// **'Mozilla could not connect.'**
  String get engineText0189;

  /// No description provided for @engineText0190.
  ///
  /// In en, this message translates to:
  /// **'Mozilla did not reach a running state (phase: {a}).'**
  String engineText0190(String a);

  /// No description provided for @engineText0191.
  ///
  /// In en, this message translates to:
  /// **'mozilla setOn(false) timed out in phase {a}'**
  String engineText0191(String a);

  /// No description provided for @engineText0192.
  ///
  /// In en, this message translates to:
  /// **'connection test did not answer'**
  String get engineText0192;

  /// No description provided for @engineText0193.
  ///
  /// In en, this message translates to:
  /// **'Mozilla session running — {a}; {b}.'**
  String engineText0193(String a, String b);

  /// No description provided for @engineText0194.
  ///
  /// In en, this message translates to:
  /// **'{a} is missing'**
  String engineText0194(String a);

  /// No description provided for @engineText0195.
  ///
  /// In en, this message translates to:
  /// **'exit code {a}'**
  String engineText0195(String a);

  /// No description provided for @engineText0196.
  ///
  /// In en, this message translates to:
  /// **'Lantern did not connect in four minutes. Try again a little later — the first server list is needed only once, and later connects take seconds.'**
  String get engineText0196;

  /// No description provided for @engineText0197.
  ///
  /// In en, this message translates to:
  /// **'Smart routing could not be changed: {a}'**
  String engineText0197(String a);

  /// No description provided for @engineText0198.
  ///
  /// In en, this message translates to:
  /// **'VIP · {a}'**
  String engineText0198(String a);

  /// No description provided for @engineText0199.
  ///
  /// In en, this message translates to:
  /// **'Switching the Lantern server failed: {a}'**
  String engineText0199(String a);

  /// No description provided for @engineText0200.
  ///
  /// In en, this message translates to:
  /// **'Adding your private server failed: {a}'**
  String engineText0200(String a);

  /// No description provided for @engineText0201.
  ///
  /// In en, this message translates to:
  /// **'Your private server was not confirmed by the Lantern core — check the key and try again.'**
  String get engineText0201;

  /// No description provided for @engineText0202.
  ///
  /// In en, this message translates to:
  /// **'Another engine did not stop, so Lantern was not started. Disconnect it first, then connect again.'**
  String get engineText0202;

  /// No description provided for @engineText0203.
  ///
  /// In en, this message translates to:
  /// **'Lantern connected, but no traffic has moved yet — the session is unproven.'**
  String get engineText0203;

  /// No description provided for @engineText0204.
  ///
  /// In en, this message translates to:
  /// **'Lantern did not stop: {a}'**
  String engineText0204(String a);

  /// No description provided for @engineText0205.
  ///
  /// In en, this message translates to:
  /// **'Lantern did not stop — the session may still be running. Try Disconnect again.'**
  String get engineText0205;

  /// No description provided for @engineText0206.
  ///
  /// In en, this message translates to:
  /// **'Starting the core…'**
  String get engineText0206;

  /// No description provided for @engineText0207.
  ///
  /// In en, this message translates to:
  /// **'Tunnel up — traffic not proven'**
  String get engineText0207;

  /// No description provided for @engineText0208.
  ///
  /// In en, this message translates to:
  /// **'lantern state unavailable'**
  String get engineText0208;

  /// No description provided for @engineText0209.
  ///
  /// In en, this message translates to:
  /// **'Config Studio: {a}.'**
  String engineText0209(String a);

  /// No description provided for @engineText0210.
  ///
  /// In en, this message translates to:
  /// **'Could not reach the Lantern server at {a}:{b} ({c}). Check your connection and try again.'**
  String engineText0210(String a, String b, String c);

  /// No description provided for @engineText0211.
  ///
  /// In en, this message translates to:
  /// **'Could not reach the Lantern server at {a}:{b}. Check your connection and try again.'**
  String engineText0211(String a, String b);

  /// No description provided for @engineText0212.
  ///
  /// In en, this message translates to:
  /// **'Domain'**
  String get engineText0212;

  /// No description provided for @engineText0213.
  ///
  /// In en, this message translates to:
  /// **'Fallback group: switched to {a} (another group).'**
  String engineText0213(String a);

  /// No description provided for @engineText0214.
  ///
  /// In en, this message translates to:
  /// **'Fallback group: switched to {a} (same group).'**
  String engineText0214(String a);

  /// No description provided for @engineText0215.
  ///
  /// In en, this message translates to:
  /// **'Import warning: {a}. The rest of the subscription imported normally.'**
  String engineText0215(String a);

  /// No description provided for @engineText0216.
  ///
  /// In en, this message translates to:
  /// **'Inbound tag'**
  String get engineText0216;

  /// No description provided for @engineText0217.
  ///
  /// In en, this message translates to:
  /// **'Installed'**
  String get engineText0217;

  /// No description provided for @engineText0218.
  ///
  /// In en, this message translates to:
  /// **'Making a WARP identity is filtered on this network — the WARP identity could not be made directly or through the worker'**
  String get engineText0218;

  /// No description provided for @engineText0219.
  ///
  /// In en, this message translates to:
  /// **'Making a WARP identity is filtered on this network — the WARP identity could not be made directly or through the worker ({a})'**
  String engineText0219(String a);

  /// No description provided for @engineText0220.
  ///
  /// In en, this message translates to:
  /// **'Making a WARP identity is filtered on this network.'**
  String get engineText0220;

  /// No description provided for @engineText0221.
  ///
  /// In en, this message translates to:
  /// **'Network'**
  String get engineText0221;

  /// No description provided for @engineText0222.
  ///
  /// In en, this message translates to:
  /// **'Port'**
  String get engineText0222;

  /// No description provided for @engineText0223.
  ///
  /// In en, this message translates to:
  /// **'Protocol'**
  String get engineText0223;

  /// No description provided for @engineText0224.
  ///
  /// In en, this message translates to:
  /// **'Rule-set imported: {a} rule value(s) from {b} of {c} entries added to the custom routing lists.'**
  String engineText0224(String a, String b, String c);

  /// No description provided for @engineText0225.
  ///
  /// In en, this message translates to:
  /// **'Rule-set imported: {a} rule value(s) from {b} of {c} entries added to the custom routing lists; {d} entries were skipped ({e}).'**
  String engineText0225(String a, String b, String c, String d, String e);

  /// No description provided for @engineText0226.
  ///
  /// In en, this message translates to:
  /// **'Rule-set imported: {a} rule value(s) from {b} of {c} entries added to the custom routing lists; {d} entry was skipped ({e}).'**
  String engineText0226(String a, String b, String c, String d, String e);

  /// No description provided for @engineText0227.
  ///
  /// In en, this message translates to:
  /// **'Switching the Lantern server was not confirmed — the session is still on {a}.'**
  String engineText0227(String a);

  /// No description provided for @engineText0228.
  ///
  /// In en, this message translates to:
  /// **'The WARP identity could not be made'**
  String get engineText0228;

  /// No description provided for @engineText0229.
  ///
  /// In en, this message translates to:
  /// **'The WARP identity could not be made ({a})'**
  String engineText0229(String a);

  /// No description provided for @engineText0230.
  ///
  /// In en, this message translates to:
  /// **'The Warp ping identity could not be made ({a}) — Ping-all needs one before it can measure. Check the connection and try again.'**
  String engineText0230(String a);

  /// No description provided for @engineText0231.
  ///
  /// In en, this message translates to:
  /// **'The Warp ping identity could not be made — Ping-all needs one before it can measure. Check the connection and try again.'**
  String get engineText0231;

  /// No description provided for @engineText0232.
  ///
  /// In en, this message translates to:
  /// **'The server answered HTTP {a} ({b}) for {c} — the link may be wrong or expired.'**
  String engineText0232(String a, String b, String c);

  /// No description provided for @engineText0233.
  ///
  /// In en, this message translates to:
  /// **'The server answered HTTP {a} for {b} — the link may be wrong or expired.'**
  String engineText0233(String a, String b);

  /// No description provided for @engineText0234.
  ///
  /// In en, this message translates to:
  /// **'This config points at external files ({a}) that are not inside it. Re-export it with the certificates and keys inlined (<ca>, <cert>, <key> blocks) and import that file.'**
  String engineText0234(String a);

  /// No description provided for @engineText0235.
  ///
  /// In en, this message translates to:
  /// **'Traffic leaves through {a} ({b}).'**
  String engineText0235(String a, String b);

  /// No description provided for @engineText0236.
  ///
  /// In en, this message translates to:
  /// **'Traffic leaves through {a}.'**
  String engineText0236(String a);

  /// No description provided for @engineText0237.
  ///
  /// In en, this message translates to:
  /// **'Unsupported protocol scheme skipped: {a} — no engine in Ember serves them.'**
  String engineText0237(String a);

  /// No description provided for @engineText0238.
  ///
  /// In en, this message translates to:
  /// **'Unsupported protocol schemes skipped: {a} — no engine in Ember serves them.'**
  String engineText0238(String a);

  /// No description provided for @engineText0239.
  ///
  /// In en, this message translates to:
  /// **'Update pipeline: {a}, sorted by delay.'**
  String engineText0239(String a);

  /// No description provided for @engineText0240.
  ///
  /// In en, this message translates to:
  /// **'Update pipeline: {a}, sorted by delay; {b}.'**
  String engineText0240(String a, String b);

  /// No description provided for @engineText0241.
  ///
  /// In en, this message translates to:
  /// **'Update pipeline: {a}.'**
  String engineText0241(String a);

  /// No description provided for @engineText0242.
  ///
  /// In en, this message translates to:
  /// **'Update pipeline: {a}; {b}.'**
  String engineText0242(String a, String b);

  /// No description provided for @engineText0243.
  ///
  /// In en, this message translates to:
  /// **'core-rejected:validator-unavailable'**
  String get engineText0243;

  /// No description provided for @engineText0244.
  ///
  /// In en, this message translates to:
  /// **'core-rejected:{a}'**
  String engineText0244(String a);

  /// No description provided for @engineText0245.
  ///
  /// In en, this message translates to:
  /// **'its previous server'**
  String get engineText0245;

  /// No description provided for @engineText0246.
  ///
  /// In en, this message translates to:
  /// **'kept {a}'**
  String engineText0246(String a);

  /// No description provided for @engineText0247.
  ///
  /// In en, this message translates to:
  /// **'removed {a} duplicate'**
  String engineText0247(String a);

  /// No description provided for @engineText0248.
  ///
  /// In en, this message translates to:
  /// **'removed {a} duplicates'**
  String engineText0248(String a);

  /// No description provided for @engineText0249.
  ///
  /// In en, this message translates to:
  /// **'tested {a}'**
  String engineText0249(String a);

  /// No description provided for @engineText0250.
  ///
  /// In en, this message translates to:
  /// **'tested {a} of {b}'**
  String engineText0250(String a, String b);

  /// No description provided for @engineText0251.
  ///
  /// In en, this message translates to:
  /// **'the core did not answer the start request in time'**
  String get engineText0251;

  /// No description provided for @engineText0252.
  ///
  /// In en, this message translates to:
  /// **'the core did not answer the stop request in time'**
  String get engineText0252;

  /// No description provided for @engineText0253.
  ///
  /// In en, this message translates to:
  /// **'the engine answered, but real data did not pass through it ({a}) — the connection was not started'**
  String engineText0253(String a);

  /// No description provided for @engineText0254.
  ///
  /// In en, this message translates to:
  /// **'the engine answered, but real data did not pass through it — the connection was not started'**
  String get engineText0254;

  /// No description provided for @engineText0255.
  ///
  /// In en, this message translates to:
  /// **'the engine did not connect in time — most probes failed with: {a}'**
  String engineText0255(String a);

  /// No description provided for @engineText0256.
  ///
  /// In en, this message translates to:
  /// **'{a} Clash entries were skipped (a type Ember does not serve)'**
  String engineText0256(String a);

  /// No description provided for @engineText0257.
  ///
  /// In en, this message translates to:
  /// **'{a} Clash entry was skipped (a type Ember does not serve)'**
  String engineText0257(String a);

  /// No description provided for @engineText0258.
  ///
  /// In en, this message translates to:
  /// **'{a} arrived during the run and was left untouched'**
  String engineText0258(String a);

  /// No description provided for @engineText0259.
  ///
  /// In en, this message translates to:
  /// **'{a} arrived during the run and were left untouched'**
  String engineText0259(String a);

  /// No description provided for @engineText0260.
  ///
  /// In en, this message translates to:
  /// **'{a} config has a protocol this build does not know and was read as VLESS.'**
  String engineText0260(String a);

  /// No description provided for @engineText0261.
  ///
  /// In en, this message translates to:
  /// **'{a} config quarantined — the core cannot run it as fetched'**
  String engineText0261(String a);

  /// No description provided for @engineText0262.
  ///
  /// In en, this message translates to:
  /// **'{a} configs have a protocol this build does not know and was read as VLESS.'**
  String engineText0262(String a);

  /// No description provided for @engineText0263.
  ///
  /// In en, this message translates to:
  /// **'{a} configs quarantined — the core cannot run them as fetched'**
  String engineText0263(String a);

  /// No description provided for @engineText0264.
  ///
  /// In en, this message translates to:
  /// **'{a} duplicate WireGuard config was skipped (already in the list)'**
  String engineText0264(String a);

  /// No description provided for @engineText0265.
  ///
  /// In en, this message translates to:
  /// **'{a} duplicate WireGuard configs were skipped (already in the list)'**
  String engineText0265(String a);

  /// No description provided for @engineText0266.
  ///
  /// In en, this message translates to:
  /// **'{a} from the start of the run was no longer in the subscription'**
  String engineText0266(String a);

  /// No description provided for @engineText0267.
  ///
  /// In en, this message translates to:
  /// **'{a} from the start of the run were no longer in the subscription'**
  String engineText0267(String a);

  /// No description provided for @engineText0268.
  ///
  /// In en, this message translates to:
  /// **'{a} unreadable config line set aside ({b})'**
  String engineText0268(String a, String b);

  /// No description provided for @engineText0269.
  ///
  /// In en, this message translates to:
  /// **'{a} unreadable config lines set aside ({b})'**
  String engineText0269(String a, String b);

  /// No description provided for @engineText0270.
  ///
  /// In en, this message translates to:
  /// **'{a} unsupported protocol scheme set aside ({b})'**
  String engineText0270(String a, String b);

  /// No description provided for @engineText0271.
  ///
  /// In en, this message translates to:
  /// **'{a} unsupported protocol schemes set aside ({b})'**
  String engineText0271(String a, String b);

  /// No description provided for @engineText0272.
  ///
  /// In en, this message translates to:
  /// **'Proxy and hosting flags are not reported by this source'**
  String get engineText0272;

  /// No description provided for @engineText0273.
  ///
  /// In en, this message translates to:
  /// **'Flagged as a proxy'**
  String get engineText0273;

  /// No description provided for @engineText0274.
  ///
  /// In en, this message translates to:
  /// **'Datacenter / hosting address'**
  String get engineText0274;

  /// No description provided for @engineText0275.
  ///
  /// In en, this message translates to:
  /// **'Mobile carrier address'**
  String get engineText0275;

  /// No description provided for @engineText0276.
  ///
  /// In en, this message translates to:
  /// **'No proxy or hosting flags'**
  String get engineText0276;

  /// No description provided for @engineText0277.
  ///
  /// In en, this message translates to:
  /// **'checked just now'**
  String get engineText0277;

  /// No description provided for @engineText0278.
  ///
  /// In en, this message translates to:
  /// **'checked {a} min ago'**
  String engineText0278(String a);

  /// No description provided for @engineText0279.
  ///
  /// In en, this message translates to:
  /// **'checked {a} h ago'**
  String engineText0279(String a);

  /// No description provided for @engineText0280.
  ///
  /// In en, this message translates to:
  /// **'The check did not run.'**
  String get engineText0280;

  /// No description provided for @engineText0281.
  ///
  /// In en, this message translates to:
  /// **'All {a} services answered through this node.'**
  String engineText0281(String a);

  /// No description provided for @engineText0282.
  ///
  /// In en, this message translates to:
  /// **'No service answered — the node may be dead, or its exit blocks these sites.'**
  String get engineText0282;

  /// No description provided for @engineText0283.
  ///
  /// In en, this message translates to:
  /// **'{a} of {b} services answered through this node.'**
  String engineText0283(String a, String b);

  /// No description provided for @engineText0284.
  ///
  /// In en, this message translates to:
  /// **'Could not save the OpenVPN profile securely (device vault unavailable) — nothing was written unencrypted.'**
  String get engineText0284;

  /// No description provided for @engineText0285.
  ///
  /// In en, this message translates to:
  /// **'Imported profile'**
  String get engineText0285;

  /// No description provided for @engineText0286.
  ///
  /// In en, this message translates to:
  /// **'Another engine did not stop, so OpenVPN was not started. Disconnect it first, then connect again.'**
  String get engineText0286;

  /// No description provided for @engineText0287.
  ///
  /// In en, this message translates to:
  /// **'OpenVPN did not stop: {a}'**
  String engineText0287(String a);

  /// No description provided for @engineText0288.
  ///
  /// In en, this message translates to:
  /// **'OpenVPN did not stop — the session may still be running. Try Disconnect again.'**
  String get engineText0288;

  /// No description provided for @engineText0289.
  ///
  /// In en, this message translates to:
  /// **'auth-user-pass file ({a})'**
  String engineText0289(String a);

  /// No description provided for @engineText0290.
  ///
  /// In en, this message translates to:
  /// **'{a} file ({b})'**
  String engineText0290(String a, String b);

  /// No description provided for @engineText0291.
  ///
  /// In en, this message translates to:
  /// **'Verifying the tunnel…'**
  String get engineText0291;

  /// No description provided for @engineText0292.
  ///
  /// In en, this message translates to:
  /// **'openvpn state unavailable'**
  String get engineText0292;

  /// No description provided for @engineText0293.
  ///
  /// In en, this message translates to:
  /// **'Found {a} reachable edge(s).'**
  String engineText0293(String a);

  /// No description provided for @engineText0294.
  ///
  /// In en, this message translates to:
  /// **'No CDN edge answered — every candidate failed its TLS handshake.'**
  String get engineText0294;

  /// No description provided for @engineText0295.
  ///
  /// In en, this message translates to:
  /// **'Only {a} edge(s) answered before the list ran out.'**
  String engineText0295(String a);

  /// No description provided for @engineText0296.
  ///
  /// In en, this message translates to:
  /// **'No CDN edge answered within the scan time budget.'**
  String get engineText0296;

  /// No description provided for @engineText0297.
  ///
  /// In en, this message translates to:
  /// **'Scan time budget ran out with {a} reachable edge(s).'**
  String engineText0297(String a);

  /// No description provided for @engineText0298.
  ///
  /// In en, this message translates to:
  /// **'No CDN edges are configured to scan.'**
  String get engineText0298;

  /// No description provided for @engineText0299.
  ///
  /// In en, this message translates to:
  /// **'TLS Obfuscated SSH'**
  String get engineText0299;

  /// No description provided for @engineText0300.
  ///
  /// In en, this message translates to:
  /// **'Meek (fronted HTTP)'**
  String get engineText0300;

  /// No description provided for @engineText0301.
  ///
  /// In en, this message translates to:
  /// **'Meek (fronted QUIC)'**
  String get engineText0301;

  /// No description provided for @engineText0302.
  ///
  /// In en, this message translates to:
  /// **'Meek (unfronted HTTPS)'**
  String get engineText0302;

  /// No description provided for @engineText0303.
  ///
  /// In en, this message translates to:
  /// **'Meek (unfronted, session ticket)'**
  String get engineText0303;

  /// No description provided for @engineText0304.
  ///
  /// In en, this message translates to:
  /// **'Your saved data was written by a newer build of Ember — this build will not overwrite it.'**
  String get engineText0304;

  /// No description provided for @engineText0305.
  ///
  /// In en, this message translates to:
  /// **'Another engine did not stop, so Psiphon was not started. Disconnect it first, then connect again.'**
  String get engineText0305;

  /// No description provided for @engineText0306.
  ///
  /// In en, this message translates to:
  /// **'The previous Psiphon session did not stop, so the new one was not started.'**
  String get engineText0306;

  /// No description provided for @engineText0307.
  ///
  /// In en, this message translates to:
  /// **'Clean IP needs CDN fronting on — enable it in Psiphon settings, then run CDN edges → Test all.'**
  String get engineText0307;

  /// No description provided for @engineText0308.
  ///
  /// In en, this message translates to:
  /// **'Clean IP needs at least one reachable CDN edge — open Psiphon settings → CDN edges and run Test all.'**
  String get engineText0308;

  /// No description provided for @engineText0309.
  ///
  /// In en, this message translates to:
  /// **'Proxy server method needs an upstream proxy address.'**
  String get engineText0309;

  /// No description provided for @engineText0310.
  ///
  /// In en, this message translates to:
  /// **'connect-timeout — the Psiphon log tail:\n{a}'**
  String engineText0310(String a);

  /// No description provided for @engineText0311.
  ///
  /// In en, this message translates to:
  /// **'Psiphon reported connected, but no traffic passed through it — the connection was not started.'**
  String get engineText0311;

  /// No description provided for @engineText0312.
  ///
  /// In en, this message translates to:
  /// **'Psiphon did not stop — the session may still be running. Try Disconnect again.'**
  String get engineText0312;

  /// No description provided for @engineText0313.
  ///
  /// In en, this message translates to:
  /// **'Psiphon got stuck while starting and its process was restarted. Tap Connect to try again.'**
  String get engineText0313;

  /// No description provided for @engineText0314.
  ///
  /// In en, this message translates to:
  /// **'running past {a}s with no tunnel; the session log tail follows.'**
  String engineText0314(String a);

  /// No description provided for @engineText0315.
  ///
  /// In en, this message translates to:
  /// **'(the session log wrote nothing)'**
  String get engineText0315;

  /// No description provided for @engineText0316.
  ///
  /// In en, this message translates to:
  /// **'psiphon state unavailable'**
  String get engineText0316;

  /// No description provided for @engineText0317.
  ///
  /// In en, this message translates to:
  /// **'Direct (all protocols)'**
  String get engineText0317;

  /// No description provided for @engineText0318.
  ///
  /// In en, this message translates to:
  /// **'Conduit (via other users)'**
  String get engineText0318;

  /// No description provided for @engineText0319.
  ///
  /// In en, this message translates to:
  /// **'Panel unreachable — check the server and the panel URL.'**
  String get engineText0319;

  /// No description provided for @engineText0320.
  ///
  /// In en, this message translates to:
  /// **'Panel not found at this address — paste the full panel URL, including its path.'**
  String get engineText0320;

  /// No description provided for @engineText0321.
  ///
  /// In en, this message translates to:
  /// **'Panel login failed — check the password.'**
  String get engineText0321;

  /// No description provided for @engineText0322.
  ///
  /// In en, this message translates to:
  /// **'Too many failed logins — the panel locks for 5 minutes. Wait, then try once.'**
  String get engineText0322;

  /// No description provided for @engineText0323.
  ///
  /// In en, this message translates to:
  /// **'The panel answered in an unexpected way.'**
  String get engineText0323;

  /// No description provided for @engineText0324.
  ///
  /// In en, this message translates to:
  /// **'status payload is not a list'**
  String get engineText0324;

  /// No description provided for @engineText0325.
  ///
  /// In en, this message translates to:
  /// **'status row is not an object'**
  String get engineText0325;

  /// No description provided for @engineText0326.
  ///
  /// In en, this message translates to:
  /// **'status row name is not a panel name'**
  String get engineText0326;

  /// No description provided for @engineText0327.
  ///
  /// In en, this message translates to:
  /// **'probe payload is not an object'**
  String get engineText0327;

  /// No description provided for @engineText0328.
  ///
  /// In en, this message translates to:
  /// **'RegionHop · {a}'**
  String engineText0328(String a);

  /// No description provided for @engineText0329.
  ///
  /// In en, this message translates to:
  /// **'URnetwork did not connect in four minutes. Try again a little later.'**
  String get engineText0329;

  /// No description provided for @engineText0330.
  ///
  /// In en, this message translates to:
  /// **'The location list could not be loaded.'**
  String get engineText0330;

  /// No description provided for @engineText0331.
  ///
  /// In en, this message translates to:
  /// **'This account has no saved key — remove the account and add it again.'**
  String get engineText0331;

  /// No description provided for @engineText0332.
  ///
  /// In en, this message translates to:
  /// **'The device session could not be saved to the vault.'**
  String get engineText0332;

  /// No description provided for @engineText0333.
  ///
  /// In en, this message translates to:
  /// **'Add a URnetwork account first — Settings → URnetwork holds the accounts this engine connects with.'**
  String get engineText0333;

  /// No description provided for @engineText0334.
  ///
  /// In en, this message translates to:
  /// **'Another engine did not stop, so URnetwork was not started. Disconnect it first, then connect again.'**
  String get engineText0334;

  /// No description provided for @engineText0335.
  ///
  /// In en, this message translates to:
  /// **'The previous URnetwork session did not stop, so the new one was not started. Try Disconnect, then connect again.'**
  String get engineText0335;

  /// No description provided for @engineText0336.
  ///
  /// In en, this message translates to:
  /// **'URnetwork could not be started.'**
  String get engineText0336;

  /// No description provided for @engineText0337.
  ///
  /// In en, this message translates to:
  /// **'URnetwork connected, but no traffic has moved yet — the session is unproven.'**
  String get engineText0337;

  /// No description provided for @engineText0338.
  ///
  /// In en, this message translates to:
  /// **'URnetwork did not stop — the session is still running. Try Disconnect again.'**
  String get engineText0338;

  /// No description provided for @engineText0339.
  ///
  /// In en, this message translates to:
  /// **'ur state unavailable'**
  String get engineText0339;

  /// No description provided for @engineText0340.
  ///
  /// In en, this message translates to:
  /// **'URnetwork refused the API key — check the key for this account.'**
  String get engineText0340;

  /// No description provided for @engineText0341.
  ///
  /// In en, this message translates to:
  /// **'URnetwork is unreachable — check the connection and try again.'**
  String get engineText0341;

  /// No description provided for @engineText0342.
  ///
  /// In en, this message translates to:
  /// **'URnetwork answered in an unexpected way.'**
  String get engineText0342;

  /// No description provided for @engineText0343.
  ///
  /// In en, this message translates to:
  /// **'balance is not an object'**
  String get engineText0343;

  /// No description provided for @engineText0344.
  ///
  /// In en, this message translates to:
  /// **'proxies payload is not an object'**
  String get engineText0344;

  /// No description provided for @engineText0345.
  ///
  /// In en, this message translates to:
  /// **'locations payload is not an object'**
  String get engineText0345;

  /// No description provided for @engineText0346.
  ///
  /// In en, this message translates to:
  /// **'{a} · SOCKS'**
  String engineText0346(String a);

  /// No description provided for @engineText0347.
  ///
  /// In en, this message translates to:
  /// **'{a} · HTTP'**
  String engineText0347(String a);

  /// No description provided for @engineText0348.
  ///
  /// In en, this message translates to:
  /// **'{a} · HTTPS'**
  String engineText0348(String a);

  /// No description provided for @engineText0349.
  ///
  /// In en, this message translates to:
  /// **'createProxy needs a country or bestAvailable'**
  String get engineText0349;

  /// No description provided for @engineText0350.
  ///
  /// In en, this message translates to:
  /// **'The normal search connected — no deep search needed.'**
  String get engineText0350;

  /// No description provided for @engineText0351.
  ///
  /// In en, this message translates to:
  /// **'A deep search already ran for this attempt.'**
  String get engineText0351;

  /// No description provided for @engineText0352.
  ///
  /// In en, this message translates to:
  /// **'The normal search found candidates but none connected — a longer search would find the same candidates.'**
  String get engineText0352;

  /// No description provided for @engineText0353.
  ///
  /// In en, this message translates to:
  /// **'The normal search found nothing — a deep search (up to 3 minutes) scans more endpoints.'**
  String get engineText0353;

  /// No description provided for @engineText0354.
  ///
  /// In en, this message translates to:
  /// **'Could not resolve an endpoint for {a} — the previous peer is still in force. Check the connection and try again.'**
  String engineText0354(String a);

  /// No description provided for @engineText0355.
  ///
  /// In en, this message translates to:
  /// **'Cloudflare did not enable WARP for this account.'**
  String get engineText0355;

  /// No description provided for @engineText0356.
  ///
  /// In en, this message translates to:
  /// **'Cloudflare answered without a usable identity.'**
  String get engineText0356;

  /// No description provided for @engineText0357.
  ///
  /// In en, this message translates to:
  /// **'Mirage · ClientHello split'**
  String get engineText0357;

  /// No description provided for @engineText0358.
  ///
  /// In en, this message translates to:
  /// **'F1 · First byte alone'**
  String get engineText0358;

  /// No description provided for @engineText0359.
  ///
  /// In en, this message translates to:
  /// **'F2 · Split after 5 bytes'**
  String get engineText0359;

  /// No description provided for @engineText0360.
  ///
  /// In en, this message translates to:
  /// **'F3 · Split at 5, then 1-byte records'**
  String get engineText0360;

  /// No description provided for @engineText0361.
  ///
  /// In en, this message translates to:
  /// **'F6 · 16-byte records, 10 ms apart'**
  String get engineText0361;

  /// No description provided for @engineText0362.
  ///
  /// In en, this message translates to:
  /// **'F7 · 32-byte records, 50 ms apart'**
  String get engineText0362;

  /// No description provided for @engineText0363.
  ///
  /// In en, this message translates to:
  /// **'F8 · Two records, split in the middle'**
  String get engineText0363;

  /// No description provided for @engineText0364.
  ///
  /// In en, this message translates to:
  /// **'F9 · 300-byte record, then 32-byte records'**
  String get engineText0364;

  /// No description provided for @engineText0365.
  ///
  /// In en, this message translates to:
  /// **'F12 · 75-byte records, 15 ms apart'**
  String get engineText0365;

  /// No description provided for @engineText0366.
  ///
  /// In en, this message translates to:
  /// **'F13 · 150-byte records, 15 ms apart'**
  String get engineText0366;

  /// No description provided for @engineText0367.
  ///
  /// In en, this message translates to:
  /// **'F14 · 1-byte records, 1 ms apart'**
  String get engineText0367;

  /// No description provided for @engineText0368.
  ///
  /// In en, this message translates to:
  /// **'F15 · Split at 5, then 1-byte records, 1 ms apart'**
  String get engineText0368;

  /// No description provided for @engineText0369.
  ///
  /// In en, this message translates to:
  /// **'Z1 · Zapret multisplit (2 / 5 / 10 / 18)'**
  String get engineText0369;

  /// No description provided for @engineText0370.
  ///
  /// In en, this message translates to:
  /// **'Z1R · Zapret multisplit, randomized band'**
  String get engineText0370;

  /// No description provided for @engineText0371.
  ///
  /// In en, this message translates to:
  /// **'Z2 · Zapret split, fine records (1 / 3 / 7)'**
  String get engineText0371;

  /// No description provided for @engineText0372.
  ///
  /// In en, this message translates to:
  /// **'Z3 · Zapret feint, then splits'**
  String get engineText0372;

  /// No description provided for @engineText0373.
  ///
  /// In en, this message translates to:
  /// **'Z4 · Zapret multisplit, delayed segments'**
  String get engineText0373;

  /// No description provided for @engineText0374.
  ///
  /// In en, this message translates to:
  /// **'Z5 · Zapret multisplit, dense cuts'**
  String get engineText0374;

  /// No description provided for @engineText0375.
  ///
  /// In en, this message translates to:
  /// **'Cipher suites are set, but the core only honours them with the \"unsafe\" fingerprint. Set the fingerprint to unsafe, or clear the cipher suites.'**
  String get engineText0375;

  /// No description provided for @engineText0376.
  ///
  /// In en, this message translates to:
  /// **'This transport usually needs ALPN http/1.1 (the profile currently offers {a}).'**
  String engineText0376(String a);

  /// No description provided for @engineText0377.
  ///
  /// In en, this message translates to:
  /// **'Fingerprint looks like a certificate pin (64 hex characters) — put it in the Certificate pin field instead.'**
  String get engineText0377;

  /// No description provided for @engineText0378.
  ///
  /// In en, this message translates to:
  /// **'pool definition names unknown node: {a}'**
  String engineText0378(String a);

  /// No description provided for @engineText0379.
  ///
  /// In en, this message translates to:
  /// **'unknown pool node: {a}'**
  String engineText0379(String a);

  /// No description provided for @engineText0380.
  ///
  /// In en, this message translates to:
  /// **'node quarantined'**
  String get engineText0380;

  /// No description provided for @engineText0381.
  ///
  /// In en, this message translates to:
  /// **'balancer needs at least two servable members'**
  String get engineText0381;

  /// No description provided for @engineText0382.
  ///
  /// In en, this message translates to:
  /// **'L3 bridge applies only to WireGuard / Tailscale profiles — {a} runs on the normal path.'**
  String engineText0382(String a);

  /// No description provided for @engineText0383.
  ///
  /// In en, this message translates to:
  /// **'The WireGuard profile {a} has no private key, so the L3 bridge cannot start it.'**
  String engineText0383(String a);

  /// No description provided for @engineText0384.
  ///
  /// In en, this message translates to:
  /// **'The WireGuard profile {a} has no assigned address, so the L3 bridge cannot start it.'**
  String engineText0384(String a);

  /// No description provided for @engineText0385.
  ///
  /// In en, this message translates to:
  /// **'The WireGuard profile {a} has no peer, so the L3 bridge cannot start it.'**
  String engineText0385(String a);

  /// No description provided for @engineText0386.
  ///
  /// In en, this message translates to:
  /// **'The WireGuard profile {a} has no valid peer port, so the L3 bridge cannot start it.'**
  String engineText0386(String a);

  /// No description provided for @engineText0387.
  ///
  /// In en, this message translates to:
  /// **'The WireGuard profile {a} has an invalid AllowedIPs entry ({b}), so the L3 bridge cannot start it.'**
  String engineText0387(String a, String b);

  /// No description provided for @engineText0388.
  ///
  /// In en, this message translates to:
  /// **'The Tailscale profile {a} has no auth key, so the L3 bridge cannot start it.'**
  String engineText0388(String a);

  /// No description provided for @engineText0389.
  ///
  /// In en, this message translates to:
  /// **'stop failed: {a}'**
  String engineText0389(String a);

  /// No description provided for @engineText0390.
  ///
  /// In en, this message translates to:
  /// **'bridgeState state unavailable'**
  String get engineText0390;

  /// No description provided for @engineText0391.
  ///
  /// In en, this message translates to:
  /// **'invalid IPv4 address'**
  String get engineText0391;

  /// No description provided for @engineText0392.
  ///
  /// In en, this message translates to:
  /// **'Concord does not serve {a} profiles'**
  String engineText0392(String a);

  /// No description provided for @engineText0393.
  ///
  /// In en, this message translates to:
  /// **'the profile has no server address'**
  String get engineText0393;

  /// No description provided for @engineText0394.
  ///
  /// In en, this message translates to:
  /// **'the profile has no valid server port'**
  String get engineText0394;

  /// No description provided for @engineText0395.
  ///
  /// In en, this message translates to:
  /// **'the profile carries a finalMask Concord cannot apply'**
  String get engineText0395;

  /// No description provided for @engineText0396.
  ///
  /// In en, this message translates to:
  /// **'the profile carries a dial mode Concord cannot apply'**
  String get engineText0396;

  /// No description provided for @engineText0397.
  ///
  /// In en, this message translates to:
  /// **'the profile carries VLESS encryption Concord cannot apply'**
  String get engineText0397;

  /// No description provided for @engineText0398.
  ///
  /// In en, this message translates to:
  /// **'the profile carries a TLS certificate pin Concord cannot apply'**
  String get engineText0398;

  /// No description provided for @engineText0399.
  ///
  /// In en, this message translates to:
  /// **'the profile carries TLS certificate pins Concord cannot apply'**
  String get engineText0399;

  /// No description provided for @engineText0400.
  ///
  /// In en, this message translates to:
  /// **'the profile carries REALITY PQ verification Concord cannot apply'**
  String get engineText0400;

  /// No description provided for @engineText0401.
  ///
  /// In en, this message translates to:
  /// **'the profile carries an XDNS/XICMP mask Concord cannot apply'**
  String get engineText0401;

  /// No description provided for @engineText0402.
  ///
  /// In en, this message translates to:
  /// **'the profile dials the network gateway, which Concord cannot resolve'**
  String get engineText0402;

  /// No description provided for @engineText0403.
  ///
  /// In en, this message translates to:
  /// **'the profile carries anti-filter shaping Concord cannot apply'**
  String get engineText0403;

  /// No description provided for @engineText0404.
  ///
  /// In en, this message translates to:
  /// **'the profile is dialed through a desync hop Concord cannot apply'**
  String get engineText0404;

  /// No description provided for @engineText0405.
  ///
  /// In en, this message translates to:
  /// **'the profile forces mux, which Concord cannot apply'**
  String get engineText0405;

  /// No description provided for @engineText0406.
  ///
  /// In en, this message translates to:
  /// **'the profile carries TLS cipher suites Concord cannot apply'**
  String get engineText0406;

  /// No description provided for @engineText0407.
  ///
  /// In en, this message translates to:
  /// **'the profile carries a REALITY spiderX Concord cannot apply'**
  String get engineText0407;

  /// No description provided for @engineText0408.
  ///
  /// In en, this message translates to:
  /// **'the profile carries a gRPC authority Concord cannot apply'**
  String get engineText0408;

  /// No description provided for @engineText0409.
  ///
  /// In en, this message translates to:
  /// **'the profile carries ECH settings Concord cannot apply'**
  String get engineText0409;

  /// No description provided for @engineText0410.
  ///
  /// In en, this message translates to:
  /// **'the profile carries a TLS fingerprint Concord cannot apply'**
  String get engineText0410;

  /// No description provided for @engineText0411.
  ///
  /// In en, this message translates to:
  /// **'the profile carries ALPN settings Concord cannot apply'**
  String get engineText0411;

  /// No description provided for @engineText0412.
  ///
  /// In en, this message translates to:
  /// **'Concord does not serve the \"{a}\" security layer'**
  String engineText0412(String a);

  /// No description provided for @engineText0413.
  ///
  /// In en, this message translates to:
  /// **'Concord does not serve REALITY for {a} profiles'**
  String engineText0413(String a);

  /// No description provided for @engineText0414.
  ///
  /// In en, this message translates to:
  /// **'a REALITY profile needs its public key'**
  String get engineText0414;

  /// No description provided for @engineText0415.
  ///
  /// In en, this message translates to:
  /// **'the REALITY public key is not one Concord can apply'**
  String get engineText0415;

  /// No description provided for @engineText0416.
  ///
  /// In en, this message translates to:
  /// **'the REALITY short ID is not one Concord can apply'**
  String get engineText0416;

  /// No description provided for @engineText0417.
  ///
  /// In en, this message translates to:
  /// **'Concord does not serve REALITY over the \"{a}\" transport'**
  String engineText0417(String a);

  /// No description provided for @engineText0418.
  ///
  /// In en, this message translates to:
  /// **'Concord does not serve a TLS layer for {a} profiles'**
  String engineText0418(String a);

  /// No description provided for @engineText0419.
  ///
  /// In en, this message translates to:
  /// **'Concord does not serve the \"{a}\" transport'**
  String engineText0419(String a);

  /// No description provided for @engineText0420.
  ///
  /// In en, this message translates to:
  /// **'Concord does not serve the \"{a}\" transport for Trojan'**
  String engineText0420(String a);

  /// No description provided for @engineText0421.
  ///
  /// In en, this message translates to:
  /// **'the profile carries an h2 transport without TLS Concord cannot apply'**
  String get engineText0421;

  /// No description provided for @engineText0422.
  ///
  /// In en, this message translates to:
  /// **'the profile carries a header camouflage type Concord cannot apply'**
  String get engineText0422;

  /// No description provided for @engineText0423.
  ///
  /// In en, this message translates to:
  /// **'the profile carries transport headers Concord cannot apply'**
  String get engineText0423;

  /// No description provided for @engineText0424.
  ///
  /// In en, this message translates to:
  /// **'the profile carries WebSocket early data Concord cannot apply'**
  String get engineText0424;

  /// No description provided for @engineText0425.
  ///
  /// In en, this message translates to:
  /// **'the profile carries XHTTP extra settings Concord cannot apply'**
  String get engineText0425;

  /// No description provided for @engineText0426.
  ///
  /// In en, this message translates to:
  /// **'the profile carries XHTTP extra settings ({a}) Concord cannot apply'**
  String engineText0426(String a);

  /// No description provided for @engineText0427.
  ///
  /// In en, this message translates to:
  /// **'the profile carries an XHTTP mode Concord cannot apply'**
  String get engineText0427;

  /// No description provided for @engineText0428.
  ///
  /// In en, this message translates to:
  /// **'the profile carries a gRPC mode Concord cannot apply'**
  String get engineText0428;

  /// No description provided for @engineText0429.
  ///
  /// In en, this message translates to:
  /// **'the profile carries a gRPC service name Concord cannot apply'**
  String get engineText0429;

  /// No description provided for @engineText0430.
  ///
  /// In en, this message translates to:
  /// **'the profile carries a transport mode Concord cannot apply'**
  String get engineText0430;

  /// No description provided for @engineText0431.
  ///
  /// In en, this message translates to:
  /// **'Concord does not serve the \"{a}\" transport for Mieru'**
  String engineText0431(String a);

  /// No description provided for @engineText0432.
  ///
  /// In en, this message translates to:
  /// **'Concord does not serve the \"{a}\" transport for {b}'**
  String engineText0432(String a, String b);

  /// No description provided for @engineText0433.
  ///
  /// In en, this message translates to:
  /// **'the profile carries a flow Concord cannot apply'**
  String get engineText0433;

  /// No description provided for @engineText0434.
  ///
  /// In en, this message translates to:
  /// **'the profile carries a vision flow without TLS Concord cannot apply'**
  String get engineText0434;

  /// No description provided for @engineText0435.
  ///
  /// In en, this message translates to:
  /// **'Concord does not serve a vision flow over the \"{a}\" transport'**
  String engineText0435(String a);

  /// No description provided for @engineText0436.
  ///
  /// In en, this message translates to:
  /// **'the profile has no UUID'**
  String get engineText0436;

  /// No description provided for @engineText0437.
  ///
  /// In en, this message translates to:
  /// **'the profile UUID is not one Concord can apply'**
  String get engineText0437;

  /// No description provided for @engineText0438.
  ///
  /// In en, this message translates to:
  /// **'the profile carries a VMess cipher Concord cannot apply'**
  String get engineText0438;

  /// No description provided for @engineText0439.
  ///
  /// In en, this message translates to:
  /// **'the profile has no password'**
  String get engineText0439;

  /// No description provided for @engineText0440.
  ///
  /// In en, this message translates to:
  /// **'the profile has no TUIC password'**
  String get engineText0440;

  /// No description provided for @engineText0441.
  ///
  /// In en, this message translates to:
  /// **'the profile carries a TUIC congestion choice Concord cannot apply'**
  String get engineText0441;

  /// No description provided for @engineText0442.
  ///
  /// In en, this message translates to:
  /// **'the profile carries a TUIC UDP relay mode Concord cannot apply'**
  String get engineText0442;

  /// No description provided for @engineText0443.
  ///
  /// In en, this message translates to:
  /// **'the profile carries a TUIC heartbeat Concord cannot apply'**
  String get engineText0443;

  /// No description provided for @engineText0444.
  ///
  /// In en, this message translates to:
  /// **'the profile has no Shadowsocks method'**
  String get engineText0444;

  /// No description provided for @engineText0445.
  ///
  /// In en, this message translates to:
  /// **'Concord does not serve the Shadowsocks cipher \"{a}\"'**
  String engineText0445(String a);

  /// No description provided for @engineText0446.
  ///
  /// In en, this message translates to:
  /// **'the WireGuard profile has no key pair'**
  String get engineText0446;

  /// No description provided for @engineText0447.
  ///
  /// In en, this message translates to:
  /// **'the WireGuard keys are not ones Concord can apply'**
  String get engineText0447;

  /// No description provided for @engineText0448.
  ///
  /// In en, this message translates to:
  /// **'the SSH profile has no password or private key'**
  String get engineText0448;

  /// No description provided for @engineText0449.
  ///
  /// In en, this message translates to:
  /// **'the profile has no username'**
  String get engineText0449;

  /// No description provided for @engineText0450.
  ///
  /// In en, this message translates to:
  /// **'Concord does not serve the Hysteria2 obfs \"{a}\"'**
  String engineText0450(String a);

  /// No description provided for @engineText0451.
  ///
  /// In en, this message translates to:
  /// **'the profile carries Hysteria2 obfs without a password Concord cannot apply'**
  String get engineText0451;

  /// No description provided for @engineText0452.
  ///
  /// In en, this message translates to:
  /// **'the profile carries gecko packet sizes Concord cannot apply'**
  String get engineText0452;

  /// No description provided for @engineText0453.
  ///
  /// In en, this message translates to:
  /// **'the profile carries a Hysteria2 congestion choice Concord cannot apply'**
  String get engineText0453;

  /// No description provided for @engineText0454.
  ///
  /// In en, this message translates to:
  /// **'the profile carries a Hysteria2 port range Concord cannot apply'**
  String get engineText0454;

  /// No description provided for @engineText0455.
  ///
  /// In en, this message translates to:
  /// **'Concord does not serve Snell version {a}'**
  String engineText0455(String a);

  /// No description provided for @engineText0456.
  ///
  /// In en, this message translates to:
  /// **'Concord does not serve the Snell obfs \"{a}\"'**
  String engineText0456(String a);

  /// No description provided for @engineText0457.
  ///
  /// In en, this message translates to:
  /// **'the profile carries NaiveProxy options (insecure_concurrency) Concord cannot apply'**
  String get engineText0457;

  /// No description provided for @engineText0458.
  ///
  /// In en, this message translates to:
  /// **'the profile carries NaiveProxy options ({a}) Concord cannot apply'**
  String engineText0458(String a);

  /// No description provided for @engineText0459.
  ///
  /// In en, this message translates to:
  /// **'the Shadowsocks shadow-tls plugin has no host or password Concord can apply'**
  String get engineText0459;

  /// No description provided for @engineText0460.
  ///
  /// In en, this message translates to:
  /// **'Concord cannot apply the Shadowsocks plugin option \"{a}\"'**
  String engineText0460(String a);

  /// No description provided for @engineText0461.
  ///
  /// In en, this message translates to:
  /// **'Concord does not serve the Shadowsocks plugin \"{a}\"'**
  String engineText0461(String a);

  /// No description provided for @engineText0462.
  ///
  /// In en, this message translates to:
  /// **'Concord does not serve the Shadowsocks plugin mode \"{a}\"'**
  String engineText0462(String a);

  /// No description provided for @engineText0463.
  ///
  /// In en, this message translates to:
  /// **'Concord does not serve the Shadowsocks obfs mode \"{a}\"'**
  String engineText0463(String a);

  /// No description provided for @engineText0464.
  ///
  /// In en, this message translates to:
  /// **'the profile carries WireGuard fallback endpoints the plain-WireGuard walk dials and Concord cannot'**
  String get engineText0464;

  /// No description provided for @engineText0465.
  ///
  /// In en, this message translates to:
  /// **'the profile carries WireGuard interface extras Concord cannot apply'**
  String get engineText0465;

  /// No description provided for @engineText0466.
  ///
  /// In en, this message translates to:
  /// **'the WireGuard local address is not one Concord can apply'**
  String get engineText0466;

  /// No description provided for @engineText0467.
  ///
  /// In en, this message translates to:
  /// **'the profile carries WireGuard local addresses Concord cannot apply'**
  String get engineText0467;

  /// No description provided for @engineText0468.
  ///
  /// In en, this message translates to:
  /// **'the WireGuard allowed IPs are not ones Concord can apply'**
  String get engineText0468;

  /// No description provided for @engineText0469.
  ///
  /// In en, this message translates to:
  /// **'the WireGuard reserved bytes are not ones Concord can apply'**
  String get engineText0469;

  /// No description provided for @engineText0470.
  ///
  /// In en, this message translates to:
  /// **'the profile carries AmneziaWG parameters Concord cannot apply'**
  String get engineText0470;

  /// No description provided for @engineText0471.
  ///
  /// In en, this message translates to:
  /// **'protocol not supported by the core: {a}'**
  String engineText0471(String a);

  /// No description provided for @engineText0472.
  ///
  /// In en, this message translates to:
  /// **'Invalid JSON: {a}'**
  String engineText0472(String a);

  /// No description provided for @engineText0473.
  ///
  /// In en, this message translates to:
  /// **'Top level must be a JSON object: \"key\": ...'**
  String get engineText0473;

  /// No description provided for @engineText0474.
  ///
  /// In en, this message translates to:
  /// **'Another VPN ({a}) is active right now and holds the tunnel — Ember cannot connect until it is disconnected.'**
  String engineText0474(String a);

  /// No description provided for @engineText0475.
  ///
  /// In en, this message translates to:
  /// **'Another VPN is active right now and holds the tunnel — Ember cannot connect until it is disconnected.'**
  String get engineText0475;

  /// No description provided for @engineText0476.
  ///
  /// In en, this message translates to:
  /// **'An always-on VPN with lockdown is set in the system settings: the system blocks all traffic outside that VPN and will keep reclaiming the tunnel from Ember.'**
  String get engineText0476;

  /// No description provided for @engineText0477.
  ///
  /// In en, this message translates to:
  /// **'An always-on VPN is set in the system settings: the system may reclaim the tunnel from Ember whenever that VPN restarts.'**
  String get engineText0477;

  /// No description provided for @engineText0478.
  ///
  /// In en, this message translates to:
  /// **'Another VPN ({a}) is installed and may fight Ember for the tunnel.'**
  String engineText0478(String a);

  /// No description provided for @engineText0479.
  ///
  /// In en, this message translates to:
  /// **'The STUN test itself could not run, so the NAT type is unknown — this says nothing about whether UDP is blocked on this path.'**
  String get engineText0479;

  /// No description provided for @engineText0480.
  ///
  /// In en, this message translates to:
  /// **'Cone NAT — every STUN server saw the same mapped port, so inbound mappings are reusable ({a}).'**
  String engineText0480(String a);

  /// No description provided for @engineText0481.
  ///
  /// In en, this message translates to:
  /// **'Symmetric NAT — each STUN server saw a different mapped port, so a new mapping is made per destination ({a}).'**
  String engineText0481(String a);

  /// No description provided for @engineText0482.
  ///
  /// In en, this message translates to:
  /// **'No STUN server answered over UDP — UDP appears blocked or filtered on this path.'**
  String get engineText0482;

  /// No description provided for @engineText0483.
  ///
  /// In en, this message translates to:
  /// **'Only one STUN server answered ({a}) — not enough to tell cone from symmetric NAT.'**
  String engineText0483(String a);

  /// No description provided for @engineText0484.
  ///
  /// In en, this message translates to:
  /// **'Server answers a plain connection'**
  String get engineText0484;

  /// No description provided for @engineText0485.
  ///
  /// In en, this message translates to:
  /// **'{a}:{b} answered in {c} ms.'**
  String engineText0485(String a, String b, String c);

  /// No description provided for @engineText0486.
  ///
  /// In en, this message translates to:
  /// **'TLS handshake answers'**
  String get engineText0486;

  /// No description provided for @engineText0487.
  ///
  /// In en, this message translates to:
  /// **'The server completed a TLS handshake with this profile\'s name.'**
  String get engineText0487;

  /// No description provided for @engineText0488.
  ///
  /// In en, this message translates to:
  /// **'The TLS handshake was reset or timed out — on a filtered network this is the classic sign the server\'s name is being blocked. A fragment or ECH shape may get through.'**
  String get engineText0488;

  /// No description provided for @engineText0489.
  ///
  /// In en, this message translates to:
  /// **'A real request crosses'**
  String get engineText0489;

  /// No description provided for @engineText0490.
  ///
  /// In en, this message translates to:
  /// **'A request through this profile answered in {a} ms, resolved by the core itself.'**
  String engineText0490(String a);

  /// No description provided for @engineText0491.
  ///
  /// In en, this message translates to:
  /// **'The entry point may answer, but no real request came back through the profile. The server may be full or dead, or the session is being frozen after the handshake.'**
  String get engineText0491;

  /// No description provided for @engineText0492.
  ///
  /// In en, this message translates to:
  /// **'NAT type (STUN)'**
  String get engineText0492;

  /// No description provided for @engineText0493.
  ///
  /// In en, this message translates to:
  /// **'L3 bridge'**
  String get engineText0493;

  /// No description provided for @engineText0494.
  ///
  /// In en, this message translates to:
  /// **'L3 bridge session is up'**
  String get engineText0494;

  /// No description provided for @engineText0495.
  ///
  /// In en, this message translates to:
  /// **'The live session runs through the {a} bridge tunnel; it has no local proxy port to probe.'**
  String engineText0495(String a);

  /// No description provided for @engineText0496.
  ///
  /// In en, this message translates to:
  /// **'Traffic crosses inside the tunnel'**
  String get engineText0496;

  /// No description provided for @engineText0497.
  ///
  /// In en, this message translates to:
  /// **'The bridge has reported traffic flowing through the tunnel — the data plane is proven.'**
  String get engineText0497;

  /// No description provided for @engineText0498.
  ///
  /// In en, this message translates to:
  /// **'The bridge is up but no traffic has proven through it yet, so names and data inside the tunnel are not verified.'**
  String get engineText0498;

  /// No description provided for @engineText0499.
  ///
  /// In en, this message translates to:
  /// **'Local proxy port is open'**
  String get engineText0499;

  /// No description provided for @engineText0500.
  ///
  /// In en, this message translates to:
  /// **'The tunnel core is listening on {a}:{b}.'**
  String engineText0500(String a, String b);

  /// No description provided for @engineText0501.
  ///
  /// In en, this message translates to:
  /// **'Nothing is listening on {a}:{b} — the tunnel core is not running.'**
  String engineText0501(String a, String b);

  /// No description provided for @engineText0502.
  ///
  /// In en, this message translates to:
  /// **'Names resolve and data crosses inside the tunnel'**
  String get engineText0502;

  /// No description provided for @engineText0503.
  ///
  /// In en, this message translates to:
  /// **'A request by name answered through the tunnel in {a} ms — DNS inside the tunnel works.'**
  String engineText0503(String a);

  /// No description provided for @engineText0504.
  ///
  /// In en, this message translates to:
  /// **'The port is open but a request by name did not come back: either DNS inside the tunnel is failing or the data path is frozen.'**
  String get engineText0504;

  /// No description provided for @engineText0505.
  ///
  /// In en, this message translates to:
  /// **'Exit identity'**
  String get engineText0505;

  /// No description provided for @engineText0506.
  ///
  /// In en, this message translates to:
  /// **'Control D'**
  String get engineText0506;

  /// No description provided for @engineText0507.
  ///
  /// In en, this message translates to:
  /// **'dnsttState state unavailable'**
  String get engineText0507;

  /// No description provided for @engineText0508.
  ///
  /// In en, this message translates to:
  /// **'Stock'**
  String get engineText0508;

  /// No description provided for @engineText0509.
  ///
  /// In en, this message translates to:
  /// **'The config exactly as stored — the baseline a connect dials today.'**
  String get engineText0509;

  /// No description provided for @engineText0510.
  ///
  /// In en, this message translates to:
  /// **'TLS fragment (F12)'**
  String get engineText0510;

  /// No description provided for @engineText0511.
  ///
  /// In en, this message translates to:
  /// **'The ClientHello in 75-byte records, 15 ms apart.'**
  String get engineText0511;

  /// No description provided for @engineText0512.
  ///
  /// In en, this message translates to:
  /// **'Unsafe fingerprint + cipher suites'**
  String get engineText0512;

  /// No description provided for @engineText0513.
  ///
  /// In en, this message translates to:
  /// **'The unfilter cipher-suite order with the unsafe fingerprint. The fingerprint half does nothing on KCP transports.'**
  String get engineText0513;

  /// No description provided for @engineText0514.
  ///
  /// In en, this message translates to:
  /// **'dialMode urgent byte (oob.0)'**
  String get engineText0514;

  /// No description provided for @engineText0515.
  ///
  /// In en, this message translates to:
  /// **'An urgent byte appended to the first write.'**
  String get engineText0515;

  /// No description provided for @engineText0516.
  ///
  /// In en, this message translates to:
  /// **'Mirage ClientHello split'**
  String get engineText0516;

  /// No description provided for @engineText0517.
  ///
  /// In en, this message translates to:
  /// **'A zero-length record, a 104-byte record, then 1-byte records.'**
  String get engineText0517;

  /// No description provided for @engineText0518.
  ///
  /// In en, this message translates to:
  /// **'Fragment: first byte alone'**
  String get engineText0518;

  /// No description provided for @engineText0519.
  ///
  /// In en, this message translates to:
  /// **'The first ClientHello byte travels in its own record.'**
  String get engineText0519;

  /// No description provided for @engineText0520.
  ///
  /// In en, this message translates to:
  /// **'Fragment F2: first two bytes, then rest'**
  String get engineText0520;

  /// No description provided for @engineText0521.
  ///
  /// In en, this message translates to:
  /// **'The first two ClientHello bytes each travel in their own record, then the rest goes whole.'**
  String get engineText0521;

  /// No description provided for @engineText0522.
  ///
  /// In en, this message translates to:
  /// **'Fragment F3: small head, big tail'**
  String get engineText0522;

  /// No description provided for @engineText0523.
  ///
  /// In en, this message translates to:
  /// **'A 5-byte first record, then the remainder in one large record.'**
  String get engineText0523;

  /// No description provided for @engineText0524.
  ///
  /// In en, this message translates to:
  /// **'Fragment F6: many medium cuts'**
  String get engineText0524;

  /// No description provided for @engineText0525.
  ///
  /// In en, this message translates to:
  /// **'The ClientHello cut into a run of 64-byte records.'**
  String get engineText0525;

  /// No description provided for @engineText0526.
  ///
  /// In en, this message translates to:
  /// **'Fragment F7: progressive cuts'**
  String get engineText0526;

  /// No description provided for @engineText0527.
  ///
  /// In en, this message translates to:
  /// **'Records grow as they go — 10, 50, 100, then 200 bytes each.'**
  String get engineText0527;

  /// No description provided for @engineText0528.
  ///
  /// In en, this message translates to:
  /// **'Fragment F8: record-pair chop'**
  String get engineText0528;

  /// No description provided for @engineText0529.
  ///
  /// In en, this message translates to:
  /// **'The head of the ClientHello cut two bytes at a time.'**
  String get engineText0529;

  /// No description provided for @engineText0530.
  ///
  /// In en, this message translates to:
  /// **'Fragment F9: SNI-length probe'**
  String get engineText0530;

  /// No description provided for @engineText0531.
  ///
  /// In en, this message translates to:
  /// **'Even 24-byte records across the name region.'**
  String get engineText0531;

  /// No description provided for @engineText0532.
  ///
  /// In en, this message translates to:
  /// **'Fragment F13: slow drip'**
  String get engineText0532;

  /// No description provided for @engineText0533.
  ///
  /// In en, this message translates to:
  /// **'8-byte records sent 50 ms apart, so the hello arrives as a slow drip.'**
  String get engineText0533;

  /// No description provided for @engineText0534.
  ///
  /// In en, this message translates to:
  /// **'Fragment F14: big first record'**
  String get engineText0534;

  /// No description provided for @engineText0535.
  ///
  /// In en, this message translates to:
  /// **'A 512-byte first record, then a 64-byte one.'**
  String get engineText0535;

  /// No description provided for @engineText0536.
  ///
  /// In en, this message translates to:
  /// **'Fragment F15: two-record split'**
  String get engineText0536;

  /// No description provided for @engineText0537.
  ///
  /// In en, this message translates to:
  /// **'The hello split into two 100-byte records.'**
  String get engineText0537;

  /// No description provided for @engineText0538.
  ///
  /// In en, this message translates to:
  /// **'Zapret multisplit'**
  String get engineText0538;

  /// No description provided for @engineText0539.
  ///
  /// In en, this message translates to:
  /// **'Zapret-style desync: the ClientHello cut at 2, 5, 10 and 18 bytes, so no single record boundary reveals the whole name.'**
  String get engineText0539;

  /// No description provided for @engineText0540.
  ///
  /// In en, this message translates to:
  /// **'Zapret multisplit, randomized'**
  String get engineText0540;

  /// No description provided for @engineText0541.
  ///
  /// In en, this message translates to:
  /// **'Zapret-style desync with per-connection random cut positions around the multisplit geometry — the pattern changes every time it connects.'**
  String get engineText0541;

  /// No description provided for @engineText0542.
  ///
  /// In en, this message translates to:
  /// **'Zapret split, fine records'**
  String get engineText0542;

  /// No description provided for @engineText0543.
  ///
  /// In en, this message translates to:
  /// **'Zapret-style desync: cuts at 1, 3 and 7 bytes, then the rest travels whole.'**
  String get engineText0543;

  /// No description provided for @engineText0544.
  ///
  /// In en, this message translates to:
  /// **'Zapret feint, then splits'**
  String get engineText0544;

  /// No description provided for @engineText0545.
  ///
  /// In en, this message translates to:
  /// **'A zero-length first record — the fragmenter\'s stand-in for Zapret\'s fake first packet — then splits at 2 and 104 bytes.'**
  String get engineText0545;

  /// No description provided for @engineText0546.
  ///
  /// In en, this message translates to:
  /// **'Zapret multisplit, delayed'**
  String get engineText0546;

  /// No description provided for @engineText0547.
  ///
  /// In en, this message translates to:
  /// **'Zapret-style desync: the multisplit cuts at 2, 5, 10 and 18 bytes, with a 10 ms pause between segments so each cut leaves as its own TCP segment instead of merging into one write.'**
  String get engineText0547;

  /// No description provided for @engineText0548.
  ///
  /// In en, this message translates to:
  /// **'Zapret multisplit, dense cuts'**
  String get engineText0548;

  /// No description provided for @engineText0549.
  ///
  /// In en, this message translates to:
  /// **'Zapret-style desync: cuts repeated across the whole name — at 1, 3, 6, 10, 15, 21, 28 and 36 bytes — so no small reassembly window holds the whole SNI.'**
  String get engineText0549;

  /// No description provided for @engineText0550.
  ///
  /// In en, this message translates to:
  /// **'Zapret engine: SNI multisplit'**
  String get engineText0550;

  /// No description provided for @engineText0551.
  ///
  /// In en, this message translates to:
  /// **'The Zapret desync engine (ciadpi) as a local proxy: the server dial crosses it, and it cuts the ClientHello into segments at SNI+2 and SNI+5.'**
  String get engineText0551;

  /// No description provided for @engineText0552.
  ///
  /// In en, this message translates to:
  /// **'Zapret engine: TLS record split'**
  String get engineText0552;

  /// No description provided for @engineText0553.
  ///
  /// In en, this message translates to:
  /// **'The Zapret engine splits the ClientHello into separate TLS records inside the SNI (at SNI+3) — valid TLS layering the filter cannot join.'**
  String get engineText0553;

  /// No description provided for @engineText0554.
  ///
  /// In en, this message translates to:
  /// **'Zapret engine: fake first packet'**
  String get engineText0554;

  /// No description provided for @engineText0555.
  ///
  /// In en, this message translates to:
  /// **'The Zapret engine sends a fake first segment carrying a decoy name (www.google.com) with a dying TTL, then the real handshake — the filter reads the decoy, the segment never arrives.'**
  String get engineText0555;

  /// No description provided for @engineText0556.
  ///
  /// In en, this message translates to:
  /// **'Zapret engine: disorder'**
  String get engineText0556;

  /// No description provided for @engineText0557.
  ///
  /// In en, this message translates to:
  /// **'The Zapret engine sends the segment under the SNI cut last; the stack restores the order, the filter\'s window closes first.'**
  String get engineText0557;

  /// No description provided for @engineText0558.
  ///
  /// In en, this message translates to:
  /// **'Zapret engine: out-of-band byte'**
  String get engineText0558;

  /// No description provided for @engineText0559.
  ///
  /// In en, this message translates to:
  /// **'The Zapret engine sends one byte at the SNI cut as TCP urgent (out-of-band) data, which stream reassemblers on the path drop.'**
  String get engineText0559;

  /// No description provided for @engineText0560.
  ///
  /// In en, this message translates to:
  /// **'Zapret engine: disorder + OOB'**
  String get engineText0560;

  /// No description provided for @engineText0561.
  ///
  /// In en, this message translates to:
  /// **'The Zapret engine combines disorder with the out-of-band byte at the SNI cut.'**
  String get engineText0561;

  /// No description provided for @engineText0562.
  ///
  /// In en, this message translates to:
  /// **'Mixed-case SNI'**
  String get engineText0562;

  /// No description provided for @engineText0563.
  ///
  /// In en, this message translates to:
  /// **'The server name sent in MiXeD case, which byte-exact filters miss.'**
  String get engineText0563;

  /// No description provided for @engineText0564.
  ///
  /// In en, this message translates to:
  /// **'Encrypted ClientHello, using Cloudflare\'s public ECH keys.'**
  String get engineText0564;

  /// No description provided for @engineText0565.
  ///
  /// In en, this message translates to:
  /// **'Unfilter shape'**
  String get engineText0565;

  /// No description provided for @engineText0566.
  ///
  /// In en, this message translates to:
  /// **'The unfilter fingerprint, cipher order and hello mask together.'**
  String get engineText0566;

  /// No description provided for @engineText0567.
  ///
  /// In en, this message translates to:
  /// **'TCP noise'**
  String get engineText0567;

  /// No description provided for @engineText0568.
  ///
  /// In en, this message translates to:
  /// **'Freedom noise packets ahead of UDP traffic — in this core they are sent only for UDP destinations, so a TCP profile sees no change from this strategy.'**
  String get engineText0568;

  /// No description provided for @engineText0569.
  ///
  /// In en, this message translates to:
  /// **'The strategy feed answered HTTP {a} — try again later.'**
  String engineText0569(String a);

  /// No description provided for @engineText0570.
  ///
  /// In en, this message translates to:
  /// **'The strategy feed is too large to accept safely.'**
  String get engineText0570;

  /// No description provided for @engineText0571.
  ///
  /// In en, this message translates to:
  /// **'Could not reach the strategy feed — check your connection and try again.'**
  String get engineText0571;

  /// No description provided for @engineText0572.
  ///
  /// In en, this message translates to:
  /// **'The strategy feed is not valid JSON.'**
  String get engineText0572;

  /// No description provided for @engineText0573.
  ///
  /// In en, this message translates to:
  /// **'The strategy feed is not a strategy document.'**
  String get engineText0573;

  /// No description provided for @engineText0574.
  ///
  /// In en, this message translates to:
  /// **'The strategy feed uses format version {a}, which this build cannot read — update the app to receive new strategies.'**
  String engineText0574(String a);

  /// No description provided for @engineText0575.
  ///
  /// In en, this message translates to:
  /// **'The strategy feed is missing its strategy list.'**
  String get engineText0575;

  /// No description provided for @engineText0576.
  ///
  /// In en, this message translates to:
  /// **'No profiles to choose from.'**
  String get engineText0576;

  /// No description provided for @engineText0577.
  ///
  /// In en, this message translates to:
  /// **'No delay-test results on this network yet — run a delay test first.'**
  String get engineText0577;

  /// No description provided for @engineText0578.
  ///
  /// In en, this message translates to:
  /// **'Every tested profile failed its last delay tests on this network — no safe pick.'**
  String get engineText0578;

  /// No description provided for @engineText0579.
  ///
  /// In en, this message translates to:
  /// **'{a} ({b}/{c}) is the fastest stable on this network — {d} good tests, about {e} ms.'**
  String engineText0579(String a, String b, String c, String d, String e);

  /// No description provided for @engineText0580.
  ///
  /// In en, this message translates to:
  /// **'builder output'**
  String get engineText0580;

  /// No description provided for @engineText0581.
  ///
  /// In en, this message translates to:
  /// **'stream-settings completion'**
  String get engineText0581;

  /// No description provided for @engineText0582.
  ///
  /// In en, this message translates to:
  /// **'DNS injection'**
  String get engineText0582;

  /// No description provided for @engineText0583.
  ///
  /// In en, this message translates to:
  /// **'mux application'**
  String get engineText0583;

  /// No description provided for @engineText0584.
  ///
  /// In en, this message translates to:
  /// **'fragment application'**
  String get engineText0584;

  /// No description provided for @engineText0585.
  ///
  /// In en, this message translates to:
  /// **'balancer wrap'**
  String get engineText0585;

  /// No description provided for @engineText0586.
  ///
  /// In en, this message translates to:
  /// **'underlay/dialerProxy chaining'**
  String get engineText0586;

  /// No description provided for @engineText0587.
  ///
  /// In en, this message translates to:
  /// **'stats section'**
  String get engineText0587;

  /// No description provided for @engineText0588.
  ///
  /// In en, this message translates to:
  /// **'server-name resolve stamp'**
  String get engineText0588;

  /// No description provided for @engineText0589.
  ///
  /// In en, this message translates to:
  /// **'(effective config unavailable)'**
  String get engineText0589;

  /// No description provided for @engineText0590.
  ///
  /// In en, this message translates to:
  /// **'(effective config has no dns/routing/sniffing sections)'**
  String get engineText0590;

  /// No description provided for @engineText0591.
  ///
  /// In en, this message translates to:
  /// **'No engine in Ember serves {a} yet.'**
  String engineText0591(String a);

  /// No description provided for @engineText0592.
  ///
  /// In en, this message translates to:
  /// **'Its Shadowsocks plugin ({a}) cannot be applied by the bundled core.'**
  String engineText0592(String a);

  /// No description provided for @engineText0593.
  ///
  /// In en, this message translates to:
  /// **'Default source 1'**
  String get engineText0593;

  /// No description provided for @engineText0594.
  ///
  /// In en, this message translates to:
  /// **'Default source 2'**
  String get engineText0594;

  /// No description provided for @engineText0595.
  ///
  /// In en, this message translates to:
  /// **'{a}: endpoint {b} is a local/private address — it cannot be a public server.'**
  String engineText0595(String a, String b);

  /// No description provided for @engineText0596.
  ///
  /// In en, this message translates to:
  /// **'{a}: endpoint {b} is a public DNS resolver address — a known DNS-carriage trap shape.'**
  String engineText0596(String a, String b);

  /// No description provided for @engineText0597.
  ///
  /// In en, this message translates to:
  /// **'A link carries a \"{a}\" parameter — a device identifier payload; it was not imported into any field.'**
  String engineText0597(String a);

  /// No description provided for @engineText0598.
  ///
  /// In en, this message translates to:
  /// **'DNS does not resolve — try the managed DNS-over-TCP / DNSCrypt shapes in Settings, or the DPI Lab.'**
  String get engineText0598;

  /// No description provided for @engineText0599.
  ///
  /// In en, this message translates to:
  /// **'TCP never connects — the endpoint is unreachable or reset; try another config, or the SNI scan for a whitelisted front.'**
  String get engineText0599;

  /// No description provided for @engineText0600.
  ///
  /// In en, this message translates to:
  /// **'TLS is reset mid-handshake — the classic SNI filter signature; run the DPI Lab or enable a scanned SNI front.'**
  String get engineText0600;

  /// No description provided for @engineText0601.
  ///
  /// In en, this message translates to:
  /// **'Handshake answers, then freezes — the carrier handshake-then-freeze signature; run the DPI Lab and try its winning shape, or lower the tunnel MTU.'**
  String get engineText0601;

  /// No description provided for @engineText0602.
  ///
  /// In en, this message translates to:
  /// **'Small requests pass but bulk stalls — likely MTU black-holing; enable Auto MTU discovery or set 1400/1280.'**
  String get engineText0602;

  /// No description provided for @engineText0603.
  ///
  /// In en, this message translates to:
  /// **'No specific signature matched — see the session journal.'**
  String get engineText0603;

  /// No description provided for @engineText0604.
  ///
  /// In en, this message translates to:
  /// **'the connect-config answer is too large to import safely'**
  String get engineText0604;

  /// No description provided for @engineText0605.
  ///
  /// In en, this message translates to:
  /// **'The Lantern server at {a} did not answer in time. Check your connection and try again.'**
  String engineText0605(String a);

  /// No description provided for @engineText0606.
  ///
  /// In en, this message translates to:
  /// **'TLS handshake with the Lantern server at {a}:{b} failed, so the config could not be fetched securely.'**
  String engineText0606(String a, String b);

  /// No description provided for @engineText0607.
  ///
  /// In en, this message translates to:
  /// **'Could not fetch the config from the Lantern server at {a}:{b}: {c}'**
  String engineText0607(String a, String b, String c);

  /// No description provided for @engineText0608.
  ///
  /// In en, this message translates to:
  /// **'The server rejected this link\'s access token (HTTP {a}). These links expire — get a fresh one and try again.'**
  String engineText0608(String a);

  /// No description provided for @engineText0609.
  ///
  /// In en, this message translates to:
  /// **'The Lantern server answered HTTP {a}; no config was imported.'**
  String engineText0609(String a);

  /// No description provided for @engineText0610.
  ///
  /// In en, this message translates to:
  /// **'The Lantern server returned a response that was not valid JSON; no config was imported.'**
  String get engineText0610;

  /// No description provided for @engineText0611.
  ///
  /// In en, this message translates to:
  /// **'The Lantern server returned an unexpected response; no config was imported.'**
  String get engineText0611;

  /// No description provided for @engineText0612.
  ///
  /// In en, this message translates to:
  /// **'The Lantern server response has no outbounds; no config was imported.'**
  String get engineText0612;

  /// No description provided for @engineText0613.
  ///
  /// In en, this message translates to:
  /// **'The Shadowsocks config from this Lantern server is incomplete (missing server, method or password); nothing was imported.'**
  String get engineText0613;

  /// No description provided for @engineText0614.
  ///
  /// In en, this message translates to:
  /// **'This Lantern server did not return a Shadowsocks config, so it cannot be imported into the V2Ray engine.'**
  String get engineText0614;

  /// No description provided for @engineText0615.
  ///
  /// In en, this message translates to:
  /// **'{a} imported config(s) disable TLS certificate verification (allowInsecure) — anyone on the path could impersonate those servers.'**
  String engineText0615(String a);

  /// No description provided for @engineText0616.
  ///
  /// In en, this message translates to:
  /// **'Not a Mieru config.'**
  String get engineText0616;

  /// No description provided for @engineText0617.
  ///
  /// In en, this message translates to:
  /// **'This Mieru config has no server.'**
  String get engineText0617;

  /// No description provided for @engineText0618.
  ///
  /// In en, this message translates to:
  /// **'This Mieru config has no valid server port.'**
  String get engineText0618;

  /// No description provided for @engineText0619.
  ///
  /// In en, this message translates to:
  /// **'This Mieru config has transport \"{a}\"; the client speaks tcp or udp.'**
  String engineText0619(String a);

  /// No description provided for @engineText0620.
  ///
  /// In en, this message translates to:
  /// **'This Mieru config has no username.'**
  String get engineText0620;

  /// No description provided for @engineText0621.
  ///
  /// In en, this message translates to:
  /// **'This Mieru config has no password.'**
  String get engineText0621;

  /// No description provided for @engineText0622.
  ///
  /// In en, this message translates to:
  /// **'olcrtcState state unavailable'**
  String get engineText0622;

  /// No description provided for @engineText0623.
  ///
  /// In en, this message translates to:
  /// **'Provider DNS bootstrap target {a} stayed silent for its share of the lookup budget; trying the next address.'**
  String engineText0623(String a);

  /// No description provided for @engineText0624.
  ///
  /// In en, this message translates to:
  /// **'provider DNS answer too large'**
  String get engineText0624;

  /// No description provided for @engineText0625.
  ///
  /// In en, this message translates to:
  /// **'Kill switch on — traffic is blocked. Reconnecting in '**
  String get engineText0625;

  /// No description provided for @engineText0626.
  ///
  /// In en, this message translates to:
  /// **'Connection dropped — reconnecting in '**
  String get engineText0626;

  /// No description provided for @engineText0627.
  ///
  /// In en, this message translates to:
  /// **'{a}s (attempt {b} of {c}).'**
  String engineText0627(String a, String b, String c);

  /// No description provided for @engineText0628.
  ///
  /// In en, this message translates to:
  /// **'Auto-reconnect gave up after {a} attempts — tap Connect to try again.'**
  String engineText0628(String a);

  /// No description provided for @engineText0629.
  ///
  /// In en, this message translates to:
  /// **' Traffic stays blocked until you disconnect.'**
  String get engineText0629;

  /// No description provided for @engineText0630.
  ///
  /// In en, this message translates to:
  /// **'Xray path: per-rule HTTPS/SVCB blocking is not expressible — the vendored XTLS v26.11.1 DNS server entries carry no query-type field (config_builder.dart _dnsSection) and the only qtype knob, the dns outbound nonIPQuery, is global. The flag compiles on the sing-box DNS path only.'**
  String get engineText0630;

  /// No description provided for @engineText0631.
  ///
  /// In en, this message translates to:
  /// **'Rule \"{a}\": a branch with no conditions would match everything and was not emitted.'**
  String engineText0631(String a);

  /// No description provided for @engineText0632.
  ///
  /// In en, this message translates to:
  /// **'Rule \"{a}\": {b}'**
  String engineText0632(String a, String b);

  /// No description provided for @engineText0633.
  ///
  /// In en, this message translates to:
  /// **'Rule \"{a}\": HTTPS/SVCB blocking skips the negated domain \"{b}\" — a negated domain has no finite scope.'**
  String engineText0633(String a, String b);

  /// No description provided for @engineText0634.
  ///
  /// In en, this message translates to:
  /// **'Rule \"{a}\": HTTPS/SVCB blocking skips \"{b}\" — only plain domains can be scoped.'**
  String engineText0634(String a, String b);

  /// No description provided for @engineText0635.
  ///
  /// In en, this message translates to:
  /// **'A condition group nested deeper than one level was dropped — the builder nests one level only.'**
  String get engineText0635;

  /// No description provided for @engineText0636.
  ///
  /// In en, this message translates to:
  /// **'Two \"{a}\" conditions in one AND group cannot both be expressed (a field list is an OR in the core rule); the branch was dropped.'**
  String engineText0636(String a);

  /// No description provided for @engineText0637.
  ///
  /// In en, this message translates to:
  /// **'A NOT network condition covering both tcp and udp matches nothing.'**
  String get engineText0637;

  /// No description provided for @engineText0638.
  ///
  /// In en, this message translates to:
  /// **'A NOT protocol condition covering every sniffed protocol matches nothing.'**
  String get engineText0638;

  /// No description provided for @engineText0639.
  ///
  /// In en, this message translates to:
  /// **'A NOT {a} condition cannot be expressed — the core rule has no negation and the complement is not a finite list. The branch was dropped.'**
  String engineText0639(String a);

  /// No description provided for @engineText0640.
  ///
  /// In en, this message translates to:
  /// **'A NOT ip condition over \"{a}\" cannot be expressed — only plain IPv4 addresses and CIDRs have a finite complement. The branch was dropped.'**
  String engineText0640(String a);

  /// No description provided for @engineText0641.
  ///
  /// In en, this message translates to:
  /// **'rule #{a}: {b}'**
  String engineText0641(String a, String b);

  /// No description provided for @engineText0642.
  ///
  /// In en, this message translates to:
  /// **'the document holds no rule list (expected a JSON array, or an object with a \"rules\" list)'**
  String get engineText0642;

  /// No description provided for @engineText0643.
  ///
  /// In en, this message translates to:
  /// **'the entry is not a JSON object'**
  String get engineText0643;

  /// No description provided for @engineText0644.
  ///
  /// In en, this message translates to:
  /// **'rule type \"{a}\" is not a field rule'**
  String engineText0644(String a);

  /// No description provided for @engineText0645.
  ///
  /// In en, this message translates to:
  /// **'balancer rules have no Ember equivalent'**
  String get engineText0645;

  /// No description provided for @engineText0646.
  ///
  /// In en, this message translates to:
  /// **'the rule names no outboundTag'**
  String get engineText0646;

  /// No description provided for @engineText0647.
  ///
  /// In en, this message translates to:
  /// **'outbound \"{a}\" is not one of Ember’s direct / proxy / block rule targets'**
  String engineText0647(String a);

  /// No description provided for @engineText0648.
  ///
  /// In en, this message translates to:
  /// **'the rule carries no domains or IPs'**
  String get engineText0648;

  /// No description provided for @engineText0649.
  ///
  /// In en, this message translates to:
  /// **'the rule mixes domains and IPs in one entry; Ember keeps them in separate lists — split it in the source and import again'**
  String get engineText0649;

  /// No description provided for @engineText0650.
  ///
  /// In en, this message translates to:
  /// **'IP rules can only target direct in Ember (there is no proxy/block IP list)'**
  String get engineText0650;

  /// No description provided for @engineText0651.
  ///
  /// In en, this message translates to:
  /// **'That rule-set is not valid JSON — check the link or the pasted text.'**
  String get engineText0651;

  /// No description provided for @engineText0652.
  ///
  /// In en, this message translates to:
  /// **'That rule-set is too large — a routing rule-set is a small JSON document, so this answer was refused instead of being read into memory.'**
  String get engineText0652;

  /// No description provided for @engineText0653.
  ///
  /// In en, this message translates to:
  /// **'Sandbox test passed'**
  String get engineText0653;

  /// No description provided for @engineText0654.
  ///
  /// In en, this message translates to:
  /// **'Sandbox test failed'**
  String get engineText0654;

  /// No description provided for @engineText0655.
  ///
  /// In en, this message translates to:
  /// **'The config did not answer.'**
  String get engineText0655;

  /// No description provided for @engineText0656.
  ///
  /// In en, this message translates to:
  /// **'The config answered, but the connection did not hold for 5 seconds — it may drop under filtering.'**
  String get engineText0656;

  /// No description provided for @engineText0657.
  ///
  /// In en, this message translates to:
  /// **'Delay, hold and exit all checked out in the isolated test.'**
  String get engineText0657;

  /// No description provided for @engineText0658.
  ///
  /// In en, this message translates to:
  /// **'This scan connects directly, outside the tunnel: your network can see the server addresses and names being tested.'**
  String get engineText0658;

  /// No description provided for @engineText0659.
  ///
  /// In en, this message translates to:
  /// **'Google Play'**
  String get engineText0659;

  /// No description provided for @engineText0660.
  ///
  /// In en, this message translates to:
  /// **'Store pages, app downloads and Play services.'**
  String get engineText0660;

  /// No description provided for @engineText0661.
  ///
  /// In en, this message translates to:
  /// **'Video pages and thumbnails.'**
  String get engineText0661;

  /// No description provided for @engineText0662.
  ///
  /// In en, this message translates to:
  /// **'The Instagram web and app endpoints named in-tree.'**
  String get engineText0662;

  /// No description provided for @engineText0663.
  ///
  /// In en, this message translates to:
  /// **'Telegram web domains. The apps mostly use IP endpoints, which a domain rule cannot cover.'**
  String get engineText0663;

  /// No description provided for @engineText0664.
  ///
  /// In en, this message translates to:
  /// **'Google search and the main Google site.'**
  String get engineText0664;

  /// No description provided for @engineText0665.
  ///
  /// In en, this message translates to:
  /// **'GitHub web and its main host.'**
  String get engineText0665;

  /// No description provided for @engineText0666.
  ///
  /// In en, this message translates to:
  /// **'The X web endpoint named in-tree.'**
  String get engineText0666;

  /// No description provided for @engineText0667.
  ///
  /// In en, this message translates to:
  /// **'Session froze after {a} s'**
  String engineText0667(String a);

  /// No description provided for @engineText0668.
  ///
  /// In en, this message translates to:
  /// **'Small traffic passed, then nothing came back — the classic MTU black-hole sign. Retry with a lowered MTU ({a} instead of {b}).'**
  String engineText0668(String a, String b);

  /// No description provided for @engineText0669.
  ///
  /// In en, this message translates to:
  /// **'unsafe fingerprint + cipher suites'**
  String get engineText0669;

  /// No description provided for @engineText0670.
  ///
  /// In en, this message translates to:
  /// **'{a} state unavailable'**
  String engineText0670(String a);

  /// No description provided for @engineText0671.
  ///
  /// In en, this message translates to:
  /// **'This {a} config has no valid server port.'**
  String engineText0671(String a);

  /// No description provided for @engineText0672.
  ///
  /// In en, this message translates to:
  /// **'This TUIC config has no UUID.'**
  String get engineText0672;

  /// No description provided for @engineText0673.
  ///
  /// In en, this message translates to:
  /// **'This TUIC config has no server.'**
  String get engineText0673;

  /// No description provided for @engineText0674.
  ///
  /// In en, this message translates to:
  /// **'This AnyTLS config has no password.'**
  String get engineText0674;

  /// No description provided for @engineText0675.
  ///
  /// In en, this message translates to:
  /// **'This AnyTLS config has no server.'**
  String get engineText0675;

  /// No description provided for @engineText0676.
  ///
  /// In en, this message translates to:
  /// **'This Snell config has no key (PSK).'**
  String get engineText0676;

  /// No description provided for @engineText0677.
  ///
  /// In en, this message translates to:
  /// **'This Snell config has no server.'**
  String get engineText0677;

  /// No description provided for @engineText0678.
  ///
  /// In en, this message translates to:
  /// **'This Snell config has version {a}; the engine loads versions 1-4.'**
  String engineText0678(String a);

  /// No description provided for @engineText0679.
  ///
  /// In en, this message translates to:
  /// **'This Snell config has obfs \"{a}\"; the engine loads http or tls.'**
  String engineText0679(String a);

  /// No description provided for @engineText0680.
  ///
  /// In en, this message translates to:
  /// **'This Snell config has an obfs host but no obfs mode.'**
  String get engineText0680;

  /// No description provided for @engineText0681.
  ///
  /// In en, this message translates to:
  /// **'This NaiveProxy config has no server.'**
  String get engineText0681;

  /// No description provided for @engineText0682.
  ///
  /// In en, this message translates to:
  /// **'This Shadowsocks config has no ShadowTLS plugin.'**
  String get engineText0682;

  /// No description provided for @engineText0683.
  ///
  /// In en, this message translates to:
  /// **'This Shadowsocks config has no server.'**
  String get engineText0683;

  /// No description provided for @engineText0684.
  ///
  /// In en, this message translates to:
  /// **'This Shadowsocks config has no method.'**
  String get engineText0684;

  /// No description provided for @engineText0685.
  ///
  /// In en, this message translates to:
  /// **'This ShadowTLS config has no handshake host (the plugin\'s host= value).'**
  String get engineText0685;

  /// No description provided for @engineText0686.
  ///
  /// In en, this message translates to:
  /// **'This ShadowTLS config has no password (the plugin\'s password= value).'**
  String get engineText0686;

  /// No description provided for @engineText0687.
  ///
  /// In en, this message translates to:
  /// **'This Hysteria2 config has no server.'**
  String get engineText0687;

  /// No description provided for @engineText0688.
  ///
  /// In en, this message translates to:
  /// **'This Tailscale config has no auth key. Add one in the editor.'**
  String get engineText0688;

  /// No description provided for @engineText0689.
  ///
  /// In en, this message translates to:
  /// **'This OpenConnect config has no server.'**
  String get engineText0689;

  /// No description provided for @engineText0690.
  ///
  /// In en, this message translates to:
  /// **'This OpenConnect config has no username.'**
  String get engineText0690;

  /// No description provided for @engineText0691.
  ///
  /// In en, this message translates to:
  /// **'This SSH config has no server.'**
  String get engineText0691;

  /// No description provided for @engineText0692.
  ///
  /// In en, this message translates to:
  /// **'This SSH config has no credential. Add a password or a private key in the editor.'**
  String get engineText0692;

  /// No description provided for @engineText0693.
  ///
  /// In en, this message translates to:
  /// **'{a} is not a sing-box protocol.'**
  String engineText0693(String a);

  /// No description provided for @engineText0694.
  ///
  /// In en, this message translates to:
  /// **'fingerprint \"{a}\" (not one the engine accepts)'**
  String engineText0694(String a);

  /// No description provided for @engineText0695.
  ///
  /// In en, this message translates to:
  /// **'ech (query form; the engine takes a base64 list)'**
  String get engineText0695;

  /// No description provided for @engineText0696.
  ///
  /// In en, this message translates to:
  /// **'Name contains “{a}”'**
  String engineText0696(String a);

  /// No description provided for @engineText0697.
  ///
  /// In en, this message translates to:
  /// **'Server contains “{a}”'**
  String engineText0697(String a);

  /// No description provided for @engineText0698.
  ///
  /// In en, this message translates to:
  /// **'Latency ≤ {a} ms'**
  String engineText0698(String a);

  /// No description provided for @engineText0699.
  ///
  /// In en, this message translates to:
  /// **'The subscription address could not be found — this network may be blocking name lookups.'**
  String get engineText0699;

  /// No description provided for @engineText0700.
  ///
  /// In en, this message translates to:
  /// **'Check the link for typos, or try again after connecting. If it keeps failing, pin the host under Settings → Custom DNS hosts.'**
  String get engineText0700;

  /// No description provided for @engineText0701.
  ///
  /// In en, this message translates to:
  /// **'The subscription server’s certificate is not trusted — it may be self-signed, expired, or issued for another name.'**
  String get engineText0701;

  /// No description provided for @engineText0702.
  ///
  /// In en, this message translates to:
  /// **'If you trust this panel, use “trust this certificate” on the add sheet to pin it for this subscription only, then refresh again.'**
  String get engineText0702;

  /// No description provided for @engineText0703.
  ///
  /// In en, this message translates to:
  /// **'The subscription server took too long to answer.'**
  String get engineText0703;

  /// No description provided for @engineText0704.
  ///
  /// In en, this message translates to:
  /// **'The network may be slow or blocking the connection. Try again after connecting, or enable the resilient download so the refresh can ride the running tunnel.'**
  String get engineText0704;

  /// No description provided for @engineText0705.
  ///
  /// In en, this message translates to:
  /// **'The subscription server is having trouble (HTTP {a}) — the link itself is probably fine.'**
  String engineText0705(String a);

  /// No description provided for @engineText0706.
  ///
  /// In en, this message translates to:
  /// **'Wait a little and refresh again.'**
  String get engineText0706;

  /// No description provided for @engineText0707.
  ///
  /// In en, this message translates to:
  /// **'The subscription server refused the link (HTTP {a}) — it may be wrong, expired or revoked.'**
  String engineText0707(String a);

  /// No description provided for @engineText0708.
  ///
  /// In en, this message translates to:
  /// **'Copy a fresh subscription link from your panel and update the stored one, then refresh.'**
  String get engineText0708;

  /// No description provided for @engineText0709.
  ///
  /// In en, this message translates to:
  /// **'The server answered, but what came back was not a readable subscription.'**
  String get engineText0709;

  /// No description provided for @engineText0710.
  ///
  /// In en, this message translates to:
  /// **'Use the panel’s subscription (/sub/) link rather than a Clash or sing-box link, then refresh again.'**
  String get engineText0710;

  /// No description provided for @engineText0711.
  ///
  /// In en, this message translates to:
  /// **'That is not a subscription link.'**
  String get engineText0711;

  /// No description provided for @engineText0712.
  ///
  /// In en, this message translates to:
  /// **'The subscription server could not be reached — the network may be blocking it.'**
  String get engineText0712;

  /// No description provided for @engineText0713.
  ///
  /// In en, this message translates to:
  /// **'Try again after connecting, or enable the resilient download so the refresh can ride the running tunnel.'**
  String get engineText0713;

  /// No description provided for @engineText0714.
  ///
  /// In en, this message translates to:
  /// **'No tunnel is running, so the resilient download has no tunnel to ride.'**
  String get engineText0714;

  /// No description provided for @engineText0715.
  ///
  /// In en, this message translates to:
  /// **'fetchSubscriptionResilient needs a transport'**
  String get engineText0715;

  /// No description provided for @engineText0716.
  ///
  /// In en, this message translates to:
  /// **'The subscription server answered with an empty body.'**
  String get engineText0716;

  /// No description provided for @engineText0717.
  ///
  /// In en, this message translates to:
  /// **'The server returned a web page, not a subscription — the link may be expired or need a sign-in. Check the link.'**
  String get engineText0717;

  /// No description provided for @engineText0718.
  ///
  /// In en, this message translates to:
  /// **'The server returned a Clash config. Ember reads link subscriptions — use the panel’s subscription (/sub/) link instead of the Clash one.'**
  String get engineText0718;

  /// No description provided for @engineText0719.
  ///
  /// In en, this message translates to:
  /// **'The server returned a sing-box config. Ember reads link subscriptions — use the panel’s subscription (/sub/) link instead of the sing-box one.'**
  String get engineText0719;

  /// No description provided for @engineText0720.
  ///
  /// In en, this message translates to:
  /// **'The server returned JSON Ember cannot read as a subscription — use the panel’s subscription (/sub/) link.'**
  String get engineText0720;

  /// No description provided for @engineText0721.
  ///
  /// In en, this message translates to:
  /// **'The subscription held no configs Ember can read.'**
  String get engineText0721;

  /// No description provided for @engineText0722.
  ///
  /// In en, this message translates to:
  /// **'The certificate of {a} is not trusted — it is self-signed, expired, or issued for another name.'**
  String engineText0722(String a);

  /// No description provided for @engineText0723.
  ///
  /// In en, this message translates to:
  /// **'The server at {a} took too long to answer.'**
  String engineText0723(String a);

  /// No description provided for @engineText0724.
  ///
  /// In en, this message translates to:
  /// **'Could not resolve {a} on this network — check the address, or pin the host under Settings → Custom DNS hosts.'**
  String engineText0724(String a);

  /// No description provided for @engineText0725.
  ///
  /// In en, this message translates to:
  /// **'Could not reach {a}: {b}'**
  String engineText0725(String a, String b);

  /// No description provided for @engineText0726.
  ///
  /// In en, this message translates to:
  /// **'Fetch from {a} failed: {b}'**
  String engineText0726(String a, String b);

  /// No description provided for @engineText0727.
  ///
  /// In en, this message translates to:
  /// **'Subscription fetch failed: {a}'**
  String engineText0727(String a);

  /// No description provided for @engineText0728.
  ///
  /// In en, this message translates to:
  /// **'Line {a}: write headers as \"Name: value\" — this line has no colon.'**
  String engineText0728(String a);

  /// No description provided for @engineText0729.
  ///
  /// In en, this message translates to:
  /// **'Line {a}: \"{b}\" is not a valid header name.'**
  String engineText0729(String a, String b);

  /// No description provided for @engineText0730.
  ///
  /// In en, this message translates to:
  /// **'Line {a}: User-Agent is set by the app and cannot be changed here.'**
  String engineText0730(String a);

  /// No description provided for @engineText0731.
  ///
  /// In en, this message translates to:
  /// **'Line {a}: \"{b}\" has no value after the colon.'**
  String engineText0731(String a, String b);

  /// No description provided for @engineText0732.
  ///
  /// In en, this message translates to:
  /// **'At most 10 extra headers — remove some lines.'**
  String get engineText0732;

  /// No description provided for @engineText0733.
  ///
  /// In en, this message translates to:
  /// **'v2go — All verified'**
  String get engineText0733;

  /// No description provided for @engineText0734.
  ///
  /// In en, this message translates to:
  /// **'Every config that passed the publisher’s last hourly live test.'**
  String get engineText0734;

  /// No description provided for @engineText0735.
  ///
  /// In en, this message translates to:
  /// **'v2go — Cloudflare only'**
  String get engineText0735;

  /// No description provided for @engineText0736.
  ///
  /// In en, this message translates to:
  /// **'Only configs whose endpoint is a Cloudflare address.'**
  String get engineText0736;

  /// No description provided for @engineText0737.
  ///
  /// In en, this message translates to:
  /// **'v2go — VLESS only'**
  String get engineText0737;

  /// No description provided for @engineText0738.
  ///
  /// In en, this message translates to:
  /// **'The verified pool, VLESS configs only.'**
  String get engineText0738;

  /// No description provided for @engineText0739.
  ///
  /// In en, this message translates to:
  /// **'v2go — VMess only'**
  String get engineText0739;

  /// No description provided for @engineText0740.
  ///
  /// In en, this message translates to:
  /// **'The verified pool, VMess configs only.'**
  String get engineText0740;

  /// No description provided for @engineText0741.
  ///
  /// In en, this message translates to:
  /// **'v2go — Trojan only'**
  String get engineText0741;

  /// No description provided for @engineText0742.
  ///
  /// In en, this message translates to:
  /// **'The verified pool, Trojan configs only.'**
  String get engineText0742;

  /// No description provided for @engineText0743.
  ///
  /// In en, this message translates to:
  /// **'v2go — Shadowsocks only'**
  String get engineText0743;

  /// No description provided for @engineText0744.
  ///
  /// In en, this message translates to:
  /// **'The verified pool, Shadowsocks configs only.'**
  String get engineText0744;

  /// No description provided for @engineText0745.
  ///
  /// In en, this message translates to:
  /// **'v2go — Hysteria2 only'**
  String get engineText0745;

  /// No description provided for @engineText0746.
  ///
  /// In en, this message translates to:
  /// **'The verified pool, Hysteria2 configs only.'**
  String get engineText0746;

  /// No description provided for @engineText0747.
  ///
  /// In en, this message translates to:
  /// **'That address is plain http and was not confirmed for cleartext — the fetch was refused before any request was sent.'**
  String get engineText0747;

  /// No description provided for @engineText0748.
  ///
  /// In en, this message translates to:
  /// **'The server answered a redirect (HTTP {a}) with no destination — the link may be wrong or expired.'**
  String engineText0748(String a);

  /// No description provided for @engineText0749.
  ///
  /// In en, this message translates to:
  /// **'The server redirected too many times — the link may be wrong or expired.'**
  String get engineText0749;

  /// No description provided for @engineText0750.
  ///
  /// In en, this message translates to:
  /// **'The server answered a redirect (HTTP {a}) that would turn this {b} into a GET — that was refused rather than silently changing the request.'**
  String engineText0750(String a, String b);

  /// No description provided for @engineText0751.
  ///
  /// In en, this message translates to:
  /// **'That subscription is too large to import safely (over 16 MB of configs).'**
  String get engineText0751;

  /// No description provided for @engineText0752.
  ///
  /// In en, this message translates to:
  /// **'confirmation-retested {a} failed'**
  String engineText0752(String a);

  /// No description provided for @engineText0753.
  ///
  /// In en, this message translates to:
  /// **'deleted {a} dead'**
  String engineText0753(String a);

  /// No description provided for @engineText0754.
  ///
  /// In en, this message translates to:
  /// **'Could not resolve {a} — the profile keeps its hostname and resolves at connect time.'**
  String engineText0754(String a);

  /// No description provided for @engineText0755.
  ///
  /// In en, this message translates to:
  /// **'not a Sudoku profile'**
  String get engineText0755;

  /// No description provided for @engineText0756.
  ///
  /// In en, this message translates to:
  /// **'A Sudoku profile needs a server address.'**
  String get engineText0756;

  /// No description provided for @engineText0757.
  ///
  /// In en, this message translates to:
  /// **'A Sudoku profile needs a valid server port.'**
  String get engineText0757;

  /// No description provided for @engineText0758.
  ///
  /// In en, this message translates to:
  /// **'A Sudoku profile needs its key (a password or a keypair).'**
  String get engineText0758;

  /// No description provided for @engineText0759.
  ///
  /// In en, this message translates to:
  /// **'Sudoku AEAD method \"{a}\" is not one the engine accepts (chacha20-poly1305, aes-128-gcm, none).'**
  String engineText0759(String a);

  /// No description provided for @engineText0760.
  ///
  /// In en, this message translates to:
  /// **'Sudoku table type \"{a}\" is not one the engine accepts.'**
  String engineText0760(String a);

  /// No description provided for @engineText0761.
  ///
  /// In en, this message translates to:
  /// **'Sudoku padding minimum is above its maximum.'**
  String get engineText0761;

  /// No description provided for @engineText0762.
  ///
  /// In en, this message translates to:
  /// **'not a TrustTunnel profile'**
  String get engineText0762;

  /// No description provided for @engineText0763.
  ///
  /// In en, this message translates to:
  /// **'A TrustTunnel profile needs a server address.'**
  String get engineText0763;

  /// No description provided for @engineText0764.
  ///
  /// In en, this message translates to:
  /// **'A TrustTunnel profile needs a valid server port.'**
  String get engineText0764;

  /// No description provided for @engineText0765.
  ///
  /// In en, this message translates to:
  /// **'A TrustTunnel profile needs a username.'**
  String get engineText0765;

  /// No description provided for @engineText0766.
  ///
  /// In en, this message translates to:
  /// **'A TrustTunnel profile needs a password.'**
  String get engineText0766;

  /// No description provided for @engineText0767.
  ///
  /// In en, this message translates to:
  /// **'A TrustTunnel profile addressed by IP needs a server name (SNI) — the endpoint routes by it.'**
  String get engineText0767;

  /// No description provided for @engineText0768.
  ///
  /// In en, this message translates to:
  /// **'TrustTunnel QUIC congestion control \"{a}\" is not one the engine accepts (bbr, cubic, reno).'**
  String engineText0768(String a);

  /// No description provided for @engineText0769.
  ///
  /// In en, this message translates to:
  /// **'subscription_url (not fetched)'**
  String get engineText0769;

  /// No description provided for @engineText0770.
  ///
  /// In en, this message translates to:
  /// **'anti_dpi (no effect on HTTP/3)'**
  String get engineText0770;

  /// No description provided for @engineText0771.
  ///
  /// In en, this message translates to:
  /// **'quic_congestion_control (HTTP/2 session)'**
  String get engineText0771;

  /// No description provided for @engineText0772.
  ///
  /// In en, this message translates to:
  /// **'skip_verification + certificate both set (contradictory)'**
  String get engineText0772;

  /// No description provided for @engineText0773.
  ///
  /// In en, this message translates to:
  /// **'fingerprint (no uTLS on HTTP/3)'**
  String get engineText0773;

  /// No description provided for @engineText0774.
  ///
  /// In en, this message translates to:
  /// **'fingerprint \"{a}\" (not one the engine accepts; chrome used)'**
  String engineText0774(String a);

  /// No description provided for @engineText0775.
  ///
  /// In en, this message translates to:
  /// **'warpState state unavailable'**
  String get engineText0775;

  /// No description provided for @engineText0776.
  ///
  /// In en, this message translates to:
  /// **'{a}: preparing its identity failed; its scan was still tried'**
  String engineText0776(String a);

  /// No description provided for @engineText0777.
  ///
  /// In en, this message translates to:
  /// **'{a}: pinned {b}'**
  String engineText0777(String a, String b);

  /// No description provided for @engineText0778.
  ///
  /// In en, this message translates to:
  /// **'{a}: the scan was interrupted, so its previous result was not pinned'**
  String engineText0778(String a);

  /// No description provided for @engineText0779.
  ///
  /// In en, this message translates to:
  /// **'{a}: the scan found no endpoint'**
  String engineText0779(String a);

  /// No description provided for @engineText0780.
  ///
  /// In en, this message translates to:
  /// **'{a}: the scan could not run'**
  String engineText0780(String a);

  /// No description provided for @engineText0781.
  ///
  /// In en, this message translates to:
  /// **'WireGuard leg: pinned {a}'**
  String engineText0781(String a);

  /// No description provided for @engineText0782.
  ///
  /// In en, this message translates to:
  /// **'WireGuard leg: no endpoint answered'**
  String get engineText0782;

  /// No description provided for @engineText0783.
  ///
  /// In en, this message translates to:
  /// **'WireGuard leg: the scan could not run'**
  String get engineText0783;

  /// No description provided for @engineText0784.
  ///
  /// In en, this message translates to:
  /// **'no [Interface] section'**
  String get engineText0784;

  /// No description provided for @engineText0785.
  ///
  /// In en, this message translates to:
  /// **'the [Interface] section has no PrivateKey'**
  String get engineText0785;

  /// No description provided for @engineText0786.
  ///
  /// In en, this message translates to:
  /// **'no [Peer] section'**
  String get engineText0786;

  /// No description provided for @engineText0787.
  ///
  /// In en, this message translates to:
  /// **'no usable [Peer] (each needs PublicKey and Endpoint)'**
  String get engineText0787;

  /// No description provided for @engineText0788.
  ///
  /// In en, this message translates to:
  /// **'empty signature value'**
  String get engineText0788;

  /// No description provided for @engineText0789.
  ///
  /// In en, this message translates to:
  /// **'expected a <tag>'**
  String get engineText0789;

  /// No description provided for @engineText0790.
  ///
  /// In en, this message translates to:
  /// **'unterminated tag'**
  String get engineText0790;

  /// No description provided for @engineText0791.
  ///
  /// In en, this message translates to:
  /// **'<b> needs a 0x hex value'**
  String get engineText0791;

  /// No description provided for @engineText0792.
  ///
  /// In en, this message translates to:
  /// **'<b> value is not hex'**
  String get engineText0792;

  /// No description provided for @engineText0793.
  ///
  /// In en, this message translates to:
  /// **'<r> needs a size up to 1000'**
  String get engineText0793;

  /// No description provided for @engineText0794.
  ///
  /// In en, this message translates to:
  /// **'<t> takes no parameter'**
  String get engineText0794;

  /// No description provided for @engineText0795.
  ///
  /// In en, this message translates to:
  /// **'<c> takes no parameter'**
  String get engineText0795;

  /// No description provided for @engineText0796.
  ///
  /// In en, this message translates to:
  /// **'<wt> needs up to 5000 ms'**
  String get engineText0796;

  /// No description provided for @engineText0797.
  ///
  /// In en, this message translates to:
  /// **'unknown tag <{a}>'**
  String engineText0797(String a);

  /// No description provided for @engineText0798.
  ///
  /// In en, this message translates to:
  /// **'not a WireGuard key'**
  String get engineText0798;

  /// No description provided for @engineText0799.
  ///
  /// In en, this message translates to:
  /// **'a WireGuard key is 32 bytes'**
  String get engineText0799;

  /// No description provided for @engineText0800.
  ///
  /// In en, this message translates to:
  /// **'wstunnelState state unavailable'**
  String get engineText0800;

  /// No description provided for @engineText0801.
  ///
  /// In en, this message translates to:
  /// **'cannot grow a Profile list by length'**
  String get engineText0801;

  /// No description provided for @engineText0802.
  ///
  /// In en, this message translates to:
  /// **'Failed {a} times on this network (quarantine)'**
  String engineText0802(String a);

  /// No description provided for @engineText0803.
  ///
  /// In en, this message translates to:
  /// **'The disconnect could not be confirmed, so {a} was not done — the session may still be live. Disconnect manually, then try again.'**
  String engineText0803(String a);

  /// No description provided for @engineText0804.
  ///
  /// In en, this message translates to:
  /// **'Provider DNS did not pin {a} — the subscription carries no DNS.'**
  String engineText0804(String a);

  /// No description provided for @engineText0805.
  ///
  /// In en, this message translates to:
  /// **'Provider DNS did not pin {a} — connected through the tunnel DNS instead.'**
  String engineText0805(String a);

  /// No description provided for @engineText0806.
  ///
  /// In en, this message translates to:
  /// **'server name lookup'**
  String get engineText0806;

  /// No description provided for @engineText0807.
  ///
  /// In en, this message translates to:
  /// **'the on-device lookup failed twice'**
  String get engineText0807;

  /// No description provided for @engineText0808.
  ///
  /// In en, this message translates to:
  /// **'The saved data was damaged and could not be read, so this section started fresh.'**
  String get engineText0808;

  /// No description provided for @engineText0809.
  ///
  /// In en, this message translates to:
  /// **'Your saved data was written by a newer build of Ember. This build will not overwrite it — update the app to use it.'**
  String get engineText0809;

  /// No description provided for @engineText0810.
  ///
  /// In en, this message translates to:
  /// **'The saved data was not in the expected format, so this section started fresh. The original file was left untouched.'**
  String get engineText0810;

  /// No description provided for @engineText0811.
  ///
  /// In en, this message translates to:
  /// **'the previous session ended without a clean disconnect'**
  String get engineText0811;

  /// No description provided for @engineText0812.
  ///
  /// In en, this message translates to:
  /// **'no usable config in the pasted text'**
  String get engineText0812;

  /// No description provided for @engineText0813.
  ///
  /// In en, this message translates to:
  /// **'That rule-set link is not a valid URL.'**
  String get engineText0813;

  /// No description provided for @engineText0814.
  ///
  /// In en, this message translates to:
  /// **'The rule-set server answered HTTP {a}.'**
  String engineText0814(String a);

  /// No description provided for @engineText0815.
  ///
  /// In en, this message translates to:
  /// **'Rule-set import failed: {a}'**
  String engineText0815(String a);

  /// No description provided for @engineText0816.
  ///
  /// In en, this message translates to:
  /// **'That text looks like a WireGuard config, but it is not valid — nothing was imported'**
  String get engineText0816;

  /// No description provided for @engineText0817.
  ///
  /// In en, this message translates to:
  /// **'Lantern import failed: {a}'**
  String engineText0817(String a);

  /// No description provided for @engineText0818.
  ///
  /// In en, this message translates to:
  /// **'A subscription link was skipped: it uses unencrypted http. Add it from the Subscriptions tab if you want to confirm it there.'**
  String get engineText0818;

  /// No description provided for @engineText0819.
  ///
  /// In en, this message translates to:
  /// **'the subscription server'**
  String get engineText0819;

  /// No description provided for @engineText0820.
  ///
  /// In en, this message translates to:
  /// **'A subscription link could not be fetched.'**
  String get engineText0820;

  /// No description provided for @engineText0821.
  ///
  /// In en, this message translates to:
  /// **'1 duplicate was skipped (already in the list)'**
  String get engineText0821;

  /// No description provided for @engineText0822.
  ///
  /// In en, this message translates to:
  /// **'{a} duplicates were skipped (already in the list)'**
  String engineText0822(String a);

  /// No description provided for @engineText0823.
  ///
  /// In en, this message translates to:
  /// **'1 line could not be read: {a}'**
  String engineText0823(String a);

  /// No description provided for @engineText0824.
  ///
  /// In en, this message translates to:
  /// **'{a} lines could not be read (first: {b})'**
  String engineText0824(String a, String b);

  /// No description provided for @engineText0825.
  ///
  /// In en, this message translates to:
  /// **'Ping sweep: no answer in {a} consecutive sweeps'**
  String engineText0825(String a);

  /// No description provided for @engineText0826.
  ///
  /// In en, this message translates to:
  /// **'A connection is starting from this subscription — wait for it to finish, then refresh.'**
  String get engineText0826;

  /// No description provided for @engineText0827.
  ///
  /// In en, this message translates to:
  /// **'a subscription'**
  String get engineText0827;

  /// No description provided for @engineText0828.
  ///
  /// In en, this message translates to:
  /// **'Paste the account’s API key first.'**
  String get engineText0828;

  /// No description provided for @engineText0829.
  ///
  /// In en, this message translates to:
  /// **'The API key could not be stored in the device vault.'**
  String get engineText0829;

  /// No description provided for @engineText0830.
  ///
  /// In en, this message translates to:
  /// **'the account removal'**
  String get engineText0830;

  /// No description provided for @engineText0831.
  ///
  /// In en, this message translates to:
  /// **'No API key is stored for this account — remove it and add it again with its key.'**
  String get engineText0831;

  /// No description provided for @engineText0832.
  ///
  /// In en, this message translates to:
  /// **'A connection is starting from this account — wait for it to finish, then refresh.'**
  String get engineText0832;

  /// No description provided for @engineText0833.
  ///
  /// In en, this message translates to:
  /// **'the proxy deletion'**
  String get engineText0833;

  /// No description provided for @engineText0834.
  ///
  /// In en, this message translates to:
  /// **'the subscription deletion'**
  String get engineText0834;

  /// No description provided for @engineText0835.
  ///
  /// In en, this message translates to:
  /// **'the profile deletion'**
  String get engineText0835;

  /// No description provided for @engineText0836.
  ///
  /// In en, this message translates to:
  /// **'The proxy ports were reset to {a}/{b} (the backup pair was not usable).'**
  String engineText0836(String a, String b);

  /// No description provided for @engineText0837.
  ///
  /// In en, this message translates to:
  /// **'The tunnel MTU was clamped to {a}.'**
  String engineText0837(String a);

  /// No description provided for @engineText0838.
  ///
  /// In en, this message translates to:
  /// **'the session has not answered a proof yet (dialer: {a})'**
  String engineText0838(String a);

  /// No description provided for @engineText0839.
  ///
  /// In en, this message translates to:
  /// **'the session has not answered a proof yet (failed at the {a} stage, dialer: {b})'**
  String engineText0839(String a, String b);

  /// No description provided for @engineText0840.
  ///
  /// In en, this message translates to:
  /// **'state read timed out'**
  String get engineText0840;

  /// No description provided for @engineText0841.
  ///
  /// In en, this message translates to:
  /// **'DNSCrypt proxy'**
  String get engineText0841;

  /// No description provided for @engineText0842.
  ///
  /// In en, this message translates to:
  /// **'Zapret desync proxy'**
  String get engineText0842;

  /// No description provided for @engineText0843.
  ///
  /// In en, this message translates to:
  /// **'Adaptive failover gave up after 3 switches — the tunnel is still not answering.'**
  String get engineText0843;

  /// No description provided for @engineText0844.
  ///
  /// In en, this message translates to:
  /// **'Fallback group: the tunnel stopped answering and no profile is available to switch to.'**
  String get engineText0844;

  /// No description provided for @engineText0845.
  ///
  /// In en, this message translates to:
  /// **'Fallback group: the tunnel stopped answering and no other member in its group — or anywhere else — is available to switch to.'**
  String get engineText0845;

  /// No description provided for @engineText0846.
  ///
  /// In en, this message translates to:
  /// **'Fallback group: switching to {a} failed.'**
  String engineText0846(String a);

  /// No description provided for @engineText0847.
  ///
  /// In en, this message translates to:
  /// **'The previous engine did not stop, so the new connection was not started. Disconnect it first, then connect again.'**
  String get engineText0847;

  /// No description provided for @engineText0848.
  ///
  /// In en, this message translates to:
  /// **'The tunnel did not stop, so the lowered-MTU retry was not started.'**
  String get engineText0848;

  /// No description provided for @engineText0849.
  ///
  /// In en, this message translates to:
  /// **'Priority failover: recovered to {a}, earlier in the group list.'**
  String engineText0849(String a);

  /// No description provided for @engineText0850.
  ///
  /// In en, this message translates to:
  /// **'No direct baseline yet — the leak check cannot compare this session. It is captured when no session runs.'**
  String get engineText0850;

  /// No description provided for @engineText0851.
  ///
  /// In en, this message translates to:
  /// **'The exit address ({a}) is the same as your direct connection — traffic may be escaping the tunnel.'**
  String engineText0851(String a);

  /// No description provided for @engineText0852.
  ///
  /// In en, this message translates to:
  /// **'the session exit equals the direct address'**
  String get engineText0852;

  /// No description provided for @engineText0853.
  ///
  /// In en, this message translates to:
  /// **'the TLS handshake was reset or timed out'**
  String get engineText0853;

  /// No description provided for @engineText0854.
  ///
  /// In en, this message translates to:
  /// **'Underlay set to Psiphon: the next V2Ray session will run over a Psiphon tunnel.'**
  String get engineText0854;

  /// No description provided for @engineText0855.
  ///
  /// In en, this message translates to:
  /// **'Underlay set to Warp: the next V2Ray session will run over the EmberWarp core.'**
  String get engineText0855;

  /// No description provided for @engineText0856.
  ///
  /// In en, this message translates to:
  /// **'Underlay set to DNSTT: the next V2Ray session will run over the DNS tunnel.'**
  String get engineText0856;

  /// No description provided for @engineText0857.
  ///
  /// In en, this message translates to:
  /// **'Underlay set to OLCRTC: the next V2Ray session will run over a WebRTC video-call tunnel.'**
  String get engineText0857;

  /// No description provided for @engineText0858.
  ///
  /// In en, this message translates to:
  /// **'Underlay off: the next V2Ray session connects directly.'**
  String get engineText0858;

  /// No description provided for @engineText0859.
  ///
  /// In en, this message translates to:
  /// **'start-failed: {a}'**
  String engineText0859(String a);

  /// No description provided for @engineText0860.
  ///
  /// In en, this message translates to:
  /// **'The AmneziaWG session for {a} ended before it carried traffic — this session runs as plain WireGuard, without obfuscation.'**
  String engineText0860(String a);

  /// No description provided for @engineText0861.
  ///
  /// In en, this message translates to:
  /// **'A switch is already in progress.'**
  String get engineText0861;

  /// No description provided for @engineText0862.
  ///
  /// In en, this message translates to:
  /// **'{a} cannot connect.'**
  String engineText0862(String a);

  /// No description provided for @engineText0863.
  ///
  /// In en, this message translates to:
  /// **'The session is served by the sing-box sidecar — switching needs a full reconnect.'**
  String get engineText0863;

  /// No description provided for @engineText0864.
  ///
  /// In en, this message translates to:
  /// **'The live session runs on the L3 bridge — switching needs a full reconnect.'**
  String get engineText0864;

  /// No description provided for @engineText0865.
  ///
  /// In en, this message translates to:
  /// **'There is no live session to switch.'**
  String get engineText0865;

  /// No description provided for @engineText0866.
  ///
  /// In en, this message translates to:
  /// **'Already on {a}.'**
  String engineText0866(String a);

  /// No description provided for @engineText0867.
  ///
  /// In en, this message translates to:
  /// **'The tunnel is not running — a switch needs a live session.'**
  String get engineText0867;

  /// No description provided for @engineText0868.
  ///
  /// In en, this message translates to:
  /// **'The session is a standalone WARP session — switching needs a full reconnect.'**
  String get engineText0868;

  /// No description provided for @engineText0869.
  ///
  /// In en, this message translates to:
  /// **'The network gateway is unavailable — the switch to {a} cannot dial.'**
  String engineText0869(String a);

  /// No description provided for @engineText0870.
  ///
  /// In en, this message translates to:
  /// **'The switch needs a different ByeDPI hop — a full reconnect restarts it.'**
  String get engineText0870;

  /// No description provided for @engineText0871.
  ///
  /// In en, this message translates to:
  /// **'A DPI Lab run is active — the automatic switch stands down until it finishes.'**
  String get engineText0871;

  /// No description provided for @engineText0872.
  ///
  /// In en, this message translates to:
  /// **'The core did not take the new config for {a}.'**
  String engineText0872(String a);

  /// No description provided for @engineText0873.
  ///
  /// In en, this message translates to:
  /// **'The session state could not be read while proving the switch to {a}.'**
  String engineText0873(String a);

  /// No description provided for @engineText0874.
  ///
  /// In en, this message translates to:
  /// **'The core stopped while proving the switch to {a}.'**
  String engineText0874(String a);

  /// No description provided for @engineText0875.
  ///
  /// In en, this message translates to:
  /// **'Switched to {a} — connection kept.'**
  String engineText0875(String a);

  /// No description provided for @engineText0876.
  ///
  /// In en, this message translates to:
  /// **'Switched to {a} — not answering yet.'**
  String engineText0876(String a);

  /// No description provided for @engineText0877.
  ///
  /// In en, this message translates to:
  /// **'Switch to {a} failed ({b}); falling back to a full reconnect.'**
  String engineText0877(String a, String b);

  /// No description provided for @engineText0878.
  ///
  /// In en, this message translates to:
  /// **'Switch to {a} failed; the tunnel did not start.'**
  String engineText0878(String a);

  /// No description provided for @engineText0879.
  ///
  /// In en, this message translates to:
  /// **'{a}: confirmed — the real check loaded YouTube through the strategy in {b} ms (quick test {c} ms, probes {d} / {e} / {f} ms).'**
  String engineText0879(
    String a,
    String b,
    String c,
    String d,
    String e,
    String f,
  );

  /// No description provided for @engineText0880.
  ///
  /// In en, this message translates to:
  /// **'{a}: answered the quick test ({b} ms) but the real check could not run — nothing is proven about this strategy.'**
  String engineText0880(String a, String b);

  /// No description provided for @engineText0881.
  ///
  /// In en, this message translates to:
  /// **'{a}: answered in {b} ms but the session froze (probes {c} / {d} / {e} ms).'**
  String engineText0881(String a, String b, String c, String d, String e);

  /// No description provided for @engineText0882.
  ///
  /// In en, this message translates to:
  /// **'{a}: answered in {b} ms but the confirmation round could not run — nothing is proven about this strategy.'**
  String engineText0882(String a, String b);

  /// No description provided for @engineText0883.
  ///
  /// In en, this message translates to:
  /// **'{a}: no answer.'**
  String engineText0883(String a);

  /// No description provided for @engineText0884.
  ///
  /// In en, this message translates to:
  /// **'froze in confirmation'**
  String get engineText0884;

  /// No description provided for @engineText0885.
  ///
  /// In en, this message translates to:
  /// **'failed the real check'**
  String get engineText0885;

  /// No description provided for @engineText0886.
  ///
  /// In en, this message translates to:
  /// **'its real check could not run'**
  String get engineText0886;

  /// No description provided for @engineText0887.
  ///
  /// In en, this message translates to:
  /// **'its confirmation could not run'**
  String get engineText0887;

  /// No description provided for @engineText0888.
  ///
  /// In en, this message translates to:
  /// **'Strategy updates wait until the Lab run finishes.'**
  String get engineText0888;

  /// No description provided for @engineText0889.
  ///
  /// In en, this message translates to:
  /// **'The feed carried no usable strategies — your {a} installed ones were kept.'**
  String engineText0889(String a);

  /// No description provided for @engineText0890.
  ///
  /// In en, this message translates to:
  /// **'The feed validated but carries no strategies yet.'**
  String get engineText0890;

  /// No description provided for @engineText0891.
  ///
  /// In en, this message translates to:
  /// **'The strategy update failed — try again later.'**
  String get engineText0891;

  /// No description provided for @engineText0892.
  ///
  /// In en, this message translates to:
  /// **'Fallback group: {a} failed, connected via {b}.'**
  String engineText0892(String a, String b);

  /// No description provided for @engineText0893.
  ///
  /// In en, this message translates to:
  /// **'Fallback group: {a} failed and no other member in its group connected.'**
  String engineText0893(String a);

  /// No description provided for @engineText0894.
  ///
  /// In en, this message translates to:
  /// **'The {a} start was superseded.'**
  String engineText0894(String a);

  /// No description provided for @engineText0895.
  ///
  /// In en, this message translates to:
  /// **'The {a} stopped while starting.'**
  String engineText0895(String a);

  /// No description provided for @engineText0896.
  ///
  /// In en, this message translates to:
  /// **'the sidecar did not open its listener in time'**
  String get engineText0896;

  /// No description provided for @engineText0897.
  ///
  /// In en, this message translates to:
  /// **'The {a} did not open its listener in time.'**
  String engineText0897(String a);

  /// No description provided for @engineText0898.
  ///
  /// In en, this message translates to:
  /// **'The Concord engine could not start.'**
  String get engineText0898;

  /// No description provided for @engineText0899.
  ///
  /// In en, this message translates to:
  /// **'The Sudoku engine could not start.'**
  String get engineText0899;

  /// No description provided for @engineText0900.
  ///
  /// In en, this message translates to:
  /// **'The TrustTunnel engine could not start.'**
  String get engineText0900;

  /// No description provided for @engineText0901.
  ///
  /// In en, this message translates to:
  /// **'The Mieru client could not start.'**
  String get engineText0901;

  /// No description provided for @engineText0902.
  ///
  /// In en, this message translates to:
  /// **'The sing-box engine could not start.'**
  String get engineText0902;

  /// No description provided for @engineText0903.
  ///
  /// In en, this message translates to:
  /// **'{a} runs on its sidecar engine, so this session does not chain through the {b} underlay.'**
  String engineText0903(String a, String b);

  /// No description provided for @engineText0904.
  ///
  /// In en, this message translates to:
  /// **'the chained underlay never became ready'**
  String get engineText0904;

  /// No description provided for @engineText0905.
  ///
  /// In en, this message translates to:
  /// **'the connect attempt failed'**
  String get engineText0905;

  /// No description provided for @engineText0906.
  ///
  /// In en, this message translates to:
  /// **'the connect attempt failed ({a})'**
  String engineText0906(String a);

  /// No description provided for @engineText0907.
  ///
  /// In en, this message translates to:
  /// **'The tunnel did not stop — it may still be running. Try Disconnect again.'**
  String get engineText0907;

  /// No description provided for @engineText0908.
  ///
  /// In en, this message translates to:
  /// **'A helper engine did not stop — it may still be running. Try Disconnect again.'**
  String get engineText0908;

  /// No description provided for @engineText0909.
  ///
  /// In en, this message translates to:
  /// **'no engine in the app serves this protocol yet'**
  String get engineText0909;

  /// No description provided for @engineText0910.
  ///
  /// In en, this message translates to:
  /// **'the sandbox test did not answer'**
  String get engineText0910;

  /// No description provided for @engineText0911.
  ///
  /// In en, this message translates to:
  /// **'the service check did not answer'**
  String get engineText0911;

  /// No description provided for @engineText0912.
  ///
  /// In en, this message translates to:
  /// **'V2Ray profile'**
  String get engineText0912;

  /// No description provided for @engineText0913.
  ///
  /// In en, this message translates to:
  /// **'(no profile connected or selected)'**
  String get engineText0913;

  /// No description provided for @engineText0914.
  ///
  /// In en, this message translates to:
  /// **'live domain probe'**
  String get engineText0914;

  /// No description provided for @engineText0915.
  ///
  /// In en, this message translates to:
  /// **'the live tunnel answers some services but not others'**
  String get engineText0915;

  /// No description provided for @engineText0916.
  ///
  /// In en, this message translates to:
  /// **'(none yet)'**
  String get engineText0916;

  /// No description provided for @engineText0917.
  ///
  /// In en, this message translates to:
  /// **'an HTTP proxy with no encryption'**
  String get engineText0917;

  /// No description provided for @engineText0918.
  ///
  /// In en, this message translates to:
  /// **'a SOCKS proxy with no encryption'**
  String get engineText0918;

  /// No description provided for @engineText0919.
  ///
  /// In en, this message translates to:
  /// **'Shadowsocks with the \"none\" method — no encryption'**
  String get engineText0919;

  /// No description provided for @engineText0920.
  ///
  /// In en, this message translates to:
  /// **'SOCKS port must be between 1 and 65535.'**
  String get engineText0920;

  /// No description provided for @engineText0921.
  ///
  /// In en, this message translates to:
  /// **'HTTP port must be between 1 and 65535.'**
  String get engineText0921;

  /// No description provided for @engineText0922.
  ///
  /// In en, this message translates to:
  /// **'SOCKS and HTTP ports must be different.'**
  String get engineText0922;

  /// No description provided for @engineText0923.
  ///
  /// In en, this message translates to:
  /// **'SOCKS port must be 60535 or below — the stats port is SOCKS + 5000 and must stay below 65536.'**
  String get engineText0923;

  /// No description provided for @engineText0924.
  ///
  /// In en, this message translates to:
  /// **'SOCKS port {a} is already used by another engine — pick a different one.'**
  String engineText0924(String a);

  /// No description provided for @engineText0925.
  ///
  /// In en, this message translates to:
  /// **'HTTP port {a} is already used by another engine — pick a different one.'**
  String engineText0925(String a);

  /// No description provided for @engineText0926.
  ///
  /// In en, this message translates to:
  /// **'HTTP port must not be the stats port (SOCKS + 5000 = {a}).'**
  String engineText0926(String a);

  /// No description provided for @engineText0927.
  ///
  /// In en, this message translates to:
  /// **'This tunnel carries no IPv6 — the \"IPv6 route\" setting is off (the v2rayNG default), so IPv6 is captured and dropped inside the tunnel (never sent direct) and apps fall back to IPv4 through it. Turn the setting on to carry IPv6.'**
  String get engineText0927;

  /// No description provided for @engineText0928.
  ///
  /// In en, this message translates to:
  /// **'Could not read that file'**
  String get engineText0928;

  /// No description provided for @engineText0929.
  ///
  /// In en, this message translates to:
  /// **'xray state unavailable'**
  String get engineText0929;

  /// No description provided for @engineText0930.
  ///
  /// In en, this message translates to:
  /// **'config validation unavailable: {a}'**
  String engineText0930(String a);

  /// No description provided for @engineText0931.
  ///
  /// In en, this message translates to:
  /// **'not a zap candidate: {a}'**
  String engineText0931(String a);

  /// No description provided for @engineText0932.
  ///
  /// In en, this message translates to:
  /// **'Nothing answered at {a}:{b}. The address may be blocked on this network, or the server is down.'**
  String engineText0932(String a, String b);

  /// No description provided for @engineText0933.
  ///
  /// In en, this message translates to:
  /// **'Kill switch on — traffic is blocked. Reconnecting in {a}s (attempt {b} of {c}).'**
  String engineText0933(String a, String b, String c);

  /// No description provided for @engineText0934.
  ///
  /// In en, this message translates to:
  /// **'Kill switch on — traffic is blocked. Reconnecting in {a}s (attempt {b} of {c}). Traffic stays blocked until you disconnect.'**
  String engineText0934(String a, String b, String c);

  /// No description provided for @engineText0935.
  ///
  /// In en, this message translates to:
  /// **'Connection dropped — reconnecting in {a}s (attempt {b} of {c}).'**
  String engineText0935(String a, String b, String c);

  /// No description provided for @engineText0936.
  ///
  /// In en, this message translates to:
  /// **'Connection dropped — reconnecting in {a}s (attempt {b} of {c}). Traffic stays blocked until you disconnect.'**
  String engineText0936(String a, String b, String c);

  /// No description provided for @engineText0937.
  ///
  /// In en, this message translates to:
  /// **'Unstable connection'**
  String get engineText0937;

  /// No description provided for @engineText0938.
  ///
  /// In en, this message translates to:
  /// **'session age unknown'**
  String get engineText0938;

  /// No description provided for @engineText0939.
  ///
  /// In en, this message translates to:
  /// **'session age {a} min'**
  String engineText0939(String a);

  /// No description provided for @engineText0940.
  ///
  /// In en, this message translates to:
  /// **'the pass is already past its expiry'**
  String get engineText0940;

  /// No description provided for @engineText0941.
  ///
  /// In en, this message translates to:
  /// **'pass expires in {a} min'**
  String engineText0941(String a);

  /// No description provided for @engineText0942.
  ///
  /// In en, this message translates to:
  /// **'Mozilla pass renewed — {a}; {b}.'**
  String engineText0942(String a, String b);

  /// No description provided for @engineText0943.
  ///
  /// In en, this message translates to:
  /// **'A filtering app ({a}) is installed and may fight Ember for the tunnel or filter its traffic.'**
  String engineText0943(String a);

  /// No description provided for @engineText0944.
  ///
  /// In en, this message translates to:
  /// **'The tunnel carried the request, but the exit did not identify itself.'**
  String get engineText0944;

  /// No description provided for @engineText0945.
  ///
  /// In en, this message translates to:
  /// **'{a} ({b}/{c}) is the best available on this network — about {d} ms across {e} good test(s).'**
  String engineText0945(String a, String b, String c, String d, String e);

  /// No description provided for @engineText0946.
  ///
  /// In en, this message translates to:
  /// **'{a} ({b}/{c}) is the best available on this network — about {d} ms across {e} good test(s), with {f} failed test(s) counted against it.'**
  String engineText0946(
    String a,
    String b,
    String c,
    String d,
    String e,
    String f,
  );

  /// No description provided for @engineText0947.
  ///
  /// In en, this message translates to:
  /// **'the rule is conditioned on {a}, which Ember’s custom rule lists cannot express'**
  String engineText0947(String a);

  /// No description provided for @engineText0948.
  ///
  /// In en, this message translates to:
  /// **'The server tried to redirect this fetch to an address that is not http(s) — it was refused.'**
  String get engineText0948;

  /// No description provided for @engineText0949.
  ///
  /// In en, this message translates to:
  /// **'The DNS for {a} ({b}) does not match this tunnel\'s address families — the engine would drop every server and leave the tunnel with no resolver at all. Using {c} inside the tunnel instead.'**
  String engineText0949(String a, String b, String c);

  /// No description provided for @engineText0950.
  ///
  /// In en, this message translates to:
  /// **'The tunnel DNS ({a}) is IPv6-only, but this session\'s TUN carries no IPv6 (the IPv6 route setting is off) — the engine would drop every server and leave the tunnel with no resolver at all. Using 1.1.1.1 inside the tunnel instead.'**
  String engineText0950(String a);

  /// No description provided for @engineText0951.
  ///
  /// In en, this message translates to:
  /// **'extra endpoints ({a} not dialed)'**
  String engineText0951(String a);

  /// No description provided for @engineText0952.
  ///
  /// In en, this message translates to:
  /// **'already up to date'**
  String get engineText0952;

  /// No description provided for @engineText0953.
  ///
  /// In en, this message translates to:
  /// **'Update pipeline failed — nothing deleted.'**
  String get engineText0953;

  /// No description provided for @engineText0954.
  ///
  /// In en, this message translates to:
  /// **'Update pipeline failed while applying results.'**
  String get engineText0954;

  /// No description provided for @engineText0955.
  ///
  /// In en, this message translates to:
  /// **'The L3 bridge would not start'**
  String get engineText0955;

  /// No description provided for @engineText0956.
  ///
  /// In en, this message translates to:
  /// **'The L3 bridge would not start: {a}'**
  String engineText0956(String a);

  /// No description provided for @engineText0957.
  ///
  /// In en, this message translates to:
  /// **'The L3 bridge started but no traffic proved through it within 30 s — the session runs on the normal path instead.'**
  String get engineText0957;

  /// No description provided for @engineText0958.
  ///
  /// In en, this message translates to:
  /// **'The session is AmneziaWG — switching needs a full reconnect.'**
  String get engineText0958;

  /// No description provided for @engineText0959.
  ///
  /// In en, this message translates to:
  /// **'The session rides a wstunnel forwarder bound to the current peer — switching needs a full reconnect.'**
  String get engineText0959;

  /// No description provided for @engineText0960.
  ///
  /// In en, this message translates to:
  /// **'The session is chained under {a} — switching needs a full reconnect.'**
  String engineText0960(String a);

  /// No description provided for @engineText0961.
  ///
  /// In en, this message translates to:
  /// **'{a} community strategy installed.'**
  String engineText0961(String a);

  /// No description provided for @engineText0962.
  ///
  /// In en, this message translates to:
  /// **'{a} community strategies installed.'**
  String engineText0962(String a);

  /// No description provided for @engineText0963.
  ///
  /// In en, this message translates to:
  /// **'Could not create the KV namespace'**
  String get engineText0963;

  /// No description provided for @engineText0964.
  ///
  /// In en, this message translates to:
  /// **'Could not create the D1 database'**
  String get engineText0964;

  /// No description provided for @engineText0965.
  ///
  /// In en, this message translates to:
  /// **'Worker setup failed ({a}).'**
  String engineText0965(String a);

  /// No description provided for @engineText0966.
  ///
  /// In en, this message translates to:
  /// **'The Lantern core did not take the smart-routing change.'**
  String get engineText0966;

  /// No description provided for @engineText0967.
  ///
  /// In en, this message translates to:
  /// **'the sandbox test did not answer: {a}'**
  String engineText0967(String a);

  /// No description provided for @engineText0968.
  ///
  /// In en, this message translates to:
  /// **'the service check did not answer: {a}'**
  String engineText0968(String a);

  /// No description provided for @engineText0969.
  ///
  /// In en, this message translates to:
  /// **'EmberWarp (no V2Ray profile)'**
  String get engineText0969;

  /// No description provided for @engineText0970.
  ///
  /// In en, this message translates to:
  /// **'DPI Lab run cancelled: another engine connected while the run was measuring, so the network changed under the run.'**
  String get engineText0970;

  /// No description provided for @engineText0971.
  ///
  /// In en, this message translates to:
  /// **'DPI Lab run cancelled: another app\'s VPN connected while the run was measuring, so the network changed under the run.'**
  String get engineText0971;

  /// No description provided for @engineText0972.
  ///
  /// In en, this message translates to:
  /// **'DPI Lab run cancelled: the session that was connected when the run started is gone or could not be read, so the network changed under the run.'**
  String get engineText0972;

  /// No description provided for @engineText0973.
  ///
  /// In en, this message translates to:
  /// **'Personal Conduit needs a pairing — paste a psiphon://pair/ link in Psiphon settings first.'**
  String get engineText0973;

  /// No description provided for @engineText0974.
  ///
  /// In en, this message translates to:
  /// **'Country could not be re-applied: {a}'**
  String engineText0974(String a);

  /// No description provided for @engineText0975.
  ///
  /// In en, this message translates to:
  /// **'The winner config did not parse.'**
  String get engineText0975;

  /// No description provided for @engineText0976.
  ///
  /// In en, this message translates to:
  /// **'Warp country list and per-country ping'**
  String get engineText0976;

  /// No description provided for @engineText0977.
  ///
  /// In en, this message translates to:
  /// **'Warp country list and per-country ping, ported from Ralysnd (MLM), GPL-3.0.'**
  String get engineText0977;

  /// No description provided for @engineText0978.
  ///
  /// In en, this message translates to:
  /// **'Cloudflare components (Warp relay, deployers, CFNet/Doctor)'**
  String get engineText0978;

  /// No description provided for @engineText0979.
  ///
  /// In en, this message translates to:
  /// **'Warp identity relay, Warp ladder, Cloudflare panel/worker deployers, GST relay, CFNet + CFDoctor (diagnosis only), panel config fetch, Cloud groups, clean-IP combine, Arena panel race, Config Studio client, usage failure breakdown, panel error surfacing + redeploy, IPv6 clean-IP pool, registry enumeration + install-as-prep, ported from Ralysnd (MLM), GPL-3.0.'**
  String get engineText0979;

  /// No description provided for @engineText0980.
  ///
  /// In en, this message translates to:
  /// **'Concord core (concord-net)'**
  String get engineText0980;

  /// No description provided for @engineText0981.
  ///
  /// In en, this message translates to:
  /// **'The Concord engine is the Rust core by concord-net, built from source and driven over its C ABI. It is on by default and dials V2Ray profiles while its Settings switch is on, falling back to the normal engine if it cannot start or carry traffic.'**
  String get engineText0981;

  /// No description provided for @engineText0982.
  ///
  /// In en, this message translates to:
  /// **'Source: concord-net/concord'**
  String get engineText0982;

  /// No description provided for @engineText0983.
  ///
  /// In en, this message translates to:
  /// **'Unrated'**
  String get engineText0983;

  /// No description provided for @engineText0984.
  ///
  /// In en, this message translates to:
  /// **'Clean'**
  String get engineText0984;

  /// No description provided for @engineText0985.
  ///
  /// In en, this message translates to:
  /// **'Datacenter'**
  String get engineText0985;

  /// No description provided for @engineText0986.
  ///
  /// In en, this message translates to:
  /// **'Flagged'**
  String get engineText0986;

  /// No description provided for @engineText0987.
  ///
  /// In en, this message translates to:
  /// **'unknown error'**
  String get engineText0987;

  /// No description provided for @engineText0988.
  ///
  /// In en, this message translates to:
  /// **'socket error'**
  String get engineText0988;

  /// No description provided for @engineText0989.
  ///
  /// In en, this message translates to:
  /// **'Unknown network'**
  String get engineText0989;

  /// No description provided for @engineText0990.
  ///
  /// In en, this message translates to:
  /// **'Mobile'**
  String get engineText0990;

  /// No description provided for @engineText0991.
  ///
  /// In en, this message translates to:
  /// **'Ethernet'**
  String get engineText0991;

  /// No description provided for @engineText0992.
  ///
  /// In en, this message translates to:
  /// **'Mobile · {a}'**
  String engineText0992(String a);

  /// No description provided for @engineText0993.
  ///
  /// In en, this message translates to:
  /// **'Ethernet · {a}'**
  String engineText0993(String a);

  /// No description provided for @engineText0994.
  ///
  /// In en, this message translates to:
  /// **'Network · {a}'**
  String engineText0994(String a);

  /// No description provided for @engineText0995.
  ///
  /// In en, this message translates to:
  /// **'idle'**
  String get engineText0995;

  /// No description provided for @engineText0996.
  ///
  /// In en, this message translates to:
  /// **'starting'**
  String get engineText0996;

  /// No description provided for @engineText0997.
  ///
  /// In en, this message translates to:
  /// **'running'**
  String get engineText0997;

  /// No description provided for @engineText0998.
  ///
  /// In en, this message translates to:
  /// **'done'**
  String get engineText0998;

  /// No description provided for @engineText0999.
  ///
  /// In en, this message translates to:
  /// **'error'**
  String get engineText0999;

  /// No description provided for @engineText1000.
  ///
  /// In en, this message translates to:
  /// **'Empty rule'**
  String get engineText1000;

  /// No description provided for @cfDoctorStepIdle.
  ///
  /// In en, this message translates to:
  /// **'idle'**
  String get cfDoctorStepIdle;

  /// No description provided for @cfDoctorStepTriage.
  ///
  /// In en, this message translates to:
  /// **'triage'**
  String get cfDoctorStepTriage;

  /// No description provided for @cfDoctorStepAccount.
  ///
  /// In en, this message translates to:
  /// **'account'**
  String get cfDoctorStepAccount;

  /// No description provided for @cfDoctorStepPanel.
  ///
  /// In en, this message translates to:
  /// **'panel'**
  String get cfDoctorStepPanel;

  /// No description provided for @cfDoctorStepScanner.
  ///
  /// In en, this message translates to:
  /// **'scanner'**
  String get cfDoctorStepScanner;

  /// No description provided for @cfDoctorStepConfig.
  ///
  /// In en, this message translates to:
  /// **'config'**
  String get cfDoctorStepConfig;

  /// No description provided for @cfDoctorStepMethods.
  ///
  /// In en, this message translates to:
  /// **'methods'**
  String get cfDoctorStepMethods;

  /// No description provided for @cfDoctorStepVariants.
  ///
  /// In en, this message translates to:
  /// **'variants'**
  String get cfDoctorStepVariants;

  /// No description provided for @cfDoctorStepDone.
  ///
  /// In en, this message translates to:
  /// **'done'**
  String get cfDoctorStepDone;

  /// No description provided for @cfDoctorVerdictPass.
  ///
  /// In en, this message translates to:
  /// **'PASS'**
  String get cfDoctorVerdictPass;

  /// No description provided for @cfDoctorVerdictDegraded.
  ///
  /// In en, this message translates to:
  /// **'DEGRADED'**
  String get cfDoctorVerdictDegraded;

  /// No description provided for @cfDoctorVerdictFail.
  ///
  /// In en, this message translates to:
  /// **'FAIL'**
  String get cfDoctorVerdictFail;

  /// No description provided for @cfDoctorVerdictSkipped.
  ///
  /// In en, this message translates to:
  /// **'SKIPPED'**
  String get cfDoctorVerdictSkipped;

  /// No description provided for @emberUrnetworkPageOfTotal.
  ///
  /// In en, this message translates to:
  /// **' of {total}'**
  String emberUrnetworkPageOfTotal(String total);

  /// No description provided for @emberAccountsExportedConfig.
  ///
  /// In en, this message translates to:
  /// **'config'**
  String get emberAccountsExportedConfig;

  /// No description provided for @emberAccountsExportedConfigs.
  ///
  /// In en, this message translates to:
  /// **'configs'**
  String get emberAccountsExportedConfigs;

  /// No description provided for @ember2196UsageRankingTraffic.
  ///
  /// In en, this message translates to:
  /// **'{total} · up {up} · down {down}'**
  String ember2196UsageRankingTraffic(String total, String up, String down);

  /// No description provided for @arenaLaneLatency.
  ///
  /// In en, this message translates to:
  /// **'Lat {ms}ms'**
  String arenaLaneLatency(String ms);

  /// No description provided for @arenaLaneReach.
  ///
  /// In en, this message translates to:
  /// **'Reach {ms}ms'**
  String arenaLaneReach(String ms);

  /// No description provided for @arenaLaneUp.
  ///
  /// In en, this message translates to:
  /// **'Up {percent}%'**
  String arenaLaneUp(String percent);

  /// No description provided for @emberSettingsQeliEngine.
  ///
  /// In en, this message translates to:
  /// **'Qeli engine'**
  String get emberSettingsQeliEngine;

  /// No description provided for @emberSettingsServesQeliProfiles.
  ///
  /// In en, this message translates to:
  /// **'Shows the Qeli engine (AGPL-3.0) and connects qeli:// profiles through its Rust core. Off by default.'**
  String get emberSettingsServesQeliProfiles;

  /// No description provided for @qeliConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get qeliConnected;

  /// No description provided for @qeliUnproven.
  ///
  /// In en, this message translates to:
  /// **'Tunnel up — traffic unproven'**
  String get qeliUnproven;

  /// No description provided for @qeliConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting…'**
  String get qeliConnecting;

  /// No description provided for @qeliFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get qeliFailed;

  /// No description provided for @qeliNotConnected.
  ///
  /// In en, this message translates to:
  /// **'Not connected'**
  String get qeliNotConnected;

  /// No description provided for @qeliKillSwitchHolding.
  ///
  /// In en, this message translates to:
  /// **'Kill switch holding — traffic is blocked'**
  String get qeliKillSwitchHolding;

  /// No description provided for @qeliNoProfile.
  ///
  /// In en, this message translates to:
  /// **'No Qeli profile yet. Import a qeli:// link from your server panel.'**
  String get qeliNoProfile;

  /// No description provided for @qeliProfiles.
  ///
  /// In en, this message translates to:
  /// **'Qeli profiles'**
  String get qeliProfiles;

  /// No description provided for @qeliImport.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get qeliImport;

  /// No description provided for @qeliImportHint.
  ///
  /// In en, this message translates to:
  /// **'Paste a qeli:// link or a [qeli] INI config'**
  String get qeliImportHint;

  /// No description provided for @qeliAddManual.
  ///
  /// In en, this message translates to:
  /// **'Add manually'**
  String get qeliAddManual;

  /// No description provided for @qeliPinnedKey.
  ///
  /// In en, this message translates to:
  /// **'pinned key'**
  String get qeliPinnedKey;

  /// No description provided for @qeliTofu.
  ///
  /// In en, this message translates to:
  /// **'trust on first use'**
  String get qeliTofu;

  /// No description provided for @qeliTofuNote.
  ///
  /// In en, this message translates to:
  /// **'No server key: the first connection pins the server identity (trust on first use).'**
  String get qeliTofuNote;

  /// No description provided for @qeliSplitTunnel.
  ///
  /// In en, this message translates to:
  /// **'split tunnel'**
  String get qeliSplitTunnel;

  /// No description provided for @qeliPing.
  ///
  /// In en, this message translates to:
  /// **'Ping'**
  String get qeliPing;

  /// No description provided for @qeliPingFailed.
  ///
  /// In en, this message translates to:
  /// **'Ping failed'**
  String get qeliPingFailed;

  /// No description provided for @qeliSelect.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get qeliSelect;

  /// No description provided for @qeliShareLink.
  ///
  /// In en, this message translates to:
  /// **'Copy link'**
  String get qeliShareLink;

  /// No description provided for @qeliLinkCopied.
  ///
  /// In en, this message translates to:
  /// **'qeli:// link copied'**
  String get qeliLinkCopied;

  /// No description provided for @qeliDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get qeliDelete;

  /// No description provided for @qeliDeleteLive.
  ///
  /// In en, this message translates to:
  /// **'This profile is live — disconnect before deleting it.'**
  String get qeliDeleteLive;

  /// No description provided for @qeliDeleted.
  ///
  /// In en, this message translates to:
  /// **'Profile deleted'**
  String get qeliDeleted;

  /// No description provided for @qeliSelected.
  ///
  /// In en, this message translates to:
  /// **'selected'**
  String get qeliSelected;

  /// No description provided for @qeliDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\"? This cannot be undone.'**
  String qeliDeleteConfirm(String name);

  /// No description provided for @qeliCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get qeliCancel;

  /// No description provided for @qeliName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get qeliName;

  /// No description provided for @qeliServerHost.
  ///
  /// In en, this message translates to:
  /// **'Server host'**
  String get qeliServerHost;

  /// No description provided for @qeliPort.
  ///
  /// In en, this message translates to:
  /// **'Port'**
  String get qeliPort;

  /// No description provided for @qeliUser.
  ///
  /// In en, this message translates to:
  /// **'User'**
  String get qeliUser;

  /// No description provided for @qeliPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get qeliPassword;

  /// No description provided for @qeliServerKey.
  ///
  /// In en, this message translates to:
  /// **'Server key (hex, optional)'**
  String get qeliServerKey;

  /// No description provided for @qeliObfsKey.
  ///
  /// In en, this message translates to:
  /// **'Obfs key (optional)'**
  String get qeliObfsKey;

  /// No description provided for @qeliAbout.
  ///
  /// In en, this message translates to:
  /// **'Qeli is a self-hosted TUN VPN with REALITY / anti-DPI wire modes and a post-quantum X25519 + ML-KEM-768 handshake. Ember runs its Rust core (AGPL-3.0-only) as a top-level engine; Connected is shown only after traffic is proven through the tunnel.'**
  String get qeliAbout;

  /// No description provided for @qeliCoreMissing.
  ///
  /// In en, this message translates to:
  /// **'The Qeli core is missing from this build.'**
  String get qeliCoreMissing;

  /// No description provided for @qeliLog.
  ///
  /// In en, this message translates to:
  /// **'Qeli log'**
  String get qeliLog;

  /// No description provided for @engineText1001.
  ///
  /// In en, this message translates to:
  /// **'The Qeli config is empty.'**
  String get engineText1001;

  /// No description provided for @engineText1002.
  ///
  /// In en, this message translates to:
  /// **'The Qeli config contains control characters.'**
  String get engineText1002;

  /// No description provided for @engineText1003.
  ///
  /// In en, this message translates to:
  /// **'The Qeli config is larger than 256 KiB, the client limit.'**
  String get engineText1003;

  /// No description provided for @engineText1004.
  ///
  /// In en, this message translates to:
  /// **'The Qeli config has no [qeli] section.'**
  String get engineText1004;

  /// No description provided for @engineText1005.
  ///
  /// In en, this message translates to:
  /// **'The Qeli config has no server.'**
  String get engineText1005;

  /// No description provided for @engineText1006.
  ///
  /// In en, this message translates to:
  /// **'The Qeli config has no user.'**
  String get engineText1006;

  /// No description provided for @engineText1007.
  ///
  /// In en, this message translates to:
  /// **'The Qeli config has no password.'**
  String get engineText1007;

  /// No description provided for @engineText1008.
  ///
  /// In en, this message translates to:
  /// **'This Qeli profile pins the server identity (bind_static) but carries no key. Import the full qeli:// link from the server panel, or set bind_static = false to trust on first use.'**
  String get engineText1008;

  /// No description provided for @engineText1009.
  ///
  /// In en, this message translates to:
  /// **'The Qeli server key is not 64 hex characters.'**
  String get engineText1009;

  /// No description provided for @engineText1010.
  ///
  /// In en, this message translates to:
  /// **'Not a qeli:// link.'**
  String get engineText1010;

  /// No description provided for @engineText1011.
  ///
  /// In en, this message translates to:
  /// **'The qeli:// link contains control characters.'**
  String get engineText1011;

  /// No description provided for @engineText1012.
  ///
  /// In en, this message translates to:
  /// **'The qeli:// link has no server host.'**
  String get engineText1012;

  /// No description provided for @engineText1013.
  ///
  /// In en, this message translates to:
  /// **'The qeli:// link port is invalid.'**
  String get engineText1013;

  /// No description provided for @engineText1014.
  ///
  /// In en, this message translates to:
  /// **'The qeli:// link host is invalid.'**
  String get engineText1014;

  /// No description provided for @engineText1015.
  ///
  /// In en, this message translates to:
  /// **'The qeli:// link has invalid percent-encoding.'**
  String get engineText1015;

  /// No description provided for @engineText1016.
  ///
  /// In en, this message translates to:
  /// **'The Qeli label contains control characters.'**
  String get engineText1016;

  /// No description provided for @engineText1017.
  ///
  /// In en, this message translates to:
  /// **'This profile has no inline password, so it cannot be shared as a qeli:// link.'**
  String get engineText1017;

  /// No description provided for @engineText1018.
  ///
  /// In en, this message translates to:
  /// **'The Qeli engine is off. Turn it on in Settings to connect Qeli profiles.'**
  String get engineText1018;

  /// No description provided for @engineText1019.
  ///
  /// In en, this message translates to:
  /// **'No Qeli profile yet — import a qeli:// link first.'**
  String get engineText1019;

  /// No description provided for @engineText1020.
  ///
  /// In en, this message translates to:
  /// **'Another engine did not stop, so Qeli did not start.'**
  String get engineText1020;

  /// No description provided for @engineText1021.
  ///
  /// In en, this message translates to:
  /// **'Could not save the Qeli profile securely (device vault unavailable) — nothing was written unencrypted.'**
  String get engineText1021;

  /// No description provided for @engineText1022.
  ///
  /// In en, this message translates to:
  /// **'The Qeli kill switch is holding the tunnel and did not release, so Qeli did not start.'**
  String get engineText1022;

  /// No description provided for @engineText1023.
  ///
  /// In en, this message translates to:
  /// **'Qeli stop unconfirmed'**
  String get engineText1023;

  /// No description provided for @engineText1024.
  ///
  /// In en, this message translates to:
  /// **'qeliState unavailable'**
  String get engineText1024;

  /// No description provided for @engineText1025.
  ///
  /// In en, this message translates to:
  /// **'The Qeli config repeats \"{value}\" — the client rejects duplicate keys.'**
  String engineText1025(String value);

  /// No description provided for @engineText1026.
  ///
  /// In en, this message translates to:
  /// **'The Qeli server \"{value}\" is not host:port (bracket an IPv6 address: [addr]:port).'**
  String engineText1026(String value);

  /// No description provided for @engineText1027.
  ///
  /// In en, this message translates to:
  /// **'The qeli:// link repeats \"{value}\" — rejected, a second value cannot clear the first.'**
  String engineText1027(String value);

  /// No description provided for @engineText1028.
  ///
  /// In en, this message translates to:
  /// **'The Qeli {value} contains control characters — rejected, it could inject extra config lines.'**
  String engineText1028(String value);

  /// No description provided for @engineText1029.
  ///
  /// In en, this message translates to:
  /// **'Qeli proto \"{value}\" is not tcp or udp.'**
  String engineText1029(String value);

  /// No description provided for @engineText1030.
  ///
  /// In en, this message translates to:
  /// **'Qeli mode \"{value}\" is not one the client speaks (plain, fake-tls, obfs, reality, reality-tls).'**
  String engineText1030(String value);

  /// No description provided for @engineText1031.
  ///
  /// In en, this message translates to:
  /// **'Qeli mode \"{value}\" is not supported.'**
  String engineText1031(String value);

  /// No description provided for @engineText1032.
  ///
  /// In en, this message translates to:
  /// **'Qeli roaming \"{value}\" is not auto, off or required.'**
  String engineText1032(String value);

  /// No description provided for @engineText1033.
  ///
  /// In en, this message translates to:
  /// **'Qeli {name} \"{value}\" is not a valid number.'**
  String engineText1033(String name, String value);

  /// No description provided for @engineText1034.
  ///
  /// In en, this message translates to:
  /// **'Qeli {name} \"{value}\" is not true or false.'**
  String engineText1034(String name, String value);

  /// No description provided for @qeliShareLossyTitle.
  ///
  /// In en, this message translates to:
  /// **'Link cannot carry everything'**
  String get qeliShareLossyTitle;

  /// No description provided for @qeliShareLossyMessage.
  ///
  /// In en, this message translates to:
  /// **'A qeli:// link cannot carry these profile fields, so the copied link will not include them: {fields}. Copy anyway?'**
  String qeliShareLossyMessage(String fields);

  /// No description provided for @qeliShareAnyway.
  ///
  /// In en, this message translates to:
  /// **'Copy anyway'**
  String get qeliShareAnyway;

  /// No description provided for @engineText1035.
  ///
  /// In en, this message translates to:
  /// **'the profile carries a TCP header response Concord cannot apply'**
  String get engineText1035;

  /// No description provided for @engineText1036.
  ///
  /// In en, this message translates to:
  /// **'the profile carries TCP header detail Concord cannot apply'**
  String get engineText1036;

  /// No description provided for @engineText1037.
  ///
  /// In en, this message translates to:
  /// **'Concord does not serve the TCP HTTP header camouflage for Trojan'**
  String get engineText1037;

  /// No description provided for @engineText1038.
  ///
  /// In en, this message translates to:
  /// **'Concord does not serve a vision flow over the TCP HTTP header camouflage'**
  String get engineText1038;

  /// No description provided for @licensesWarpCountryTitle.
  ///
  /// In en, this message translates to:
  /// **'Warp country list and per-country ping'**
  String get licensesWarpCountryTitle;

  /// No description provided for @licensesWarpCountryBody.
  ///
  /// In en, this message translates to:
  /// **'Warp country list and per-country ping, ported from Ralysnd (MLM), GPL-3.0.'**
  String get licensesWarpCountryBody;

  /// No description provided for @licensesCloudflareTitle.
  ///
  /// In en, this message translates to:
  /// **'Cloudflare components (Warp relay, deployers, CFNet/Doctor)'**
  String get licensesCloudflareTitle;

  /// No description provided for @licensesCloudflareBody.
  ///
  /// In en, this message translates to:
  /// **'Warp identity relay, Warp ladder, Cloudflare panel/worker deployers, GST relay, CFNet + CFDoctor (diagnosis only), panel config fetch, Cloud groups, clean-IP combine, Arena panel race, Config Studio client, usage failure breakdown, panel error surfacing + redeploy, IPv6 clean-IP pool, registry enumeration + install-as-prep, ported from Ralysnd (MLM), GPL-3.0.'**
  String get licensesCloudflareBody;

  /// No description provided for @licensesConcordTitle.
  ///
  /// In en, this message translates to:
  /// **'Concord core (concord-net)'**
  String get licensesConcordTitle;

  /// No description provided for @licensesConcordLicense.
  ///
  /// In en, this message translates to:
  /// **'GNU GPL-3.0-or-later'**
  String get licensesConcordLicense;

  /// No description provided for @licensesConcordBody.
  ///
  /// In en, this message translates to:
  /// **'The Concord engine is the Rust core by concord-net, built from source and driven over its C ABI. It is on by default and dials V2Ray profiles while its Settings switch is on, falling back to the normal engine if it cannot start or carry traffic.'**
  String get licensesConcordBody;

  /// No description provided for @licensesConcordSource.
  ///
  /// In en, this message translates to:
  /// **'Source: concord-net/concord'**
  String get licensesConcordSource;

  /// No description provided for @licensesQeliTitle.
  ///
  /// In en, this message translates to:
  /// **'Qeli core (litvinovtd)'**
  String get licensesQeliTitle;

  /// No description provided for @licensesQeliLicense.
  ///
  /// In en, this message translates to:
  /// **'GNU AGPL-3.0-only · MPL-2.0 (client parts)'**
  String get licensesQeliLicense;

  /// No description provided for @licensesQeliBody.
  ///
  /// In en, this message translates to:
  /// **'The optional Qeli engine is the Rust core by litvinovtd, built from source and driven over its JNI transport-core ABI. It serves qeli:// profiles only while its Settings switch is on.'**
  String get licensesQeliBody;

  /// No description provided for @licensesQeliSource.
  ///
  /// In en, this message translates to:
  /// **'Source: litvinovtd/qeli'**
  String get licensesQeliSource;

  /// No description provided for @emberSettingsZurvanEngine.
  ///
  /// In en, this message translates to:
  /// **'Zurvan engine'**
  String get emberSettingsZurvanEngine;

  /// No description provided for @emberSettingsServesZurvanProfiles.
  ///
  /// In en, this message translates to:
  /// **'Shows the Zurvan engine (Zurvan-Core/Zurvan, AGPL-3.0) and connects your existing profiles through its Rust core. Off by default.'**
  String get emberSettingsServesZurvanProfiles;

  /// No description provided for @zurvanTitle.
  ///
  /// In en, this message translates to:
  /// **'Zurvan'**
  String get zurvanTitle;

  /// No description provided for @zurvanAbout.
  ///
  /// In en, this message translates to:
  /// **'Zurvan is an optional Rust proxy core (Zurvan-Core). It dials your existing profiles itself — including dialMode/Decoy222 desync — instead of the Xray core. Profiles it cannot express are refused with the reason shown, never silently changed.'**
  String get zurvanAbout;

  /// No description provided for @zurvanConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get zurvanConnected;

  /// No description provided for @zurvanUnproven.
  ///
  /// In en, this message translates to:
  /// **'Tunnel up — traffic unproven'**
  String get zurvanUnproven;

  /// No description provided for @zurvanConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting…'**
  String get zurvanConnecting;

  /// No description provided for @zurvanFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get zurvanFailed;

  /// No description provided for @zurvanNotConnected.
  ///
  /// In en, this message translates to:
  /// **'Not connected'**
  String get zurvanNotConnected;

  /// No description provided for @zurvanKillSwitchHolding.
  ///
  /// In en, this message translates to:
  /// **'Kill switch holding — traffic is blocked'**
  String get zurvanKillSwitchHolding;

  /// No description provided for @zurvanNoProfiles.
  ///
  /// In en, this message translates to:
  /// **'No profiles yet. Add a profile on the V2Ray page first; Zurvan dials the same list.'**
  String get zurvanNoProfiles;

  /// No description provided for @zurvanConnect.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get zurvanConnect;

  /// No description provided for @zurvanDisconnect.
  ///
  /// In en, this message translates to:
  /// **'Disconnect'**
  String get zurvanDisconnect;

  /// No description provided for @zurvanCoreMissing.
  ///
  /// In en, this message translates to:
  /// **'The Zurvan core is missing from this build, so the engine cannot start.'**
  String get zurvanCoreMissing;

  /// No description provided for @zurvanDialModeCarried.
  ///
  /// In en, this message translates to:
  /// **'dialMode/Decoy222 is carried into the Zurvan core (sockopt.dial_mode).'**
  String get zurvanDialModeCarried;

  /// No description provided for @licensesZurvanTitle.
  ///
  /// In en, this message translates to:
  /// **'Zurvan core (ZethRise / Zurvan-Core)'**
  String get licensesZurvanTitle;

  /// No description provided for @licensesZurvanLicense.
  ///
  /// In en, this message translates to:
  /// **'GNU AGPL-3.0'**
  String get licensesZurvanLicense;

  /// No description provided for @licensesZurvanBody.
  ///
  /// In en, this message translates to:
  /// **'The optional Zurvan engine is the Rust proxy core by ZethRise (Zurvan-Core/Zurvan), built from source at a pinned commit and driven over its C ABI. It dials existing profiles only while its Settings switch is on (off by default).'**
  String get licensesZurvanBody;

  /// No description provided for @licensesZurvanSource.
  ///
  /// In en, this message translates to:
  /// **'Source: Zurvan-Core/Zurvan'**
  String get licensesZurvanSource;

  /// No description provided for @ember2245LinkSubTitle.
  ///
  /// In en, this message translates to:
  /// **'Add this subscription?'**
  String get ember2245LinkSubTitle;

  /// No description provided for @ember2245LinkNodeTitle.
  ///
  /// In en, this message translates to:
  /// **'Add this config?'**
  String get ember2245LinkNodeTitle;

  /// No description provided for @ember2245LinkSubBody.
  ///
  /// In en, this message translates to:
  /// **'Subscription {name} from {host}. Nothing has been downloaded yet — the configs are fetched only when you tap Add.'**
  String ember2245LinkSubBody(String name, String host);

  /// No description provided for @ember2245LinkNodeBody.
  ///
  /// In en, this message translates to:
  /// **'{name} — {protocol} at {endpoint}. Nothing has been added yet.'**
  String ember2245LinkNodeBody(String name, String protocol, String endpoint);

  /// No description provided for @ember2245LinkCleartext.
  ///
  /// In en, this message translates to:
  /// **'This subscription uses unencrypted http — anyone on the path can read and change it. You will be asked to confirm again before it is fetched.'**
  String get ember2245LinkCleartext;

  /// No description provided for @ember2245LinkInsecure.
  ///
  /// In en, this message translates to:
  /// **'This config disables TLS certificate verification (allowInsecure) — anyone on the path could impersonate the server.'**
  String get ember2245LinkInsecure;

  /// No description provided for @ember2245LinkAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get ember2245LinkAdd;

  /// No description provided for @ember2245LinkInvalid.
  ///
  /// In en, this message translates to:
  /// **'That ember:// link could not be read — it needs ember://sub?url=… or ember://node?link=… with a valid target.'**
  String get ember2245LinkInvalid;

  /// No description provided for @ember2245LinkCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy Ember link'**
  String get ember2245LinkCopy;

  /// No description provided for @ember2245DetourButton.
  ///
  /// In en, this message translates to:
  /// **'Detour'**
  String get ember2245DetourButton;

  /// No description provided for @ember2245DetourTitle.
  ///
  /// In en, this message translates to:
  /// **'Add detour'**
  String get ember2245DetourTitle;

  /// No description provided for @ember2245DetourPick.
  ///
  /// In en, this message translates to:
  /// **'Dial through'**
  String get ember2245DetourPick;

  /// No description provided for @ember2245DetourReplace.
  ///
  /// In en, this message translates to:
  /// **'Replace'**
  String get ember2245DetourReplace;

  /// No description provided for @ember2245DetourReplaceHint.
  ///
  /// In en, this message translates to:
  /// **'The picked config becomes the detour, replacing any chain the selected configs had.'**
  String get ember2245DetourReplaceHint;

  /// No description provided for @ember2245DetourAddToAll.
  ///
  /// In en, this message translates to:
  /// **'Add to all'**
  String get ember2245DetourAddToAll;

  /// No description provided for @ember2245DetourAddToAllHint.
  ///
  /// In en, this message translates to:
  /// **'The picked config is added at the start of each selected config\'s existing chain.'**
  String get ember2245DetourAddToAllHint;

  /// No description provided for @ember2245DetourPath.
  ///
  /// In en, this message translates to:
  /// **'Resulting path'**
  String get ember2245DetourPath;

  /// No description provided for @ember2245DetourApply.
  ///
  /// In en, this message translates to:
  /// **'Apply detour'**
  String get ember2245DetourApply;

  /// No description provided for @ember2245DetourRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove detour'**
  String get ember2245DetourRemove;

  /// No description provided for @ember2245DetourApplied.
  ///
  /// In en, this message translates to:
  /// **'Detour applied to {count} config(s).'**
  String ember2245DetourApplied(String count);

  /// No description provided for @ember2245DetourSkipped.
  ///
  /// In en, this message translates to:
  /// **'{count} skipped — sidecar/UDP configs, cycles and shared chains cannot take this detour.'**
  String ember2245DetourSkipped(String count);

  /// No description provided for @ember2245DetourNoneEligible.
  ///
  /// In en, this message translates to:
  /// **'No other config can carry a detour yet — the detour must be a TCP config the Xray core serves, outside the selection.'**
  String get ember2245DetourNoneEligible;

  /// No description provided for @ember2245DetourYou.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get ember2245DetourYou;

  /// No description provided for @ember2245DetourExit.
  ///
  /// In en, this message translates to:
  /// **'exit'**
  String get ember2245DetourExit;

  /// No description provided for @ember2245DetourMorePaths.
  ///
  /// In en, this message translates to:
  /// **'…and {count} more selected config(s) with the same shape.'**
  String ember2245DetourMorePaths(String count);

  /// No description provided for @ember2246PanelTitle.
  ///
  /// In en, this message translates to:
  /// **'New features (2246)'**
  String get ember2246PanelTitle;

  /// No description provided for @ember2246ExitBadge.
  ///
  /// In en, this message translates to:
  /// **'Exit vs server country + hosting badge'**
  String get ember2246ExitBadge;

  /// No description provided for @ember2246ExitBadgeSub.
  ///
  /// In en, this message translates to:
  /// **'Proven exit flag big, claimed server flag small when different, hosting company from already-fetched exit data only'**
  String get ember2246ExitBadgeSub;

  /// No description provided for @ember2246QuietPeer.
  ///
  /// In en, this message translates to:
  /// **'Silent dead WG/AWG peer'**
  String get ember2246QuietPeer;

  /// No description provided for @ember2246QuietPeerSub.
  ///
  /// In en, this message translates to:
  /// **'A peer that never answers stays up quiet and Unproven instead of retrying and draining battery'**
  String get ember2246QuietPeerSub;

  /// No description provided for @ember2246AutoPing.
  ///
  /// In en, this message translates to:
  /// **'Auto-ping second pass'**
  String get ember2246AutoPing;

  /// No description provided for @ember2246AutoPingSub.
  ///
  /// In en, this message translates to:
  /// **'After the automatic ping, recheck non-answering configs once after 10 s; never cancels a manual ping'**
  String get ember2246AutoPingSub;

  /// No description provided for @ember2246Poisoned.
  ///
  /// In en, this message translates to:
  /// **'Poisoned-connection retirement'**
  String get ember2246Poisoned;

  /// No description provided for @ember2246PoisonedSub.
  ///
  /// In en, this message translates to:
  /// **'Early downlink collapse to about 20% of baseline with a failing proof probe opens a fresh connection'**
  String get ember2246PoisonedSub;

  /// No description provided for @ember2246ExitProven.
  ///
  /// In en, this message translates to:
  /// **'Exit · proven through the tunnel'**
  String get ember2246ExitProven;

  /// No description provided for @ember2246ServerClaimed.
  ///
  /// In en, this message translates to:
  /// **'Server · claimed'**
  String get ember2246ServerClaimed;

  /// No description provided for @ember2246ExitUnproven.
  ///
  /// In en, this message translates to:
  /// **'Exit unproven'**
  String get ember2246ExitUnproven;

  /// No description provided for @ember2247PanelTitle.
  ///
  /// In en, this message translates to:
  /// **'New features (2247)'**
  String get ember2247PanelTitle;

  /// No description provided for @ember2247BlindRelay.
  ///
  /// In en, this message translates to:
  /// **'Blind in-country relay'**
  String get ember2247BlindRelay;

  /// No description provided for @ember2247BlindRelaySub.
  ///
  /// In en, this message translates to:
  /// **'Foreign config dials through an in-country relay; plain legs or shared keys are refused, never dialed direct'**
  String get ember2247BlindRelaySub;

  /// No description provided for @ember2247BlindAutoMove.
  ///
  /// In en, this message translates to:
  /// **'Relay auto-move'**
  String get ember2247BlindAutoMove;

  /// No description provided for @ember2247BlindAutoMoveSub.
  ///
  /// In en, this message translates to:
  /// **'When the relay stops answering its probe, move to the next relay in the pool'**
  String get ember2247BlindAutoMoveSub;

  /// No description provided for @ember2247BlindOpen.
  ///
  /// In en, this message translates to:
  /// **'Blind relay setup'**
  String get ember2247BlindOpen;

  /// No description provided for @ember2247BlindOpenSub.
  ///
  /// In en, this message translates to:
  /// **'Pick the relay pool and apply it to the selected config'**
  String get ember2247BlindOpenSub;

  /// No description provided for @ember2247Persona.
  ///
  /// In en, this message translates to:
  /// **'Anti-profiling persona mix'**
  String get ember2247Persona;

  /// No description provided for @ember2247PersonaSub.
  ///
  /// In en, this message translates to:
  /// **'Per-install seed, different disguise mix per connection: fingerprint, ALPN, fragment, soft cap, lifetime'**
  String get ember2247PersonaSub;

  /// No description provided for @ember2247Evasion.
  ///
  /// In en, this message translates to:
  /// **'Evasion-strategy discovery agent'**
  String get ember2247Evasion;

  /// No description provided for @ember2247EvasionSub.
  ///
  /// In en, this message translates to:
  /// **'User-started bounded probes, then DPI Lab strategies until one is confirmed'**
  String get ember2247EvasionSub;

  /// No description provided for @ember2247EvasionOpen.
  ///
  /// In en, this message translates to:
  /// **'Open discovery agent'**
  String get ember2247EvasionOpen;

  /// No description provided for @ember2247EvasionOpenSub.
  ///
  /// In en, this message translates to:
  /// **'Probe the filter and test strategies for the selected config'**
  String get ember2247EvasionOpenSub;

  /// No description provided for @ember2247Byok.
  ///
  /// In en, this message translates to:
  /// **'AI assistant (your own key)'**
  String get ember2247Byok;

  /// No description provided for @ember2247ByokSub.
  ///
  /// In en, this message translates to:
  /// **'Gemini or OpenAI-compatible key in the vault; scrubbed context, action cards, undo'**
  String get ember2247ByokSub;

  /// No description provided for @ember2247ByokOpen.
  ///
  /// In en, this message translates to:
  /// **'Open AI assistant'**
  String get ember2247ByokOpen;

  /// No description provided for @ember2247ByokOpenSub.
  ///
  /// In en, this message translates to:
  /// **'Chat, proposed action cards and undo'**
  String get ember2247ByokOpenSub;

  /// No description provided for @ember2247Gomaxprocs.
  ///
  /// In en, this message translates to:
  /// **'Battery: cap Go core threads (GOMAXPROCS 4)'**
  String get ember2247Gomaxprocs;

  /// No description provided for @ember2247GomaxprocsSub.
  ///
  /// In en, this message translates to:
  /// **'For A/B against the default; applies on next connect, no saving is promised'**
  String get ember2247GomaxprocsSub;

  /// No description provided for @ember2260PanelTitle.
  ///
  /// In en, this message translates to:
  /// **'Smart features (2260)'**
  String get ember2260PanelTitle;

  /// No description provided for @ember2260Open.
  ///
  /// In en, this message translates to:
  /// **'Open smart features'**
  String get ember2260Open;

  /// No description provided for @ember2260OpenSub.
  ///
  /// In en, this message translates to:
  /// **'Recorded data, prepared fallback, graveyard, passport, vault'**
  String get ember2260OpenSub;

  /// No description provided for @ember2260TimeMachine.
  ///
  /// In en, this message translates to:
  /// **'Exit time machine'**
  String get ember2260TimeMachine;

  /// No description provided for @ember2260TimeMachineSub.
  ///
  /// In en, this message translates to:
  /// **'Records exit ping/success by hour per country; shows the best hour from real data'**
  String get ember2260TimeMachineSub;

  /// No description provided for @ember2260Dna.
  ///
  /// In en, this message translates to:
  /// **'Config DNA'**
  String get ember2260Dna;

  /// No description provided for @ember2260DnaSub.
  ///
  /// In en, this message translates to:
  /// **'Survival score per config from real test/connect history'**
  String get ember2260DnaSub;

  /// No description provided for @ember2260Guardian.
  ///
  /// In en, this message translates to:
  /// **'Silent guardian'**
  String get ember2260Guardian;

  /// No description provided for @ember2260GuardianSub.
  ///
  /// In en, this message translates to:
  /// **'On proof failure, prepares the best fallback for a one-tap switch (never silent)'**
  String get ember2260GuardianSub;

  /// No description provided for @ember2260BatteryGb.
  ///
  /// In en, this message translates to:
  /// **'Battery per GB'**
  String get ember2260BatteryGb;

  /// No description provided for @ember2260BatteryGbSub.
  ///
  /// In en, this message translates to:
  /// **'Local estimate of battery % per GB per engine; needs real sessions first'**
  String get ember2260BatteryGbSub;

  /// No description provided for @ember2260RouteMap.
  ///
  /// In en, this message translates to:
  /// **'Route map'**
  String get ember2260RouteMap;

  /// No description provided for @ember2260RouteMapSub.
  ///
  /// In en, this message translates to:
  /// **'Current exit country/IP and chain path from the live session'**
  String get ember2260RouteMapSub;

  /// No description provided for @ember2260RescueQr.
  ///
  /// In en, this message translates to:
  /// **'Rescue QR'**
  String get ember2260RescueQr;

  /// No description provided for @ember2260RescueQrSub.
  ///
  /// In en, this message translates to:
  /// **'QR of the selected config for another phone (contains credentials)'**
  String get ember2260RescueQrSub;

  /// No description provided for @ember2260Isp.
  ///
  /// In en, this message translates to:
  /// **'ISP mode'**
  String get ember2260Isp;

  /// No description provided for @ember2260IspSub.
  ///
  /// In en, this message translates to:
  /// **'Remembers the config proven on each network and re-selects it on return'**
  String get ember2260IspSub;

  /// No description provided for @ember2260Graveyard.
  ///
  /// In en, this message translates to:
  /// **'Dead-server graveyard'**
  String get ember2260Graveyard;

  /// No description provided for @ember2260GraveyardSub.
  ///
  /// In en, this message translates to:
  /// **'Configs failing repeatedly are quarantined, rechecked periodically, revived on success'**
  String get ember2260GraveyardSub;

  /// No description provided for @ember2260CallSafe.
  ///
  /// In en, this message translates to:
  /// **'Call-safe mode'**
  String get ember2260CallSafe;

  /// No description provided for @ember2260CallSafeSub.
  ///
  /// In en, this message translates to:
  /// **'Selects the lowest-jitter measured config while idle'**
  String get ember2260CallSafeSub;

  /// No description provided for @ember2260GameLock.
  ///
  /// In en, this message translates to:
  /// **'Game ping lock'**
  String get ember2260GameLock;

  /// No description provided for @ember2260GameLockSub.
  ///
  /// In en, this message translates to:
  /// **'Locks to the proven config; re-evaluates only when ping degrades'**
  String get ember2260GameLockSub;

  /// No description provided for @ember2260Weather.
  ///
  /// In en, this message translates to:
  /// **'Config weather'**
  String get ember2260Weather;

  /// No description provided for @ember2260WeatherSub.
  ///
  /// In en, this message translates to:
  /// **'Risk label per config from its DNA trend'**
  String get ember2260WeatherSub;

  /// No description provided for @ember2260Stealth.
  ///
  /// In en, this message translates to:
  /// **'Stealth schedule'**
  String get ember2260Stealth;

  /// No description provided for @ember2260StealthSub.
  ///
  /// In en, this message translates to:
  /// **'At your chosen hours, protocol preference rotates among your configs'**
  String get ember2260StealthSub;

  /// No description provided for @ember2260Passport.
  ///
  /// In en, this message translates to:
  /// **'Exit passport'**
  String get ember2260Passport;

  /// No description provided for @ember2260PassportSub.
  ///
  /// In en, this message translates to:
  /// **'Local log of exit country changes; alert on sudden change; clearable'**
  String get ember2260PassportSub;

  /// No description provided for @ember2260Vault.
  ///
  /// In en, this message translates to:
  /// **'Offline vault'**
  String get ember2260Vault;

  /// No description provided for @ember2260VaultSub.
  ///
  /// In en, this message translates to:
  /// **'Encrypted backup file of configs + settings, password-based, works offline'**
  String get ember2260VaultSub;

  /// No description provided for @ember2260SubHeal.
  ///
  /// In en, this message translates to:
  /// **'Self-healing subscription'**
  String get ember2260SubHeal;

  /// No description provided for @ember2260SubHealSub.
  ///
  /// In en, this message translates to:
  /// **'Refresh retries via mirror address, then the running tunnel; reports which path served'**
  String get ember2260SubHealSub;

  /// No description provided for @ember2260PageAllOff.
  ///
  /// In en, this message translates to:
  /// **'All smart features are OFF — turn them on in the Smart features panel on the V2Ray page. Nothing is recorded while they are off.'**
  String get ember2260PageAllOff;

  /// No description provided for @ember2260PageOff.
  ///
  /// In en, this message translates to:
  /// **'Off.'**
  String get ember2260PageOff;

  /// No description provided for @ember2260PageNever.
  ///
  /// In en, this message translates to:
  /// **'never'**
  String get ember2260PageNever;

  /// No description provided for @ember2260PageGuardianWatching.
  ///
  /// In en, this message translates to:
  /// **'Watching. No fallback prepared — one is prepared automatically when the session proof degrades.'**
  String get ember2260PageGuardianWatching;

  /// No description provided for @ember2260PageGuardianPrepared.
  ///
  /// In en, this message translates to:
  /// **'Prepared fallback: {name} ({ping})'**
  String ember2260PageGuardianPrepared(String name, String ping);

  /// No description provided for @ember2260PageGuardianSwitch.
  ///
  /// In en, this message translates to:
  /// **'Switch to {name}'**
  String ember2260PageGuardianSwitch(String name);

  /// No description provided for @ember2260PageGuardianSwitched.
  ///
  /// In en, this message translates to:
  /// **'Switched selection to {name}. Connect when ready.'**
  String ember2260PageGuardianSwitched(String name);

  /// No description provided for @ember2260PageRouteNoSession.
  ///
  /// In en, this message translates to:
  /// **'No session is running — connect first, then the route shows here.'**
  String get ember2260PageRouteNoSession;

  /// No description provided for @ember2260PageRouteConfig.
  ///
  /// In en, this message translates to:
  /// **'Config: {name} ({protocol})'**
  String ember2260PageRouteConfig(String name, String protocol);

  /// No description provided for @ember2260PageRoutePath.
  ///
  /// In en, this message translates to:
  /// **'Path: {path}'**
  String ember2260PageRoutePath(String path);

  /// No description provided for @ember2260PageRouteExitCountry.
  ///
  /// In en, this message translates to:
  /// **'Exit country: {country}'**
  String ember2260PageRouteExitCountry(String country);

  /// No description provided for @ember2260PageRouteExitIp.
  ///
  /// In en, this message translates to:
  /// **'Exit IP: {ip}'**
  String ember2260PageRouteExitIp(String ip);

  /// No description provided for @ember2260PageRouteNotMeasured.
  ///
  /// In en, this message translates to:
  /// **'not measured yet'**
  String get ember2260PageRouteNotMeasured;

  /// No description provided for @ember2260PageRouteVerified.
  ///
  /// In en, this message translates to:
  /// **'Traffic proof: verified through the tunnel'**
  String get ember2260PageRouteVerified;

  /// No description provided for @ember2260PageRouteNotVerified.
  ///
  /// In en, this message translates to:
  /// **'Traffic proof: not verified yet'**
  String get ember2260PageRouteNotVerified;

  /// No description provided for @ember2260PageTimeNoData.
  ///
  /// In en, this message translates to:
  /// **'{country}: not enough data yet'**
  String ember2260PageTimeNoData(String country);

  /// No description provided for @ember2260PageTimeBest.
  ///
  /// In en, this message translates to:
  /// **'{country}: best hour {hour}:00 ({percent}% success, mean {ping}, {samples} samples)'**
  String ember2260PageTimeBest(
    String country,
    String hour,
    String percent,
    String ping,
    String samples,
  );

  /// No description provided for @ember2260PageTimeEmpty.
  ///
  /// In en, this message translates to:
  /// **'No exit data recorded yet — test configs or connect, and hours fill in from real outcomes.'**
  String get ember2260PageTimeEmpty;

  /// No description provided for @ember2260PageDnaTitle.
  ///
  /// In en, this message translates to:
  /// **'Config DNA & weather'**
  String get ember2260PageDnaTitle;

  /// No description provided for @ember2260PageDnaEmpty.
  ///
  /// In en, this message translates to:
  /// **'No history yet — ping tests and connects build each config\'s DNA.'**
  String get ember2260PageDnaEmpty;

  /// No description provided for @ember2260PageDnaRow.
  ///
  /// In en, this message translates to:
  /// **'{score} · {name} ({ok} ok / {fail} fail, mean {ping})'**
  String ember2260PageDnaRow(
    String score,
    String name,
    String ok,
    String fail,
    String ping,
  );

  /// No description provided for @ember2260PageWeatherSuffix.
  ///
  /// In en, this message translates to:
  /// **' · weather: {label}'**
  String ember2260PageWeatherSuffix(String label);

  /// No description provided for @ember2260PageWeatherStable.
  ///
  /// In en, this message translates to:
  /// **'stable'**
  String get ember2260PageWeatherStable;

  /// No description provided for @ember2260PageWeatherClearing.
  ///
  /// In en, this message translates to:
  /// **'clearing'**
  String get ember2260PageWeatherClearing;

  /// No description provided for @ember2260PageWeatherRain.
  ///
  /// In en, this message translates to:
  /// **'rain'**
  String get ember2260PageWeatherRain;

  /// No description provided for @ember2260PageWeatherStorm.
  ///
  /// In en, this message translates to:
  /// **'storm'**
  String get ember2260PageWeatherStorm;

  /// No description provided for @ember2260PageWeatherUnknown.
  ///
  /// In en, this message translates to:
  /// **'unknown'**
  String get ember2260PageWeatherUnknown;

  /// No description provided for @ember2260PageBatteryNote.
  ///
  /// In en, this message translates to:
  /// **'Whole-device battery estimate while each engine was the live session — shared with everything else the phone was doing.'**
  String get ember2260PageBatteryNote;

  /// No description provided for @ember2260PageBatteryNoData.
  ///
  /// In en, this message translates to:
  /// **'{label}: not enough data yet ({mb} MB measured, {percent}% drain)'**
  String ember2260PageBatteryNoData(String label, String mb, String percent);

  /// No description provided for @ember2260PageBatteryPerGb.
  ///
  /// In en, this message translates to:
  /// **'{label}: {perGb}% per GB ({gb} GB, {windows} windows)'**
  String ember2260PageBatteryPerGb(
    String label,
    String perGb,
    String gb,
    String windows,
  );

  /// No description provided for @ember2260PageBatteryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No measured windows yet — stay connected and it fills in.'**
  String get ember2260PageBatteryEmpty;

  /// No description provided for @ember2260PageGraveyardNote.
  ///
  /// In en, this message translates to:
  /// **'Quarantine after {threshold} failed tests in a row; rechecked every 6 hours, revived on success. Quarantined configs are excluded from auto-selection.'**
  String ember2260PageGraveyardNote(String threshold);

  /// No description provided for @ember2260PageGraveyardEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nobody is buried right now.'**
  String get ember2260PageGraveyardEmpty;

  /// No description provided for @ember2260PageGraveyardBuried.
  ///
  /// In en, this message translates to:
  /// **'{name} — buried {when}'**
  String ember2260PageGraveyardBuried(String name, String when);

  /// No description provided for @ember2260PageRevive.
  ///
  /// In en, this message translates to:
  /// **'Revive'**
  String get ember2260PageRevive;

  /// No description provided for @ember2260PageRevived.
  ///
  /// In en, this message translates to:
  /// **'{name} revived by hand.'**
  String ember2260PageRevived(String name);

  /// No description provided for @ember2260PageGraveyardMore.
  ///
  /// In en, this message translates to:
  /// **'…and {count} more buried'**
  String ember2260PageGraveyardMore(String count);

  /// No description provided for @ember2260PageCallSafeGameTitle.
  ///
  /// In en, this message translates to:
  /// **'Call-safe & game ping lock'**
  String get ember2260PageCallSafeGameTitle;

  /// No description provided for @ember2260PageCallSafeOff.
  ///
  /// In en, this message translates to:
  /// **'Call-safe: off.'**
  String get ember2260PageCallSafeOff;

  /// No description provided for @ember2260PageCallSafeNoHistory.
  ///
  /// In en, this message translates to:
  /// **'Call-safe: no config has enough ping history to measure jitter yet (needs 3+ successful tests).'**
  String get ember2260PageCallSafeNoHistory;

  /// No description provided for @ember2260PageCallSafePick.
  ///
  /// In en, this message translates to:
  /// **'Call-safe pick: {name} (jitter {jitter} ms). Scope: this selects the steadiest measured config while idle; it does not route call traffic separately.'**
  String ember2260PageCallSafePick(String name, String jitter);

  /// No description provided for @ember2260PageGameLockOff.
  ///
  /// In en, this message translates to:
  /// **'Game ping lock: off.'**
  String get ember2260PageGameLockOff;

  /// No description provided for @ember2260PageGameLockConnect.
  ///
  /// In en, this message translates to:
  /// **'Game ping lock: connect and prove traffic to lock.'**
  String get ember2260PageGameLockConnect;

  /// No description provided for @ember2260PageGameLockLocked.
  ///
  /// In en, this message translates to:
  /// **'Game ping lock: {name} locked at {ping} ({when}). Re-evaluates only on degradation beyond 1.5× + 50 ms.'**
  String ember2260PageGameLockLocked(String name, String ping, String when);

  /// No description provided for @ember2260PageIspEmpty.
  ///
  /// In en, this message translates to:
  /// **'No network remembered yet — a proven session on a network remembers its config for that network.'**
  String get ember2260PageIspEmpty;

  /// No description provided for @ember2260PageIspRemembered.
  ///
  /// In en, this message translates to:
  /// **'{count} network(s) remembered. Returning to a known network re-selects its proven config while idle (a hand-picked config is never overridden).'**
  String ember2260PageIspRemembered(String count);

  /// No description provided for @ember2260PageStealthNote.
  ///
  /// In en, this message translates to:
  /// **'At each chosen hour, while idle, the selection rotates to a config of a different protocol. A live session is never switched.'**
  String get ember2260PageStealthNote;

  /// No description provided for @ember2260PagePassportNote.
  ///
  /// In en, this message translates to:
  /// **'Local only: exit country + time + config name. The exit IP and destinations are never stored.'**
  String get ember2260PagePassportNote;

  /// No description provided for @ember2260PagePassportEmpty.
  ///
  /// In en, this message translates to:
  /// **'No exit changes recorded yet.'**
  String get ember2260PagePassportEmpty;

  /// No description provided for @ember2260PageClearPassport.
  ///
  /// In en, this message translates to:
  /// **'Clear passport'**
  String get ember2260PageClearPassport;

  /// No description provided for @ember2260PagePassportCleared.
  ///
  /// In en, this message translates to:
  /// **'Passport cleared.'**
  String get ember2260PagePassportCleared;

  /// No description provided for @ember2260PageRescueNoConfig.
  ///
  /// In en, this message translates to:
  /// **'No config selected.'**
  String get ember2260PageRescueNoConfig;

  /// No description provided for @ember2260PageRescueSelected.
  ///
  /// In en, this message translates to:
  /// **'Selected: {name}'**
  String ember2260PageRescueSelected(String name);

  /// No description provided for @ember2260PageRescueShow.
  ///
  /// In en, this message translates to:
  /// **'Show rescue QR'**
  String get ember2260PageRescueShow;

  /// No description provided for @ember2260PageRescueDialogBody.
  ///
  /// In en, this message translates to:
  /// **'This QR contains the config\'s credentials. Anyone who scans it can use the config. Show it only to your other phone.'**
  String get ember2260PageRescueDialogBody;

  /// No description provided for @ember2260PageRescueShowQr.
  ///
  /// In en, this message translates to:
  /// **'Show QR'**
  String get ember2260PageRescueShowQr;

  /// No description provided for @ember2260PageVaultNote.
  ///
  /// In en, this message translates to:
  /// **'Encrypted backup of configs + settings (AES-256-GCM, password-based — the same seal as device sync). Export writes a file in the app folder and shows its path; import reads a pasted vault text. Works fully offline.'**
  String get ember2260PageVaultNote;

  /// No description provided for @ember2260PageVaultPassword.
  ///
  /// In en, this message translates to:
  /// **'Vault password'**
  String get ember2260PageVaultPassword;

  /// No description provided for @ember2260PageVaultConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm vault password'**
  String get ember2260PageVaultConfirm;

  /// No description provided for @ember2260PageVaultExport.
  ///
  /// In en, this message translates to:
  /// **'Export vault file'**
  String get ember2260PageVaultExport;

  /// No description provided for @ember2260PageVaultImport.
  ///
  /// In en, this message translates to:
  /// **'Import pasted vault'**
  String get ember2260PageVaultImport;

  /// No description provided for @ember2260PageVaultPaste.
  ///
  /// In en, this message translates to:
  /// **'Paste vault text to import'**
  String get ember2260PageVaultPaste;

  /// No description provided for @ember2260PageVaultShowSealed.
  ///
  /// In en, this message translates to:
  /// **'Show sealed text'**
  String get ember2260PageVaultShowSealed;

  /// No description provided for @ember2260PageVaultHideSealed.
  ///
  /// In en, this message translates to:
  /// **'Hide sealed text'**
  String get ember2260PageVaultHideSealed;

  /// No description provided for @ember2260PageVaultTooShort.
  ///
  /// In en, this message translates to:
  /// **'Vault password must be at least 8 characters.'**
  String get ember2260PageVaultTooShort;

  /// No description provided for @ember2260PageVaultMismatch.
  ///
  /// In en, this message translates to:
  /// **'Vault passwords do not match.'**
  String get ember2260PageVaultMismatch;

  /// No description provided for @ember2260PageVaultNothing.
  ///
  /// In en, this message translates to:
  /// **'Nothing to export yet.'**
  String get ember2260PageVaultNothing;

  /// No description provided for @ember2260PageVaultWritten.
  ///
  /// In en, this message translates to:
  /// **'Vault written to {path} ({bytes} bytes). Keep the password safe — without it the file cannot be opened.'**
  String ember2260PageVaultWritten(String path, String bytes);

  /// No description provided for @ember2260PageVaultExportFailed.
  ///
  /// In en, this message translates to:
  /// **'Vault export failed: {error}. Nothing was written.'**
  String ember2260PageVaultExportFailed(String error);

  /// No description provided for @ember2260PageVaultImportNeed.
  ///
  /// In en, this message translates to:
  /// **'Type the password and paste the vault text.'**
  String get ember2260PageVaultImportNeed;

  /// No description provided for @ember2260PageVaultOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the vault — wrong password or damaged text. Nothing changed.'**
  String get ember2260PageVaultOpenFailed;

  /// No description provided for @ember2260PageVaultRefused.
  ///
  /// In en, this message translates to:
  /// **'Vault opened but the backup was refused. Nothing changed.'**
  String get ember2260PageVaultRefused;

  /// No description provided for @ember2260PageVaultImported.
  ///
  /// In en, this message translates to:
  /// **'Vault imported: {profiles} configs, {subscriptions} subscriptions.'**
  String ember2260PageVaultImported(String profiles, String subscriptions);

  /// No description provided for @ember2260PageVaultImportFailed.
  ///
  /// In en, this message translates to:
  /// **'Vault import failed: {error}. Nothing changed.'**
  String ember2260PageVaultImportFailed(String error);

  /// No description provided for @ember2260PageSubHealEmpty.
  ///
  /// In en, this message translates to:
  /// **'No healed refresh yet. On failure the refresh retries via the mirror address, then through the running tunnel.'**
  String get ember2260PageSubHealEmpty;

  /// No description provided for @ember2264PingBandGood.
  ///
  /// In en, this message translates to:
  /// **'good ping'**
  String get ember2264PingBandGood;

  /// No description provided for @ember2264PingBandFair.
  ///
  /// In en, this message translates to:
  /// **'fair ping'**
  String get ember2264PingBandFair;

  /// No description provided for @ember2264PingBandPoor.
  ///
  /// In en, this message translates to:
  /// **'poor ping'**
  String get ember2264PingBandPoor;

  /// No description provided for @ember2264PingBandNone.
  ///
  /// In en, this message translates to:
  /// **'no ping'**
  String get ember2264PingBandNone;

  /// No description provided for @ember2264ChainExitTitle.
  ///
  /// In en, this message translates to:
  /// **'CHANGE EXIT COUNTRY / IP'**
  String get ember2264ChainExitTitle;

  /// No description provided for @ember2264ChainExitWarp.
  ///
  /// In en, this message translates to:
  /// **'Exit through WARP'**
  String get ember2264ChainExitWarp;

  /// No description provided for @ember2264ChainSelectWgFirst.
  ///
  /// In en, this message translates to:
  /// **'Select a WireGuard profile first. You → WireGuard → WARP (exit).'**
  String get ember2264ChainSelectWgFirst;

  /// No description provided for @ember2264ChainYouWgWarp.
  ///
  /// In en, this message translates to:
  /// **'You → {name} → WARP (exit). Applies to the next connection.'**
  String ember2264ChainYouWgWarp(String name);

  /// No description provided for @ember2264ChainWarpCountry.
  ///
  /// In en, this message translates to:
  /// **'WARP country'**
  String get ember2264ChainWarpCountry;

  /// No description provided for @ember2264ChainWarpCountrySub.
  ///
  /// In en, this message translates to:
  /// **'Pick the exit country (same picker as the WARP page).'**
  String get ember2264ChainWarpCountrySub;

  /// No description provided for @ember2264ChainExitProfile.
  ///
  /// In en, this message translates to:
  /// **'Exit through a profile'**
  String get ember2264ChainExitProfile;

  /// No description provided for @ember2264ChainYouWgProfile.
  ///
  /// In en, this message translates to:
  /// **'You → {wg} → {exit} (exit). Tap to change; the exit profile becomes selected.'**
  String ember2264ChainYouWgProfile(String wg, String exit);

  /// No description provided for @ember2264ChainPickProfileSub.
  ///
  /// In en, this message translates to:
  /// **'Pick a proxy profile as the second exit; WireGuard stays the entry hop.'**
  String get ember2264ChainPickProfileSub;

  /// No description provided for @ember2264ChainRemoveExit.
  ///
  /// In en, this message translates to:
  /// **'Remove profile exit'**
  String get ember2264ChainRemoveExit;

  /// No description provided for @ember2264ChainWgAlone.
  ///
  /// In en, this message translates to:
  /// **'Back to WireGuard alone.'**
  String get ember2264ChainWgAlone;

  /// No description provided for @ember2264ChainExitUnproven.
  ///
  /// In en, this message translates to:
  /// **'Exit IP: not proven yet — connect, then check here.'**
  String get ember2264ChainExitUnproven;

  /// No description provided for @ember2264ChainExitLine.
  ///
  /// In en, this message translates to:
  /// **'Exit: {line}'**
  String ember2264ChainExitLine(String line);

  /// No description provided for @ember2264ChainAwgRefusal.
  ///
  /// In en, this message translates to:
  /// **'This profile carries AmneziaWG parameters — chaining needs plain WireGuard in this build, so the exit options above are off for it.'**
  String get ember2264ChainAwgRefusal;

  /// No description provided for @ember2264ChainExitNote.
  ///
  /// In en, this message translates to:
  /// **'Shown only from a proven through-tunnel check, never guessed from the picker. Mozilla/Lantern cannot be a second exit yet (no local exit leg).'**
  String get ember2264ChainExitNote;

  /// No description provided for @ember2264ChainPickTitle.
  ///
  /// In en, this message translates to:
  /// **'Exit profile (You → WireGuard → this profile)'**
  String get ember2264ChainPickTitle;

  /// No description provided for @ember2264BlindLimits.
  ///
  /// In en, this message translates to:
  /// **'The relay sees your address, the foreign server address, timing and byte counts. It does not see destinations, DNS names or content — those ride inside the foreign config\'s own encryption. This is the detour chain with an encryption audit, not a new protocol: a plain foreign config is refused.'**
  String get ember2264BlindLimits;

  /// No description provided for @ember2264BlindOff.
  ///
  /// In en, this message translates to:
  /// **'Blind relay is OFF — turn it on in Settings (New features 2247) first.'**
  String get ember2264BlindOff;

  /// No description provided for @ember2264NoConfigSelected.
  ///
  /// In en, this message translates to:
  /// **'No config selected.'**
  String get ember2264NoConfigSelected;

  /// No description provided for @ember2264BlindForeign.
  ///
  /// In en, this message translates to:
  /// **'Foreign config: {name} ({protocol})'**
  String ember2264BlindForeign(String name, String protocol);

  /// No description provided for @ember2264BlindPath.
  ///
  /// In en, this message translates to:
  /// **'Path: {path}'**
  String ember2264BlindPath(String path);

  /// No description provided for @ember2264BlindPool.
  ///
  /// In en, this message translates to:
  /// **'Relay pool (in-country configs, in order). Tick the relays; the first ticked relay is applied to the selected config.'**
  String get ember2264BlindPool;

  /// No description provided for @ember2264BlindLegOk.
  ///
  /// In en, this message translates to:
  /// **'{protocol} · encrypted leg OK'**
  String ember2264BlindLegOk(String protocol);

  /// No description provided for @ember2264BlindApply.
  ///
  /// In en, this message translates to:
  /// **'Apply first relay to selected config'**
  String get ember2264BlindApply;

  /// No description provided for @ember2264BlindApplied.
  ///
  /// In en, this message translates to:
  /// **'Blind relay applied: {path}. The relay carries only the foreign config\'s ciphertext.'**
  String ember2264BlindApplied(String path);

  /// No description provided for @ember2264RefuseDetour.
  ///
  /// In en, this message translates to:
  /// **'{who} ({protocol}) cannot ride the detour chain — blind relay needs TCP configs the Xray core serves.'**
  String ember2264RefuseDetour(String who, String protocol);

  /// No description provided for @ember2264RefuseNoCredential.
  ///
  /// In en, this message translates to:
  /// **'{who} has no credential stored — its encryption key is missing.'**
  String ember2264RefuseNoCredential(String who);

  /// No description provided for @ember2264RefusePlainVless.
  ///
  /// In en, this message translates to:
  /// **'{who} is plain VLESS (security \"{security}\") — the relay would read destinations and content. Pick a TLS, REALITY or VLESS-encryption config.'**
  String ember2264RefusePlainVless(String who, String security);

  /// No description provided for @ember2264RefusePlainProxy.
  ///
  /// In en, this message translates to:
  /// **'{who} is a plain {protocol} proxy — it forwards destinations in the clear, so the relay would see them. Pick an encrypted config.'**
  String ember2264RefusePlainProxy(String who, String protocol);

  /// No description provided for @ember2264RefuseNotLeg.
  ///
  /// In en, this message translates to:
  /// **'{who} ({protocol}) is not a blind-relay leg this build can audit.'**
  String ember2264RefuseNotLeg(String who, String protocol);

  /// No description provided for @ember2264RefuseNoRelay.
  ///
  /// In en, this message translates to:
  /// **'No relay is set for {name} — pick an in-country relay first; a blind session never dials direct.'**
  String ember2264RefuseNoRelay(String name);

  /// No description provided for @ember2264RefuseSharedKey.
  ///
  /// In en, this message translates to:
  /// **'Relay {name} shares a credential with another leg — per-relay keys must be distinct, or one key opens the whole chain.'**
  String ember2264RefuseSharedKey(String name);

  /// No description provided for @ember2264RefuseSameEndpoint.
  ///
  /// In en, this message translates to:
  /// **'Relay {name} is the same endpoint as the foreign config — that is not a relay.'**
  String ember2264RefuseSameEndpoint(String name);

  /// No description provided for @ember2264RefuseForeignWho.
  ///
  /// In en, this message translates to:
  /// **'The foreign config'**
  String get ember2264RefuseForeignWho;

  /// No description provided for @ember2264RefuseRelayWho.
  ///
  /// In en, this message translates to:
  /// **'Relay {name}'**
  String ember2264RefuseRelayWho(String name);

  /// No description provided for @ember2264EvasionLimits.
  ///
  /// In en, this message translates to:
  /// **'The agent probes only when you start it: DNS, TCP, TLS, HTTP and UDP/443 reachability to the selected config\'s server, then at most {max} DPI Lab strategies, stopping at the first one the Lab confirms carries traffic. UDP/443 is reachability only, not a QUIC handshake. Nothing is applied until you tap \"Remember winner\".'**
  String ember2264EvasionLimits(String max);

  /// No description provided for @ember2264EvasionOff.
  ///
  /// In en, this message translates to:
  /// **'The agent is OFF — turn it on in Settings first.'**
  String get ember2264EvasionOff;

  /// No description provided for @ember2264EvasionIneligible.
  ///
  /// In en, this message translates to:
  /// **'{name} cannot be graded by the DPI Lab (sidecar/UDP/gateway profile) — pick a TCP Xray-core config.'**
  String ember2264EvasionIneligible(String name);

  /// No description provided for @ember2264EvasionProbing.
  ///
  /// In en, this message translates to:
  /// **'Probing the filter around {name} (bounded)…'**
  String ember2264EvasionProbing(String name);

  /// No description provided for @ember2264EvasionTesting.
  ///
  /// In en, this message translates to:
  /// **'Testing {count} strategies in adaptive order, stopping at the first confirmed win…'**
  String ember2264EvasionTesting(String count);

  /// No description provided for @ember2264EvasionStopped.
  ///
  /// In en, this message translates to:
  /// **'Stopped by you.'**
  String get ember2264EvasionStopped;

  /// No description provided for @ember2264EvasionTrying.
  ///
  /// In en, this message translates to:
  /// **'Trying {label}…'**
  String ember2264EvasionTrying(String label);

  /// No description provided for @ember2264EvasionLabNoStart.
  ///
  /// In en, this message translates to:
  /// **'The Lab run did not start.'**
  String get ember2264EvasionLabNoStart;

  /// No description provided for @ember2264EvasionVerdict.
  ///
  /// In en, this message translates to:
  /// **'{label}: {verdict}'**
  String ember2264EvasionVerdict(String label, String verdict);

  /// No description provided for @ember2264EvasionConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Confirmed: {label} carries traffic on this network.'**
  String ember2264EvasionConfirmed(String label);

  /// No description provided for @ember2264EvasionNoWin.
  ///
  /// In en, this message translates to:
  /// **'No tested strategy carried traffic on this network.'**
  String get ember2264EvasionNoWin;

  /// No description provided for @ember2264EvasionSelected.
  ///
  /// In en, this message translates to:
  /// **'Selected config: {name}'**
  String ember2264EvasionSelected(String name);

  /// No description provided for @ember2264EvasionStart.
  ///
  /// In en, this message translates to:
  /// **'Start discovery'**
  String get ember2264EvasionStart;

  /// No description provided for @ember2264Stop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get ember2264Stop;

  /// No description provided for @ember2264EvasionRemember.
  ///
  /// In en, this message translates to:
  /// **'Remember winner'**
  String get ember2264EvasionRemember;

  /// No description provided for @ember2264EvasionRemembered.
  ///
  /// In en, this message translates to:
  /// **'Remembered {label} for this network.'**
  String ember2264EvasionRemembered(String label);

  /// No description provided for @ember2264ProbeAnswered.
  ///
  /// In en, this message translates to:
  /// **'answered'**
  String get ember2264ProbeAnswered;

  /// No description provided for @ember2264ProbeBlocked.
  ///
  /// In en, this message translates to:
  /// **'blocked/failed'**
  String get ember2264ProbeBlocked;

  /// No description provided for @ember2264ProbeInconclusive.
  ///
  /// In en, this message translates to:
  /// **'inconclusive'**
  String get ember2264ProbeInconclusive;

  /// No description provided for @ember2264ByokOff.
  ///
  /// In en, this message translates to:
  /// **'The AI assistant is OFF — turn it on in Settings first.'**
  String get ember2264ByokOff;

  /// No description provided for @ember2264ByokOffSettings.
  ///
  /// In en, this message translates to:
  /// **'The AI assistant is OFF — turn it on in Settings (New features 2247) first.'**
  String get ember2264ByokOffSettings;

  /// No description provided for @ember2264ByokBaseUrl.
  ///
  /// In en, this message translates to:
  /// **'Base URL must be https (or empty).'**
  String get ember2264ByokBaseUrl;

  /// No description provided for @ember2264ByokSaveKeyFirst.
  ///
  /// In en, this message translates to:
  /// **'Save your API key first (vault only).'**
  String get ember2264ByokSaveKeyFirst;

  /// No description provided for @ember2264ByokHttp.
  ///
  /// In en, this message translates to:
  /// **'Provider answered HTTP {status}. Check the key, model and base URL.'**
  String ember2264ByokHttp(String status);

  /// No description provided for @ember2264ByokReplyBad.
  ///
  /// In en, this message translates to:
  /// **'The provider reply was not understood.'**
  String get ember2264ByokReplyBad;

  /// No description provided for @ember2264ByokDropped.
  ///
  /// In en, this message translates to:
  /// **'{count} proposed action(s) were outside what the app allows and were dropped.'**
  String ember2264ByokDropped(String count);

  /// No description provided for @ember2264ByokFailed.
  ///
  /// In en, this message translates to:
  /// **'The request failed (network or timeout).'**
  String get ember2264ByokFailed;

  /// No description provided for @ember2264AreYouSure.
  ///
  /// In en, this message translates to:
  /// **'Are you sure?'**
  String get ember2264AreYouSure;

  /// No description provided for @ember2264Cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get ember2264Cancel;

  /// No description provided for @ember2264Apply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get ember2264Apply;

  /// No description provided for @ember2264ByokNoConfigNamed.
  ///
  /// In en, this message translates to:
  /// **'No config named {name}.'**
  String ember2264ByokNoConfigNamed(String name);

  /// No description provided for @ember2264ByokIntro.
  ///
  /// In en, this message translates to:
  /// **'Your key stays in the vault and is sent only to your provider. Settings context is an allowlist; journal and your message are scrubbed of secrets before sending. Proposed changes appear as cards — nothing applies without your tap, destructive cards ask again.'**
  String get ember2264ByokIntro;

  /// No description provided for @ember2264ByokOpenAiCompat.
  ///
  /// In en, this message translates to:
  /// **'OpenAI-compatible'**
  String get ember2264ByokOpenAiCompat;

  /// No description provided for @ember2264ByokKeySavedLabel.
  ///
  /// In en, this message translates to:
  /// **'API key (saved in vault — enter to replace)'**
  String get ember2264ByokKeySavedLabel;

  /// No description provided for @ember2264ByokKeyLabel.
  ///
  /// In en, this message translates to:
  /// **'API key (stored in vault only)'**
  String get ember2264ByokKeyLabel;

  /// No description provided for @ember2264ByokSaveKey.
  ///
  /// In en, this message translates to:
  /// **'Save key'**
  String get ember2264ByokSaveKey;

  /// No description provided for @ember2264ByokKeySaved.
  ///
  /// In en, this message translates to:
  /// **'Key saved in the vault.'**
  String get ember2264ByokKeySaved;

  /// No description provided for @ember2264ByokVaultRefused.
  ///
  /// In en, this message translates to:
  /// **'The vault refused the key.'**
  String get ember2264ByokVaultRefused;

  /// No description provided for @ember2264ByokDeleteKey.
  ///
  /// In en, this message translates to:
  /// **'Delete key'**
  String get ember2264ByokDeleteKey;

  /// No description provided for @ember2264ByokKeyDeleted.
  ///
  /// In en, this message translates to:
  /// **'Key deleted from the vault.'**
  String get ember2264ByokKeyDeleted;

  /// No description provided for @ember2264ByokModelLabel.
  ///
  /// In en, this message translates to:
  /// **'Model (empty = provider default)'**
  String get ember2264ByokModelLabel;

  /// No description provided for @ember2264ByokBaseLabel.
  ///
  /// In en, this message translates to:
  /// **'Base URL (https, empty = provider default)'**
  String get ember2264ByokBaseLabel;

  /// No description provided for @ember2264ByokApplied.
  ///
  /// In en, this message translates to:
  /// **'Applied — Undo is available below.'**
  String get ember2264ByokApplied;

  /// No description provided for @ember2264ByokDestructive.
  ///
  /// In en, this message translates to:
  /// **'Destructive — will ask again.'**
  String get ember2264ByokDestructive;

  /// No description provided for @ember2264ByokProposed.
  ///
  /// In en, this message translates to:
  /// **'Proposed change — not applied yet.'**
  String get ember2264ByokProposed;

  /// No description provided for @ember2264Dismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get ember2264Dismiss;

  /// No description provided for @ember2264ByokAskLabel.
  ///
  /// In en, this message translates to:
  /// **'Ask about your settings or connection…'**
  String get ember2264ByokAskLabel;

  /// No description provided for @ember2264ByokWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting…'**
  String get ember2264ByokWaiting;

  /// No description provided for @ember2264Send.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get ember2264Send;

  /// No description provided for @ember2264ByokUndoLast.
  ///
  /// In en, this message translates to:
  /// **'Undo last'**
  String get ember2264ByokUndoLast;

  /// No description provided for @ember2264ByokUndid.
  ///
  /// In en, this message translates to:
  /// **'Undid: {label}'**
  String ember2264ByokUndid(String label);

  /// No description provided for @ember2264ByokUndoAll.
  ///
  /// In en, this message translates to:
  /// **'Undo all'**
  String get ember2264ByokUndoAll;

  /// No description provided for @ember2264ByokUndidCount.
  ///
  /// In en, this message translates to:
  /// **'Undid {count} change(s).'**
  String ember2264ByokUndidCount(String count);

  /// No description provided for @ember2264UpdateNeedsSpace.
  ///
  /// In en, this message translates to:
  /// **'Not enough free space to update safely: about {required} free is needed (the download plus Android unpacking it), but only {free} is free. Free some space, then try again — a partial download is kept and will resume.'**
  String ember2264UpdateNeedsSpace(String required, String free);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>[
    'ar',
    'az',
    'bn',
    'en',
    'es',
    'fa',
    'fr',
    'hu',
    'id',
    'pt',
    'ru',
    'tr',
    'vi',
    'zh',
  ].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when language+script codes are specified.
  switch (locale.languageCode) {
    case 'zh':
      {
        switch (locale.scriptCode) {
          case 'Hant':
            return AppLocalizationsZhHant();
        }
        break;
      }
  }

  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'az':
      return AppLocalizationsAz();
    case 'bn':
      return AppLocalizationsBn();
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'fa':
      return AppLocalizationsFa();
    case 'fr':
      return AppLocalizationsFr();
    case 'hu':
      return AppLocalizationsHu();
    case 'id':
      return AppLocalizationsId();
    case 'pt':
      return AppLocalizationsPt();
    case 'ru':
      return AppLocalizationsRu();
    case 'tr':
      return AppLocalizationsTr();
    case 'vi':
      return AppLocalizationsVi();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
