// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Persian (`fa`).
class AppLocalizationsFa extends AppLocalizations {
  AppLocalizationsFa([String locale = 'fa']) : super(locale);

  @override
  String get appTitle => 'Ralysnd Ember';

  @override
  String get navOverview => 'نمای کلی';

  @override
  String get navAccounts => 'حساب‌ها';

  @override
  String get navSettings => 'تنظیمات';

  @override
  String get stateConnected => 'متصل';

  @override
  String get stateConnecting => 'در حال اتصال…';

  @override
  String get stateWaiting => 'در انتظار';

  @override
  String get waitingForAccount =>
      'برای اتصال، در بخش حساب‌ها یک Firefox Account اضافه کنید.';

  @override
  String get waitingForEnabledAccount =>
      'همه حساب‌ها خاموش هستند. یکی را در صفحه حساب‌ها روشن کنید.';

  @override
  String get stateError => 'خطا';

  @override
  String get stateUnknown => 'نامشخص';

  @override
  String get restartProxy => 'راه‌اندازی دوباره پروکسی';

  @override
  String copied(String value) {
    return '$value کپی شد';
  }

  @override
  String get activeAccount => 'حساب فعال';

  @override
  String get noActiveAccount => 'حساب فعالی نیست';

  @override
  String get quotaNotRead => 'حجم هنوز خوانده نشده';

  @override
  String get unlimited => 'نامحدود';

  @override
  String usedOf(String used, String limit) {
    return '$used از $limit مصرف شده';
  }

  @override
  String resets(String date) {
    return 'بازنشانی در $date';
  }

  @override
  String switchAt(int percent) {
    return 'تعویض حساب در $percent٪';
  }

  @override
  String get publicIp => 'IP عمومی';

  @override
  String get testConnection => 'تست اتصال';

  @override
  String get testing => 'در حال تست…';

  @override
  String get testFailed => 'ناموفق';

  @override
  String milliseconds(int value) {
    return '$value میلی‌ثانیه';
  }

  @override
  String get justNow => 'همین الان';

  @override
  String minutesAgo(int n) {
    return '$n دقیقه پیش';
  }

  @override
  String hoursAgo(int n) {
    return '$n ساعت پیش';
  }

  @override
  String daysAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count روز پیش',
    );
    return '$_temp0';
  }

  @override
  String atTime(String time) {
    return 'ساعت $time';
  }

  @override
  String accountsGuide(String size) {
    return 'هر حساب Firefox ماهی $size حجم دارد. می‌توانید چند حساب اضافه کنید؛ وقتی حجم یکی تمام شود، برنامه خودش به حساب بعدی می‌رود.';
  }

  @override
  String accountsOrderNote(int percent) {
    return 'به ترتیب همین فهرست؛ هر حساب تا $percent٪ و آخرین حساب تا تمام شدن حجم.';
  }

  @override
  String get addAccount => 'افزودن حساب';

  @override
  String lowQuotaNotice(String left, String size) {
    return 'حجم حساب فعلی رو به اتمام است ($left مانده). با افزودن یک حساب دیگر، $size حجم دیگر خواهید داشت.';
  }

  @override
  String get noAccounts => 'هنوز حسابی نیست';

  @override
  String get noAccountsHint => 'برای اتصال یک Firefox Account اضافه کنید.';

  @override
  String get createAccountTitle => 'حساب Firefox ندارید؟';

  @override
  String get createAccountHint =>
      'در accounts.firefox.com یک حساب رایگان بسازید، بعد برگردید و «افزودن حساب» را بزنید.';

  @override
  String get moveUp => 'بالا بردن';

  @override
  String get moveDown => 'پایین بردن';

  @override
  String get statusActive => 'فعال';

  @override
  String get statusReady => 'آماده';

  @override
  String get statusNeedsSignIn => 'نیاز به ورود';

  @override
  String get statusReserved => 'رزروشده';

  @override
  String get statusUnavailable => 'در دسترس نیست';

  @override
  String statusUnavailableUntil(String date) {
    return 'تا $date در دسترس نیست';
  }

  @override
  String get statusDisabled => 'غیرفعال';

  @override
  String get statusEnabled => 'فعال';

  @override
  String get useNow => 'استفاده';

  @override
  String get signInAgain => 'ورود دوباره';

  @override
  String reasonQuotaThreshold(int percent) {
    return 'حجم این حساب به $percent٪ رسید و حساب بعدی فعال شد.';
  }

  @override
  String get reasonQuotaExhausted =>
      'حجم این ماه تمام شده؛ بعد از بازنشانی ماهانه دوباره استفاده می‌شود.';

  @override
  String get reasonSignInRequired =>
      'برای استفاده از این حساب، دوباره وارد شوید.';

  @override
  String get reasonSignInConfirm =>
      'Mozilla می‌خواهد ورود تأیید شود: «ورود دوباره» را بزنید (فقط کد لازم است).';

  @override
  String reasonSignInFailed(String detail) {
    return 'ورود خودکار ناموفق بود ($detail). دوباره وارد شوید.';
  }

  @override
  String reasonSignInWait(String time) {
    return 'ورود خودکار قبلی کمی بعد از کار افتاد؛ تلاش بعدی ساعت $time است.';
  }

  @override
  String reasonSignInRetry(String detail, String time) {
    return 'ورود خودکار کامل نشد ($detail)؛ ساعت $time دوباره تلاش می‌شود.';
  }

  @override
  String get reasonNotEntitled =>
      'Mozilla این حساب را نپذیرفت؛ بعداً دوباره تلاش می‌شود.';

  @override
  String get more => 'بیشتر';

  @override
  String get refreshQuota => 'به‌روزرسانی حجم';

  @override
  String get remove => 'حذف';

  @override
  String get removeTitle => 'حساب حذف شود؟';

  @override
  String removeBody(String name) {
    return '$name و اطلاعات ورود ذخیره‌شده آن از این کامپیوتر حذف می‌شود. بعداً می‌توانید دوباره اضافه‌اش کنید.';
  }

  @override
  String get unlimitedQuota => 'حجم نامحدود';

  @override
  String get signInTitle => 'ورود';

  @override
  String get signInIntro => 'با Firefox Account وارد شوید.';

  @override
  String get email => 'ایمیل';

  @override
  String get emailInvalid => 'ایمیل حساب را وارد کنید';

  @override
  String get password => 'رمز عبور';

  @override
  String get passwordEmpty => 'رمز عبور را وارد کنید';

  @override
  String get show => 'نمایش';

  @override
  String get hide => 'پنهان';

  @override
  String get signIn => 'ورود';

  @override
  String get continueLabel => 'ادامه';

  @override
  String get done => 'تمام';

  @override
  String get close => 'بستن';

  @override
  String get cancel => 'انصراف';

  @override
  String get tryAgain => 'تلاش دوباره';

  @override
  String get signingIn => 'در حال ورود…';

  @override
  String get accountReady => 'حساب آماده است';

  @override
  String get accountReadyHint => 'به انتهای فهرست حساب‌ها اضافه شد.';

  @override
  String get captchaLabel => 'حروف داخل تصویر';

  @override
  String get codeLabel => 'کد';

  @override
  String get captchaBroken => 'تصویر CAPTCHA نمایش داده نشد.';

  @override
  String stepEmailCode(String email) {
    return 'Mozilla یک کد به $email فرستاد. آن را اینجا وارد کنید.';
  }

  @override
  String get stepTotp => 'کد برنامه احراز هویت را وارد کنید.';

  @override
  String stepUnblockCode(String email) {
    return 'Mozilla این ورود را غیرعادی می‌داند و یک کد رفع مسدودی به $email فرستاد. آن را اینجا وارد کنید.';
  }

  @override
  String get stepCaptcha => 'حروف داخل تصویر را وارد کنید.';

  @override
  String stepEmailLink(String email) {
    return 'لینک تأییدی را که Mozilla به $email فرستاد باز کنید. ادامه کار خودکار است.';
  }

  @override
  String get signInFailed => 'حساب اضافه نشد.';

  @override
  String get signInCancelled => 'ورود لغو شد.';

  @override
  String get signInNoAccount => 'هیچ Firefox Account با این ایمیل وجود ندارد.';

  @override
  String get signInNoAccountHint =>
      'ایمیل را بررسی کنید، یا با همین ایمیل یک Firefox Account رایگان در سایت Mozilla بسازید، آن را از صندوق ایمیلتان تأیید کنید و بعد اینجا اضافه‌اش کنید.';

  @override
  String get createAccountButton => 'ساخت Firefox Account';

  @override
  String get signInWrongPassword => 'رمز عبور اشتباه است.';

  @override
  String get signInNoPassword =>
      'این حساب رمز ندارد؛ با گوگل یا اپل ساخته شده است. یک رمز بگذارید و بعد با همان رمز اینجا وارد شوید.';

  @override
  String get setPasswordButton => 'گذاشتن رمز';

  @override
  String get signInTooManyAttempts =>
      'تلاش‌ها بیش از حد بود. کمی صبر کنید و دوباره امتحان کنید.';

  @override
  String get signInUnblockRejected =>
      'کد رفع مسدودی پذیرفته نشد. کد آخرین ایمیل Mozilla را وارد کنید.';

  @override
  String get signInWrongCode =>
      'کد اشتباه است یا منقضی شده. کد آخرین ایمیل Mozilla را وارد کنید؛ با ارسال کد جدید، کد قبلی دیگر کار نمی‌کند.';

  @override
  String get signInWrongTotp =>
      'کد اشتباه است. کدی را که الان برنامه احراز هویت نشان می‌دهد وارد کنید.';

  @override
  String get signInTooManyCodes =>
      'کدهای اشتباه زیادی وارد شد. ورود را از اول شروع کنید.';

  @override
  String get signInTimedOut => 'ورود بیش از حد طول کشید. دوباره شروع کنید.';

  @override
  String get signInNetwork =>
      'به Mozilla وصل نشد. اینترنت را بررسی کنید و دوباره امتحان کنید.';

  @override
  String get coreConnecting => 'در حال اتصال به هسته…';

  @override
  String get coreLost => 'ارتباط با هسته قطع شد. در حال تلاش دوباره…';

  @override
  String get cantReachCore => 'دسترسی به هسته ممکن نیست';

  @override
  String get startingCore => 'در حال اجرای هسته…';

  @override
  String get retry => 'تلاش دوباره';

  @override
  String errNoCore(String path) {
    return 'برنامه هسته کنار اپ پیدا نشد ($path).';
  }

  @override
  String errCoreExited(String detail) {
    return 'هسته متوقف شد: $detail';
  }

  @override
  String get errNotAnswering => 'هسته پاسخ نمی‌دهد.';

  @override
  String get errRefused => 'هسته اپ را نپذیرفت؛ شاید متعلق به نسخه دیگری باشد.';

  @override
  String get settingsTitle => 'تنظیمات';

  @override
  String get sectionGeneral => 'عمومی';

  @override
  String get language => 'زبان';

  @override
  String get languageSystem => 'پیش‌فرض سیستم';

  @override
  String get theme => 'تم';

  @override
  String get themeSystem => 'سیستم';

  @override
  String get themeLight => 'روشن';

  @override
  String get themeDark => 'تیره';

  @override
  String get closeBehavior => 'هنگام بستن پنجره';

  @override
  String get closeAsk => 'هر بار بپرس';

  @override
  String get closeTray => 'پنهان شدن کنار ساعت';

  @override
  String get closeQuit => 'خروج از برنامه';

  @override
  String get sectionConnection => 'اتصال';

  @override
  String get localProxy => 'پروکسی محلی';

  @override
  String get systemProxy => 'پروکسی سیستم';

  @override
  String get sectionRouting => 'مسیریابی';

  @override
  String get routingDirect => 'اتصال مستقیم برای سایت‌های داخلی';

  @override
  String get routingDirectHint =>
      'سایت‌ها و IPهای کشور انتخاب‌شده از VPN عبور نمی‌کنند: سریع‌تر باز می‌شوند و از حجم کم نمی‌کنند.';

  @override
  String get region => 'کشور';

  @override
  String get regionIr => 'ایران';

  @override
  String get regionCn => 'چین';

  @override
  String get regionRu => 'روسیه';

  @override
  String get regionAf => 'افغانستان';

  @override
  String get regionTr => 'ترکیه';

  @override
  String get regionId => 'اندونزی';

  @override
  String get regionBr => 'برزیل';

  @override
  String get regionNone => 'هیچ‌کدام';

  @override
  String get saved => 'ذخیره شد';

  @override
  String get dataFolder => 'پوشه داده';

  @override
  String get openFolder => 'باز کردن پوشه';

  @override
  String get unofficialNote => 'کلاینت غیررسمی. وابسته به Mozilla نیست.';

  @override
  String get closeTitle => 'پنجره بسته شود؟';

  @override
  String get closeBody =>
      'وقتی برنامه کنار ساعت پنهان باشد، VPN وصل می‌ماند. با خروج، قطع می‌شود.';

  @override
  String get rememberChoice => 'انتخابم را به خاطر بسپار';

  @override
  String get minimizeToTray => 'پنهان شدن کنار ساعت';

  @override
  String get quit => 'خروج';

  @override
  String get trayOpen => 'باز کردن';

  @override
  String get trayQuit => 'خروج';

  @override
  String get trayProxyOnly => 'فقط سرویس پروکسی';

  @override
  String get traySetSystemProxy => 'تنظیم پروکسی سیستم';

  @override
  String errPortInUse(String port) {
    return 'پورت $port در اختیار برنامه دیگری است و اپ نمی‌تواند به هسته‌اش وصل شود.';
  }

  @override
  String proxyPortInUse(String port) {
    return 'پورت $port در اختیار برنامه دیگری است و پروکسی اجرا نمی‌شود.';
  }

  @override
  String get changePort => 'تغییر پورت';

  @override
  String get portDialogTitle => 'انتخاب پورت';

  @override
  String portDialogBody(String port) {
    return 'پورت $port اشغال است. یک پورت آزاد در زیر پیشنهاد شده؛ می‌توانید پورت دیگری هم وارد کنید.';
  }

  @override
  String get portChangeBody =>
      'برنامه‌ها به این پورت وصل می‌شوند. یک پورت بین 1024 تا 65535 انتخاب کنید.';

  @override
  String get portLabel => 'پورت';

  @override
  String get portInvalid => 'یک پورت بین 1024 تا 65535 وارد کنید';

  @override
  String get portBusy => 'این پورت هم اشغال است';

  @override
  String get portInUse => 'برنامه دیگری از این پورت استفاده می‌کند';

  @override
  String get save => 'ذخیره';

  @override
  String get proxyPort => 'پورت پروکسی';

  @override
  String get appPort => 'پورت اپ';

  @override
  String get welcomeTitle => 'خوش آمدید';

  @override
  String get welcomeBody =>
      'زبان و کشورتان را انتخاب کنید. سایت‌های کشورتان مستقیم و بدون VPN باز می‌شوند؛ سریع‌تر است و از حجم کم نمی‌کند.';

  @override
  String get start => 'شروع';

  @override
  String routingSuggestTitle(String country) {
    return 'مسیریابی مستقیم برای $country؟';
  }

  @override
  String routingSuggestBody(String country) {
    return 'سایت‌ها و IPهای $country مستقیم و بدون VPN باز می‌شوند. بعداً در بخش مسیریابی قابل تغییر است.';
  }

  @override
  String get yes => 'بله';

  @override
  String get notNow => 'فعلاً نه';

  @override
  String get navServers => 'سرورها';

  @override
  String get navLogs => 'لاگ‌ها';

  @override
  String get realDelay => 'تأخیر واقعی';

  @override
  String noticePort(String port) {
    return 'پروکسی Mozilla به پورت $port وصل نمی‌شود. فقط پورت‌های 80، 443، 8080 و 8443 از VPN عبور می‌کنند.';
  }

  @override
  String get noticeCommand =>
      'یک برنامه UDP خواست (بازی‌ها، تماس صوتی و تصویری). پروکسی Mozilla فقط TCP را منتقل می‌کند، پس این ترافیک عبور نمی‌کند.';

  @override
  String noticeTimes(int count, String time) {
    return '$count بار، آخرین بار $time';
  }

  @override
  String get dismiss => 'بستن';

  @override
  String get modeRecommended => 'پیشنهادی';

  @override
  String get modeFastest => 'سریع‌ترین';

  @override
  String get modeRecommendedHint => 'Mozilla مکان را برایتان انتخاب می‌کند.';

  @override
  String get modeFastestHint => 'مکانی با کمترین تأخیر در هر اتصال.';

  @override
  String get testDelay => 'تست تأخیر واقعی';

  @override
  String get testingDelay => 'در حال تست… ممکن است یک دقیقه طول بکشد';

  @override
  String get search => 'جستجو';

  @override
  String get noAnswer => 'بی‌پاسخ';

  @override
  String testedAgo(String ago) {
    return 'تست‌شده $ago';
  }

  @override
  String delaySummary(int answered, int total) {
    return '$answered از $total پاسخ دادند';
  }

  @override
  String get noServers =>
      'هنوز سروری نیست. وقتی هسته به Mozilla وصل شود، سرورها نمایش داده می‌شوند.';

  @override
  String get levelAll => 'همه';

  @override
  String get filter => 'فیلتر';

  @override
  String get follow => 'اسکرول خودکار';

  @override
  String get clear => 'پاک کردن';

  @override
  String get copyAll => 'کپی';

  @override
  String get logsCopied => 'لاگ‌ها کپی شد';

  @override
  String get noLogs => 'هنوز لاگی نیست.';

  @override
  String get sectionAccounts => 'تعویض خودکار حساب';

  @override
  String get switchThreshold => 'تعویض حساب در';

  @override
  String get switchThresholdHint =>
      'وقتی این مقدار از حجم مصرف شود، حساب بعدی جایگزین می‌شود.';

  @override
  String get sectionDns => 'DNS';

  @override
  String get dnsPreset => 'سرورهای DNS';

  @override
  String get dnsSystem => 'سیستم';

  @override
  String get dnsAuto => 'خودکار (Cloudflare، Google، Quad9)';

  @override
  String get dnsCustom => 'سفارشی';

  @override
  String get dnsCustomHint =>
      'هر خط یکی: https://…/dns-query، tls://… یا یک نشانی IP.';

  @override
  String get dnsFallback => 'استفاده از DNS سیستم اگر این‌ها پاسخ ندهند';

  @override
  String get testDns => 'تست DNS';

  @override
  String get transport => 'پروتکل';

  @override
  String get transportH3 => 'HTTP/3 (QUIC)';

  @override
  String get transportH2 => 'HTTP/2 (TCP)';

  @override
  String get directRules => 'مستقیم';

  @override
  String get directRulesHint =>
      'سایت‌ها و آدرس‌های این فهرست بدون VPN و مستقیم با اینترنت خودتان باز می‌شوند. قوانین کشوری که انتخاب کرده‌اید از قبل اینجا هست: می‌توانید خطی اضافه، ویرایش یا حذف کنید. با انتخاب کشور دیگر، قوانین آن کشور جایگزین می‌شوند.';

  @override
  String get restoreRegionRules => 'بازگرداندن قوانین کشور';

  @override
  String get blockRules => 'مسدود';

  @override
  String get blockRulesHint =>
      'سایت‌ها و آدرس‌های این فهرست اصلاً باز نمی‌شوند، نه مستقیم و نه از VPN: برای تبلیغات یا سایت‌هایی که نمی‌خواهید هیچ‌وقت باز شوند.';

  @override
  String get rulesTitle => 'قوانین';

  @override
  String get ruleSyntaxTitle => 'راهنمای نوشتن قانون';

  @override
  String get resolveDomains => 'اعمال قوانین IP روی دامنه‌ها';

  @override
  String get routingLists => 'فایل‌های Geo';

  @override
  String get listSource => 'منبع فهرست‌ها';

  @override
  String get listSourceCustom => 'تنظیم دستی';

  @override
  String listsUpdatedAgo(String ago) {
    return 'به‌روزرسانی: $ago';
  }

  @override
  String get updateLists => 'به‌روزرسانی فایل‌های Geo';

  @override
  String get listsUpdated => 'فایل‌های Geo به‌روز شدند.';

  @override
  String get testDestination => 'بررسی مسیر یک سایت';

  @override
  String get destinationHint => 'یک نام، نشانی یا URL';

  @override
  String get check => 'بررسی';

  @override
  String get routeDirect => 'مستقیم وصل می‌شود';

  @override
  String get routeProxy => 'از VPN عبور می‌کند';

  @override
  String get routeBlock => 'مسدود';

  @override
  String ruleMatched(String rule) {
    return 'قانون: $rule';
  }

  @override
  String get portRefusedNote => 'پروکسی Mozilla به این پورت وصل نمی‌شود.';

  @override
  String get sectionAdvanced => 'پیشرفته';

  @override
  String get listenAddress => 'دسترسی به پروکسی';

  @override
  String get listenLocal => '127.0.0.1 · فقط همین دستگاه';

  @override
  String get listenAll => '0.0.0.0 · همه شبکه‌ها (LAN)';

  @override
  String get proxyUsername => 'نام کاربری پروکسی';

  @override
  String get proxyPassword => 'رمز عبور پروکسی';

  @override
  String get proxyLoginHint =>
      'برنامه‌ها برای استفاده از پروکسی باید این‌ها را وارد کنند. برای استفاده بدون رمز، هر دو را خالی بگذارید.';

  @override
  String get loginBothOrNone => 'هر دو را پر کنید، یا هر دو را خالی بگذارید.';

  @override
  String get proxyLogin => 'نام کاربری و رمز پروکسی';

  @override
  String get idleSleep => 'توقف موقت هنگام عدم استفاده';

  @override
  String get sleepNever => 'هرگز';

  @override
  String sleepMinutes(int count) {
    return '$count دقیقه';
  }

  @override
  String get sleepHour => '1 ساعت';

  @override
  String get showPublicIp => 'نمایش IP عمومی';

  @override
  String get speedInNotification => 'نمایش سرعت در اعلان';

  @override
  String get liveTraffic => 'ترافیک لحظه‌ای';

  @override
  String get totalTraffic => 'ترافیک کل';

  @override
  String get verboseLogs => 'لاگ کامل';

  @override
  String get verboseLogsWarning =>
      'گزارش‌های دقیق، همهٔ مقصدهایی را که به آن‌ها متصل می‌شوید ثبت می‌کنند.';

  @override
  String get webDashboard => 'داشبورد وب';

  @override
  String get webDashboardOpen => 'باز کردن';

  @override
  String get webDashboardHint => 'تنظیمات پیشرفته و ابزارهای بیشتر';

  @override
  String numberInvalid(int min, int max) {
    return 'عددی از $min تا $max وارد کنید';
  }

  @override
  String get notifySwitchedTitle => 'حساب عوض شد';

  @override
  String notifySwitchedBody(String name) {
    return 'الان از $name استفاده می‌شود.';
  }

  @override
  String get notifySignInTitle => 'نیاز به ورود';

  @override
  String get notifySignInBody =>
      'یکی از حساب‌ها باید در صفحه حساب‌ها دوباره وارد شود.';

  @override
  String get navAbout => 'درباره';

  @override
  String get appVersionLabel => 'نسخه برنامه';

  @override
  String get coreVersionLabel => 'نسخه هسته';

  @override
  String get checkUpdates => 'بررسی به‌روزرسانی';

  @override
  String get checkingUpdates => 'در حال بررسی…';

  @override
  String get upToDate => 'آخرین نسخه را دارید.';

  @override
  String updateAvailable(String version) {
    return 'نسخه $version منتشر شده است.';
  }

  @override
  String get download => 'دانلود';

  @override
  String updateCheckFailed(String error) {
    return 'بررسی به‌روزرسانی ممکن نشد: $error';
  }

  @override
  String get updateNow => 'به‌روزرسانی';

  @override
  String updateDownloading(String version) {
    return 'در حال دانلود نسخه $version…';
  }

  @override
  String updateReady(String version) {
    return 'نسخه $version آماده نصب است.';
  }

  @override
  String updateInstalling(String version) {
    return 'در حال نصب نسخه $version؛ برنامه بسته و دوباره باز می‌شود.';
  }

  @override
  String updateFailed(String version) {
    return 'به‌روزرسانی به نسخه $version انجام نشد.';
  }

  @override
  String updateDone(String version) {
    return 'برنامه به نسخه $version به‌روز شد.';
  }

  @override
  String updateRolledBack(String version) {
    return 'به‌روزرسانی به نسخه $version کامل نشد و برنامه به نسخه قبلی برگشت.';
  }

  @override
  String get autoUpdate => 'به‌روزرسانی خودکار';

  @override
  String get autoUpdateHint =>
      'نسخه جدید در پس‌زمینه دانلود می‌شود و دفعه بعد که برنامه باز شود، نصب می‌شود.';

  @override
  String get repoNotSet => 'آدرس مخزن گیت‌هاب هنوز تنظیم نشده است.';

  @override
  String get sourceCode => 'کد منبع';

  @override
  String get tapToConnect => 'برای اتصال کلیک کنید';

  @override
  String get tapToDisconnect => 'برای قطع اتصال کلیک کنید';

  @override
  String get startOnBoot => 'اجرا با روشن شدن سیستم';

  @override
  String get connectOnStartup => 'اتصال خودکار هنگام روشن شدن';

  @override
  String get proxyServiceActive => 'سرویس پروکسی فعال';

  @override
  String get stateOff => 'قطع';

  @override
  String get tapToConnectPhone => 'برای اتصال ضربه بزنید';

  @override
  String get tapToDisconnectPhone => 'برای قطع اتصال ضربه بزنید';

  @override
  String lanAddress(String address) {
    return 'شبکه محلی $address';
  }

  @override
  String get recommendedLocation => 'مکان پیشنهادی';

  @override
  String dataLeftOf(String limit) {
    return 'از $limit';
  }

  @override
  String get homeLocation => 'مکان';

  @override
  String get connectedTo => 'متصل به';

  @override
  String get vpnNotAllowed =>
      'VPN به اجازه شما نیاز دارد. دوباره دکمه را بزنید و اجازه دهید.';

  @override
  String get dataUsedTitle => 'حجم مصرف‌شده';

  @override
  String get bypassApps => 'پروکسی به‌ازای هر برنامه';

  @override
  String get connectRetrying => 'اتصال برقرار نشد. اینترنت را بررسی کنید.';

  @override
  String get failUnreachable =>
      'سرورهای Mozilla روی این اینترنت فیلتر هستند. اینترنت دیگری را امتحان کنید.';

  @override
  String get failRefused =>
      'سرور Mozilla اتصال را رد کرد. چند دقیقه دیگر دوباره امتحان کنید.';

  @override
  String get failLocationRefused =>
      'این کشور برای حساب شما باز نیست. کشور دیگری انتخاب کنید.';

  @override
  String get useRecommendedLocation => 'استفاده از مکان پیشنهادی';

  @override
  String exitMismatch(String exit, String chosen) {
    return '$chosen را انتخاب کردید، اما IP شما در $exit است.';
  }

  @override
  String get failSignIn =>
      'ورود این حساب منقضی شده. از صفحه حساب‌ها دوباره وارد شوید.';

  @override
  String get failQuota => 'حجم این ماه تمام شده. حساب دیگری اضافه کنید.';

  @override
  String get failNotEntitled =>
      'این حساب از طرف Mozilla اجازه VPN ندارد. حساب دیگری اضافه کنید.';

  @override
  String get failRegion => 'سرویس Mozilla در کشور شما ارائه نمی‌شود.';

  @override
  String get failServer =>
      'سرویس Mozilla موقتاً مشکل دارد. برنامه خودش دوباره تلاش می‌کند.';

  @override
  String get failNoAccount => 'هیچ حسابی آماده نیست. صفحه حساب‌ها را باز کنید.';

  @override
  String get failTestSite =>
      'به سرور وصل شد، اما سایت‌ها باز نمی‌شوند. کشور دیگری را امتحان کنید.';

  @override
  String get failOther => 'اتصال برقرار نشد. دوباره امتحان کنید.';

  @override
  String get failNoInternet =>
      'اینترنت وصل نیست. Wi-Fi یا اینترنت موبایل را بررسی کنید.';

  @override
  String get waitingForNetwork => 'منتظر اتصال اینترنت…';

  @override
  String proxyStartFailed(String port) {
    return 'پروکسی روی پورت $port اجرا نشد. پورت دیگری انتخاب کنید.';
  }

  @override
  String get connectionSettings => 'تنظیمات اتصال';

  @override
  String get appModeExclude => 'اتصال مستقیم برنامه‌های انتخاب‌شده';

  @override
  String get appModeInclude => 'فقط برنامه‌های انتخاب‌شده از VPN';

  @override
  String get appModeExcludeHint =>
      'برنامه‌های انتخاب‌شده مستقیم وصل می‌شوند، نه از VPN؛ مثلاً اپ‌های بانکی که آدرس خارجی را نمی‌پذیرند.';

  @override
  String get appModeIncludeHint =>
      'فقط برنامه‌های انتخاب‌شده از VPN عبور می‌کنند؛ بقیه مستقیم وصل می‌شوند.';

  @override
  String fromRegionList(String region) {
    return 'پیشنهادی: در فهرست $region';
  }

  @override
  String get modeProxy => 'پروکسی';

  @override
  String get connectionMode => 'حالت اتصال';

  @override
  String get modeProxyHint =>
      'فقط برنامه‌هایی که برای پروکسی تنظیم شده‌اند از آن استفاده می‌کنند.';

  @override
  String get modeSystemProxyHint =>
      'ویندوز و بیشتر برنامه‌ها از پروکسی عبور می‌کنند.';

  @override
  String get modeSystemProxyHintOther =>
      'مرورگرها و بیشتر برنامه‌ها از پروکسی عبور می‌کنند.';

  @override
  String get suggestedApps => 'برنامه‌های پیشنهادی';

  @override
  String get showSystemApps => 'نمایش برنامه‌های سیستمی';

  @override
  String suggestedAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count برنامه پیشنهادی انتخاب شد',
      zero: 'برنامه‌های پیشنهادی از قبل انتخاب شده‌اند',
    );
    return '$_temp0';
  }

  @override
  String get autoSection => 'خودکار';

  @override
  String get locationsSection => 'مکان‌ها';

  @override
  String get dnsSummaryOk => 'DNS رمزنگاری‌شده کار می‌کند';

  @override
  String dnsSummaryFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count نام پیدا نشد',
    );
    return '$_temp0';
  }

  @override
  String dnsVia(String server) {
    return 'از طریق $server';
  }

  @override
  String dnsSummaryDiffers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'DNS شبکه شما برای $count نام آدرس فیلترینگ داد. این برنامه برای آن‌ها از آن استفاده نمی‌کند.',
    );
    return '$_temp0';
  }

  @override
  String get dnsAnswer => 'پاسخ:';

  @override
  String get dnsNetworkAnswer => 'DNS شبکه:';

  @override
  String get dnsFiltered => 'فیلتر شده';

  @override
  String get rulesSyntaxTitle => 'هر خط یک قانون';

  @override
  String get ruleDomain => 'سایت و زیردامنه‌هایش';

  @override
  String get ruleFull => 'دقیقاً همین نام';

  @override
  String get ruleKeyword => 'نام‌هایی که این کلمه را دارند';

  @override
  String get ruleGeosite => 'سایت‌های یک برچسب در فایل‌های Geo';

  @override
  String get ruleGeoip => 'آدرس‌های یک کشور در فایل‌های Geo';

  @override
  String get ruleIp => 'یک آدرس یا یک شبکه';

  @override
  String get modeVpn => 'VPN';

  @override
  String get modeProxyOnly => 'فقط پروکسی';

  @override
  String get noNetwork =>
      'اتصال اینترنت برقرار نیست. اینترنت موبایل یا Wi-Fi را روشن کنید.';

  @override
  String get blockAds => 'مسدود کردن تبلیغات';

  @override
  String systemProxyTakenBy(String address) {
    return 'برنامه دیگری پروکسی سیستم را روی $address گذاشته و ترافیک از VPN نمی‌رود.';
  }

  @override
  String get systemProxyTakenOff =>
      'برنامه دیگری پروکسی سیستم را خاموش کرده و ترافیک از VPN نمی‌رود.';

  @override
  String get setSystemProxyAgain => 'دوباره تنظیم کن';

  @override
  String get modeTun => 'حالت TUN';

  @override
  String modeTunHint(String os) {
    return 'کل ترافیک $os از VPN عبور می‌کند.';
  }

  @override
  String get osWindows => 'ویندوز';

  @override
  String get osLinux => 'لینوکس';

  @override
  String get osMacos => 'مک';

  @override
  String get tunInstallWaiting => 'در انتظار اجازه برای نصب سرویس TUN…';

  @override
  String get tunInstallCancelled =>
      'حالت TUN یک بار به اجازه مدیر سیستم نیاز دارد. این اجازه داده نشد و حالت عوض نشد.';

  @override
  String tunInstallFailed(String error) {
    return 'نصب سرویس TUN ممکن نشد: $error';
  }

  @override
  String get tunStarting => 'در حال روشن کردن حالت TUN…';

  @override
  String get tunFailed => 'حالت TUN روشن نشد؛ دوباره تلاش می‌شود…';

  @override
  String get tunLost => 'حالت TUN ناگهان خاموش شد؛ دوباره تلاش می‌شود…';

  @override
  String get tunNotRunning => 'سرویس TUN اجرا نمی‌شود؛ دوباره تلاش می‌شود…';

  @override
  String get tunMissing => 'سرویس TUN نصب نیست.';

  @override
  String get tunOutdated =>
      'سرویس TUN از این برنامه قدیمی‌تر است. برای استفاده از حالت TUN دوباره نصبش کنید.';

  @override
  String get tunAppOutdated =>
      'سرویس TUN از این برنامه جدیدتر است. برای استفاده از حالت TUN برنامه را به‌روز کنید.';

  @override
  String get tunBusy => 'حالت TUN را نسخه دیگری از Firefox VPN استفاده می‌کند.';

  @override
  String get tunInstall => 'نصب';

  @override
  String get tunInstallAgain => 'نصب دوباره';

  @override
  String get trayTunMode => 'حالت TUN (همه برنامه‌ها)';

  @override
  String get removeTunService => 'حذف سرویس TUN';

  @override
  String get removeTunServiceHint =>
      'سرویس سیستمی که حالت TUN از آن استفاده می‌کند حذف می‌شود. با انتخاب دوباره حالت TUN، دوباره نصب می‌شود.';

  @override
  String get tunServiceRemoved => 'سرویس TUN حذف شد.';

  @override
  String get tunInstallPrompt =>
      'برای حالت TUN، سرویس Firefox VPN باید نصب شود.';

  @override
  String get tunRemovePrompt =>
      'برای حذف حالت TUN، سرویس Firefox VPN باید حذف شود.';

  @override
  String tunRemoveFailed(String error) {
    return 'حذف سرویس TUN ممکن نشد: $error';
  }

  @override
  String get sectionTun => 'تنظیمات TUN';

  @override
  String get tunPrograms => 'برنامه‌های بدون VPN';

  @override
  String get tunProgramsHint =>
      'مستقیم وصل می‌شوند، نه از Mozilla؛ فقط برای برنامه‌هایی که بدون VPN کار می‌کنند.';

  @override
  String get tunProgramsEmpty => 'هنوز برنامه‌ای اضافه نشده است.';

  @override
  String get addProgram => 'افزودن برنامه';

  @override
  String get programFiles => 'برنامه‌ها';

  @override
  String get tunProgramAll => 'همه ترافیک';

  @override
  String get tunProgramAllHint => 'کل برنامه مستقیم وصل می‌شود.';

  @override
  String get tunProgramUdp => 'فقط UDP';

  @override
  String get tunProgramUdpHint =>
      'فقط ترافیک UDP آن مستقیم وصل می‌شود؛ بقیه از VPN عبور می‌کند.';

  @override
  String get udpNoticeSetting => 'اعلان مسدود شدن UDP';

  @override
  String udpNoticeBody(String program) {
    return 'برنامه $program می‌خواست تماس بگیرد یا آنلاین بازی کند، ولی در حالت TUN این ترافیک (UDP) از VPN عبور نمی‌کند.';
  }

  @override
  String get udpNoticeAction => 'ترافیک UDP آن مستقیم برود';

  @override
  String get dontShowAgain => 'دیگر نشان نده';

  @override
  String udpDirectAdded(String program) {
    return 'ترافیک UDP برنامه $program از این به بعد مستقیم وصل می‌شود.';
  }

  @override
  String get addRunningProgram => 'از برنامه‌های در حال اجرا';

  @override
  String get addProgramFile => 'انتخاب فایل…';

  @override
  String get addProgramName => 'نوشتن نام…';

  @override
  String get programNameHint =>
      'نام فایل برنامه، مثل steam.exe؛ علامت * یعنی هر متنی (steam* یعنی همه برنامه‌های Steam).';

  @override
  String get runningProgramsEmpty => 'برنامه دیگری در حال اجرا نیست.';

  @override
  String get tabLog => 'لاگ';

  @override
  String get tabConnections => 'اتصال‌ها';

  @override
  String get connectionsEmpty => 'هنوز اتصالی نیست.';

  @override
  String connectionsOpen(int count) {
    return 'باز: $count';
  }

  @override
  String get connTime => 'زمان';

  @override
  String get connRoute => 'قانون';

  @override
  String get connDestination => 'مقصد';

  @override
  String get connInbound => 'ورودی';

  @override
  String get connProtocol => 'پروتکل';

  @override
  String get connColumns => 'ستون‌ها';

  @override
  String get connTraffic => 'حجم';

  @override
  String get connDuration => 'مدت';

  @override
  String get connRouteVpn => 'پروکسی';

  @override
  String get connRouteDirect => 'مستقیم';

  @override
  String get connRouteBlocked => 'مسدود';

  @override
  String get connRoutePort => 'پورت غیرمجاز';

  @override
  String get connRouteFailed => 'ناموفق';

  @override
  String get accountsTitle => 'حساب‌های من';

  @override
  String get activeBadge => 'فعال';

  @override
  String get addByPaste => 'افزودن از کلیپ‌بورد';

  @override
  String get addByQr => 'اسکن کد QR';

  @override
  String get addFirefoxAccount => 'افزودن حساب Firefox';

  @override
  String get addManual => 'افزودن دستی';

  @override
  String get addSubscription => 'افزودن اشتراک';

  @override
  String get addressRequired => 'آدرس سرور را وارد کنید.';

  @override
  String get allSettings => 'همه تنظیمات';

  @override
  String get allowInsecure =>
      'اجازه اتصال ناامن (در Xray فقط بررسی نام؛ برای خودامضا پین بگذار)';

  @override
  String get autoRotation => 'چرخش خودکار';

  @override
  String get backupData => 'پشتیبان‌گیری از داده‌های V2Ray';

  @override
  String get blockDomains => 'دامنه‌های مسدود';

  @override
  String get closeAction => 'بستن';

  @override
  String get connectionSection => 'اتصال';

  @override
  String get copyLink => 'کپی لینک';

  @override
  String get coreLogs => 'گزارش‌های هسته';

  @override
  String get customRules => 'قوانین مسیریابی سفارشی';

  @override
  String daysLeft(String days) {
    return '$days روز مانده';
  }

  @override
  String get delayTest => 'تست تأخیر واقعی';

  @override
  String get deleteProfile => 'حذف کانفیگ';

  @override
  String get deleteSubscription => 'حذف اشتراک';

  @override
  String get directDomains => 'دامنه‌های مستقیم';

  @override
  String get directIps => 'آی‌پی‌های مستقیم / CIDR';

  @override
  String get dnsSection => 'DNS';

  @override
  String get doh => 'DNS رمزنگاری‌شده (DoH)';

  @override
  String get dohSub => 'جستجوی نام‌ها از روی HTTPS و داخل تونل انجام می‌شود';

  @override
  String get domainStrategy => 'راهبرد دامنه';

  @override
  String get duplicate => 'ایجاد کپی';

  @override
  String get editProfile => 'ویرایش کانفیگ';

  @override
  String get enableUdp => 'رله UDP';

  @override
  String get fakeDns => 'DNS جعلی (FakeDNS)';

  @override
  String get fieldAddress => 'آدرس';

  @override
  String get fieldCongestion => 'کنترل ازدحام';

  @override
  String get fieldDownMbps => 'دانلود (Mbps)';

  @override
  String get fieldHeaderType => 'نوع هدر';

  @override
  String get fieldKeepAlive => 'Keep-Alive پایدار';

  @override
  String get fieldLocalAddress => 'آدرس محلی (مثل 172.16.0.2/32)';

  @override
  String get fieldMethod => 'روش رمزنگاری';

  @override
  String get fieldMode => 'حالت';

  @override
  String get fieldName => 'نام';

  @override
  String get fieldNetwork => 'ترابرد';

  @override
  String get fieldObfsPassword => 'رمز مبهم‌سازی (Obfs)';

  @override
  String get fieldPassword => 'رمز عبور';

  @override
  String get fieldPath => 'مسیر';

  @override
  String get fieldPeerPublicKey => 'کلید عمومی پیر';

  @override
  String get fieldPlugin => 'پلاگین';

  @override
  String get fieldPort => 'پورت';

  @override
  String get fieldPreSharedKey => 'کلید پیش‌اشتراکی (اختیاری)';

  @override
  String get fieldProtocol => 'پروتکل';

  @override
  String get fieldPublicKey => 'کلید عمومی (pbk)';

  @override
  String get fieldReserved => 'رزرو (مثل 0,0,0)';

  @override
  String get fieldSecretKey => 'کلید خصوصی';

  @override
  String get fieldSecurity => 'امنیت';

  @override
  String get fieldSeed => 'Seed';

  @override
  String get fieldShortId => 'شناسه کوتاه (sid)';

  @override
  String get fieldUdpRelayMode => 'حالت رله UDP';

  @override
  String get fieldUpMbps => 'آپلود (Mbps)';

  @override
  String get filterAll => 'همه';

  @override
  String get fragment => 'فرگمنت TLS';

  @override
  String get fragmentSub => 'بسته اول TLS را تکه می‌کند تا از فیلتر رد شود';

  @override
  String get generalSection => 'عمومی';

  @override
  String get httpPort => 'پورت HTTP محلی';

  @override
  String get importAction => 'وارد کردن';

  @override
  String importedCount(int count) {
    return '$count کانفیگ اضافه شد';
  }

  @override
  String get ipv6Route => 'مسیر IPv6';

  @override
  String get languageRow => 'زبان';

  @override
  String get licenseNote =>
      'متن‌باز تحت GPLv3. منبع: patterniha. موتور Xray همان Xray-core (مجوز MPL-2.0) با پل tun2socks است.';

  @override
  String get linkCopied => 'لینک کپی شد';

  @override
  String get localDns => 'DNS محلی (برای رابط VPN)';

  @override
  String get modeMozilla => 'موزیلا';

  @override
  String get msUnit => 'میلی‌ثانیه';

  @override
  String get mux => 'مالتی‌پلکس (Mux)';

  @override
  String get muxSub =>
      'چند اتصال VLESS و VMess را هم‌زمان روی یک تونل می‌فرستد';

  @override
  String get noAccountsYet => 'هنوز حسابی نیست';

  @override
  String get noProfileSelected => 'اول یک کانفیگ انتخاب کنید';

  @override
  String get noProfilesYet =>
      'هنوز کانفیگی نیست. لینک بچسبانید، کد QR اسکن کنید یا اشتراک اضافه کنید.';

  @override
  String get noServersFound => 'سروری پیدا نشد';

  @override
  String get noSubscriptionsYet => 'هنوز اشتراکی نیست';

  @override
  String get noUsageInfo => 'این اشتراک مصرفی گزارش نکرده است';

  @override
  String get nothingImported => 'چیزی وارد نشد';

  @override
  String get optimalChip => 'اتصال بهینه';

  @override
  String get pasteHint =>
      'یک یا چند لینک کانفیگ (vless، vmess، trojan، ss، wireguard، hysteria2، tuic)، یک لینک ember://، یک لینک اشتراک (https://…)، سند JSON از نوع SIP008 یا sing-box، یا متن کامل یک اشتراک.';

  @override
  String get perAppProxy => 'مسیریابی به‌ازای هر برنامه';

  @override
  String get pingLabel => 'پینگ';

  @override
  String get manualConfigsGroup => 'کانفیگ‌های دستی';

  @override
  String bestPingResult(String name, int ms) {
    return 'بهترین: $name · $ms ms';
  }

  @override
  String lastPingLabel(String when) {
    return 'آخرین پینگ: $when';
  }

  @override
  String get notTestedYet => 'هنوز تست نشده';

  @override
  String tabSummary(int subs, int servers) {
    return '$subs اشتراک · $servers سرور';
  }

  @override
  String get presetBypassIran => 'دور زدن ایران';

  @override
  String get presetBypassLan => 'دور زدن شبکه محلی';

  @override
  String get presetDirectAll => 'همه مستقیم';

  @override
  String get presetGlobal => 'سراسری';

  @override
  String profilesCount(String count) {
    return '$count کانفیگ';
  }

  @override
  String get proxyDomains => 'دامنه‌های عبوری از پروکسی';

  @override
  String remainingGb(String gb) {
    return '$gb گیگابایت باقی‌مانده';
  }

  @override
  String get remoteDns => 'DNS راه دور';

  @override
  String get removeAccount => 'حذف حساب';

  @override
  String get restoreData => 'بازیابی داده‌های V2Ray';

  @override
  String get restoreFailed => 'آن پشتیبان بازیابی نشد';

  @override
  String get restoreOk => 'داده‌ها بازیابی شد';

  @override
  String get routingPreset => 'پیش‌تنظیم مسیریابی';

  @override
  String get saveAction => 'ذخیره';

  @override
  String get savedNote => 'ذخیره شد — از اتصال بعدی اعمال می‌شود';

  @override
  String get searchConfig => 'جستجوی کانفیگ...';

  @override
  String get searchCountry => 'جستجوی کشور...';

  @override
  String get sectionBasic => 'سرور';

  @override
  String get sectionSecurity => 'امنیت';

  @override
  String get sectionTransport => 'ترابرد';

  @override
  String get shareQr => 'نمایش کد QR';

  @override
  String get shareQrHint =>
      'این کد را در برنامه دیگری اسکن کنید تا کانفیگ وارد شود';

  @override
  String get signInNeeded => 'نیاز به ورود دوباره';

  @override
  String get smartPick => 'پیشنهاد هوشمند • سریع‌ترین سرور';

  @override
  String get smartRouting => 'مسیریابی هوشمند';

  @override
  String get smartRoutingSub =>
      'سایت‌های منطقه‌ای مستقیم می‌روند؛ با روشن بودنش در حجم صرفه‌جویی می‌شود';

  @override
  String get smartIranTitle => 'مسیریابی هوشمند ایران';

  @override
  String get smartIranSubtitle =>
      'برنامه‌ها و سایت‌های ایرانی در روش‌های پوشش‌داده‌شده مستقیم می‌روند';

  @override
  String get smartIranExplain =>
      'پوشش به روش اتصال بستگی دارد. در V2Ray (از جمله انتقال‌های RegionHop و DNSTT و OLCRTC): (1) برنامه‌های ایرانی مثل بانک‌ها، اسنپ، دیوار، بله و روبیکا کاملاً بیرون از VPN می‌مانند؛ (2) آی‌پی‌های ایران از تونل بیرون می‌روند؛ و (3) دامنه‌های .ir و ده‌ها هزار سایت ایرانی دیگر مستقیم باز می‌شوند. در bridge لایهٔ 3 (فقط وقتی تنظیم L3 bridge روشن است، برای پروفایل‌های WireGuard/Tailscale): مورد (1) به‌علاوهٔ فقط دامنه‌های .ir — بدون آی‌پی‌های ایران و بدون فهرست گسترده‌تر سایت‌ها. در Mozilla و WARP و MASQUE فقط مورد (1) اعمال می‌شود. Lantern، OpenVPN، Psiphon، URnetwork و WireGuard مستقل پوشش داده نمی‌شوند. از اتصال بعدیِ بعد از روشن کردن اعمال می‌شود.';

  @override
  String get smartIranLists => 'فهرست‌ها';

  @override
  String get smartIranIpRanges => 'رنج‌های آی‌پی ایران (فقط V2Ray)';

  @override
  String get smartIranDomains => 'دامنه‌های ایرانی';

  @override
  String get smartIranDomainsValue =>
      'V2Ray: همهٔ .ir + حدود 57,000 سایت · bridge: فقط .ir';

  @override
  String get smartIranListsNote =>
      'منبع: Chocolate4U/Iran-v2ray-rules که هر روز ساخته می‌شود. این بیلد فهرست‌های روز ساخت را همراه دارد؛ به‌روزرسانی خودکار در بیلد بعدی می‌آید.';

  @override
  String get smartIranAppsOutside =>
      'برنامه‌هایی که در روش‌های پوشش‌داده‌شده بیرون می‌مانند';

  @override
  String get smartIranNoIranianApp => 'برنامهٔ ایرانی‌ای پیدا نشد';

  @override
  String get smartIranShowAll => 'نمایش همهٔ برنامه‌ها برای افزودن';

  @override
  String get smartIranIranianOnly => 'فقط برنامه‌های ایرانی';

  @override
  String get smartIranSuggested => 'پیشنهاد';

  @override
  String get smartIranAppsNote =>
      'در روش‌های پوشش‌داده‌شده، برنامه‌های ایرانی خودکار پیدا می‌شوند؛ هر کدام را می‌توانید خاموش کنید یا برنامهٔ دیگری اضافه کنید.';

  @override
  String get smartIranNoApps => 'فهرست برنامه‌های نصب‌شده خوانده نشد.';

  @override
  String smartIranIpRangesValue(String ipv4, String ipv6) {
    return 'آی‌پی نسخه 4: $ipv4 · آی‌پی نسخه 6: $ipv6';
  }

  @override
  String smartIranOutsideCount(String count) {
    return '$count برنامه در روش‌های پوشش‌داده‌شده، وقتی فعال شود، بیرون از VPN می‌ماند.';
  }

  @override
  String get sniffing => 'اسنیفینگ';

  @override
  String get socksPort => 'پورت SOCKS محلی';

  @override
  String get sortByDelay => 'مرتب‌سازی بر اساس تأخیر';

  @override
  String get sortByName => 'مرتب‌سازی بر اساس نام';

  @override
  String get speedTest => 'تست سرعت';

  @override
  String get startFailed => 'تونل شروع نشد — گزارش‌های هسته را ببینید';

  @override
  String get statusConnected => 'متصل';

  @override
  String get statusDisconnected => 'قطع';

  @override
  String get subAdded => 'اشتراک اضافه شد';

  @override
  String get subAutoUpdate => 'به‌روزرسانی خودکار';

  @override
  String get subNameHint => 'نام (اختیاری)';

  @override
  String subUsedOf(String used, String total) {
    return '$used از $total گیگابایت استفاده شده';
  }

  @override
  String get subscriptionsTitle => 'اشتراک‌ها';

  @override
  String get unsupportedProtocol => 'هسته از این پروتکل پشتیبانی نمی‌کند';

  @override
  String get updateAll => 'به‌روزرسانی همه';

  @override
  String get updateOnLaunch => 'به‌روزرسانی هنگام اجرا اگر کهنه بود';

  @override
  String usedPercent(String percent) {
    return '$percent٪ استفاده شده';
  }

  @override
  String get versionRow => 'نسخه';

  @override
  String get working => 'در حال انجام…';

  @override
  String get subUpdateFailed => 'به‌روزرسانی ناموفق بود';

  @override
  String get updateSubscriptions => 'به‌روزرسانی اشتراک‌ها';

  @override
  String get updateThisSubscription => 'به‌روزرسانی این اشتراک';

  @override
  String get manageSubscriptions => 'مدیریت اشتراک‌ها';

  @override
  String get subNotUpdatedYet => 'هنوز به‌روزرسانی نشده';

  @override
  String subUpdateFailedAttempts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'به‌روزرسانی ناموفق بود ($count تلاش)',
    );
    return '$_temp0';
  }

  @override
  String get infoRow => 'اطلاعات';

  @override
  String get connectAction => 'اتصال';

  @override
  String get resetStats => 'بازنشانی آمار';

  @override
  String get psiphonRegionAuto => 'خودکار';

  @override
  String get psiphonExitRegion => 'منطقهٔ خروجی';

  @override
  String get psiphonLocalProxies => 'پروکسی‌های محلی';

  @override
  String get psiphonVpnMode => 'VPN';

  @override
  String get psiphonProxyOnly => 'فقط پروکسی';

  @override
  String get psiphonConnectionMode => 'حالت اتصال';

  @override
  String get psiphonNextConnectHint => 'تغییرات در اتصال بعدی اعمال می‌شوند.';

  @override
  String get psiphonUpstreamProxy => 'پروکسی بالادستی';

  @override
  String get psiphonUpstreamHint =>
      'سایفون اول از این پروکسی وصل می‌شود (اختیاری). یک نشانی مثل http://user:pass@host:port یا socks5://host:port.';

  @override
  String get psiphonTransports => 'ترابردها';

  @override
  String get psiphonTransportsAuto => 'خودکار';

  @override
  String get psiphonNoAccount =>
      'نیازی به حساب نیست — سایفون رایگان و ناشناس است.';

  @override
  String get psiphonLogs => 'گزارش‌های سایفون';

  @override
  String get emberBuiltBy => 'Built by Ralysnd';

  @override
  String get emberCheck => 'بررسی';

  @override
  String get emberInfoCheckUpdates => 'بررسی به‌روزرسانی';

  @override
  String get emberInfoLatestBuild => 'شما از آخرین ساخت استفاده می‌کنید';

  @override
  String get emberInfoLicenses => 'مجوزهای متن‌باز';

  @override
  String emberInfoSourceGithub(String githubRepo) {
    return 'کد منبع در GitHub — $githubRepo';
  }

  @override
  String emberInfoUpdateAvailable(String latDigits) {
    return 'ساخت $latDigits در دسترس است';
  }

  @override
  String emberInfoVersionBuild(
    String versionRow,
    String latDigits,
    String latDigits2,
  ) {
    return '$versionRow $latDigits • نسخه ساخت $latDigits2';
  }

  @override
  String get emberView => 'مشاهده';

  @override
  String emberHome100(String value, String latDigits) {
    return '$value · $latDigits/100';
  }

  @override
  String get emberHomeAConnectionFailedRun =>
      'یک اتصال ناموفق بود. آزمایشگاه راهبرد DPI را اجرا کنید تا مشخص شود کدام راهبرد روی این شبکه ترافیک عبور می‌دهد.';

  @override
  String emberHomeAmneziawgHandshakeSAgo(String latDigits) {
    return 'AmneziaWG · دست‌دهی $latDigits ثانیه پیش';
  }

  @override
  String get emberHomeAmneziawgWaitingForHandshake =>
      'AmneziaWG · در انتظار دست‌دهی…';

  @override
  String get emberHomeCheckAgain => 'بررسی دوباره';

  @override
  String get emberHomeCheckExitIpQuality => 'بررسی کیفیت IP خروجی';

  @override
  String get emberHomeChecksTheSelectedServer =>
      'سرور انتخاب‌شده را مرحله‌به‌مرحله بررسی می‌کند و یافته‌ها را به زبان ساده می‌گوید.';

  @override
  String get emberHomeCloudflareRefusedTheSaved =>
      'Cloudflare هویت ذخیره‌شدهٔ WARP را رد کرد.';

  @override
  String get emberHomeConnect => 'اتصال';

  @override
  String get emberHomeConnected => 'متصل';

  @override
  String get emberHomeConnectedTheRunningConfig =>
      'متصل — پیکربندی در حال اجرا در فهرست نیست';

  @override
  String get emberHomeConnectedThisSessionRuns =>
      'متصل — این نشست روی WARP اجرا می‌شود.';

  @override
  String get emberHomeConnecting => 'در حال اتصال';

  @override
  String get emberHomeConnectionCheck => 'بررسی اتصال';

  @override
  String emberHomeCoreRestartedThisSession(String latDigits) {
    return 'هسته در این نشست $latDigits بار بازشروع شد';
  }

  @override
  String get emberHomeCouldNotCheckThe =>
      'IP خروجی بررسی نشد — سرویس جستجو پاسخ نداد.';

  @override
  String get emberHomeDatacenterIp => 'IP دیتاسنتر';

  @override
  String emberHomeDelayMs(String latDigits) {
    return 'تأخیر $latDigits میلی‌ثانیه';
  }

  @override
  String get emberHomeDisconnected => 'قطع شد';

  @override
  String get emberHomeDnsttSettings => 'تنظیمات DNSTT';

  @override
  String get emberHomeEmberwarp => 'EmberWarp';

  @override
  String get emberHomeExitAnswering => 'خروجی پاسخ می‌دهد';

  @override
  String get emberHomeExitLeg => 'پای خروجی';

  @override
  String get emberHomeExitNotVerifiedYet => 'خروجی هنوز تأیید نشده است';

  @override
  String emberHomeFailed(String pingLabel) {
    return '$pingLabel: ناموفق';
  }

  @override
  String emberHomeGbLeft(String fmtGigabytes, String fmtGigabytes2) {
    return '$fmtGigabytes / $fmtGigabytes2 گیگابایت باقی‌مانده';
  }

  @override
  String get emberHomeKnownProxy => 'پروکسی شناخته‌شده';

  @override
  String get emberHomeLastDelayTestFailed => 'آخرین آزمون تأخیر ناموفق بود';

  @override
  String emberHomeLastSessionEnded(String lastTeardownReason) {
    return 'نشست قبلی پایان یافت: $lastTeardownReason';
  }

  @override
  String emberHomeLeakWarning(String leakWarning) {
    return 'هشدار نشت: $leakWarning';
  }

  @override
  String emberHomeL3BridgeTo(String kind) {
    return 'پل L3 به $kind';
  }

  @override
  String get emberHomeMobileNetwork => 'شبکهٔ موبایل';

  @override
  String get emberHomeMozillaIsNotAnswering => 'Mozilla پاسخ نمی‌دهد';

  @override
  String get emberHomeMozillaNeedsAnAccount => 'Mozilla به حساب نیاز دارد';

  @override
  String emberHomeMs(String latDigits) {
    return '$latDigits MS';
  }

  @override
  String get emberHomeNoWarpIdentityYet =>
      'هنوز هویت WARP وجود ندارد — اولین اتصال یکی ثبت می‌کند (رایگان و ناشناس).';

  @override
  String get emberHomeNotDelayTestedYet => 'هنوز آزمون تأخیر نشده است';

  @override
  String get emberHomeOlcrtcSettings => 'تنظیمات OLCRTC';

  @override
  String get emberHomeOpenAccount => 'باز کردن حساب';

  @override
  String get emberHomePing => 'PING';

  @override
  String get emberHomePluginNotApplied => 'افزونه اعمال نشد';

  @override
  String get emberHomeProvingTraffic => 'در حال اثبات ترافیک';

  @override
  String get emberHomeRenewWarpKey => 'تمدید کلید WARP';

  @override
  String get emberHomeRunCheck => 'اجرای بررسی';

  @override
  String get emberHomeSession => 'نشست';

  @override
  String get emberHomeSession2 => 'نشست';

  @override
  String get emberHomeSignInWithA =>
      'برای استفاده از Mozilla با یک حساب Firefox در بخش حساب وارد شوید. اگر Mozilla در این منطقه مسدود است، در بخش حساب روی «آماده‌سازی اکنون» بزنید تا گذرنامهٔ آن ابتدا از طریق موتور دیگری گرفته شود — سپس خود تونل مستقیم متصل می‌شود.';

  @override
  String get emberHomeStartingMozilla => 'در حال شروع Mozilla…';

  @override
  String emberHomeSubscription(String value) {
    return 'اشتراک · $value';
  }

  @override
  String emberHomeTheConnectionToFailed(String value) {
    return 'اتصال به $value ناموفق بود. آزمایشگاه راهبرد DPI را اجرا کنید تا مشخص شود کدام راهبرد روی این شبکه ترافیک عبور می‌دهد.';
  }

  @override
  String get emberHomeTheEmberwarpSessionCould =>
      'نشست EmberWarp نتوانست شروع شود.';

  @override
  String get emberHomeTheMozillaCoreIs =>
      'هستهٔ Mozilla هنوز در حال بارگذاری است.';

  @override
  String get emberHomeTheMozillaCoreStopped =>
      'هستهٔ Mozilla دیگر پاسخ نمی‌دهد. دوباره تلاش کنید یا موتور دیگری را از بالا انتخاب کنید.';

  @override
  String get emberHomeTheSavedIdentityIs =>
      'هویت ذخیره‌شده مرده است. تمدید، یک هویت تازه ثبت می‌کند — هیچ چیز دیگری تغییر نمی‌کند.';

  @override
  String emberHomeThisSessionIsRunning(String value) {
    return 'این نشست روی $value در حال اجراست.';
  }

  @override
  String get emberHomeThisSessionLeavesThrough =>
      'این نشست پس از پروکسی از EmberWarp خارج می‌شود — سایت‌ها یک خروجی WARP می‌بینند.';

  @override
  String get emberHomeTraffic => 'ترافیک';

  @override
  String get emberHomeTunnelUp => 'تونل برقرار است';

  @override
  String get emberHomeUnderlay => 'لایهٔ زیرین';

  @override
  String get emberHomeV2raySelectedConfig => 'V2RAY · پیکربندی انتخاب‌شده';

  @override
  String get emberHomeV2raySessionsConnectDirectly =>
      'نشست‌های V2Ray مستقیم متصل می‌شوند.';

  @override
  String get emberHomeV2raySessionsLeaveThrough =>
      'نشست‌های V2Ray از خود پروکسی خارج می‌شوند.';

  @override
  String get emberHomeV2raySessionsWillConnect =>
      'نشست‌های V2Ray از طریق یک تونل DNS (DNSTT) در زیر متصل می‌شوند — به dnstt-server شما در سمت دیگر نیاز دارد.';

  @override
  String get emberHomeV2raySessionsWillConnect2 =>
      'نشست‌های V2Ray از طریق یک تونل Psiphon در زیر متصل می‌شوند.';

  @override
  String get emberHomeV2raySessionsWillConnect3 =>
      'نشست‌های V2Ray از طریق یک تونل تماس تصویری WebRTC (OLCRTC) در زیر متصل می‌شوند — به سرور olcrtc شما در همان اتاق تماس در سمت دیگر نیاز دارد.';

  @override
  String get emberHomeV2raySessionsWillConnect4 =>
      'نشست‌های V2Ray از طریق هستهٔ EmberWarp در زیر متصل می‌شوند.';

  @override
  String get emberHomeV2raySessionsWillConnect5 =>
      'نشست‌های V2Ray ابتدا از طریق پروکسی متصل می‌شوند و سپس از هستهٔ EmberWarp خارج می‌شوند — امنیت بیشتر: سایت‌ها خروجی WARP می‌بینند و پروکسی فقط ترافیک WARP را می‌بیند.';

  @override
  String get emberHomeViaMieru => 'از طریق Mieru';

  @override
  String get emberHomeViaSingBox => 'از طریق sing-box';

  @override
  String get emberHomeWalksTheLiveTunnel =>
      'تونل زنده را مرحله‌به‌مرحله بررسی می‌کند و یافته‌ها را به زبان ساده می‌گوید.';

  @override
  String get emberHomeWarpThroughCloudflareS =>
      'WARP از طریق درگاه‌های MASQUE / WireGuard کلودفلر.';

  @override
  String get emberSettingsAConfigThatFails =>
      'پیکربندی‌ای که 3 بار روی این شبکه ناموفق شود نشان‌دار می‌شود و انتخاب‌های خودکار تا بازیابی آن را رد می‌کنند';

  @override
  String get emberSettingsAConnectStartsFrom =>
      'اتصال از سریع‌ترین عضو آزموده‌شدهٔ گروه پیکربندی شروع می‌شود به‌جای آن‌که روی آن زده‌اید؛ اگر ناموفق شود جایگزینی همچنان گروه را می‌پیماید. خاموش: مانند قبل پیکربندی زده‌شده شروع می‌شود.';

  @override
  String get emberSettingsADifferentBrowserFingerprint =>
      'در هر اتصال تازه یک اثر انگشت مرورگر متفاوت (Chrome و Firefox و Safari و iOS)، برای پیکربندی‌هایی که اثر انگشت خودشان را تنظیم نمی‌کنند';

  @override
  String get emberSettingsAFailedSubscriptionFetch =>
      'اگر دانلود اشتراک مستقیم ناموفق باشد، یک بار از راه پروکسی محلی تونل در حال اجرا دوباره تلاش می‌شود (فقط وقتی آن پروکسی پاسخ دهد). در این حالت ارائه‌دهنده به‌جای آی‌پی واقعی شما، آی‌پی خروجی VPN را می‌بیند. پیش‌فرض خاموش است.';

  @override
  String emberSettingsAFixedHttpProxy(String browserPort) {
    return 'یک پروکسی HTTP ثابت روی 127.0.0.1:$browserPort در هنگام اتصال. خودتان مرورگر را به آن نشانه بگیرید — چیزی برای شما پیکربندی نمی‌شود.';
  }

  @override
  String get emberSettingsANewRuleIn => 'یک قاعدهٔ تازه در سازندهٔ دیداری';

  @override
  String get emberSettingsASingleDelayTest =>
      'یک آزمون تأخیر تنها همچنین دور دوم را وقتی اتصال آزمون هنوز باز است اندازه می‌گیرد و فهرست سرور آن مقدار گرم را کنار مقدار سرد نشان می‌دهد';

  @override
  String get emberSettingsAccountsHostedProxiesAnd =>
      'حساب‌ها، پروکسی‌های میزبانی‌شده و موجودی‌ها';

  @override
  String get emberSettingsAddRule => 'افزودن قاعده';

  @override
  String get emberSettingsAfterASubscriptionUpdate =>
      'پس از به‌روزرسانی اشتراک، نام سرورهایش بی‌درنگ resolve و پاسخ‌ها نگه داشته می‌شوند تا نامی که resolve نمی‌شود هنگام به‌روزرسانی دیده شود، نه هنگام اتصال';

  @override
  String get emberSettingsAllApps => 'همهٔ برنامه‌ها';

  @override
  String get emberSettingsAllDnsPresets => 'همهٔ پیش‌تنظیم‌های DNS';

  @override
  String get emberSettingsAppLock => 'قفل برنامه';

  @override
  String get emberSettingsAppUpdates => 'به‌روزرسانی‌های برنامه';

  @override
  String get emberSettingsAppliesAtNextConnect => 'در اتصال بعدی اعمال می‌شود.';

  @override
  String get emberSettingsAppliesTheFragmentSplit =>
      'تقسیم تکه را داخل اتصال (FinalMask) اعمال می‌کند به‌جای شماره‌گیر زنجیره‌ای — سازوکار جدیدتر هسته. خاموش: مانند قبل شماره‌گیر زنجیره‌ای.';

  @override
  String get emberSettingsAppliesThePacketSize =>
      'باند اندازهٔ بسته‌ای را که پیکربندی gecko در پیوندش دارد (کمینه/بیشینهٔ اندازهٔ بستهٔ gecko) از طریق موتور sing-box اعمال می‌کند. خاموش: پیکربندی‌های gecko مانند قبل بدون باند اندازه متصل می‌شوند.';

  @override
  String emberSettingsAppliesToVlessVmess(String muxSub) {
    return '$muxSub برای پیکربندی‌های VLESS و VMess اعمال می‌شود.';
  }

  @override
  String get emberSettingsAppliesToWireguardLantern =>
      'برای تونل‌های WireGuard و Lantern و Psiphon اعمال می‌شود. هستهٔ V2Ray از DNS راه‌دور بالا استفاده می‌کند.';

  @override
  String get emberSettingsAsIs => 'همان‌طور که هست';

  @override
  String get emberSettingsAssistantAllowChanges => 'دستیار: اجازهٔ تغییرات';

  @override
  String get emberSettingsAssistantAllowChecks => 'دستیار: اجازهٔ بررسی‌ها';

  @override
  String get emberSettingsAssistantDiagnostics => 'عیب‌یابی دستیار';

  @override
  String get emberSettingsAttributeEachSessionS =>
      'تخلیهٔ باتری هر نشست را به موتوری که متصل بود نسبت بده (یک برآورد)';

  @override
  String get emberSettingsAutoFastestGroup => 'گروه خودکار-سریع‌ترین';

  @override
  String get emberSettingsAutoMtuDiscovery => 'کشف خودکار MTU';

  @override
  String get emberSettingsAutomaticPicksPreferThe =>
      'انتخاب‌های خودکار شکل پروتکلی را ترجیح می‌دهند که این شبکه پاسخ می‌دهد و از اتصال‌های گذشته آموخته شده است. خاموش: انتخاب‌ها مانند قبل نسبت به پروتکل نابینا هستند.';

  @override
  String get emberSettingsAutomationDiagnostics => 'خودکارسازی و عیب‌یابی';

  @override
  String get emberSettingsBackupSavedToA => 'پشتیبان در یک فایل ذخیره شد';

  @override
  String get emberSettingsBalancerGroupsQuarantineMembers =>
      'گروه‌های متوازن‌ساز اعضایی را که پیوسته ناموفق‌اند قرنطینه می‌کنند و ذخیره‌ها را جای آن‌ها می‌آورند. خاموش: گروه‌ها دقیقاً مانند قبل ساخته می‌شوند.';

  @override
  String get emberSettingsBatteryReport => 'گزارش باتری';

  @override
  String get emberSettingsBatteryUsageReport => 'گزارش مصرف باتری';

  @override
  String get emberSettingsBeforeAV2rayConnect =>
      'پیش از اتصال V2Ray، دربارهٔ برنامه‌های VPN یا پالایش دیگر و تنظیمات VPNای که می‌توانند با تونل تداخل کنند هشدار بده. این هشدار هرگز اتصال را مسدود نمی‌کند.';

  @override
  String get emberSettingsBetaNewestReleaseIncluding =>
      'بتا — تازه‌ترین نسخه، شامل پیش‌نسخه‌ها';

  @override
  String get emberSettingsBlockAdsTrackers => 'مسدود کردن تبلیغات و ردیاب‌ها';

  @override
  String get emberSettingsBlockAllTrafficWhile =>
      'همهٔ ترافیک را وقتی تونل پایین است مسدود کن، از جمله هنگام انتظار برای اتصال خودکار مجدد. نشست‌های Psiphon و Lantern و OpenVPN و URnetwork نیز پوشش داده می‌شوند؛ Mozilla و AmneziaWG نه.';

  @override
  String get emberSettingsBlockAllTrafficWhile2 =>
      'همهٔ ترافیک را وقتی تونل پایین است مسدود کن، از جمله هنگام انتظار برای اتصال خودکار مجدد.';

  @override
  String get emberSettingsBlockQuicAllUdp => 'مسدود کردن QUIC (همهٔ UDP/443)';

  @override
  String get emberSettingsBrowserPort => 'پورت مرورگر';

  @override
  String get emberSettingsBrowserSignInFallback => 'ورود جایگزین با مرورگر';

  @override
  String get emberSettingsBuildATwoHop =>
      'یک مسیر دوسکویی بسازید: یک موتور لایهٔ زیرین زیر یکی از پیکربندی‌های شما';

  @override
  String get emberSettingsBuildRoutingRulesAs =>
      'قواعد مسیریابی را به‌صورت کارت‌های شرطی بسازید به‌جای فهرست‌های خام';

  @override
  String get emberSettingsByedpiDesyncHop => 'پرش desync بای‌دی‌پی‌آی';

  @override
  String get emberSettingsBypassChina => 'دور زدن چین';

  @override
  String get emberSettingsBypassIran => 'دور زدن ایران';

  @override
  String get emberSettingsBypassLan => 'دور زدن LAN';

  @override
  String get emberSettingsCamouflageIcon => 'آیکون استتاری';

  @override
  String get emberSettingsCancel => 'لغو';

  @override
  String get emberSettingsCancelDownload => 'لغو دانلود';

  @override
  String get emberSettingsChangesCouldNotBe => 'تغییرات روی دیسک ذخیره نشدند';

  @override
  String emberSettingsCheckTheseLines(String value) {
    return 'این خطوط را بررسی کنید: $value';
  }

  @override
  String get emberSettingsCheckingGithub => 'در حال بررسی GitHub…';

  @override
  String get emberSettingsClear => 'پاک کردن';

  @override
  String get emberSettingsConcurrentStreamsPerConnection =>
      'جریان‌های هم‌زمان در هر اتصال';

  @override
  String get emberSettingsConfigMixins => 'میکسین‌های پیکربندی';

  @override
  String emberSettingsConfigSCutRestore(String length) {
    return '$length پیکربندی بریده شد — آن‌ها را اینجا بازیابی کنید';
  }

  @override
  String get emberSettingsConflictWarnings => 'هشدارهای تداخل';

  @override
  String get emberSettingsConnectToWiFi =>
      'برای دیدن نشانی به وای‌فای متصل شوید.';

  @override
  String get emberSettingsConnectedButBlockedAlert => 'هشدار متصل-اما-مسدود';

  @override
  String get emberSettingsAutoFreezeDiagnostics => 'تشخیص خودکار فریز و تونل';

  @override
  String get emberSettingsAutoFreezeDiagnosticsSub =>
      'ثبت یافتهٔ فریز و آزمون 4 سایت ثابت از داخل تونل هنگام ناموفق بودن اثبات اتصال. خاموش: هیچ‌چیز خودکار اجرا نمی‌شود؛ بررسی دستی همچنان کار می‌کند';

  @override
  String get emberSettingsConnectionColumns => 'ستون‌های اتصال';

  @override
  String get emberSettingsCopied => 'کپی شد.';

  @override
  String get emberSettingsCoreCrashAutoRecovery =>
      'بازیابی خودکار از خرابی هسته';

  @override
  String get emberSettingsCoreEngineAndCrash =>
      'گزارش‌های هسته، موتور و خرابی برای همهٔ موتورها';

  @override
  String get emberSettingsCoreSettings => 'تنظیمات هسته';

  @override
  String get emberSettingsCoresTestingAtOnceWhen =>
      'هسته‌های در حال آزمون هم‌زمان هنگام پینگ یک اشتراک یا گروه';

  @override
  String get emberSettingsCouldNotBeRead =>
      'از هسته خوانده نشد — برای تلاش دوباره بزنید';

  @override
  String get emberSettingsCreatedOnTheNext => 'در واکشی بعدی ساخته می‌شود';

  @override
  String get emberSettingsCurrentVersion => 'نسخهٔ کنونی';

  @override
  String get emberSettingsCustomChains => 'زنجیره‌های سفارشی';

  @override
  String get emberSettingsCustomDnsHosts => 'هاست‌های DNS سفارشی';

  @override
  String emberSettingsCutAfterConsecutiveUnanswered(
    String pingSweepFailStrikes,
  ) {
    return 'برش پس از $pingSweepFailStrikes جاروب بی‌پاسخ پیاپی';
  }

  @override
  String get emberSettingsDailyProblemReport => 'گزارش روزانهٔ مشکلات';

  @override
  String get emberSettingsDedicatedBrowserPort => 'پورت اختصاصی مرورگر';

  @override
  String get emberSettingsDelayBetweenFragmentsMs =>
      'تأخیر بین تکه‌ها (میلی‌ثانیه)';

  @override
  String get emberSettingsDelayTestTimeout => 'مهلت آزمون تأخیر';

  @override
  String get emberSettingsDelayTestsTheStarred =>
      'پیکربندی‌های ستاره‌دار را در بازه‌ای آزمون تأخیر می‌کند تا علاقه‌مندی‌های مرده پیش از نیاز دیده شوند';

  @override
  String get emberSettingsDestinationOverrideForHttp =>
      'بازنویسی مقصد برای ترافیک HTTP';

  @override
  String get emberSettingsDestinationOverrideForQuic =>
      'بازنویسی مقصد برای ترافیک QUIC';

  @override
  String get emberSettingsDestinationOverrideForTls =>
      'بازنویسی مقصد برای TLS (SNI)';

  @override
  String get emberSettingsDeviceHwidHeader => 'هدر HWID دستگاه';

  @override
  String get emberSettingsDeviceId => 'شناسهٔ دستگاه';

  @override
  String get emberSettingsDeviceIdCopied => 'شناسهٔ دستگاه کپی شد';

  @override
  String get emberSettingsDiagnosticsPullByQr => 'کشیدن عیب‌یابی با QR';

  @override
  String get emberSettingsDialThroughTheByedpi =>
      'از طریق پروکسی desync بای‌دی‌پی‌آی در جلوی سرور پروکسی شماره‌گیری کن — راهبردهای zap آزمایشگاه DPI، انتخاب‌شده با دست. در اتصال بعدی اعمال می‌شود.';

  @override
  String get emberSettingsDisableDnsCache => 'غیرفعال کردن کش DNS';

  @override
  String emberSettingsDisconnectsAtPerSession(String latDigits) {
    return 'در $latDigits در هر نشست قطع می‌کند (در 80% هشدار می‌دهد)';
  }

  @override
  String get emberSettingsDisconnectsTheRunningEngine =>
      'وقتی دستگاه می‌خوابد، موتور در حال اجرا را قطع می‌کند به‌جای نگه داشتن تونل در طول شب. تا وقتی فرایند برنامه زنده است عمل می‌کند. خاموش: رفتار خواب بدون تغییر است.';

  @override
  String get emberSettingsDiscoverWorkingEndpointsWith =>
      'نقاط پایانی کارا را با موتور SenPaiScanner کشف کنید؛ نتایج برتر را به‌عنوان پروفایل وارد کنید';

  @override
  String get emberSettingsDnsFallback => 'جایگزین DNS';

  @override
  String get emberSettingsDnsGroup => 'گروه DNS';

  @override
  String get emberSettingsDnsTcpTlsFirst =>
      'DNS ← TCP ← TLS ← اولین درخواست، همراه با راه‌حل اولین پلهٔ ناموفق';

  @override
  String get emberSettingsDownloadedReadyToInstall =>
      'دانلود شد — آمادهٔ نصب · تأییدنشده (فید هیچ چکسامی منتشر نکرد)';

  @override
  String get emberSettingsDownloadedReadyToInstall2 =>
      'دانلود شد — آمادهٔ نصب · چکسام تأیید شد';

  @override
  String emberSettingsDownloading(String latDigits) {
    return 'در حال دانلود… $latDigits%';
  }

  @override
  String get emberSettingsDpiLabRacing => 'مسابقهٔ آزمایشگاه DPI';

  @override
  String get emberSettingsDpiStrategyLab => 'آزمایشگاه راهبرد DPI';

  @override
  String get emberSettingsDropsEveryUdpPacket =>
      'هر بستهٔ UDP به پورت 443 را می‌اندازد، QUIC باشد یا نه، تا برنامه‌ها به TCP برگردند. فقط نشست‌های V2Ray — DNS-over-QUIC را پوشش نمی‌دهد که روی نقطهٔ پایانی محلی resolve می‌شود.';

  @override
  String get emberSettingsDynamicProtocolSelection => 'انتخاب پویای پروتکل';

  @override
  String get emberSettingsEmberBackup => 'پشتیبان Ember';

  @override
  String get emberSettingsEmberKeptACopy =>
      'Ember یک نسخه از فایل آسیب‌دیده نگه داشت و با مقادیر پیش‌فرض شروع کرد. پین قفل برنامه و ورود همگام‌سازی GitHub شما باقی نماند — آن‌ها را اینجا دوباره تنظیم کنید.';

  @override
  String get emberSettingsEnablesTheScanPage =>
      'صفحهٔ اسکن را فعال می‌کند: دست‌دهی‌های واقعی TLS به جبهه‌های کاندیدا، رتبه‌بندی‌شده بر اساس زمان پاسخ';

  @override
  String get emberSettingsEncryptedBackupOfYour =>
      'پشتیبان رمزگذاری‌شده از پیکربندی‌های شما در GitHub خودتان';

  @override
  String get emberSettingsEngineLogs => 'گزارش‌های موتور';

  @override
  String get emberSettingsEnterAPassword => 'یک گذرواژه وارد کنید.';

  @override
  String get emberSettingsEnterAPortBetween =>
      'یک پورت بین 1024 و 65535 وارد کنید.';

  @override
  String get emberSettingsEnterAPortNumber => 'یک شماره پورت وارد کنید.';

  @override
  String get emberSettingsEnterAUsername => 'یک نام کاربری وارد کنید.';

  @override
  String get emberSettingsEnterAUsernameAnd =>
      'یک نام کاربری و گذرواژه وارد کنید — تا آن زمان پروکسی‌های محلی ورود ندارند.';

  @override
  String get emberSettingsEnterAUsernameAnd2 =>
      'یک نام کاربری و گذرواژه وارد کنید — تا آن زمان اشتراک‌گذاری فقط روی همین دستگاه می‌ماند.';

  @override
  String emberSettingsEveryMinutes(String scheduledTestIntervalMin) {
    return 'هر $scheduledTestIntervalMin دقیقه';
  }

  @override
  String get emberSettingsExcludedExitCountries => 'کشورهای خروجی حذف‌شده';

  @override
  String get emberSettingsExitMonitor => 'ناظر خروجی';

  @override
  String get emberSettingsExperimentalMozillaSServers =>
      'آزمایشی: سرورهای Mozilla شاید HTTP/1.1 را نپذیرند. اگر اتصال ناموفق بود، به HTTP/2 بازگردید.';

  @override
  String get emberSettingsFallbackChain => 'زنجیرهٔ جایگزین';

  @override
  String get emberSettingsFallbackDns => 'DNS جایگزین';

  @override
  String get emberSettingsFallbackGroups => 'گروه‌های جایگزین';

  @override
  String get emberSettingsFastFailover => 'جایگزینی سریع';

  @override
  String get emberSettingsFetchARemoteRule =>
      'یک مجموعه‌قواعد راه‌دور بگیرید و در فهرست‌های قواعد سفارشی بالا ادغام کنید';

  @override
  String get emberSettingsFetchViaTunnel => 'واکشی از طریق تونل';

  @override
  String get emberSettingsFetchedThroughAnotherEngine =>
      'از طریق موتور دیگری گرفته شد؛ برای تازه‌سازی روی آماده‌سازی بزنید';

  @override
  String get emberSettingsFilteringProbe => 'کاوش پالایش';

  @override
  String get emberSettingsFindingTheLocalAddress => 'در حال یافتن نشانی محلی…';

  @override
  String get emberSettingsFindsWhichFrontsThis =>
      'می‌یابد این شبکه کدام جبهه‌ها را عبور می‌دهد';

  @override
  String get emberSettingsFixedPerEngineV2ray =>
      'برای هر موتور ثابت است: V2Ray و WARP توقف و تعویض سرور را ارائه می‌دهند؛ Psiphon و Lantern و OpenVPN قطع اتصال را ارائه می‌دهند.';

  @override
  String get emberSettingsForTheDomainsIn =>
      'برای دامنه‌های موجود در قواعد شما، موتور sing-box پیش از دست‌دهی واقعی یک سلام TLS جعلی با نام فریب به پالایشگر نشان می‌دهد. خاموش: مانند قبل سلام جعلی نیست.';

  @override
  String get emberSettingsFragmentInterval => 'فاصلهٔ تکه‌بندی';

  @override
  String get emberSettingsFragmentLength => 'طول تکه';

  @override
  String get emberSettingsFragmentPackets => 'تکه‌بندی بسته‌ها';

  @override
  String get emberSettingsFragmentViaFinalmask => 'تکه‌بندی از طریق FinalMask';

  @override
  String get emberSettingsGatherConfigsIntoGroups =>
      'پیکربندی‌ها را با قواعد خودتان در گروه‌ها جمع کنید (پروتکل، نام، تأخیر، …)';

  @override
  String get emberSettingsGeckoPacketSizesHysteria2 =>
      'اندازه‌های بستهٔ Gecko (Hysteria2)';

  @override
  String get emberSettingsGlobalAndIranianResolvers =>
      'ریزولورهای جهانی و ایرانی — فیلد DNS راه‌دور را پر می‌کند';

  @override
  String get emberSettingsGlobalAndIranianResolvers2 =>
      'ریزولورهای جهانی و ایرانی — فیلد DNS محلی را پر می‌کند';

  @override
  String get emberSettingsGoogleCloudflareAndQuad9 =>
      'Google و Cloudflare و Quad9 به نوبت پرسیده می‌شوند؛ آن‌که کار کند می‌ماند';

  @override
  String get emberSettingsGuardianPass => 'گذرنامهٔ گاردین';

  @override
  String get emberSettingsGuidedDiagnosis => 'تشخیص هدایت‌شده';

  @override
  String get emberSettingsHealthTestInterval => 'فاصلهٔ آزمون سلامت';

  @override
  String emberSettingsHiddenTapToChoose(String latDigits) {
    return '$latDigits پنهان — بزنید تا انتخاب کنید نمای اتصال‌ها چه نشان دهد';
  }

  @override
  String get emberSettingsHoursBetweenAutomaticSubscription =>
      'ساعت بین به‌روزرسانی‌های خودکار اشتراک';

  @override
  String get emberSettingsHowLongEachTest =>
      'هر درخواست آزمون چقدر منتظر پاسخ می‌ماند';

  @override
  String get emberSettingsHowOftenTheScheduled =>
      'آزمون زمان‌بندی‌شده هر چند وقت می‌تواند اجرا شود';

  @override
  String get emberSettingsHowThisNetworkTreats =>
      'این شبکه با UDP و DNS و نام‌های TLS چگونه رفتار می‌کند';

  @override
  String get emberSettingsHowTunnelPacketsReach =>
      'بسته‌های تونل چگونه به هستهٔ V2Ray می‌رسند. Hev پل جدید است؛ tunlink قدیمی همان پیش از 2155 است. در اتصال بعدی اعمال می‌شود.';

  @override
  String get emberSettingsIfAConnectedConfig =>
      'اگر یک پیکربندی متصل بمیرد، به‌صورت خودکار به بعدی در گروهش برو — اتصال دستی همیشه دقیقاً همان پیکربندی‌ای را امتحان می‌کند که انتخاب کردید';

  @override
  String get emberSettingsIfASidecarEngine =>
      'اگر یک موتور جانبی (sing-box و Mieru و Sudoku) وسط نشست بایستد، فقط همان موتور را یک بار بازشروع کن — تونل برقرار می‌ماند — پیش از بازگشت به اتصال دوبارهٔ کل نشست';

  @override
  String get emberSettingsIfNoMatch => 'اگر تطابقی نبود';

  @override
  String get emberSettingsIfTheTunnelDrops =>
      'اگر تونل خودبه‌خود افتاد، به‌صورت خودکار دوباره متصل شو. قطع دستی هرگز دوباره متصل نمی‌شود.';

  @override
  String get emberSettingsIfTheTunnelFreezes =>
      'اگر تونل یخ زد، شکل‌ها و سپس پیکربندی‌ها را به‌صورت خودکار عوض کن';

  @override
  String get emberSettingsIfTheV2rayCore =>
      'اگر خود هستهٔ V2Ray وسط نشست خراب شود، آن را سر جا بازشروع کن (تا سقف بودجهٔ بازشروع) به‌جای بستن یکبارهٔ VPN؛ وقتی احیا نشود نشست همچنان بسته می‌شود و دلیل را می‌گوید';

  @override
  String get emberSettingsImportRuleSetFrom => 'وارد کردن مجموعه‌قواعد از URL';

  @override
  String get emberSettingsImportSafetyFilter => 'پالایهٔ ایمنی واردات';

  @override
  String emberSettingsImportedEntriesFromRule(
    String convertedValues,
    String convertedEntries,
    String value,
  ) {
    return '$convertedValues ورودی از $convertedEntries قاعده وارد شد.$value';
  }

  @override
  String get emberSettingsInstallUnverified => 'نصب — تأییدنشده';

  @override
  String get emberSettingsInterfaceMtuForEvery =>
      'MTU رابط برای همهٔ موتورها — مقادیر کوچک‌تر روی شبکه‌هایی که بسته‌ها را تکه‌تکه می‌کنند کمک می‌کند. در اتصال بعدی اعمال می‌شود.';

  @override
  String get emberSettingsIpVersionForMozilla =>
      'نسخهٔ IP برای سرورهای Mozilla';

  @override
  String get emberSettingsIranFeatures2147 => 'قابلیت‌های ایران (2147)';

  @override
  String get emberSettingsIsoCountryCodesE =>
      'کدهای کشور ISO (مثل IR و CN و RU). انتخاب خودکار پیکربندی‌هایی را که از آنجا خارج می‌شوند رد می‌کند؛ اگر خودتان روی یکی بزنید همچنان متصل می‌شود.';

  @override
  String get emberSettingsJournalAPlainWarning =>
      'وقتی یک نشست متصل ترافیکی عبور نمی‌دهد، یک هشدار ساده ثبت کن';

  @override
  String get emberSettingsKeepAReadingOf =>
      'وقتی هیچ نشستی در حال اجرا نیست، خوانشی از نشانی مستقیم خود نگه دارید و اگر خروجی یک نشست متصل همان نشانی بود هشدار دهید — نشانهٔ فرار ترافیک از تونل است';

  @override
  String emberSettingsKeys(String latDigits) {
    return '$latDigits کلید';
  }

  @override
  String get emberSettingsKillSwitch => 'کلید قطع اضطراری';

  @override
  String get emberSettingsLanSharing => 'اشتراک‌گذاری LAN';

  @override
  String get emberSettingsLauncherShortcuts => 'میانبرهای لانچر';

  @override
  String get emberSettingsLeakDetectionWarnings => 'هشدارهای تشخیص نشت';

  @override
  String get emberSettingsLeakTest => 'آزمون نشت';

  @override
  String get emberSettingsLegacyTunlink => 'tunlink قدیمی';

  @override
  String get emberSettingsLiveUpDownRates =>
      'نرخ زندهٔ آپلود/دانلود در اعلان VPN';

  @override
  String get emberSettingsLocalDnsPresets => 'پیش‌تنظیم‌های DNS محلی';

  @override
  String get emberSettingsLocalProxy => 'پروکسی محلی';

  @override
  String get emberSettingsLongPressTheApp =>
      'آیکون برنامه را طولانی فشار دهید تا مستقیم به یک پیکربندی ستاره‌دار متصل شوید';

  @override
  String get emberSettingsMuxConcurrency => 'هم‌زمانی Mux';

  @override
  String get emberSettingsNamesUnsupportedProtocolsAt =>
      'هنگام واردات پروتکل‌های پشتیبانی‌نشده را نام می‌برد و دربارهٔ نقاط پایانی محلی و محموله‌های پیوند ردیاب‌شکل هشدار می‌دهد. هشدار می‌دهد — هرگز مسدود نمی‌کند';

  @override
  String get emberSettingsNoConfigSelected => 'پیکربندی‌ای انتخاب نشده است';

  @override
  String get emberSettingsNoProblemsRecordedToday => 'امروز مشکلی ثبت نشده است';

  @override
  String get emberSettingsNoiseDecoyHysteria2 => 'فریب نویز (Hysteria2)';

  @override
  String get emberSettingsNotCheckedYet => 'هنوز بررسی نشده است';

  @override
  String get emberSettingsNotDownloadedYetUntil =>
      'هنوز دانلود نشده — تا رسیدن آن‌ها، هر مقصدی از پروکسی عبور می‌کند. برنامه به‌صورت خودکار دوباره تلاش می‌کند.';

  @override
  String get emberSettingsNothingQuarantined => 'چیزی قرنطینه نیست';

  @override
  String get emberSettingsNotificationActions => 'اقدامات اعلان';

  @override
  String get emberSettingsOffAFailedConnect =>
      'خاموش — اتصال ناموفق، ناموفق می‌ماند';

  @override
  String get emberSettingsOffNothingIsRecorded => 'خاموش — چیزی ثبت نمی‌شود';

  @override
  String get emberSettingsOffSessionsAreNot => 'خاموش — نشست‌ها سقف ندارند';

  @override
  String get emberSettingsOffSetADonor =>
      'خاموش — در حساب یک دهنده تنظیم کنید تا گذرنامه گرفته شود';

  @override
  String get emberSettingsOffSetAPin =>
      'خاموش — یک پین برای دروازهٔ برنامه تنظیم کنید';

  @override
  String get emberSettingsOffTheLauncherShows =>
      'خاموش — لانچر آیکون Ember را نشان می‌دهد';

  @override
  String emberSettingsOn(String value) {
    return 'روشن — $value';
  }

  @override
  String get emberSettingsOnAFailedConnect =>
      'در اتصال ناموفق، بی‌درنگ سرور بعدی در همان مکان را امتحان کن';

  @override
  String get emberSettingsOnAPinIs =>
      'روشن — هنگام باز شدن برنامه یک پین خواسته می‌شود';

  @override
  String get emberSettingsOnBootUntrustedWi =>
      'روشن — راه‌اندازی، وای‌فای نامطمئن، تغییر شبکه';

  @override
  String get emberSettingsOnDemand => 'بر اساس تقاضا';

  @override
  String get emberSettingsOnMobileData => 'روی دادهٔ موبایل';

  @override
  String get emberSettingsOnPinOrBiometrics =>
      'روشن — هنگام باز شدن برنامه پین یا زیست‌سنجی خواسته می‌شود';

  @override
  String get emberSettingsOnProblemsAreJournaled =>
      'روشن — مشکلات برای خلاصهٔ روزانه ثبت می‌شوند';

  @override
  String get emberSettingsOnTheLauncherShows =>
      'روشن — لانچر یک آیکون سادهٔ «Notes» نشان می‌دهد';

  @override
  String get emberSettingsOnWiFi => 'روی وای‌فای';

  @override
  String get emberSettingsOnePerLineName =>
      'در هر خط یکی: نام = IP. توسط DNS تونل پیش از پرسیدن از هر ریزولوری پاسخ داده می‌شود.';

  @override
  String get emberSettingsOneTapRoutingExceptions =>
      'استثناهای مسیریابی تک‌ضربه‌ای برای سرویس‌های شناخته‌شده';

  @override
  String get emberSettingsOpenTheSenpaiScanner => 'باز کردن اسکنر سنپای';

  @override
  String get emberSettingsOpenTheStrategyLab => 'باز کردن آزمایشگاه راهبرد';

  @override
  String get emberSettingsOtherDevicesMustLog =>
      'دستگاه‌های دیگر برای استفاده از تونل باید وارد شوند';

  @override
  String get emberSettingsOtherDevicesOnYour =>
      'دستگاه‌های دیگر روی وای‌فای شما می‌توانند از این تونل به‌عنوان پروکسی استفاده کنند. در اتصال بعدی اعمال می‌شود.';

  @override
  String get emberSettingsPanelLocationsExitsAnd =>
      'مکان‌ها، خروجی‌ها و اتصال پنل';

  @override
  String get emberSettingsPanelsWillSeeA => 'پنل‌ها یک دستگاه جدید می‌بینند';

  @override
  String get emberSettingsPerServiceExceptions => 'استثناهای به‌ازای هر سرویس';

  @override
  String get emberSettingsPingSweepAutoCut => 'جاروب پینگ و برش خودکار';

  @override
  String get emberSettingsPreResolveSubscriptionServers =>
      'پیش‌resolve سرورهای اشتراک';

  @override
  String emberSettingsPriorityFailover(String name) {
    return 'جایگزینی اولویتی: $name';
  }

  @override
  String get emberSettingsPrivacySync => 'حریم خصوصی و همگام‌سازی';

  @override
  String get emberSettingsProbesLabCandidatesFour =>
      'کاندیداهای آزمایشگاه را چهارتا چهارتا می‌کاود به‌جای یکی‌یکی — سریع‌تر، و هسته‌ها رقابت می‌کنند';

  @override
  String get emberSettingsProbesThePathBefore =>
      'پیش از اتصال مسیر را می‌کاود و بزرگ‌ترین MTU پاسخ‌دهنده را استفاده می‌کند';

  @override
  String emberSettingsProbesThePathBefore2(String autoMtuFound) {
    return 'پیش از اتصال مسیر را می‌کاود و بزرگ‌ترین MTU پاسخ‌دهنده را استفاده می‌کند — آخرین یافته $autoMtuFound';
  }

  @override
  String emberSettingsProblemRecordedToday(String latDigits, String value) {
    return '$latDigits مشکل$value امروز ثبت شد';
  }

  @override
  String get emberSettingsProfilesInside => 'پروفایل‌های داخل';

  @override
  String get emberSettingsProviderDnsForServers =>
      'DNS ارائه‌دهنده برای سرورها';

  @override
  String get emberSettingsQuarantineList => 'فهرست قرنطینه';

  @override
  String get emberSettingsRaceTheFallbackGroup =>
      'نقاط پایانی گروه جایگزین را موازی مسابقه بده و اولین پاسخ‌دهنده را شماره‌گیری کن';

  @override
  String emberSettingsRalysndEmberBuild(String appVersion, String latDigits) {
    return 'Ralysnd Ember $appVersion • ساخت $latDigits';
  }

  @override
  String get emberSettingsRandomizedFragmentGeometry =>
      'هندسهٔ تصادفی تکه‌بندی';

  @override
  String get emberSettingsReChecksTheExit =>
      'هنگام اتصال هر دقیقه خروجی را دوباره بررسی می‌کند و جابه‌جایی خروجی وسط نشست را ثبت می‌کند';

  @override
  String get emberSettingsReTestEveryConfig =>
      'اشتراک انتخاب‌شده را با آزمون تأخیر واقعی طبق زمان‌بندی، تا وقتی برنامه اجراست، دوباره بیازما';

  @override
  String get emberSettingsReceiveFromAnotherDevice => 'دریافت از دستگاه دیگر';

  @override
  String get emberSettingsReconnectAttempts => 'تلاش‌های اتصال مجدد';

  @override
  String get emberSettingsReconnectDelay => 'تأخیر اتصال مجدد';

  @override
  String get emberSettingsRecordEachConfigS =>
      'ترافیک هر پیکربندی را ساعتی ثبت کن، برای نمودار زیر';

  @override
  String get emberSettingsRegenerateDeviceId => 'بازسازی شناسهٔ دستگاه';

  @override
  String get emberSettingsRegionhopServerPsiphonExits =>
      'RegionHop (خروجی‌های Psiphon سرور)';

  @override
  String emberSettingsReleaseIsPublishedBut(String value) {
    return 'نسخهٔ $value منتشر شده است، اما برچسب نسخه‌اش شمارهٔ ساختی برای مقایسه با مال شما ندارد';
  }

  @override
  String get emberSettingsRequireALoginOn => 'الزام ورود روی این دستگاه';

  @override
  String get emberSettingsRequireUsernameAndPassword =>
      'الزام نام کاربری و گذرواژه';

  @override
  String get emberSettingsResidentialExitsAddAn =>
      'خروجی‌های مسکونی — یک حساب اضافه کنید';

  @override
  String get emberSettingsResilientSubscriptionDownload =>
      'دانلود تاب‌آور اشتراک';

  @override
  String emberSettingsResolutionOrder(String primaryResolver, String value) {
    return 'ترتیب resolve: $primaryResolver$value';
  }

  @override
  String get emberSettingsResolveASubscriptionS =>
      'نام سرورهای یک اشتراک را از طریق DNS تنظیم‌شده روی همان اشتراک (در ویرایشگرش) resolve کن، نه ریزولور شبکه';

  @override
  String get emberSettingsResolveThroughAdguardS =>
      'Resolve از طریق DNS پالایشگر AdGuard';

  @override
  String get emberSettingsResumeDownload => 'ادامهٔ دانلود';

  @override
  String get emberSettingsRetry => 'تلاش دوباره';

  @override
  String get emberSettingsReuseTunOnReconnect =>
      'استفادهٔ دوباره از TUN در اتصال مجدد';

  @override
  String get emberSettingsL3Bridge => 'پل L3 (وایرگارد / تیلسکیل)';

  @override
  String get emberSettingsL3BridgeOnlyWireguardTailscale =>
      'فقط وایرگارد / تیلسکیل — ترافیک TUN را در لایهٔ 3 هدایت می‌کند، بدون هاپ SOCKS';

  @override
  String get emberSettingsRotateTlsFingerprint => 'چرخش اثر انگشت TLS';

  @override
  String get emberSettingsRoutingByNetworkType => 'مسیریابی بر اساس نوع شبکه';

  @override
  String get emberSettingsRoutingLists => 'فهرست‌های مسیریابی';

  @override
  String get emberSettingsRoutingPresetForMobile =>
      'پیش‌تنظیم مسیریابی برای شبکه‌های موبایل';

  @override
  String get emberSettingsRoutingPresetForWi =>
      'پیش‌تنظیم مسیریابی برای شبکه‌های وای‌فای';

  @override
  String emberSettingsRule(String length, String value) {
    return '$length قاعده$value';
  }

  @override
  String get emberSettingsRuleSetImport => 'وارد کردن مجموعه‌قواعد';

  @override
  String get emberSettingsRunDiscoverySeeRemembered =>
      'اجرای کشف، دیدن شبکه‌های به‌یادمانده';

  @override
  String get emberSettingsRunSniScan => 'اجرای اسکن SNI';

  @override
  String get emberSettingsSave => 'ذخیره';

  @override
  String get emberSettingsSaveCancelled => 'ذخیره لغو شد';

  @override
  String get emberSettingsSaveToFile => 'ذخیره در فایل';

  @override
  String emberSettingsSavedChain(String latDigits, String value) {
    return '$latDigits زنجیرهٔ ذخیره‌شده$value';
  }

  @override
  String get emberSettingsScanResumeImportTop =>
      'اسکن، ادامه، وارد کردن نتایج برتر';

  @override
  String get emberSettingsScheduledConfigHealthTest =>
      'آزمون سلامت زمان‌بندی‌شدهٔ پیکربندی';

  @override
  String get emberSettingsScheduledTestInterval => 'فاصلهٔ آزمون زمان‌بندی‌شده';

  @override
  String get emberSettingsScheduledTestIntervalMinutes =>
      'فاصلهٔ آزمون زمان‌بندی‌شده (دقیقه)';

  @override
  String get emberSettingsScheduledTests => 'آزمون‌های زمان‌بندی‌شده';

  @override
  String emberSettingsSecondsWithoutDownlinkBefore(
    String stallFailoverSeconds,
  ) {
    return '$stallFailoverSeconds ثانیه بدون دان‌لینک پیش از جابه‌جایی';
  }

  @override
  String get emberSettingsSelected => 'انتخاب‌شده';

  @override
  String get emberSettingsSelectedOnly => 'فقط انتخاب‌شده‌ها';

  @override
  String get emberSettingsSelfHealingBalancerPools =>
      'استخرهای متوازن‌ساز خودترمیم';

  @override
  String get emberSettingsSendThisDeviceS =>
      'هنگام واکشی اشتراک‌ها شناسهٔ پایدار این دستگاه (x-hwid) را بفرستید — برخی پنل‌ها آن را لازم دارند';

  @override
  String emberSettingsSendsMatchesTo(String outboundTag, String value) {
    return 'تطابق‌ها را به $outboundTag$value می‌فرستد';
  }

  @override
  String get emberSettingsSendsRandomDecoyPackets =>
      'درست پیش از دست‌دهی واقعی، بسته‌های فریب تصادفی روی سوکت Hysteria2 می‌فرستد تا اولین خوانش پالایشگر نویز باشد. خاموش: مانند قبل بستهٔ فریبی نیست.';

  @override
  String get emberSettingsSenpaiScanner => 'اسکنر سنپای';

  @override
  String get emberSettingsServesShadowsocksConfigsWhose =>
      'پیکربندی‌های Shadowsocksای را که پیوندشان افزونهٔ shadow-tls دارد از طریق موتور sing-box سرو می‌دهد و جبههٔ TLS اعمال می‌شود (فقط TCP — ShadowTLS نمی‌تواند UDP را رله کند). خاموش: آن پیکربندی‌ها مانند قبل بدون افزونه متصل می‌شوند.';

  @override
  String get emberSettingsServesSshConfigsThrough =>
      'پیکربندی‌های ssh:// را از طریق سایدکار سرو می‌دهد (فقط TCP). خاموش: پیکربندی SSH به زبان ساده رد می‌کند';

  @override
  String get emberSettingsServesSudokuProfilesThrough =>
      'پروفایل‌های Sudoku را از طریق موتور همراه Sudoku سرو می‌دهد. Sudoku فقط در فورک sing-box هیدیفای وجود دارد، پس روی باینری موتور خودش سوار می‌شود. خاموش: پروفایل Sudoku متصل نمی‌شود.';

  @override
  String get emberSettingsSessionDataBudget => 'بودجهٔ دادهٔ نشست';

  @override
  String get emberSettingsSetUpEncryptedBackup =>
      'تنظیم شد — پشتیبان رمزگذاری‌شده در gist خودتان';

  @override
  String get emberSettingsSetUpThePanel => 'تنظیم اتصال پنل';

  @override
  String emberSettingsSettings(String name) {
    return 'تنظیمات $name';
  }

  @override
  String emberSettingsSettingsAreKeptOnly(String saveError) {
    return 'تنظیمات فقط تا بسته شدن برنامه نگه داشته می‌شوند. ($saveError)';
  }

  @override
  String get emberSettingsSettingsNotSaving => 'تنظیمات ذخیره نمی‌شود';

  @override
  String get emberSettingsSettingsProtected => 'تنظیمات محافظت‌شده';

  @override
  String get emberSettingsSettingsRecovered => 'تنظیمات بازیابی شد';

  @override
  String get emberSettingsShadowtlsFrontingShadowsocks =>
      'جبهه‌سازی ShadowTLS (Shadowsocks)';

  @override
  String get emberSettingsShare => 'اشتراک‌گذاری';

  @override
  String get emberSettingsShareOnLocalNetwork => 'اشتراک‌گذاری در شبکهٔ محلی';

  @override
  String get emberSettingsShowLess => 'نمایش کمتر';

  @override
  String get emberSettingsShowMore => 'نمایش بیشتر';

  @override
  String get emberSettingsSidecarFaultIsolation => 'جداسازی خطای سایدکار';

  @override
  String get emberSettingsSmartDialRacing => 'مسابقهٔ شماره‌گیری هوشمند';

  @override
  String get emberSettingsSmartGroupRules => 'قواعد گروه هوشمند';

  @override
  String get emberSettingsSmartGroups => 'گروه‌های هوشمند';

  @override
  String get emberSettingsSniSpoofingRules => 'قواعد جعل SNI';

  @override
  String get emberSettingsSniSpoofingSingBox => 'جعل SNI (موتور sing-box)';

  @override
  String get emberSettingsSniffHttp => 'اسنیف HTTP';

  @override
  String get emberSettingsSniffQuic => 'اسنیف QUIC';

  @override
  String get emberSettingsSniffRouteOnly => 'اسنیف فقط برای روتینگ (باتری)';

  @override
  String get emberSettingsSniffRouteOnlySub =>
      'روتینگ دامنه‌ای اسم اسنیف‌شده را می‌بیند ولی دایل با IP اصلی می‌رود و هر فلو دوباره resolve نمی‌شود؛ پیش‌فرض خاموش';

  @override
  String get emberSettingsSniffTls => 'اسنیف TLS';

  @override
  String get emberSettingsSniffGuard => 'محافظ شنود';

  @override
  String get emberSettingsSniffGuardCaption =>
      'اولین بستهٔ دست‌دهی TLS و QUIC را از رله‌هایی که با SNI هدایت می‌کنند پنهان می‌کند و برای هر مسیر یاد می‌گیرد کدام رله به آن نیاز دارد؛ پیش‌فرض خاموش است';

  @override
  String get emberSettingsSniffGuardRememberRelays =>
      'به‌خاطر سپردن رله‌های محافظت‌شده';

  @override
  String get emberSettingsSniffGuardRememberCaption =>
      'فهرست یادگرفته‌شدهٔ رله‌های محافظت‌شده را پس از راه‌اندازی دوباره نگه می‌دارد؛ پیش‌فرض خاموش است';

  @override
  String get emberSettingsSniffGuardMaskedSniOnly =>
      'فقط پروفایل‌های با SNI ماسک‌شده';

  @override
  String get emberSettingsSniffGuardMaskedSniOnlyCaption =>
      'محافظ فقط روی پروفایل‌هایی اعمال می‌شود که SNI آن‌ها تنظیم شده و با آدرس سرور فرق دارد؛ پیش‌فرض روشن است';

  @override
  String get emberSettingsSpeedInNotification => 'سرعت در اعلان';

  @override
  String get emberSettingsSplitLengthInBytes => 'طول تقسیم به بایت';

  @override
  String get emberSettingsSplitsTheTlsHello =>
      'سلام TLS را در دست‌دهی‌هایی که موتور sing-box خاتمه می‌دهد (TUIC و AnyTLS و Snell و Naive و پیکربندی‌های منحرف‌شده) بین تکه‌ها تقسیم می‌کند. خاموش: آن سلام‌ها مانند قبل یکپارچه سفر می‌کنند.';

  @override
  String get emberSettingsSshEngine => 'موتور SSH';

  @override
  String get emberSettingsStableTheLatestFinished =>
      'پایدار — آخرین نسخهٔ نهایی';

  @override
  String get emberSettingsStagedChecksWithThe =>
      'بررسی‌های مرحله‌ای همراه با راه‌حل اولین مرحلهٔ ناموفق';

  @override
  String get emberSettingsStallFailover => 'جایگزینی هنگام گیرکردن';

  @override
  String get emberSettingsStallFailoverWindow =>
      'پنجرهٔ جایگزینی هنگام گیرکردن';

  @override
  String get emberSettingsStallFailoverWindowSeconds =>
      'پنجرهٔ جایگزینی هنگام گیرکردن (ثانیه)';

  @override
  String get emberSettingsStallWatchdog => 'نگهبان گیرکردن';

  @override
  String get emberSettingsStopVpnWhenThe => 'توقف VPN وقتی صفحه خاموش می‌شود';

  @override
  String get emberSettingsStunNatTest => 'آزمون STUN / NAT';

  @override
  String get emberSettingsSubscriptionRefresh => 'تازه‌سازی اشتراک';

  @override
  String get emberSettingsSubscriptionRefreshesTheApp =>
      'تازه‌سازی‌های اشتراک، بررسی به‌روزرسانی برنامه و فراخوانی‌های پنل RegionHop روی تونل در حال اجرا سوار می‌شوند به‌جای شبکهٔ باز';

  @override
  String get emberSettingsSubscriptionsInside => 'اشتراک‌های داخل';

  @override
  String get emberSettingsSudokuHiddifyEngine => 'Sudoku (موتور Hiddify)';

  @override
  String get emberSettingsSweepCutThreshold => 'آستانهٔ برش جاروب';

  @override
  String get emberSettingsSweepCutThresholdSweeps =>
      'آستانهٔ برش جاروب (جاروب‌ها)';

  @override
  String get emberSettingsSweepsADelayTest =>
      'یک آزمون تأخیر را روی همهٔ پیکربندی‌ها جاروب می‌کند (ساعتی وقتی روشن است)؛ پیکربندی‌هایی که پاسخ نمی‌دهند به فهرست قرنطینه بریده می‌شوند — قابل بازیابی، هرگز حذف نمی‌شوند';

  @override
  String get emberSettingsSyncViaGithub => 'همگام‌سازی از طریق GitHub';

  @override
  String get emberSettingsGroupPingParallelism => 'موازی‌سازی پینگ گروهی';

  @override
  String get emberSettingsTestWhichEvasionStrategy =>
      'بیازمایید کدام راهبرد گریز روی این شبکه ترافیک عبور می‌دهد، برنده را به‌ازای هر شبکه به یاد بسپارید و آنجا اول آن را شماره‌گیری کنید';

  @override
  String emberSettingsText(String restoreOk, String value, String value2) {
    return '$restoreOk $value$value2';
  }

  @override
  String get emberSettingsThatIsNotAn => 'این یک URL از نوع http(s) نیست.';

  @override
  String get emberSettingsTheAssistantMayAlso =>
      'دستیار می‌تواند روی یافته‌هایش نیز عمل کند (مثلاً خروجی را عوض کند) — خاموش باشد، فقط گزارش می‌دهد';

  @override
  String get emberSettingsTheAssistantMayRun =>
      'دستیار می‌تواند عیب‌یابی فقط‌خواندنی اجرا کند (بررسی‌های DNS و TCP و TLS و خروجی)';

  @override
  String get emberSettingsTheBackupCouldNot => 'پشتیبان ساخته نشد.';

  @override
  String emberSettingsTheConnectionModeDid(String value) {
    return 'حالت اتصال تغییر نکرد: $value';
  }

  @override
  String emberSettingsTheCoreDidNot(String value) {
    return 'هسته آن تغییر را نپذیرفت: $value';
  }

  @override
  String get emberSettingsTheCoreReResolves =>
      'هسته هر نام را دوباره resolve می‌کند به‌جای سرو از کش خود';

  @override
  String get emberSettingsTheFileIsStill =>
      'فایل هنوز سر جایش است، پس Ember روی آن نمی‌نویسد — تنظیمات شما امن است، اما تغییرات تا بازشروع برنامه و خوانده شدن فایل ذخیره نمی‌شوند.';

  @override
  String get emberSettingsTheFragmentLengthAnd =>
      'طول و فاصلهٔ تکه‌بندی بالا به بازه تبدیل می‌شوند (نصف تا دو برابر)؛ هسته برای هر اتصال یک برش تازه انتخاب می‌کند. خاموش: مانند قبل مقادیر ثابت استفاده می‌شوند.';

  @override
  String get emberSettingsTheGuardianPassIs => 'گذرنامهٔ گاردین آماده است';

  @override
  String get emberSettingsTheGuidedConnectionCheck =>
      'بررسی هدایت‌شدهٔ اتصال همچنین از دو سرور STUN عمومی نشانی نگاشت‌شده را از طریق یک هستهٔ یکبارمصرف می‌پرسد و NAT را طبقه‌بندی می‌کند (مخروطی، متقارن، یا UDP مسدود)';

  @override
  String get emberSettingsTheLocalSocksAnd =>
      'پروکسی‌های محلی SOCKS و HTTP نام کاربری و گذرواژه می‌خواهند. ورود اشتراک‌گذاری LAN در بالا جدا می‌ماند.';

  @override
  String get emberSettingsTheLogsPageOffers =>
      'صفحهٔ گزارش‌ها ردیفی ارائه می‌دهد که گزارش مشکل (هرگز گزارش خام نه) را روی این شبکه پشت یک کد QR یکبارمصرف سرو می‌دهد، فقط تا وقتی دیالوگش باز است';

  @override
  String get emberSettingsTheNotificationSettingDid => 'تنظیم اعلان تغییر نکرد';

  @override
  String get emberSettingsThePassCouldNot => 'گذرنامه گرفته نشد';

  @override
  String emberSettingsTheRuleSetCould(String value) {
    return 'مجموعه‌قواعد وارد نشد: $value';
  }

  @override
  String emberSettingsTheRuleSetServer(String statusCode) {
    return 'سرور مجموعه‌قواعد با HTTP $statusCode پاسخ داد.';
  }

  @override
  String get emberSettingsTheWarpPageOffers =>
      'صفحهٔ WARP یک دکمهٔ شروع سریع ارائه می‌دهد که هر دو شیار WARP را ثبت می‌کند، نقاط پایانی‌شان را اسکن می‌کند و برنده‌ها را یکجا سنجاق می‌کند';

  @override
  String emberSettingsTheseSectionsCouldNot(String restoreOk, String value) {
    return '$restoreOk این بخش‌ها اعمال نشدند: $value.';
  }

  @override
  String get emberSettingsThisGroupConnectsIn =>
      'این گروه به ترتیب فهرست متصل می‌شود — اولین عضو فهرست‌شده که متصل شود استفاده می‌شود — و یک نشست در حال اجرا وقتی عضوی زودتر بهبود یافت به آن برمی‌گردد';

  @override
  String get emberSettingsTlsFragmentationSingBox =>
      'تکه‌بندی TLS (موتور sing-box)';

  @override
  String get emberSettingsTodayu2019sProblemReport => 'گزارش مشکلات امروز';

  @override
  String get emberSettingsTrafficChart => 'نمودار ترافیک';

  @override
  String get emberSettingsTrafficGroups => 'ترافیک و گروه‌ها';

  @override
  String get emberSettingsTrafficHistory => 'تاریخچهٔ ترافیک';

  @override
  String get emberSettingsTransferToAnotherDevice => 'انتقال به دستگاه دیگر';

  @override
  String get emberSettingsTriesBeforeGivingUp =>
      'تلاش‌ها پیش از تسلیم و انتظار برای شما';

  @override
  String get emberSettingsTunnelBridge => 'پل تونل';

  @override
  String get emberSettingsTunnelMtu => 'MTU تونل';

  @override
  String get emberSettingsUdpNotice => 'اطلاعیهٔ UDP';

  @override
  String get emberSettingsUnnamedRule => 'قاعدهٔ بدون نام';

  @override
  String get emberSettingsUpdateChannel => 'کانال به‌روزرسانی';

  @override
  String get emberSettingsUseADifferentRouting =>
      'روی وای‌فای و دادهٔ موبایل از پیش‌تنظیم مسیریابی متفاوت استفاده کن';

  @override
  String get emberSettingsUseAllPeersOf =>
      'استفاده از همهٔ همتاهای یک پیکربندی WireGuard';

  @override
  String get emberSettingsUsedOnlyWhenThe =>
      'فقط وقتی استفاده می‌شود که ریزولور اصلی ناموفق شود';

  @override
  String get emberSettingsV4Only => 'فقط V4';

  @override
  String get emberSettingsV6First => 'ابتدا V6';

  @override
  String get emberSettingsV6Only => 'فقط V6';

  @override
  String get emberSettingsVisualRuleBuilder => 'سازندهٔ دیداری قواعد';

  @override
  String get emberSettingsVisualRules => 'قواعد دیداری';

  @override
  String get emberSettingsWaitBetweenTheDrop => 'انتظار بین افتادن و تلاش بعدی';

  @override
  String get emberSettingsWarmLatencyTest => 'آزمون تأخیر گرم';

  @override
  String get emberSettingsWarnWhenAnApp =>
      'وقتی برنامه‌ای انتخاب شد که نمی‌تواند از UDP تونل استفاده کند، هشدار بده';

  @override
  String get emberSettingsWarpDeepSearch => 'جستجوی عمیق WARP';

  @override
  String get emberSettingsWarpPerNetworkLearning =>
      'یادگیری WARP به‌ازای هر شبکه';

  @override
  String get emberSettingsWarpQuickStart => 'شروع سریع WARP';

  @override
  String get emberSettingsWhatEachConfigMoved =>
      'هر پیکربندی چه جابه‌جا کرد، ساعتی';

  @override
  String get emberSettingsWhatNeverTravelsIn =>
      'آنچه هرگز در این پشتیبان سفر نمی‌کند: نام‌های کاربری و گذرواژه‌های OpenVPN (در خزانهٔ خود این دستگاه می‌مانند)، حساب Mozilla و گذرنامه و تنظیمات هسته، هویت Aether و نتایج اسکن، فهرست سرور Lantern، پروفایل OpenVPN انتخاب‌شده، تاریخچهٔ ترافیک، گزارش باتری و توکن GitHub.';

  @override
  String get emberSettingsWhatTheOutsideWorld =>
      'دنیای بیرون هنگام اتصال شما چه می‌بیند';

  @override
  String get emberSettingsWhenAConfFile =>
      'وقتی یک فایل .conf چند همتا دارد، با همهٔ همتاهای آن متصل شو';

  @override
  String get emberSettingsWhenAMozillaSign =>
      'وقتی ورود Mozilla رد شد، در صفحهٔ خطا ورود با مرورگر را پیشنهاد بده';

  @override
  String get emberSettingsWhenNothingHasProven =>
      'وقتی هنوز هیچ چیز روی این شبکه خود را ثابت نکرده است، یک اتصال ابتدا تا چهار روش اتصال (شکل‌ها و کاندیداهای آزمایشگاه) را از طریق هسته‌های آزمون مسابقه می‌دهد و اولین پاسخ‌دهنده و پایدار را شماره‌گیری می‌کند؛ روش‌های Zapret و سایدکار هرگز مسابقه نمی‌دهند';

  @override
  String get emberSettingsWhichPacketsToSplit => 'کدام بسته‌ها تقسیم شوند';

  @override
  String get emberSettingsWhileOnADropped =>
      'وقتی روشن است، تونل افتاده یا ناموفق همهٔ ترافیک را مسدود می‌کند تا دوباره متصل شود یا شما قطع کنید. همهٔ موتورها را پوشش می‌دهد: V2Ray/WARP و Psiphon و Lantern و OpenVPN و Mozilla و AmneziaWG و URnetwork.';

  @override
  String get emberSettingsWhitelistSniScan => 'اسکن SNI فهرست سفید';

  @override
  String get emberSettingsYourOwnJsonMerged =>
      'JSON خودتان، در انتها در پیکربندی تونل ادغام می‌شود. نگاشت‌ها ادغام، فهرست‌ها افزوده و مقادیر دیگر جایگزین می‌شوند. در اتصال بعدی اعمال می‌شود.';

  @override
  String get emberSettingsYourOwnServeru2019sPsiphon =>
      'خروجی‌های Psiphon سرور خودتان، مدیریت‌شده از پنل آن و قابل دسترسی از طریق رله‌های احراز‌شده روی همان دستگاه. خاموش: برنامه هرگز با پنل تماس نمی‌گیرد.';

  @override
  String get emberSettingsYourSettingsFileCould =>
      'فایل تنظیمات شما خوانده نشد';

  @override
  String get emberSettingsYourSettingsFileWas =>
      'فایل تنظیمات شما آسیب دیده بود';

  @override
  String get emberShellAccount => 'حساب';

  @override
  String get emberShellActiveConfig => 'پیکربندی فعال';

  @override
  String get emberShellAnActionQueuedBehind =>
      'یک اقدام در صف پشت قفل رد شد — پیکربندی‌ای که باز کردید اولویت دارد.';

  @override
  String get emberShellBack => 'بازگشت';

  @override
  String get emberShellBestAvailable => 'بهترین گزینهٔ موجود';

  @override
  String get emberShellBootstrapFailed => 'راه‌اندازی ناموفق بود';

  @override
  String get emberShellCancel => 'لغو';

  @override
  String get emberShellConnectedNotAnswering => 'متصل — پاسخ نمی‌دهد';

  @override
  String emberShellConnectedVia(String value) {
    return 'متصل شد از طریق $value';
  }

  @override
  String get emberShellEngineSwitchRestartsTunnel =>
      'تعویض موتور یک راه‌اندازی کامل است — تونل فعلی متوقف می‌شود و موتور جدید از ابتدا وصل می‌شود.';

  @override
  String get emberShellConnectedViaLantern => 'متصل شد از طریق Lantern';

  @override
  String get emberShellConnectedViaOpenvpn => 'متصل شد از طریق OpenVPN';

  @override
  String get emberShellConnectedViaPsiphon => 'متصل شد از طریق Psiphon';

  @override
  String get emberShellConnectedViaUrnetwork => 'متصل شد از طریق URnetwork';

  @override
  String get emberShellCouldNotDownloadThat =>
      'دانلود آن پروفایل OpenVPN ممکن نشد';

  @override
  String emberShellDataBudgetOfMb(String fmtBytes, String latDigits) {
    return 'بودجهٔ داده: $fmtBytes از $latDigits مگابایت در این نشست مصرف شده است';
  }

  @override
  String get emberShellDataBudgetReachedDisconnecting =>
      'بودجهٔ داده به پایان رسید — در حال قطع اتصال.';

  @override
  String get emberShellEmber => 'EMBER';

  @override
  String get emberShellEmergencyConnect => 'اتصال اضطراری';

  @override
  String get emberShellEmergencyConnectNeedsEvery =>
      'اتصال اضطراری نیاز دارد همهٔ موتورها خاموش باشند — ابتدا موتور در حال اجرا را قطع کنید.';

  @override
  String emberShellExit(String regionName) {
    return 'خروجی • $regionName';
  }

  @override
  String emberShellExit2(String value) {
    return 'خروجی • $value';
  }

  @override
  String get emberShellExitIp => 'IP خروجی';

  @override
  String get emberShellExitRegion => 'منطقهٔ خروجی';

  @override
  String emberShellFallbackChainConnectedVia(String _engineLabel) {
    return 'زنجیرهٔ جایگزین: از طریق $_engineLabel متصل شد';
  }

  @override
  String get emberShellFallbackChainEveryEngine =>
      'زنجیرهٔ جایگزین: همهٔ موتورها روی این شبکه ناموفق بودند';

  @override
  String emberShellFallbackChainTryingOf(
    String _engineLabel,
    String latDigits,
    String latDigits2,
    String value,
  ) {
    return 'زنجیرهٔ جایگزین: در حال تلاش $_engineLabel ($latDigits از $latDigits2) — $value';
  }

  @override
  String get emberShellHomeIran => 'خانه • IRAN';

  @override
  String get emberShellImportedProfile => 'پروفایل واردشده';

  @override
  String emberShellLastTestMs(String latDigits, String value) {
    return 'آخرین آزمون ${latDigits}ms • $value';
  }

  @override
  String emberShellLatencyMsMozilla(String latDigits) {
    return 'تأخیر ${latDigits}ms • MOZILLA';
  }

  @override
  String emberShellMasque(String value) {
    return 'MASQUE • $value';
  }

  @override
  String get emberShellMozillaPassRefreshedBefore =>
      'گذرنامهٔ Mozilla پیش از اتصال تازه شد — گذرنامهٔ ذخیره‌شده نزدیک به انقضا بود.';

  @override
  String get emberShellNoEngineConnectedCheck =>
      'هیچ موتوری متصل نشد — پیکربندی‌ها و شبکه را بررسی کنید.';

  @override
  String get emberShellNoInternetConnection => 'اتصال اینترنت وجود ندارد';

  @override
  String get emberShellNoOtherServerIn => 'سرور دیگری در این گروه نیست';

  @override
  String get emberShellNoPeerOfThis =>
      'هیچ همتای این پیکربندی ترافیکی عبور نداد';

  @override
  String get emberShellNotConnected => 'متصل نیست';

  @override
  String get emberShellNotProtected => 'محافظت‌نشده';

  @override
  String get emberShellOk => 'باشه';

  @override
  String get emberShellPause => 'توقف';

  @override
  String get emberShellPauseConnection => 'توقف اتصال';

  @override
  String get emberShellPauseFor15Minutes => 'توقف برای 15 دقیقه';

  @override
  String get emberShellPauseFor1Hour => 'توقف برای 1 ساعت';

  @override
  String get emberShellPauseFor30Minutes => 'توقف برای 30 دقیقه';

  @override
  String get emberShellPauseFor5Minutes => 'توقف برای 5 دقیقه';

  @override
  String emberShellPausedResumesIn(String _pauseCountdown) {
    return 'متوقف · ازسرگیری در $_pauseCountdown';
  }

  @override
  String get emberShellPossibleInterference => 'تداخل احتمالی';

  @override
  String get emberShellResumeNow => 'هم‌اکنون ازسر بگیر';

  @override
  String get emberShellSelectAWireguardConfig =>
      'ابتدا یک پیکربندی WireGuard انتخاب کنید';

  @override
  String get emberShellServerSwitchingIsNot =>
      'تعویض سرور برای این نشست در دسترس نیست';

  @override
  String get emberShellSshIsOffEnable =>
      'SSH خاموش است — برای اتصال این پروفایل، آن را در تنظیمات روشن کنید.';

  @override
  String get emberShellSudokuIsOffEnable =>
      'Sudoku خاموش است — برای اتصال این پروفایل، آن را در تنظیمات روشن کنید.';

  @override
  String get emberShellThatLinkIsNot => 'آن پیوند، پیوند پروفایل OpenVPN نیست';

  @override
  String emberShellTheDataBudgetCannot(String value) {
    return 'بودجهٔ داده روی $value قابل اندازه‌گیری نیست — سقف برای این نشست اعمال نمی‌شود.';
  }

  @override
  String get emberShellTheZapretDesyncProxy =>
      'پروکسی desync زاپرت نتوانست شروع شود — این اتصال به آن نیاز دارد (یک راهبرد آزمایشگاه DPI روی این شبکه برنده شده است).';

  @override
  String get emberShellThisConfigIsQuarantined =>
      'این پیکربندی قرنطینه شده است — برای اتصال دوباره، آن را از فهرست قرنطینه در تنظیمات بازیابی کنید.';

  @override
  String get emberShellThisConfigUsesThe =>
      'این پیکربندی از درگاه شبکه به‌عنوان نشانی سرور استفاده می‌کند، اما این شبکه درگاه پیش‌فرض ندارد.';

  @override
  String get emberShellThisFailureLooksLike =>
      'این خطا شبیه مسدودسازی است — شاید موتور دیگری عبور کند.';

  @override
  String emberShellTryingPsiphonIsSkipped(String value) {
    return 'در حال تلاش $value…\nPsiphon رد شد — کار اتصال آن متوقف است.';
  }

  @override
  String emberShellUnknownMode(String mode) {
    return 'حالت ناشناخته $mode';
  }

  @override
  String get emberShellDisconnect => 'قطع اتصال';

  @override
  String get emberSettingsAnAutomaticReconnectReuses =>
      'اتصال خودکار مجدد از رابط تونل دوباره استفاده می‌کند به‌جای فروپاشی و ساختن یک رابط تازه';

  @override
  String get emberSettingsDirectAll => 'مستقیم همه';

  @override
  String get emberSettingsParallelMethodRacing => 'مسابقهٔ موازی روش‌ها';

  @override
  String get emberSettingsWarpAndMasqueConnects =>
      'اتصال‌های WARP و MASQUE به یاد می‌سپارند کدام پارامترها روی هر شبکه کار کردند و آنجا اول آن‌ها را امتحان می‌کنند. خاموش: هر اتصال مانند قبل از تنظیمات ذخیره‌شده شروع می‌شود.';

  @override
  String get emberSettingsWhenAWarpOr =>
      'وقتی جستجوی WARP یا MASQUE نقطهٔ پایانی کارایی نیافت، یک جستجوی طولانی‌تر و عمیق‌تر پیشنهاد بده. خاموش: جستجوی ناموفق فقط شکست را گزارش می‌دهد.';

  @override
  String get emberSettingsWhenTheDownlinkStops =>
      'وقتی دان‌لینک از حرکت ایستاد، نشست را به پیکربندی بعدی در گروهش منتقل کن به‌جای فقط تغییر شکل';

  @override
  String get emberSettingsDnsDoqSuffix =>
      ' • DoQ خروجی محلی است: پرس‌وجوهایش مستقیم از دستگاه خارج می‌شوند، نه از طریق تونل';

  @override
  String get emberSettingsDnsCryptSuffix =>
      ' • DNSCrypt از طریق dnscrypt-proxy محلی برنامه (127.0.0.1:20530) اجرا می‌شود؛ فهرست ریزولور امضاشده‌اش در اولین استفاده دانلود می‌شود';

  @override
  String get emberSettingsDnsProviderSuffix =>
      ' • نام سرورها از طریق DNS ارائه‌دهنده resolve می‌شوند، هرگز از محلی نه';

  @override
  String emberSettingsDnsGroupPrefix(String members) {
    return ' → گروه: $members';
  }

  @override
  String emberSettingsSkippedRules(String count, String list) {
    return '\n\n$count قاعده رد شد:\n$list';
  }

  @override
  String get emberHomeAnUnderlayTunnel => 'یک تونل لایهٔ زیرین';

  @override
  String emberHomeQualityLine(
    String value,
    String value2,
    String value3,
    String value4,
    String _cachedAgeSuffix,
  ) {
    return '$value · $value2 $value3 · $value4 — بر اساس ipwho.is$_cachedAgeSuffix';
  }

  @override
  String emberSettingsDamagedSkippedFull(
    String restoreOk,
    String skipped,
    String value,
    String value2,
    String value3,
  ) {
    return '$restoreOk $skipped $value آسیب‌دیده رد شد.$value2$value3';
  }

  @override
  String get emberSettingsEntryWas => 'ورودی';

  @override
  String get emberSettingsEntriesWere => 'ورودی‌ها';

  @override
  String get emberSettingsOffSuffix => ' · خاموش';

  @override
  String emberSettingsDownloadWithSize(String fmtBytes) {
    return 'دانلود ($fmtBytes)';
  }

  @override
  String get emberShellThisEngine => 'این موتور';

  @override
  String emberSettingsSectionsNotApplied(String value) {
    return 'این بخش‌ها اعمال نشدند: $value.';
  }

  @override
  String get emberProfileEditor64HexCharactersPer =>
      '64 نویسهٔ هگز برای هر پین، برای چندتا با کاما جدا — گواهی سرور باید با یکی تطابق کند';

  @override
  String get emberProfileEditorARequestByName =>
      'یک درخواست با نام از این پیکربندی عبور کرد — DNS آن داخل تونل resolve می‌شود.';

  @override
  String get emberProfileEditorAWireguardConfigNeeds =>
      'پیکربندی WireGuard به کلید خصوصی، کلید عمومی همتا و نقطهٔ پایانی همتا نیاز دارد.';

  @override
  String get emberProfileEditorAddressMode => 'حالت نشانی';

  @override
  String get emberProfileEditorAddressTheCurrentNetwork =>
      'نشانی: درگاه کنونی شبکه استفاده می‌شود، با پورت این پروفایل در زیر. هشدار: اگر این پروفایل نام کاربری و گذرواژهٔ SOCKS دارد، آن‌ها به آن هاست درگاه فرستاده می‌شوند — این حالت را فقط روی شبکه‌هایی که اعتماد دارید استفاده کنید.';

  @override
  String get emberProfileEditorAeadMethod => 'روش AEAD';

  @override
  String get emberProfileEditorAllowUnencrypted => 'اجازهٔ بدون رمزگذاری';

  @override
  String get emberProfileEditorAllowedIpsApplied => 'IPهای مجاز (اعمال‌شده)';

  @override
  String get emberProfileEditorAlterId => 'Alter ID';

  @override
  String get emberProfileEditorAlterId0None => 'Alter ID (0 = هیچ)';

  @override
  String get emberProfileEditorAnytlsConnectsThroughThe =>
      'AnyTLS از طریق موتور sing-box داخلی برنامه متصل می‌شود.';

  @override
  String get emberProfileEditorAuthKey => 'کلید احراز';

  @override
  String get emberProfileEditorAuthorityEmptyServerName =>
      'Authority (خالی = نام سرور)';

  @override
  String get emberProfileEditorBbrAggressive => 'BBR — تهاجمی';

  @override
  String get emberProfileEditorBbrConservative => 'BBR — محافظه‌کار';

  @override
  String get emberProfileEditorBbrStandard => 'BBR — استاندارد';

  @override
  String get emberProfileEditorCertificateCheckCannotBe =>
      'بررسی گواهی را نمی‌توان رد کرد — هسته آن گزینه را حذف کرده است. برای اعتماد به یک گواهی خاص، پین SHA-256 آن را در بالا تنظیم کنید.';

  @override
  String get emberProfileEditorCertificatePinMustBe =>
      'پین گواهی باید یک یا چند هش SHA-256 باشد (هر کدام 64 نویسهٔ هگز، برای چندتا با کاما جدا شود) — اصلاحش کنید یا فیلد را خالی کنید.';

  @override
  String get emberProfileEditorCertificatePinSha256 =>
      'پین گواهی (SHA-256؛ خالی = خاموش)';

  @override
  String get emberProfileEditorCheckDns => 'بررسی DNS';

  @override
  String get emberProfileEditorCipherAutoDefault => 'رمز (auto = پیش‌فرض)';

  @override
  String get emberProfileEditorCipherSuites => 'سوئیت‌های رمز';

  @override
  String get emberProfileEditorCipherSuitesIanaNames =>
      'سوئیت‌های رمز (نام‌های IANA، با دونقطه جدا)';

  @override
  String get emberProfileEditorConfigValidationUnavailable =>
      'اعتبارسنجی پیکربندی در دسترس نیست';

  @override
  String get emberProfileEditorCongestionControl => 'کنترل ازدحام';

  @override
  String get emberProfileEditorConnectedViaThisNode =>
      'از طریق این گره متصل شد';

  @override
  String emberProfileEditorCoreRejectedTheShaped(String rejection) {
    return 'هسته پیکربندی شکل‌داده‌شده را رد کرد: $rejection';
  }

  @override
  String get emberProfileEditorCustomTableAdvanced => 'جدول سفارشی (پیشرفته)';

  @override
  String get emberProfileEditorDefaultBbrStandard => 'پیش‌فرض (BBR استاندارد)';

  @override
  String get emberProfileEditorDefaultChacha20Poly1305 =>
      'پیش‌فرض (chacha20-poly1305)';

  @override
  String get emberProfileEditorDefaultLegacy => 'پیش‌فرض (قدیمی)';

  @override
  String get emberProfileEditorDefaultOn => 'پیش‌فرض (روشن)';

  @override
  String get emberProfileEditorDefaultPreferEntropy =>
      'پیش‌فرض (prefer_entropy)';

  @override
  String get emberProfileEditorDialModeAppendsOne =>
      'حالت شماره‌گیری نوشتن‌های نخستین اتصال را شکل می‌دهد: Decoy222.<domain> (طعمهٔ جعل SNI)، ttl.<n> (ناهمگام‌سازی TTL)، oob.<byte>,… (یک بایت فوری برای هر نوشتن پیشتاز؛ «_» آن نوشتن را دست‌نخورده می‌گذارد). هر دو فیلد پیش از ذخیره توسط هسته بررسی می‌شوند.';

  @override
  String get emberProfileEditorDialModeExactText =>
      'حالت شماره‌گیری (متن دقیق)';

  @override
  String get emberProfileEditorDnsServers => 'سرورهای DNS';

  @override
  String get emberProfileEditorDnsStoredWithThe =>
      'DNS (با پیکربندی ذخیره‌شده)';

  @override
  String get emberProfileEditorDownloadSpeed => 'سرعت دانلود';

  @override
  String get emberProfileEditorEchConfigListFrom =>
      'فهرست پیکربندی ECH (از پارامتر ech پیوند)';

  @override
  String get emberProfileEditorEchConfigListHides =>
      'فهرست پیکربندی ECH (SNI را پنهان می‌کند؛ خالی = خاموش)';

  @override
  String get emberProfileEditorEchEncryptedClienthello =>
      'ECH (ClientHello رمزگذاری‌شده)';

  @override
  String get emberProfileEditorEffectiveJson => 'JSON مؤثر';

  @override
  String get emberProfileEditorEmptyUsernameAndPassword =>
      'نام کاربری و گذرواژهٔ خالی = بدون احراز هویت.';

  @override
  String get emberProfileEditorExceptionJ1J3Are =>
      'استثنا: J1 تا J3 اعمال نمی‌شوند — این موتور از آن‌ها پشتیبانی نمی‌کند. در پروفایل نگه داشته می‌شوند و هنگام خروجی بازنویسی می‌شوند (مشتری‌های دیگر می‌توانند از آن‌ها استفاده کنند)، اما پروفایلی که تنها مقادیر AmneziaWG آن J1 تا J3 باشد به‌صورت WireGuard ساده متصل می‌شود.';

  @override
  String get emberProfileEditorFallbackEndpointsHostPort =>
      'نقاط پایانی جایگزین (host:port، با کاما جدا)';

  @override
  String get emberProfileEditorFinalmaskJson => 'Finalmask (JSON)';

  @override
  String get emberProfileEditorFinalmaskTransportsMkcp =>
      'انتقال‌های FinalMask (mKCP)';

  @override
  String get emberProfileEditorFingerprintUtls => 'اثر انگشت (uTLS)';

  @override
  String get emberProfileEditorFixedAddress => 'نشانی ثابت';

  @override
  String get emberProfileEditorFromThisConfigu2019sGenerated =>
      'از پیکربندی هستهٔ تولیدشدهٔ این پیکربندی — آنچه هسته به ترتیب استفاده می‌کند.';

  @override
  String get emberProfileEditorH1InitPacketMagic =>
      'H1 — هدر جادویی بستهٔ آغاز';

  @override
  String get emberProfileEditorH2ResponsePacketMagic =>
      'H2 — هدر جادویی بستهٔ پاسخ';

  @override
  String get emberProfileEditorH3UnderloadPacketMagic =>
      'H3 — هدر جادویی بستهٔ زیربار';

  @override
  String get emberProfileEditorH4TransportPacketMagic =>
      'H4 — هدر جادویی بستهٔ انتقال';

  @override
  String get emberProfileEditorHostKeyPinSha256 => 'پین کلید هاست (SHA256:…)';

  @override
  String get emberProfileEditorHowTheQuicHandshake =>
      'دست‌دهی QUIC چگونه پیوند را به اشتراک می‌گذارد. محافظه‌کار روی دادهٔ موبایل پراتلاف پایدارتر است؛ تهاجمی روی پیوندهای تمیز سخت‌تر فشار می‌آورد؛ Reno پیش‌فرض سادهٔ انتقال است.';

  @override
  String get emberProfileEditorHttpCamouflage => 'استتار HTTP';

  @override
  String get emberProfileEditorHttpMask => 'ماسک HTTP';

  @override
  String get emberProfileEditorI1SignaturePacketBefore =>
      'I1 — بستهٔ امضا پیش از دست‌دهی';

  @override
  String get emberProfileEditorI2SignaturePacketResponse =>
      'I2 — بستهٔ امضا (سمت پاسخ)';

  @override
  String get emberProfileEditorI3SignaturePacketUnderload =>
      'I3 — بستهٔ امضا (زیربار)';

  @override
  String get emberProfileEditorI4SignaturePacketTransport =>
      'I4 — بستهٔ امضا (انتقال)';

  @override
  String get emberProfileEditorI5SignaturePacketExtra =>
      'I5 — بستهٔ امضا (اضافی)';

  @override
  String emberProfileEditorIsRequired(String label) {
    return '$label الزامی است.';
  }

  @override
  String get emberProfileEditorJ1ControlledJunkPacket =>
      'J1 — بستهٔ زائد کنترل‌شده';

  @override
  String get emberProfileEditorJ2ControlledJunkPacket =>
      'J2 — بستهٔ زائد کنترل‌شده';

  @override
  String get emberProfileEditorJ3ControlledJunkPacket =>
      'J3 — بستهٔ زائد کنترل‌شده';

  @override
  String get emberProfileEditorJcJunkPacketsBefore =>
      'Jc — بسته‌های زائد پیش از دست‌دهی';

  @override
  String get emberProfileEditorJmaxLargestJunkPacket =>
      'Jmax — بزرگ‌ترین بستهٔ زائد (بایت)';

  @override
  String get emberProfileEditorJminSmallestJunkPacket =>
      'Jmin — کوچک‌ترین بستهٔ زائد (بایت)';

  @override
  String get emberProfileEditorKeyPassphrase => 'عبارت عبور کلید';

  @override
  String get emberProfileEditorKeyPasswordOrKeypair =>
      'کلید (گذرواژه یا جفت‌کلید)';

  @override
  String get emberProfileEditorLeaveSniEmptyTo =>
      'SNI را خالی بگذارید تا از نشانی سرور استفاده شود. اتصال ذاتاً HTTPS-شکل است.';

  @override
  String get emberProfileEditorMaskHost => 'هاست ماسک';

  @override
  String get emberProfileEditorMaskMode => 'حالت ماسک';

  @override
  String get emberProfileEditorMaskPathRoot => 'ریشهٔ مسیر ماسک';

  @override
  String get emberProfileEditorMergePreset => 'پیش‌تنظیم ادغام';

  @override
  String get emberProfileEditorMixedCaseSni => 'SNI با حروف مخلوط';

  @override
  String get emberProfileEditorMlkem768x25519plusNative0rttFrom =>
      'mlkem768x25519plus.native.0rtt.… — از پیوند؛ خالی = هیچ';

  @override
  String emberProfileEditorMustBeAWhole(String label) {
    return '$label باید یک عدد صحیح باشد.';
  }

  @override
  String emberProfileEditorMustBeBetweenAnd(
    String label,
    String min,
    String max,
  ) {
    return '$label باید بین $min و $max باشد.';
  }

  @override
  String get emberProfileEditorMuxThisConfig => 'Mux (این پیکربندی)';

  @override
  String get emberProfileEditorNaiveproxyViaSingBox =>
      'NaiveProxy (از طریق sing-box)';

  @override
  String get emberProfileEditorNetworkGateway => 'درگاه شبکه';

  @override
  String get emberProfileEditorNoEncryptionThisConnection =>
      'بدون رمزگذاری: این اتصال برای شبکه قابل مشاهده است — هر کسی در مسیر می‌تواند آن را بخواند. هستهٔ پچ‌شده چنین پروفایل‌هایی را فقط به این دلیل می‌پذیرد که برخی سرورها هنوز از آن‌ها استفاده می‌کنند.';

  @override
  String get emberProfileEditorNoServerIsNeeded =>
      'به سرور نیازی نیست: کلید این دستگاه را به tailnet شما می‌پیوندد و تونل از گره خروجی‌ای که در Tailscale انتخاب می‌کنید خارج می‌شود. کلید با پروفایل ذخیره می‌شود.';

  @override
  String get emberProfileEditorNoneInTheGenerated =>
      'هیچ‌کدام در پیکربندی تولیدشده نیست.';

  @override
  String get emberProfileEditorNotTested => 'آزموده نشده';

  @override
  String get emberProfileEditorObfsHost => 'هاست Obfs';

  @override
  String get emberProfileEditorOffForThisConfig => 'خاموش برای این پیکربندی';

  @override
  String get emberProfileEditorOnForThisConfig => 'روشن برای این پیکربندی';

  @override
  String get emberProfileEditorOpenconnectViaSingBox =>
      'OpenConnect (از طریق sing-box)';

  @override
  String get emberProfileEditorPacketUp => 'بسته بالا';

  @override
  String get emberProfileEditorPaddingMaxEmpty30 =>
      'بیشینهٔ بالشتک (خالی = 30)';

  @override
  String get emberProfileEditorPaddingMinEmpty10 => 'کمینهٔ بالشتک (خالی = 10)';

  @override
  String get emberProfileEditorPatchedCore => 'هستهٔ پچ‌شده';

  @override
  String emberProfileEditorPerServerPingThrough(
    String value,
    String two,
    String two2,
    String two3,
    String two4,
  ) {
    return 'پینگ به‌ازای هر سرور از طریق این پیکربندی · آزموده شد $value-$two-$two2 $two3:$two4';
  }

  @override
  String get emberProfileEditorPinCurrentCertificate =>
      'سنجاق کردن گواهی کنونی';

  @override
  String get emberProfileEditorPortMustBeBetween =>
      'پورت باید بین 1 و 65535 باشد.';

  @override
  String get emberProfileEditorPqVerifyKeyPqv =>
      'کلید تأیید PQ (pqv؛ خالی = خاموش)';

  @override
  String get emberProfileEditorPrivateKeyPem => 'کلید خصوصی (PEM)';

  @override
  String get emberProfileEditorPureDownlink => 'فقط دان‌لینک';

  @override
  String get emberProfileEditorRunSpeedTest => 'اجرای آزمون سرعت';

  @override
  String get emberProfileEditorS1HandshakeInitPadding =>
      'S1 — بالشتک آغاز دست‌دهی (بایت)';

  @override
  String get emberProfileEditorS2HandshakeResponsePadding =>
      'S2 — بالشتک پاسخ دست‌دهی (بایت)';

  @override
  String get emberProfileEditorS3CookieReplyPadding =>
      'S3 — بالشتک پاسخ کوکی (بایت)';

  @override
  String get emberProfileEditorS4DataPacketPadding =>
      'S4 — بالشتک بستهٔ داده (بایت)';

  @override
  String get emberProfileEditorSaveTheNodeTo => 'گره را ذخیره کنید تا متصل شود';

  @override
  String get emberProfileEditorSelectedNotConnected => 'انتخاب‌شده — متصل نیست';

  @override
  String get emberProfileEditorServedByTheBundled =>
      'توسط مشتری همراه Mieru سرو می‌شود. نام کاربری و گذرواژه در بخش پایهٔ بالا هستند.';

  @override
  String get emberProfileEditorServedByTheBundled2 =>
      'توسط موتور همراه Sudoku (فورک sing-box هیدیفای) سرو می‌شود وقتی کلید Sudoku در تنظیمات روشن است. کلید در بخش پایهٔ بالا است.';

  @override
  String emberProfileEditorServerNameYourLabel(String name) {
    return 'نام سرور: $name — برچسب شما در تازه‌سازی‌های اشتراک باقی می‌ماند.';
  }

  @override
  String get emberProfileEditorShapedConfigsAreChecked =>
      'پیکربندی‌های شکل‌داده‌شده پیش از ذخیره توسط هسته بررسی می‌شوند.';

  @override
  String get emberProfileEditorShareAsQrLink =>
      'اشتراک‌گذاری به‌صورت QR / پیوند';

  @override
  String get emberProfileEditorSnellVersion => 'نسخهٔ Snell';

  @override
  String get emberProfileEditorSnellViaSingBox => 'Snell (از طریق sing-box)';

  @override
  String get emberProfileEditorSshTunnelsTcpOnly =>
      'SSH فقط TCP را تونل می‌کند — ترافیک UDP عبور داده نمی‌شود. یک گذرواژه یا کلید خصوصی الزامی است؛ پین کلید هاست اختیاری اما توصیه‌شده است.';

  @override
  String get emberProfileEditorSshViaSingBox => 'SSH (از طریق sing-box)';

  @override
  String get emberProfileEditorStreamOne => 'جریان یک';

  @override
  String get emberProfileEditorStreamUp => 'جریان بالا';

  @override
  String get emberProfileEditorTableType => 'نوع جدول';

  @override
  String get emberProfileEditorTailscaleViaSingBox =>
      'Tailscale (از طریق sing-box)';

  @override
  String get emberProfileEditorTcpHeaderType => 'نوع هدر TCP';

  @override
  String get emberProfileEditorTcpNoisePackets => 'بسته‌های نویز TCP';

  @override
  String get emberProfileEditorTestDns => 'آزمون DNS';

  @override
  String get emberProfileEditorTestThisNode => 'آزمون این گره';

  @override
  String emberProfileEditorTheCheckDidNot(String error) {
    return 'بررسی کامل نشد: $error';
  }

  @override
  String get emberProfileEditorTheCheckSendsOne =>
      'بررسی یک درخواست با نام از طریق یک هستهٔ آزمایشی این پیکربندی می‌فرستد. آزمون کامل نشت برای پیکربندی متصل در تنظیمات است.';

  @override
  String get emberProfileEditorTheCoreRejectedThis =>
      'هسته این پیکربندی را رد کرد — جزئیات شکل‌دهی در گزارش عیب‌یابی است.';

  @override
  String get emberProfileEditorTheDnsAboveTravels =>
      'DNS بالا با این پیکربندی سفر می‌کند؛ خود تونل از DNS تنظیمات استفاده می‌کند.';

  @override
  String get emberProfileEditorTheFinalmaskMustBe =>
      'finalmask باید یک شیء JSON باشد.';

  @override
  String get emberProfileEditorTheServerAndPort =>
      'سرور و پورت در بخش پایهٔ بالا هستند، با نام کاربری و گذرواژه. سرورهای AnyConnect / ocserv اهداف معمول‌اند.';

  @override
  String get emberProfileEditorTheServerDidNot =>
      'سرور گواهی ارائه نکرد — نشانی و پورت را بررسی کنید.';

  @override
  String get emberProfileEditorTheseShapeTheWireguard =>
      'این‌ها دست‌دهی WireGuard را شکل می‌دهند تا با امضای سادهٔ پروتکل تطابق نکند. هنگام اتصال توسط موتور AmneziaWG اعمال می‌شوند و هنگام خروجی بازنویسی می‌شوند. سرور باید یک سرور AmneziaWG با مقادیر منطبق باشد — در برابر یک سرور سادهٔ WireGuard، آن‌ها را خالی بگذارید؛ اگر تونل مبهم‌سازی‌شده به سرور نرسد، Ember به WireGuard ساده برمی‌گردد.';

  @override
  String get emberProfileEditorThisPluginIsNot =>
      'این افزونه اعمال نمی‌شود — هسته از افزونه پشتیبانی نمی‌کند. پروفایل بدون آن متصل می‌شود.';

  @override
  String get emberProfileEditorThisProfileHasNo =>
      'این پروفایل رمزگذاری ندارد. در بخش امنیت «اجازهٔ بدون رمزگذاری» را روشن کنید تا ذخیره شود.';

  @override
  String get emberProfileEditorTlsFragmentation => 'تکه‌بندی TLS';

  @override
  String get emberProfileEditorTlsShapingNeedsSecurity =>
      'شکل‌دهی TLS نیاز دارد امنیت روی TLS تنظیم باشد. نویز TCP در زیر با هر امنیتی کار می‌کند.';

  @override
  String get emberProfileEditorTuicConnectsThroughThe =>
      'TUIC از طریق موتور sing-box داخلی برنامه متصل می‌شود.';

  @override
  String get emberProfileEditorUnfilterSniShape => 'شکل SNI بدون پالایه';

  @override
  String get emberProfileEditorUploadSpeed => 'سرعت آپلود';

  @override
  String get emberProfileEditorUseTheGlobalSetting => 'استفاده از تنظیم سراسری';

  @override
  String get emberProfileEditorVersion4IsWhat =>
      'نسخهٔ 4 همان است که موتور همراه می‌پذیرد؛ نسخهٔ 5 توسط آن رد می‌شود.';

  @override
  String get emberProfileEditorVlessEncryptionMlkem768Empty =>
      'رمزگذاری VLESS (mlkem768…؛ خالی = هیچ)';

  @override
  String get emberProfileEditorVlessEncryptionMustLook =>
      'رمزگذاری VLESS باید شبیه mlkem768x25519plus.native.0rtt.… باشد — اصلاحش کنید یا فیلد را خالی کنید.';

  @override
  String get emberProfileEditorXdnsNeedsADomain =>
      'XDNS به دامنه‌ای نیاز دارد که رکوردهای NS آن به یک سرور XDNS-توانا اشاره کنند. XICMP آزمایشی است: بسیاری از هسته‌ها و اپراتورها محموله‌های echo را می‌اندازند، پس یک پروفایل می‌تواند همهٔ بررسی‌ها را بگذراند و همچنان هیچ چیز عبور ندهد — اگر متصل شد اما چیزی بار نشد، آن را خاموش کنید.';

  @override
  String get emberProfileEditorXdnsResolverHostOr =>
      'ریزولور XDNS (هاست یا host:port)';

  @override
  String get emberProfileEditorXdnsTunnelDomain => 'دامنهٔ تونل XDNS';

  @override
  String get emberProfileEditorXhttpMode => 'حالت XHTTP';

  @override
  String get emberProfileEditorXicmpDatagramMode => 'حالت دیتاگرام XICMP';

  @override
  String get emberProfileEditorYourOwnLabelFor =>
      'برچسب خودتان برای این پیکربندی — در تازه‌سازی‌های اشتراک باقی می‌ماند. نام سرور روی پیوند اشتراک می‌ماند.';

  @override
  String get emberProfileRow1Day => '1 روز';

  @override
  String get emberProfileRow1Hour => '1 ساعت';

  @override
  String get emberProfileRow1Week => '1 هفته';

  @override
  String get emberProfileRow30Days => '30 روز';

  @override
  String get emberProfileRowActive => 'فعال';

  @override
  String get emberProfileRowAddToFavorites => 'افزودن به علاقه‌مندی‌ها';

  @override
  String get emberProfileRowCheckServices => 'بررسی سرویس‌ها';

  @override
  String get emberProfileRowConfigName => 'نام پیکربندی';

  @override
  String get emberProfileRowCopyLink => 'کپی پیوند';

  @override
  String get emberProfileRowCopyProtectedLinku2026 => 'کپی پیوند محافظت‌شده…';

  @override
  String get emberProfileRowDeleteProfile => 'پروفایل حذف شود؟';

  @override
  String emberProfileRowDeleteThisCannotBe(String displayName) {
    return '«$displayName» حذف شود؟ این کار برگشت‌ناپذیر است. اگر متصل باشد، ابتدا قطع می‌شود.';
  }

  @override
  String get emberProfileRowDisconnect => 'قطع اتصال';

  @override
  String emberProfileRowDown(
    String speedTest,
    String value,
    String fmtRate,
    String value2,
  ) {
    return '$speedTest: $valueدانلود $fmtRate$value2';
  }

  @override
  String get emberProfileRowExpiresIn => 'انقضا در';

  @override
  String emberProfileRowLastSpeedTest(String fmtRate) {
    return 'آخرین آزمون سرعت $fmtRate';
  }

  @override
  String get emberProfileRowNotSecure => 'امن نیست';

  @override
  String emberProfileRowNotSecureThisIs(String insecureProxyReason) {
    return 'امن نیست — این $insecureProxyReason است. هر کسی در مسیر شبکه می‌تواند ترافیک عبوری از آن را بخواند.';
  }

  @override
  String get emberProfileRowProtectedLink => 'پیوند محافظت‌شده';

  @override
  String get emberProfileRowProtectedLinkCopiedIt =>
      'پیوند محافظت‌شده کپی شد — در یک دقیقه خودش پاک می‌شود.';

  @override
  String get emberProfileRowRemoveFromFavorites => 'حذف از علاقه‌مندی‌ها';

  @override
  String get emberProfileRowRename => 'تغییر نام';

  @override
  String get emberProfileRowRenameConfig => 'تغییر نام پیکربندی';

  @override
  String get emberProfileRowRenameu2026 => 'تغییر نام…';

  @override
  String get emberProfileRowSandboxTest => 'آزمون سندباکس';

  @override
  String get emberProfileRowSidecarBusy => 'سایدکار مشغول است';

  @override
  String emberProfileRowSpeedTestDownUp(String fmtRate, String fmtRate2) {
    return 'آزمون سرعت دانلود $fmtRate · آپلود $fmtRate2';
  }

  @override
  String get emberProfileRowTcpConnectFailed => 'اتصال TCP ناموفق بود';

  @override
  String get emberProfileRowTcpConnectFailedThe =>
      'اتصال TCP ناموفق بود — نقطهٔ پایانی پاسخ نداد.';

  @override
  String emberProfileRowTcpConnectMs(String latDigits) {
    return 'اتصال TCP $latDigits میلی‌ثانیه';
  }

  @override
  String emberProfileRowTcpConnectMs2(String latDigits) {
    return 'اتصال TCP: $latDigits میلی‌ثانیه';
  }

  @override
  String get emberProfileRowTcpPing => 'پینگ TCP';

  @override
  String emberProfileRowText(
    String delayTest,
    String latDigits,
    String msUnit,
  ) {
    return '$delayTest: $latDigits $msUnit';
  }

  @override
  String get emberProfileRowTheLinkIsEncrypted =>
      'پیوند با این گذرواژه رمزگذاری شده و یک انقضا دارد. گذرواژه را جداگانه به اشتراک بگذارید.';

  @override
  String get emberProfileRowTheTunnelDidNot =>
      'تونل شروع نشد — گزارش‌های هسته را بررسی کنید';

  @override
  String get emberProfileRowUnknown => 'ناشناخته';

  @override
  String emberProfileRowWarmMs(String latDigits) {
    return 'گرم ${latDigits}ms';
  }

  @override
  String get emberServers1SubscriptionCouldNot =>
      '1 اشتراک نتوانست به‌صورت خودکار تازه شود — فهرستش ممکن است قدیمی باشد.';

  @override
  String get emberServersAdd => 'افزودن';

  @override
  String get emberServersAllConfigs => 'همهٔ پیکربندی‌ها';

  @override
  String get emberServersByCountry => 'بر اساس کشور';

  @override
  String get emberServersCfCleanIp => 'IP پاک CF';

  @override
  String get emberServersCheckingTlsHandshakes =>
      'در حال بررسی دست‌دهی‌های TLS';

  @override
  String get emberServersClearSearch => 'پاک کردن جستجو';

  @override
  String get emberServersClearSelection => 'پاک کردن انتخاب';

  @override
  String get emberServersCloudflareEndpoints => 'نقاط پایانی Cloudflare';

  @override
  String get emberServersConfigsFromASubscription =>
      'پیکربندی‌های یک اشتراک در تازه‌سازی بعدی آن برمی‌گردند؛ پیکربندی‌های دستی برای همیشه رفته‌اند.';

  @override
  String get emberServersCouldNotLoadLocations => 'مکان‌ها بارگذاری نشدند.';

  @override
  String get emberServersDelete => 'حذف';

  @override
  String emberServersDeleteConfigs(String length) {
    return '$length پیکربندی حذف شود؟';
  }

  @override
  String get emberServersEveryConfigWhoseLast =>
      'هر پیکربندی‌ای که آخرین آزمون تأخیرش ناموفق بوده حذف می‌شود. پیکربندی‌هایی که هرگز آزموده نشده‌اند می‌مانند.';

  @override
  String get emberServersFailed => 'ناموفق';

  @override
  String get emberServersStalePing => 'پینگ قدیمی، اندازه‌گیری قبلی';

  @override
  String get emberServersStaleWord => 'قدیمی';

  @override
  String get emberServersKeepFastestN => 'نگه داشتن سریع‌ترین N…';

  @override
  String get emberServersKeepOnlyWorking => 'فقط کاراها بمانند؟';

  @override
  String get emberServersKeepWorkingOnly => 'فقط کاراها بمانند';

  @override
  String get emberServersMozillaLocations => 'مکان‌های Mozilla';

  @override
  String get emberServersNoConfigsMatchThe =>
      'هیچ پیکربندی‌ای با جستجو تطابق ندارد.';

  @override
  String get emberServersNothingToRemove => 'چیزی برای حذف نیست';

  @override
  String get emberServersProbingEndpoints => 'در حال کاوش نقاط پایانی';

  @override
  String get emberServersQrScan => 'اسکن QR';

  @override
  String emberServersRecentlyDeleted(String latDigits) {
    return 'اخیراً حذف‌شده‌ها ($latDigits)';
  }

  @override
  String get emberServersRemoveFailed => 'حذف ناموفق‌ها';

  @override
  String emberServersRemovedFailedConfig(String latDigits, String value) {
    return '$latDigits پیکربندی ناموفق$value حذف شد';
  }

  @override
  String emberServersRemovedSlowerConfig(String latDigits, String value) {
    return '$latDigits پیکربندی کندتر$value حذف شد';
  }

  @override
  String emberServersSelected(String latDigits) {
    return '$latDigits انتخاب شد';
  }

  @override
  String get emberServersShownConfigs => 'پیکربندی‌های نمایش‌داده‌شده';

  @override
  String get emberServersStar => 'ستاره';

  @override
  String get emberServersStopPing => 'توقف پینگ';

  @override
  String get emberServersStoppingPreviousScanTapAgain =>
      'اسکن قبلی در حال توقف است — برای پینگ دوباره بزنید';

  @override
  String emberServersSubscriptionsCouldNotRefresh(String failing) {
    return '$failing اشتراک نتوانستند به‌صورت خودکار تازه شوند — فهرست‌هایشان ممکن است قدیمی باشد.';
  }

  @override
  String get emberServersTest => 'آزمون';

  @override
  String get emberServersTestingTunnels => 'در حال آزمون تونل‌ها';

  @override
  String emberServersTheLocationDidNot(String value) {
    return 'مکان تغییر نکرد: $value';
  }

  @override
  String get emberServersTheSelectedConfigsAre =>
      'پیکربندی‌های انتخاب‌شده حذف می‌شوند. پیکربندی‌ای که متصل است ابتدا قطع می‌شود.';

  @override
  String get emberServersUnknownExit => 'خروجی ناشناخته';

  @override
  String get emberServersV2ray => 'V2Ray';

  @override
  String emberServersWorkingCount(String base, String latDigits) {
    return '$base · $latDigits کارا';
  }

  @override
  String emberProfileRowUpRate(String fmtRate) {
    return ' · آپلود $fmtRate';
  }

  @override
  String get emberLanternPagesAddYourLanternServer =>
      'سرور Lantern خود را اضافه کنید';

  @override
  String get emberLanternPagesDeleteTheSavedLantern =>
      'گزارش‌های ذخیره‌شدهٔ Lantern حذف شوند؟';

  @override
  String get emberLanternPagesLantern => 'Lantern';

  @override
  String get emberLanternPagesLanternChoosesTheFastest =>
      'Lantern خودش سریع‌ترین خروجی را انتخاب می‌کند.';

  @override
  String get emberLanternPagesLanternLogs => 'گزارش‌های Lantern';

  @override
  String get emberLanternPagesLanternSendsTheServices =>
      'Lantern سرویس‌های روی فهرست خودش را مستقیم می‌فرستد، بیرون از تونل.';

  @override
  String get emberLanternPagesNoAccountLanternConnects =>
      'بدون حساب — Lantern به‌صورت ناشناس متصل می‌شود.';

  @override
  String get emberLanternPagesNoListCachedYet => 'هنوز فهرستی کش نشده است.';

  @override
  String get emberLanternPagesNoServerKeyYet =>
      'هنوز کلید سروری نیست — پیوند lantern://ای را که مدیر سرور شما چاپ می‌کند بچسبانید.';

  @override
  String get emberLanternPagesNoServerListYet =>
      'هنوز فهرست سروری نیست — هسته هنگام اتصال یکی می‌گیرد، یا اکنون بگیریدش.';

  @override
  String get emberLanternPagesNotConnected => 'متصل نیست';

  @override
  String get emberLanternPagesPasteKey => 'چسباندن کلید';

  @override
  String get emberLanternPagesPasteTheLanternKey =>
      'کلید lantern://ای را که مدیر سرور شما چاپ می‌کند بچسبانید. با هستهٔ Lantern به‌عنوان سرور خصوصی شما ثبت می‌شود — به پیکربندی‌های V2Ray اضافه نمی‌شود.';

  @override
  String get emberLanternPagesPrivateServer => 'سرور خصوصی';

  @override
  String get emberLanternPagesRefreshList => 'تازه‌سازی فهرست';

  @override
  String get emberLanternPagesRemoveKey => 'حذف کلید';

  @override
  String get emberLanternPagesReplaceKey => 'جایگزینی کلید';

  @override
  String get emberLanternPagesSaveKey => 'ذخیرهٔ کلید';

  @override
  String get emberLanternPagesServerKeySaved => 'کلید سرور ذخیره شد.';

  @override
  String get emberLanternPagesServerList => 'فهرست سرور';

  @override
  String emberLanternPagesServerListUpdatedServers(String latDigits) {
    return 'فهرست سرور به‌روز شد — $latDigits سرور';
  }

  @override
  String get emberLanternPagesServerMode => 'حالت سرور';

  @override
  String emberLanternPagesServers(String latDigits) {
    return 'سرورها: $latDigits';
  }

  @override
  String emberLanternPagesServersCached(String latDigits) {
    return '$latDigits سرور کش شد.';
  }

  @override
  String emberLanternPagesServersInTheCurrent(String latDigits) {
    return '$latDigits سرور در فهرست کنونی';
  }

  @override
  String emberLanternPagesServersInTheCurrent2(String latDigits) {
    return '$latDigits سرور در فهرست کنونی. خودکار می‌گذارد هسته سریع‌ترین خروجی را انتخاب کند؛ انتخاب یک سرور اتصال را به آن سنجاق می‌کند — هنگام اتصال تعویض بی‌درنگ رخ می‌دهد، هنگام قطع انتخاب در اتصال بعدی اعمال می‌شود.';
  }

  @override
  String get emberLanternPagesSmartRouting => 'مسیریابی هوشمند';

  @override
  String get emberLanternPagesThatTextCarriesNo =>
      'آن متن هیچ کلید سرور خصوصی lantern://ای ندارد.';

  @override
  String get emberLanternPagesTheCoreChoosesThe =>
      'هسته سریع‌ترین خروجی را انتخاب می‌کند';

  @override
  String get emberLanternPagesTheEngineReportedAn =>
      'موتور یک خطا گزارش کرد — جزئیات در گزارش‌های موتور است.';

  @override
  String get emberLanternPagesTheLanternCoreIs =>
      'هستهٔ Lantern در این ساخت گنجانده نشده است (برای گوشی‌های arm64 ارسال می‌شود).';

  @override
  String get emberLanternPagesTheLanternEngineFailed =>
      'موتور Lantern شروع نشد';

  @override
  String get emberLanternPagesTheListHasNot =>
      'فهرست هنوز نرسیده است — لحظه‌ای دیگر دوباره تلاش کنید';

  @override
  String get emberLanternPagesYourOwnServerIn =>
      'سرور خودتان — در حالت خصوصی پیش از اتصال با خود هستهٔ Lantern ثبت می‌شود و اتصال به آن سنجاق می‌شود. کشورش پس از اولین ثبت اینجا نمایش داده می‌شود.';

  @override
  String emberLanternPagesYourOwnServerRegistered(String privateName) {
    return 'سرور خودتان ($privateName) — در حالت خصوصی با خود هستهٔ Lantern ثبت شده و اتصال به آن سنجاق شده است: همین سرور، یا هیچ اتصالی.';
  }

  @override
  String get emberMozillaBootstrapBootstrapFailed => 'راه‌اندازی ناموفق بود.';

  @override
  String emberMozillaBootstrapBootstrapVia(String donorName) {
    return 'راه‌اندازی از طریق $donorName…';
  }

  @override
  String get emberMozillaBootstrapBootstrapVia2 => 'راه‌اندازی از طریق';

  @override
  String get emberMozillaBootstrapBootstrapViaCloudflareRelay =>
      'راه‌اندازی از طریق رلهٔ Cloudflare در اتصال بعدی';

  @override
  String emberMozillaBootstrapBootstrapViaCouldNot(String donorName) {
    return 'راه‌اندازی از طریق $donorName نتوانست شروع شود.';
  }

  @override
  String emberMozillaBootstrapBootstrapViaFailed(String donorName) {
    return 'راه‌اندازی از طریق $donorName ناموفق بود.';
  }

  @override
  String emberMozillaBootstrapBootstrapViaOnNext(String donorName) {
    return 'راه‌اندازی از طریق $donorName در اتصال بعدی';
  }

  @override
  String emberMozillaBootstrapBootstrapViaTimedOut(String donorName) {
    return 'راه‌اندازی از طریق $donorName مهلتش تمام شد — دهنده بالا نیامد.';
  }

  @override
  String get emberMozillaBootstrapCloudflareRelay => 'رلهٔ Cloudflare';

  @override
  String get emberMozillaBootstrapControlPlaneRelay => 'رلهٔ صفحهٔ کنترل';

  @override
  String get emberMozillaBootstrapKeySavedTypeTo =>
      'کلید ذخیره شد — برای جایگزینی تایپ کنید';

  @override
  String get emberMozillaBootstrapNoV2rayConfigIs =>
      'هیچ پیکربندی V2Rayای برای راه‌اندازی از طریق آن انتخاب نشده است.';

  @override
  String get emberMozillaBootstrapOnlyMozillaSignIn =>
      'فقط درخواست‌های ورود و گذرنامهٔ Mozilla از رله عبور می‌کنند — هرگز ترافیک تونل نه.';

  @override
  String get emberMozillaBootstrapPassReady => 'گذرنامه آماده است';

  @override
  String get emberMozillaBootstrapPassReadyU2014Mozilla =>
      'گذرنامه آماده است — Mozilla اکنون می‌تواند مستقیم متصل شود.';

  @override
  String get emberMozillaBootstrapPrepareNow => 'آماده‌سازی اکنون';

  @override
  String get emberMozillaBootstrapRelayBaseUrl => 'URL پایهٔ رله';

  @override
  String get emberMozillaBootstrapRelayKey => 'کلید رله';

  @override
  String get emberMozillaBootstrapRelaySaved => 'رله ذخیره شد.';

  @override
  String get emberMozillaBootstrapSaveRelay => 'ذخیرهٔ رله';

  @override
  String get emberMozillaBootstrapTheRelayCouldNot =>
      'رله ذخیره نشد — URL و کلید را بررسی کنید.';

  @override
  String get emberMozillaBootstrapTheRelayKeySecret =>
      'سکرت RELAY_KEY ورکر شما';

  @override
  String get emberMozillaBootstrapApiRelaySub =>
      'درخواست‌های ورود Mozilla را وقتی مسیر مستقیم مسدود است از رلهٔ ذخیره‌شده عبور دهد.';

  @override
  String get emberMozillaBootstrapApiRelayToggle =>
      'استفاده از رله برای درخواست‌های صفحهٔ کنترل';

  @override
  String get emberMozillaBootstrapCopyReport => 'کپی گزارش';

  @override
  String get emberMozillaBootstrapRelayTestCoreUnreachable =>
      'دسترسی به هسته ممکن نشد.';

  @override
  String get emberMozillaBootstrapRelayTestFailed => 'تست رله ناموفق بود';

  @override
  String get emberMozillaBootstrapRelayTestPassed => 'تست رله موفق بود';

  @override
  String get emberMozillaBootstrapReportCopied => 'گزارش کپی شد';

  @override
  String get emberMozillaBootstrapSharedRelay => 'رلهٔ مشترک';

  @override
  String get emberMozillaBootstrapSharedRelayCouldNot => 'رلهٔ مشترک روشن نشد.';

  @override
  String get emberMozillaBootstrapSharedRelayNoHost =>
      'رلهٔ مشترک: هیچ میزبان رله‌ای پیکربندی نشده است — استخر هنوز گرهی ندارد.';

  @override
  String get emberMozillaBootstrapTestRelay => 'تست رله';

  @override
  String get emberMozillaBootstrapTesting => 'در حال تست…';

  @override
  String get emberMozillaBootstrapWarpBackup =>
      'پشتیبان WARP وقتی Mozilla ناموفق است';

  @override
  String get emberMozillaBootstrapWarpBackupFailed =>
      'Mozilla ناموفق بود و پشتیبان WARP هم ناموفق بود.';

  @override
  String get emberMozillaBootstrapWarpBackupOn =>
      'Mozilla ناموفق بود — با WARP وصل شد';

  @override
  String get emberMozillaBootstrapWarpBackupSub =>
      'اگر Mozilla وصل نشد، به‌جای آن با WARP وصل شود. پیش‌فرض خاموش است.';

  @override
  String get emberMozillaBootstrapWhenMozillaIsBlocked =>
      'وقتی Mozilla در این منطقه مسدود است (HTTP 451)، یک تحویل ورود از طریق مسیری دیگر گذرنامهٔ مورد نیاز Mozilla را می‌گیرد؛ خود تونل همیشه مستقیم متصل می‌شود.';

  @override
  String get emberOpenvpnPagesChange => 'تغییر';

  @override
  String get emberOpenvpnPagesClearLogs => 'پاک کردن گزارش‌ها';

  @override
  String get emberOpenvpnPagesClearLogs2 => 'گزارش‌ها پاک شوند؟';

  @override
  String get emberOpenvpnPagesCouldNotSaveThe =>
      'اعتبارنامه‌ها روی این دستگاه ذخیره نشدند';

  @override
  String get emberOpenvpnPagesCouldNotSaveThe2 => 'اعتبارنامه‌ها ذخیره نشدند';

  @override
  String get emberOpenvpnPagesCredentialsAreKeptIn =>
      'اعتبارنامه‌ها در keystore سیستم نگه داشته می‌شوند و هرگز دستگاه را ترک نمی‌کنند.';

  @override
  String emberOpenvpnPagesCredentialsSavedFor(String name) {
    return 'اعتبارنامه‌ها برای $name ذخیره شدند';
  }

  @override
  String get emberOpenvpnPagesCredentialsSavedOnThis =>
      'اعتبارنامه‌ها روی این دستگاه ذخیره شدند (keystore).';

  @override
  String get emberOpenvpnPagesDeleteProfile => 'حذف پروفایل';

  @override
  String get emberOpenvpnPagesDeleteTheSavedOpenvpn =>
      'گزارش‌های ذخیره‌شدهٔ OpenVPN حذف شوند؟';

  @override
  String emberOpenvpnPagesDeleteThisCannotBe(String name) {
    return '«$name» حذف شود؟ این کار برگشت‌ناپذیر است. اگر متصل باشد، ابتدا قطع می‌شود.';
  }

  @override
  String get emberOpenvpnPagesEngineLog => 'گزارش موتور';

  @override
  String get emberOpenvpnPagesEngineLogLastLines => 'گزارش موتور (خطوط آخر)';

  @override
  String emberOpenvpnPagesExit(String exitLine) {
    return 'خروجی: $exitLine';
  }

  @override
  String get emberOpenvpnPagesImportAOvpnFile =>
      'یک فایل .ovpn از حافظه وارد کنید یا یکی بچسبانید. پروفایل در فهرست این موتور می‌نشیند، انتخاب‌شده و آمادهٔ اتصال.';

  @override
  String emberOpenvpnPagesImportFailed(
    String ovpnImportErrorText,
    String ovpnImportErrorText2,
  ) {
    return 'واردات ناموفق بود — $ovpnImportErrorText$ovpnImportErrorText2';
  }

  @override
  String get emberOpenvpnPagesImportPaste => 'وارد کردن با چسباندن';

  @override
  String emberOpenvpnPagesImported(String name) {
    return '$name وارد شد';
  }

  @override
  String emberOpenvpnPagesImportedProfileS(String latDigits) {
    return '$latDigits پروفایل واردشده';
  }

  @override
  String emberOpenvpnPagesImportedProfileSOpenvpn(String latDigits) {
    return '$latDigits پروفایل واردشده. OpenVPN یک مشتری ساده است — فایل‌های .ovpn خودتان را در زبانهٔ سرورها وارد کنید.';
  }

  @override
  String get emberOpenvpnPagesIpv6IsNotCaptured =>
      'IPv6 توسط این نشست گرفته نمی‌شود — ترافیک IPv6 بیرون تونل می‌ماند و نشانی IP کنونی شما را نگه می‌دارد.';

  @override
  String emberOpenvpnPagesItStoppedAtStage(String lastStage) {
    return 'در مرحلهٔ «$lastStage» بدون خاموشی تمیز ایستاد — رد کامل در گزارش موتور است.';
  }

  @override
  String get emberOpenvpnPagesKillSwitchHoldingThe =>
      'کلید قطع اضطراری نگه داشته است: نشست افتاد و تونلش نگه داشته می‌شود تا ترافیک مسدود بماند به‌جای مستقیم رفتن. برای پاک کردنش دوباره متصل یا قطع شوید.';

  @override
  String get emberOpenvpnPagesLastSessionEndedUnexpectedly =>
      'نشست قبلی به‌صورت غیرمنتظره پایان یافت';

  @override
  String emberOpenvpnPagesLastSessionStage(String lastStage, String value) {
    return 'آخرین مرحلهٔ نشست: $lastStage$value';
  }

  @override
  String get emberOpenvpnPagesMeasureLatency => 'اندازه‌گیری تأخیر';

  @override
  String get emberOpenvpnPagesNoProfileMatchesThe =>
      'هیچ پروفایلی با جستجو تطابق ندارد.';

  @override
  String get emberOpenvpnPagesNoProfileSelected => 'پروفایلی انتخاب نشده است.';

  @override
  String get emberOpenvpnPagesNoProfilesYetImport =>
      'هنوز پروفایلی نیست — یک فایل .ovpn وارد کنید تا شروع کنید.';

  @override
  String get emberOpenvpnPagesNoSavedCredentialsFor =>
      'اعتبارنامهٔ ذخیره‌شده‌ای برای این پروفایل نیست.';

  @override
  String emberOpenvpnPagesNotHonouredOnA(String value) {
    return 'روی گوشی رعایت نمی‌شود: $value';
  }

  @override
  String get emberOpenvpnPagesOpenvpn => 'OpenVPN';

  @override
  String get emberOpenvpnPagesOpenvpnHereIsA =>
      'OpenVPN اینجا یک مشتری ساده برای پروفایل‌های .ovpn خودتان است — آن‌ها و اعتبارنامه‌های ذخیره‌شده‌شان را در زبانهٔ سرورها مدیریت کنید.';

  @override
  String get emberOpenvpnPagesOpenvpnLogs => 'گزارش‌های OpenVPN';

  @override
  String get emberOpenvpnPagesOpenvpnProfiles => 'پروفایل‌های OpenVPN';

  @override
  String get emberOpenvpnPagesPasteAOvpnProfile => 'یک پروفایل .ovpn بچسبانید';

  @override
  String emberOpenvpnPagesProfile(String name) {
    return 'پروفایل: $name';
  }

  @override
  String get emberOpenvpnPagesProfileName => 'نام پروفایل';

  @override
  String get emberOpenvpnPagesProfiles => 'پروفایل‌ها';

  @override
  String get emberOpenvpnPagesRemoveSaved => 'حذف ذخیره‌شده';

  @override
  String get emberOpenvpnPagesRenameProfile => 'تغییر نام پروفایل';

  @override
  String get emberOpenvpnPagesSaveOnThisDevice =>
      'ذخیره روی این دستگاه (keystore)';

  @override
  String get emberOpenvpnPagesSavedCredentials => 'اعتبارنامه‌های ذخیره‌شده';

  @override
  String get emberOpenvpnPagesSavedCredentialsCouldNot =>
      'اعتبارنامه‌های ذخیره‌شده روی این دستگاه خوانده نشدند. دوباره تنظیمشان کنید تا ورودی جایگزین شود.';

  @override
  String emberOpenvpnPagesSavedCredentialsRemovedFor(String name) {
    return 'اعتبارنامه‌های ذخیره‌شده برای $name حذف شدند';
  }

  @override
  String get emberOpenvpnPagesSearchProfiles => 'جستجوی پروفایل‌ها';

  @override
  String get emberOpenvpnPagesSessionTrail => 'رد نشست';

  @override
  String get emberOpenvpnPagesSetCredentials => 'تنظیم اعتبارنامه‌ها';

  @override
  String get emberOpenvpnPagesStatus => 'وضعیت';

  @override
  String get emberOpenvpnPagesThatProfileCouldNot => 'آن پروفایل وارد نشد';

  @override
  String get emberOpenvpnPagesThatTextIsNot =>
      'آن متن یک پروفایل مشتری OpenVPN نیست';

  @override
  String get emberOpenvpnPagesTheCoreRejectedIt => 'هسته آن را رد کرد';

  @override
  String get emberOpenvpnPagesTheLogsCouldNot => 'گزارش‌ها بار نشدند.';

  @override
  String get emberOpenvpnPagesTheOpenvpnCoreIs =>
      'هستهٔ OpenVPN در این ساخت گنجانده نشده است (برای گوشی‌های arm64 ارسال می‌شود).';

  @override
  String get emberOpenvpnPagesTheOpenvpnEngineFailed =>
      'موتور OpenVPN ناموفق بود';

  @override
  String get emberOpenvpnPagesTheSavedCredentialsCould =>
      'اعتبارنامه‌های ذخیره‌شده روی این دستگاه خوانده نشدند — دوباره واردشان کنید تا جایگزین شوند.';

  @override
  String emberOpenvpnPagesTheSavedCredentialsFor(String name) {
    return 'اعتبارنامه‌های ذخیره‌شده برای $name کار نکردند. دوباره واردشان کنید؟ جفت ذخیره‌شده جایگزین می‌شود.';
  }

  @override
  String get emberOpenvpnPagesTheServerRejectedThe =>
      'سرور گذرواژهٔ ذخیره‌شده را رد کرد';

  @override
  String get emberOpenvpnPagesUsernameEmail => 'نام کاربری / ایمیل';

  @override
  String get emberOpenvpnPagesYourOwnOvpnProfiles =>
      'پروفایل‌های .ovpn خودتان — یکی وارد کنید، برای انتخاب بزنید، از خانه متصل شوید. برای مدیریت اعتبارنامه‌های ذخیره‌شده‌اش پروفایل را طولانی فشار دهید.';

  @override
  String get emberOpenvpnPagesYourOwnProfiles => 'پروفایل‌های خودتان';

  @override
  String get emberPsiphonPagesAddCdnEdge => 'افزودن لبهٔ CDN';

  @override
  String get emberPsiphonPagesAddCustomEdge => 'افزودن لبهٔ سفارشی';

  @override
  String get emberPsiphonPagesAggressiveTunnelEstablishmentAttempts =>
      'تلاش‌های تهاجمی برقراری تونل';

  @override
  String get emberPsiphonPagesBridgeMode => 'حالت پل';

  @override
  String get emberPsiphonPagesBridgesOnly => 'فقط پل‌ها';

  @override
  String get emberPsiphonPagesCdnEdges => 'لبه‌های CDN';

  @override
  String get emberPsiphonPagesCdnFronting => 'جبهه‌سازی CDN';

  @override
  String get emberPsiphonPagesChainThroughTheUpstream =>
      'زنجیره از طریق پروکسی بالادستی تنظیم‌شده در زیر';

  @override
  String get emberPsiphonPagesConnectionMethod => 'روش اتصال';

  @override
  String get emberPsiphonPagesConnectionStrategy => 'راهبرد اتصال';

  @override
  String get emberPsiphonPagesCustomEdgesAreTest =>
      'لبه‌های سفارشی فقط-آزمودنی‌اند';

  @override
  String emberPsiphonPagesCustomTestOnlySni(String value) {
    return 'سفارشی · فقط آزمون · SNI $value';
  }

  @override
  String get emberPsiphonPagesDeleteTheSavedPsiphon =>
      'گزارش‌های ذخیره‌شدهٔ Psiphon حذف شوند؟';

  @override
  String get emberPsiphonPagesDisableTimeouts => 'غیرفعال کردن مهلت‌ها';

  @override
  String get emberPsiphonPagesEachEntryIsTested =>
      'هر ورودی با یک دست‌دهی واقعی TCP + TLS آزموده می‌شود؛ عدد، تأخیر همان دست‌دهی است. فقط لبه‌های داخلی Akamai/Fastly هسته را تغذیه می‌کنند — لبه‌های سفارشی یک فهرست تماشای فقط-آزمودنی‌اند.';

  @override
  String emberPsiphonPagesEdges(String latDigits) {
    return '$latDigits لبه';
  }

  @override
  String get emberPsiphonPagesEnginePsiphon => 'موتور · PSIPHON';

  @override
  String get emberPsiphonPagesEveryProtocolDirectNo =>
      'هر پروتکل، مستقیم — بدون جبهه‌سازی، بدون in-proxy';

  @override
  String get emberPsiphonPagesExitRegion => 'منطقهٔ خروجی';

  @override
  String get emberPsiphonPagesFeedTheFastestReachable =>
      'لبه‌های قابل دسترس سریع‌تر را به هسته بده';

  @override
  String get emberPsiphonPagesFrontedMeekAimedAt =>
      'Meek جبهه‌دار با هدف IPهای لبهٔ پاک آزموده‌شده';

  @override
  String get emberPsiphonPagesIpOrHostname => 'IP یا نام هاست';

  @override
  String emberPsiphonPagesLastWinnerOnThis(String psiphonMethodName) {
    return 'آخرین برنده روی این شبکه: $psiphonMethodName';
  }

  @override
  String get emberPsiphonPagesMeekThroughCdnFront =>
      'Meek از طریق دامنه‌های جبههٔ CDN، با لبه‌های اسکن‌شده + آزموده‌شده';

  @override
  String get emberPsiphonPagesNoBridges => 'بدون پل';

  @override
  String get emberPsiphonPagesNoEdgesYetThe =>
      'هنوز لبه‌ای نیست — فهرست داخلی با موتور بار می‌شود، یا یک لبهٔ سفارشی در زیر اضافه کنید.';

  @override
  String get emberPsiphonPagesOnlyThroughYourPaired =>
      'فقط از طریق ایستگاه Conduit شخصی جفت‌شدهٔ شما';

  @override
  String emberPsiphonPagesPaired(String value) {
    return 'جفت شد: $value';
  }

  @override
  String get emberPsiphonPagesPasteAFriendS =>
      'پیوند psiphon://pair/ یک دوست را بچسبانید تا از ایستگاه Conduit خصوصی او استفاده کنید.';

  @override
  String get emberPsiphonPagesPersonalConduitPairing => 'جفت‌سازی Conduit شخصی';

  @override
  String get emberPsiphonPagesPinThisEdge => 'سنجاق کردن این لبه';

  @override
  String get emberPsiphonPagesProbeTheEdgeList =>
      'فهرست لبه را هنگام اتصال با یک دست‌دهی TLS بکاو تا نتایج تازه هسته را تغذیه کنند';

  @override
  String get emberPsiphonPagesPsiphon => 'Psiphon';

  @override
  String get emberPsiphonPagesPublicShirokhorshidServerSet =>
      'مجموعه سرور عمومی Shirokhorshid به‌جای مجموعهٔ داخلی';

  @override
  String get emberPsiphonPagesRemoveEdge => 'لبه حذف شود؟';

  @override
  String get emberPsiphonPagesRemovePairing => 'حذف جفت‌سازی';

  @override
  String emberPsiphonPagesRemoveTheCustomEdge(String value) {
    return 'لبهٔ سفارشی $value حذف شود؟';
  }

  @override
  String get emberPsiphonPagesSavePairing => 'ذخیرهٔ جفت‌سازی';

  @override
  String get emberPsiphonPagesScanCdnEdgesBefore =>
      'اسکن لبه‌های CDN پیش از اتصال';

  @override
  String get emberPsiphonPagesScannedTestedEdgesCarry =>
      'لبه‌های اسکن‌شده + آزموده‌شده پلهٔ جبهه‌دار را حمل می‌کنند';

  @override
  String get emberPsiphonPagesShiroBootstrap => 'راه‌اندازی Shiro';

  @override
  String get emberPsiphonPagesSlowerAttemptsFewerEarly =>
      'تلاش‌های کندتر، تسلیم‌های زودهنگام کمتر';

  @override
  String emberPsiphonPagesSni(String value, String value2) {
    return '$value · SNI $value2';
  }

  @override
  String get emberPsiphonPagesSniHostname => 'نام هاست SNI';

  @override
  String emberPsiphonPagesSocks12700(String latDigits) {
    return 'SOCKS 127.0.0.1:$latDigits';
  }

  @override
  String get emberPsiphonPagesStrongMode => 'حالت قوی';

  @override
  String get emberPsiphonPagesTestAll => 'آزمون همه';

  @override
  String get emberPsiphonPagesThisIsNotA =>
      'این یک پیوند جفت‌سازی Conduit نیست — با psiphon://pair/ شروع می‌شود';

  @override
  String get emberPsiphonPagesTriesEachMethodIn =>
      'هر روش را به ترتیب امتحان می‌کند؛ برنده روی این شبکه دفعهٔ بعد اول می‌آید';

  @override
  String get emberPsiphonPagesTunnelThroughOtherUsers =>
      'تونل از طریق ایستگاه‌های Conduit کاربران دیگر (WebRTC)';

  @override
  String get emberPsiphonPagesUseFastestAutomatically =>
      'استفادهٔ خودکار از سریع‌ترین';

  @override
  String get emberRegionhopPageBridgeCredentials => 'اعتبارنامه‌های پل';

  @override
  String get emberRegionhopPageConnectToPanel => 'اتصال به پنل';

  @override
  String emberRegionhopPageConnected(String value) {
    return 'متصل · $value';
  }

  @override
  String emberRegionhopPageCouldNotLoadThe(String value) {
    return 'مکان‌ها بارگذاری نشدند — $value';
  }

  @override
  String get emberRegionhopPageEditPanelDetails => 'ویرایش جزئیات پنل';

  @override
  String emberRegionhopPageExit(String ip) {
    return 'خروجی $ip';
  }

  @override
  String emberRegionhopPageExit2(String exitRegion) {
    return 'خروجی $exitRegion';
  }

  @override
  String get emberRegionhopPageLoadingLocations => 'در حال بارگذاری مکان‌ها';

  @override
  String get emberRegionhopPageNoExitMeasuredYet =>
      'هنوز خروجی‌ای اندازه‌گیری نشده است';

  @override
  String get emberRegionhopPageNoLocationsOnThis =>
      'هنوز مکانی روی این پنل نیست — آن‌ها را در پنل وب اضافه کنید.';

  @override
  String get emberRegionhopPageOneLinePerLocation =>
      'در هر خط یک مکان: نام پورت کاربر گذرواژه';

  @override
  String emberRegionhopPagePanel(String latDigits, String value) {
    return 'پنل · $latDigits $value';
  }

  @override
  String get emberRegionhopPagePanelNotConnected => 'پنل · متصل نیست';

  @override
  String get emberRegionhopPagePanelPassword => 'گذرواژهٔ پنل';

  @override
  String get emberRegionhopPagePanelUnreachable => 'پنل در دسترس نیست';

  @override
  String get emberRegionhopPagePanelUrl => 'URL پنل';

  @override
  String get emberRegionhopPageRegionhop => 'RegionHop';

  @override
  String get emberRegionhopPageRegionhopIsYourOwn =>
      'RegionHop خروجی‌های Psiphon سرور خودتان است: هر مکان یک تونل روی سرور است که از طریق یک رلهٔ احراز‌شده روی همان دستگاه رسیده می‌شود. هیچ چیز اینجا تا وقتی روی اتصال نزنید با پنل تماس نمی‌گیرد.';

  @override
  String get emberRegionhopPageSelfHostedPsiphonPanel =>
      'پنل Psiphon خودمیزبانی‌شده';

  @override
  String get emberRegionhopPageTheFullPanelAddress =>
      'نشانی کامل پنل، شامل مسیرش';

  @override
  String get emberRegionhopPageThePanelReportedToo =>
      'پنل تلاش‌های ورود زیادی گزارش کرد';

  @override
  String emberRegionhopPageTheTunnelIsUp(String name) {
    return 'تونل برقرار است اما رله پاسخ نداد — regionhop-relay@$name را روی سرور بررسی کنید.';
  }

  @override
  String emberUrnetworkEnginePagesAccount(String label, String value) {
    return 'حساب: $label$value';
  }

  @override
  String get emberUrnetworkEnginePagesAppliesToTheNext =>
      'برای اتصال بعدی اعمال می‌شود';

  @override
  String get emberUrnetworkEnginePagesBestAvailableIsThe =>
      'بهترین موجود پیش‌فرض است';

  @override
  String get emberUrnetworkEnginePagesBestAvailableUrnetworkPicks =>
      'بهترین موجود — URnetwork خودش قوی‌ترین خروجی را انتخاب می‌کند.';

  @override
  String emberUrnetworkEnginePagesConnected(String value) {
    return 'متصل$value';
  }

  @override
  String emberUrnetworkEnginePagesConnectsWith(String label) {
    return 'متصل می‌شود با: $label';
  }

  @override
  String get emberUrnetworkEnginePagesDeleteTheSavedUrnetwork =>
      'گزارش‌های ذخیره‌شدهٔ URnetwork حذف شوند؟';

  @override
  String get emberUrnetworkEnginePagesEngine => 'موتور';

  @override
  String get emberUrnetworkEnginePagesLoadingLocations =>
      'در حال بارگذاری مکان‌ها…';

  @override
  String emberUrnetworkEnginePagesLocation(String reqName) {
    return 'مکان: $reqName';
  }

  @override
  String get emberUrnetworkEnginePagesLocation2 => 'مکان';

  @override
  String emberUrnetworkEnginePagesLocation3(String locationName) {
    return 'مکان: $locationName';
  }

  @override
  String get emberUrnetworkEnginePagesLocationBestAvailable =>
      'مکان: بهترین موجود';

  @override
  String get emberUrnetworkEnginePagesNoAccountYetAccounts =>
      'هنوز حسابی نیست. حساب‌ها و پروکسی‌های میزبانی‌شده در صفحهٔ URnetwork در تنظیمات زندگی می‌کنند.';

  @override
  String get emberUrnetworkEnginePagesNoLogsYet => 'هنوز گزارشی نیست.';

  @override
  String get emberUrnetworkEnginePagesNoUrnetworkAccountAdd =>
      'حساب URnetwork نیست — یکی در تنظیمات ← URnetwork اضافه کنید.';

  @override
  String get emberUrnetworkEnginePagesNoUrnetworkAccountYet =>
      'هنوز حساب URnetworkای نیست — یکی در تنظیمات ← URnetwork اضافه کنید.';

  @override
  String emberUrnetworkEnginePagesProviders(String latDigits) {
    return 'ارائه‌دهنده‌ها: $latDigits';
  }

  @override
  String get emberUrnetworkEnginePagesTheStrongestExitChosen =>
      'قوی‌ترین خروجی، انتخاب‌شده توسط URnetwork';

  @override
  String get emberUrnetworkEnginePagesTheUrnetworkCoreIs =>
      'هستهٔ URnetwork در این ساخت گنجانده نشده است (برای گوشی‌های arm64 ارسال می‌شود).';

  @override
  String get emberUrnetworkEnginePagesTheUrnetworkEngineFailed =>
      'موتور URnetwork شروع نشد';

  @override
  String get emberUrnetworkEnginePagesUrnetworkLogs => 'گزارش‌های URnetwork';

  @override
  String get emberUrnetworkPageAddAccount => 'افزودن حساب';

  @override
  String get emberUrnetworkPageAddProxy => 'افزودن پروکسی';

  @override
  String get emberUrnetworkPageAnyProviderOnThe => 'هر ارائه‌دهنده روی شبکه';

  @override
  String get emberUrnetworkPageApiKey => 'کلید API';

  @override
  String get emberUrnetworkPageApiKeyUrn => 'کلید API (urn_…)';

  @override
  String emberUrnetworkPageBalanceLeft(String urFormatBytes) {
    return 'موجودی · $urFormatBytes باقی‌مانده';
  }

  @override
  String get emberUrnetworkPageBestAvailable => 'بهترین موجود';

  @override
  String emberUrnetworkPageConfigs(String profileCount) {
    return '$profileCount پیکربندی';
  }

  @override
  String get emberUrnetworkPageDeleteProxy => 'حذف پروکسی';

  @override
  String get emberUrnetworkPageDeleteThisHostedProxy =>
      'این پروکسی میزبانی‌شده از حساب حذف شود؟ پروفایل‌هایش حذف می‌شوند و پروکسی هر جا استفاده شده از کار می‌افتد.';

  @override
  String get emberUrnetworkPageExitReplacing => 'در حال جایگزینی خروجی';

  @override
  String get emberUrnetworkPageLabelOptional => 'برچسب (اختیاری)';

  @override
  String emberUrnetworkPageLeft(
    String label,
    String urFormatBytes,
    String value,
  ) {
    return '$label · $urFormatBytes باقی‌مانده$value';
  }

  @override
  String get emberUrnetworkPageNewHostedProxy => 'پروکسی میزبانی‌شدهٔ تازه';

  @override
  String get emberUrnetworkPageNoConfigsYet => 'هنوز پیکربندی‌ای نیست';

  @override
  String get emberUrnetworkPageNoHostedProxiesOn =>
      'هنوز پروکسی میزبانی‌شده‌ای روی این حساب نیست — یکی اضافه کنید تا پیکربندی‌هایش را بگیرید.';

  @override
  String get emberUrnetworkPageNoUrnetworkAccountsYet =>
      'هنوز حساب URnetworkای نیست. یک حساب با کلید API آن اضافه کنید و پروکسی‌های میزبانی‌شده‌اش به‌عنوان پیکربندی ظاهر می‌شوند، نام‌گذاری‌شده بر اساس کشور خروجی‌شان.';

  @override
  String get emberUrnetworkPageNotRefreshedYet => 'هنوز تازه نشده است';

  @override
  String get emberUrnetworkPageOneProvideru2019sExitYours =>
      'خروجی یک ارائه‌دهنده، فقط مال شما، که کشورش را گزارش می‌کند. خاموش: یک خروجی اشتراکی در کشور.';

  @override
  String emberUrnetworkPageProviders(String providerCount) {
    return '$providerCount ارائه‌دهنده';
  }

  @override
  String emberUrnetworkPageRefreshed(String _timeOf) {
    return 'تازه شد $_timeOf';
  }

  @override
  String get emberUrnetworkPageRemoveAccount => 'حذف حساب';

  @override
  String emberUrnetworkPageRemoveItsApiKey(String displayName) {
    return '$displayName حذف شود؟ کلید API آن از خزانه حذف می‌شود و پروفایل‌های مدیریت‌شده‌اش حذف می‌شوند. خود حساب در URnetwork دست نمی‌خورد.';
  }

  @override
  String get emberUrnetworkPageResidentialExitsFromYour =>
      'خروجی‌های مسکونی از حساب‌های URnetwork شما';

  @override
  String get emberUrnetworkPageSharedExit => 'خروجی اشتراکی';

  @override
  String get emberUrnetworkPageTheKeyIsStored =>
      'کلید فقط در خزانهٔ دستگاه ذخیره می‌شود — هرگز در تنظیمات یا پشتیبان‌های برنامه نه.';

  @override
  String get emberUrnetworkPageUniqueExit => 'خروجی یکتا';

  @override
  String get emberUrnetworkPageUniqueExitUrPro => 'خروجی یکتا (UR Pro)';

  @override
  String get emberUrnetworkPageUrPro => 'UR Pro';

  @override
  String get emberUrnetworkPageUrnetwork => 'URnetwork';

  @override
  String get emberUrnetworkPageUrnetworkAnsweredInAn =>
      'URnetwork به‌شکلی غیرمنتظره پاسخ داد.';

  @override
  String get emberUrnetworkPageWaitingForAnExit => 'در انتظار یک خروجی';

  @override
  String get emberWarpSettingsPageAFreshWarpIdentity =>
      'یک هویت تازهٔ WARP ذخیره شد.';

  @override
  String get emberWarpSettingsPageAWarpIdentityIs =>
      'یک هویت WARP روی این دستگاه ذخیره شده است. هرگز بی‌صدا دوباره ثبت نمی‌شود — فقط دکمهٔ تمدید در زیر آن را جایگزین می‌کند.';

  @override
  String get emberWarpSettingsPageChainExitShaping => 'شکل‌دهی خروجی زنجیره';

  @override
  String get emberWarpSettingsPageCoreLogTail => 'گزارش هسته (دم)';

  @override
  String get emberWarpSettingsPageEchLookupResolverDoh =>
      'ریزولور جستجوی ECH (DoH)';

  @override
  String get emberWarpSettingsPageEmberwarpSettings => 'تنظیمات EmberWarp';

  @override
  String get emberWarpSettingsPageExitDialModeExact =>
      'حالت شماره‌گیری خروجی (متن دقیق)';

  @override
  String get emberWarpSettingsPageExitFinalmaskJson => 'finalmask خروجی (JSON)';

  @override
  String get emberWarpSettingsPageExitLocationEmptyAny =>
      'مکان خروجی (خالی = هر کدام)';

  @override
  String get emberWarpSettingsPageFragmentTheFirstFlight =>
      'تکه‌بندی اولین پرواز (H2)';

  @override
  String get emberWarpSettingsPageGatewayScan => 'اسکن درگاه';

  @override
  String get emberWarpSettingsPageGoolWgOverMasque => 'Gool (WG روی MASQUE)';

  @override
  String get emberWarpSettingsPageHttp2Tcp => 'HTTP/2 (TCP)';

  @override
  String get emberWarpSettingsPageInTunnelDnsEmpty =>
      'DNS داخل تونل (خالی = پیش‌فرض هسته)';

  @override
  String get emberWarpSettingsPageIpVersion => 'نسخهٔ IP';

  @override
  String get emberWarpSettingsPageKnownEndpoints => 'نقاط پایانی شناخته‌شده';

  @override
  String get emberWarpSettingsPageMasqueSni => 'SNI MASQUE';

  @override
  String get emberWarpSettingsPageMimMasqueOverMasque =>
      'MiM (MASQUE روی MASQUE)';

  @override
  String get emberWarpSettingsPageNoIdentityYetThe =>
      'هنوز هویتی نیست: اولین اتصال یکی را به‌صورت ناشناس با Cloudflare ثبت می‌کند.';

  @override
  String get emberWarpSettingsPagePinnedGatewayHostPort =>
      'درگاه سنجاق‌شده (host:port، خالی = اسکن)';

  @override
  String get emberWarpSettingsPagePinningSetsTheGateway =>
      'سنجاق کردن درگاه بالا را تنظیم می‌کند؛ پاک کردنش جستجو را به اسکن هسته برمی‌گرداند.';

  @override
  String get emberWarpSettingsPageQuicH3 => 'QUIC (H3)';

  @override
  String get emberWarpSettingsPageResetIdentity => 'بازنشانی هویت';

  @override
  String get emberWarpSettingsPageResetIdentity2 => 'هویت بازنشانی شود؟';

  @override
  String get emberWarpSettingsPageTheRenewalDidNot =>
      'تمدید کامل نشد — اتصال را بررسی کنید و دوباره تلاش کنید.';

  @override
  String get emberWarpSettingsPageTheSavedWarpIdentity =>
      'هویت ذخیره‌شدهٔ WARP دور انداخته می‌شود. اتصال بعدی یکی تازه ثبت می‌کند.';

  @override
  String get emberWarpSettingsPageTheUnderlayEveryV2ray =>
      'لایهٔ زیرینی که هر نشست V2Ray از طریق آن شماره‌گیری می‌کند. برای نشست بعدی اعمال می‌شود.';

  @override
  String get emberWarpSettingsPageTheseTwoShapeThe =>
      'این دو پرش خروجی را شکل می‌دهند وقتی EmberWarp به‌عنوان لایهٔ زیرین V2Ray اجرا می‌شود: گره خروجی پرشی است که واقعاً شماره‌گیری می‌کند. در حالت مستقل EmberWarp هیچ Xrayای در مسیر نیست، پس استراحت می‌کنند.';

  @override
  String get emberWarpSettingsPageWithEchOnThe =>
      'با روشن بودن ECH، جستجوی درگاه همیشه از یک ریزولور رمزگذاری‌شده استفاده می‌کند — هرگز DNS ساده نه.';

  @override
  String get emberWgScanPageConnecting => 'در حال اتصال…';

  @override
  String emberWgScanPageCurrentEndpoint(String address, String port) {
    return 'نقطهٔ پایانی کنونی: $address:$port';
  }

  @override
  String get emberWgScanPageDisconnectBeforeScanningThe =>
      'پیش از اسکن قطع کنید — کاوش‌ها باید مستقیم سفر کنند، نه از طریق تونل در حال اجرا.';

  @override
  String get emberWgScanPageEndpointScanningProbesCloudflare =>
      'اسکن نقاط پایانی نقاط پایانی WARP کلودفلر را می‌کاود — همتای این پیکربندی یک همتای WARP نیست، پس اسکن هرگز پاسخی برای آن نمی‌یابد.';

  @override
  String emberWgScanPageHandshakeMs(String latDigits) {
    return 'دست‌دهی $latDigits میلی‌ثانیه';
  }

  @override
  String get emberWgScanPageNoEndpointAnsweredThe =>
      'هیچ نقطهٔ پایانی به دست‌دهی پاسخ نداد. شاید شبکه WireGuard را پالایش می‌کند، یا نقاط پایانی نمونه‌گرفته پایین‌اند.';

  @override
  String emberWgScanPageProbedOfEndpoints(String latDigits, String latDigits2) {
    return '$latDigits از $latDigits2 نقاط پایانی کاویده شد…';
  }

  @override
  String get emberWgScanPageScanAgain => 'اسکن دوباره';

  @override
  String get emberWgScanPageScanEndpoints => 'اسکن نقاط پایانی';

  @override
  String get emberWgScanPageStartScan => 'شروع اسکن';

  @override
  String get emberWgScanPageThatEndpointAnsweredThe =>
      'آن نقطهٔ پایانی به اسکن پاسخ داد اما تونل شروع نشد — گزارش‌های هسته را بررسی کنید.';

  @override
  String get emberWgScanPageTheScanCouldNot =>
      'اسکن اجرا نشد. دوباره تلاش کنید.';

  @override
  String get emberWgScanPageTheScanSamplesEndpoints =>
      'اسکن از بازه‌های WARP کلودفلر نقاط پایانی را نمونه می‌گیرد و هر کدام را با یک دست‌دهی واقعی WireGuard با کلیدها و پارامترهای AmneziaWG خود این پیکربندی می‌کاود. فقط نقاط پایانی‌ای که به دست‌دهی پاسخ دهند فهرست می‌شوند، با زمان دست‌دهی.';

  @override
  String get emberWgScanPageThisConfigu2019sKeysOr =>
      'کلیدها یا مقادیر AmneziaWG این پیکربندی برای یک کاوش دست‌دهی قابل استفاده نبودند. ابتدا پیکربندی را در ویرایشگر بررسی کنید.';

  @override
  String emberWgScanPageWorkingEndpointTapOne(String latDigits, String value) {
    return '$latDigits نقطهٔ پایانی کارا$value — روی یکی بزنید تا استفاده شود و متصل شوید.';
  }

  @override
  String get emberWireguardPagesAddManually => 'افزودن دستی';

  @override
  String get emberWireguardPagesAllowedIps => 'IPهای مجاز';

  @override
  String get emberWireguardPagesAmneziawg20 => 'AmneziaWG 2.0';

  @override
  String get emberWireguardPagesAmneziawgFailedRunningPlain =>
      'AmneziaWG ناموفق بود — WireGuard ساده در حال اجراست';

  @override
  String get emberWireguardPagesAmneziawgRunsObfuscated =>
      'AmneziaWG — مبهم‌سازی‌شده اجرا می‌شود';

  @override
  String get emberWireguardPagesAppsAllAppsUse =>
      'برنامه‌ها: همهٔ برنامه‌ها از این تونل استفاده می‌کنند';

  @override
  String emberWireguardPagesAppsAppsBypassThis(String latDigits) {
    return 'برنامه‌ها: $latDigits برنامه این تونل را دور می‌زنند';
  }

  @override
  String emberWireguardPagesAppsOnlySelectedApps(String latDigits) {
    return 'برنامه‌ها: فقط $latDigits برنامهٔ انتخاب‌شده از این تونل استفاده می‌کنند';
  }

  @override
  String get emberWireguardPagesBringYourOwnConfig =>
      'پیکربندی خودتان را بیاورید';

  @override
  String get emberWireguardPagesCarriesThePeeru2019sUdp =>
      'UDP همتا را داخل یک تونل WebSocket (wstunnel) حمل می‌کند — برای شبکه‌هایی که نقطهٔ پایانی WireGuard مسدود است اما یک نقطهٔ پایانی ws/wss عبور می‌کند. یک سرور wstunnel باید در سمت دیگر اجرا شود؛ به همتای واقعی شماره‌گیری می‌کند. برای پیکربندی‌های WireGuard روی موتور V2Ray اعمال می‌شود؛ نشست‌های موتور AmneziaWG پیچیده نمی‌شوند.';

  @override
  String get emberWireguardPagesConfigFileSaved => 'فایل پیکربندی ذخیره شد';

  @override
  String emberWireguardPagesConnected(String displayName) {
    return 'متصل: $displayName';
  }

  @override
  String get emberWireguardPagesCopyAConfFileu2019s =>
      'ابتدا متن یک فایل .conf را کپی کنید، سپس روی واردات بزنید';

  @override
  String get emberWireguardPagesCopyAWireguardLink =>
      'ابتدا یک پیوند wireguard:// را کپی کنید، سپس روی واردات بزنید';

  @override
  String get emberWireguardPagesCouldNotReadThat => 'آن فایل خوانده نشد';

  @override
  String get emberWireguardPagesCouldNotReadThe => 'کلیپ‌بورد خوانده نشد';

  @override
  String emberWireguardPagesDelete(String displayName) {
    return '$displayName حذف شود؟';
  }

  @override
  String emberWireguardPagesEndpoint(String address, String port) {
    return 'نقطهٔ پایانی $address:$port';
  }

  @override
  String get emberWireguardPagesEngineWireguard => 'موتور · WIREGUARD';

  @override
  String get emberWireguardPagesEnterTheWstunnelServer =>
      'URL سرور wstunnel را وارد کنید.';

  @override
  String emberWireguardPagesExit(String value) {
    return 'خروجی: $value';
  }

  @override
  String emberWireguardPagesExit2(String exitIp, String value) {
    return 'خروجی $exitIp$value';
  }

  @override
  String get emberWireguardPagesExitUnverified => 'خروجی: تأییدنشده';

  @override
  String get emberWireguardPagesExitVerifiedThroughThe =>
      'خروجی از طریق تونل تأیید شد';

  @override
  String get emberWireguardPagesExportConf => 'خروجی .conf';

  @override
  String get emberWireguardPagesFindAFasterEndpoint =>
      'یافتن نقطهٔ پایانی سریع‌تر';

  @override
  String emberWireguardPagesHandshakeSAgo(String latDigits) {
    return 'دست‌دهی $latDigits ثانیه پیش';
  }

  @override
  String get emberWireguardPagesHowItRuns => 'چگونه اجرا می‌شود';

  @override
  String get emberWireguardPagesImportConfFile => 'وارد کردن فایل .conf';

  @override
  String get emberWireguardPagesImportFile => 'وارد کردن فایل';

  @override
  String emberWireguardPagesImportedConfig(
    String latDigits,
    String value,
    String value2,
    String value3,
    String value4,
  ) {
    return '$latDigits پیکربندی$value$value2$value3$value4 وارد شد';
  }

  @override
  String emberWireguardPagesImportedConfig2(String latDigits, String value) {
    return '$latDigits پیکربندی$value وارد شد';
  }

  @override
  String get emberWireguardPagesJ1J3NotSupported =>
      'J1 تا J3 توسط این موتور پشتیبانی نمی‌شوند — نادیده گرفته شدند';

  @override
  String get emberWireguardPagesLastHandshake => 'آخرین دست‌دهی';

  @override
  String get emberWireguardPagesLinkCopied => 'پیوند کپی شد';

  @override
  String get emberWireguardPagesNameForTheImported =>
      'نام برای پیکربندی واردشده';

  @override
  String get emberWireguardPagesNoHandshakeYetThe =>
      'هنوز دست‌دهی‌ای نیست — همتا پاسخ نداده است.';

  @override
  String get emberWireguardPagesNoPeerOfThis =>
      'هیچ همتای این پیکربندی ترافیکی عبور نداد — شاید نقاط پایانی پالایش شده‌اند یا پایین‌اند';

  @override
  String get emberWireguardPagesNoResponseYet => 'هنوز پاسخی نیست';

  @override
  String get emberWireguardPagesNoWireguardConfigsYet =>
      'هنوز پیکربندی WireGuardای نیست — یک فایل .conf یا یک پیوند wireguard:// را در پنل پیکربندی‌ها وارد کنید.';

  @override
  String get emberWireguardPagesNothingHereYetImport =>
      'هنوز چیزی اینجا نیست. یک فایل .conf از حافظه وارد کنید یا متنش را بچسبانید؛ چند همتا در یک فایل یک گروه جایگزین می‌شوند.';

  @override
  String get emberWireguardPagesNothingImportableInThe =>
      'چیز قابل وارداتی در کلیپ‌بورد نیست';

  @override
  String get emberWireguardPagesPasteConf => 'چسباندن .conf';

  @override
  String get emberWireguardPagesPasteLink => 'چسباندن پیوند';

  @override
  String emberWireguardPagesPeersFallbackOn(String latDigits) {
    return '$latDigits همتا · جایگزینی روشن';
  }

  @override
  String get emberWireguardPagesPing => 'پینگ —';

  @override
  String get emberWireguardPagesPingFailed => 'پینگ ناموفق بود';

  @override
  String emberWireguardPagesPingMs(String latDigits) {
    return 'پینگ ${latDigits}ms';
  }

  @override
  String get emberWireguardPagesSAgo => 'ثانیه پیش';

  @override
  String get emberWireguardPagesSaveUrl => 'ذخیرهٔ URL';

  @override
  String get emberWireguardPagesScanCloudflareWarpEndpoints =>
      'نقاط پایانی WARP کلودفلر را با دست‌دهی خود این پیکربندی اسکن کنید.';

  @override
  String get emberWireguardPagesScanQr => 'اسکن QR';

  @override
  String get emberWireguardPagesSelectAWireguardConfig =>
      'ابتدا یک پیکربندی WireGuard انتخاب کنید، سپس برای سریع‌ترین نقطهٔ پایانی‌اش اسکن کنید.';

  @override
  String get emberWireguardPagesSessionsForwardThroughThis =>
      'نشست‌ها از طریق این سرور فوروارد می‌شوند.';

  @override
  String get emberWireguardPagesThatFileIsNot =>
      'آن فایل یک پیکربندی معتبر WireGuard نیست';

  @override
  String get emberWireguardPagesThatFileIsToo =>
      'آن فایل برای واردات خیلی بزرگ است (حداکثر 4 MB)';

  @override
  String get emberWireguardPagesThatTextIsNot =>
      'آن متن یک پیکربندی WireGuard نیست — بخش [Interface] ندارد';

  @override
  String get emberWireguardPagesTheUrlMustStart =>
      'URL باید با ws:// یا wss:// شروع شود — چیزی ذخیره نشد.';

  @override
  String get emberWireguardPagesTheUrlMustStart2 =>
      'URL باید با ws:// یا wss:// شروع شود.';

  @override
  String get emberWireguardPagesThisRemovesTheConfig =>
      'این کار پیکربندی و مجموع ترافیک ذخیره‌شده‌اش را حذف می‌کند. اگر متصل باشد، ابتدا قطع می‌شود.';

  @override
  String get emberWireguardPagesTrafficIsFlowing => 'ترافیک در جریان است';

  @override
  String get emberWireguardPagesTunnelIsUpBut =>
      'تونل برقرار است، اما همتا هنوز پاسخ نداده است — ترافیکی عبور نکرده و خروجی تأییدنشده است.';

  @override
  String emberWireguardPagesTunnelUp(String displayName) {
    return 'تونل برقرار: $displayName';
  }

  @override
  String get emberWireguardPagesWireguard => 'WireGuard';

  @override
  String emberWireguardPagesWireguardConfigInThe(
    String latDigits,
    String value,
  ) {
    return '$latDigits پیکربندی WireGuard$value در فروشگاه';
  }

  @override
  String emberWireguardPagesWireguardConfigPickOne(
    String latDigits,
    String value,
  ) {
    return '$latDigits پیکربندی WireGuard$value — یکی را در پنل پیکربندی‌ها انتخاب کنید.';
  }

  @override
  String get emberWireguardPagesWireguardConfigurations =>
      'پیکربندی‌های WireGuard';

  @override
  String get emberWireguardPagesWireguardOverWebsocket =>
      'WireGuard روی WebSocket';

  @override
  String get emberWireguardPagesWireguardRidesTheV2ray =>
      'WireGuard روی هستهٔ موتور V2Ray به‌عنوان یک خروجی سوار می‌شود — همان تونل، آمار و مسیریابی همهٔ پیکربندی‌های دیگر. پیکربندی با چند همتا آن‌ها را به ترتیب امتحان می‌کند تا یکی ترافیک عبور دهد (جایگزینی همتا). پیکربندی با پارامترهای AmneziaWG به‌جای آن روی موتور AmneziaWG امبر اجرا می‌شود و مبهم‌سازی واقعاً اعمال می‌شود؛ همتایی که تونل مبهم‌سازی‌شده به آن نرسد به WireGuard ساده برمی‌گردد.';

  @override
  String get emberWireguardPagesWstunnelServerUrl => 'URL سرور wstunnel';

  @override
  String get emberWireguardPagesYourOwnConfigsNo =>
      'پیکربندی‌های خودتان، بدون حساب';

  @override
  String get emberMozillaBootstrapOff => 'خاموش';

  @override
  String get emberMozillaBootstrapDirect => 'مستقیم';

  @override
  String get emberPsiphonPagesAutoFrontedAndPlain =>
      'خودکار — پله‌های جبهه‌دار و ساده یکی‌درمیان';

  @override
  String get emberPsiphonPagesBridgesOnlyNoPlain =>
      'فقط پل‌ها — بدون پلهٔ مستقیم ساده';

  @override
  String get emberPsiphonPagesNoBridgesDirectAnd =>
      'بدون پل — فقط مستقیم و رله‌شده';

  @override
  String get emberWireguardPagesImportNoteAwg =>
      ' — پارامترهای AmneziaWG یافت شد: با مبهم‌سازی AmneziaWG اجرا می‌شود (اگر تونل مبهم‌سازی‌شده به سرور نرسد به WireGuard ساده برمی‌گردد)';

  @override
  String get emberWireguardPagesImportNoteJ =>
      ' — توجه: پارامترهای J1 تا J3 توسط این موتور پشتیبانی نمی‌شوند و نادیده گرفته می‌شوند';

  @override
  String emberWireguardPagesImportNoteFamily(String familyNote) {
    return ' — توجه: $familyNote';
  }

  @override
  String emberLanternServersLine(String latDigits, String mode) {
    return '$latDigits سرور · $mode';
  }

  @override
  String get emberLanternModePrivate => 'خصوصی';

  @override
  String get emberLanternModeAutomatic => 'خودکار';

  @override
  String get emberLanternModePinned => 'سنجاق‌شده';

  @override
  String get emberOpenvpnPagesNoCleanStop => ' (توقف تمیز نبود)';

  @override
  String get emberPsiphonPagesAStation => 'یک ایستگاه';

  @override
  String get emberAccountsAddAnyway => 'به‌هرحال اضافه کن';

  @override
  String get emberAccountsUnencryptedSubscription => 'اشتراک رمزگذاری‌نشده';

  @override
  String get emberBatteryReportLoading => 'در حال بارگذاری…';

  @override
  String get emberEmergencyTryWarp => 'WARP را امتحان کن';

  @override
  String emberFastestPruneSheetAndMore(String keptNames, String latDigits) {
    return '$keptNames · و $latDigits دیگر';
  }

  @override
  String emberFastestPruneSheetConfigs(String scopeName, String latDigits) {
    return '$scopeName · $latDigits پیکربندی';
  }

  @override
  String emberFastestPruneSheetConfigs2(String latDigits) {
    return '$latDigits پیکربندی';
  }

  @override
  String emberFastestPruneSheetIsTheActiveConfig(
    String value,
    String latDigits,
  ) {
    return '«$value» پیکربندی فعال است — می‌ماند حتی با این‌که بیرون از سریع‌ترین $latDigits است.';
  }

  @override
  String get emberFastestPruneSheetKeepOnlyTheFastest =>
      'فقط سریع‌ترین‌ها بمانند';

  @override
  String get emberFastestPruneSheetNoTestResultsYet =>
      'هنوز نتیجهٔ آزمونی در این دامنه نیست — ابتدا آزمون همه را اجرا کنید تا هر پیکربندی سنجیده شود. هرس بدون نتیجه پیکربندی‌ها را کورکورانه حذف می‌کند.';

  @override
  String emberFastestPruneSheetOfThemNeverTested(String latDigits) {
    return '$latDigits از آن‌ها هرگز آزموده نشده‌اند';
  }

  @override
  String emberFastestPruneSheetOnlyConfigsInThis(
    String latDigits,
    String latDigits2,
  ) {
    return 'فقط $latDigits پیکربندی در این دامنه — هم‌اکنون در سریع‌ترین $latDigits2 هستند.';
  }

  @override
  String emberFastestPruneSheetOnlyOfConfigsHave(
    String latDigits,
    String latDigits2,
    String latDigits3,
  ) {
    return 'فقط $latDigits از $latDigits2 پیکربندی نتیجهٔ آزمون دارند — سریع‌ترین $latDigits3 را نمی‌توان فقط از آن انتخاب کرد. ابتدا آزمون همه را اجرا کنید تا بقیه سنجیده شوند.';
  }

  @override
  String emberFastestPruneSheetOnlyTestedConfigsCan(String latDigits) {
    return 'فقط $latDigits پیکربندی آزموده‌شده می‌توانند بمانند — بقیه در کشورهای حذف‌شده خارج می‌شوند، پس چیزی برای هرس نیست.';
  }

  @override
  String emberFastestPruneSheetRemove(String latDigits) {
    return 'حذف $latDigits';
  }

  @override
  String get emberFastestPruneSheetRunTestAll => 'اجرای آزمون همه';

  @override
  String emberFastestPruneSheetThisDeletesTheRemoved(String value) {
    return 'این کار پروفایل‌های حذف‌شده را از این دستگاه حذف می‌کند و برگشت‌ناپذیر است.$value';
  }

  @override
  String get emberLeakTestPageCannotBeMeasuredFrom =>
      'از برنامه قابل اندازه‌گیری نیست: فقط ریزولور می‌داند از کجا پاسخ می‌دهد. آنچه برنامه کنترل می‌کند این است که کدام ریزولور استفاده شود (بالا).';

  @override
  String emberLeakTestPageCheckWhetherThisResolver(String dnsEndpoint) {
    return '$dnsEndpoint — بررسی کنید آیا این ریزولور از طریق تونل رسیده می‌شود.';
  }

  @override
  String get emberLeakTestPageCouldNotBeRead =>
      'هنوز برای این موتور خوانده نشد — چند ثانیه به نشست بدهید.';

  @override
  String get emberLeakTestPageDnsCountryVsExit =>
      'کشور DNS در برابر کشور خروجی';

  @override
  String get emberLeakTestPageEncryptCopy => 'رمزگذاری و کپی';

  @override
  String get emberLeakTestPageEncryptDiagnostics => 'رمزگذاری عیب‌یابی';

  @override
  String get emberLeakTestPageEncryptedDiagnosticsCopiedThe =>
      'عیب‌یابی رمزگذاری‌شده کپی شد — گذرواژه تنها راه بازگشت است؛ Ember آن را نگه نمی‌دارد.';

  @override
  String get emberLeakTestPageExitCountry => 'کشور خروجی';

  @override
  String get emberLeakTestPageExitIp => 'IP خروجی';

  @override
  String get emberLeakTestPageExportEncrypted => 'خروجی رمزگذاری‌شده';

  @override
  String get emberLeakTestPageExportLog => 'خروجی گزارش';

  @override
  String get emberLeakTestPageLiveJournal => 'ژورنال زنده';

  @override
  String get emberLeakTestPageNotReadYet => 'هنوز خوانده نشده است.';

  @override
  String get emberLeakTestPageNothingIsConnectedConnect =>
      'چیزی متصل نیست — ابتدا متصل شوید، سپس آزمون را اجرا کنید.';

  @override
  String get emberLeakTestPageRepeatThePassword => 'گذرواژه را تکرار کنید';

  @override
  String get emberLeakTestPageRunAgain => 'اجرای دوباره';

  @override
  String get emberLeakTestPageRunAllChecks => 'اجرای همهٔ بررسی‌ها';

  @override
  String emberLeakTestPageTheAddressTheInternet(String exitIp) {
    return '$exitIp — نشانی‌ای که اینترنت می‌بیند. Ember خوانش پیش از VPN از نشانی واقعی شما ندارد تا با آن مقایسه کند، پس این ردیف نمی‌تواند ثابت کند تونل شما را حمل می‌کند.';
  }

  @override
  String get emberLeakTestPageTheInAppWebrtc =>
      'کاوش WebRTC داخلی هیچ کاندیدای هاست ICEای جمع نکرد — WebRTC هم‌اکنون از داخل برنامه هیچ نشانی محلی‌ای آشکار نمی‌کند.';

  @override
  String emberLeakTestPageTheInAppWebrtc2(String length, String value) {
    return 'کاوش WebRTC داخلی $length کاندیدای هاست ICE دید: $value. نشانی خود رابط تونل اینجا انتظار می‌رود؛ یک نشانی از LAN خانه یا دفتر شما در این فهرست همان چیزی است که یک نشت WebRTC برای صفحه‌ای که می‌پرسد به نظر می‌رسد.';
  }

  @override
  String get emberLeakTestPageThePasswordsDoNot => 'گذرواژه‌ها تطابق نمی‌کنند.';

  @override
  String get emberLeakTestPageThisEngineManagesIts =>
      'این موتور DNS خودش را مدیریت می‌کند؛ برنامه نمی‌تواند ببیند کدام ریزولور پاسخ می‌دهد.';

  @override
  String emberLeakTestPageThisSessionIsConfigured(String dnsEndpoint) {
    return '$dnsEndpoint — این نشست پیکربندی شده تا از طریق تونل، رمزگذاری‌شده، به ریزولورش برسد. این پیکربندی است؛ برنامه نمی‌تواند خود پرس‌وجوها را تماشا کند.';
  }

  @override
  String get emberLeakTestPageUseAtLeast8 => 'دست‌کم از 8 نویسه استفاده کنید.';

  @override
  String get emberLeakTestPageWebrtcInAppProbe => 'WebRTC (کاوش داخلی)';

  @override
  String get emberLeakTestPageWebrtcLivesInBrowsers =>
      'WebRTC در مرورگرها و برنامه‌های تماس زندگی می‌کند، نه در تونل — برنامه نمی‌تواند آن را بسنجد. هنگام اتصال، یک صفحهٔ آزمون نشت مرورگر نشان می‌دهد WebRTC چه آشکار می‌کند؛ با VPN برقرار باید IP خروجی را نشان دهد، نه مال واقعی شما را.';

  @override
  String get emberLeakTestPageWhatTheOutsideWorld =>
      'آنچه دنیای بیرون وقتی متصل‌اید می‌بیند — و آنچه هیچ برنامه‌ای نمی‌تواند از خود گوشی بسنجد.';

  @override
  String get emberLicensesPageCcBySa4 => 'CC BY-SA 4.0';

  @override
  String get emberLicensesPageDnsttClient => 'مشتری dnstt';

  @override
  String get emberLicensesPageEmberwarpCore => 'هستهٔ EmberWarp';

  @override
  String get emberLicensesPageGeoipDataNotice => 'اطلاعیهٔ دادهٔ GeoIP';

  @override
  String get emberLicensesPageGnuAfferoGeneralPublic =>
      'GNU Affero General Public License 3.0';

  @override
  String get emberLicensesPageGnuAgpl30 => 'GNU AGPL-3.0';

  @override
  String get emberLicensesPageGnuGpl30 => 'GNU GPL-3.0';

  @override
  String get emberLicensesPageGnuGpl302 => 'GNU GPL-3.0-or-later';

  @override
  String get emberLicensesPageMitLicense => 'مجوز MIT';

  @override
  String get emberLicensesPageMozillaPublicLicense2 =>
      'Mozilla Public License 2.0';

  @override
  String get emberLicensesPageOfflineCountryDataV2fly =>
      'دادهٔ آفلاین کشور (v2fly/geoip)';

  @override
  String get emberLicensesPageOpenvpn3Core => 'هستهٔ OpenVPN3';

  @override
  String get emberLicensesPagePsiphonCore => 'هستهٔ Psiphon';

  @override
  String get emberLicensesPagePublicDomainCc0 => 'Public domain (CC0)';

  @override
  String get emberLicensesPageReadTheAgpl3 => 'خواندن متن AGPL-3.0';

  @override
  String get emberLicensesPageReadTheCcBy => 'خواندن متن CC BY-SA 4.0';

  @override
  String get emberLicensesPageReadTheDataNotice => 'خواندن اطلاعیهٔ داده';

  @override
  String get emberLicensesPageReadTheGpl3 => 'خواندن متن GPL-3.0';

  @override
  String get emberLicensesPageReadTheMitText => 'خواندن متن MIT';

  @override
  String get emberLicensesPageShirokhorshidBootstrap =>
      'راه‌اندازی Shirokhorshid';

  @override
  String get emberLicensesPageSourceErebeWstunnel => 'منبع: erebe/wstunnel';

  @override
  String get emberLicensesPageSourceMatinsenpaiSenpaiscanner =>
      'منبع: matinsenpai/senpaiscanner';

  @override
  String get emberLicensesPageSourceMygodDnstt => 'منبع: Mygod/dnstt';

  @override
  String get emberLicensesPageSourceOpenvpnOpenvpn3 => 'منبع: OpenVPN/openvpn3';

  @override
  String get emberLicensesPageSourcePatternihaAether =>
      'منبع: patterniha/Aether';

  @override
  String get emberLicensesPageSourcePsiphonLabsPsiphon =>
      'منبع: Psiphon-Labs/psiphon-tunnel-core';

  @override
  String get emberLicensesPageSourceShirokhorshidShirokhorshidAndroid =>
      'منبع: shirokhorshid/shirokhorshid-android';

  @override
  String get emberLicensesPageSourceV2flyGeoip => 'منبع: v2fly/geoip';

  @override
  String get emberLicensesPageSourceWgtunnelAndroid => 'منبع: wgtunnel/android';

  @override
  String get emberLicensesPageSourceWgtunnelCore => 'منبع: wgtunnel/core';

  @override
  String get emberLicensesPageSourceXtlsXrayCore => 'منبع: XTLS/Xray-core';

  @override
  String get emberLicensesPageTheAmneziawgEngineThe =>
      'موتور AmneziaWG: بک‌اند تونل، پل JNI اندروید آن و تجزیه‌گر پیکربندی‌اش، از پروژهٔ WG Tunnel توسط Zane Schepke و مشارکت‌کنندگان. کتابخانهٔ تونل آن روی amneziawg-go توسط تیم Amnezia VPN ساخته شده است (مجوز MIT)، تجزیه‌گر پیکربندی‌اش یک پیاده‌سازی Curve25519 را جاسازی می‌کند (مجوز Apache 2.0)، و بک‌اند به hev-socks5-tunnel پیوند می‌خورد، Copyright (c) hev و مشارکت‌کنندگان (مجوز MIT)، طبق فایل NOTICE هسته.';

  @override
  String get emberLicensesPageTheDnsttUnderlayu2019sTunnel =>
      'مشتری تونل لایهٔ زیرین DNSTT، توسط David Fifield و مشارکت‌کنندگان — انتقال تونل DNS برای زنجیرهٔ V2Ray.';

  @override
  String get emberLicensesPageTheLicenseTextCould => 'متن مجوز بارگذاری نشد.';

  @override
  String get emberLicensesPageTheNoticeTextCould => 'متن اطلاعیه بارگذاری نشد.';

  @override
  String get emberLicensesPageTheOfflineCountryTables =>
      'جدول‌های آفلاین کشور که برنامه وقتی یک جستجوی خروجی نمی‌تواند کشوری را نام ببرد مشورت می‌کند: اقتباس‌شده از نسخهٔ v2fly/geoip 202610050438 — بازه‌های کشور به بازه‌های IP مرتب و ادغام‌شده تبدیل شده‌اند، با گروه‌های خصوصی، آزمایشی و نامشخص حذف‌شده. پروژهٔ v2fly همچنین دادهٔ رایگان مکان‌یابی IP توسط DB-IP را اعتبار می‌دهد (CC BY 4.0).';

  @override
  String get emberLicensesPageTheOpenvpnEngineS =>
      'هستهٔ پروتکل موتور OpenVPN.';

  @override
  String get emberLicensesPageTheOptionalShiroBootstrap =>
      'راه‌اندازی اختیاری Shiro در تنظیمات Psiphon: راه‌اندازی شریک عمومی از پروژهٔ Shirokhorshid (Shirokhorshid/MehrON) — مجموعه هویت، فهرست سرور جاسازی‌شده و بازنویسی‌های جبهه‌سازی، فقط وقتی کلید روشن است استفاده می‌شود.';

  @override
  String get emberLicensesPageThePsiphonEngineu2019sTunnel =>
      'هستهٔ تونل موتور Psiphon (psiphon-tunnel-core، توسط Psiphon Inc. و مشارکت‌کنندگان)، از طریق کتابخانهٔ میزبان اندروید آن اجرا می‌شود.';

  @override
  String get emberLicensesPageTheSenpaiEndpointScanner =>
      'اسکنر نقطهٔ پایانی Senpai در آزمایشگاه DPI، توسط matinsenpai و مشارکت‌کنندگان — باینری بدون تغییر از نسخهٔ LML ارسال می‌شود، تحت مجوز MIT.';

  @override
  String get emberLicensesPageTheV2rayEngineWith =>
      'موتور V2Ray، با پچ‌های dialMode / Finalmask / +one از فورک patterniha از XTLS/Xray-core.';

  @override
  String get emberLicensesPageTheWarpEngineIs =>
      'موتور WARP از مشتری Aether توسط patterniha ساخته شده است (منبع در کامیت d58f9d5)، با نامی تازه چنان‌که سیاست علامت تجاری آن می‌خواهد. تحت AGPL، منبع متناظر کامل در پیوند زیر در دسترس است و متن کامل مجوز با برنامه ارسال می‌شود.';

  @override
  String get emberLicensesPageTheWireguardOverWebsocket =>
      'فورواردکنندهٔ WireGuard روی WebSocket، توسط erebe و مشارکت‌کنندگان.';

  @override
  String get emberLicensesPageWgTunnelBackend => 'بک‌اند WG Tunnel';

  @override
  String get emberLicensesPageWstunnelClient => 'مشتری wstunnel';

  @override
  String get emberLicensesPageXrayCorePatched => 'هستهٔ Xray (پچ‌شده)';

  @override
  String get emberPairingAllCodesReceivedEnter =>
      'همهٔ کدها دریافت شدند — گذرواژه را وارد کنید.';

  @override
  String get emberPairingClearedPointTheCamera =>
      'پاک شد — دوربین را به کدهای انتقال نشانه بگیرید.';

  @override
  String emberPairingCodeOfScanThem(String value, String length) {
    return 'کد $value از $length — آن‌ها را به هر ترتیبی روی دستگاه دیگر اسکن کنید.';
  }

  @override
  String get emberPairingCreateTransferCodes => 'ساختن کدهای انتقال';

  @override
  String get emberPairingFromGallery => 'از گالری';

  @override
  String emberPairingGotOfCodes(String received, String total) {
    return '$received از $total کد گرفته شد…';
  }

  @override
  String get emberPairingNoTransferCodeFound =>
      'کد انتقالی در آن تصویر یافت نشد.';

  @override
  String get emberPairingPointTheCameraAt =>
      'دوربین را به کدهای انتقال نشانه بگیرید.';

  @override
  String get emberPairingSendToAnotherDevice => 'فرستادن به دستگاه دیگر';

  @override
  String get emberPairingStartOver => 'از نو شروع';

  @override
  String emberPairingThatCodeBelongsTo(String received, String total) {
    return 'آن کد متعلق به یک انتقال دیگر است ($received از $total اینجا جمع شده). از نو شروع کنید تا آن یکی را به‌جایش دریافت کنید';
  }

  @override
  String get emberPairingThatPayloadIsNot => 'آن محموله یک پشتیبان Ember نیست.';

  @override
  String get emberPairingTheSavedDataCould =>
      'دادهٔ ذخیره‌شده خوانده نشد، پس چیزی برای فرستادن نیست.';

  @override
  String get emberPairingTransferPassword => 'گذرواژهٔ انتقال';

  @override
  String emberPairingTransferredConfigsSubscriptions(
    String profiles,
    String subscriptions,
    String value,
    String value2,
    String value3,
  ) {
    return 'منتقل شد: $profiles پیکربندی، $subscriptions اشتراک$value$value2$value3';
  }

  @override
  String get emberPairingUseAPasswordOf =>
      'از گذرواژه‌ای با دست‌کم 4 نویسه استفاده کنید.';

  @override
  String get emberPairingWrongPasswordOrThe =>
      'گذرواژهٔ اشتباه، یا کدها آسیب دیده‌اند.';

  @override
  String get emberPairingYourConfigsAndSubscriptions =>
      'پیکربندی‌ها و اشتراک‌های شما با گذرواژه‌ای که فقط شما می‌دانید مهر شده‌اند — کدهای QR به‌تنهایی چیزی آشکار نمی‌کنند. روی دستگاه دیگر: تنظیمات ← بازیابی ← دریافت از دستگاه دیگر.';

  @override
  String get emberQrPagesCouldNotImportThat => 'آن متن وارد نشد.';

  @override
  String get emberQrPagesCouldNotReadThat => 'آن فایل خوانده نشد.';

  @override
  String get emberQrPagesImportFromAFile => 'وارد کردن از یک فایل';

  @override
  String get emberQrPagesNoQrCodeFound => 'کد QRای در آن تصویر یافت نشد';

  @override
  String get emberQrPagesNoteThisLinkWas =>
      'توجه: این پیوند از انقضایش گذشته بود — به‌هرحال وارد شد (انقضا توصیه‌ای است).';

  @override
  String get emberQrPagesPointTheCameraAt =>
      'دوربین را به یک کد QR نشانه بگیرید — یک پیوند پیکربندی یا یک URL اشتراک.';

  @override
  String get emberQrPagesScanWithEmberOn =>
      'با Ember روی دستگاه دیگر اسکن کنید تا این اشتراک آنجا اضافه شود.';

  @override
  String emberQrPagesSubscriptionAddedConfig(
    String name,
    String configs,
    String value,
  ) {
    return 'اشتراک «$name» اضافه شد ($configs پیکربندی$value)';
  }

  @override
  String get emberQrPagesThatPasswordDidNot =>
      'آن گذرواژه پیوند محافظت‌شده را باز نکرد.';

  @override
  String get emberQrPagesThisShareLinkIs =>
      'این پیوند اشتراک با یک گذرواژه محافظت شده است.';

  @override
  String get emberQrPagesThisSubscriptionAddressUses =>
      'این نشانی اشتراک از http ساده استفاده می‌کند، نه https. خود نشانی یک کلید خصوصی است و هر کسی در مسیر شبکه می‌تواند آن و پیکربندی‌هایی را که برمی‌گرداند بخواند یا جایگزین کند. فقط اگر به این شبکه اعتماد دارید اضافه کنید.';

  @override
  String get emberQrPagesTorchOff => 'چراغ خاموش';

  @override
  String get emberQrPagesTorchOn => 'چراغ روشن';

  @override
  String get emberQrPagesUnlock => 'باز کردن';

  @override
  String get emberRecycleBinPageDeletePermanently => 'برای همیشه حذف شود؟';

  @override
  String get emberRecycleBinPageDeletePermanently2 => 'حذف برای همیشه';

  @override
  String emberRecycleBinPageDeletedConfig(String latDigits, String value) {
    return '$latDigits پیکربندی حذف‌شده$value';
  }

  @override
  String get emberRecycleBinPageNothingHereConfigsYou =>
      'چیزی اینجا نیست. پیکربندی‌هایی که از یک اشتراک حذف می‌کنید اینجا منتظر می‌مانند تا بازیابی یا برای همیشه حذفشان کنید.';

  @override
  String get emberRecycleBinPageRecentlyDeleted => 'اخیراً حذف‌شده‌ها';

  @override
  String get emberRecycleBinPageRestore => 'بازیابی';

  @override
  String get emberRecycleBinPageRestoringAConfigBrings =>
      'بازیابی یک پیکربندی آن را مستقیم برمی‌گرداند. ورودی‌های حذف‌شده پیش از این ساخت دفعهٔ بعدی که اشتراکشان تازه شود برمی‌گردند.';

  @override
  String emberRecycleBinPageWillLeaveThisList(String label, String name) {
    return '$label برای همیشه از این فهرست می‌رود. همچنان حذف‌شده می‌ماند — یک تازه‌سازی $name آن را برنمی‌گرداند — اما هرگز نمی‌تواند از اینجا بازیابی شود.';
  }

  @override
  String get emberRuleBuilderPageSave => 'ذخیره';

  @override
  String get emberSmartGroupsPageASmartGroupGathers =>
      'یک گروه هوشمند پیکربندی‌هایی را که یک قاعده تطابق می‌کند در یک بخش از فهرست پیکربندی جمع می‌کند. یک پیکربندی اشتراکش را هم نگه می‌دارد — گروه یک خانهٔ دوم است، نه یک جابه‌جایی.';

  @override
  String emberSmartGroupsPageConfig(String _memberCount, String _memberCount2) {
    return '$_memberCount پیکربندی$_memberCount2';
  }

  @override
  String get emberSmartGroupsPageGroupNameOptional => 'نام گروه (اختیاری)';

  @override
  String get emberSmartGroupsPageNoRulesYetAdd =>
      'هنوز قاعده‌ای نیست. یکی اضافه کنید — مثلاً همهٔ پیکربندی‌های VLESS، یا هر پیکربندی زیر 150 میلی‌ثانیه.';

  @override
  String get emberSmartGroupsPageProtocolVlessVmessTrojan =>
      'پروتکل (vless, vmess, trojan, …)';

  @override
  String get emberSmartGroupsPageTextToMatch => 'متن برای تطابق';

  @override
  String get emberSniSpoofPageAddARule => 'افزودن یک قاعده';

  @override
  String get emberSniSpoofPageDeleteRule => 'حذف قاعده';

  @override
  String get emberSniSpoofPageEditRule => 'ویرایش قاعده';

  @override
  String get emberTrafficHistoryPage24Hours => '24 ساعت';

  @override
  String get emberTrafficHistoryPage7Days => '7 روز';

  @override
  String get emberTrafficHistoryPageDeletedConfig => 'پیکربندی حذف‌شده';

  @override
  String emberTrafficHistoryPageInTheLast(String formatBytes, String label) {
    return '$formatBytes در $label اخیر';
  }

  @override
  String get emberTrafficHistoryPageNothingRecordedYetTraffic =>
      'هنوز چیزی ثبت نشده است. ترافیک وقتی کلید تاریخچهٔ ترافیک روشن است و یک نشست داده جابه‌جا می‌کند ثبت می‌شود؛ نشست‌های قدیمی‌تر هرگز ثبت نشدند.';

  @override
  String emberTrafficHistoryPageUpDown(
    String formatBytes,
    String formatBytes2,
  ) {
    return 'آپلود $formatBytes · دانلود $formatBytes2';
  }

  @override
  String get emberXrayLogsPageAppliesOnTheNext => 'در اتصال بعدی اعمال می‌شود.';

  @override
  String get emberXrayLogsPageClearAllCoreLogs =>
      'همهٔ گزارش‌های هسته پاک شوند؟ این کار برگشت‌ناپذیر است.';

  @override
  String get emberXrayLogsPageCoreLogLevel => 'سطح گزارش هسته';

  @override
  String get emberXrayLogsPageDraftRule => 'پیش‌نویس قاعده';

  @override
  String get emberXrayLogsPageEmberDiagnosticsBundle => 'بستهٔ عیب‌یابی امبر';

  @override
  String get emberXrayLogsPageNoLogsYet => 'هنوز گزارشی نیست';

  @override
  String get emberXrayLogsPageNoTargetFoundIn => 'هدفی در آن خط یافت نشد.';

  @override
  String get emberXrayLogsPagePasteALogLine => 'یک خط گزارش بچسبانید';

  @override
  String get emberXrayLogsPageRuleFromLogLine => 'قاعده از خط گزارش';

  @override
  String get emberXrayLogsPageRuleSavedVisualRules =>
      'قاعده ذخیره شد. قواعد دیداری خاموش‌اند — در تنظیمات فعالشان کنید تا اعمال شود.';

  @override
  String get emberXrayLogsPageScrollLongLinesSideways =>
      'خطوط طولانی را افقی اسکرول کن';

  @override
  String get emberXrayLogsPageTheLogsCouldNot =>
      'گزارش‌ها خوانده نشدند. تازه‌سازی را امتحان کنید.';

  @override
  String get emberXrayLogsPageWrapLines => 'شکستن خطوط';

  @override
  String get emberDpiLabPageChooseAConfig => 'یک پیکربندی انتخاب کنید';

  @override
  String get emberDpiLabPageTheRunWasStopped =>
      'اجرا پیش از اولین آزمون متوقف شد.';

  @override
  String get emberDpiLabPageTheRunDidNot =>
      'اجرا شروع نشد — شاید آزمایشگاه خاموش است، یا اجرای دیگری از آزمایشگاه هنوز در حال پایان است.';

  @override
  String get emberDpiLabPageTheLabRunCould =>
      'اجرای آزمایشگاه نتوانست تمام شود.';

  @override
  String get emberDpiLabPageTheWinnerCouldNot => 'برنده ذخیره نشد.';

  @override
  String get emberDpiLabPageNothingWasRememberedThe =>
      'چیزی به یاد سپرده نشد — برد برای این شبکه ثبت نشد.';

  @override
  String get emberDpiLabPageThatPickCouldNot => 'آن انتخاب ذخیره نشد.';

  @override
  String get emberDpiLabPageNothingWasFiledThe =>
      'چیزی ثبت نشد — انتخاب برای این شبکه ثبت نشد.';

  @override
  String get emberDpiLabPageThatConfigIsNo =>
      'آن پیکربندی دیگر در فهرست شما نیست — پیکربندی دیگری برای اتصال انتخاب کنید.';

  @override
  String get emberDpiLabPageAConnectionIsAlready =>
      'یک اتصال هم‌اکنون در جریان است.';

  @override
  String get emberDpiLabPageASessionIsPaused =>
      'یک نشست متوقف است — ابتدا آن را ازسر بگیرید یا قطع کنید، سپس متصل شوید.';

  @override
  String get emberDpiLabPageAlreadyConnectedToThis =>
      'هم‌اکنون به این پیکربندی متصل‌اید — راهبرد به‌یادسپرده از اتصال بعدی اعمال می‌شود.';

  @override
  String get emberDpiLabPageAnotherEngineSessionIs =>
      'یک نشست موتور دیگر زنده است — ابتدا آن را قطع کنید، سپس متصل شوید.';

  @override
  String emberDpiLabPageConnectFailed(String value) {
    return 'اتصال ناموفق بود: $value';
  }

  @override
  String get emberDpiLabPageTheConnectionWasCancelled => 'اتصال لغو شد.';

  @override
  String get emberDpiLabPageJustNow => 'همین حالا';

  @override
  String emberDpiLabPageMinAgo(String value) {
    return '$value دقیقه پیش';
  }

  @override
  String emberDpiLabPageHAgo(String value) {
    return '$value ساعت پیش';
  }

  @override
  String emberDpiLabPageDAgo(String value) {
    return '$value روز پیش';
  }

  @override
  String get emberDpiLabPageStrategyLab => '‹ آزمایشگاه راهبرد';

  @override
  String get emberDpiLabPageTestResultsForThe =>
      'نتایج آزمون برای پیکربندی انتخاب‌شده';

  @override
  String emberDpiLabPageTarget(String label, String address, String latDigits) {
    return 'هدف · $label · $address:$latDigits';
  }

  @override
  String get emberDpiLabPageAboutTheLab => 'دربارهٔ آزمایشگاه';

  @override
  String get emberDpiLabPageClose => 'بستن';

  @override
  String emberDpiLabPageNetwork(String dpiLabNetworkLabel) {
    return 'شبکه: $dpiLabNetworkLabel';
  }

  @override
  String get emberDpiLabPageASessionIsLive =>
      'یک نشست زنده است — کشف از هسته‌های آزمایشی یکبارمصرف استفاده می‌کند و هرگز به آن دست نمی‌زند.';

  @override
  String get emberDpiLabPageABulkDelayTest =>
      'یک آزمون تأخیر گروهی در حال اجراست — آزمون‌های آزمایشگاه پشت آن صف می‌بندند و ممکن است بیشتر طول بکشند.';

  @override
  String get emberDpiLabPageConfigToTest => 'پیکربندی برای آزمون';

  @override
  String get emberDpiLabPageNoConfigTheLab =>
      'هیچ پیکربندی‌ای که آزمایشگاه بتواند بیازماید نیست. راهبردهایش لایهٔ TLS هستهٔ Xray را شکل می‌دهند: پیکربندی‌های WireGuard و Hysteria2 و QUIC لایهٔ اتصال خودشان را می‌سازند (QUIC از هسته حذف شده است)، و پیکربندی‌های موتور جانبی توسط موتورهای خودشان شماره‌گیری می‌شوند — هیچ‌کدام را نمی‌توان اینجا صادقانه شکل داد یا نمره داد.';

  @override
  String get emberDpiLabPageTestsRunOneAt =>
      'آزمون‌ها یکی‌یکی اجرا می‌شوند — توقف پس از پایان آزمون کنونی اثر می‌کند (تا ~15 ثانیه).';

  @override
  String get emberDpiLabPageThePreviousConfigIs =>
      'پیکربندی قبلی دیگر در دسترس نیست — دیگری انتخاب کنید.';

  @override
  String emberDpiLabPageConfigNotListedWireguard(
    String excluded,
    String value,
  ) {
    return '$excluded پیکربندی$value فهرست نشد: پیکربندی‌های WireGuard و Hysteria2 و QUIC و موتور جانبی، که آزمایشگاه نمی‌تواند شکل دهد.';
  }

  @override
  String get emberDpiLabPageRunDiscovery => 'اجرای کشف';

  @override
  String get emberDpiLabPageSelectAll => 'انتخاب همه';

  @override
  String get emberDpiLabPageSelectNone => 'انتخاب هیچ‌کدام';

  @override
  String get emberDpiLabPageTestOnlyThis => 'فقط همین را تست کنید';

  @override
  String get emberDpiLabPageSoloNoTrafficHeading =>
      'این استراتژی ترافیکی رد نکرد';

  @override
  String emberDpiLabPageSoloNoTrafficBody(String label) {
    return 'در این اجرا فقط $label تست شد — استراتژی‌های دیگر بررسی نشدند، پس این نتیجه چیزی دربارهٔ آن‌ها نمی‌گوید.';
  }

  @override
  String get emberDpiLabPageTickAtLeastOne =>
      'برای اجرا دست‌کم یک راهبرد در زیر را تیک بزنید.';

  @override
  String emberDpiLabPageTestsAllStrategiesBelow(String length) {
    return 'همهٔ $length راهبرد زیر را می‌آزماید.';
  }

  @override
  String emberDpiLabPageTestsOfStrategiesUnticked(
    String labTicked,
    String length,
  ) {
    return '$labTicked از $length راهبرد را می‌آزماید — تیک‌نخورده‌ها نتایج ذخیره‌شده‌شان را نگه می‌دارند.';
  }

  @override
  String get emberDpiLabPageStrategiesOnThisNetwork => 'راهبردها روی این شبکه';

  @override
  String get emberDpiLabPageTickTheStrategiesA =>
      'راهبردهایی را که یک اجرا می‌آزماید تیک بزنید. یک نتیجه برای این پیکربندی ذخیره می‌ماند تا راهبردش دوباره آزموده شود.';

  @override
  String get emberDpiLabPageTheZapretEngineRows =>
      'ردیف‌های «موتور Zapret» موتور واقعی desync زاپرت (ciadpi) را به‌عنوان یک پروکسی محلی اجرا می‌کنند. تکنیک‌های جعل بسته‌اش — جعل‌های بد-چکسام، هم‌پوشانی توالی، تزریق RST، تکه‌بندی IP و تقسیم QUIC — روی اندروید به روت نیاز دارند و گنجانده نشده‌اند.';

  @override
  String get emberDpiLabPageNoEvasionNeededHere => 'اینجا نیازی به گریز نیست';

  @override
  String emberDpiLabPageWhatWorksHere(String label) {
    return 'آنچه اینجا کار می‌کند: $label';
  }

  @override
  String emberDpiLabPageConfirmedWithAReal(
    String detail,
    String realMs,
    String value,
    String ms,
    String p0,
    String p1,
    String p2,
  ) {
    return '$detail با یک بررسی واقعی تأیید شد: YouTube از طریق تونل در $realMs میلی‌ثانیه بار شد$value. آزمون سریع در $ms میلی‌ثانیه پاسخ داد (کاوش‌ها $p0 / $p1 / $p2 میلی‌ثانیه) — آزمون سریع به‌تنهایی هرگز یک راهبرد را تأیید نمی‌کند.';
  }

  @override
  String emberDpiLabPageRememberedForConnectsOn(String filedLabel) {
    return 'برای $filedLabel به یاد سپرده شد — اتصال‌ها روی این شبکه اول آن را شماره‌گیری می‌کنند.';
  }

  @override
  String get emberDpiLabPageConnectNow => 'اکنون متصل شو';

  @override
  String get emberDpiLabPageRunStopped => 'اجرا متوقف شد';

  @override
  String get emberDpiLabPageNoStrategyCarriedTraffic =>
      'هیچ راهبردی ترافیک عبور نداد';

  @override
  String get emberDpiLabPageTheRunWasStopped2 =>
      'اجرا پیش از آزمودن همهٔ راهبردها متوقف شد، پس این حکم دربارهٔ آزموده‌نشده‌ها نیست. هیچ‌یک از آزموده‌شده‌ها پیش از توقف بررسی واقعی را نگذراندند.';

  @override
  String get emberDpiLabPageNothingTestedHerePassed =>
      'هیچ‌یک از آزموده‌شده‌ها اینجا بررسی واقعی روی این شبکه را نگذراند. راهبردی که پاسخ می‌دهد و سپس یخ می‌زند در بالا دقیقاً همان‌طور فهرست شده است — به‌عنوان برنده به یاد سپرده نمی‌شود. شاید سرور پایین است، یا این شبکه خود نشانی سرور را مسدود می‌کند که هیچ شکل دست‌دهی‌ای نمی‌تواند درست کند. راهبردی در بالا که پاسخ داده همچنان می‌تواند از ردیفش به‌عنوان انتخاب خودتان ثبت شود — به‌عنوان یک انتخاب ثبت می‌شود، نه یک برد.';

  @override
  String get emberDpiLabPageRememberedNetworks => 'شبکه‌های به‌یادسپرده';

  @override
  String get emberDpiLabPageForgetAll => 'فراموش کردن همه';

  @override
  String get emberDpiLabPageStrategyUpdates => 'به‌روزرسانی‌های راهبرد';

  @override
  String get emberDpiLabPageNoCommunityStrategiesInstalled =>
      'هنوز راهبرد اجتماعی‌ای نصب نشده است. راهبردهای تازه می‌توانند از فید اجتماعی بیایند — بدون نیاز به به‌روزرسانی برنامه — و به فهرست بالا بپیوندند.';

  @override
  String emberDpiLabPageCommunityStrategInstalledListed(
    String length,
    String value,
    String value2,
  ) {
    return '$length راهبرد اجتماعی$value نصب شد$value2. در بالا فهرست شده‌اند؛ فقط وقتی آزمایشگاه روشن است استفاده می‌شوند.';
  }

  @override
  String get emberDpiLabPageFindWorkingEndpointsOn =>
      'نقاط پایانی کارا روی این شبکه را با موتور SenPaiScanner بیابید (هستهٔ Xray خودش، کاوش‌های ضد-DPI، اسکن همسایه). نتایج برتر از طریق یک قالبی که انتخاب می‌کنید به‌عنوان پروفایل‌های معمولی وارد می‌شوند و پیش از نمایش به‌عنوان کارا با بررسی واقعی — YouTube از طریق تونل — دوباره بررسی می‌شوند.';

  @override
  String emberDpiLabPageWorksMs(String realMs) {
    return 'کار می‌کند · $realMs میلی‌ثانیه';
  }

  @override
  String get emberDpiLabPageFailedTheRealCheck =>
      'بررسی واقعی ناموفق بود — YouTube بار نشد';

  @override
  String get emberDpiLabPageAnsweredTheRealCheck =>
      'پاسخ داد — بررسی واقعی اجرا نشد';

  @override
  String get emberDpiLabPageAnswersThenTheSession =>
      'پاسخ می‌دهد، سپس نشست یخ می‌زند';

  @override
  String get emberDpiLabPageAnswersConfirmationCouldNot =>
      'پاسخ می‌دهد — تأیید اجرا نشد';

  @override
  String get emberDpiLabPageNotInThisRun => 'در این اجرا نیست';

  @override
  String emberDpiLabPageSaved(String ageLabel, String value) {
    return 'ذخیره شد $ageLabel$value';
  }

  @override
  String get emberDpiLabPageYourPick => 'انتخاب شما';

  @override
  String get emberDpiLabPageUseThis => 'استفاده از این';

  @override
  String get emberDpiLabPageSortedByPing =>
      'مرتب‌شده بر اساس پینگ — سریع‌ترین تأییدشده اول.';

  @override
  String get emberDpiLabPageDisabledWhileRunning =>
      'حین اجرای تست لب در دسترس نیست — اول تست را متوقف کن.';

  @override
  String emberDpiLabPageRealFailedStage(String stage) {
    return 'بررسی واقعی در مرحلهٔ $stage ناموفق بود — یوتیوب لود نشد';
  }

  @override
  String emberDpiLabPageQuickMs(String ms) {
    return 'تست سریع $ms میلی‌ثانیه';
  }

  @override
  String get emberDpiLabPageBlockedUseThis =>
      'این استراتژی اصلاً جواب نداده، چیزی برای استفاده نیست. دوباره تستش کن یا یکی را انتخاب کن که جواب داده.';

  @override
  String get emberDpiLabPageRealChecking =>
      'بررسی واقعی: در حال لود یوتیوب با این استراتژی…';

  @override
  String get emberDpiLabPageHeldForRealCheck =>
      'تست سریع را گذراند — منتظر بررسی واقعی';

  @override
  String get emberDpiLabPageRealCheckPhase =>
      'بررسی واقعی: هر استراتژی که قبول شده حالا یوتیوب را از هستهٔ تست خودش لود می‌کند. VPN دقیقاً همان‌طور که هست می‌ماند — هیچ‌چیز خودش وصل نمی‌شود.';

  @override
  String get emberSenpaiPageTheScannerIsNot => 'اسکنر در دسترس نیست.';

  @override
  String get emberSenpaiPageScanFirstThereIs =>
      'ابتدا اسکن کنید — چیزی برای آزمون سرعت نیست.';

  @override
  String get emberSenpaiPageTheScannerDidNot =>
      'اسکنر شروع نشد — وضعیتش را در زیر ببینید.';

  @override
  String emberSenpaiPageSenpai(String endpoint) {
    return 'سنپای $endpoint';
  }

  @override
  String get emberSenpaiPageNothingWasImportedThe =>
      'چیزی وارد نشد — پیوندهای تولیدشده تجزیه نشدند.';

  @override
  String emberSenpaiPageImportedProfileNowRunning(String added, String value) {
    return '$added پروفایل$value وارد شد — اکنون بررسی واقعی روی آن‌ها در حال اجراست…';
  }

  @override
  String emberSenpaiPageImportedProfileEmberReal(
    String length,
    String value,
    String working,
    String value2,
    String value3,
  ) {
    return '$length پروفایل$value وارد شد: Ember با بررسی واقعی: $working کارا$value2$value3. با اتصال‌های آزمایشی واقعی از طریق تونل بررسی شد.';
  }

  @override
  String get emberSenpaiPageOffByDefaultWhen =>
      'به‌صورت پیش‌فرض خاموش. وقتی روشن است، موتور SenPaiScanner این شبکه را برای نقاط پایانی پاسخ‌دهنده اسکن می‌کند (منابع IP عمومی، اسکن همسایه، کاوش‌های ضد-DPI با هستهٔ Xray خودش). یک اسکن طولانی با برنامه زندگی می‌کند: اگر برنامه وسط اسکن کشته شود، وضعیت ذخیره‌شدهٔ اسکن آن را اینجا قابل ادامه می‌کند — هرگز بی‌صدا نمی‌میرد.';

  @override
  String get emberSenpaiPageScan => 'اسکن';

  @override
  String get emberSenpaiPageCandidatesToTry => 'کاندیداها برای تلاش';

  @override
  String get emberSenpaiPageTimeoutSeconds => 'مهلت (ثانیه)';

  @override
  String get emberSenpaiPagePortsCommaSeparated => 'پورت‌ها (با کاما جدا)';

  @override
  String get emberSenpaiPageTargetsOptionalOnePer =>
      'هدف‌ها (اختیاری، در هر خط یکی)';

  @override
  String get emberSenpaiPageTopResultsToKeep => 'نتایج برتر برای نگه داشتن';

  @override
  String get emberSenpaiPageSpeedTestSizeKib => 'اندازهٔ آزمون سرعت (KiB)';

  @override
  String get emberSenpaiPageMinimumSpeedMbitS => 'کمینهٔ سرعت (Mbit/s)';

  @override
  String get emberSenpaiPageGentleMode => 'حالت ملایم';

  @override
  String get emberSenpaiPageRequireWebsocket => 'الزام WebSocket';

  @override
  String get emberSenpaiPageNeighbourScan => 'اسکن همسایه';

  @override
  String get emberSenpaiPageDirectOnlyTargetsRequired =>
      'فقط مستقیم (هدف‌ها الزامی)';

  @override
  String get emberSenpaiPageAntiDpiProbesFinalmask =>
      'کاوش‌های ضد-DPI (شکل‌دهی finalmask + uTLS)';

  @override
  String get emberSenpaiPageSpeedTestResults => 'نتایج آزمون سرعت';

  @override
  String get emberSenpaiPageStopSavesState => 'توقف (وضعیت را ذخیره می‌کند)';

  @override
  String get emberSenpaiPageMeasuringDirectSpeed =>
      'در حال اندازه‌گیری سرعت مستقیم';

  @override
  String get emberSenpaiPageCheckingAddresses => 'در حال بررسی نشانی‌ها';

  @override
  String emberSenpaiPageStageTestedHealthyResults(
    String stage,
    String value,
    String tested,
    String total,
    String healthy,
    String rowsTotal,
    String value2,
    String value3,
  ) {
    return 'مرحله: $stage$value · آزموده شد $tested/$total · سالم $healthy · نتایج $rowsTotal$value2$value3';
  }

  @override
  String get emberSenpaiPageTheScannerBinaryIs =>
      'باینری اسکنر در این ساخت در دسترس نیست.';

  @override
  String get emberSenpaiPageResults => 'نتایج';

  @override
  String get emberSenpaiPageMeasuredByTheScanneru2019s =>
      'با Xray خود اسکنر اندازه‌گیری شده — کاندیداها، نه حکم‌ها. واردات آن‌ها را با بررسی واقعی Ember دوباره بررسی می‌کند.';

  @override
  String get emberSenpaiPageImportAsProfilesOf =>
      'وارد کردن به‌عنوان پروفایل‌های';

  @override
  String get emberSenpaiPageNoTlsVlessVmess =>
      'هنوز پروفایل TLS از نوع VLESS/VMess/Trojan برای استفاده به‌عنوان قالب نیست — ابتدا یکی وارد یا بسازید.';

  @override
  String get emberSenpaiPageImportTopResults => 'وارد کردن نتایج برتر';

  @override
  String get emberSenpaiPageRealCheckPending => 'بررسی واقعی: در انتظار';

  @override
  String get emberSenpaiPageRealCheckCouldNot => 'بررسی واقعی: اجرا نشد';

  @override
  String emberSenpaiPageRealCheckMs(String value) {
    return 'بررسی واقعی: $value میلی‌ثانیه';
  }

  @override
  String get emberSenpaiPageRealCheckFailed => 'بررسی واقعی: ناموفق';

  @override
  String get emberCfScannerPageTheHostDidNot =>
      'هاست روی DoH resolve نشد؛ لبه‌های گزیده را با نام آن به‌عنوان SNI می‌کاود.';

  @override
  String emberCfScannerPageProbingItsResolvedAddresses(String latDigits) {
    return '$latDigits نشانی resolveشده‌اش به‌همراه لبه‌های گزیده را می‌کاود.';
  }

  @override
  String get emberCfScannerPageTheScanFailedCheck =>
      'اسکن ناموفق بود — اتصال را بررسی کنید و دوباره تلاش کنید.';

  @override
  String emberCfScannerPageNoEdgeAnsweredFor(String host) {
    return 'هیچ لبه‌ای برای $host روی این شبکه پاسخ نداد.';
  }

  @override
  String emberCfScannerPageUse(String ip) {
    return 'استفاده از $ip…';
  }

  @override
  String get emberCfScannerPageAsTheWarpEndpoint =>
      'به‌عنوان نقطهٔ پایانی WARP';

  @override
  String get emberCfScannerPageAsTheMasqueEndpoint =>
      'به‌عنوان نقطهٔ پایانی MASQUE';

  @override
  String emberCfScannerPagePinsThisEngineS(String ip) {
    return 'نقطهٔ پایانی این موتور را به $ip:2408 سنجاق می‌کند';
  }

  @override
  String get emberCfScannerPageAsTheEmberwarpGateway =>
      'به‌عنوان درگاه EmberWarp';

  @override
  String emberCfScannerPagePinsTheEmberwarpGateway(String ip) {
    return 'درگاه EmberWarp را به $ip:2408 سنجاق می‌کند';
  }

  @override
  String get emberCfScannerPageAsAPsiphonCdn => 'به‌عنوان یک لبهٔ CDN سایفون';

  @override
  String emberCfScannerPageSniOnThePsiphon(String host) {
    return 'SNI $host، روی فهرست لبهٔ Psiphon';
  }

  @override
  String get emberCfScannerPageCreateANewConfig =>
      'ساختن یک پیکربندی تازه با این نشانی';

  @override
  String emberCfScannerPageOpensTheEditorWith(String ip) {
    return 'ویرایشگر را با $ip پرشده باز می‌کند';
  }

  @override
  String get emberCfScannerPageAsTheAddressOf =>
      'به‌عنوان نشانی یک پیکربندی (SNI و Host همان‌طور می‌مانند):';

  @override
  String emberCfScannerPageEndpointPinnedTo2408(String value, String ip) {
    return '$value نقطهٔ پایانی به $ip:2408 سنجاق شد. در گزینه‌های موتور پاکش کنید تا به اسکن برگردید.';
  }

  @override
  String emberCfScannerPageCf(String ip) {
    return 'CF $ip';
  }

  @override
  String emberCfScannerPageEmberwarpGatewayPinnedTo(String ip) {
    return 'درگاه EmberWarp به $ip:2408 سنجاق شد. در تنظیمات EmberWarp پاکش کنید تا به اسکن هسته برگردید.';
  }

  @override
  String emberCfScannerPageAddedToThePsiphon(String ip) {
    return '$ip به لبه‌های CDN سایفون اضافه شد.';
  }

  @override
  String emberCfScannerPageNowUsesItsSni(String name, String ip) {
    return '$name اکنون از $ip استفاده می‌کند — SNI و Host آن بدون تغییر.';
  }

  @override
  String get emberCfScannerPageCloudflareCleanIp => 'IP پاک Cloudflare';

  @override
  String get emberCfScannerPageFindsCloudflareEdgeIps =>
      'IPهای لبهٔ Cloudflare را که از این شبکه پاسخ می‌دهند می‌یابد، برای پیکربندی‌های جبهه‌دار Cloudflare خودتان. یک لبه وقتی پاسخ می‌دهد که برای هاست یک دست‌دهی TLS بگیرد و به یک درخواست HEAD پاسخ دهد.';

  @override
  String get emberCfScannerPageSniHost => 'SNI / HOST';

  @override
  String get emberCfScannerPageHostSni => 'هاست (SNI)';

  @override
  String get emberCfScannerPageResults => 'نتایج';

  @override
  String get emberCfScannerPageNoAnsweringEdgesOn =>
      'لبهٔ پاسخ‌دهنده‌ای روی این شبکه نیست.';

  @override
  String get emberCfScannerPageNoEdgeIpsTested =>
      'هنوز IP لبه‌ای آزموده نشده است';

  @override
  String get emberCfScannerPageTapOneToUse =>
      'روی یکی بزنید تا به‌عنوان نشانی یک پروفایل استفاده شود. فقط نشانی تغییر می‌کند — SNI و Host همان‌طور می‌مانند.';

  @override
  String get emberChainBuilderPageEmberwarpWarp => 'EmberWarp (WARP)';

  @override
  String get emberChainBuilderPageDnsttDnsTunnel => 'DNSTT (تونل DNS)';

  @override
  String get emberChainBuilderPageOlcrtcVideoCallTunnel =>
      'OLCRTC (تونل تماس تصویری)';

  @override
  String get emberChainBuilderPageGiveTheChainA => 'به زنجیره یک نام بدهید.';

  @override
  String get emberChainBuilderPageTheFirstHopMust =>
      'اولین پرش باید یک موتور باشد (EmberWarp و Psiphon و DNSTT یا OLCRTC) — یک پیکربندی نمی‌تواند پیکربندی دیگری را در این سازوکار حمل کند.';

  @override
  String get emberChainBuilderPagePickTheExitConfig =>
      'پیکربندی خروجی را انتخاب کنید.';

  @override
  String get emberChainBuilderPageThatConfigIsServed =>
      'آن پیکربندی توسط هستهٔ جانبی سرو می‌شود — لایهٔ زیرین زنجیره نمی‌تواند آن را حمل کند. پیکربندی‌ای انتخاب کنید که هستهٔ Xray مستقیم سرو می‌دهد.';

  @override
  String get emberChainBuilderPageThatConfigDependsOn =>
      'آن پیکربندی به UDP وابسته است (WireGuard / QUIC / KCP) — پرش Psiphon نمی‌تواند UDP را حمل کند، پس زنجیره متصل می‌شود و سپس بی‌صدا ترافیکش را می‌اندازد.';

  @override
  String get emberChainBuilderPageThatWireguardConfigAlready =>
      'آن پیکربندی WireGuard هم‌اکنون روی یک وب‌سوکت (wstunnel) تونل می‌شود — انباشتن لایهٔ زیرین زیر آن پشتیبانی نمی‌شود.';

  @override
  String get emberChainBuilderPageChainSaved => 'زنجیره ذخیره شد';

  @override
  String get emberChainBuilderPageTheExitConfigNo =>
      'پیکربندی خروجی دیگر وجود ندارد — این زنجیره را حذف کنید.';

  @override
  String get emberChainBuilderPageChainAppliedForThe =>
      'زنجیره برای نشست بعدی اعمال شد — نشست در حال اجرا زنجیره‌ای نیست. برای استفاده دوباره متصل شوید.';

  @override
  String emberChainBuilderPageChainAppliedUnderConnect(
    String value,
    String name,
  ) {
    return 'زنجیره اعمال شد: $value زیر $name — از خانه متصل شوید.';
  }

  @override
  String get emberChainBuilderPageAChainSendsYour =>
      'یک زنجیره ترافیک شما را ابتدا از طریق یک موتور لایهٔ زیرین می‌فرستد، سپس از پیکربندی خروجی خارج می‌کند. اولین پرش باید یک موتور باشد — هسته‌ها نمی‌توانند یک پیکربندی را زیر دیگری انباشته کنند.';

  @override
  String get emberChainBuilderPageNewChain => 'زنجیرهٔ تازه';

  @override
  String get emberChainBuilderPageChainName => 'نام زنجیره';

  @override
  String get emberChainBuilderPageFirstHopUnderlayEngine =>
      'اولین پرش (موتور لایهٔ زیرین)';

  @override
  String get emberChainBuilderPageExitConfig => 'پیکربندی خروجی';

  @override
  String get emberChainBuilderPagePickAConfig => 'یک پیکربندی انتخاب کنید';

  @override
  String get emberChainBuilderPageSaveChain => 'ذخیرهٔ زنجیره';

  @override
  String get emberChainBuilderPageNoSavedChainsYet =>
      'هنوز زنجیرهٔ ذخیره‌شده‌ای نیست.';

  @override
  String get emberChainBuilderPageDeleteChain => 'حذف زنجیره';

  @override
  String get emberRuleBuilderPageRuleBuilder => 'سازندهٔ قواعد';

  @override
  String get emberRuleBuilderPageRuleName => 'نام قاعده';

  @override
  String get emberRuleBuilderPageSendMatchesTo => 'فرستادن تطابق‌ها به';

  @override
  String get emberRuleBuilderPageThisRuleTargetsBypass =>
      'این قاعده Bypass WARP را هدف می‌گیرد، اما روکش WARP خاموش است، پس قاعده غیرفعال است و به هسته فرستاده نمی‌شود.';

  @override
  String get emberRuleBuilderPageBlockHttpsSvcbLookups =>
      'مسدود کردن جستجوهای HTTPS/SVCB';

  @override
  String get emberRuleBuilderPageNotSupportedByThe =>
      'هنوز توسط هستهٔ Xray پشتیبانی نمی‌شود — پرس‌وجوهای HTTPS/SVCB را نمی‌توان به‌ازای هر قاعده پالایش کرد.';

  @override
  String get emberRuleBuilderPageCompiledRules => 'قواعد کامپایل‌شده';

  @override
  String get emberRuleBuilderPageNoConditionsYetThis =>
      'هنوز شرطی نیست — این قاعده با هیچ چیز تطابق نمی‌کند.';

  @override
  String get emberRuleBuilderPageAllAnd => 'همه (AND)';

  @override
  String get emberRuleBuilderPageAnyOr => 'هر کدام (OR)';

  @override
  String get emberRuleBuilderPageNot => 'NOT';

  @override
  String get emberRuleBuilderPageAddCondition => 'افزودن شرط';

  @override
  String get emberRuleBuilderPageAddGroup => 'افزودن گروه';

  @override
  String get emberRuleBuilderPageRemoveCondition => 'حذف شرط';

  @override
  String get emberDnsPresetsPageDnsPresets => 'پیش‌تنظیم‌های DNS';

  @override
  String get emberDnsPresetsPageTapAPresetTo =>
      'روی یک پیش‌تنظیم بزنید تا فیلد DNS راه‌دور پر شود. ارائه‌دهنده‌هایی با یک نشانی DoH منتشرشده آن URL را پر می‌کنند؛ بقیه هر دو نشانی را پر می‌کنند. تا وقتی نزنید چیزی تغییر نمی‌کند و خود فیلد برای مقدار خودتان قابل ویرایش می‌ماند.';

  @override
  String get emberDnsPresetsPageTapAPresetTo2 =>
      'روی یک پیش‌تنظیم بزنید تا فیلد DNS محلی با اولین نشانی‌اش پر شود. تا وقتی نزنید چیزی تغییر نمی‌کند و خود فیلد برای مقدار خودتان قابل ویرایش می‌ماند.';

  @override
  String get emberDnsPresetsPageProbedThroughTheCurrent =>
      'از طریق اتصال کنونی کاویده شد.';

  @override
  String get emberDnsPresetsPageProbedDirectlyNoConnection =>
      'مستقیم کاویده شد — اتصالی برقرار نیست.';

  @override
  String get emberDnsPresetsPageProbedDirectlyBridgeUp =>
      'مستقیم کاویده شد — نشست پل L3 برقرار است، اما پورت پروکسی برای کاوش از طریق آن ندارد.';

  @override
  String get emberDnsPresetsPageAntiSanctionsResolversRun =>
      'ریزولورهای ضدتحریم از داخل ایران اجرا می‌شوند. روی شبکه‌های ایرانی پاسخ می‌دهند؛ نشانی‌های خصوصی 10.202 هرگز از خارج پاسخ نمی‌دهند.';

  @override
  String get emberDnsttSettingsPageFillInTheResolver =>
      'ابتدا ریزولور، دامنهٔ تونل و یک کلید عمومی معتبر سرور (64 رقم هگز) را پر کنید.';

  @override
  String get emberDnsttSettingsPageTheDnsttClientIs =>
      'مشتری DNSTT در این ساخت در دسترس نیست.';

  @override
  String emberDnsttSettingsPageClientRunningListeningOn(String latDigits) {
    return 'مشتری در حال اجراست — روی 127.0.0.1:$latDigits گوش می‌دهد.';
  }

  @override
  String get emberDnsttSettingsPageClientIsStarting => 'مشتری در حال شروع است…';

  @override
  String get emberDnsttSettingsPageClientStoppedUnexpectedly =>
      'مشتری به‌صورت غیرمنتظره ایستاد.';

  @override
  String get emberDnsttSettingsPageClientIsNotRunning =>
      'مشتری در حال اجرا نیست. با نشست بعدی V2Ray وقتی DNSTT لایهٔ زیرین است شروع می‌شود.';

  @override
  String get emberDnsttSettingsPageHowDnsttWorks => 'DNSTT چگونه کار می‌کند';

  @override
  String emberDnsttSettingsPageDnsttTunnelsThroughDns(String latDigits) {
    return 'DNSTT از طریق پرس‌وجوهای DNS به سرور خودتان تونل می‌کند. یک dnstt-server باید آنجا با همان دامنهٔ تونل و کلید اجرا شود و به یک پروکسی SOCKS روی آن سرور فوروارد کند — مشتری به‌تنهایی کاری نمی‌کند. Ember مشتری را روی 127.0.0.1:$latDigits اجرا می‌کند و نشست V2Ray را از طریق آن شماره‌گیری می‌کند.';
  }

  @override
  String get emberDnsttSettingsPageResolverTransport => 'انتقال ریزولور';

  @override
  String get emberDnsttSettingsPageDnsOverHttps => 'DNS روی HTTPS';

  @override
  String get emberDnsttSettingsPageDnsOverTls => 'DNS روی TLS';

  @override
  String get emberDnsttSettingsPagePlainUdpDns => 'DNS سادهٔ UDP';

  @override
  String get emberDnsttSettingsPageTunnelDomain => 'دامنهٔ تونل';

  @override
  String get emberDnsttSettingsPageServerPublicKey => 'کلید عمومی سرور';

  @override
  String get emberDnsttSettingsPage64HexDigitsFrom =>
      '64 رقم هگز، از dnstt-server -gen-key';

  @override
  String get emberDnsttSettingsPageThePublicKeyIs =>
      'کلید عمومی الزامی است — مشتری بدون آن شروع نمی‌کند.';

  @override
  String get emberDnsttSettingsPagePublicKeyLooksValid =>
      'کلید عمومی معتبر به نظر می‌رسد.';

  @override
  String get emberDnsttSettingsPageNotAValidKey =>
      'هنوز کلید معتبری نیست: باید دقیقاً 64 رقم هگز باشد.';

  @override
  String get emberDnsttSettingsPageClientLogCopied => 'گزارش مشتری کپی شد';

  @override
  String get emberDnsttSettingsPageCopy => 'کپی';

  @override
  String get emberDnsttSettingsPageReadyTheNextV2ray =>
      'آماده: نشست بعدی V2Ray با لایهٔ زیرین DNSTT این مشتری را شروع می‌کند.';

  @override
  String get emberDnsttSettingsPageFillInAllThree =>
      'هر سه فیلد سرور را پر کنید تا از لایهٔ زیرین DNSTT استفاده کنید.';

  @override
  String get emberSniSpoofPageForADomainIn =>
      'برای دامنه‌ای در این فهرست، موتور sing-box پیش از دست‌دهی واقعی یک سلام TLS جعلی با نام فریب می‌فرستد تا پالایشگری که نام را می‌خواند فریب را ببیند. قاعده دامنه و زیردامنه‌هایش را پوشش می‌دهد. برای پیکربندی‌هایی اعمال می‌شود که موتور sing-box سرو می‌دهد (TUIC و AnyTLS و Snell و Naive و پیکربندی‌های منحرف‌شده).';

  @override
  String get emberSniSpoofPageNoRulesYetAdd =>
      'هنوز قاعده‌ای نیست. یکی اضافه کنید — دامنه‌ای که یک پالایشگر با نام مسدود می‌کند و یک نام بی‌ضرر که به‌جایش نشان داده شود.';

  @override
  String get emberSniSpoofPageCoreDefaultMethod => 'روش پیش‌فرض هسته';

  @override
  String emberSniSpoofPageMethod(String value) {
    return 'روش: $value';
  }

  @override
  String get emberSniSpoofPageDomainEGExample => 'دامنه (مثل example.com)';

  @override
  String get emberSniSpoofPageDecoyNameEG => 'نام فریب (مثل cdn.example.net)';

  @override
  String get emberSniSpoofPageCoreDefault => 'پیش‌فرض هسته';

  @override
  String get emberOlcrtcSettingsPageThatIsNotA =>
      'این یک پیوند کامل olcrtc:// نیست — به یک ارائه‌دهنده، یک انتقال، یک اتاق و کلید 64-هگز نیاز دارد.';

  @override
  String get emberOlcrtcSettingsPageLinkAppliedReviewAnd =>
      'پیوند اعمال شد — بازبینی و ذخیره کنید.';

  @override
  String get emberOlcrtcSettingsPageFillInTheRoom =>
      'ابتدا اتاق و یک کلید معتبر را پر کنید.';

  @override
  String get emberOlcrtcSettingsPageOlcrtcLinkCopied =>
      'پیوند olcrtc:// کپی شد';

  @override
  String get emberOlcrtcSettingsPageFillInTheRoom2 =>
      'ابتدا اتاق و یک کلید مشترک معتبر (64 رقم هگز) را پر کنید.';

  @override
  String get emberOlcrtcSettingsPageFullRoomUrlE =>
      'URL کامل اتاق، مثل https://meet.jit.si/myroom';

  @override
  String get emberOlcrtcSettingsPageRoomIdOrLink =>
      'شناسهٔ اتاق یا پیوند از Telemost';

  @override
  String get emberOlcrtcSettingsPageRoomIdFromWbstream =>
      'شناسهٔ اتاق از WBStream';

  @override
  String get emberOlcrtcSettingsPageTheOlcrtcClientIs =>
      'مشتری OLCRTC در این ساخت در دسترس نیست.';

  @override
  String emberOlcrtcSettingsPageClientRunningTheCall(String latDigits) {
    return 'مشتری در حال اجراست — پیوند تماس برقرار است، روی 127.0.0.1:$latDigits گوش می‌دهد.';
  }

  @override
  String get emberOlcrtcSettingsPageClientIsStartingJoining =>
      'مشتری در حال شروع است (در حال پیوستن به تماس)…';

  @override
  String get emberOlcrtcSettingsPageClientIsNotRunning =>
      'مشتری در حال اجرا نیست. با نشست بعدی V2Ray وقتی OLCRTC لایهٔ زیرین است شروع می‌شود.';

  @override
  String get emberOlcrtcSettingsPageHowOlcrtcWorks => 'OLCRTC چگونه کار می‌کند';

  @override
  String emberOlcrtcSettingsPageOlcrtcHidesTheTunnel(String latDigits) {
    return 'OLCRTC تونل را داخل یک تماس تصویری پنهان می‌کند. این گوشی و سرور شما هر دو با همان کلید مشترک به همان اتاق تماس می‌پیوندند و ترافیک روی کانال‌های داده/تصویری تماس سوار می‌شود، رمزگذاری‌شده از سر تا سر. یک سرور olcrtc (همان برنامه در حالت srv) باید روی هاست شما اجرا شود — مشتری به‌تنهایی کاری نمی‌کند. Ember مشتری را روی 127.0.0.1:$latDigits اجرا می‌کند و نشست V2Ray را از طریق آن شماره‌گیری می‌کند. Jitsi + کانال داده ترکیب توصیه‌شدهٔ بالادستی است.';
  }

  @override
  String get emberOlcrtcSettingsPageShareLink => 'پیوند اشتراک';

  @override
  String get emberOlcrtcSettingsPageOlcrtcLink => 'پیوند olcrtc://';

  @override
  String get emberOlcrtcSettingsPagePasteALinkTo =>
      'یک پیوند بچسبانید تا فرم زیر پر شود';

  @override
  String get emberOlcrtcSettingsPageApplyLink => 'اعمال پیوند';

  @override
  String get emberOlcrtcSettingsPageCopyMyLink => 'کپی پیوند من';

  @override
  String get emberOlcrtcSettingsPageCopyBuildsTheLink =>
      'کپی پیوند را از مقادیر این فرم می‌سازد.';

  @override
  String get emberOlcrtcSettingsPageYandexTelemost => 'Yandex Telemost';

  @override
  String get emberOlcrtcSettingsPageDataChannel => 'کانال داده';

  @override
  String get emberOlcrtcSettingsPageVp8VideoChannel => 'کانال تصویری VP8';

  @override
  String get emberOlcrtcSettingsPageSeiVideoChannel => 'کانال تصویری SEI';

  @override
  String get emberOlcrtcSettingsPageVideoChannelQrTile =>
      'کانال تصویری (QR/کاشی)';

  @override
  String get emberOlcrtcSettingsPageSharedKey => 'کلید مشترک';

  @override
  String get emberOlcrtcSettingsPage64HexDigitsSame => '64 رقم هگز، همان سرور';

  @override
  String get emberOlcrtcSettingsPageTheSharedKeyIs =>
      'کلید مشترک الزامی است — مشتری بدون آن شروع نمی‌کند. یکی بسازید با: openssl rand -hex 32';

  @override
  String get emberOlcrtcSettingsPageSharedKeyLooksValid =>
      'کلید مشترک معتبر به نظر می‌رسد.';

  @override
  String get emberOlcrtcSettingsPageProviderTokenOptional =>
      'توکن ارائه‌دهنده (اختیاری)';

  @override
  String get emberOlcrtcSettingsPageOnlyForAccountsThat =>
      'فقط برای حساب‌هایی که یکی صادر می‌کنند (WBStream)';

  @override
  String get emberOlcrtcSettingsPageResolverForTheCall =>
      'ریزولور برای سرویس تماس';

  @override
  String get emberOlcrtcSettingsPageVp8Channel => 'کانال VP8';

  @override
  String get emberOlcrtcSettingsPageFpsBlankDefault => 'FPS (خالی = پیش‌فرض)';

  @override
  String get emberOlcrtcSettingsPageFramesPerTickBlank =>
      'فریم در هر تیک (خالی = پیش‌فرض)';

  @override
  String get emberOlcrtcSettingsPageSeiChannel => 'کانال SEI';

  @override
  String get emberOlcrtcSettingsPageFragmentSizeBytesBlank =>
      'اندازهٔ تکه، بایت (خالی = پیش‌فرض)';

  @override
  String get emberOlcrtcSettingsPageAckTimeoutMsBlank =>
      'مهلت ACK، میلی‌ثانیه (خالی = پیش‌فرض)';

  @override
  String get emberOlcrtcSettingsPageVideoChannel => 'کانال تصویری';

  @override
  String get emberOlcrtcSettingsPageWidthPxBlankDefault =>
      'عرض، پیکسل (خالی = پیش‌فرض)';

  @override
  String get emberOlcrtcSettingsPageHeightPxBlankDefault =>
      'ارتفاع، پیکسل (خالی = پیش‌فرض)';

  @override
  String get emberOlcrtcSettingsPageCodecQrcodeOrTile =>
      'کدک: qrcode یا tile (خالی = پیش‌فرض)';

  @override
  String get emberOlcrtcSettingsPageQrFragmentSizeBlank =>
      'اندازهٔ تکهٔ QR (خالی = پیش‌فرض)';

  @override
  String get emberOlcrtcSettingsPageQrRecoveryLowMedium =>
      'بازیابی QR: low/medium/high/highest';

  @override
  String get emberOlcrtcSettingsPageTileSizePxTile =>
      'اندازهٔ کاشی، پیکسل (فقط کاشی)';

  @override
  String get emberOlcrtcSettingsPageTileParityTileOnly =>
      'برابری کاشی % (فقط کاشی)';

  @override
  String get emberOlcrtcSettingsPageReadyTheNextV2ray =>
      'آماده: نشست بعدی V2Ray با لایهٔ زیرین OLCRTC این مشتری را شروع می‌کند.';

  @override
  String get emberOlcrtcSettingsPageFillInTheRoom3 =>
      'اتاق و کلید مشترک را پر کنید تا از لایهٔ زیرین OLCRTC استفاده کنید.';

  @override
  String get emberIranPages2147ConfigsCutByThe =>
      'پیکربندی‌های بریده‌شده توسط قاعدهٔ قرنطینه یا جاروب پینگ اینجا زندگی می‌کنند — غیرفعال، هرگز حذف‌نشده. بازیابی یکی شمارش خطایش را پاک می‌کند؛ می‌تواند بی‌درنگ دوباره متصل شود.';

  @override
  String get emberIranPages2147NothingIsQuarantined => 'چیزی قرنطینه نیست.';

  @override
  String get emberIranPages2147Restore => 'بازیابی';

  @override
  String get emberIranPages2147TlsHandshakeCompleted => 'دست‌دهی TLS کامل شد';

  @override
  String emberIranPages2147NoAnswer(String value) {
    return 'پاسخی نیست ($value)';
  }

  @override
  String get emberIranPages2147HandshakeFailed => 'دست‌دهی ناموفق بود';

  @override
  String emberIranPages2147ProbingCandidateFronts(String length) {
    return 'در حال کاوش $length جبههٔ کاندیدا…';
  }

  @override
  String emberIranPages2147OfFrontsAnsweredA(String pass, String length) {
    return '$pass از $length جبهه به یک دست‌دهی TLS روی این شبکه پاسخ دادند. روی یک قبول‌شده بزنید تا کپی شود — آن را به‌عنوان SNI یک پیکربندی در ویرایشگرش بچسبانید.';
  }

  @override
  String get emberIranPages2147OnWhitelistStyleFiltering =>
      'در پالایش سبک فهرست‌سفید، فقط نام‌های تأییدشده عبور می‌کنند. این اسکن با هر جبههٔ کاندیدا از این شبکه یک دست‌دهی واقعی TLS را امتحان می‌کند و پاسخ‌دهنده‌ها را رتبه‌بندی می‌کند.';

  @override
  String get emberIranPages2147RunScan => 'اجرای اسکن';

  @override
  String emberIranPages2147CopiedPasteItAs(String host) {
    return '$host کپی شد — آن را به‌عنوان SNI در ویرایشگر یک پیکربندی بچسبانید.';
  }

  @override
  String get emberIranPages2147Blocked => 'مسدود';

  @override
  String get emberIranPages2147RealRequest => 'درخواست واقعی';

  @override
  String get emberIranPages2147DnsResolvesTheServer =>
      'DNS نام سرور را resolve می‌کند';

  @override
  String emberIranPages2147DidNotResolve(String address) {
    return '$address resolve نشد.';
  }

  @override
  String emberIranPages2147ResolvedTo(String address, String address2) {
    return '$address به $address2 resolve شد.';
  }

  @override
  String get emberIranPages2147WalksTheRunningTunnel =>
      'تونل در حال اجرا را پله‌به‌پله می‌پیماید و راه‌حل اولین پلهٔ ناموفق را نام می‌برد.';

  @override
  String get emberIranPages2147WalksTheSelectedConfig =>
      'پیکربندی انتخاب‌شده را پله‌به‌پله می‌پیماید — DNS و TCP و TLS و اولین درخواست — و راه‌حل اولین پلهٔ ناموفق را نام می‌برد.';

  @override
  String get emberIranPages2147RunDiagnosis => 'اجرای تشخیص';

  @override
  String emberIranPages2147Remedy(String remedy) {
    return 'راه‌حل: $remedy';
  }

  @override
  String emberAutomationPagesEngine(String m) {
    return 'موتور $m';
  }

  @override
  String get emberAutomationPagesAtLeastOneEngine =>
      'دست‌کم یک موتور باید در زنجیره بماند.';

  @override
  String get emberAutomationPagesCrossEngineFallback => 'جایگزین بین‌موتوری';

  @override
  String get emberAutomationPagesWhenTheSelectedEngine =>
      'وقتی موتور انتخاب‌شده نمی‌تواند متصل شود، موتور بعدی در این ترتیب را به‌صورت خودکار امتحان کن';

  @override
  String get emberAutomationPagesTheChainOnlyAdvances =>
      'زنجیره فقط وقتی پیش می‌رود که یک اتصال ناموفق شود. تونلی که متصل می‌شود و بعداً می‌افتد توسط اتصال خودکار مجدد و کلید قطع اضطراری مدیریت می‌شود، نه زنجیره. هر موتور تلاش محدود خودش را می‌گیرد؛ اجرا در اولین موتوری که متصل شود می‌ایستد.';

  @override
  String get emberAutomationPagesMoveUp => 'بالا بردن';

  @override
  String get emberAutomationPagesMoveDown => 'پایین بردن';

  @override
  String get emberAutomationPagesEnginesInTheChain => 'موتورهای در زنجیره';

  @override
  String get emberAutomationPagesConnectByItselfWhen =>
      'وقتی یک محرک در زیر فعال شد خودش متصل شو';

  @override
  String get emberAutomationPagesAfterAReboot => 'پس از بازراه‌اندازی';

  @override
  String get emberAutomationPagesConnectsWhenTheApp =>
      'وقتی برنامه دفعهٔ بعد پس از بازشروع گوشی اجرا شود متصل می‌شود (اندروید نمی‌تواند پیش از آن یک VPN شروع کند)';

  @override
  String get emberAutomationPagesOnUntrustedWiFi => 'روی وای‌فای نامطمئن';

  @override
  String get emberAutomationPagesAWiFiNetwork =>
      'یک شبکهٔ وای‌فای که در فهرست مطمئن زیر نیست نامطمئن شمرده می‌شود؛ شبکه‌ای که اندروید نامش را آشکار نمی‌کند نیز نامطمئن شمرده می‌شود';

  @override
  String get emberAutomationPagesOnNetworkChange => 'هنگام تغییر شبکه';

  @override
  String get emberAutomationPagesWhenThePhoneMoves =>
      'وقتی گوشی به شبکهٔ دیگری می‌رود و چیزی متصل نیست. روی وای‌فای مطمئن سرکوب می‌شود؛ تغییرات دادهٔ موبایل نیز شمرده می‌شوند.';

  @override
  String get emberAutomationPagesTrustedWiFiNetworks =>
      'شبکه‌های وای‌فای مطمئن';

  @override
  String get emberAutomationPagesWiFiNameSsid => 'نام وای‌فای (SSID)';

  @override
  String get emberAutomationPagesTheChecksCouldNot =>
      'بررسی‌ها روی این شبکه اجرا نشدند.';

  @override
  String get emberAutomationPagesMeasuresHowThisNetwork =>
      'می‌سنجد این شبکه با ترافیک چگونه رفتار می‌کند: UDP و پاسخ‌های DNS و نام‌های TLS (SNI) و IPv6. فقط‌خواندنی — چیزی تغییر نمی‌کند.';

  @override
  String get emberAutomationPagesRetryChecks => 'تلاش دوبارهٔ بررسی‌ها';

  @override
  String get emberAutomationPagesRunChecks => 'اجرای بررسی‌ها';

  @override
  String get emberAppLockRalysndEmberIsLocked => 'Ralysnd Ember قفل است';

  @override
  String emberAppLockTooManyWrongPins(String _cooldownLeft) {
    return 'پین‌های اشتباه زیادی — $_cooldownLeft ثانیه صبر کنید';
  }

  @override
  String get emberAppLockWrongPinTryAgain => 'پین اشتباه — دوباره تلاش کنید';

  @override
  String get emberAppLockEnterYourPin4 =>
      'برای ادامه پین خود را وارد کنید (4 تا 6 رقم)';

  @override
  String get emberAppLockConfirmPin => 'تأیید پین';

  @override
  String emberAppLockDigit(String key) {
    return 'رقم $key';
  }

  @override
  String get emberAppLockUseFingerprintOrFace => 'استفاده از اثر انگشت یا چهره';

  @override
  String get emberAppLockBiometricDidnTMatch =>
      'زیست‌سنجی تطابق نکرد — پین خود را وارد کنید';

  @override
  String get emberAppLockIfYouForgetThe =>
      'اگر پین را فراموش کردید، نصب دوبارهٔ برنامه آن را پاک می‌کند — پیکربندی‌های شما در دادهٔ برنامه زندگی می‌کنند و با آن حذف می‌شوند.';

  @override
  String get emberAppLockTheCurrentPinIs =>
      'پین کنونی اشتباه است — تلاش‌های زیادی؛ صبر کنید تا خنک‌سازی قفل بگذرد.';

  @override
  String get emberAppLockTheCurrentPinIs2 => 'پین کنونی اشتباه است.';

  @override
  String get emberAppLockAPinAskedWhen =>
      'یک پین که هنگام باز شدن برنامه پرسیده می‌شود. دست‌های گاه‌به‌گاه را از برنامه بیرون نگه می‌دارد — یک خزانه نیست: هر کسی با گوشی و زمان کافی می‌تواند دادهٔ برنامه را پاک کند و از نو شروع کند. فقط هش پین ذخیره می‌شود، هرگز خود پین نه. بازکردن با اثر انگشت یا چهره در زیر وقتی یک پین تنظیم شده در دسترس است — پین همیشه اگر زیست‌سنجی ناموفق شود همچنان کار می‌کند.';

  @override
  String get emberAppLockCurrentPin => 'پین کنونی';

  @override
  String get emberAppLockNewPin46 => 'پین تازه (4 تا 6 رقم)';

  @override
  String get emberAppLockPin46Digits => 'پین (4 تا 6 رقم)';

  @override
  String get emberAppLockChangePin => 'تغییر پین';

  @override
  String get emberAppLockSetPin => 'تنظیم پین';

  @override
  String get emberAppLockTooManyWrongPins2 =>
      'پین‌های اشتباه زیادی — صبر کنید تا خنک‌سازی قفل بگذرد.';

  @override
  String get emberAppLockAPinIs4 => 'یک پین 4 تا 6 رقم است، فقط رقم.';

  @override
  String get emberAppLockPinSetItIs =>
      'پین تنظیم شد. هنگام باز شدن برنامه پرسیده می‌شود.';

  @override
  String get emberAppLockRemovePin => 'حذف پین';

  @override
  String get emberAppLockAppLockRemoved => 'قفل برنامه حذف شد.';

  @override
  String get emberAppLockBiometricUnlock => 'بازکردن زیست‌سنجی';

  @override
  String get emberAppLockCheckingThisDevice => 'در حال بررسی این دستگاه…';

  @override
  String get emberAppLockFingerprintOrFaceInstead =>
      'اثر انگشت یا چهره به‌جای پین وقتی برنامه باز می‌شود. پین همیشه همچنان کار می‌کند.';

  @override
  String get emberAppLockBiometricsArenTAvailable =>
      'زیست‌سنجی روی این دستگاه در دسترس نیست — ابتدا یک اثر انگشت یا چهره در تنظیمات اندروید تنظیم کنید.';

  @override
  String get emberAetherPagesWarpInWarp => 'WARP در WARP';

  @override
  String get emberAetherPagesMasqueInMasque => 'MASQUE در MASQUE';

  @override
  String get emberAetherPagesCloudflareWarp => 'CLOUDFLARE · WARP';

  @override
  String get emberAetherPagesCloudflareMasque => 'CLOUDFLARE · MASQUE';

  @override
  String get emberAetherPagesCloudflareWireguard => 'CLOUDFLARE · WIREGUARD';

  @override
  String get emberAetherPagesCloudflareWarpInWarp =>
      'CLOUDFLARE · WARP IN WARP';

  @override
  String get emberAetherPagesCloudflareMasqueInMasque =>
      'CLOUDFLARE · MASQUE IN MASQUE';

  @override
  String emberAetherPagesEndpoint(String server, String value) {
    return 'نقطهٔ پایانی $server$value';
  }

  @override
  String get emberAetherPagesIdentityReadyTheEngine =>
      'هویت آماده است — موتور هنگام اتصال اسکن می‌کند و یک نقطهٔ پایانی انتخاب می‌کند.';

  @override
  String get emberAetherPagesNoIdentityYetThe =>
      'هنوز هویتی نیست — اولین اتصال یکی ثبت می‌کند (رایگان و ناشناس).';

  @override
  String emberAetherPagesObfuscation(String profile) {
    return 'مبهم‌سازی: $profile';
  }

  @override
  String emberAetherPagesMostProbesFailedWith(String probeTopReason) {
    return 'بیشتر کاوش‌ها ناموفق بودند با: $probeTopReason';
  }

  @override
  String get emberAetherPagesTheEngineStillReports =>
      'موتور هنوز این نشست را برقرار گزارش می‌کند، اما بررسی‌های مکرر از طریق آن ناموفق‌اند — شاید تونل دیگر ترافیک حمل نمی‌کند.';

  @override
  String get emberAetherPagesDeepSearch => 'جستجوی عمیق';

  @override
  String get emberAetherPagesExitUnverified => 'خروجی تأییدنشده';

  @override
  String get emberAetherPagesWarp => 'WARP ؟';

  @override
  String get emberAetherPagesTheTunnelIsCarrying =>
      'تونل ترافیک شما را حمل می‌کند، اما بررسی خروجی پاسخ نداد، پس خروجی به‌عنوان WARP تأیید نشده است.';

  @override
  String emberAetherPagesLastCheck(String error) {
    return 'آخرین بررسی: $error';
  }

  @override
  String get emberAetherPagesTheEngineReportedAn =>
      'موتور یک خطا گزارش کرد — جزئیات در گزارش موتور است.';

  @override
  String get emberAetherPagesShowAll => 'نمایش همه';

  @override
  String get emberAetherPagesRegisterBothWarpSlots =>
      'هر دو شیار WARP را ثبت کن، نقاط پایانی‌شان را اسکن کن و برنده‌ها را یکجا سنجاق کن.';

  @override
  String get emberAetherPagesQuickStartRunning => 'شروع سریع در حال اجراست…';

  @override
  String get emberAetherPagesQuickStart => 'شروع سریع';

  @override
  String get emberAetherPagesQuickStartFinished => 'شروع سریع تمام شد';

  @override
  String get emberAetherPagesQuickStartCouldNot => 'شروع سریع اجرا نشد';

  @override
  String get emberAetherPagesCloudflareWarp2 => 'Cloudflare WARP';

  @override
  String get emberAetherPagesWarpRunsOverWireguard =>
      'WARP روی WireGuard اجرا می‌شود — برای این شیار انتقال حاملی برای انتخاب نیست.';

  @override
  String get emberAetherPagesScanProfile => 'پروفایل اسکن';

  @override
  String get emberAetherPagesNoiseProfile => 'پروفایل نویز';

  @override
  String get emberAetherPagesAddressFamily => 'خانوادهٔ نشانی';

  @override
  String emberAetherPagesPinnedEndpoint(String peer) {
    return 'نقطهٔ پایانی سنجاق‌شده $peer';
  }

  @override
  String emberAetherPagesBestEndpoint(String server, String value) {
    return 'بهترین نقطهٔ پایانی: $server$value';
  }

  @override
  String get emberAetherPagesTheScanFinished => 'اسکن تمام شد';

  @override
  String get emberAetherPagesTheScanFailed => 'اسکن ناموفق بود';

  @override
  String get emberAetherPagesPinScannedEndpoint =>
      'سنجاق کردن نقطهٔ پایانی اسکن‌شده';

  @override
  String get emberAetherPagesTheRegisteredWarpIdentity =>
      'هویت ثبت‌شدهٔ WARP دور انداخته می‌شود. اتصال بعدی یکی تازه ثبت می‌کند.';

  @override
  String get emberAetherPagesIdentityClearedTheNext =>
      'هویت پاک شد — اتصال بعدی یکی تازه ثبت می‌کند';

  @override
  String get emberAetherPagesProtocol => 'پروتکل';

  @override
  String get emberAetherPagesCloudflareWarpOverWireguard =>
      'Cloudflare WARP روی WireGuard، نقاط پایانی اسکن‌شده.';

  @override
  String get emberAetherPagesTwoNestedWarpTunnels =>
      'دو تونل WARP تودرتو — درونی خروجی بیرونی را پنهان می‌کند.';

  @override
  String get emberAetherPagesTwoNestedMasqueTunnels =>
      'دو تونل MASQUE تودرتو روی یک حامل — یک نشانی خروجی متفاوت.';

  @override
  String get emberAetherPagesCloudflareWarpOverMasque =>
      'Cloudflare WARP روی MASQUE (HTTP/3 یا HTTP/2)، با پروفایل نویز فایروال.';

  @override
  String get emberAetherPagesTransport => 'انتقال';

  @override
  String get emberAetherPagesRemembersTheCarrierThat =>
      'حاملی را که روی این شبکه کار کرد به یاد می‌سپارد — HTTP/2 آنجا که همان متصل شد، وگرنه HTTP/3.';

  @override
  String get emberAetherPagesFragmentTheHttp2 => 'تکه‌بندی دست‌دهی HTTP/2';

  @override
  String get emberAetherPagesKeepaliveSeconds => 'Keepalive (ثانیه)';

  @override
  String get emberAetherPagesResetIdentities => 'بازنشانی هویت‌ها';

  @override
  String get emberAetherPagesResetIdentities2 => 'هویت‌ها بازنشانی شوند؟';

  @override
  String get emberAetherPagesTheRegisteredIdentitiesAre =>
      'هویت‌های ثبت‌شده دور انداخته می‌شوند. اتصال بعدی تازه‌هایی ثبت می‌کند.';

  @override
  String get emberAetherPagesIdentitiesClearedTheNext =>
      'هویت‌ها پاک شدند — اتصال بعدی تازه‌هایی ثبت می‌کند';

  @override
  String get emberAetherPagesEchEncryptedClientHello =>
      'ECH (ClientHello رمزگذاری‌شده)';

  @override
  String get emberAetherPagesHandedToTheEngine =>
      'همان‌طور که هست به موتور داده می‌شود. برای پیش‌فرض موتور خالی بگذارید.';

  @override
  String get emberAetherPagesEngineDefault => 'پیش‌فرض موتور';

  @override
  String get emberAetherPagesWarpOptions => 'گزینه‌های WARP';

  @override
  String get emberAetherPagesMasqueOptions => 'گزینه‌های MASQUE';

  @override
  String get emberAetherPagesFragmentAppliesWhenA =>
      'تکه‌بندی وقتی اعمال می‌شود که یک انتقال ثابت HTTP/2 انتخاب شده باشد — خودکار نردبان خودش را می‌پیماید.';

  @override
  String get emberAetherPagesCustomValueSet => 'مقدار سفارشی تنظیم شد';

  @override
  String get emberAetherPagesEdit => 'ویرایش';

  @override
  String get emberAetherPagesCleanIpScanner => 'اسکنر IP پاک';

  @override
  String get emberAetherPagesFindACloudflareEdge =>
      'یک لبهٔ Cloudflare بیابید که از این شبکه پاسخ دهد و آن را به‌عنوان نقطهٔ پایانی این موتور سنجاق کنید.';

  @override
  String get emberAetherPagesOpenTheCfScanner => 'باز کردن اسکنر CF';

  @override
  String get emberAetherPagesEmberwarpProfile => 'پروفایل EmberWarp';

  @override
  String get emberAetherPagesADifferentSlotThe =>
      'یک شیار متفاوت: کارت مستقل EmberWarp و لایهٔ زیرین V2Ray. تنظیماتش در صفحهٔ خودشان زندگی می‌کنند.';

  @override
  String get emberAetherPagesOpenEmberwarpSettings =>
      'باز کردن تنظیمات EmberWarp';

  @override
  String get emberAetherPagesWarpEndpoints => 'نقاط پایانی WARP';

  @override
  String emberAetherPagesCurrentEndpoint(String server, String value) {
    return 'نقطهٔ پایانی کنونی: $server$value';
  }

  @override
  String emberAetherPagesLastScanPicked(String server, String value) {
    return 'آخرین اسکن $server$value را انتخاب کرد';
  }

  @override
  String get emberAetherPagesNoEndpointYetThe =>
      'هنوز نقطهٔ پایانی‌ای نیست — موتور هنگام اتصال لبهٔ Cloudflare را اسکن می‌کند و سریع‌ترین حامل ترافیک را نگه می‌دارد.';

  @override
  String emberAetherPagesScanningTriesModeOver(
    String _scanLabel,
    String value,
    String value2,
  ) {
    return 'اسکن حالت $_scanLabel را روی $value$value2 امتحان می‌کند.';
  }

  @override
  String get emberAetherPagesScanNow => 'اسکن اکنون';

  @override
  String emberAetherPagesBestEndpoint2(String server) {
    return 'بهترین نقطهٔ پایانی: $server';
  }

  @override
  String get emberAetherPagesDisconnectBeforeScanning => 'پیش از اسکن قطع کنید';

  @override
  String get emberAetherPagesDisconnectBeforeScanning2 =>
      'پیش از اسکن قطع کنید';

  @override
  String get emberAetherPagesPinThisEndpoint => 'سنجاق کردن این نقطهٔ پایانی';

  @override
  String get emberAetherPagesUnpinEndpoint => 'برداشتن سنجاق نقطهٔ پایانی';

  @override
  String get emberAetherPagesCloudflareWarpFree => 'Cloudflare WARP • رایگان';

  @override
  String get emberAetherPagesNoAccountTheEngine =>
      'بدون حساب — موتور یک هویت ناشناس WARP روی این دستگاه ثبت می‌کند و نگه می‌دارد. هویت فقط روی این دستگاه زندگی می‌کند: نمی‌تواند خروجی گرفته یا منتقل شود و یک دستگاه تازه یکی تازه ثبت می‌کند.';

  @override
  String get emberAetherPagesIdentityRegisteredOnThis =>
      'هویت: روی این دستگاه ثبت شد';

  @override
  String get emberAetherPagesIdentityNotRegisteredYet =>
      'هویت: هنوز ثبت نشده است';

  @override
  String emberAetherPagesExit(String value, String value2, String value3) {
    return 'خروجی: $value$value2$value3';
  }

  @override
  String get emberAssistantPageAssistantReadsAreOn =>
      'خواندن‌های دستیار روشن است: یک دستیار می‌تواند بررسی‌های زیر را اجرا کند.';

  @override
  String get emberAssistantPageAssistantReadsAreOff =>
      'خواندن‌های دستیار خاموش است: یک دستیار نمی‌تواند چیزی را بررسی کند. «دستیار می‌تواند بررسی کند» را در تنظیمات روشن کنید تا اجازه دهید.';

  @override
  String get emberAssistantPageAssistantChangesAreOn =>
      'تغییرات دستیار روشن است: یک دستیار می‌تواند خروجی را عوض کند.';

  @override
  String get emberAssistantPageAssistantChangesAreOff =>
      'تغییرات دستیار خاموش است: یک دستیار نمی‌تواند خروجی را عوض کند. «دستیار می‌تواند خروجی‌ها را عوض کند» را در تنظیمات روشن کنید تا اجازه دهید.';

  @override
  String get emberAssistantPageHostToCheck => 'هاست برای بررسی';

  @override
  String get emberAssistantPageCheckAddress => 'بررسی نشانی';

  @override
  String emberAssistantPageThroughTheTunnel(String value) {
    return 'از طریق تونل: $value';
  }

  @override
  String emberAssistantPageDirect(String value) {
    return 'مستقیم: $value';
  }

  @override
  String get emberAssistantPageExitInfo => 'اطلاعات خروجی';

  @override
  String get emberAssistantPageNoExits => 'خروجی‌ای نیست.';

  @override
  String get emberAssistantPageListExits => 'فهرست خروجی‌ها';

  @override
  String emberBatteryReportMin(String minutes) {
    return '$minutes دقیقه';
  }

  @override
  String emberBatteryReportH(String hours) {
    return '$hours ساعت';
  }

  @override
  String emberBatteryReportHMin(String hours, String rest) {
    return '$hours ساعت $rest دقیقه';
  }

  @override
  String get emberBatteryReportBatteryUsage => 'مصرف باتری';

  @override
  String get emberBatteryReportAndroidDoesNotTell =>
      'اندروید به یک برنامه نمی‌گوید خود برنامه چقدر باتری استفاده کرده است. آنچه این گزارش می‌سنجد سطح باتری دستگاه هنگام شروع و پایان هر نشست است — چون Ember هر بار یک موتور اجرا می‌کند، آن تخلیه به موتوری نسبت داده می‌شود که متصل بود. صفحه، برنامه‌های دیگر و رادیوها همان پنجره را به اشتراک می‌گذارند، پس این اعداد را یک برآورد برای مقایسهٔ موتورها بدانید، نه یک خوانش کنتور.';

  @override
  String get emberBatteryReportNoSessionsRecordedYet =>
      'هنوز نشستی ثبت نشده است. نشست‌های 30 ثانیه یا طولانی‌تر وقتی این گزارش روشن است ثبت می‌شوند.';

  @override
  String get emberBatteryReportClearHistory => 'پاک کردن تاریخچه';

  @override
  String emberBatteryReportSessionConnected(
    String sessions,
    String value,
    String formatBatteryDuration,
  ) {
    return '$sessions نشست$value · $formatBatteryDuration متصل';
  }

  @override
  String get emberBatteryReportBatteryLevelWasNot =>
      'سطح باتری برای این نشست‌ها خوانا نبود.';

  @override
  String emberBatteryReportBatteryDrainedInThese(
    String drainedPct,
    String value,
  ) {
    return 'باتری در این پنجره‌ها تخلیه شد: $drainedPct%$value';
  }

  @override
  String emberDailyReportPageProblemsRecordedTodayThe(
    String year,
    String value,
    String value2,
  ) {
    return 'مشکلات ثبت‌شده امروز ($year-$value-$value2). ژورنال 7 روز غلتان نگه می‌دارد و هرگز نشانی‌ها، پیوندها یا اعتبارنامه‌ها را ثبت نمی‌کند — فقط نوع مشکل، روی کدام پیکربندی نام‌دار، و چرا.';
  }

  @override
  String get emberDailyReportPageSendProblemReport => 'فرستادن گزارش مشکل';

  @override
  String get emberDailyReportPageEmberProblemReport => 'گزارش مشکل Ember';

  @override
  String get emberDailyReportPageNoProblemsRecordedToday =>
      'امروز مشکلی ثبت نشده است.';

  @override
  String get emberDailyReportPageShareReport => 'اشتراک‌گذاری گزارش';

  @override
  String get emberDailyReportPageEmberDailyProblemReport =>
      'گزارش روزانهٔ مشکل Ember';

  @override
  String get emberDailyReportPageChasingAProblemRight =>
      'هم‌اکنون دنبال یک مشکل می‌گردید؟ برای 10 دقیقه گزارش‌های دقیق جمع کنید: سطح گزارش هسته به debug می‌رود (از اتصال بعدی) تا وقتی ژورنال ثبت می‌کند، سپس گزارش بالا را بفرستید.';

  @override
  String get emberDailyReportPageCollectDetailedLogsFor =>
      'جمع‌آوری گزارش‌های دقیق برای 10 دقیقه';

  @override
  String emberDailyReportPageDetailedLoggingOnLeft(String mmss) {
    return 'گزارش‌گیری دقیق روشن است — $mmss باقی مانده. اکنون مشکل را بازتولید کنید؛ رویدادهایش در گزارش می‌نشینند.';
  }

  @override
  String get emberDailyReportPageSendReportNow => 'فرستادن گزارش اکنون';

  @override
  String get emberDiagnosticsQrDialogNoLocalNetworkAddress =>
      'نشانی شبکهٔ محلی‌ای یافت نشد.';

  @override
  String get emberDiagnosticsQrDialogTheDiagnosticsServerCould =>
      'سرور عیب‌یابی شروع نشد.';

  @override
  String get emberDiagnosticsQrDialogPullDiagnostics => 'کشیدن عیب‌یابی';

  @override
  String get emberDiagnosticsQrDialogScanThisCodeFrom =>
      'این کد را از دستگاه دیگری روی همان شبکه اسکن کنید تا گزارش مشکل را بکشید. گزارش شامل نام پروفایل‌ها و دلایل شکست شماست (هرگز گزارش خام، نشانی یا گذرواژه نه)، و تا وقتی این دیالوگ باز است روی شبکهٔ محلی به‌صورت متن ساده به اشتراک گذاشته می‌شود — برای حداکثر 4 دانلود یا 10 دقیقه.';

  @override
  String get emberDiagnosticsQrDialogClose => 'بستن';

  @override
  String get emberEffectiveJsonPageWhatTheCoreActually =>
      'آنچه هسته واقعاً برای این پروفایل اجرا می‌کند، در برابر آنچه ذخیره شده مقایسه شده است.';

  @override
  String get emberEffectiveJsonPageChangesNone => 'تغییرات: هیچ';

  @override
  String emberEffectiveJsonPageChanges(String length) {
    return 'تغییرات ($length)';
  }

  @override
  String get emberEffectiveJsonPageTheEffectiveConfigMatches =>
      'پیکربندی مؤثر فیلدبه‌فیلد با JSON ذخیره‌شده تطابق می‌کند.';

  @override
  String get emberEffectiveJsonPageEffectiveConfig => 'پیکربندی مؤثر';

  @override
  String get emberEffectiveJsonPageStoredProfileJson =>
      'JSON پروفایل ذخیره‌شده';

  @override
  String emberEffectiveJsonPageFrom(String summarizeChangeValue) {
    return 'از: $summarizeChangeValue';
  }

  @override
  String emberEffectiveJsonPageTo(String summarizeChangeValue) {
    return 'به: $summarizeChangeValue';
  }

  @override
  String emberEffectiveJsonPageReason(String reason) {
    return 'دلیل: $reason';
  }

  @override
  String get emberAccountsAccountsAreSavedBut =>
      'حساب‌ها ذخیره شده‌اند، اما همه خاموش‌اند';

  @override
  String get emberAccountsTheMozillaCoreIs =>
      'هستهٔ Mozilla هنوز آماده نیست — لحظه‌ای دیگر دوباره تلاش کنید.';

  @override
  String get emberAccountsTurnedOff => 'خاموش شد';

  @override
  String emberAccountsRemoveTheAccountSigns(String email) {
    return '$email حذف شود؟ حساب روی این دستگاه از سیستم خارج می‌شود.';
  }

  @override
  String get emberAccountsTurnOff => 'خاموش کردن';

  @override
  String get emberAccountsTurnOn => 'روشن کردن';

  @override
  String get emberAccountsQuotaNotReadYet =>
      'سهمیه هنوز خوانده نشده است — آن را از منوی ⋯ تازه کنید.';

  @override
  String get emberAccountsUnlimitedPlan => 'طرح نامحدود';

  @override
  String emberAccountsOfUsed(
    String fmtGigabytes,
    String fmtGigabytes2,
    String value,
  ) {
    return '$fmtGigabytes از $fmtGigabytes2 استفاده شد$value';
  }

  @override
  String get emberAccountsARefreshOfThis =>
      'یک تازه‌سازی این اشتراک می‌تواند پیکربندی‌های حذف‌شده را برگرداند.';

  @override
  String emberAccountsRemovedConfig(String latDigits, String value) {
    return '$latDigits پیکربندی$value حذف شد';
  }

  @override
  String emberAccountsDeleteAndRemoveIts(String name) {
    return '«$name» حذف شود و پیکربندی‌هایش حذف شوند؟ این کار برگشت‌ناپذیر است.';
  }

  @override
  String get emberAccountsSubscriptionUrlCopied => 'URL اشتراک کپی شد';

  @override
  String get emberAccountsThisGroupHasNo =>
      'این گروه پیکربندی‌ای برای خروجی ندارد';

  @override
  String emberAccountsExportedToTheClipboard(String latDigits, String value) {
    return '$latDigits $value به کلیپ‌بورد خروجی گرفته شد';
  }

  @override
  String emberAccountsAllSubscriptionsUpdated(String latDigits) {
    return 'همهٔ $latDigits اشتراک به‌روز شدند';
  }

  @override
  String emberAccountsUpdatedFailed(String latDigits, String latDigits2) {
    return '$latDigits به‌روز شد، $latDigits2 ناموفق بود';
  }

  @override
  String get emberAccountsAdd => '+ افزودن';

  @override
  String get emberAccountsUpdatedJustNow => 'همین حالا به‌روز شد';

  @override
  String emberAccountsUpdatedMinAgo(String latDigits) {
    return '$latDigits دقیقه پیش به‌روز شد';
  }

  @override
  String emberAccountsUpdatedHAgo(String latDigits) {
    return '$latDigits ساعت پیش به‌روز شد';
  }

  @override
  String emberAccountsUpdatedDAgo(String latDigits) {
    return '$latDigits روز پیش به‌روز شد';
  }

  @override
  String emberAccountsNodes(String latDigits) {
    return '$latDigits گره';
  }

  @override
  String get emberAccountsKeepOnlyTheFastestu2026 => 'فقط سریع‌ترین‌ها بمانند…';

  @override
  String get emberAccountsShareAsQrCode => 'اشتراک‌گذاری به‌صورت کد QR';

  @override
  String get emberAccountsEditSubscriptionu2026 => 'ویرایش اشتراک…';

  @override
  String get emberAccountsCopySubscriptionUrl => 'کپی URL اشتراک';

  @override
  String get emberAccountsExportThisGroup => 'خروجی این گروه…';

  @override
  String get emberAccountsNoWorkingNodesEvery =>
      'گره کارایی نیست — هر پیکربندی آزموده‌شده ناموفق بود';

  @override
  String emberAccountsOfTestedNodesWorking(
    String latDigits,
    String latDigits2,
  ) {
    return '$latDigits از $latDigits2 گره آزموده‌شده کار می‌کنند';
  }

  @override
  String get emberAccountsExpiresToday => 'امروز منقضی می‌شود';

  @override
  String emberAccountsOfUsedLeft(
    String fmtBytes,
    String fmtBytes2,
    String fmtBytes3,
    String value,
  ) {
    return '$fmtBytes از $fmtBytes2 استفاده شد · $fmtBytes3 باقی‌مانده$value';
  }

  @override
  String get emberAccountsRunningLowRenewOr =>
      'در حال اتمام است — پیش از تمام شدن تمدید یا تعویض کنید.';

  @override
  String emberAccountsExpires(String value) {
    return 'انقضا $value';
  }

  @override
  String get emberAccountsUpdate => 'به‌روزرسانی';

  @override
  String get emberAccountsPrune => 'هرس';

  @override
  String get emberAccountsBalancer => 'متوازن‌ساز';

  @override
  String get emberAccountsThisSubscriptionAddressUses =>
      'این نشانی اشتراک از http ساده استفاده می‌کند، نه https. خود نشانی یک کلید خصوصی است و هر کسی در مسیر شبکه — از جمله اپراتور — می‌تواند آن و پیکربندی‌هایی را که برمی‌گرداند بخواند یا جایگزین کند. فقط اگر به شبکه‌ای که روی آن هستید اعتماد دارید اضافه کنید.';

  @override
  String get emberAccountsEditSubscription => 'ویرایش اشتراک';

  @override
  String get emberAccountsAdvancedU25b4 => 'پیشرفته ▴';

  @override
  String get emberAccountsAdvancedU25be => 'پیشرفته ▾';

  @override
  String get emberAccountsDeviceIdHwidOnly =>
      'شناسهٔ دستگاه (HWID) — فقط اگر پنل یکی خواست';

  @override
  String get emberAccountsFallbackUrlTriedWhen =>
      'URL جایگزین — وقتی اصلی ناموفق شد امتحان می‌شود';

  @override
  String get emberAccountsExtraHeadersOnePer =>
      'هدرهای اضافی — در هر خط یکی، Name: value';

  @override
  String get emberAccountsCertificatePinSha256 =>
      'پین گواهی (SHA-256) — اختیاری';

  @override
  String get emberAccountsProviderDnsForThis =>
      'DNS ارائه‌دهنده — برای نام سرورهای این اشتراک (اختیاری)';

  @override
  String emberAccountsCertificateSha256(String offeredPin) {
    return 'SHA-256 گواهی: $offeredPin';
  }

  @override
  String get emberAccountsTrustThisCertificateAnd =>
      'به این گواهی اعتماد کن و دوباره تلاش کن';

  @override
  String get emberAccountsSubscriptionUpdated => 'اشتراک به‌روز شد';

  @override
  String get emberAccountsFreeVerifiedPoolsV2go =>
      'استخرهای تأییدشدهٔ رایگان (v2go)';

  @override
  String get emberAccountsPublicConfigsTheV2go =>
      'پیکربندی‌های عمومی‌ای که پروژهٔ v2go هر ساعت زنده می‌آزماید و فقط تا وقتی ترافیک حمل می‌کنند دوباره منتشر می‌کند. سرورها متعلق به اشخاص ثالث ناشناخته‌اند — برای آنلاین شدن خوب‌اند، هرگز برای چیز خصوصی نه. روی یکی بزنید تا فرم پر شود؛ تا تأیید نکنید چیزی اضافه نمی‌شود.';

  @override
  String get emberAccountsV2goU2014 => 'v2go — ';

  @override
  String get emberAccountsSaveChanges => 'ذخیرهٔ تغییرات';

  @override
  String get emberAccountsEnterTheSubscriptionUrl =>
      'ابتدا URL اشتراک را وارد کنید.';

  @override
  String get emberLogsPageLogs => 'گزارش‌ها';

  @override
  String get emberLogsPageV2rayWireguard => 'V2Ray و WireGuard';

  @override
  String get emberLogsPageCoreLogTunnelLog =>
      'گزارش هسته، گزارش تونل و رکورد خرابی بومی';

  @override
  String get emberLogsPageSessionLogAndConnection => 'گزارش نشست و رد اتصال';

  @override
  String get emberLogsPageCoreLog => 'گزارش هسته';

  @override
  String get emberLogsPageDiagnosticsPull => 'کشیدن عیب‌یابی';

  @override
  String get emberLogsPagePullDiagnosticsByQr => 'کشیدن عیب‌یابی با کد QR';

  @override
  String get emberLogsPageServeTheProblemReport =>
      'گزارش مشکل را روی این شبکه پشت یک کد یکبارمصرف سرو بده — بدون گزارش خام';

  @override
  String get emberLogsPageIfTheAppOr =>
      'اگر برنامه یا یک موتور بد رفتار کرد، گزارش V2Ray و WireGuard اولین جایی است که باید نگاه کرد — هر وقت رکورد خرابی بومی‌ای نوشته شده باشد با آن پایان می‌یابد.';

  @override
  String get emberSyncPsiphonSettings => 'تنظیمات Psiphon';

  @override
  String get emberSyncTheSyncResponseIs =>
      'پاسخ همگام‌سازی برای پذیرش امن خیلی بزرگ است.';

  @override
  String get emberSyncGithubRejectedTheToken =>
      'GitHub توکن را رد کرد. بررسی کنید یک توکن دسترسی شخصی با دامنهٔ «gist» باشد.';

  @override
  String get emberSyncTheSyncGistWas =>
      'gist همگام‌سازی یافت نشد. ابتدا از دستگاهی که پیکربندی‌های شما را دارد push کنید.';

  @override
  String emberSyncGithubAnsweredWithAn(String status) {
    return 'GitHub با یک خطا پاسخ داد ($status).';
  }

  @override
  String get emberSyncPasteAGithubToken => 'ابتدا یک توکن GitHub بچسبانید.';

  @override
  String get emberSyncRalysndEmberEncryptedConfig =>
      'Ralysnd Ember — همگام‌سازی رمزگذاری‌شدهٔ پیکربندی';

  @override
  String get emberSyncCouldNotReachGithub =>
      'به GitHub نرسید. اتصال را بررسی کنید و دوباره تلاش کنید.';

  @override
  String get emberSyncNoSyncGistIs =>
      'هنوز gist همگام‌سازی‌ای روی این دستگاه تنظیم نشده است. ابتدا از دستگاه دیگری push کنید، یا شناسهٔ gist آن را در زیر بچسبانید.';

  @override
  String get emberSyncTheGistHoldsNo => 'gist هیچ فایل پشتیبان Emberای ندارد.';

  @override
  String get emberSyncTheBackupCouldNot =>
      'پشتیبان باز نشد — گذرواژهٔ همگام‌سازی اشتباه است، یا فایل آسیب دیده است.';

  @override
  String get emberSyncSomethingWentWrongTry =>
      'چیزی اشتباه شد. دوباره تلاش کنید.';

  @override
  String get emberSyncYourConfigsSubscriptionsAnd =>
      'پیکربندی‌ها، اشتراک‌ها و تنظیمات V2Ray شما، رمزگذاری‌شده با گذرواژه‌ای که فقط شما می‌دانید، در یک gist مخفی در حساب GitHub خودتان ذخیره شده است. از یک دستگاه push کنید، روی دیگری pull کنید. گذرواژه هرگز ذخیره نمی‌شود؛ توکن در خزانهٔ امن keystore این دستگاه نگه داشته می‌شود و فقط به api.github.com فرستاده می‌شود.';

  @override
  String get emberSyncOpenvpnProfilesPsiphonSettings =>
      'پروفایل‌های OpenVPN، تنظیمات Psiphon و گزینه‌های WARP/MASQUE نیز سفر می‌کنند. آنچه هرگز سفر نمی‌کند: نام‌های کاربری و گذرواژه‌های OpenVPN (در خزانهٔ هر دستگاه می‌مانند)، حساب Mozilla و گذرنامه و تنظیمات هسته، هویت Aether و نتایج اسکن، فهرست سرور Lantern، پروفایل OpenVPN انتخاب‌شده، تاریخچهٔ ترافیک، گزارش باتری و توکن GitHub.';

  @override
  String get emberSyncGithubTokenGistScope => 'توکن GitHub (دامنهٔ gist)';

  @override
  String get emberSyncTheSecureVaultRefused =>
      'خزانهٔ امن این توکن را رد کرد — ذخیره نشده است و در اجرای بعدی از بین می‌رود. دوباره بچسبانیدش.';

  @override
  String get emberSyncGistIdSetBy => 'شناسهٔ gist (با اولین push تنظیم می‌شود)';

  @override
  String get emberSyncPasteAGistId =>
      'یک شناسهٔ gist بچسبانید تا از آن pull کنید';

  @override
  String get emberSyncSyncPassword => 'گذرواژهٔ همگام‌سازی';

  @override
  String get emberSyncTheSamePasswordOn => 'همان گذرواژه روی هر دستگاه';

  @override
  String get emberSyncPushToGithub => 'Push به GitHub';

  @override
  String get emberSyncEnterASyncPassword =>
      'ابتدا یک گذرواژهٔ همگام‌سازی وارد کنید.';

  @override
  String get emberSyncTheSavedDataCould =>
      'دادهٔ ذخیره‌شده خوانده نشد، پس چیزی push نشد.';

  @override
  String get emberSyncPushedYourOtherDevices =>
      'Push شد. دستگاه‌های دیگر شما اکنون می‌توانند pull کنند.';

  @override
  String get emberSyncPullFromGithub => 'Pull از GitHub';

  @override
  String get emberSyncReplaceThisDeviceS =>
      'پیکربندی‌های این دستگاه جایگزین شوند؟';

  @override
  String get emberSyncPullingReplacesTheConfigs =>
      'Pull کردن پیکربندی‌ها، اشتراک‌ها و تنظیمات V2Ray روی این دستگاه را با نسخهٔ همگام‌شده جایگزین می‌کند.';

  @override
  String get emberSyncPulledAndRestored => 'Pull و بازیابی شد.';

  @override
  String emberSyncPulledAndRestoredBut(String value) {
    return 'Pull و بازیابی شد — اما این بخش‌ها اعمال نشدند: $value.';
  }

  @override
  String get emberSyncTheSyncedFileIs =>
      'فایل همگام‌شده پشتیبانی نیست که این ساخت بتواند بخواند.';

  @override
  String emberSyncLastSync(String _syncStamp) {
    return 'آخرین همگام‌سازی: $_syncStamp';
  }

  @override
  String emberUpdaterBuild(String build) {
    return 'ساخت $build';
  }

  @override
  String emberUpdaterRelease(String tag) {
    return 'نسخهٔ $tag';
  }

  @override
  String get emberUpdaterNoUpdateInformationCame =>
      'اطلاعات به‌روزرسانی‌ای از GitHub برنگشت. بعداً دوباره تلاش کنید.';

  @override
  String get emberUpdaterThisAppSOwn =>
      'شمارهٔ ساخت خود این برنامه خوانده نشد، پس بررسی نمی‌تواند بگوید به‌روزرسانی‌ای وجود دارد یا نه.';

  @override
  String get emberUpdaterCouldNotReachGithub =>
      'به GitHub نرسید. اتصال را بررسی کنید و دوباره تلاش کنید.';

  @override
  String get emberUpdaterGithubTookTooLong =>
      'GitHub خیلی طول کشید تا پاسخ دهد. دوباره تلاش کنید.';

  @override
  String get emberUpdaterTheUpdateCheckFailed =>
      'بررسی به‌روزرسانی ناموفق بود. دوباره تلاش کنید.';

  @override
  String get emberUpdaterFeedAnsweredWithAn => 'فید با یک خطا پاسخ داد';

  @override
  String get emberUpdaterFeedResponseTooLarge => 'پاسخ فید خیلی بزرگ است';

  @override
  String get emberUpdaterTheDownloadAddressWas => 'نشانی دانلود رد شد';

  @override
  String get emberUpdaterDownloadAnsweredWithAn => 'دانلود با یک خطا پاسخ داد';

  @override
  String get emberUpdaterTheUpdateSDownload =>
      'نشانی دانلود به‌روزرسانی یک نشانی GitHub نبود، پس رد شد.';

  @override
  String get emberUpdaterTheDownloadGrewPast =>
      'دانلود از اندازهٔ نسخه گذشت و دور انداخته شد.';

  @override
  String get emberUpdaterTheDownloadWasIncomplete =>
      'دانلود ناقص بود — بخش گرفته‌شده نگه داشته می‌شود و دانلود آن را ازسر می‌گیرد.';

  @override
  String get emberUpdaterTheDownloadedUpdateDid =>
      'به‌روزرسانی دانلودشده با چکسامی که فید برای آن منتشر کرده بود تطابق نکرد، پس دور انداخته شد. دوباره تلاش کنید.';

  @override
  String get emberUpdaterTheDownloadedUpdateWas =>
      'به‌روزرسانی دانلودشده با کلید انتشار این برنامه امضا نشده بود، پس دور انداخته شد. از نسخه‌های این برنامه نیامده بود.';

  @override
  String get emberUpdaterTheDownloadWasInterrupted =>
      'دانلود قطع شد. اتصال را بررسی کنید و دوباره تلاش کنید — بخش گرفته‌شده نگه داشته می‌شود و دانلود آن را ازسر می‌گیرد.';

  @override
  String get emberUpdaterTheDownloadStalledAnd =>
      'دانلود گیر کرد و متوقف شد. بخش گرفته‌شده نگه داشته می‌شود و دانلود آن را ازسر می‌گیرد.';

  @override
  String get emberUpdaterTheDownloadFailedThe =>
      'دانلود ناموفق بود. بخش گرفته‌شده نگه داشته می‌شود و دانلود آن را ازسر می‌گیرد.';

  @override
  String get emberUpdaterTheDownloadedFileNo =>
      'فایل دانلودشده دیگر با چکسامی که فید برای آن منتشر کرده بود تطابق نمی‌کند، پس به‌جای نصب دور انداخته شد. دوباره دانلودش کنید.';

  @override
  String get emberUpdaterAndroidCouldNotOpen =>
      'اندروید نتوانست نصب‌کننده را باز کند. فایل دانلودشده نگه داشته می‌شود — دوباره تلاش کنید.';

  @override
  String get emberEmergencyTryAV2rayConfig => 'یک پیکربندی V2Ray را امتحان کن';

  @override
  String get emberSmartGroupsPageProtocolIs => 'پروتکل هست';

  @override
  String get emberSmartGroupsPageNameContains => 'نام شامل است';

  @override
  String get emberSmartGroupsPageServerContains => 'سرور شامل است';

  @override
  String get emberSmartGroupsPageSubscriptionNameContains =>
      'نام اشتراک شامل است';

  @override
  String get emberSmartGroupsPageLatencyAtMostMs => 'تأخیر حداکثر (میلی‌ثانیه)';

  @override
  String get emberAutomationVerdictPresent => 'حاضر';

  @override
  String get emberAutomationVerdictAbsent => 'غایب';

  @override
  String get emberAutomationVerdictDifferent => 'متفاوت';

  @override
  String get emberDpiLabPageIntroShort =>
      'در یک شبکه فیلترشده، شکل دست‌دهی TLS تعیین می‌کند که یک پیکربندی وصل شود یا نه. آزمایشگاه راهبردهای انتخاب‌شده‌تان را با کاوش‌های سریع می‌آزماید؛ فقط بررسی واقعی یکی را تأیید می‌کند.';

  @override
  String get emberDpiLabPageIntroFull =>
      'در یک شبکه فیلترشده، شکل دست‌دهی TLS یک پیکربندی می‌تواند تعیین کند که وصل شود یا نه. آزمایشگاه راهبردهایی را که انتخاب می‌کنید با کاوش‌های سریع روی همین شبکه می‌آزماید — هیچ‌یک از انتخاب‌شده‌ها رد نمی‌شوند، حتی پس از آنکه یکی کار کرد — و یک راهبرد فقط با بررسی واقعی تأیید می‌شود: بار شدن YouTube از طریق تونل. هر کدام که پاسخ داد می‌تواند برای این شبکه به خاطر سپرده شود. بدون TLS، فقط Stock، نویز TCP و حالت‌های سطح بایتی موتور Zapret کاربرد دارند.';

  @override
  String get emberDpiLabPageSeeDiagnostics => 'به عیب‌یابی مراجعه کنید';

  @override
  String emberDpiLabPageWithExit(String country) {
    return ' با خروجی $country';
  }

  @override
  String emberDpiLabPageCandidateLine(
    String label,
    String ms,
    String profile,
    String age,
  ) {
    return '$label · $ms میلی‌ثانیه · از طریق $profile · $age';
  }

  @override
  String emberDpiLabPageUpdatedSuffix(String age) {
    return ' · به‌روزرسانی $age';
  }

  @override
  String emberDpiLabPageExitSuffix(String country) {
    return ' · خروجی $country';
  }

  @override
  String emberSenpaiPageFailedRealCheckSuffix(String count) {
    return '، $count در بررسی واقعی رد شدند';
  }

  @override
  String emberSenpaiPageUncheckedSuffix(String count) {
    return '، $count قابل بررسی نبودند';
  }

  @override
  String get emberSenpaiPageResumableSuffix => ' · قابل ادامه';

  @override
  String get emberSenpaiPageStoppedByYouSuffix => ' · توسط شما متوقف شد';

  @override
  String emberSenpaiPageColoSuffix(String colo) {
    return ' · $colo';
  }

  @override
  String emberSenpaiPageSpeedSuffix(String mbps) {
    return ' · $mbps مگابیت‌برثانیه';
  }

  @override
  String get emberSenpaiPageSpeedFailedSuffix => ' · سرعت ناموفق';

  @override
  String emberSenpaiPageRowLine(String ms, String colo, String speed) {
    return '$ms میلی‌ثانیه$colo$speed';
  }

  @override
  String emberCfScannerPageProbedLine(String done, String total, String found) {
    return '$done/$total کاوش شد · $found پاسخ‌گو';
  }

  @override
  String get emberAccountsAccountLabel => 'حساب';

  @override
  String get emberAccountsManageLabel => 'مدیریت';

  @override
  String get emberAccountsStatusLabel => 'وضعیت';

  @override
  String get emberAccountsRemainingLabel => 'باقی‌مانده';

  @override
  String emberAccountsResetsSuffix(String date) {
    return ' · بازنشانی $date';
  }

  @override
  String emberAccountsExpiresSuffix(String date) {
    return ' · انقضا $date';
  }

  @override
  String emberAetherPagesLocalProxySocks(String port) {
    return 'پروکسی محلی  SOCKS 127.0.0.1:$port';
  }

  @override
  String emberAetherPagesPinnedEndpointSuffix(String peer) {
    return '؛ یک پایانه پین‌شده ($peer) اسکن را دور می‌زند';
  }

  @override
  String get emberAssistantPageNotMeasured => 'اندازه‌گیری نشده';

  @override
  String get emberAssistantPageActiveSuffix => ' (فعال)';

  @override
  String emberBatteryReportAboutPerHour(String value) {
    return ' · حدود $value٪ در ساعت';
  }

  @override
  String get emberOlcrtcSettingsPageDnsHint =>
      'مثلاً 8.8.8.8:53 — توسط خود کلاینت استفاده می‌شود';

  @override
  String emberPairingSkippedSuffix(String count) {
    return ' ($count رد شد)';
  }

  @override
  String emberPairingSectionsNotApplied(String sections) {
    return ' این بخش‌ها اعمال نشدند: $sections.';
  }

  @override
  String get emberChainBuilderPageConfigGone => '(پیکربندی حذف شده)';

  @override
  String get emberDnsttSettingsPageDelegatedHint =>
      'مثلاً t.example.com (به سرور شما واگذار شده)';

  @override
  String get emberAboutPageGithub => 'GitHub';

  @override
  String emberAboutPageText(String value) {
    return '$value';
  }

  @override
  String emberAccountsPageText(String position) {
    return '$position';
  }

  @override
  String emberAppText(String needsAttention) {
    return '$needsAttention';
  }

  @override
  String get emberBrowserSigninPageSignInWithMozilla => 'ورود با Mozilla';

  @override
  String get emberBrowserSigninPageTheSignInPage =>
      'صفحه ورود بار نشد. اتصال را بررسی کنید و دوباره تلاش کنید.';

  @override
  String emberBypassAppsPageNoAppsMatch(String q) {
    return 'هیچ برنامه‌ای با «$q» هم‌خوان نیست.';
  }

  @override
  String get emberBypassAppsPageTheInstalledAppsCould =>
      'برنامه‌های نصب‌شده بار نشدند.';

  @override
  String emberConnectionsViewDownUp(String formatBytes, String formatBytes2) {
    return 'دریافت $formatBytes · ارسال $formatBytes2';
  }

  @override
  String emberConnectionsViewS(String inSeconds) {
    return '$inSecondsثانیه';
  }

  @override
  String emberConnectionsViewText(String formatTime, String value) {
    return '$formatTime:$value';
  }

  @override
  String emberConnectionsViewText2(String inHours, String two, String two2) {
    return '$inHours:$two:$two2';
  }

  @override
  String emberConnectionsViewText3(String inMinutes, String two) {
    return '$inMinutes:$two';
  }

  @override
  String emberFormatText(String day, String value) {
    return '$day $value';
  }

  @override
  String emberFormatText4(String value, String formatTime) {
    return '$value $formatTime';
  }

  @override
  String emberFormatText7(
    String year,
    String month,
    String day,
    String formatTime,
  ) {
    return '$year/$month/$day $formatTime';
  }

  @override
  String get emberLogsPageClearTheLogLines =>
      'خط‌های گزارش نمایش‌داده‌شده پاک شوند؟';

  @override
  String get emberLogsPageNoLinesMatchThe => 'هیچ خطی با فیلتر هم‌خوان نیست.';

  @override
  String emberLogsPageText(String formatTime, String value) {
    return '$formatTime:$value  ';
  }

  @override
  String emberLogsPageText3(String value) {
    return '$value  ';
  }

  @override
  String emberOverviewPageText2(String modeProxyOnly, String ltr) {
    return '$modeProxyOnly $ltr';
  }

  @override
  String emberOverviewPageText3(String proxyServiceActive, String listen) {
    return '$proxyServiceActive · $listen';
  }

  @override
  String emberOverviewPageText4(String publicIp, String ltr) {
    return '$publicIp $ltr';
  }

  @override
  String emberOverviewPageText5(String realDelay, String testConnection) {
    return '$realDelay · $testConnection';
  }

  @override
  String emberOverviewPageText6(String value) {
    return '$value٪';
  }

  @override
  String emberQuickPresetsNoConfigYetRun(String what) {
    return 'هنوز هیچ پیکربندی $what نیست — ابتدا «آزمون همه» را اجرا کنید';
  }

  @override
  String get emberQuickPresetsNoPeerOfThat =>
      'هیچ همتای آن پیکربندی ترافیکی حمل نکرد.';

  @override
  String get emberQuickPresetsOneTapNoList => 'یک لمس، بدون جست‌وجو در فهرست.';

  @override
  String get emberQuickPresetsQuickConnect => 'اتصال سریع';

  @override
  String get emberQuickPresetsThatConfigCouldNot =>
      'آن پیکربندی شروع نشد — امتحان کردن دیگری امن است.';

  @override
  String emberSandboxTestSheet3Probes(String latDigits) {
    return '$latDigits/3 کاوش';
  }

  @override
  String get emberSandboxTestSheetConnectionHold => 'نگه‌داشتن اتصال';

  @override
  String emberSandboxTestSheetMs(String latDigits) {
    return '$latDigits میلی‌ثانیه';
  }

  @override
  String emberSandboxTestSheetMs2(String ms, String ms2, String ms3) {
    return '$ms · $ms2 · $ms3 میلی‌ثانیه';
  }

  @override
  String get emberServiceCheckSheetIsolatedTestTheLive =>
      'آزمون جداگانه — تونل فعال دست‌نخورده می‌ماند.';

  @override
  String emberServiceCheckSheetMs(String latDigits, String latDigits2) {
    return '$latDigits میلی‌ثانیه · $latDigits2';
  }

  @override
  String get emberServiceCheckSheetNoAnswer => 'بدون پاسخ';

  @override
  String get emberServiceCheckSheetNoServicesWereChecked =>
      'هیچ سرویسی بررسی نشد.';

  @override
  String get emberServiceCheckSheetServicesThroughThisNode =>
      'سرویس‌ها از طریق این گره';

  @override
  String get emberSettingsPageHidePassword => 'پنهان کردن گذرواژه';

  @override
  String get emberSettingsPageShowPassword => 'نمایش گذرواژه';

  @override
  String emberSettingsPageText(String value) {
    return '+$value';
  }

  @override
  String emberSettingsPageText2(String dnsAnswer, String error) {
    return '$dnsAnswer $error';
  }

  @override
  String emberSettingsPageText3(String dnsAnswer, String ltr) {
    return '$dnsAnswer $ltr';
  }

  @override
  String emberSettingsPageText4(String dnsNetworkAnswer, String ltr) {
    return '$dnsNetworkAnswer $ltr';
  }

  @override
  String emberSettingsPageText5(String portOf) {
    return '$portOf';
  }

  @override
  String emberSettingsPageText6(String resolved) {
    return '→ $resolved';
  }

  @override
  String get emberSettingsPageTheSettingsCouldNot => 'تنظیمات بار نشدند.';

  @override
  String get emberSigninDialogFinishTheSignIn =>
      'ورود را در صفحه Mozilla در پنجره مرورگر کامل کنید.';

  @override
  String get emberSigninDialogMozillaSPageAsks =>
      'صفحه Mozilla همه‌چیز را می‌خواهد، از جمله هر کد امنیتی — اینجا چیزی تایپ نمی‌شود.';

  @override
  String get emberSigninDialogOpenTheSignIn => 'باز کردن صفحه ورود';

  @override
  String get emberSigninDialogOrWithYourPassword => 'یا با گذرواژه‌تان';

  @override
  String get emberSigninDialogSignInWithBrowser => 'ورود با مرورگر';

  @override
  String get emberSigninDialogSignInWithBrowser2 => 'در عوض ورود با مرورگر';

  @override
  String get emberQuickPresetsNoConfigIsSelected =>
      'هیچ پیکربندی‌ای انتخاب نشده است.';

  @override
  String get emberQuickPresetsThatConfigCannotRun =>
      'آن پیکربندی روی این بیلد اجرا نمی‌شود.';

  @override
  String get emberQuickPresetsThatConfigNeedsThe =>
      'آن پیکربندی به دروازه شبکه نیاز دارد و این شبکه هیچ دروازه‌ای ندارد.';

  @override
  String get emberLabelRunning => 'در حال اجرا';

  @override
  String get emberLabelUnverified => 'تأییدنشده';

  @override
  String get emberLabelConfig => 'پیکربندی';

  @override
  String get emberLabelNode => 'گره';

  @override
  String get emberLabelExit => 'خروجی';

  @override
  String get emberLabelSort => 'مرتب‌سازی';

  @override
  String get emberLabelTesting => 'در حال آزمون';

  @override
  String get emberLabelOrder => 'ترتیب';

  @override
  String get emberLabelTriggers => 'محرک‌ها';

  @override
  String get emberLabelAutoConnect => 'اتصال خودکار';

  @override
  String get emberLabelStop => 'توقف';

  @override
  String get emberLabelStopping => 'در حال توقف…';

  @override
  String get emberLabelBack => 'بازگشت';

  @override
  String get emberLabelRemember => 'به خاطر سپردن';

  @override
  String get emberLabelWorks => 'کار می‌کند';

  @override
  String get emberLabelEffective => 'مؤثر';

  @override
  String get emberLabelOriginal => 'اصلی';

  @override
  String get emberLabelExpired => 'منقضی‌شده';

  @override
  String get emberLabelAssistant => 'دستیار';

  @override
  String get emberLabelEndpoint => 'پایانه';

  @override
  String get emberLabelPrepare => 'آماده‌سازی';

  @override
  String get emberLabelAutoReconnect => 'اتصال دوباره خودکار';

  @override
  String get emberLabelUsername => 'نام کاربری';

  @override
  String get emberLabelStable => 'پایدار';

  @override
  String get emberLabelBeta => 'بتا';

  @override
  String get emberLabelQuarantine => 'قرنطینه';

  @override
  String get emberLabelPull => 'کشیدن';

  @override
  String get emberLabelKeep => 'نگه داشتن';

  @override
  String get emberLabelTested => 'آزموده‌شده';

  @override
  String get emberLabelQuarantined => 'قرنطینه‌شده';

  @override
  String get emberLabelStopped => 'متوقف شد.';

  @override
  String get emberLabelSmart => 'هوشمند';

  @override
  String get emberLabelPrivate => 'خصوصی';

  @override
  String get emberLabelCall => 'تماس';

  @override
  String get emberLabelProvider => 'ارائه‌دهنده';

  @override
  String get emberLabelRoom => 'اتاق';

  @override
  String get emberLabelClient => 'کلاینت';

  @override
  String get emberLabelResolver => 'حل‌کننده';

  @override
  String get emberLabelReEnter => 'ورود دوباره';

  @override
  String get emberLabelReplace => 'جایگزینی';

  @override
  String get emberLabelPrevious => 'قبلی';

  @override
  String get emberLabelNext => 'بعدی';

  @override
  String get emberLabelKeepAlive => 'زنده نگه داشتن';

  @override
  String get emberLabelDiagnostics => 'عیب‌یابی';

  @override
  String get emberLabelDelay => 'تأخیر';

  @override
  String get emberLabelUpload => 'ارسال';

  @override
  String get emberLabelFlow => 'جریان';

  @override
  String get emberLabelHost => 'میزبان';

  @override
  String get emberLabelFingerprint => 'اثر انگشت';

  @override
  String get emberLabelUser => 'کاربر';

  @override
  String get emberLabelObfs => 'مبهم‌سازی';

  @override
  String get emberLabelAntiFilter => 'ضد فیلتر';

  @override
  String get emberLabelConditions => 'شرایط';

  @override
  String get emberLabelWorkers => 'کارگرها';

  @override
  String get emberLabelResume => 'ادامه';

  @override
  String get emberLabelReachable => 'در دسترس';

  @override
  String get emberLabelMilliseconds => 'میلی‌ثانیه';

  @override
  String get emberLabelLabel => 'برچسب';

  @override
  String get emberLabelWarning => 'هشدار';

  @override
  String get emberLabelDebug => 'اشکال‌زدایی';

  @override
  String get emberLabelEndpoints => 'پایانه‌ها';

  @override
  String get emberLabelBoth => 'هر دو';

  @override
  String get emberLabelDefault => 'پیش‌فرض';

  @override
  String get emberLabelFirewall => 'دیوار آتش';

  @override
  String get emberLabelAggressive => 'تهاجمی';

  @override
  String get emberLabelBalanced => 'متعادل';

  @override
  String get emberLabelThorough => 'کامل';

  @override
  String get emberLabelStealth => 'پنهان';

  @override
  String get emberLabelIronclad => 'آهنین';

  @override
  String get emberLabelTurbo => 'توربو';

  @override
  String get emberLabelPrivacy => 'حریم خصوصی';

  @override
  String get emberLabelIdentity => 'هویت';

  @override
  String get emberLabelObfuscation => 'مبهم‌سازی';

  @override
  String get emberLabelPerformance => 'کارایی';

  @override
  String get emberLabelRandom => 'تصادفی';

  @override
  String get emberLabelDual => 'دوگانه';

  @override
  String get emberLabelReset => 'بازنشانی';

  @override
  String get emberLabelReload => 'بارگذاری دوباره';

  @override
  String get emberLabelRefresh => 'تازه‌سازی';

  @override
  String get emberLabelSubscription => 'اشتراک';

  @override
  String get emberLabelPinned => 'سنجاق‌شده';

  @override
  String get emberLabelPanel => 'پنل';

  @override
  String get emberLabelReconnect => 'اتصال دوباره';

  @override
  String get emberLabelRotate => 'چرخش';

  @override
  String get emberLabelSaving => 'در حال ذخیره…';

  @override
  String get emberLabelAuto => 'خودکار';

  @override
  String get emberLabelRoute => 'مسیر';

  @override
  String get emberLabelNumber => 'عدد';

  @override
  String get emberLabelOn => 'روشن';

  @override
  String get emberLabelApply => 'اعمال';

  @override
  String get emberDailyReportProblemConnectFailure => 'خطای اتصال';

  @override
  String get emberDailyReportProblemProofUnverified => 'پذیرش بدون اثبات';

  @override
  String get emberDailyReportProblemDnsFailure => 'خطای وضوح‌یابی DNS';

  @override
  String get emberDailyReportProblemHandshakeTimeout => 'پایان مهلت دست‌دهی';

  @override
  String get emberDailyReportProblemCoreStartFailure => 'خطای راه‌اندازی هسته';

  @override
  String get emberDailyReportProblemPreviousSessionCrash =>
      'نشست قبلی به‌طور ناگهانی پایان یافت';

  @override
  String get emberDailyReportProblemImportRejection => 'واردکردن رد شد';

  @override
  String get emberDailyReportProblemSidecarFailure => 'خطای راه‌اندازی سایدکار';

  @override
  String get emberDailyReportProblemRegionhopLockout => 'قفل‌شدن پنل RegionHop';

  @override
  String get emberDailyReportProblemLeakWarning => 'نشت احتمالی ترافیک';

  @override
  String get emberFilteringProbeUdpTraffic => 'ترافیک UDP';

  @override
  String get emberFilteringProbeDnsAnswers => 'پاسخ‌های DNS';

  @override
  String emberFilteringProbeSniName(String host) {
    return 'SNI: $host';
  }

  @override
  String emberFilteringProbeUdpOk(String ms) {
    return 'یک پرس‌وجوی DNS به 8.8.8.8 روی UDP در $ms میلی‌ثانیه پاسخ گرفت.';
  }

  @override
  String get emberFilteringProbeUdpBlocked =>
      'به پرس‌وجوی DNS روی UDP پاسخی نرسید — UDP در این شبکه پالایش یا حذف می‌شود، پس تونل‌های مبتنی بر UDP اینجا به مشکل می‌خورند.';

  @override
  String get emberFilteringProbeDnsInconclusive =>
      'یکی از دو جست‌وجو شکست خورد، پس پاسخ‌ها در این شبکه قابل مقایسه نیستند.';

  @override
  String get emberFilteringProbeDnsOk =>
      'ریزولور سیستم و یک ریزولور پاک DoH دربارهٔ www.google.com هم‌نظرند.';

  @override
  String emberFilteringProbeDnsDifferent(String addresses) {
    return 'ریزولور سیستم به www.google.com با نشانی‌هایی پاسخ می‌دهد که یک ریزولور پاک هرگز برنمی‌گرداند ($addresses) — DNS اینجا رهگیری یا مسموم می‌شود.';
  }

  @override
  String emberFilteringProbeSniOk(String host, String ms) {
    return 'دست‌دهی TLS با نام $host در $ms میلی‌ثانیه کامل شد.';
  }

  @override
  String emberFilteringProbeSniBlocked(String host) {
    return 'دست‌دهی TLS با نام $host شکست خورد — خود نام احتمالاً در این شبکه پالایش می‌شود.';
  }

  @override
  String get emberFilteringProbeIpv6Present =>
      'این دستگاه در این شبکه یک نشانی IPv6 قابل مسیریابی دارد.';

  @override
  String get emberFilteringProbeIpv6Absent =>
      'در این شبکه نشانی IPv6 قابل مسیریابی نیست — فقط IPv4، همان که تونل‌ها فرض می‌کنند.';

  @override
  String get emberAutomationVerdictInconclusive => 'بی‌نتیجه';

  @override
  String get emberWireguardUncoveredIpv6OnlyNote =>
      'پروفایل فقط IPv6 — ترافیک IPv4 بیرون تونل می‌ماند و نشانی IP فعلی شما را نگه می‌دارد.';

  @override
  String get emberWireguardUncoveredIpv4OnlyNote =>
      'پروفایل فقط IPv4 — ترافیک IPv6 بیرون تونل می‌ماند و نشانی IP فعلی شما را نگه می‌دارد.';

  @override
  String get emberWireguardUncoveredIpv6OnlyChip =>
      'فقط IPv6 — IPv4 بیرون می‌ماند';

  @override
  String get emberWireguardUncoveredIpv4OnlyChip =>
      'فقط IPv4 — IPv6 بیرون می‌ماند';

  @override
  String get emberRegionhopConnecting => 'در حال اتصال';

  @override
  String get emberRegionhopFailed => 'ناموفق';

  @override
  String get emberRegionhopStopped => 'متوقف';

  @override
  String get emberRegionhopErrorUnreachable =>
      'پنل در دسترس نیست — سرور و نشانی پنل را بررسی کنید.';

  @override
  String get emberRegionhopErrorNotFound =>
      'پنل در این نشانی پیدا نشد — نشانی کامل پنل، شامل مسیرش، را بچسبانید.';

  @override
  String get emberRegionhopErrorLoginFailed =>
      'ورود به پنل شکست خورد — گذرواژه را بررسی کنید.';

  @override
  String get emberRegionhopErrorLockout =>
      'ورودهای ناموفق زیاد بود — پنل برای 5 دقیقه قفل می‌شود. صبر کنید، سپس یک بار امتحان کنید.';

  @override
  String get emberRegionhopErrorBadResponse =>
      'پنل به‌شکل غیرمنتظره‌ای پاسخ داد.';

  @override
  String get emberRegionhopBlockNoBridge =>
      'پل برای این مکان تنظیم نشده است — خط اعتبارنامه‌اش را بچسبانید.';

  @override
  String get emberRegionhopBlockPortMismatch =>
      'اعتبارنامهٔ پل با پورت پنل برای این مکان تطابق ندارد — خط آخرین تنظیم را بچسبانید.';

  @override
  String get emberRegionhopBlockConnecting => 'تونل هنوز در حال اتصال است…';

  @override
  String get emberRegionhopBlockFailed =>
      'تونل شکست خورد — برای تلاش دوباره آن را شروع کنید.';

  @override
  String get emberRegionhopBlockStopped =>
      'تونل متوقف است — ابتدا آن را شروع کنید.';

  @override
  String emberRegionhopRelayLineShape(String line) {
    return 'خط $line: انتظار «name port user password» می‌رفت.';
  }

  @override
  String emberRegionhopRelayLinePort(String line, String value) {
    return 'خط $line: «$value» یک پورت نیست.';
  }

  @override
  String emberRegionhopRelayLineDuplicate(String line, String name) {
    return 'خط $line: ورودی دومی برای «$name» — ورودی اول برنده است؛ تکراری را حذف کنید.';
  }

  @override
  String get warpCountryTitle => 'کشور وارپ';

  @override
  String get warpCountryAuto => 'خودکار (نزدیک‌ترین)';

  @override
  String get warpCountryFastest => 'سریع‌ترین اندازه‌گیری‌شده';

  @override
  String get warpCountryPinging => 'در حال پینگ…';

  @override
  String get warpCountryNotMeasured => 'اندازه‌گیری نشده';

  @override
  String get warpCountryDead => 'از کار افتاده';

  @override
  String get warpCountryNoIpv6 =>
      'این شبکه مسیر IPv6 ندارد، پس خروجی‌های NAT64 وارپ اینجا قابل اندازه‌گیری یا استفاده نیستند.';

  @override
  String get warpCountryExit => 'خروجی';

  @override
  String get warpCountryCustomGateway => 'درگاه سفارشی';

  @override
  String get warpCountrySelected => 'انتخاب‌شده';

  @override
  String get cloudflareTitle => 'کلادفلر';

  @override
  String get cloudflareAccounts => 'حساب‌ها';

  @override
  String get cloudflareNoAccount => 'هنوز حسابی اضافه نشده است.';

  @override
  String get cloudflareAddAccount => 'افزودن حساب';

  @override
  String get cloudflareEmail => 'ایمیل';

  @override
  String get cloudflareApiToken => 'توکن API';

  @override
  String get cloudflareAddAccountHint =>
      'توکن API یا کلید سراسری حساب کلادفلر خود را وارد کنید. توکن به‌صورت رمزنگاری‌شده ذخیره می‌شود و هرگز نمایش داده نمی‌شود.';

  @override
  String get cloudflareScheme => 'روش احراز هویت';

  @override
  String get cloudflareUnknown => 'نامشخص';

  @override
  String get cloudflareVerified => 'تأییدشده';

  @override
  String get cloudflareUnverified => 'تأییدنشده';

  @override
  String get cloudflareRelayTitle => 'ریلی هویت وارپ';

  @override
  String get cloudflareRelayNotDeployed => 'ریلی هنوز مستقر نشده است.';

  @override
  String get cloudflareVersion => 'نسخه';

  @override
  String get cloudflareDeployRelay => 'استقرار ریلی';

  @override
  String get cloudflareDeployers => 'استقراردهنده‌ها';

  @override
  String get cloudflareNeedAccount => 'برای استقرار، ابتدا یک حساب اضافه کنید.';

  @override
  String get cloudflareUsage => 'مصرف';

  @override
  String get cloudflareNoUsage => 'مصرفی در 7 روز گذشته ثبت نشده است.';

  @override
  String get cloudflareUpdateAvailable => 'به‌روزرسانی موجود است';

  @override
  String get cloudGroupReceivedConfigs => 'کانفیگ‌های دریافتی';

  @override
  String cloudGroupShowAll(int count) {
    return 'همه ($count)';
  }

  @override
  String get cloudGroupShowLess => 'کمتر';

  @override
  String get cloudGroupFooter =>
      'هر گروه را باز کنید تا به V2Ray بفرستید، با آی‌پی تمیز ترکیب کنید یا حذفش کنید. عدد کنار هر ردیف، تعداد کانفیگ‌های آن گروه است.';

  @override
  String get cloudGroupConfigs => 'کانفیگ‌ها';

  @override
  String get cloudGroupSpeedBoost => 'افزایش سرعت';

  @override
  String get cloudGroupCombine => 'ترکیب با آی‌پی ثابت';

  @override
  String get cloudGroupCombineSubtitle =>
      'پیدا کردن آی‌پی تمیز و سوار کردن این کانفیگ‌ها رویش';

  @override
  String get cloudGroupCombineFooter =>
      'این کانفیگ‌ها از هر آدرسی که کلادفلر همان لحظه بدهد بیرون می‌روند. ترکیب یعنی اول آی‌پی‌های تمیز را پیدا کنیم و بعد همین کانفیگ‌ها را روی آن‌ها سوار کنیم — معمولاً چند برابر سریع‌تر. دستیار قدم‌به‌قدم همراهتان می‌آید و خودش ترکیب و تست و انتقال را انجام می‌دهد.';

  @override
  String get cloudGroupConnectionPage => 'صفحهٔ اتصال';

  @override
  String cloudGroupMoveToV2Ray(int count) {
    return 'انتقال $count کانفیگ به صفحهٔ اتصال';
  }

  @override
  String get cloudGroupAllOnConnectionPage => 'همه در صفحهٔ اتصال هستند';

  @override
  String cloudGroupSentResult(int sent, int already) {
    return '$sent تا ارسال شد، $already تا از قبل بود';
  }

  @override
  String cloudGroupSentResultBad(int sent, int already, int bad) {
    return '$sent تا ارسال شد، $already تا از قبل بود، $bad تا خوانا نبود';
  }

  @override
  String get cloudGroupCopyAll => 'کپی همه';

  @override
  String get cloudGroupCopied => 'کپی شد';

  @override
  String cloudGroupAndMore(int count) {
    return 'و $count کانفیگ دیگر.';
  }

  @override
  String get cloudGroupDelete => 'حذف این گروه';

  @override
  String get cloudGroupDeleteConfirm => 'مطمئنید؟ برای حذف دوباره بزنید';

  @override
  String get cloudGroupDeleteFooter =>
      'حذف گروه فقط این فهرست را پاک می‌کند. کانفیگ‌هایی که قبلاً به صفحهٔ اتصال منتقل کرده‌اید سر جایشان می‌مانند.';

  @override
  String get cloudGroupManage => 'مدیریت';

  @override
  String get cfnetDoctorTitle => 'دکتر کلادفلر';

  @override
  String get cfnetDoctorSubtitle => 'پیدا کن خط به کلادفلر دقیقاً کجا می‌شکند.';

  @override
  String get cfnetDiagnosisOnly =>
      'فقط تشخیص — هیچ‌چیز در اینجا اتصالی را تغییر نمی‌دهد. یادگیری استراتژی خاموش می‌ماند.';

  @override
  String get cfnetRunDiagnosis => 'اجرای تشخیص';

  @override
  String get cfnetStop => 'توقف';

  @override
  String get cfnetVerdicts => 'احکام';

  @override
  String get cfnetEvidence => 'شواهد';

  @override
  String get cfnetNoEvidence => 'هنوز سطری از شواهد نیست.';

  @override
  String get cfnetCopyReport => 'کپی گزارش';

  @override
  String get cfnetCopied => 'کپی شد.';

  @override
  String get cfnetNetwork => 'شبکه';

  @override
  String get cfnetStrategiesTitle => 'استراتژی‌های CFNet';

  @override
  String cfnetStrategiesCount(Object count) {
    return '$count استراتژی در کاتالوگ';
  }

  @override
  String get cfnetMethodsSkipped =>
      'روش‌ها در این بیلد سنجیده نمی‌شوند — هیچ اندازه‌گیری با هستهٔ یک‌بارمصرف وصل نیست، پس SKIPPED گزارش می‌شوند.';

  @override
  String get cfnetNoLearned =>
      'هنوز چیزی در این شبکه یاد گرفته نشده — اول یک تشخیص اجرا کنید.';

  @override
  String get emberXraySwitchKeepsTunnelRestartsConnections =>
      'تعویض سرور تونل را فعال نگه می‌دارد، اما اتصال‌های فعلی از نو شروع می‌شوند.';

  @override
  String get ember2196PanelTitle => 'قابلیت‌های جدید (2196)';

  @override
  String get ember2230PanelTitle => 'قابلیت‌های جدید (2230)';

  @override
  String get ember2230FailClosed => 'اعمال پروفایل با شکستِ بسته';

  @override
  String get ember2230FailClosedSub =>
      'قانونی که خروجی ناموجود را نام ببرد مسدود می‌شود، هرگز مستقیم نمی‌رود';

  @override
  String get ember2230ExitNeverDirect => 'خروجی هرگز مستقیم دایل نشود';

  @override
  String get ember2230ExitNeverDirectSub =>
      'اول ورودی WARP؛ خروجی زنجیرنشدنی رد می‌شود و پینگ مستقیم خاموش است';

  @override
  String get ember2230DnsMode => 'رهگیری DNS';

  @override
  String get ember2230DnsModeSub =>
      'خودکار (امروز)، رهگیری کامل پورت 53، یا خاموش';

  @override
  String get ember2230StrictFetch => 'سیاست سخت فچ';

  @override
  String get ember2230StrictFetchSub =>
      'فچ اشتراک فقط از داخل تونل انجام می‌شود، هرگز مستقیم';

  @override
  String get ember2233PanelTitle => 'قابلیت‌های جدید (2233)';

  @override
  String get ember2233Disorder => 'تکه‌تکه‌سازی Disorder برای TLS';

  @override
  String get ember2233DisorderSub =>
      'سگمنت‌های ClientHello خارج از ترتیب از هاپ اثبات‌شده ارسال می‌شوند';

  @override
  String get ember2233Resumption => 'ازسرگیری نشست TLS';

  @override
  String get ember2233ResumptionSub =>
      'enableSessionResumption در tlsSettings؛ TLS استاندارد و QUIC اجراش می‌کنند، uTLS منتظر فیکس بالادست است';

  @override
  String get ember2233ZeroRtt => 'تلاش دوباره تیکت VLESS 0-RTT';

  @override
  String get ember2233ZeroRttSub =>
      'نشست 0-RTT بدون ترافیک یک بار با هندشیک کامل دوباره تلاش می‌کند';

  @override
  String get ember2233FpMemory => 'حافظه اثرانگشت TLS';

  @override
  String get ember2233FpMemorySub =>
      'اثرانگشتی که ترافیک را عبور داد برای هر پروفایل به یاد می‌ماند؛ هنگام شکست عوض می‌شود';

  @override
  String get ember2234PanelTitle => 'قابلیت‌های جدید (2234)';

  @override
  String get ember2234StallProbe => 'سوئیچ با تشخیص توقف';

  @override
  String get ember2234StallProbeSub =>
      'هر دقیقه از داخل تونل پروب می‌زند؛ دو شکست، گروه را تست و سوئیچ می‌کند';

  @override
  String get ember2234BridgeFallback => 'فال‌بک اثبات ترافیک بریج';

  @override
  String get ember2234BridgeFallbackSub =>
      'متصل ولی بدون ترافیک: ترنسپورت بریج بعدی خودکار امتحان می‌شود';

  @override
  String get ember2234PerNode => 'پل‌زدن موتوری هر نود';

  @override
  String get ember2234PerNodeSub =>
      'نودهای فقط sing-box در گروه بالانسر خودکار پل زده می‌شوند';

  @override
  String get ember2234HotSwap => 'تعویض زنده خروجی‌ها';

  @override
  String get ember2234HotSwapSub =>
      'رفرش اشتراک خروجی‌های نشست زنده را بدون قطع تونل عوض می‌کند';

  @override
  String get ember2235PanelTitle => 'قابلیت‌های جدید (2235)';

  @override
  String get ember2235MultiPort => 'اسکنر چندپورتی با سنجش اتلاف';

  @override
  String get ember2235MultiPortSub =>
      'اسکن WARP شش پورت را می‌پیماید و بر اساس اتلاف پکت رتبه می‌دهد، نه فقط تأخیر';

  @override
  String get ember2235PacketSize => 'کشف اندازه پکت';

  @override
  String get ember2235PacketSizeSub =>
      'بزرگ‌ترین دیتاگرامی که مسیر عبور می‌دهد و MTU پیشنهادی آن';

  @override
  String ember2235Loss(Object percent) {
    return 'اتلاف $percent٪';
  }

  @override
  String get ember2235Discover => 'کشف اندازه پکت‌ها';

  @override
  String get ember2235Discovering => 'در حال پروب اندازه پکت‌ها...';

  @override
  String ember2235PacketResult(Object dropped, Object largest, Object mtu) {
    return 'بزرگ‌ترین اندازه عبوری $largest بایت؛ MTU پیشنهادی $mtu. افتاده: $dropped';
  }

  @override
  String ember2235ApplyMtu(Object mtu) {
    return 'اعمال MTU $mtu';
  }

  @override
  String get ember2196ImportQuarantine => 'قرنطینهٔ موارد پشتیبانی‌نشدهٔ ورودی';

  @override
  String get ember2196ImportQuarantineSub =>
      'موارد خراب اشتراک با هشدار آشکار کنار گذاشته می‌شوند، نه اینکه کل ورود را خراب کنند یا ناپدید شوند';

  @override
  String get ember2196ImportQuarantinePage => 'هشدارهای ورود';

  @override
  String get ember2196ImportQuarantinePageSub =>
      'آنچه تازه‌سازی‌های اخیر کنار گذاشته‌اند و چرا';

  @override
  String get ember2196UsageRanking => 'رتبه‌بندی مصرف';

  @override
  String get ember2196UsageRankingSub =>
      'سرورها بر اساس مجموع ترافیک رتبه‌بندی می‌شوند (مصرف برنامه/دامنه هرگز ثبت نمی‌شود)';

  @override
  String get ember2196UsageRankingPage => 'باز کردن رتبه‌بندی مصرف';

  @override
  String get ember2196UsageRankingPageSub =>
      'مجموع روزانه، هفتگی، ماهانه و کلی سرورها با سهم هرکدام';

  @override
  String get ember2196StreamingDelay => 'نمایش زندهٔ نتایج پینگ';

  @override
  String get ember2196StreamingDelaySub =>
      'نتایج پینگ در گروه‌های بزرگ ردیف‌به‌ردیف همان لحظه نمایش داده می‌شوند';

  @override
  String get ember2196ProtectEdits => 'محافظت از ویرایش‌های محلی';

  @override
  String get ember2196ProtectEditsSub =>
      'به‌روزرسانی اشتراک هرگز کانفیگ‌هایی را که خودتان ویرایش کرده‌اید بازنویسی نمی‌کند';

  @override
  String get ember2196OutboundQuality => 'داشبورد کیفیت سرورها';

  @override
  String get ember2196OutboundQualitySub =>
      'نرخ موفقیت، تأخیر و نوسان هر سرور از سابقهٔ تست‌ها';

  @override
  String get ember2196OutboundQualityPage => 'باز کردن داشبورد کیفیت';

  @override
  String get ember2196OutboundQualityPageSub =>
      'بهترین سرورها اول، از تست‌های تأخیر ثبت‌شده';

  @override
  String get ember2196ResolverPool => 'استخر هوشمند رزولور تونل DNS';

  @override
  String get ember2196ResolverPoolSub =>
      'DNSTT بهترین رزولور امتیازدار را از استخر شما انتخاب می‌کند (تنظیمات DNSTT)';

  @override
  String get ember2196ResolverPoolField => 'استخر رزولور (با ویرگول جدا کنید)';

  @override
  String get ember2196ResolverPoolHint =>
      'رزولورهای اضافه، با همان نوع انتقال بالا';

  @override
  String get ember2196GrpcPath => 'حفظ مسیرهای سفارشی gRPC';

  @override
  String get ember2196GrpcPathSub =>
      'مسیرهای /service/stream به سبک Xray از لینک‌ها رعایت می‌شوند';

  @override
  String get ember2196RoutingHash => 'بررسی هش داده‌های مسیریابی';

  @override
  String get ember2196RoutingHashSub =>
      'فایل‌های geo با SHA-256 بررسی می‌شوند؛ فایل‌های بدون تغییر بازنویسی نمی‌شوند';

  @override
  String get ember2196RoutingHashUpToDate =>
      'داده‌های مسیریابی از قبل به‌روز است';

  @override
  String get ember2196RoutingHashUpdated => 'داده‌های مسیریابی به‌روزرسانی شد';

  @override
  String get ember2196WindowDay => 'روز';

  @override
  String get ember2196WindowWeek => 'هفته';

  @override
  String get ember2196WindowMonth => 'ماه';

  @override
  String get ember2196WindowAllTime => 'همهٔ زمان‌ها';

  @override
  String get ember2196NoUsageYet =>
      'هنوز ترافیکی ثبت نشده — با یک سرور وصل شوید تا مجموعش اینجا رتبه‌بندی شود.';

  @override
  String get ember2196NoUsageInWindow =>
      'در این بازه ترافیکی ثبت نشده. بازه‌های محدود به روشن بودن سابقهٔ ترافیک نیاز دارند.';

  @override
  String get ember2196NoQualityYet =>
      'هنوز تست تأخیری ثبت نشده — یک گروه را پینگ بگیرید تا کیفیتش اینجا رتبه‌بندی شود.';

  @override
  String ember2196QualityLine(
    String tests,
    String mean,
    String best,
    String worst,
    String jitter,
  ) {
    return '$tests تست · میانگین $mean ms · بهترین $best · بدترین $worst · نوسان $jitter';
  }

  @override
  String get ember2196NothingSetAside =>
      'چیزی کنار گذاشته نشده. موارد پشتیبانی‌نشده یا خرابِ یک تازه‌سازی اینجا فهرست می‌شوند.';

  @override
  String get ember2196Subscription => 'اشتراک';

  @override
  String get emberShellConnecting => 'در حال اتصال…';

  @override
  String get emberShellProtected => 'محافظت‌شده';

  @override
  String get emberShellNotProven => 'اثبات‌نشده';

  @override
  String get emberShellTunnelUpNotProven => 'تونل بالا است — ترافیک اثبات نشده';

  @override
  String get emberShellLocation => 'موقعیت';

  @override
  String get emberShellUp => 'ارسال';

  @override
  String get emberShellDown => 'دریافت';

  @override
  String get emberShellServers => 'سرورها';

  @override
  String get emberShellProfile => 'پروفایل';

  @override
  String emberBatteryReportMeasuredOf(String measured, String sessions) {
    return 'در $measured از $sessions نشست اندازه‌گیری شد';
  }

  @override
  String emberBatteryReportChargingExcluded(String count) {
    return '$count نشستِ هنگام شارژ از تخلیه حذف شد';
  }

  @override
  String emberBatteryReportIncompleteSessions(String count) {
    return '$count نشست ناقص (برنامه متوقف شد)';
  }

  @override
  String emberBatteryReportLastSession(String date) {
    return 'آخرین نشست $date';
  }

  @override
  String get emberBatteryReportRateNeedsMore =>
      'نرخ ساعتی پس از 30 دقیقه نشست اندازه‌گیری‌شده نمایش داده می‌شود';

  @override
  String get emberBatteryReportHistoryWindow =>
      'تاریخچه 90 روز اخیر را نگه می‌دارد (تا 200 نشست).';

  @override
  String emberProfileRowMoreActions(String name) {
    return 'اقدام‌های بیشتر برای $name';
  }

  @override
  String get emberStageStartingCore => 'در حال راه‌اندازی هسته…';

  @override
  String get emberStageFailed => 'ناموفق';

  @override
  String get emberStageVerifyingTunnel => 'در حال بررسی تونل…';

  @override
  String get emberStageReconnecting => 'در حال اتصال مجدد…';

  @override
  String get emberStageOff => 'خاموش';

  @override
  String get emberStageStartingEngine => 'در حال راه‌اندازی موتور';

  @override
  String get emberStageIdentity => 'هویت';

  @override
  String get emberStageCheckingPreviousServer => 'در حال بررسی سرور قبلی';

  @override
  String get emberStageScanningForServer => 'در حال جست‌وجوی سرور';

  @override
  String get emberStageServerSelected => 'سرور انتخاب شد';

  @override
  String get emberStageHandshake => 'دست‌دهی';

  @override
  String get emberStageEstablishingTunnel => 'در حال برقراری تونل';

  @override
  String get emberStageValidatingDataFlow => 'در حال اعتبارسنجی جریان داده';

  @override
  String get emberStageDroppedReconnecting => 'قطع شد — در حال اتصال مجدد';

  @override
  String get emberStageStopped => 'متوقف شد';

  @override
  String get emberStageEngineCrashed => 'موتور از کار افتاد';

  @override
  String emberStageEngineExited(String code) {
    return 'موتور خارج شد (کد $code)';
  }

  @override
  String get emberSettingsAutomaticRefresh => 'به‌روزرسانی خودکار';

  @override
  String get emberSettingsAutomaticRefreshSub =>
      'کلید اصلی: اشتراک‌ها (و حساب‌های URnetwork) را وقتی برنامه باز است به‌صورت دوره‌ای به‌روز می‌کند؛ به‌روزرسانی‌های ازدست‌رفته هنگام بازگشت جبران می‌شوند. خاموش یعنی هیچ‌چیز خودبه‌خود به‌روز نمی‌شود.';

  @override
  String get emberSettingsSubPipeline => 'خط لولهٔ به‌روزرسانی اشتراک';

  @override
  String get emberSettingsSubPipelineSub =>
      'پس از هر به‌روزرسانی: پیکربندی‌های جدید را تست کن، مرده‌ها را حذف کن، بر اساس تأخیر مرتب کن و نسخه‌های تکراری را دور بینداز.';

  @override
  String get emberImportFromLinkTitle => 'از لینک وارد شود؟';

  @override
  String emberImportFromLinkMessage(
    String scheme,
    String hostPart,
    String countPart,
  ) {
    return 'برنامهٔ دیگری یک لینک $scheme برای Ember فرستاده است$hostPart$countPart. وارد شود؟ هیچ‌چیز خودکار متصل نمی‌شود.';
  }

  @override
  String emberImportLinkHostPart(String host) {
    return ' برای $host';
  }

  @override
  String emberImportLinkCountPart(String count) {
    return ' ($count پیکربندی)';
  }

  @override
  String get emberImportThisFileTitle => 'این فایل وارد شود؟';

  @override
  String emberImportThisFileMessage(String name) {
    return 'برنامهٔ دیگری «$name» را برای Ember فرستاده است. وارد شود؟ هیچ‌چیز خودکار متصل نمی‌شود.';
  }

  @override
  String emberImportInsecureWarning(String count) {
    return '$count پیکربندی واردشده بررسی گواهی TLS را غیرفعال می‌کنند (allowInsecure) — هرکس در مسیر باشد می‌تواند خودش را جای آن سرورها جا بزند.';
  }

  @override
  String get emberServersDirectScan => 'اسکن مستقیم';

  @override
  String get emberProbeExposureWarning =>
      'این اسکن مستقیم و بیرون از تونل متصل می‌شود: شبکهٔ شما می‌تواند آدرس و نام سرورهای در حال تست را ببیند.';

  @override
  String get emberAccountsBalancerReserves => 'رزروهای متعادل‌کننده';

  @override
  String get emberAccountsBalancerReservesSub =>
      'از مجموعه کنار نگه داشته می‌شوند. وقتی عضوی پس از شکست‌های پیاپی قرنطینه شود، یک رزرو جایش را می‌گیرد. دست‌کم 2 پیکربندی در مجموعه می‌مانند.';

  @override
  String get emberAccountsReservesNone =>
      'رزروها: هیچ‌کدام کنار نگه داشته نشده‌اند';

  @override
  String emberAccountsReservesHeldBack(String count) {
    return 'رزروها: $count کنار نگه داشته شده‌اند';
  }

  @override
  String get emberAccountsPickReserves => 'انتخاب رزروها';

  @override
  String get emberRegionhopLocationWord => 'مکان';

  @override
  String get emberRegionhopLocationsWord => 'مکان';

  @override
  String get emberSettingsRulesetImportGate => 'وارد کردن مجموعه‌قانون';

  @override
  String get emberSettingsRulesetImportGateSub =>
      'ردیفی را نشان بده که مجموعه‌قانون راه دور را از یک URL وارد می‌کند.';

  @override
  String get emberSettingsEffectiveJsonGate => 'JSON مؤثر';

  @override
  String get emberSettingsEffectiveJsonGateSub =>
      'ردیف JSON مؤثر را در عیب‌یابی پیکربندی نشان بده — همان چیزی که هسته واقعاً برای آن اجرا می‌کند.';

  @override
  String get emberDailyDetailedLogWarning =>
      'تا وقتی فعال است، گزارش هسته مقصدهای اتصال را ثبت می‌کند. اگر نمی‌خواهید نگه داشته شوند، پس از ارسال گزارش، گزارش‌ها را پاک کنید.';

  @override
  String get arenaPreparation => 'آماده‌سازی';

  @override
  String get arenaWillInstall => 'برای این مسابقه، این پنل‌ها نصب می‌شوند:';

  @override
  String get arenaWillUpdate => 'برای این مسابقه، این پنل‌ها به‌روز می‌شوند:';

  @override
  String get arenaAndUpdate => 'و به‌روزرسانی:';

  @override
  String arenaInstallSuffix(String name) {
    return '$name — نصب';
  }

  @override
  String arenaUpdateSuffix(String name) {
    return '$name — به‌روزرسانی';
  }

  @override
  String get arenaPrepNote =>
      'همه‌چیز روی حساب Cloudflare خودتان نصب می‌شود. پنلی که نصبش ناموفق باشد کنار می‌رود و بقیه ادامه می‌دهند.';

  @override
  String get arenaPrepareAndStart => 'آماده‌سازی و شروع';

  @override
  String get arenaPanelRace => 'مسابقهٔ پنل‌ها';

  @override
  String get arenaPanelRaceSub =>
      'هر پنل روی یک IP تمیز — بهترین برنده می‌شود.';

  @override
  String get arenaIntro =>
      'هر پنل نصب‌شده، یک IP تمیز، با اندازه‌گیری واقعی. مسابقه پنل‌ها را مقایسه می‌کند — نه آدرس‌هایی که هرکدام می‌دهند — و بهترین برنده می‌شود.';

  @override
  String arenaLastWinner(String name) {
    return 'آخرین برنده: $name';
  }

  @override
  String get arenaFullRace =>
      'مسابقهٔ کامل: دورهای سرعت و پایداری هم اضافه می‌شود.';

  @override
  String get arenaQuickRace => 'مسابقهٔ سریع: صلاحیت، تأخیر و دسترسی.';

  @override
  String get arenaRunRace => 'اجرای مسابقه';

  @override
  String get arenaLanes => 'مسیرها';

  @override
  String arenaWinnerSuffix(String name) {
    return '$name — برنده';
  }

  @override
  String get arenaRedeployed => 'دوباره مستقر شد — مسابقه را دوباره اجرا کنید.';

  @override
  String get arenaRedeploying => 'در حال استقرار مجدد…';

  @override
  String arenaRedeploy(String name) {
    return '$name را دوباره مستقر کن';
  }

  @override
  String get arenaResults => 'نتایج';

  @override
  String arenaRacedOnCleanIp(String ip) {
    return 'روی یک IP تمیز مسابقه داده شد: $ip';
  }

  @override
  String get arenaNoCleanIp =>
      'هیچ IP تمیزی پایدار نماند؛ هر پنل روی آدرس خودش مسابقه داد.';

  @override
  String arenaBestPanel(String name) {
    return 'بهترین پنل: $name';
  }

  @override
  String arenaScore(String score) {
    return 'امتیاز $score / 100';
  }

  @override
  String arenaMedianSuffix(String ms) {
    return ' · میانه ${ms}ms';
  }

  @override
  String get arenaCopyWinnerConfig => 'کپی پیکربندی برنده';

  @override
  String get arenaSaveWinnerConnect => 'ذخیرهٔ برنده و اتصال';

  @override
  String get arenaSavedConnected => 'ذخیره و متصل شد';

  @override
  String get arenaCopied => 'کپی شد';

  @override
  String get arenaNoWinner => 'برنده‌ای نیست — هیچ پنلی مسابقه را تمام نکرد.';

  @override
  String get arenaPhaseIdle => 'بیکار';

  @override
  String get arenaPhasePreparing => 'در حال آماده‌سازی';

  @override
  String get arenaPhaseGettingConfigs => 'گرفتن پیکربندی‌ها';

  @override
  String get arenaPhaseCleanIp => 'IP تمیز';

  @override
  String get arenaPhaseQualifying => 'بررسی صلاحیت';

  @override
  String get arenaPhaseLatency => 'تأخیر';

  @override
  String get arenaPhaseReach => 'دسترسی';

  @override
  String get arenaPhaseSpeed => 'سرعت';

  @override
  String get arenaPhaseStability => 'پایداری';

  @override
  String get arenaPhaseDone => 'انجام شد';

  @override
  String get arenaLaneWaiting => 'در انتظار';

  @override
  String get arenaLaneInstalling => 'در حال نصب';

  @override
  String get arenaLaneReady => 'آماده';

  @override
  String get arenaLaneRacing => 'در حال مسابقه';

  @override
  String get arenaLaneOut => 'خارج';

  @override
  String get arenaLaneFinished => 'تمام‌شده';

  @override
  String get arenaErrorNoAccount =>
      'هیچ حساب Cloudflareای نیست — اول از صفحهٔ Cloudflare یکی اضافه کنید.';

  @override
  String get arenaErrorNotStarted => 'مسابقه شروع نشد.';

  @override
  String get arenaErrorNoResult =>
      'مسابقه بدون نتیجه تمام شد — هیچ پنلی نتیجه‌ای تولید نکرد.';

  @override
  String arenaErrorFailed(String error) {
    return 'مسابقه ناموفق بود: $error';
  }

  @override
  String arenaErrorNoInstaller(String code) {
    return 'برای $code نصابی وجود ندارد.';
  }

  @override
  String get arenaErrorFetchConfigs => 'پیکربندی‌ها دریافت نشدند.';

  @override
  String get emberSettingsUnencryptedRuleset => 'مجموعه‌قانون رمزگذاری‌نشده';

  @override
  String get emberSettingsThisRulesetAddressUses =>
      'این نشانی مجموعه‌قانون از http ساده استفاده می‌کند، نه https. هر کسی در مسیر شبکه می‌تواند قانون‌های مسیریابی آن را جایگزین کند. فقط اگر به این شبکه اعتماد دارید واردش کنید.';

  @override
  String get emberA11yRefreshLogs => 'تازه‌سازی گزارش‌ها';

  @override
  String get emberA11yBusy => 'در حال انجام، کمی صبر کنید';

  @override
  String get emberA11yDecreaseCount => 'کم کردن تعداد';

  @override
  String get emberA11yIncreaseCount => 'زیاد کردن تعداد';

  @override
  String get emberProfileRowSelectMultiple => 'انتخاب چندتایی';

  @override
  String get emberSettingsTrustTunnelEngine => 'موتور TrustTunnel';

  @override
  String get emberSettingsServesTrustTunnelProfilesThrough =>
      'پروفایل‌های TrustTunnel ‏(tt://) را از طریق موتور همراه TrustTunnel ‏(HTTP/2 و HTTP/3) سرو می‌دهد. خاموش: پروفایل TrustTunnel متصل نمی‌شود.';

  @override
  String get emberSettingsConcordEngine => 'موتور Concord';

  @override
  String get emberSettingsDialV2rayProfilesThrough =>
      'به‌طور پیش‌فرض روشن است. پروفایل‌های V2Ray را از طریق هستهٔ Rust ‏Concord ‏(concord-net) به‌جای هستهٔ Xray شماره‌گیری می‌کند. پروفایل‌هایی که نمی‌تواند بیان کند موتور عادی خود را نگه می‌دارند. اگر Concord نتواند شروع شود یا ترافیک را عبور دهد، نشست به موتور عادی برمی‌گردد و این را اعلام می‌کند. خاموش: پروفایل‌ها از موتور عادی خود استفاده می‌کنند.';

  @override
  String get emberSettingsDoqQuicDirect => 'DoQ (QUIC، مستقیم)';

  @override
  String get emberSettingsTcpPort53 => 'TCP (پورت 53)';

  @override
  String get emberLeakTestPageLeaks => 'نشت‌ها';

  @override
  String get emberLeakTestPageProven => 'اثبات‌شده';

  @override
  String get busyRefreshing => 'در حال تازه‌سازی…';

  @override
  String get busyRunning => 'در حال اجرا…';

  @override
  String get busyRemoving => 'در حال حذف…';

  @override
  String get busyRestoring => 'در حال بازیابی…';

  @override
  String get busyScanning => 'در حال اسکن…';

  @override
  String get busyImporting => 'در حال وارد کردن…';

  @override
  String get busyOpening => 'در حال باز کردن…';

  @override
  String get busyStarting => 'در حال شروع…';

  @override
  String get busyRenewing => 'در حال تمدید…';

  @override
  String get busyResetting => 'در حال بازنشانی…';

  @override
  String get busyReadingCaps => 'در حال خواندن…';

  @override
  String get busyRunningCaps => 'در حال اجرا…';

  @override
  String get cloudflareGetConfigs => 'دریافت کانفیگ‌ها';

  @override
  String get cloudflareGettingConfigs => 'در حال دریافت کانفیگ‌ها…';

  @override
  String get profileShadowTlsUnsupported =>
      'این افزونه ShadowTLS را نمی‌توان به‌عنوان front به کار برد (نسخه پشتیبانی نمی‌شود) — پروفایل بدون آن وصل می‌شود.';

  @override
  String get profileShadowTlsNoHost =>
      'این افزونه ShadowTLS مقدار host= ندارد — تا وقتی تنظیم نشود نمی‌توان آن را به‌عنوان front به کار برد.';

  @override
  String profileShadowTlsNoPassword(String version) {
    return 'این افزونه ShadowTLS نسخه $version مقدار password= ندارد — تا وقتی تنظیم نشود نمی‌توان آن را به‌عنوان front به کار برد.';
  }

  @override
  String profileShadowTlsFrontOn(String version, String host) {
    return 'front نسخه $version از ShadowTLS (میزبان $host) — تا وقتی ShadowTLS fronting در تنظیمات روشن است، موتور sing-box آن را اعمال می‌کند. فقط TCP.';
  }

  @override
  String profileShadowTlsFrontOff(String version, String host) {
    return 'front نسخه $version از ShadowTLS (میزبان $host) — وقتی ShadowTLS fronting در تنظیمات خاموش است اعمال نمی‌شود؛ پروفایل بدون آن وصل می‌شود.';
  }

  @override
  String get profileEchConfigListBase64 => 'فهرست پیکربندی ECH (base64)';

  @override
  String get profileSkipCertVerification => 'رد کردن بررسی گواهی (ناامن)';

  @override
  String profileNotAppliedByEngine(String fields) {
    return 'موتور اعمال نمی‌کند: $fields.';
  }

  @override
  String profileNaiveUnapplied(String fields) {
    return 'پارامترهای پیوند که موتور نمی‌تواند اعمال کند: $fields. نگه داشته و اشتراک‌گذاری می‌شوند، اما نشست بدون آن‌ها اجرا می‌شود.';
  }

  @override
  String get profileTrustTunnelSni => 'SNI (نام سرور)';

  @override
  String get profileTrustTunnelAntiDpi => 'ضد-DPI (تکه‌تکه‌سازی TLS)';

  @override
  String get profileTrustTunnelAntiDpiHttp3 =>
      'تکه‌تکه‌سازی ضد-DPI روی HTTP/3 اعمال نمی‌شود (QUIC رکورد TLS برای تکه‌تکه‌سازی ندارد).';

  @override
  String get profileTrustTunnelServedNote =>
      'تا وقتی کلید آن در تنظیمات روشن است، موتور TrustTunnel آن را اجرا می‌کند. برای استفاده از نشانی سرور، SNI را خالی بگذارید.';

  @override
  String get profileTrustTunnelProbeNote =>
      'موتور TrustTunnel هنگام شروع نشست، یک کاوش اتصال از طریق سرور اجرا می‌کند (پایش آن را نمی‌توان خاموش کرد؛ تکرار دوره‌ای آن بی‌صدا شده است).';

  @override
  String get aetherEchInvalid =>
      'خالی (پیش‌فرض)، auto یا یک پیکربندی ECH به‌صورت base64 وارد کنید.';

  @override
  String get aetherMasqueSniBody =>
      'خالی گذاشتن به برنامه اجازه می‌دهد گزینه‌های شناخته‌شده را آزمایش کند و سریع‌ترین گزینه‌ای را که در این شبکه پاسخ می‌دهد به کار ببرد. نام میزبانی که تنظیم کنید اول آزمایش می‌شود.';

  @override
  String get aetherTestedAutomatically => 'به‌صورت خودکار آزمایش می‌شود';

  @override
  String get cloudflareNoConfigsCameBack => 'هیچ کانفیگی برنگشت.';

  @override
  String cloudflareConfigsReceived(String count) {
    return '$count کانفیگ دریافت شد';
  }

  @override
  String cloudflareUsageLine(String script, String requests, String errors) {
    return '$script: $requests درخواست، $errors خطا';
  }

  @override
  String cloudflareUsageBreakdown(
    String status,
    String requests,
    String errors,
    String subrequests,
    String cpu,
  ) {
    return '$status: $requests درخواست، $errors خطا · $subrequests زیر‌درخواست · CPU p99 $cpu میلی‌ثانیه';
  }

  @override
  String cloudflareErrorsLast24(String total, String hour, String worst) {
    return 'خطاها در 24 ساعت گذشته: $total (بدترین ساعت $hour: $worst)';
  }

  @override
  String get cloudflareUpdateOnCloudflare => 'به‌روزرسانی در Cloudflare';

  @override
  String get cloudflareInstallOnCloudflare => 'نصب در Cloudflare';

  @override
  String get iranStopCaps => 'توقف';

  @override
  String iranRetryLowerMtu(String mtu) {
    return 'تلاش دوباره با MTU کمتر ($mtu)';
  }

  @override
  String get warpPingIdentityError =>
      'هویت پینگ Warp ساخته نشد — پینگ پیش از اندازه‌گیری به آن نیاز دارد. اتصال را بررسی کنید و دوباره تلاش کنید.';

  @override
  String warpPingCountry(String country) {
    return 'پینگ $country';
  }

  @override
  String get dpiBestCaps => 'بهترین';

  @override
  String get dpiQuickMs => 'میلی‌ثانیه سریع';

  @override
  String dpiForgetNetwork(String network) {
    return 'فراموش کردن $network';
  }

  @override
  String get appLockBackspace => 'حذف قبلی';

  @override
  String get shellTrustTunnelOff =>
      'TrustTunnel خاموش است. برای اتصال این کانفیگ، موتور TrustTunnel را در تنظیمات روشن کنید.';

  @override
  String get psiphonMethodAuto => 'خودکار (نردبانی)';

  @override
  String get psiphonMethodCdnFronting => 'پوشش CDN';

  @override
  String get psiphonMethodCleanIp => 'IP پاک';

  @override
  String get psiphonMethodDirect => 'مستقیم (همهٔ پروتکل‌ها)';

  @override
  String get psiphonMethodConduit => 'Conduit (از طریق کاربران دیگر)';

  @override
  String get psiphonMethodPersonalConduit => 'Conduit شخصی';

  @override
  String get psiphonMethodProxyServer => 'سرور پروکسی';

  @override
  String get psiphonTransportSsh => 'SSH';

  @override
  String get psiphonTransportObfuscatedSsh => 'SSH مبهم‌سازی‌شده';

  @override
  String get psiphonTransportTlsObfuscatedSsh => 'SSH مبهم‌سازی‌شده با TLS';

  @override
  String get psiphonTransportShadowsocksSsh => 'SSH روی Shadowsocks';

  @override
  String get psiphonTransportQuic => 'QUIC';

  @override
  String get psiphonTransportMeekFronted => 'Meek (پوششی)';

  @override
  String get psiphonTransportMeekFrontedHttp => 'Meek (پوششی HTTP)';

  @override
  String get psiphonTransportMeekFrontedQuic => 'Meek (پوششی QUIC)';

  @override
  String get psiphonTransportMeekUnfronted => 'Meek (بدون پوشش)';

  @override
  String get psiphonTransportMeekUnfrontedHttps => 'Meek (بدون پوشش HTTPS)';

  @override
  String get psiphonTransportMeekUnfrontedSessionTicket =>
      'Meek (بدون پوشش، بلیت نشست)';

  @override
  String get psiphonTransportConjure => 'Conjure';

  @override
  String get combineOfferTitle => 'این کانفیگ‌ها با IPهای پاک ترکیب شوند؟';

  @override
  String get combineOfferBody =>
      'ترکیب یعنی سوار کردن همین کانفیگ‌ها روی IPهای پاک Cloudflare — معمولاً چند برابر سریع‌تر از کانفیگ‌های خام. در هر مرحله می‌توانید بیرون بیایید؛ تا وقتی کار کردن ترکیب‌ها واقعاً سنجیده نشده، چیزی ثبت یا منتقل نمی‌شود.';

  @override
  String get combineYesStart => 'بله، شروع کن';

  @override
  String get combineTitle => 'ترکیب با IPهای پاک';

  @override
  String get combineStepCount => 'تعداد';

  @override
  String get combineStepScanIps => 'اسکن IPها';

  @override
  String get combineStepMeasure => 'سنجش';

  @override
  String get combineHowMany => 'چند IP پاک امتحان شود؟';

  @override
  String get combineHowManyBody =>
      'هر IP واقعاً از طریق کانفیگ پایه امتحان می‌شود. IPهای بیشتر طول می‌کشند ولی بیشتر وقت‌ها آدرس کارآمد پیدا می‌کنند.';

  @override
  String get combineStartScan => 'شروع اسکن';

  @override
  String get combineScanning => 'در حال اسکن IPهای پاک Cloudflare…';

  @override
  String combineScanningProgress(String done, String total) {
    return 'در حال اسکن IPهای پاک Cloudflare… $done از $total';
  }

  @override
  String get combineBuilding => 'در حال ساخت ترکیب‌ها…';

  @override
  String get combineMeasuring => 'در حال سنجش ترکیب‌ها…';

  @override
  String combineMeasuringProgress(String done, String total) {
    return 'در حال سنجش ترکیب‌ها… $done از $total';
  }

  @override
  String get combineFiling => 'در حال ثبت سالم‌ها…';

  @override
  String get combineDoneStatus => 'تمام شد.';

  @override
  String get combineFailedStatus => 'ناموفق بود.';

  @override
  String get combineNoNetwork =>
      'اتصال شبکه‌ای نیست — گوشی هیچ انتقالی را گزارش نمی‌کند. دوباره وصل شوید و امتحان کنید.';

  @override
  String get combineStopped => 'متوقف شد — چیزی ثبت یا منتقل نشد.';

  @override
  String get combineNothingBuilt => 'چیزی ساخته نشد — یک بار دیگر امتحان کنید.';

  @override
  String get combineStoppedUnexpected =>
      'ترکیب به‌طور غیرمنتظره متوقف شد — چیزی ثبت یا منتقل نشد. دوباره امتحان کنید.';

  @override
  String get combineCombinedMeasured => 'ترکیب و سنجیده شد';

  @override
  String get combineCleanIpsAnswered => 'IPهای پاکی که پاسخ دادند';

  @override
  String combineAnsweredOfTried(String answered, String tried) {
    return '$answered از $tried امتحان‌شده';
  }

  @override
  String get combineCombinationsBuilt => 'ترکیب‌های ساخته‌شده';

  @override
  String get combineHealthyFiled => 'سالم — ثبت و منتقل‌شده';

  @override
  String get combineCombinedGroup => 'گروه ترکیبی';

  @override
  String combineMoreCount(String count) {
    return '+$count دیگر';
  }

  @override
  String combineDelayMs(String ms) {
    return '$ms میلی‌ثانیه';
  }

  @override
  String get combineOpenConnectionList => 'باز کردن فهرست اتصال‌ها';

  @override
  String get combineNothingToCombine => 'چیزی برای ترکیب نیست';

  @override
  String get combineDiagEmptyBase =>
      'کانفیگ پایه خالی است — اول یک کانفیگ انتخاب کنید.';

  @override
  String get combineDiagUnparsableBase => 'کانفیگ پایه قابل خواندن نبود.';

  @override
  String get combineDiagLocalBase =>
      'این کانفیگ همین حالا به دستگاه محلی (127.0.0.1) اشاره می‌کند — ترکیبش معنایی ندارد. یک کانفیگ مستقیم انتخاب کنید.';

  @override
  String get combineDiagTunnelRunning =>
      'یک تونل برقرار است و اسکن از داخل آن تونل را می‌سنجد، نه خط را. قطع کنید و دوباره اسکن کنید.';

  @override
  String get combineDiagNoneTested =>
      'هیچ IPای امتحان نشد — اتصال دستگاه را بررسی کنید و دوباره امتحان کنید.';

  @override
  String combineDiagNoneAnswered(String count) {
    return 'هیچ‌کدام از $count IP امتحان‌شده پاسخ ندادند. شاید خط همین حالا بازهٔ Cloudflare را مسدود کرده باشد — دوباره امتحان کنید، یا تعداد را بالا ببرید تا آدرس کارآمد پیدا شود.';
  }

  @override
  String get combineDiagNoCombinations =>
      'IPهای کارآمد پیدا شدند، ولی هیچ ترکیبی ساخته نشد — گروه کانفیگی برای ترکیب نداشت.';

  @override
  String combineDiagNoneHealthy(String count) {
    return '$count ترکیب ساخته شد، ولی هیچ‌کدام پاسخ ندادند. احتمالاً خود کانفیگ پایه روی این خط کار نمی‌کند — بررسی‌اش کنید و دوباره امتحان کنید.';
  }

  @override
  String engineText0001(String a) {
    return 'بازخوانی وضعیت ناموفق بود: $a';
  }

  @override
  String get engineText0002 =>
      'موتور دیگری متوقف نشد، پس این موتور شروع نشد. اول آن را قطع کنید، بعد دوباره وصل شوید.';

  @override
  String get engineText0003 =>
      'همهٔ پروتکل‌های WARP اخیراً روی این شبکه مسدود شده‌اند؛ بعداً دوباره امتحان کنید';

  @override
  String get engineText0004 => 'روی این شبکه هویت WARP ساخته نشد';

  @override
  String get engineText0005 => 'موتور به‌موقع وصل نشد';

  @override
  String get engineText0006 => 'موتور شروع نشد';

  @override
  String get engineText0007 =>
      'موتور گفت این تونل تأیید شده، ولی هیچ داده‌ای از بررسی خود برنامه رد نشد و بررسی خروجی هم هرگز پاسخ نداد — اتصال شروع نشد';

  @override
  String get engineText0008 => 'تونل VPN بالا نیامد';

  @override
  String engineText0009(String a) {
    return '$a — هویت ذخیره‌شده رد شد؛ با «بازنشانی هویت» در همین صفحه یک هویت تازه ثبت کنید.';
  }

  @override
  String engineText0010(String a) {
    return 'موتور ناموفق بود ($a)';
  }

  @override
  String get engineText0011 => 'موتور پیش از وصل شدن خارج شد';

  @override
  String get engineText0012 => 'تونل پاسخ داد، ولی نه از راه WARP (warp=off)';

  @override
  String get engineText0013 => 'موتور پیش از اثبات داده‌اش خارج شد';

  @override
  String engineText0014(String a) {
    return 'تونل VPN متوقف نشد: $a';
  }

  @override
  String engineText0015(String a) {
    return 'موتور متوقف نشد: $a';
  }

  @override
  String get engineText0016 =>
      'قطع اتصال تمام نشد — شاید نشست هنوز در حال اجرا باشد. دوباره «قطع اتصال» را امتحان کنید.';

  @override
  String get engineText0017 => 'پیش از اسکن قطع کنید';

  @override
  String get engineText0018 => 'وضعیت Aether در دسترس نیست';

  @override
  String engineText0019(String a) {
    return 'نسخهٔ $a هنوز منتشر نشده است';
  }

  @override
  String engineText0020(String a) {
    return 'HTTP $a';
  }

  @override
  String get engineText0021 => 'فایل تنظیمات خوانده نشد، پس بازیابی اعمال نشد.';

  @override
  String get engineText0022 =>
      'فایل تنظیمات خوانا نیست — ذخیره‌ها متوقف‌اند تا اصل فایل بازنویسی نشود';

  @override
  String engineText0023(String a) {
    return 'پینگ $a IP کلادفلر…';
  }

  @override
  String engineText0024(String a) {
    return 'تست واقعی $a IP با کانفیگ پایه…';
  }

  @override
  String engineText0025(String a) {
    return 'سرعت $a تای برتر…';
  }

  @override
  String get engineText0026 => 'در حال نصب…';

  @override
  String get engineText0027 => 'در حال گرفتن کانفیگ‌ها…';

  @override
  String get engineText0028 => 'تلاش دوباره…';

  @override
  String get engineText0029 => 'گرفتن کانفیگ ناموفق بود.';

  @override
  String engineText0030(String a) {
    return '$a کانفیگ';
  }

  @override
  String get engineText0031 =>
      'هیچ کانفیگی روی IP تمیز پاسخ نداد؛ همه با آدرس خودشان مسابقه می‌دهند.';

  @override
  String get engineText0032 => 'در حال پیدا کردن IP تمیز…';

  @override
  String get engineText0033 => 'در حال انتخاب کانفیگ تست…';

  @override
  String get engineText0034 =>
      'هیچ IP تمیزی پایدار نماند؛ هر پنل با آدرس خودش مسابقه می‌دهد.';

  @override
  String get engineText0035 => 'در حال احراز صلاحیت…';

  @override
  String get engineText0036 => 'نصب نشد';

  @override
  String get engineText0037 => 'کانفیگی نداد';

  @override
  String get engineText0038 => 'پیکربندی نامعتبر';

  @override
  String get engineText0039 => 'سرور دسترس‌پذیر نیست';

  @override
  String get engineText0040 => 'دست‌دادن TLS رد شد';

  @override
  String get engineText0041 => 'از تونل پاسخی نیامد';

  @override
  String get engineText0042 => 'در این بیلد قابل تست نیست';

  @override
  String get engineText0043 => 'بهترین در مجموع';

  @override
  String get engineText0044 => 'کمترین تأخیر';

  @override
  String get engineText0045 => 'پایدارترین';

  @override
  String get engineText0046 => 'بهترین دسترسی';

  @override
  String get engineText0047 => 'از افزونهٔ مسابقه پاسخی نیامد.';

  @override
  String get engineText0048 => 'استقرار ناموفق بود.';

  @override
  String get engineText0049 =>
      'روی این حساب کارگر MLM نیست — اول MLM را مستقر کنید.';

  @override
  String get engineText0050 =>
      'MLM روی این حساب به‌صورت پنل کامل مستقر نشده است.';

  @override
  String get engineText0051 => 'پنل MLM پاسخ نداد.';

  @override
  String get engineText0052 =>
      'Config Studio روی این حساب راه‌اندازی نشده است.';

  @override
  String get engineText0053 =>
      'Config Studio: پیکربندی نشده — روی این حساب کلید API نیست.';

  @override
  String get engineText0054 => 'Config Studio: پاسخ بدشکل.';

  @override
  String get engineText0055 =>
      'Config Studio: برای کاربر آرنا کانفیگی ساخته نشد.';

  @override
  String get engineText0056 =>
      'Config Studio: اشتراک کاربر آرنا کانفیگی نداشت.';

  @override
  String engineText0057(String a) {
    return 'Config Studio: http_$a.';
  }

  @override
  String get engineText0058 => 'Config Studio: شبکه — کارگر پاسخ نداد.';

  @override
  String engineText0059(String a) {
    return 'پنل MLM پاسخ HTTP $a داد.';
  }

  @override
  String get engineText0060 => 'پنل MLM کاربر آرنا را رد کرد.';

  @override
  String get engineText0061 => 'پنل MLM به کاربر آرنا کانفیگی نداد.';

  @override
  String get engineText0062 => 'پنل ناشناخته.';

  @override
  String engineText0063(String a) {
    return 'روی این حساب کارگر $a نیست.';
  }

  @override
  String get engineText0064 => 'روی این حساب کارگر BPB یا مسیر اشتراک نیست.';

  @override
  String engineText0065(String a) {
    return 'اشتراک پاسخ HTTP $a داد.';
  }

  @override
  String get engineText0066 => 'گرفتن اشتراک ناموفق بود.';

  @override
  String get engineText0067 => 'روی این حساب کارگر Edge یا UUID نیست.';

  @override
  String get engineText0068 => 'روی این حساب کارگر Nahan نیست.';

  @override
  String get engineText0069 => 'روی این حساب کارگر Netra یا مسیر اشتراک نیست.';

  @override
  String engineText0070(String a) {
    return '$a دسترس‌پذیر است: DNS و TCP و TLS و HTTP همه قبول شدند.';
  }

  @override
  String engineText0071(String a, String b, String c) {
    return '$a در مرحلهٔ $b ناموفق بود: $c';
  }

  @override
  String engineText0072(String a) {
    return 'دستیار اجازهٔ خواندن وضعیت Ember را ندارد. برای اجازه به $a گزینهٔ «دستیار می‌تواند بررسی کند» را در تنظیمات روشن کنید.';
  }

  @override
  String engineText0073(String a) {
    return 'دستیار اجازهٔ تغییر اتصال Ember را ندارد. برای اجازه به $a گزینهٔ «دستیار می‌تواند خروجی عوض کند» را در تنظیمات روشن کنید.';
  }

  @override
  String get engineText0074 => 'نام حل می‌شود';

  @override
  String get engineText0075 => 'نام حل نمی‌شود';

  @override
  String engineText0076(String a) {
    return 'اتصال TCP به پورت $a باز می‌شود';
  }

  @override
  String engineText0077(String a) {
    return 'اتصال TCP به پورت $a نیست';
  }

  @override
  String get engineText0078 => 'دست‌دادن TLS کامل می‌شود';

  @override
  String get engineText0079 => 'دست‌دادن TLS ناموفق است';

  @override
  String engineText0080(String a) {
    return 'سرور پاسخ HTTP $a می‌دهد';
  }

  @override
  String get engineText0081 => 'پاسخ HTTP نمی‌رسد';

  @override
  String engineText0082(String a) {
    return 'خروجی به $a عوض شد.';
  }

  @override
  String engineText0083(String a) {
    return 'موتور تعویض به $a را نپذیرفت.';
  }

  @override
  String get engineText0084 =>
      'ذخیره روی دیسک نشد — تغییرات فقط تا بسته شدن برنامه نگه داشته می‌شوند.';

  @override
  String get engineText0085 =>
      'دادهٔ ذخیره‌شده خراب بود و خوانده نشد، پس این بخش از نو شروع شد. فایل خراب کنار گذاشته شد.';

  @override
  String get engineText0086 =>
      'دادهٔ ذخیره‌شده خوانده نشد، پس تغییرات فقط در حافظه نگه داشته می‌شوند — اصل فایل بازنویسی نمی‌شود.';

  @override
  String get engineText0087 =>
      'گاوصندوق دستگاه نتوانست اعتبارنامه‌های شما را ذخیره کند، پس تغییرات روی دیسک ذخیره نمی‌شوند (بدون جایگزین رمزنشده). ذخیرهٔ دوباره گاوصندوق را دوباره امتحان می‌کند.';

  @override
  String engineText0088(String a, String b) {
    return 'پرس‌وجوی DNS بد: $a/$b';
  }

  @override
  String engineText0089(String a) {
    return 'برچسب DNS بد: $a';
  }

  @override
  String get engineText0090 => 'نام DNS بد';

  @override
  String get engineText0091 => 'اشاره‌گر DNS بد';

  @override
  String get engineText0092 => 'برچسب DNS بد';

  @override
  String get engineText0093 =>
      'روی این شبکه اصلاً اتصالی نیست — پیش از کلادفلر خط را بررسی کنید.';

  @override
  String get engineText0094 =>
      'پاسخ‌های DNS اینجا مسموم به نظر می‌رسند — یک حل‌کنندهٔ تمیز یا لبهٔ اثبات‌شده شاید کمک کند.';

  @override
  String get engineText0095 =>
      'نام سرور فیلتر شده است — مسیرهای تقسیم ClientHello / قطعه‌بندی را امتحان کنید.';

  @override
  String get engineText0096 =>
      'آدرس‌های کلادفلر از اینجا پاسخ نمی‌دهند — اول یک تونل امتحان کنید، بعد استقرار پنل.';

  @override
  String get engineText0097 =>
      'اعتبارنامهٔ کلادفلر رد شد — توکن را در برگهٔ ابر بررسی کنید.';

  @override
  String get engineText0098 =>
      'کلادفلر دسترس‌پذیر است ولی چیزی در مسیر ناموفق است — حکم مرحله‌ها را ببینید.';

  @override
  String get engineText0099 =>
      'کلادفلر اینجا بیشتر کار می‌کند؛ مرحله‌های تنزل‌یافته می‌گویند چه چیزی ناپایدار است.';

  @override
  String get engineText0100 => 'کلادفلر از اینجا سالم به نظر می‌رسد.';

  @override
  String get engineText0101 => 'حساب رفته است';

  @override
  String get engineText0102 =>
      'استراتژی CONTROL باید فقط RouteSpec داشته باشد و هیچ چیز دیگر';

  @override
  String get engineText0103 =>
      'استراتژی DATA باید فقط ShapeSpec داشته باشد و هیچ چیز دیگر';

  @override
  String get engineText0104 =>
      'نتیجه فقط وقتی سالم است که کلاس شکست نداشته باشد';

  @override
  String get engineText0105 => 'حسابی اضافه نشده است';

  @override
  String get engineText0106 => 'زیردامنهٔ workers.dev نیست';

  @override
  String get engineText0107 => 'کانفیگ یک شیء نیست';

  @override
  String get engineText0108 => 'کانفیگ خوانده نمی‌شود';

  @override
  String get engineText0109 =>
      'مرحله‌های DATA سنجش هسته می‌خواهند، نه اعتبارسنج CONTROL';

  @override
  String get engineText0110 => 'سنجش DATA وصل نشده است';

  @override
  String get engineText0111 => 'CFNet خاموش است (فقط تشخیص، پیش‌فرض خاموش)';

  @override
  String engineText0112(String a) {
    return 'GraphQL: $a';
  }

  @override
  String get engineText0113 => 'این حساب هنوز زیردامنهٔ workers.dev ندارد.';

  @override
  String get engineText0114 =>
      'زیردامنهٔ workers.dev ساخته نشد. در داشبورد کلادفلر یکی بسازید.';

  @override
  String engineText0115(String a, String b) {
    return '$a برای «$b».';
  }

  @override
  String engineText0116(String a, String b, String c) {
    return '$a برای «$b» ($c).';
  }

  @override
  String engineText0117(String a, String b) {
    return 'مقدار KV نوشته نشد (HTTP $a): $b';
  }

  @override
  String engineText0118(String a, String b) {
    return 'بارگذاری Worker ناموفق بود (HTTP $a): $b';
  }

  @override
  String engineText0119(String a) {
    return 'آدرس Worker فعال نشد (HTTP $a)';
  }

  @override
  String engineText0120(String a, String b) {
    return 'HTTP $a: $b';
  }

  @override
  String get engineText0121 => 'توکن خالی است';

  @override
  String get engineText0122 =>
      'کلادفلر به‌طور مطمئن دسترس‌پذیر نبود. شاید این شبکه مسدود یا کند باشد.';

  @override
  String get engineText0123 =>
      'اعتبارنامه‌ها رد شدند. اگر کلید Global API وارد کرده‌اید، ایمیل حساب را هم اضافه کنید.';

  @override
  String get engineText0124 =>
      'اعتبارنامه‌ها رد شدند. توکن را بررسی کنید و دوباره امتحان کنید.';

  @override
  String get engineText0125 => 'برای این اعتبارنامه‌ها حساب کلادفلری پیدا نشد.';

  @override
  String get engineText0126 => 'این حساب کلادفلر قبلاً اضافه شده است.';

  @override
  String get engineText0127 => 'ذخیره‌سازی امن دستگاه در دسترس نیست.';

  @override
  String engineText0128(String a) {
    return 'خطای کلادفلر $a';
  }

  @override
  String engineText0129(String a, String b) {
    return '$a گرفته نشد (HTTP $b).';
  }

  @override
  String engineText0130(String a, String b) {
    return 'پاسخ $a از سقف $b بایتی بزرگ‌تر است.';
  }

  @override
  String engineText0131(String a, String b, String c) {
    return 'برای $a/$b $c کامیت نیست.';
  }

  @override
  String engineText0132(String a, String b, String c) {
    return 'آخرین انتشار $a/$b $c ندارد.';
  }

  @override
  String engineText0133(String a) {
    return 'برای $a بارگذار دارایی نیست';
  }

  @override
  String engineText0134(String a, String b) {
    return 'حساب کلادفلر شما به سقف پایگاه دادهٔ D1 رسیده است (حداکثر 10 در طرح رایگان) و هیچ‌کدام از موجودها مال $a نیستند، پس یکی تازه ساخته نمی‌شود.\n\nپایگاه‌های موجود روی این حساب:\n$b\n\nیکی را که لازم ندارید در dash.cloudflare.com -> Workers & Pages -> D1 حذف کنید، بعد دوباره استقرار را امتحان کنید.';
  }

  @override
  String get engineText0135 =>
      'این پنل MLM را Config Studio مدیریت می‌کند؛ از Studio مستقرش کنید، نه اینجا.';

  @override
  String engineText0136(String a) {
    return 'کد تازهٔ Spider دیگر جایی برای $a ندارد — نصب نشد.';
  }

  @override
  String get engineText0137 => 'کد رسیده Worker اسپایدر نیست.';

  @override
  String get engineText0138 => 'کد رسیده Nova نیست.';

  @override
  String get engineText0139 =>
      'کد Nova با SHA-256 خود توسعه‌دهنده نمی‌خواند؛ نصب نشد.';

  @override
  String engineText0140(String a) {
    return 'Nova بعد از نصب رمز نگرفت ($a)';
  }

  @override
  String get engineText0141 => 'کد رسیده Netra نیست.';

  @override
  String get engineText0142 => 'کد رسیده Gozargah نیست.';

  @override
  String engineText0143(String a) {
    return 'Gozargah بعد از نصب پاسخ نداد. ($a)';
  }

  @override
  String engineText0144(String a) {
    return 'پنل Gozargah امن نشد (HTTP $a).';
  }

  @override
  String get engineText0145 => 'کارگر خروجی Gemini بارگذاری نشد.';

  @override
  String engineText0146(String a) {
    return 'کارگر خروجی Gemini بارگذاری نشد ($a).';
  }

  @override
  String get engineText0147 => 'شناسهٔ درگاه معتبر نیست.';

  @override
  String get engineText0148 => 'آدرس Worker معتبر نیست.';

  @override
  String get engineText0149 => 'مسیر تونل معتبر نیست.';

  @override
  String get engineText0150 => 'پورت معتبر نیست.';

  @override
  String get engineText0151 => 'درگاه روی این حساب نصب نیست.';

  @override
  String get engineText0152 =>
      'Zeus در Ember مستقرکننده ندارد، پس نصبی نیست که از آن کانفیگ گرفته شود.';

  @override
  String engineText0153(String a) {
    return 'برای پنل $a گرفتن کانفیگ نیست.';
  }

  @override
  String engineText0154(String a) {
    return 'گرفتن درگاه مسدود است: Ember رکورد درگاه مشترک ندارد (نه کلید رجیستری GW، نه wsPath، نه شناسهٔ پنل‌های وصل)، پس کشش اهداکننده که پیوندهای $a را می‌سازد چیزی برای خواندن ندارد.';
  }

  @override
  String get engineText0155 => 'کانفیگی برنگشت.';

  @override
  String get engineText0156 => 'پنل Netra روی این حساب نصب نیست.';

  @override
  String get engineText0157 => 'اشتراک Netra خالی بود.';

  @override
  String get engineText0158 => 'Gozargah کوکی نشست برنگرداند.';

  @override
  String get engineText0159 => 'پنل Gozargah روی این حساب نصب نیست.';

  @override
  String get engineText0160 => 'کاربر آرنا در Gozargah ساخته نشد.';

  @override
  String get engineText0161 => 'Gozargah توکن اشتراک نداد.';

  @override
  String get engineText0162 => 'اشتراک Gozargah خالی بود.';

  @override
  String engineText0163(String a) {
    return 'ورود به Nova نشد (HTTP $a).';
  }

  @override
  String get engineText0164 => 'پنل Nova روی این حساب نصب نیست.';

  @override
  String get engineText0165 => 'اشتراک Nova خالی بود.';

  @override
  String get engineText0166 => 'پنل Spider روی این حساب نصب نیست.';

  @override
  String engineText0167(String a, String b) {
    return 'خواندن رجیستری ناموفق بود (HTTP $a): $b';
  }

  @override
  String get engineText0168 => 'فضای نام رجیستری پنل ساخته نشد.';

  @override
  String engineText0169(String a, String b) {
    return 'نوشتن رجیستری ناموفق بود (HTTP $a): $b';
  }

  @override
  String engineText0170(String a) {
    return 'فیلد URL حساب ناشناخته: $a';
  }

  @override
  String get engineText0171 => 'در حال بررسی زیردامنه…';

  @override
  String get engineText0172 => 'در حال بارگذاری کارگر…';

  @override
  String engineText0173(String a) {
    return 'بارگذاری کارگر ناموفق بود (HTTP $a).';
  }

  @override
  String get engineText0174 => 'در حال فعال کردن آدرس…';

  @override
  String engineText0175(String a) {
    return 'آدرس کارگر فعال نشد (HTTP $a).';
  }

  @override
  String get engineText0176 =>
      'آماده است. از حالا هویت WireGuard و WARP-in-WARP و MASQUE از راه کارگر خودتان ساخته می‌شود.';

  @override
  String engineText0177(String a) {
    return 'کلادفلر این درخواست را محدود کرد (HTTP $a). یک دقیقه دیگر امتحان کنید.';
  }

  @override
  String get engineText0178 => 'راه‌اندازی کارگر ناموفق بود.';

  @override
  String get engineText0179 => 'پاسخ بد از API وارپ';

  @override
  String get engineText0180 => 'در پاسخ شناسهٔ دستگاه نیست';

  @override
  String get engineText0181 => 'در پاسخ توکن نیست';

  @override
  String get engineText0182 => 'در پاسخ کانفیگ نیست';

  @override
  String get engineText0183 => 'در پاسخ همتا نیست';

  @override
  String get engineText0184 =>
      'کلادفلر ثبت WARP از راه Workers را محدود می‌کند (خطای 1015) و مسیر مستقیم اینجا فیلتر است';

  @override
  String get engineText0185 => 'هسته شروع نشد';

  @override
  String get engineText0186 => 'تنظیمات بدون کانفیگ';

  @override
  String get engineText0187 => 'پیوند ورود نیست';

  @override
  String get engineText0188 => 'حالت TUN اینجا در دسترس نیست';

  @override
  String get engineText0189 => 'Mozilla وصل نشد.';

  @override
  String engineText0190(String a) {
    return 'Mozilla به حالت اجرا نرسید (مرحله: $a).';
  }

  @override
  String engineText0191(String a) {
    return 'mozilla setOn(false) در مرحلهٔ $a به مهلت خورد';
  }

  @override
  String get engineText0192 => 'تست اتصال پاسخ نداد';

  @override
  String engineText0193(String a, String b) {
    return 'نشست Mozilla در حال اجراست — $a؛ $b.';
  }

  @override
  String engineText0194(String a) {
    return '$a نیست';
  }

  @override
  String engineText0195(String a) {
    return 'کد خروج $a';
  }

  @override
  String get engineText0196 =>
      'Lantern در چهار دقیقه وصل نشد. کمی بعد دوباره امتحان کنید — فهرست اول سرورها فقط یک بار لازم است و اتصال‌های بعدی چند ثانیه طول می‌کشند.';

  @override
  String engineText0197(String a) {
    return 'مسیریابی هوشمند عوض نشد: $a';
  }

  @override
  String engineText0198(String a) {
    return 'VIP · $a';
  }

  @override
  String engineText0199(String a) {
    return 'تعویض سرور Lantern ناموفق بود: $a';
  }

  @override
  String engineText0200(String a) {
    return 'افزودن سرور خصوصی شما ناموفق بود: $a';
  }

  @override
  String get engineText0201 =>
      'سرور خصوصی شما را هستهٔ Lantern تأیید نکرد — کلید را بررسی کنید و دوباره امتحان کنید.';

  @override
  String get engineText0202 =>
      'موتور دیگری متوقف نشد، پس Lantern شروع نشد. اول آن را قطع کنید، بعد دوباره وصل شوید.';

  @override
  String get engineText0203 =>
      'Lantern وصل شد، ولی هنوز ترافیکی حرکت نکرده است — نشست اثبات نشده است.';

  @override
  String engineText0204(String a) {
    return 'Lantern متوقف نشد: $a';
  }

  @override
  String get engineText0205 =>
      'Lantern متوقف نشد — شاید نشست هنوز در حال اجرا باشد. دوباره «قطع اتصال» را امتحان کنید.';

  @override
  String get engineText0206 => 'در حال شروع هسته…';

  @override
  String get engineText0207 => 'تونل برقرار است — ترافیک اثبات نشده';

  @override
  String get engineText0208 => 'وضعیت Lantern در دسترس نیست';

  @override
  String engineText0209(String a) {
    return 'Config Studio: $a.';
  }

  @override
  String engineText0210(String a, String b, String c) {
    return 'به سرور Lantern در $a:$b نرسیدیم ($c). اتصال‌تان را بررسی کنید و دوباره امتحان کنید.';
  }

  @override
  String engineText0211(String a, String b) {
    return 'به سرور Lantern در $a:$b نرسیدیم. اتصال‌تان را بررسی کنید و دوباره امتحان کنید.';
  }

  @override
  String get engineText0212 => 'دامنه';

  @override
  String engineText0213(String a) {
    return 'گروه جایگزین: به $a عوض شد (گروهی دیگر).';
  }

  @override
  String engineText0214(String a) {
    return 'گروه جایگزین: به $a عوض شد (همان گروه).';
  }

  @override
  String engineText0215(String a) {
    return 'هشدار درون‌ریزی: $a. بقیهٔ اشتراک عادی درون‌ریزی شد.';
  }

  @override
  String get engineText0216 => 'برچسب ورودی';

  @override
  String get engineText0217 => 'نصب شد';

  @override
  String get engineText0218 =>
      'ساختن هویت WARP روی این شبکه فیلتر است — هویت WARP نه مستقیم ساخته شد نه از راه کارگر';

  @override
  String engineText0219(String a) {
    return 'ساختن هویت WARP روی این شبکه فیلتر است — هویت WARP نه مستقیم ساخته شد نه از راه کارگر ($a)';
  }

  @override
  String get engineText0220 => 'ساختن هویت WARP روی این شبکه فیلتر است.';

  @override
  String get engineText0221 => 'شبکه';

  @override
  String get engineText0222 => 'پورت';

  @override
  String get engineText0223 => 'پروتکل';

  @override
  String engineText0224(String a, String b, String c) {
    return 'مجموعه‌قانون درون‌ریزی شد: $a مقدار قانون از $b از $c ورودی به فهرست‌های مسیریابی سفارشی اضافه شد.';
  }

  @override
  String engineText0225(String a, String b, String c, String d, String e) {
    return 'مجموعه‌قانون درون‌ریزی شد: $a مقدار قانون از $b از $c ورودی به فهرست‌های مسیریابی سفارشی اضافه شد؛ $d ورودی رد شد ($e).';
  }

  @override
  String engineText0226(String a, String b, String c, String d, String e) {
    return 'مجموعه‌قانون درون‌ریزی شد: $a مقدار قانون از $b از $c ورودی به فهرست‌های مسیریابی سفارشی اضافه شد؛ $d ورودی رد شد ($e).';
  }

  @override
  String engineText0227(String a) {
    return 'تعویض سرور Lantern تأیید نشد — نشست هنوز روی $a است.';
  }

  @override
  String get engineText0228 => 'هویت WARP ساخته نشد';

  @override
  String engineText0229(String a) {
    return 'هویت WARP ساخته نشد ($a)';
  }

  @override
  String engineText0230(String a) {
    return 'هویت پینگ Warp ساخته نشد ($a) — پینگ همه پیش از سنجش به یکی نیاز دارد. اتصال را بررسی کنید و دوباره امتحان کنید.';
  }

  @override
  String get engineText0231 =>
      'هویت پینگ Warp ساخته نشد — پینگ همه پیش از سنجش به یکی نیاز دارد. اتصال را بررسی کنید و دوباره امتحان کنید.';

  @override
  String engineText0232(String a, String b, String c) {
    return 'سرور برای $c پاسخ HTTP $a ($b) داد — شاید پیوند اشتباه یا منقضی باشد.';
  }

  @override
  String engineText0233(String a, String b) {
    return 'سرور برای $b پاسخ HTTP $a داد — شاید پیوند اشتباه یا منقضی باشد.';
  }

  @override
  String engineText0234(String a) {
    return 'این کانفیگ به فایل‌های بیرونی اشاره می‌کند ($a) که داخلش نیستند. با گواهی‌ها و کلیدهای درون‌خطی (بلوک‌های <ca> و <cert> و <key>) دوباره خروجی بگیرید و آن فایل را درون‌ریزی کنید.';
  }

  @override
  String engineText0235(String a, String b) {
    return 'ترافیک از $a ($b) بیرون می‌رود.';
  }

  @override
  String engineText0236(String a) {
    return 'ترافیک از $a بیرون می‌رود.';
  }

  @override
  String engineText0237(String a) {
    return 'طرح پروتکل پشتیبانی‌نشده رد شد: $a — هیچ موتوری در Ember آن‌ها را سرویس نمی‌دهد.';
  }

  @override
  String engineText0238(String a) {
    return 'طرح‌های پروتکل پشتیبانی‌نشده رد شدند: $a — هیچ موتوری در Ember آن‌ها را سرویس نمی‌دهد.';
  }

  @override
  String engineText0239(String a) {
    return 'خط لولهٔ به‌روزرسانی: $a، مرتب‌شده بر اساس تأخیر.';
  }

  @override
  String engineText0240(String a, String b) {
    return 'خط لولهٔ به‌روزرسانی: $a، مرتب‌شده بر اساس تأخیر؛ $b.';
  }

  @override
  String engineText0241(String a) {
    return 'خط لولهٔ به‌روزرسانی: $a.';
  }

  @override
  String engineText0242(String a, String b) {
    return 'خط لولهٔ به‌روزرسانی: $a؛ $b.';
  }

  @override
  String get engineText0243 => 'هسته رد کرد: اعتبارسنج در دسترس نیست';

  @override
  String engineText0244(String a) {
    return 'هسته رد کرد: $a';
  }

  @override
  String get engineText0245 => 'سرور قبلی‌اش';

  @override
  String engineText0246(String a) {
    return '$a نگه داشته شد';
  }

  @override
  String engineText0247(String a) {
    return '$a تکراری حذف شد';
  }

  @override
  String engineText0248(String a) {
    return '$a تکراری حذف شد';
  }

  @override
  String engineText0249(String a) {
    return '$a تست شد';
  }

  @override
  String engineText0250(String a, String b) {
    return '$a از $b تست شد';
  }

  @override
  String get engineText0251 => 'هسته به‌موقع به درخواست شروع پاسخ نداد';

  @override
  String get engineText0252 => 'هسته به‌موقع به درخواست توقف پاسخ نداد';

  @override
  String engineText0253(String a) {
    return 'موتور پاسخ داد، ولی دادهٔ واقعی از آن رد نشد ($a) — اتصال شروع نشد';
  }

  @override
  String get engineText0254 =>
      'موتور پاسخ داد، ولی دادهٔ واقعی از آن رد نشد — اتصال شروع نشد';

  @override
  String engineText0255(String a) {
    return 'موتور به‌موقع وصل نشد — بیشتر پروب‌ها با این ناموفق بودند: $a';
  }

  @override
  String engineText0256(String a) {
    return '$a ورودی Clash رد شد (نوعی که Ember سرویس نمی‌دهد)';
  }

  @override
  String engineText0257(String a) {
    return '$a ورودی Clash رد شد (نوعی که Ember سرویس نمی‌دهد)';
  }

  @override
  String engineText0258(String a) {
    return '$a در حین اجرا رسید و دست‌نخورده ماند';
  }

  @override
  String engineText0259(String a) {
    return '$a در حین اجرا رسیدند و دست‌نخورده ماندند';
  }

  @override
  String engineText0260(String a) {
    return '$a کانفیگ پروتکلی دارد که این بیلد نمی‌شناسد و VLESS خوانده شد.';
  }

  @override
  String engineText0261(String a) {
    return '$a کانفیگ قرنطینه شد — هسته نمی‌تواند آن را همان‌طور که گرفته شده اجرا کند';
  }

  @override
  String engineText0262(String a) {
    return '$a کانفیگ پروتکلی دارند که این بیلد نمی‌شناسد و VLESS خوانده شدند.';
  }

  @override
  String engineText0263(String a) {
    return '$a کانفیگ قرنطینه شدند — هسته نمی‌تواند آن‌ها را همان‌طور که گرفته شده‌اند اجرا کند';
  }

  @override
  String engineText0264(String a) {
    return '$a کانفیگ تکراری WireGuard رد شد (از قبل در فهرست بود)';
  }

  @override
  String engineText0265(String a) {
    return '$a کانفیگ تکراری WireGuard رد شد (از قبل در فهرست بودند)';
  }

  @override
  String engineText0266(String a) {
    return '$a از شروع اجرا دیگر در اشتراک نبود';
  }

  @override
  String engineText0267(String a) {
    return '$a از شروع اجرا دیگر در اشتراک نبودند';
  }

  @override
  String engineText0268(String a, String b) {
    return '$a خط کانفیگ خواناناپذیر کنار گذاشته شد ($b)';
  }

  @override
  String engineText0269(String a, String b) {
    return '$a خط کانفیگ خواناناپذیر کنار گذاشته شد ($b)';
  }

  @override
  String engineText0270(String a, String b) {
    return '$a طرح پروتکل پشتیبانی‌نشده کنار گذاشته شد ($b)';
  }

  @override
  String engineText0271(String a, String b) {
    return '$a طرح پروتکل پشتیبانی‌نشده کنار گذاشته شد ($b)';
  }

  @override
  String get engineText0272 =>
      'این منبع پرچم‌های پروکسی و میزبانی را گزارش نمی‌کند';

  @override
  String get engineText0273 => 'به‌عنوان پروکسی علامت خورده';

  @override
  String get engineText0274 => 'آدرس مرکز داده / میزبانی';

  @override
  String get engineText0275 => 'آدرس اپراتور موبایل';

  @override
  String get engineText0276 => 'بدون پرچم پروکسی یا میزبانی';

  @override
  String get engineText0277 => 'همین حالا بررسی شد';

  @override
  String engineText0278(String a) {
    return '$a دقیقه پیش بررسی شد';
  }

  @override
  String engineText0279(String a) {
    return '$a ساعت پیش بررسی شد';
  }

  @override
  String get engineText0280 => 'بررسی اجرا نشد.';

  @override
  String engineText0281(String a) {
    return 'هر $a سرویس از این گره پاسخ دادند.';
  }

  @override
  String get engineText0282 =>
      'هیچ سرویسی پاسخ نداد — شاید گره مرده باشد، یا خروجی‌اش این سایت‌ها را مسدود می‌کند.';

  @override
  String engineText0283(String a, String b) {
    return '$a از $b سرویس از این گره پاسخ دادند.';
  }

  @override
  String get engineText0284 =>
      'پروفایل OpenVPN به‌طور امن ذخیره نشد (گاوصندوق دستگاه در دسترس نیست) — چیزی رمزنشده نوشته نشد.';

  @override
  String get engineText0285 => 'پروفایل درون‌ریزی‌شده';

  @override
  String get engineText0286 =>
      'موتور دیگری متوقف نشد، پس OpenVPN شروع نشد. اول آن را قطع کنید، بعد دوباره وصل شوید.';

  @override
  String engineText0287(String a) {
    return 'OpenVPN متوقف نشد: $a';
  }

  @override
  String get engineText0288 =>
      'OpenVPN متوقف نشد — شاید نشست هنوز در حال اجرا باشد. دوباره «قطع اتصال» را امتحان کنید.';

  @override
  String engineText0289(String a) {
    return 'فایل auth-user-pass ($a)';
  }

  @override
  String engineText0290(String a, String b) {
    return 'فایل $a ($b)';
  }

  @override
  String get engineText0291 => 'در حال راستی‌آزمایی تونل…';

  @override
  String get engineText0292 => 'وضعیت OpenVPN در دسترس نیست';

  @override
  String engineText0293(String a) {
    return '$a لبهٔ دسترس‌پذیر پیدا شد.';
  }

  @override
  String get engineText0294 =>
      'هیچ لبهٔ CDN پاسخ نداد — هر نامزد در دست‌دادن TLS ناموفق بود.';

  @override
  String engineText0295(String a) {
    return 'فقط $a لبه پیش از تمام شدن فهرست پاسخ دادند.';
  }

  @override
  String get engineText0296 => 'هیچ لبهٔ CDN در بودجهٔ زمانی اسکن پاسخ نداد.';

  @override
  String engineText0297(String a) {
    return 'بودجهٔ زمانی اسکن با $a لبهٔ دسترس‌پذیر تمام شد.';
  }

  @override
  String get engineText0298 => 'هیچ لبهٔ CDN برای اسکن پیکربندی نشده است.';

  @override
  String get engineText0299 => 'SSH مبهم‌سازی‌شده با TLS';

  @override
  String get engineText0300 => 'Meek (HTTP پوششی)';

  @override
  String get engineText0301 => 'Meek (QUIC پوششی)';

  @override
  String get engineText0302 => 'Meek (HTTPS بدون پوشش)';

  @override
  String get engineText0303 => 'Meek (بدون پوشش، بلیت نشست)';

  @override
  String get engineText0304 =>
      'دادهٔ ذخیره‌شدهٔ شما را بیلد تازه‌تری از Ember نوشته است — این بیلد آن را بازنویسی نمی‌کند.';

  @override
  String get engineText0305 =>
      'موتور دیگری متوقف نشد، پس Psiphon شروع نشد. اول آن را قطع کنید، بعد دوباره وصل شوید.';

  @override
  String get engineText0306 =>
      'نشست قبلی Psiphon متوقف نشد، پس نشست تازه شروع نشد.';

  @override
  String get engineText0307 =>
      'IP تمیز به پوشش CDN نیاز دارد — در تنظیمات Psiphon روشنش کنید، بعد لبه‌های CDN ← تست همه را اجرا کنید.';

  @override
  String get engineText0308 =>
      'IP تمیز دست‌کم به یک لبهٔ CDN دسترس‌پذیر نیاز دارد — تنظیمات Psiphon ← لبه‌های CDN را باز کنید و تست همه را اجرا کنید.';

  @override
  String get engineText0309 =>
      'روش سرور پروکسی به آدرس پروکسی بالادستی نیاز دارد.';

  @override
  String engineText0310(String a) {
    return 'مهلت اتصال تمام شد — انتهای لاگ Psiphon:\n$a';
  }

  @override
  String get engineText0311 =>
      'Psiphon گفت وصل است، ولی ترافیکی از آن رد نشد — اتصال شروع نشد.';

  @override
  String get engineText0312 =>
      'Psiphon متوقف نشد — شاید نشست هنوز در حال اجرا باشد. دوباره «قطع اتصال» را امتحان کنید.';

  @override
  String get engineText0313 =>
      'Psiphon هنگام شروع گیر کرد و فرایندش دوباره راه افتاد. برای تلاش دوباره «اتصال» را بزنید.';

  @override
  String engineText0314(String a) {
    return '$a ثانیه گذشته و تونلی نیست؛ انتهای لاگ نشست در ادامه می‌آید.';
  }

  @override
  String get engineText0315 => '(لاگ نشست چیزی ننوشت)';

  @override
  String get engineText0316 => 'وضعیت Psiphon در دسترس نیست';

  @override
  String get engineText0317 => 'مستقیم (همهٔ پروتکل‌ها)';

  @override
  String get engineText0318 => 'Conduit (از راه کاربران دیگر)';

  @override
  String get engineText0319 =>
      'پنل دسترس‌پذیر نیست — سرور و URL پنل را بررسی کنید.';

  @override
  String get engineText0320 =>
      'پنل در این آدرس پیدا نشد — URL کامل پنل را با مسیرش بچسبانید.';

  @override
  String get engineText0321 => 'ورود به پنل ناموفق بود — رمز را بررسی کنید.';

  @override
  String get engineText0322 =>
      'ورودهای ناموفق زیاد شد — پنل 5 دقیقه قفل می‌شود. صبر کنید، بعد یک بار امتحان کنید.';

  @override
  String get engineText0323 => 'پنل به شکلی نامنتظره پاسخ داد.';

  @override
  String get engineText0324 => 'بار وضعیت فهرست نیست';

  @override
  String get engineText0325 => 'ردیف وضعیت شیء نیست';

  @override
  String get engineText0326 => 'نام ردیف وضعیت نام پنل نیست';

  @override
  String get engineText0327 => 'بار پروب شیء نیست';

  @override
  String engineText0328(String a) {
    return 'RegionHop · $a';
  }

  @override
  String get engineText0329 =>
      'URnetwork در چهار دقیقه وصل نشد. کمی بعد دوباره امتحان کنید.';

  @override
  String get engineText0330 => 'فهرست مکان‌ها بارگذاری نشد.';

  @override
  String get engineText0331 =>
      'این حساب کلید ذخیره‌شده ندارد — حساب را حذف کنید و دوباره اضافه کنید.';

  @override
  String get engineText0332 => 'نشست دستگاه در گاوصندوق ذخیره نشد.';

  @override
  String get engineText0333 =>
      'اول یک حساب URnetwork اضافه کنید — تنظیمات ← URnetwork حساب‌هایی را نگه می‌دارد که این موتور با آن‌ها وصل می‌شود.';

  @override
  String get engineText0334 =>
      'موتور دیگری متوقف نشد، پس URnetwork شروع نشد. اول آن را قطع کنید، بعد دوباره وصل شوید.';

  @override
  String get engineText0335 =>
      'نشست قبلی URnetwork متوقف نشد، پس نشست تازه شروع نشد. «قطع اتصال» را امتحان کنید، بعد دوباره وصل شوید.';

  @override
  String get engineText0336 => 'URnetwork شروع نشد.';

  @override
  String get engineText0337 =>
      'URnetwork وصل شد، ولی هنوز ترافیکی حرکت نکرده است — نشست اثبات نشده است.';

  @override
  String get engineText0338 =>
      'URnetwork متوقف نشد — نشست هنوز در حال اجراست. دوباره «قطع اتصال» را امتحان کنید.';

  @override
  String get engineText0339 => 'وضعیت UR در دسترس نیست';

  @override
  String get engineText0340 =>
      'URnetwork کلید API را رد کرد — کلید این حساب را بررسی کنید.';

  @override
  String get engineText0341 =>
      'URnetwork دسترس‌پذیر نیست — اتصال را بررسی کنید و دوباره امتحان کنید.';

  @override
  String get engineText0342 => 'URnetwork به شکلی نامنتظره پاسخ داد.';

  @override
  String get engineText0343 => 'موجودی شیء نیست';

  @override
  String get engineText0344 => 'بار پروکسی‌ها شیء نیست';

  @override
  String get engineText0345 => 'بار مکان‌ها شیء نیست';

  @override
  String engineText0346(String a) {
    return '$a · SOCKS';
  }

  @override
  String engineText0347(String a) {
    return '$a · HTTP';
  }

  @override
  String engineText0348(String a) {
    return '$a · HTTPS';
  }

  @override
  String get engineText0349 => 'createProxy به کشور یا bestAvailable نیاز دارد';

  @override
  String get engineText0350 =>
      'جست‌وجوی عادی وصل شد — جست‌وجوی عمیق لازم نیست.';

  @override
  String get engineText0351 =>
      'برای این تلاش جست‌وجوی عمیق قبلاً اجرا شده است.';

  @override
  String get engineText0352 =>
      'جست‌وجوی عادی نامزد پیدا کرد ولی هیچ‌کدام وصل نشدند — جست‌وجوی طولانی‌تر همان نامزدها را پیدا می‌کند.';

  @override
  String get engineText0353 =>
      'جست‌وجوی عادی چیزی پیدا نکرد — جست‌وجوی عمیق (تا 3 دقیقه) نقطه‌پایان‌های بیشتری را اسکن می‌کند.';

  @override
  String engineText0354(String a) {
    return 'برای $a نقطه‌پایانی حل نشد — همتای قبلی هنوز برقرار است. اتصال را بررسی کنید و دوباره امتحان کنید.';
  }

  @override
  String get engineText0355 => 'کلادفلر برای این حساب WARP را فعال نکرد.';

  @override
  String get engineText0356 => 'کلادفلر بدون هویت قابل استفاده پاسخ داد.';

  @override
  String get engineText0357 => 'Mirage · تقسیم ClientHello';

  @override
  String get engineText0358 => 'F1 · فقط بایت اول';

  @override
  String get engineText0359 => 'F2 · تقسیم بعد از 5 بایت';

  @override
  String get engineText0360 => 'F3 · تقسیم در 5، بعد رکوردهای 1 بایتی';

  @override
  String get engineText0361 =>
      'F6 · رکوردهای 16 بایتی، با فاصلهٔ 10 میلی‌ثانیه';

  @override
  String get engineText0362 =>
      'F7 · رکوردهای 32 بایتی، با فاصلهٔ 50 میلی‌ثانیه';

  @override
  String get engineText0363 => 'F8 · دو رکورد، تقسیم از وسط';

  @override
  String get engineText0364 => 'F9 · رکورد 300 بایتی، بعد رکوردهای 32 بایتی';

  @override
  String get engineText0365 =>
      'F12 · رکوردهای 75 بایتی، با فاصلهٔ 15 میلی‌ثانیه';

  @override
  String get engineText0366 =>
      'F13 · رکوردهای 150 بایتی، با فاصلهٔ 15 میلی‌ثانیه';

  @override
  String get engineText0367 => 'F14 · رکوردهای 1 بایتی، با فاصلهٔ 1 میلی‌ثانیه';

  @override
  String get engineText0368 =>
      'F15 · تقسیم در 5، بعد رکوردهای 1 بایتی، با فاصلهٔ 1 میلی‌ثانیه';

  @override
  String get engineText0369 => 'Z1 · تقسیم چندگانهٔ Zapret (2 / 5 / 10 / 18)';

  @override
  String get engineText0370 => 'Z1R · تقسیم چندگانهٔ Zapret، باند تصادفی';

  @override
  String get engineText0371 => 'Z2 · تقسیم Zapret، رکوردهای ریز (1 / 3 / 7)';

  @override
  String get engineText0372 => 'Z3 · فریب Zapret، بعد تقسیم‌ها';

  @override
  String get engineText0373 => 'Z4 · تقسیم چندگانهٔ Zapret، قطعه‌های با تأخیر';

  @override
  String get engineText0374 => 'Z5 · تقسیم چندگانهٔ Zapret، برش‌های متراکم';

  @override
  String get engineText0375 =>
      'مجموعه‌های رمز تنظیم شده‌اند، ولی هسته فقط با اثرانگشت «unsafe» آن‌ها را رعایت می‌کند. اثرانگشت را unsafe کنید، یا مجموعه‌های رمز را پاک کنید.';

  @override
  String engineText0376(String a) {
    return 'این ترنسپورت معمولاً ALPN http/1.1 می‌خواهد (پروفایل فعلاً $a پیشنهاد می‌دهد).';
  }

  @override
  String get engineText0377 =>
      'اثرانگشت شبیه پین گواهی است (64 نویسهٔ هگز) — آن را در فیلد پین گواهی بگذارید.';

  @override
  String engineText0378(String a) {
    return 'تعریف استخر گره ناشناخته نام می‌برد: $a';
  }

  @override
  String engineText0379(String a) {
    return 'گرهٔ استخر ناشناخته: $a';
  }

  @override
  String get engineText0380 => 'گره قرنطینه شد';

  @override
  String get engineText0381 =>
      'متعادل‌کننده دست‌کم به دو عضو قابل سرویس نیاز دارد';

  @override
  String engineText0382(String a) {
    return 'پل L3 فقط برای پروفایل‌های WireGuard / Tailscale است — $a روی مسیر عادی اجرا می‌شود.';
  }

  @override
  String engineText0383(String a) {
    return 'پروفایل WireGuard ‏$a کلید خصوصی ندارد، پس پل L3 نمی‌تواند آن را شروع کند.';
  }

  @override
  String engineText0384(String a) {
    return 'پروفایل WireGuard ‏$a آدرس اختصاص‌یافته ندارد، پس پل L3 نمی‌تواند آن را شروع کند.';
  }

  @override
  String engineText0385(String a) {
    return 'پروفایل WireGuard ‏$a همتا ندارد، پس پل L3 نمی‌تواند آن را شروع کند.';
  }

  @override
  String engineText0386(String a) {
    return 'پروفایل WireGuard ‏$a پورت همتای معتبر ندارد، پس پل L3 نمی‌تواند آن را شروع کند.';
  }

  @override
  String engineText0387(String a, String b) {
    return 'پروفایل WireGuard ‏$a ورودی AllowedIPs نامعتبر دارد ($b)، پس پل L3 نمی‌تواند آن را شروع کند.';
  }

  @override
  String engineText0388(String a) {
    return 'پروفایل Tailscale ‏$a کلید احراز هویت ندارد، پس پل L3 نمی‌تواند آن را شروع کند.';
  }

  @override
  String engineText0389(String a) {
    return 'توقف ناموفق بود: $a';
  }

  @override
  String get engineText0390 => 'وضعیت پل در دسترس نیست';

  @override
  String get engineText0391 => 'آدرس IPv4 نامعتبر';

  @override
  String engineText0392(String a) {
    return 'Concord پروفایل‌های $a را سرویس نمی‌دهد';
  }

  @override
  String get engineText0393 => 'پروفایل آدرس سرور ندارد';

  @override
  String get engineText0394 => 'پروفایل پورت سرور معتبر ندارد';

  @override
  String get engineText0395 =>
      'پروفایل finalMask دارد که Concord نمی‌تواند اعمال کند';

  @override
  String get engineText0396 =>
      'پروفایل حالت dial دارد که Concord نمی‌تواند اعمال کند';

  @override
  String get engineText0397 =>
      'پروفایل رمزنگاری VLESS دارد که Concord نمی‌تواند اعمال کند';

  @override
  String get engineText0398 =>
      'پروفایل پین گواهی TLS دارد که Concord نمی‌تواند اعمال کند';

  @override
  String get engineText0399 =>
      'پروفایل پین‌های گواهی TLS دارد که Concord نمی‌تواند اعمال کند';

  @override
  String get engineText0400 =>
      'پروفایل راستی‌آزمایی REALITY PQ دارد که Concord نمی‌تواند اعمال کند';

  @override
  String get engineText0401 =>
      'پروفایل ماسک XDNS/XICMP دارد که Concord نمی‌تواند اعمال کند';

  @override
  String get engineText0402 =>
      'پروفایل به درگاه شبکه شماره می‌گیرد که Concord نمی‌تواند حلش کند';

  @override
  String get engineText0403 =>
      'پروفایل شکل‌دهی ضدفیلتر دارد که Concord نمی‌تواند اعمال کند';

  @override
  String get engineText0404 =>
      'پروفایل از راه یک پرش desync شماره گرفته می‌شود که Concord نمی‌تواند اعمال کند';

  @override
  String get engineText0405 =>
      'پروفایل mux را تحمیل می‌کند که Concord نمی‌تواند اعمال کند';

  @override
  String get engineText0406 =>
      'پروفایل مجموعه‌های رمز TLS دارد که Concord نمی‌تواند اعمال کند';

  @override
  String get engineText0407 =>
      'پروفایل REALITY spiderX دارد که Concord نمی‌تواند اعمال کند';

  @override
  String get engineText0408 =>
      'پروفایل gRPC authority دارد که Concord نمی‌تواند اعمال کند';

  @override
  String get engineText0409 =>
      'پروفایل تنظیمات ECH دارد که Concord نمی‌تواند اعمال کند';

  @override
  String get engineText0410 =>
      'پروفایل اثرانگشت TLS دارد که Concord نمی‌تواند اعمال کند';

  @override
  String get engineText0411 =>
      'پروفایل تنظیمات ALPN دارد که Concord نمی‌تواند اعمال کند';

  @override
  String engineText0412(String a) {
    return 'Concord لایهٔ امنیتی «$a» را سرویس نمی‌دهد';
  }

  @override
  String engineText0413(String a) {
    return 'Concord برای پروفایل‌های $a ‏REALITY سرویس نمی‌دهد';
  }

  @override
  String get engineText0414 => 'پروفایل REALITY به کلید عمومی‌اش نیاز دارد';

  @override
  String get engineText0415 =>
      'کلید عمومی REALITY از آن‌هایی نیست که Concord بتواند اعمال کند';

  @override
  String get engineText0416 =>
      'شناسهٔ کوتاه REALITY از آن‌هایی نیست که Concord بتواند اعمال کند';

  @override
  String engineText0417(String a) {
    return 'Concord روی ترنسپورت «$a» ‏REALITY سرویس نمی‌دهد';
  }

  @override
  String engineText0418(String a) {
    return 'Concord برای پروفایل‌های $a لایهٔ TLS سرویس نمی‌دهد';
  }

  @override
  String engineText0419(String a) {
    return 'Concord ترنسپورت «$a» را سرویس نمی‌دهد';
  }

  @override
  String engineText0420(String a) {
    return 'Concord ترنسپورت «$a» را برای Trojan سرویس نمی‌دهد';
  }

  @override
  String get engineText0421 =>
      'پروفایل ترنسپورت h2 بدون TLS دارد که Concord نمی‌تواند اعمال کند';

  @override
  String get engineText0422 =>
      'پروفایل نوع استتار سرآیند دارد که Concord نمی‌تواند اعمال کند';

  @override
  String get engineText0423 =>
      'پروفایل سرآیندهای ترنسپورت دارد که Concord نمی‌تواند اعمال کند';

  @override
  String get engineText0424 =>
      'پروفایل دادهٔ زودهنگام WebSocket دارد که Concord نمی‌تواند اعمال کند';

  @override
  String get engineText0425 =>
      'پروفایل تنظیمات اضافی XHTTP دارد که Concord نمی‌تواند اعمال کند';

  @override
  String engineText0426(String a) {
    return 'پروفایل تنظیمات اضافی XHTTP ($a) دارد که Concord نمی‌تواند اعمال کند';
  }

  @override
  String get engineText0427 =>
      'پروفایل حالت XHTTP دارد که Concord نمی‌تواند اعمال کند';

  @override
  String get engineText0428 =>
      'پروفایل حالت gRPC دارد که Concord نمی‌تواند اعمال کند';

  @override
  String get engineText0429 =>
      'پروفایل نام سرویس gRPC دارد که Concord نمی‌تواند اعمال کند';

  @override
  String get engineText0430 =>
      'پروفایل حالت ترنسپورت دارد که Concord نمی‌تواند اعمال کند';

  @override
  String engineText0431(String a) {
    return 'Concord ترنسپورت «$a» را برای Mieru سرویس نمی‌دهد';
  }

  @override
  String engineText0432(String a, String b) {
    return 'Concord ترنسپورت «$a» را برای $b سرویس نمی‌دهد';
  }

  @override
  String get engineText0433 =>
      'پروفایل flow دارد که Concord نمی‌تواند اعمال کند';

  @override
  String get engineText0434 =>
      'پروفایل flow ویژن بدون TLS دارد که Concord نمی‌تواند اعمال کند';

  @override
  String engineText0435(String a) {
    return 'Concord روی ترنسپورت «$a» flow ویژن سرویس نمی‌دهد';
  }

  @override
  String get engineText0436 => 'پروفایل UUID ندارد';

  @override
  String get engineText0437 =>
      'UUID پروفایل از آن‌هایی نیست که Concord بتواند اعمال کند';

  @override
  String get engineText0438 =>
      'پروفایل رمز VMess دارد که Concord نمی‌تواند اعمال کند';

  @override
  String get engineText0439 => 'پروفایل رمز ندارد';

  @override
  String get engineText0440 => 'پروفایل رمز TUIC ندارد';

  @override
  String get engineText0441 =>
      'پروفایل انتخاب ازدحام TUIC دارد که Concord نمی‌تواند اعمال کند';

  @override
  String get engineText0442 =>
      'پروفایل حالت رلهٔ UDP توییک دارد که Concord نمی‌تواند اعمال کند';

  @override
  String get engineText0443 =>
      'پروفایل ضربان TUIC دارد که Concord نمی‌تواند اعمال کند';

  @override
  String get engineText0444 => 'پروفایل روش Shadowsocks ندارد';

  @override
  String engineText0445(String a) {
    return 'Concord رمز Shadowsocks «$a» را سرویس نمی‌دهد';
  }

  @override
  String get engineText0446 => 'پروفایل WireGuard جفت‌کلید ندارد';

  @override
  String get engineText0447 =>
      'کلیدهای WireGuard از آن‌هایی نیستند که Concord بتواند اعمال کند';

  @override
  String get engineText0448 => 'پروفایل SSH رمز یا کلید خصوصی ندارد';

  @override
  String get engineText0449 => 'پروفایل نام کاربری ندارد';

  @override
  String engineText0450(String a) {
    return 'Concord ‏obfs هیستریا2 «$a» را سرویس نمی‌دهد';
  }

  @override
  String get engineText0451 =>
      'پروفایل obfs هیستریا2 بدون رمز دارد که Concord نمی‌تواند اعمال کند';

  @override
  String get engineText0452 =>
      'پروفایل اندازه‌های بستهٔ gecko دارد که Concord نمی‌تواند اعمال کند';

  @override
  String get engineText0453 =>
      'پروفایل انتخاب ازدحام Hysteria2 دارد که Concord نمی‌تواند اعمال کند';

  @override
  String get engineText0454 =>
      'پروفایل بازهٔ پورت Hysteria2 دارد که Concord نمی‌تواند اعمال کند';

  @override
  String engineText0455(String a) {
    return 'Concord نسخهٔ Snell ‏$a را سرویس نمی‌دهد';
  }

  @override
  String engineText0456(String a) {
    return 'Concord ‏obfs اسنل «$a» را سرویس نمی‌دهد';
  }

  @override
  String get engineText0457 =>
      'پروفایل گزینه‌های NaiveProxy (insecure_concurrency) دارد که Concord نمی‌تواند اعمال کند';

  @override
  String engineText0458(String a) {
    return 'پروفایل گزینه‌های NaiveProxy ($a) دارد که Concord نمی‌تواند اعمال کند';
  }

  @override
  String get engineText0459 =>
      'افزونهٔ shadow-tls شدوساکس میزبان یا رمزی ندارد که Concord بتواند اعمال کند';

  @override
  String engineText0460(String a) {
    return 'Concord گزینهٔ افزونهٔ Shadowsocks «$a» را نمی‌تواند اعمال کند';
  }

  @override
  String engineText0461(String a) {
    return 'Concord افزونهٔ Shadowsocks «$a» را سرویس نمی‌دهد';
  }

  @override
  String engineText0462(String a) {
    return 'Concord حالت افزونهٔ Shadowsocks «$a» را سرویس نمی‌دهد';
  }

  @override
  String engineText0463(String a) {
    return 'Concord حالت obfs شدوساکس «$a» را سرویس نمی‌دهد';
  }

  @override
  String get engineText0464 =>
      'پروفایل نقطه‌پایان‌های جایگزین WireGuard دارد که مسیر WireGuard ساده به آن‌ها شماره می‌گیرد و Concord نمی‌تواند';

  @override
  String get engineText0465 =>
      'پروفایل افزونه‌های رابط WireGuard دارد که Concord نمی‌تواند اعمال کند';

  @override
  String get engineText0466 =>
      'آدرس محلی WireGuard از آن‌هایی نیست که Concord بتواند اعمال کند';

  @override
  String get engineText0467 =>
      'پروفایل آدرس‌های محلی WireGuard دارد که Concord نمی‌تواند اعمال کند';

  @override
  String get engineText0468 =>
      'IPهای مجاز WireGuard از آن‌هایی نیستند که Concord بتواند اعمال کند';

  @override
  String get engineText0469 =>
      'بایت‌های رزروشدهٔ WireGuard از آن‌هایی نیستند که Concord بتواند اعمال کند';

  @override
  String get engineText0470 =>
      'پروفایل پارامترهای AmneziaWG دارد که Concord نمی‌تواند اعمال کند';

  @override
  String engineText0471(String a) {
    return 'پروتکل را هسته پشتیبانی نمی‌کند: $a';
  }

  @override
  String engineText0472(String a) {
    return 'JSON نامعتبر: $a';
  }

  @override
  String get engineText0473 => 'سطح بالا باید شیء JSON باشد: \"key\": ...';

  @override
  String engineText0474(String a) {
    return 'VPN دیگری ($a) همین حالا فعال است و تونل را نگه داشته — Ember تا قطع شدن آن وصل نمی‌شود.';
  }

  @override
  String get engineText0475 =>
      'VPN دیگری همین حالا فعال است و تونل را نگه داشته — Ember تا قطع شدن آن وصل نمی‌شود.';

  @override
  String get engineText0476 =>
      'VPN همیشه‌روشن با قفل در تنظیمات سیستم تنظیم شده است: سیستم همهٔ ترافیک بیرون آن VPN را مسدود می‌کند و تونل را از Ember پس می‌گیرد.';

  @override
  String get engineText0477 =>
      'VPN همیشه‌روشن در تنظیمات سیستم تنظیم شده است: سیستم هر بار آن VPN دوباره راه بیفتد شاید تونل را از Ember پس بگیرد.';

  @override
  String engineText0478(String a) {
    return 'VPN دیگری ($a) نصب است و شاید برای تونل با Ember بجنگد.';
  }

  @override
  String get engineText0479 =>
      'خود تست STUN اجرا نشد، پس نوع NAT ناشناخته است — این چیزی دربارهٔ مسدود بودن UDP در این مسیر نمی‌گوید.';

  @override
  String engineText0480(String a) {
    return 'NAT مخروطی — هر سرور STUN همان پورت نگاشته‌شده را دید، پس نگاشت‌های ورودی دوباره قابل استفاده‌اند ($a).';
  }

  @override
  String engineText0481(String a) {
    return 'NAT متقارن — هر سرور STUN پورت نگاشته‌شدهٔ متفاوتی دید، پس برای هر مقصد نگاشت تازه‌ای ساخته می‌شود ($a).';
  }

  @override
  String get engineText0482 =>
      'هیچ سرور STUN روی UDP پاسخ نداد — UDP در این مسیر مسدود یا فیلتر به نظر می‌رسد.';

  @override
  String engineText0483(String a) {
    return 'فقط یک سرور STUN پاسخ داد ($a) — برای تشخیص NAT مخروطی از متقارن کافی نیست.';
  }

  @override
  String get engineText0484 => 'سرور به اتصال ساده پاسخ می‌دهد';

  @override
  String engineText0485(String a, String b, String c) {
    return '$a:$b در $c میلی‌ثانیه پاسخ داد.';
  }

  @override
  String get engineText0486 => 'دست‌دادن TLS پاسخ می‌دهد';

  @override
  String get engineText0487 =>
      'سرور دست‌دادن TLS را با نام این پروفایل کامل کرد.';

  @override
  String get engineText0488 =>
      'دست‌دادن TLS ریست شد یا به مهلت خورد — روی شبکهٔ فیلترشده این نشانهٔ کلاسیک مسدود شدن نام سرور است. شکل قطعه‌بندی یا ECH شاید رد شود.';

  @override
  String get engineText0489 => 'درخواست واقعی رد می‌شود';

  @override
  String engineText0490(String a) {
    return 'درخواستی از این پروفایل در $a میلی‌ثانیه پاسخ داد، با حل خود هسته.';
  }

  @override
  String get engineText0491 =>
      'شاید نقطهٔ ورود پاسخ دهد، ولی هیچ درخواست واقعی از پروفایل برنگشت. شاید سرور پر یا مرده باشد، یا نشست بعد از دست‌دادن منجمد می‌شود.';

  @override
  String get engineText0492 => 'نوع NAT (STUN)';

  @override
  String get engineText0493 => 'پل L3';

  @override
  String get engineText0494 => 'نشست پل L3 برقرار است';

  @override
  String engineText0495(String a) {
    return 'نشست زنده از تونل پل $a اجرا می‌شود؛ پورت پروکسی محلی برای پروب ندارد.';
  }

  @override
  String get engineText0496 => 'ترافیک داخل تونل رد می‌شود';

  @override
  String get engineText0497 =>
      'پل گزارش داده ترافیک از تونل جریان دارد — صفحهٔ داده اثبات شده است.';

  @override
  String get engineText0498 =>
      'پل برقرار است ولی هنوز ترافیکی از آن اثبات نشده، پس نام‌ها و دادهٔ داخل تونل راستی‌آزمایی نشده‌اند.';

  @override
  String get engineText0499 => 'پورت پروکسی محلی باز است';

  @override
  String engineText0500(String a, String b) {
    return 'هستهٔ تونل روی $a:$b گوش می‌دهد.';
  }

  @override
  String engineText0501(String a, String b) {
    return 'روی $a:$b چیزی گوش نمی‌دهد — هستهٔ تونل در حال اجرا نیست.';
  }

  @override
  String get engineText0502 => 'نام‌ها حل می‌شوند و داده داخل تونل رد می‌شود';

  @override
  String engineText0503(String a) {
    return 'درخواستی با نام از تونل در $a میلی‌ثانیه پاسخ داد — DNS داخل تونل کار می‌کند.';
  }

  @override
  String get engineText0504 =>
      'پورت باز است ولی درخواستی با نام برنگشت: یا DNS داخل تونل ناموفق است یا مسیر داده منجمد است.';

  @override
  String get engineText0505 => 'هویت خروجی';

  @override
  String get engineText0506 => 'Control D';

  @override
  String get engineText0507 => 'وضعیت dnstt در دسترس نیست';

  @override
  String get engineText0508 => 'استوک';

  @override
  String get engineText0509 =>
      'کانفیگ دقیقاً همان‌طور که ذخیره شده — خط مبنایی که اتصال امروز به آن شماره می‌گیرد.';

  @override
  String get engineText0510 => 'قطعه‌بندی TLS (F12)';

  @override
  String get engineText0511 =>
      'ClientHello در رکوردهای 75 بایتی، با فاصلهٔ 15 میلی‌ثانیه.';

  @override
  String get engineText0512 => 'اثرانگشت unsafe + مجموعه‌های رمز';

  @override
  String get engineText0513 =>
      'ترتیب مجموعه‌رمز unfilter با اثرانگشت unsafe. نیمهٔ اثرانگشت روی ترنسپورت‌های KCP کاری نمی‌کند.';

  @override
  String get engineText0514 => 'بایت فوری dialMode (oob.0)';

  @override
  String get engineText0515 => 'یک بایت فوری به اولین نوشتن چسبیده است.';

  @override
  String get engineText0516 => 'تقسیم Mirage ClientHello';

  @override
  String get engineText0517 =>
      'رکورد صفرطول، رکورد 104 بایتی، بعد رکوردهای 1 بایتی.';

  @override
  String get engineText0518 => 'قطعه‌بندی: فقط بایت اول';

  @override
  String get engineText0519 =>
      'اولین بایت ClientHello در رکورد خودش سفر می‌کند.';

  @override
  String get engineText0520 => 'قطعه‌بندی F2: دو بایت اول، بعد بقیه';

  @override
  String get engineText0521 =>
      'دو بایت اول ClientHello هر کدام در رکورد خودشان سفر می‌کنند، بعد بقیه یکجا می‌رود.';

  @override
  String get engineText0522 => 'قطعه‌بندی F3: سر کوچک، دم بزرگ';

  @override
  String get engineText0523 =>
      'رکورد اول 5 بایتی، بعد باقی‌مانده در یک رکورد بزرگ.';

  @override
  String get engineText0524 => 'قطعه‌بندی F6: برش‌های متوسط زیاد';

  @override
  String get engineText0525 =>
      'ClientHello به رشته‌ای از رکوردهای 64 بایتی بریده شده است.';

  @override
  String get engineText0526 => 'قطعه‌بندی F7: برش‌های پیش‌رونده';

  @override
  String get engineText0527 =>
      'رکوردها در راه بزرگ می‌شوند — 10، 50، 100، بعد هر کدام 200 بایت.';

  @override
  String get engineText0528 => 'قطعه‌بندی F8: خرد کردن جفت‌رکورد';

  @override
  String get engineText0529 => 'سر ClientHello دو بایت دو بایت بریده شده است.';

  @override
  String get engineText0530 => 'قطعه‌بندی F9: پروب طول SNI';

  @override
  String get engineText0531 => 'رکوردهای زوج 24 بایتی در سراسر ناحیهٔ نام.';

  @override
  String get engineText0532 => 'قطعه‌بندی F13: چکهٔ آهسته';

  @override
  String get engineText0533 =>
      'رکوردهای 8 بایتی با فاصلهٔ 50 میلی‌ثانیه فرستاده می‌شوند، پس hello مثل چکهٔ آهسته می‌رسد.';

  @override
  String get engineText0534 => 'قطعه‌بندی F14: رکورد اول بزرگ';

  @override
  String get engineText0535 => 'رکورد اول 512 بایتی، بعد یکی 64 بایتی.';

  @override
  String get engineText0536 => 'قطعه‌بندی F15: تقسیم دو رکوردی';

  @override
  String get engineText0537 => 'hello به دو رکورد 100 بایتی تقسیم شده است.';

  @override
  String get engineText0538 => 'تقسیم چندگانهٔ Zapret';

  @override
  String get engineText0539 =>
      'ناهمگام‌سازی به سبک Zapret: ClientHello در 2، 5، 10 و 18 بایت بریده می‌شود، پس هیچ مرز رکوردی کل نام را آشکار نمی‌کند.';

  @override
  String get engineText0540 => 'تقسیم چندگانهٔ Zapret، تصادفی';

  @override
  String get engineText0541 =>
      'ناهمگام‌سازی به سبک Zapret با موقعیت‌های برش تصادفی برای هر اتصال دور هندسهٔ تقسیم چندگانه — الگو هر بار اتصال عوض می‌شود.';

  @override
  String get engineText0542 => 'تقسیم Zapret، رکوردهای ریز';

  @override
  String get engineText0543 =>
      'ناهمگام‌سازی به سبک Zapret: برش در 1، 3 و 7 بایت، بعد بقیه یکجا سفر می‌کند.';

  @override
  String get engineText0544 => 'فریب Zapret، بعد تقسیم‌ها';

  @override
  String get engineText0545 =>
      'رکورد اول صفرطول — جایگزین قطعه‌بند برای بستهٔ اول جعلی Zapret — بعد تقسیم در 2 و 104 بایت.';

  @override
  String get engineText0546 => 'تقسیم چندگانهٔ Zapret، با تأخیر';

  @override
  String get engineText0547 =>
      'ناهمگام‌سازی به سبک Zapret: برش‌های تقسیم چندگانه در 2، 5، 10 و 18 بایت، با مکث 10 میلی‌ثانیه بین قطعه‌ها تا هر برش قطعهٔ TCP خودش باشد و در یک نوشتن ادغام نشود.';

  @override
  String get engineText0548 => 'تقسیم چندگانهٔ Zapret، برش‌های متراکم';

  @override
  String get engineText0549 =>
      'ناهمگام‌سازی به سبک Zapret: برش‌ها در سراسر نام تکرار می‌شوند — در 1، 3، 6، 10، 15، 21، 28 و 36 بایت — پس هیچ پنجرهٔ بازسازی کوچکی کل SNI را نگه نمی‌دارد.';

  @override
  String get engineText0550 => 'موتور Zapret: تقسیم چندگانهٔ SNI';

  @override
  String get engineText0551 =>
      'موتور ناهمگام‌سازی Zapret (ciadpi) به‌عنوان پروکسی محلی: شماره‌گیری سرور از آن رد می‌شود و ClientHello را در SNI+2 و SNI+5 به قطعه می‌برد.';

  @override
  String get engineText0552 => 'موتور Zapret: تقسیم رکورد TLS';

  @override
  String get engineText0553 =>
      'موتور Zapret ‏ClientHello را داخل SNI (در SNI+3) به رکوردهای TLS جدا تقسیم می‌کند — لایه‌بندی معتبر TLS که فیلتر نمی‌تواند به هم بچسباند.';

  @override
  String get engineText0554 => 'موتور Zapret: بستهٔ اول جعلی';

  @override
  String get engineText0555 =>
      'موتور Zapret قطعهٔ اول جعلی با نام فریبنده (www.google.com) و TTL در حال مرگ می‌فرستد، بعد دست‌دادن واقعی — فیلتر فریب را می‌خواند، قطعه هرگز نمی‌رسد.';

  @override
  String get engineText0556 => 'موتور Zapret: بی‌نظمی';

  @override
  String get engineText0557 =>
      'موتور Zapret قطعهٔ زیر برش SNI را آخر می‌فرستد؛ پشته ترتیب را برمی‌گرداند، پنجرهٔ فیلتر اول بسته می‌شود.';

  @override
  String get engineText0558 => 'موتور Zapret: بایت خارج از باند';

  @override
  String get engineText0559 =>
      'موتور Zapret یک بایت در برش SNI را به‌صورت دادهٔ فوری TCP (خارج از باند) می‌فرستد که بازسازنده‌های جریان در مسیر دورش می‌اندازند.';

  @override
  String get engineText0560 => 'موتور Zapret: بی‌نظمی + OOB';

  @override
  String get engineText0561 =>
      'موتور Zapret بی‌نظمی را با بایت خارج از باند در برش SNI ترکیب می‌کند.';

  @override
  String get engineText0562 => 'SNI با حروف مخلوط';

  @override
  String get engineText0563 =>
      'نام سرور با حروف مخلوط فرستاده می‌شود که فیلترهای بایت‌دقیق از دستش می‌دهند.';

  @override
  String get engineText0564 =>
      'ClientHello رمز‌شده، با کلیدهای عمومی ECH کلادفلر.';

  @override
  String get engineText0565 => 'شکل unfilter';

  @override
  String get engineText0566 =>
      'اثرانگشت unfilter، ترتیب رمز و ماسک hello با هم.';

  @override
  String get engineText0567 => 'نویز TCP';

  @override
  String get engineText0568 =>
      'بسته‌های نویز Freedom پیش از ترافیک UDP — در این هسته فقط برای مقصدهای UDP فرستاده می‌شوند، پس پروفایل TCP از این استراتژی تغییری نمی‌بیند.';

  @override
  String engineText0569(String a) {
    return 'خوراک استراتژی پاسخ HTTP $a داد — بعداً دوباره امتحان کنید.';
  }

  @override
  String get engineText0570 =>
      'خوراک استراتژی برای پذیرش امن بیش از حد بزرگ است.';

  @override
  String get engineText0571 =>
      'به خوراک استراتژی نرسیدیم — اتصال‌تان را بررسی کنید و دوباره امتحان کنید.';

  @override
  String get engineText0572 => 'خوراک استراتژی JSON معتبر نیست.';

  @override
  String get engineText0573 => 'خوراک استراتژی سند استراتژی نیست.';

  @override
  String engineText0574(String a) {
    return 'خوراک استراتژی نسخهٔ قالب $a را به کار می‌برد که این بیلد نمی‌تواند بخواند — برای گرفتن استراتژی‌های تازه برنامه را به‌روز کنید.';
  }

  @override
  String get engineText0575 => 'خوراک استراتژی فهرست استراتژی‌اش را ندارد.';

  @override
  String get engineText0576 => 'پروفایلی برای انتخاب نیست.';

  @override
  String get engineText0577 =>
      'هنوز روی این شبکه نتیجهٔ تست تأخیر نیست — اول تست تأخیر اجرا کنید.';

  @override
  String get engineText0578 =>
      'هر پروفایل تست‌شده در آخرین تست‌های تأخیرش روی این شبکه ناموفق بود — انتخاب امنی نیست.';

  @override
  String engineText0579(String a, String b, String c, String d, String e) {
    return '$a ($b/$c) سریع‌ترین پایدار روی این شبکه است — $d تست خوب، حدود $e میلی‌ثانیه.';
  }

  @override
  String get engineText0580 => 'خروجی سازنده';

  @override
  String get engineText0581 => 'تکمیل تنظیمات جریان';

  @override
  String get engineText0582 => 'تزریق DNS';

  @override
  String get engineText0583 => 'اعمال mux';

  @override
  String get engineText0584 => 'اعمال قطعه‌بندی';

  @override
  String get engineText0585 => 'پوشش متعادل‌کننده';

  @override
  String get engineText0586 => 'زنجیره‌سازی underlay/dialerProxy';

  @override
  String get engineText0587 => 'بخش آمار';

  @override
  String get engineText0588 => 'مهر حل نام سرور';

  @override
  String get engineText0589 => '(کانفیگ مؤثر در دسترس نیست)';

  @override
  String get engineText0590 =>
      '(کانفیگ مؤثر بخش‌های dns/routing/sniffing ندارد)';

  @override
  String engineText0591(String a) {
    return 'هنوز هیچ موتوری در Ember ‏$a را سرویس نمی‌دهد.';
  }

  @override
  String engineText0592(String a) {
    return 'افزونهٔ Shadowsocks آن ($a) را هستهٔ همراه نمی‌تواند اعمال کند.';
  }

  @override
  String get engineText0593 => 'منبع پیش‌فرض 1';

  @override
  String get engineText0594 => 'منبع پیش‌فرض 2';

  @override
  String engineText0595(String a, String b) {
    return '$a: نقطه‌پایان $b آدرس محلی/خصوصی است — نمی‌تواند سرور عمومی باشد.';
  }

  @override
  String engineText0596(String a, String b) {
    return '$a: نقطه‌پایان $b آدرس حل‌کنندهٔ DNS عمومی است — شکل شناخته‌شدهٔ تلهٔ حمل DNS.';
  }

  @override
  String engineText0597(String a) {
    return 'پیوندی پارامتر «$a» دارد — بار شناسهٔ دستگاه؛ در هیچ فیلدی درون‌ریزی نشد.';
  }

  @override
  String get engineText0598 =>
      'DNS حل نمی‌شود — شکل‌های مدیریت‌شدهٔ DNS-over-TCP / DNSCrypt را در تنظیمات امتحان کنید، یا آزمایشگاه DPI را.';

  @override
  String get engineText0599 =>
      'TCP هرگز وصل نمی‌شود — نقطه‌پایان دسترس‌ناپذیر است یا ریست می‌شود؛ کانفیگ دیگری امتحان کنید، یا اسکن SNI برای جلوی فهرست‌سفید را.';

  @override
  String get engineText0600 =>
      'TLS وسط دست‌دادن ریست می‌شود — امضای کلاسیک فیلتر SNI؛ آزمایشگاه DPI را اجرا کنید یا جلوی SNI اسکن‌شده را فعال کنید.';

  @override
  String get engineText0601 =>
      'دست‌دادن پاسخ می‌دهد، بعد منجمد می‌شود — امضای دست‌دادن-بعد-انجماد اپراتور؛ آزمایشگاه DPI را اجرا کنید و شکل برنده‌اش را امتحان کنید، یا MTU تونل را پایین بیاورید.';

  @override
  String get engineText0602 =>
      'درخواست‌های کوچک رد می‌شوند ولی حجم گیر می‌کند — احتمالاً سیاه‌چالهٔ MTU؛ کشف خودکار MTU را فعال کنید یا 1400/1280 بگذارید.';

  @override
  String get engineText0603 => 'امضای خاصی نخورد — ژورنال نشست را ببینید.';

  @override
  String get engineText0604 =>
      'پاسخ کانفیگ اتصال برای درون‌ریزی امن بیش از حد بزرگ است';

  @override
  String engineText0605(String a) {
    return 'سرور Lantern در $a به‌موقع پاسخ نداد. اتصال‌تان را بررسی کنید و دوباره امتحان کنید.';
  }

  @override
  String engineText0606(String a, String b) {
    return 'دست‌دادن TLS با سرور Lantern در $a:$b ناموفق بود، پس کانفیگ به‌طور امن گرفته نشد.';
  }

  @override
  String engineText0607(String a, String b, String c) {
    return 'کانفیگ از سرور Lantern در $a:$b گرفته نشد: $c';
  }

  @override
  String engineText0608(String a) {
    return 'سرور توکن دسترسی این پیوند را رد کرد (HTTP $a). این پیوندها منقضی می‌شوند — یکی تازه بگیرید و دوباره امتحان کنید.';
  }

  @override
  String engineText0609(String a) {
    return 'سرور Lantern پاسخ HTTP $a داد؛ کانفیگی درون‌ریزی نشد.';
  }

  @override
  String get engineText0610 =>
      'سرور Lantern پاسخی برگرداند که JSON معتبر نبود؛ کانفیگی درون‌ریزی نشد.';

  @override
  String get engineText0611 =>
      'سرور Lantern پاسخ نامنتظره برگرداند؛ کانفیگی درون‌ریزی نشد.';

  @override
  String get engineText0612 =>
      'پاسخ سرور Lantern خروجی ندارد؛ کانفیگی درون‌ریزی نشد.';

  @override
  String get engineText0613 =>
      'کانفیگ Shadowsocks این سرور Lantern ناقص است (سرور، روش یا رمز نیست)؛ چیزی درون‌ریزی نشد.';

  @override
  String get engineText0614 =>
      'این سرور Lantern کانفیگ Shadowsocks برنگرداند، پس در موتور V2Ray درون‌ریزی نمی‌شود.';

  @override
  String engineText0615(String a) {
    return '$a کانفیگ درون‌ریزی‌شده راستی‌آزمایی گواهی TLS را غیرفعال می‌کنند (allowInsecure) — هر کس در مسیر می‌تواند خود را جای آن سرورها جا بزند.';
  }

  @override
  String get engineText0616 => 'کانفیگ Mieru نیست.';

  @override
  String get engineText0617 => 'این کانفیگ Mieru سرور ندارد.';

  @override
  String get engineText0618 => 'این کانفیگ Mieru پورت سرور معتبر ندارد.';

  @override
  String engineText0619(String a) {
    return 'این کانفیگ Mieru ترنسپورت «$a» دارد؛ کلاینت tcp یا udp حرف می‌زند.';
  }

  @override
  String get engineText0620 => 'این کانفیگ Mieru نام کاربری ندارد.';

  @override
  String get engineText0621 => 'این کانفیگ Mieru رمز ندارد.';

  @override
  String get engineText0622 => 'وضعیت olcrtc در دسترس نیست';

  @override
  String engineText0623(String a) {
    return 'هدف راه‌انداز DNS ارائه‌دهنده $a در سهمش از بودجهٔ جست‌وجو ساکت ماند؛ آدرس بعدی امتحان می‌شود.';
  }

  @override
  String get engineText0624 => 'پاسخ DNS ارائه‌دهنده بیش از حد بزرگ است';

  @override
  String get engineText0625 =>
      'کلید قطع روشن است — ترافیک مسدود است. اتصال دوباره در ';

  @override
  String get engineText0626 => 'اتصال افتاد — اتصال دوباره در ';

  @override
  String engineText0627(String a, String b, String c) {
    return '$a ثانیه (تلاش $b از $c).';
  }

  @override
  String engineText0628(String a) {
    return 'اتصال دوبارهٔ خودکار بعد از $a تلاش تسلیم شد — برای تلاش دوباره «اتصال» را بزنید.';
  }

  @override
  String get engineText0629 => ' ترافیک تا قطع کردن شما مسدود می‌ماند.';

  @override
  String get engineText0630 =>
      'مسیر Xray: مسدود کردن HTTPS/SVCB برای هر قانون قابل بیان نیست — ورودی‌های سرور DNS ‏XTLS v26.11.1 همراه فیلد نوع پرس‌وجو ندارند (config_builder.dart ‏_dnsSection) و تنها دستگیرهٔ qtype، یعنی nonIPQuery خروجی dns، سراسری است. پرچم فقط روی مسیر DNS سینگ‌باکس کامپایل می‌شود.';

  @override
  String engineText0631(String a) {
    return 'قانون «$a»: شاخهٔ بدون شرط با همه چیز می‌خواند و منتشر نشد.';
  }

  @override
  String engineText0632(String a, String b) {
    return 'قانون «$a»: $b';
  }

  @override
  String engineText0633(String a, String b) {
    return 'قانون «$a»: مسدود کردن HTTPS/SVCB دامنهٔ نفی‌شدهٔ «$b» را رد می‌کند — دامنهٔ نفی‌شده دامنهٔ متناهی ندارد.';
  }

  @override
  String engineText0634(String a, String b) {
    return 'قانون «$a»: مسدود کردن HTTPS/SVCB «$b» را رد می‌کند — فقط دامنه‌های ساده دامنه‌پذیرند.';
  }

  @override
  String get engineText0635 =>
      'گروه شرطی عمیق‌تر از یک سطح دور انداخته شد — سازنده فقط یک سطح تو در تو می‌کند.';

  @override
  String engineText0636(String a) {
    return 'دو شرط «$a» در یک گروه AND هر دو قابل بیان نیستند (فهرست فیلد در قانون هسته OR است)؛ شاخه دور انداخته شد.';
  }

  @override
  String get engineText0637 =>
      'شرط NOT شبکه که هر دو tcp و udp را پوشش دهد با هیچ چیز نمی‌خواند.';

  @override
  String get engineText0638 =>
      'شرط NOT پروتکل که هر پروتکل بوکشیده‌شده را پوشش دهد با هیچ چیز نمی‌خواند.';

  @override
  String engineText0639(String a) {
    return 'شرط NOT ‏$a قابل بیان نیست — قانون هسته نفی ندارد و مکمل فهرست متناهی نیست. شاخه دور انداخته شد.';
  }

  @override
  String engineText0640(String a) {
    return 'شرط NOT ip روی «$a» قابل بیان نیست — فقط آدرس‌های IPv4 ساده و CIDRها مکمل متناهی دارند. شاخه دور انداخته شد.';
  }

  @override
  String engineText0641(String a, String b) {
    return 'قانون #$a: $b';
  }

  @override
  String get engineText0642 =>
      'سند فهرست قانون ندارد (آرایهٔ JSON انتظار می‌رفت، یا شیئی با فهرست «rules»)';

  @override
  String get engineText0643 => 'ورودی شیء JSON نیست';

  @override
  String engineText0644(String a) {
    return 'نوع قانون «$a» قانون فیلد نیست';
  }

  @override
  String get engineText0645 => 'قانون‌های متعادل‌کننده معادل Ember ندارند';

  @override
  String get engineText0646 => 'قانون outboundTag نام نمی‌برد';

  @override
  String engineText0647(String a) {
    return 'خروجی «$a» یکی از هدف‌های قانون مستقیم / پروکسی / مسدود Ember نیست';
  }

  @override
  String get engineText0648 => 'قانون دامنه یا IP ندارد';

  @override
  String get engineText0649 =>
      'قانون دامنه‌ها و IPها را در یک ورودی قاطی می‌کند؛ Ember آن‌ها را در فهرست‌های جدا نگه می‌دارد — در منبع جداش کنید و دوباره درون‌ریزی کنید';

  @override
  String get engineText0650 =>
      'قانون‌های IP در Ember فقط می‌توانند مستقیم را هدف بگیرند (فهرست IP پروکسی/مسدود نیست)';

  @override
  String get engineText0651 =>
      'آن مجموعه‌قانون JSON معتبر نیست — پیوند یا متن چسبانده‌شده را بررسی کنید.';

  @override
  String get engineText0652 =>
      'آن مجموعه‌قانون بیش از حد بزرگ است — مجموعه‌قانون مسیریابی سند JSON کوچکی است، پس این پاسخ به‌جای خوانده شدن در حافظه رد شد.';

  @override
  String get engineText0653 => 'تست سندباکس قبول شد';

  @override
  String get engineText0654 => 'تست سندباکس ناموفق بود';

  @override
  String get engineText0655 => 'کانفیگ پاسخ نداد.';

  @override
  String get engineText0656 =>
      'کانفیگ پاسخ داد، ولی اتصال 5 ثانیه نگه نداشت — شاید زیر فیلترینگ بیفتد.';

  @override
  String get engineText0657 =>
      'تأخیر، نگه‌داشتن و خروجی همه در تست جدا بررسی شدند.';

  @override
  String get engineText0658 =>
      'این اسکن مستقیم و بیرون تونل وصل می‌شود: شبکهٔ شما آدرس‌ها و نام‌های سرورهای در حال تست را می‌بیند.';

  @override
  String get engineText0659 => 'Google Play';

  @override
  String get engineText0660 =>
      'صفحه‌های فروشگاه، دانلود برنامه و سرویس‌های Play.';

  @override
  String get engineText0661 => 'صفحه‌های ویدیو و بندانگشتی‌ها.';

  @override
  String get engineText0662 =>
      'نقطه‌پایان‌های وب و برنامهٔ اینستاگرام که در درخت نام برده شده‌اند.';

  @override
  String get engineText0663 =>
      'دامنه‌های وب تلگرام. برنامه‌ها بیشتر از نقطه‌پایان IP استفاده می‌کنند که قانون دامنه پوشش نمی‌دهد.';

  @override
  String get engineText0664 => 'جست‌وجوی گوگل و سایت اصلی گوگل.';

  @override
  String get engineText0665 => 'وب گیت‌هاب و میزبان اصلی‌اش.';

  @override
  String get engineText0666 => 'نقطه‌پایان وب X که در درخت نام برده شده است.';

  @override
  String engineText0667(String a) {
    return 'نشست بعد از $a ثانیه منجمد شد';
  }

  @override
  String engineText0668(String a, String b) {
    return 'ترافیک کوچک رد شد، بعد چیزی برنگشت — نشانهٔ کلاسیک سیاه‌چالهٔ MTU. با MTU پایین‌تر دوباره امتحان کنید ($a به‌جای $b).';
  }

  @override
  String get engineText0669 => 'اثرانگشت unsafe + مجموعه‌های رمز';

  @override
  String engineText0670(String a) {
    return 'وضعیت $a در دسترس نیست';
  }

  @override
  String engineText0671(String a) {
    return 'این کانفیگ $a پورت سرور معتبر ندارد.';
  }

  @override
  String get engineText0672 => 'این کانفیگ TUIC ‏UUID ندارد.';

  @override
  String get engineText0673 => 'این کانفیگ TUIC سرور ندارد.';

  @override
  String get engineText0674 => 'این کانفیگ AnyTLS رمز ندارد.';

  @override
  String get engineText0675 => 'این کانفیگ AnyTLS سرور ندارد.';

  @override
  String get engineText0676 => 'این کانفیگ Snell کلید (PSK) ندارد.';

  @override
  String get engineText0677 => 'این کانفیگ Snell سرور ندارد.';

  @override
  String engineText0678(String a) {
    return 'این کانفیگ Snell نسخهٔ $a دارد؛ موتور نسخه‌های 1 تا 4 را بار می‌کند.';
  }

  @override
  String engineText0679(String a) {
    return 'این کانفیگ Snell ‏obfs «$a» دارد؛ موتور http یا tls بار می‌کند.';
  }

  @override
  String get engineText0680 =>
      'این کانفیگ Snell میزبان obfs دارد ولی حالت obfs ندارد.';

  @override
  String get engineText0681 => 'این کانفیگ NaiveProxy سرور ندارد.';

  @override
  String get engineText0682 =>
      'این کانفیگ Shadowsocks افزونهٔ ShadowTLS ندارد.';

  @override
  String get engineText0683 => 'این کانفیگ Shadowsocks سرور ندارد.';

  @override
  String get engineText0684 => 'این کانفیگ Shadowsocks روش ندارد.';

  @override
  String get engineText0685 =>
      'این کانفیگ ShadowTLS میزبان دست‌دادن ندارد (مقدار host= افزونه).';

  @override
  String get engineText0686 =>
      'این کانفیگ ShadowTLS رمز ندارد (مقدار password= افزونه).';

  @override
  String get engineText0687 => 'این کانفیگ Hysteria2 سرور ندارد.';

  @override
  String get engineText0688 =>
      'این کانفیگ Tailscale کلید احراز هویت ندارد. در ویرایشگر یکی اضافه کنید.';

  @override
  String get engineText0689 => 'این کانفیگ OpenConnect سرور ندارد.';

  @override
  String get engineText0690 => 'این کانفیگ OpenConnect نام کاربری ندارد.';

  @override
  String get engineText0691 => 'این کانفیگ SSH سرور ندارد.';

  @override
  String get engineText0692 =>
      'این کانفیگ SSH اعتبارنامه ندارد. در ویرایشگر رمز یا کلید خصوصی اضافه کنید.';

  @override
  String engineText0693(String a) {
    return '$a پروتکل sing-box نیست.';
  }

  @override
  String engineText0694(String a) {
    return 'اثرانگشت «$a» (از آن‌هایی نیست که موتور بپذیرد)';
  }

  @override
  String get engineText0695 => 'ech (شکل پرس‌وجو؛ موتور فهرست base64 می‌گیرد)';

  @override
  String engineText0696(String a) {
    return 'نام شامل «$a» است';
  }

  @override
  String engineText0697(String a) {
    return 'سرور شامل «$a» است';
  }

  @override
  String engineText0698(String a) {
    return 'تأخیر ≤ $a میلی‌ثانیه';
  }

  @override
  String get engineText0699 =>
      'آدرس اشتراک پیدا نشد — شاید این شبکه جست‌وجوی نام را مسدود کند.';

  @override
  String get engineText0700 =>
      'پیوند را برای غلط تایپی بررسی کنید، یا بعد از وصل شدن دوباره امتحان کنید. اگر باز ناموفق بود، میزبان را زیر تنظیمات ← میزبان‌های DNS سفارشی سنجاق کنید.';

  @override
  String get engineText0701 =>
      'گواهی سرور اشتراک مورد اعتماد نیست — شاید خودامضا، منقضی، یا برای نام دیگری صادر شده باشد.';

  @override
  String get engineText0702 =>
      'اگر به این پنل اعتماد دارید، روی برگهٔ افزودن از «به این گواهی اعتماد کن» استفاده کنید تا فقط برای این اشتراک سنجاق شود، بعد دوباره تازه کنید.';

  @override
  String get engineText0703 => 'سرور اشتراک برای پاسخ خیلی طول کشید.';

  @override
  String get engineText0704 =>
      'شاید شبکه کند باشد یا اتصال را مسدود کند. بعد از وصل شدن دوباره امتحان کنید، یا دانلود مقاوم را فعال کنید تا تازه‌سازی سوار تونل در حال اجرا شود.';

  @override
  String engineText0705(String a) {
    return 'سرور اشتراک مشکل دارد (HTTP $a) — خود پیوند احتمالاً سالم است.';
  }

  @override
  String get engineText0706 => 'کمی صبر کنید و دوباره تازه کنید.';

  @override
  String engineText0707(String a) {
    return 'سرور اشتراک پیوند را رد کرد (HTTP $a) — شاید اشتباه، منقضی یا باطل باشد.';
  }

  @override
  String get engineText0708 =>
      'پیوند اشتراک تازه‌ای از پنل‌تان کپی کنید و ذخیره‌شده را به‌روز کنید، بعد تازه کنید.';

  @override
  String get engineText0709 =>
      'سرور پاسخ داد، ولی آنچه برگشت اشتراک خوانا نبود.';

  @override
  String get engineText0710 =>
      'به‌جای پیوند Clash یا sing-box از پیوند اشتراک پنل (/sub/) استفاده کنید، بعد دوباره تازه کنید.';

  @override
  String get engineText0711 => 'آن پیوند اشتراک نیست.';

  @override
  String get engineText0712 => 'به سرور اشتراک نرسیدیم — شاید شبکه مسدودش کند.';

  @override
  String get engineText0713 =>
      'بعد از وصل شدن دوباره امتحان کنید، یا دانلود مقاوم را فعال کنید تا تازه‌سازی سوار تونل در حال اجرا شود.';

  @override
  String get engineText0714 =>
      'تونلی در حال اجرا نیست، پس دانلود مقاوم تونلی برای سوار شدن ندارد.';

  @override
  String get engineText0715 =>
      'fetchSubscriptionResilient به ترنسپورت نیاز دارد';

  @override
  String get engineText0716 => 'سرور اشتراک با بدنهٔ خالی پاسخ داد.';

  @override
  String get engineText0717 =>
      'سرور صفحهٔ وب برگرداند، نه اشتراک — شاید پیوند منقضی باشد یا ورود بخواهد. پیوند را بررسی کنید.';

  @override
  String get engineText0718 =>
      'سرور کانفیگ Clash برگرداند. Ember اشتراک‌های پیوندی می‌خواند — به‌جای پیوند Clash از پیوند اشتراک پنل (/sub/) استفاده کنید.';

  @override
  String get engineText0719 =>
      'سرور کانفیگ sing-box برگرداند. Ember اشتراک‌های پیوندی می‌خواند — به‌جای پیوند sing-box از پیوند اشتراک پنل (/sub/) استفاده کنید.';

  @override
  String get engineText0720 =>
      'سرور JSON برگرداند که Ember نمی‌تواند اشتراک بخواند — از پیوند اشتراک پنل (/sub/) استفاده کنید.';

  @override
  String get engineText0721 => 'اشتراک کانفیگی که Ember بتواند بخواند نداشت.';

  @override
  String engineText0722(String a) {
    return 'گواهی $a مورد اعتماد نیست — خودامضا، منقضی، یا برای نام دیگری صادر شده است.';
  }

  @override
  String engineText0723(String a) {
    return 'سرور در $a برای پاسخ خیلی طول کشید.';
  }

  @override
  String engineText0724(String a) {
    return '$a روی این شبکه حل نشد — آدرس را بررسی کنید، یا میزبان را زیر تنظیمات ← میزبان‌های DNS سفارشی سنجاق کنید.';
  }

  @override
  String engineText0725(String a, String b) {
    return 'به $a نرسیدیم: $b';
  }

  @override
  String engineText0726(String a, String b) {
    return 'گرفتن از $a ناموفق بود: $b';
  }

  @override
  String engineText0727(String a) {
    return 'گرفتن اشتراک ناموفق بود: $a';
  }

  @override
  String engineText0728(String a) {
    return 'خط $a: سرآیندها را «Name: value» بنویسید — این خط دونقطه ندارد.';
  }

  @override
  String engineText0729(String a, String b) {
    return 'خط $a: «$b» نام سرآیند معتبر نیست.';
  }

  @override
  String engineText0730(String a) {
    return 'خط $a: User-Agent را برنامه تنظیم می‌کند و اینجا عوض نمی‌شود.';
  }

  @override
  String engineText0731(String a, String b) {
    return 'خط $a: «$b» بعد از دونقطه مقدار ندارد.';
  }

  @override
  String get engineText0732 => 'حداکثر 10 سرآیند اضافی — چند خط را حذف کنید.';

  @override
  String get engineText0733 => 'v2go — همهٔ تأییدشده';

  @override
  String get engineText0734 =>
      'هر کانفیگی که از آخرین تست زندهٔ ساعتی ناشر قبول شد.';

  @override
  String get engineText0735 => 'v2go — فقط کلادفلر';

  @override
  String get engineText0736 =>
      'فقط کانفیگ‌هایی که نقطه‌پایان‌شان آدرس کلادفلر است.';

  @override
  String get engineText0737 => 'v2go — فقط VLESS';

  @override
  String get engineText0738 => 'استخر تأییدشده، فقط کانفیگ‌های VLESS.';

  @override
  String get engineText0739 => 'v2go — فقط VMess';

  @override
  String get engineText0740 => 'استخر تأییدشده، فقط کانفیگ‌های VMess.';

  @override
  String get engineText0741 => 'v2go — فقط Trojan';

  @override
  String get engineText0742 => 'استخر تأییدشده، فقط کانفیگ‌های Trojan.';

  @override
  String get engineText0743 => 'v2go — فقط Shadowsocks';

  @override
  String get engineText0744 => 'استخر تأییدشده، فقط کانفیگ‌های Shadowsocks.';

  @override
  String get engineText0745 => 'v2go — فقط Hysteria2';

  @override
  String get engineText0746 => 'استخر تأییدشده، فقط کانفیگ‌های Hysteria2.';

  @override
  String get engineText0747 =>
      'آن آدرس http ساده است و برای متن آشکار تأیید نشده بود — گرفتن پیش از فرستادن هر درخواست رد شد.';

  @override
  String engineText0748(String a) {
    return 'سرور تغییرمسیر (HTTP $a) بدون مقصد پاسخ داد — شاید پیوند اشتباه یا منقضی باشد.';
  }

  @override
  String get engineText0749 =>
      'سرور بارها تغییرمسیر داد — شاید پیوند اشتباه یا منقضی باشد.';

  @override
  String engineText0750(String a, String b) {
    return 'سرور تغییرمسیری (HTTP $a) پاسخ داد که این $b را GET می‌کرد — به‌جای عوض کردن بی‌صدای درخواست، رد شد.';
  }

  @override
  String get engineText0751 =>
      'آن اشتراک برای درون‌ریزی امن بیش از حد بزرگ است (بیش از 16 مگابایت کانفیگ).';

  @override
  String engineText0752(String a) {
    return 'تست تأییدی دوبارهٔ $a ناموفق بود';
  }

  @override
  String engineText0753(String a) {
    return '$a مرده حذف شد';
  }

  @override
  String engineText0754(String a) {
    return '$a حل نشد — پروفایل نام میزبانش را نگه می‌دارد و هنگام اتصال حل می‌کند.';
  }

  @override
  String get engineText0755 => 'پروفایل Sudoku نیست';

  @override
  String get engineText0756 => 'پروفایل Sudoku به آدرس سرور نیاز دارد.';

  @override
  String get engineText0757 => 'پروفایل Sudoku به پورت سرور معتبر نیاز دارد.';

  @override
  String get engineText0758 =>
      'پروفایل Sudoku به کلیدش نیاز دارد (رمز یا جفت‌کلید).';

  @override
  String engineText0759(String a) {
    return 'روش AEAD سودوکو «$a» از آن‌هایی نیست که موتور بپذیرد (chacha20-poly1305، aes-128-gcm، none).';
  }

  @override
  String engineText0760(String a) {
    return 'نوع جدول Sudoku «$a» از آن‌هایی نیست که موتور بپذیرد.';
  }

  @override
  String get engineText0761 => 'کمینهٔ پدینگ Sudoku بالای بیشینه‌اش است.';

  @override
  String get engineText0762 => 'پروفایل TrustTunnel نیست';

  @override
  String get engineText0763 => 'پروفایل TrustTunnel به آدرس سرور نیاز دارد.';

  @override
  String get engineText0764 =>
      'پروفایل TrustTunnel به پورت سرور معتبر نیاز دارد.';

  @override
  String get engineText0765 => 'پروفایل TrustTunnel به نام کاربری نیاز دارد.';

  @override
  String get engineText0766 => 'پروفایل TrustTunnel به رمز نیاز دارد.';

  @override
  String get engineText0767 =>
      'پروفایل TrustTunnel با آدرس IP به نام سرور (SNI) نیاز دارد — نقطه‌پایان با آن مسیریابی می‌کند.';

  @override
  String engineText0768(String a) {
    return 'کنترل ازدحام QUIC تراست‌تانل «$a» از آن‌هایی نیست که موتور بپذیرد (bbr، cubic، reno).';
  }

  @override
  String get engineText0769 => 'subscription_url (گرفته نشد)';

  @override
  String get engineText0770 => 'anti_dpi (روی HTTP/3 اثری ندارد)';

  @override
  String get engineText0771 => 'quic_congestion_control (نشست HTTP/2)';

  @override
  String get engineText0772 =>
      'skip_verification + certificate هر دو تنظیم شده‌اند (متناقض)';

  @override
  String get engineText0773 => 'اثرانگشت (روی HTTP/3 ‏uTLS نیست)';

  @override
  String engineText0774(String a) {
    return 'اثرانگشت «$a» (از آن‌هایی نیست که موتور بپذیرد؛ chrome به کار رفت)';
  }

  @override
  String get engineText0775 => 'وضعیت Warp در دسترس نیست';

  @override
  String engineText0776(String a) {
    return '$a: آماده کردن هویتش ناموفق بود؛ اسکنش باز امتحان شد';
  }

  @override
  String engineText0777(String a, String b) {
    return '$a: $b سنجاق شد';
  }

  @override
  String engineText0778(String a) {
    return '$a: اسکن قطع شد، پس نتیجهٔ قبلی‌اش سنجاق نشد';
  }

  @override
  String engineText0779(String a) {
    return '$a: اسکن نقطه‌پایانی پیدا نکرد';
  }

  @override
  String engineText0780(String a) {
    return '$a: اسکن اجرا نشد';
  }

  @override
  String engineText0781(String a) {
    return 'پای WireGuard: $a سنجاق شد';
  }

  @override
  String get engineText0782 => 'پای WireGuard: هیچ نقطه‌پایانی پاسخ نداد';

  @override
  String get engineText0783 => 'پای WireGuard: اسکن اجرا نشد';

  @override
  String get engineText0784 => 'بخش [Interface] نیست';

  @override
  String get engineText0785 => 'بخش [Interface] ‏PrivateKey ندارد';

  @override
  String get engineText0786 => 'بخش [Peer] نیست';

  @override
  String get engineText0787 =>
      '[Peer] قابل استفاده نیست (هر کدام PublicKey و Endpoint می‌خواهند)';

  @override
  String get engineText0788 => 'مقدار امضا خالی است';

  @override
  String get engineText0789 => '<tag> انتظار می‌رفت';

  @override
  String get engineText0790 => 'تگ پایان‌نیافته';

  @override
  String get engineText0791 => '<b> مقدار هگز 0x می‌خواهد';

  @override
  String get engineText0792 => 'مقدار <b> هگز نیست';

  @override
  String get engineText0793 => '<r> اندازه تا 1000 می‌خواهد';

  @override
  String get engineText0794 => '<t> پارامتر نمی‌گیرد';

  @override
  String get engineText0795 => '<c> پارامتر نمی‌گیرد';

  @override
  String get engineText0796 => '<wt> تا 5000 میلی‌ثانیه می‌خواهد';

  @override
  String engineText0797(String a) {
    return 'تگ ناشناخته <$a>';
  }

  @override
  String get engineText0798 => 'کلید WireGuard نیست';

  @override
  String get engineText0799 => 'کلید WireGuard ‏32 بایت است';

  @override
  String get engineText0800 => 'وضعیت wstunnel در دسترس نیست';

  @override
  String get engineText0801 => 'فهرست Profile با طول بزرگ نمی‌شود';

  @override
  String engineText0802(String a) {
    return '$a بار روی این شبکه ناموفق بود (قرنطینه)';
  }

  @override
  String engineText0803(String a) {
    return 'قطع اتصال تأیید نشد، پس $a انجام نشد — شاید نشست هنوز زنده باشد. دستی قطع کنید، بعد دوباره امتحان کنید.';
  }

  @override
  String engineText0804(String a) {
    return 'DNS ارائه‌دهنده $a را سنجاق نکرد — اشتراک DNS ندارد.';
  }

  @override
  String engineText0805(String a) {
    return 'DNS ارائه‌دهنده $a را سنجاق نکرد — به‌جای آن از DNS تونل وصل شد.';
  }

  @override
  String get engineText0806 => 'جست‌وجوی نام سرور';

  @override
  String get engineText0807 => 'جست‌وجوی روی دستگاه دو بار ناموفق بود';

  @override
  String get engineText0808 =>
      'دادهٔ ذخیره‌شده خراب بود و خوانده نشد، پس این بخش از نو شروع شد.';

  @override
  String get engineText0809 =>
      'دادهٔ ذخیره‌شدهٔ شما را بیلد تازه‌تری از Ember نوشته است. این بیلد آن را بازنویسی نمی‌کند — برای استفاده برنامه را به‌روز کنید.';

  @override
  String get engineText0810 =>
      'دادهٔ ذخیره‌شده در قالب مورد انتظار نبود، پس این بخش از نو شروع شد. اصل فایل دست‌نخورده ماند.';

  @override
  String get engineText0811 => 'نشست قبلی بدون قطع تمیز تمام شد';

  @override
  String get engineText0812 => 'در متن چسبانده‌شده کانفیگ قابل استفاده نیست';

  @override
  String get engineText0813 => 'آن پیوند مجموعه‌قانون URL معتبر نیست.';

  @override
  String engineText0814(String a) {
    return 'سرور مجموعه‌قانون پاسخ HTTP $a داد.';
  }

  @override
  String engineText0815(String a) {
    return 'درون‌ریزی مجموعه‌قانون ناموفق بود: $a';
  }

  @override
  String get engineText0816 =>
      'آن متن شبیه کانفیگ WireGuard است، ولی معتبر نیست — چیزی درون‌ریزی نشد';

  @override
  String engineText0817(String a) {
    return 'درون‌ریزی Lantern ناموفق بود: $a';
  }

  @override
  String get engineText0818 =>
      'پیوند اشتراکی رد شد: از http رمزنشده استفاده می‌کند. اگر می‌خواهید آنجا تأییدش کنید، از برگهٔ اشتراک‌ها اضافه‌اش کنید.';

  @override
  String get engineText0819 => 'سرور اشتراک';

  @override
  String get engineText0820 => 'پیوند اشتراکی گرفته نشد.';

  @override
  String get engineText0821 => '1 تکراری رد شد (از قبل در فهرست بود)';

  @override
  String engineText0822(String a) {
    return '$a تکراری رد شد (از قبل در فهرست بودند)';
  }

  @override
  String engineText0823(String a) {
    return '1 خط خوانده نشد: $a';
  }

  @override
  String engineText0824(String a, String b) {
    return '$a خط خوانده نشد (اولی: $b)';
  }

  @override
  String engineText0825(String a) {
    return 'جاروی پینگ: در $a جاروی پیاپی پاسخی نیست';
  }

  @override
  String get engineText0826 =>
      'اتصالی از این اشتراک در حال شروع است — صبر کنید تمام شود، بعد تازه کنید.';

  @override
  String get engineText0827 => 'یک اشتراک';

  @override
  String get engineText0828 => 'اول کلید API حساب را بچسبانید.';

  @override
  String get engineText0829 => 'کلید API در گاوصندوق دستگاه ذخیره نشد.';

  @override
  String get engineText0830 => 'حذف حساب';

  @override
  String get engineText0831 =>
      'برای این حساب کلید API ذخیره نشده است — حذفش کنید و با کلیدش دوباره اضافه کنید.';

  @override
  String get engineText0832 =>
      'اتصالی از این حساب در حال شروع است — صبر کنید تمام شود، بعد تازه کنید.';

  @override
  String get engineText0833 => 'حذف پروکسی';

  @override
  String get engineText0834 => 'حذف اشتراک';

  @override
  String get engineText0835 => 'حذف پروفایل';

  @override
  String engineText0836(String a, String b) {
    return 'پورت‌های پروکسی به $a/$b بازنشانی شدند (جفت پشتیبان قابل استفاده نبود).';
  }

  @override
  String engineText0837(String a) {
    return 'MTU تونل به $a محدود شد.';
  }

  @override
  String engineText0838(String a) {
    return 'نشست هنوز به اثبات پاسخ نداده است (شماره‌گیر: $a)';
  }

  @override
  String engineText0839(String a, String b) {
    return 'نشست هنوز به اثبات پاسخ نداده است (در مرحلهٔ $a ناموفق بود، شماره‌گیر: $b)';
  }

  @override
  String get engineText0840 => 'خواندن وضعیت به مهلت خورد';

  @override
  String get engineText0841 => 'پروکسی DNSCrypt';

  @override
  String get engineText0842 => 'پروکسی ناهمگام‌سازی Zapret';

  @override
  String get engineText0843 =>
      'جایگزینی تطبیقی بعد از 3 تعویض تسلیم شد — تونل هنوز پاسخ نمی‌دهد.';

  @override
  String get engineText0844 =>
      'گروه جایگزین: تونل از پاسخ دادن ایستاد و پروفایلی برای تعویض به آن نیست.';

  @override
  String get engineText0845 =>
      'گروه جایگزین: تونل از پاسخ دادن ایستاد و هیچ عضو دیگری در گروهش — یا هیچ جای دیگر — برای تعویض نیست.';

  @override
  String engineText0846(String a) {
    return 'گروه جایگزین: تعویض به $a ناموفق بود.';
  }

  @override
  String get engineText0847 =>
      'موتور قبلی متوقف نشد، پس اتصال تازه شروع نشد. اول آن را قطع کنید، بعد دوباره وصل شوید.';

  @override
  String get engineText0848 =>
      'تونل متوقف نشد، پس تلاش دوباره با MTU پایین‌تر شروع نشد.';

  @override
  String engineText0849(String a) {
    return 'جایگزینی اولویت: به $a برگشت، زودتر در فهرست گروه.';
  }

  @override
  String get engineText0850 =>
      'هنوز خط مبنای مستقیم نیست — بررسی نشت نمی‌تواند این نشست را مقایسه کند. وقتی نشستی اجرا نمی‌شود گرفته می‌شود.';

  @override
  String engineText0851(String a) {
    return 'آدرس خروجی ($a) همان اتصال مستقیم شماست — شاید ترافیک از تونل فرار کند.';
  }

  @override
  String get engineText0852 => 'خروجی نشست برابر آدرس مستقیم است';

  @override
  String get engineText0853 => 'دست‌دادن TLS ریست شد یا به مهلت خورد';

  @override
  String get engineText0854 =>
      'زیرلایه روی Psiphon تنظیم شد: نشست بعدی V2Ray روی تونل Psiphon اجرا می‌شود.';

  @override
  String get engineText0855 =>
      'زیرلایه روی Warp تنظیم شد: نشست بعدی V2Ray روی هستهٔ EmberWarp اجرا می‌شود.';

  @override
  String get engineText0856 =>
      'زیرلایه روی DNSTT تنظیم شد: نشست بعدی V2Ray روی تونل DNS اجرا می‌شود.';

  @override
  String get engineText0857 =>
      'زیرلایه روی OLCRTC تنظیم شد: نشست بعدی V2Ray روی تونل تماس ویدیویی WebRTC اجرا می‌شود.';

  @override
  String get engineText0858 =>
      'زیرلایه خاموش: نشست بعدی V2Ray مستقیم وصل می‌شود.';

  @override
  String engineText0859(String a) {
    return 'شروع ناموفق بود: $a';
  }

  @override
  String engineText0860(String a) {
    return 'نشست AmneziaWG برای $a پیش از حمل ترافیک تمام شد — این نشست WireGuard ساده اجرا می‌شود، بدون مبهم‌سازی.';
  }

  @override
  String get engineText0861 => 'تعویضی از قبل در جریان است.';

  @override
  String engineText0862(String a) {
    return '$a وصل نمی‌شود.';
  }

  @override
  String get engineText0863 =>
      'نشست را سایدکار sing-box سرویس می‌دهد — تعویض به اتصال دوبارهٔ کامل نیاز دارد.';

  @override
  String get engineText0864 =>
      'نشست زنده روی پل L3 اجرا می‌شود — تعویض به اتصال دوبارهٔ کامل نیاز دارد.';

  @override
  String get engineText0865 => 'نشست زنده‌ای برای تعویض نیست.';

  @override
  String engineText0866(String a) {
    return 'از قبل روی $a است.';
  }

  @override
  String get engineText0867 =>
      'تونل در حال اجرا نیست — تعویض به نشست زنده نیاز دارد.';

  @override
  String get engineText0868 =>
      'نشست، نشست مستقل WARP است — تعویض به اتصال دوبارهٔ کامل نیاز دارد.';

  @override
  String engineText0869(String a) {
    return 'درگاه شبکه در دسترس نیست — تعویض به $a شماره نمی‌گیرد.';
  }

  @override
  String get engineText0870 =>
      'تعویض به پرش ByeDPI دیگری نیاز دارد — اتصال دوبارهٔ کامل آن را دوباره راه می‌اندازد.';

  @override
  String get engineText0871 =>
      'اجرای آزمایشگاه DPI فعال است — تعویض خودکار تا تمام شدنش کنار می‌ایستد.';

  @override
  String engineText0872(String a) {
    return 'هسته کانفیگ تازهٔ $a را نگرفت.';
  }

  @override
  String engineText0873(String a) {
    return 'وضعیت نشست هنگام اثبات تعویض به $a خوانده نشد.';
  }

  @override
  String engineText0874(String a) {
    return 'هسته هنگام اثبات تعویض به $a متوقف شد.';
  }

  @override
  String engineText0875(String a) {
    return 'به $a عوض شد — اتصال نگه داشته شد.';
  }

  @override
  String engineText0876(String a) {
    return 'به $a عوض شد — هنوز پاسخ نمی‌دهد.';
  }

  @override
  String engineText0877(String a, String b) {
    return 'تعویض به $a ناموفق بود ($b)؛ به اتصال دوبارهٔ کامل برمی‌گردیم.';
  }

  @override
  String engineText0878(String a) {
    return 'تعویض به $a ناموفق بود؛ تونل شروع نشد.';
  }

  @override
  String engineText0879(
    String a,
    String b,
    String c,
    String d,
    String e,
    String f,
  ) {
    return '$a: تأیید شد — بررسی واقعی یوتیوب را از استراتژی در $b میلی‌ثانیه بار کرد (تست سریع $c میلی‌ثانیه، پروب‌ها $d / $e / $f میلی‌ثانیه).';
  }

  @override
  String engineText0880(String a, String b) {
    return '$a: به تست سریع پاسخ داد ($b میلی‌ثانیه) ولی بررسی واقعی اجرا نشد — دربارهٔ این استراتژی چیزی اثبات نشده است.';
  }

  @override
  String engineText0881(String a, String b, String c, String d, String e) {
    return '$a: در $b میلی‌ثانیه پاسخ داد ولی نشست منجمد شد (پروب‌ها $c / $d / $e میلی‌ثانیه).';
  }

  @override
  String engineText0882(String a, String b) {
    return '$a: در $b میلی‌ثانیه پاسخ داد ولی دور تأیید اجرا نشد — دربارهٔ این استراتژی چیزی اثبات نشده است.';
  }

  @override
  String engineText0883(String a) {
    return '$a: پاسخی نیست.';
  }

  @override
  String get engineText0884 => 'در تأیید منجمد شد';

  @override
  String get engineText0885 => 'در بررسی واقعی ناموفق بود';

  @override
  String get engineText0886 => 'بررسی واقعی‌اش اجرا نشد';

  @override
  String get engineText0887 => 'تأییدش اجرا نشد';

  @override
  String get engineText0888 =>
      'به‌روزرسانی‌های استراتژی تا تمام شدن اجرای آزمایشگاه صبر می‌کنند.';

  @override
  String engineText0889(String a) {
    return 'خوراک استراتژی قابل استفاده نداشت — $a استراتژی نصب‌شدهٔ شما نگه داشته شدند.';
  }

  @override
  String get engineText0890 => 'خوراک اعتبارسنجی شد ولی هنوز استراتژی ندارد.';

  @override
  String get engineText0891 =>
      'به‌روزرسانی استراتژی ناموفق بود — بعداً دوباره امتحان کنید.';

  @override
  String engineText0892(String a, String b) {
    return 'گروه جایگزین: $a ناموفق بود، از راه $b وصل شد.';
  }

  @override
  String engineText0893(String a) {
    return 'گروه جایگزین: $a ناموفق بود و هیچ عضو دیگری در گروهش وصل نشد.';
  }

  @override
  String engineText0894(String a) {
    return 'شروع $a جایگزین شد.';
  }

  @override
  String engineText0895(String a) {
    return '$a هنگام شروع متوقف شد.';
  }

  @override
  String get engineText0896 => 'سایدکار شنونده‌اش را به‌موقع باز نکرد';

  @override
  String engineText0897(String a) {
    return '$a شنونده‌اش را به‌موقع باز نکرد.';
  }

  @override
  String get engineText0898 => 'موتور Concord شروع نشد.';

  @override
  String get engineText0899 => 'موتور Sudoku شروع نشد.';

  @override
  String get engineText0900 => 'موتور TrustTunnel شروع نشد.';

  @override
  String get engineText0901 => 'کلاینت Mieru شروع نشد.';

  @override
  String get engineText0902 => 'موتور sing-box شروع نشد.';

  @override
  String engineText0903(String a, String b) {
    return '$a روی موتور سایدکار خودش اجرا می‌شود، پس این نشست از زیرلایهٔ $b زنجیره نمی‌شود.';
  }

  @override
  String get engineText0904 => 'زیرلایهٔ زنجیره‌شده هرگز آماده نشد';

  @override
  String get engineText0905 => 'تلاش اتصال ناموفق بود';

  @override
  String engineText0906(String a) {
    return 'تلاش اتصال ناموفق بود ($a)';
  }

  @override
  String get engineText0907 =>
      'تونل متوقف نشد — شاید هنوز در حال اجرا باشد. دوباره «قطع اتصال» را امتحان کنید.';

  @override
  String get engineText0908 =>
      'موتور کمکی متوقف نشد — شاید هنوز در حال اجرا باشد. دوباره «قطع اتصال» را امتحان کنید.';

  @override
  String get engineText0909 =>
      'هنوز هیچ موتوری در برنامه این پروتکل را سرویس نمی‌دهد';

  @override
  String get engineText0910 => 'تست سندباکس پاسخ نداد';

  @override
  String get engineText0911 => 'بررسی سرویس پاسخ نداد';

  @override
  String get engineText0912 => 'پروفایل V2Ray';

  @override
  String get engineText0913 => '(پروفایلی وصل یا انتخاب نشده است)';

  @override
  String get engineText0914 => 'پروب زندهٔ دامنه';

  @override
  String get engineText0915 =>
      'تونل زنده به بعضی سرویس‌ها پاسخ می‌دهد ولی به بعضی نه';

  @override
  String get engineText0916 => '(هنوز هیچ)';

  @override
  String get engineText0917 => 'پروکسی HTTP بدون رمزنگاری';

  @override
  String get engineText0918 => 'پروکسی SOCKS بدون رمزنگاری';

  @override
  String get engineText0919 => 'Shadowsocks با روش «none» — بدون رمزنگاری';

  @override
  String get engineText0920 => 'پورت SOCKS باید بین 1 و 65535 باشد.';

  @override
  String get engineText0921 => 'پورت HTTP باید بین 1 و 65535 باشد.';

  @override
  String get engineText0922 => 'پورت‌های SOCKS و HTTP باید متفاوت باشند.';

  @override
  String get engineText0923 =>
      'پورت SOCKS باید 60535 یا کمتر باشد — پورت آمار SOCKS + 5000 است و باید زیر 65536 بماند.';

  @override
  String engineText0924(String a) {
    return 'پورت SOCKS ‏$a را موتور دیگری به کار می‌برد — یکی دیگر انتخاب کنید.';
  }

  @override
  String engineText0925(String a) {
    return 'پورت HTTP ‏$a را موتور دیگری به کار می‌برد — یکی دیگر انتخاب کنید.';
  }

  @override
  String engineText0926(String a) {
    return 'پورت HTTP نباید پورت آمار باشد (SOCKS + 5000 = $a).';
  }

  @override
  String get engineText0927 =>
      'این تونل IPv6 حمل نمی‌کند — تنظیم «مسیر IPv6» خاموش است (پیش‌فرض v2rayNG)، پس IPv6 داخل تونل گرفته و دور انداخته می‌شود (هرگز مستقیم فرستاده نمی‌شود) و برنامه‌ها از آن به IPv4 برمی‌گردند. برای حمل IPv6 تنظیم را روشن کنید.';

  @override
  String get engineText0928 => 'آن فایل خوانده نشد';

  @override
  String get engineText0929 => 'وضعیت xray در دسترس نیست';

  @override
  String engineText0930(String a) {
    return 'اعتبارسنجی کانفیگ در دسترس نیست: $a';
  }

  @override
  String engineText0931(String a) {
    return 'نامزد zap نیست: $a';
  }

  @override
  String engineText0932(String a, String b) {
    return 'در $a:$b چیزی پاسخ نداد. شاید آدرس روی این شبکه مسدود باشد، یا سرور خاموش باشد.';
  }

  @override
  String engineText0933(String a, String b, String c) {
    return 'کلید قطع روشن است — ترافیک مسدود است. اتصال دوباره در $a ثانیه (تلاش $b از $c).';
  }

  @override
  String engineText0934(String a, String b, String c) {
    return 'کلید قطع روشن است — ترافیک مسدود است. اتصال دوباره در $a ثانیه (تلاش $b از $c). ترافیک تا قطع کردن شما مسدود می‌ماند.';
  }

  @override
  String engineText0935(String a, String b, String c) {
    return 'اتصال افتاد — اتصال دوباره در $a ثانیه (تلاش $b از $c).';
  }

  @override
  String engineText0936(String a, String b, String c) {
    return 'اتصال افتاد — اتصال دوباره در $a ثانیه (تلاش $b از $c). ترافیک تا قطع کردن شما مسدود می‌ماند.';
  }

  @override
  String get engineText0937 => 'اتصال ناپایدار';

  @override
  String get engineText0938 => 'سن نشست ناشناخته است';

  @override
  String engineText0939(String a) {
    return 'سن نشست $a دقیقه';
  }

  @override
  String get engineText0940 => 'گذرنامه از انقضایش گذشته است';

  @override
  String engineText0941(String a) {
    return 'گذرنامه در $a دقیقه منقضی می‌شود';
  }

  @override
  String engineText0942(String a, String b) {
    return 'گذرنامهٔ Mozilla تازه شد — $a؛ $b.';
  }

  @override
  String engineText0943(String a) {
    return 'برنامهٔ فیلترینگی ($a) نصب است و شاید برای تونل با Ember بجنگد یا ترافیکش را فیلتر کند.';
  }

  @override
  String get engineText0944 =>
      'تونل درخواست را حمل کرد، ولی خروجی خودش را معرفی نکرد.';

  @override
  String engineText0945(String a, String b, String c, String d, String e) {
    return '$a ($b/$c) بهترین موجود روی این شبکه است — حدود $d میلی‌ثانیه در $e تست خوب.';
  }

  @override
  String engineText0946(
    String a,
    String b,
    String c,
    String d,
    String e,
    String f,
  ) {
    return '$a ($b/$c) بهترین موجود روی این شبکه است — حدود $d میلی‌ثانیه در $e تست خوب، با $f تست ناموفق که علیه‌اش شمرده شده است.';
  }

  @override
  String engineText0947(String a) {
    return 'قانون مشروط به $a است که فهرست‌های قانون سفارشی Ember نمی‌توانند بیانش کنند';
  }

  @override
  String get engineText0948 =>
      'سرور خواست این گرفتن را به آدرسی که http(s) نیست تغییرمسیر دهد — رد شد.';

  @override
  String engineText0949(String a, String b, String c) {
    return 'DNS برای $a ($b) با خانواده‌های آدرس این تونل نمی‌خواند — موتور هر سروری را دور می‌انداخت و تونل را بی‌حل‌کننده می‌گذاشت. به‌جای آن $c داخل تونل به کار می‌رود.';
  }

  @override
  String engineText0950(String a) {
    return 'DNS تونل ($a) فقط IPv6 است، ولی TUN این نشست IPv6 حمل نمی‌کند (تنظیم مسیر IPv6 خاموش است) — موتور هر سروری را دور می‌انداخت و تونل را بی‌حل‌کننده می‌گذاشت. به‌جای آن 1.1.1.1 داخل تونل به کار می‌رود.';
  }

  @override
  String engineText0951(String a) {
    return 'نقطه‌پایان‌های اضافی ($a شماره گرفته نشد)';
  }

  @override
  String get engineText0952 => 'از قبل به‌روز است';

  @override
  String get engineText0953 =>
      'خط لولهٔ به‌روزرسانی ناموفق بود — چیزی حذف نشد.';

  @override
  String get engineText0954 =>
      'خط لولهٔ به‌روزرسانی هنگام اعمال نتیجه‌ها ناموفق بود.';

  @override
  String get engineText0955 => 'پل L3 شروع نشد';

  @override
  String engineText0956(String a) {
    return 'پل L3 شروع نشد: $a';
  }

  @override
  String get engineText0957 =>
      'پل L3 شروع شد ولی در 30 ثانیه ترافیکی از آن اثبات نشد — نشست به‌جای آن روی مسیر عادی اجرا می‌شود.';

  @override
  String get engineText0958 =>
      'نشست AmneziaWG است — تعویض به اتصال دوبارهٔ کامل نیاز دارد.';

  @override
  String get engineText0959 =>
      'نشست سوار فورواردر wstunnel بسته به همتای فعلی است — تعویض به اتصال دوبارهٔ کامل نیاز دارد.';

  @override
  String engineText0960(String a) {
    return 'نشست زیر $a زنجیره شده است — تعویض به اتصال دوبارهٔ کامل نیاز دارد.';
  }

  @override
  String engineText0961(String a) {
    return '$a استراتژی اجتماع نصب شد.';
  }

  @override
  String engineText0962(String a) {
    return '$a استراتژی اجتماع نصب شد.';
  }

  @override
  String get engineText0963 => 'فضای نام KV ساخته نشد';

  @override
  String get engineText0964 => 'پایگاه دادهٔ D1 ساخته نشد';

  @override
  String engineText0965(String a) {
    return 'راه‌اندازی کارگر ناموفق بود ($a).';
  }

  @override
  String get engineText0966 => 'هستهٔ Lantern تغییر مسیریابی هوشمند را نگرفت.';

  @override
  String engineText0967(String a) {
    return 'تست سندباکس پاسخ نداد: $a';
  }

  @override
  String engineText0968(String a) {
    return 'بررسی سرویس پاسخ نداد: $a';
  }

  @override
  String get engineText0969 => 'EmberWarp (بدون پروفایل V2Ray)';

  @override
  String get engineText0970 =>
      'اجرای آزمایشگاه DPI لغو شد: موتور دیگری هنگام سنجش اجرا وصل شد، پس شبکه زیر اجرا عوض شد.';

  @override
  String get engineText0971 =>
      'اجرای آزمایشگاه DPI لغو شد: VPN برنامهٔ دیگری هنگام سنجش اجرا وصل شد، پس شبکه زیر اجرا عوض شد.';

  @override
  String get engineText0972 =>
      'اجرای آزمایشگاه DPI لغو شد: نشستی که هنگام شروع اجرا وصل بود رفته است یا خوانده نشد، پس شبکه زیر اجرا عوض شد.';

  @override
  String get engineText0973 =>
      'Personal Conduit به جفت‌سازی نیاز دارد — اول یک لینک psiphon://pair/ در تنظیمات سایفون بچسبانید.';

  @override
  String engineText0974(String a) {
    return 'کشور دوباره اعمال نشد: $a';
  }

  @override
  String get engineText0975 => 'کانفیگ برنده خوانده نشد.';

  @override
  String get engineText0976 => 'فهرست کشورهای Warp و پینگ هر کشور';

  @override
  String get engineText0977 =>
      'فهرست کشورهای Warp و پینگ هر کشور، منتقل‌شده از Ralysnd (MLM)، GPL-3.0.';

  @override
  String get engineText0978 =>
      'مؤلفه‌های Cloudflare (رلهٔ Warp، مستقرکننده‌ها، CFNet/Doctor)';

  @override
  String get engineText0979 =>
      'رلهٔ هویت Warp، نردبان Warp، مستقرکننده‌های پنل/Worker کلادفلر، رلهٔ GST، ‏CFNet + CFDoctor (فقط تشخیص)، دریافت کانفیگ پنل، گروه‌های ابری، ترکیب IP تمیز، مسابقهٔ پنل Arena، کلاینت Config Studio، تفکیک خرابی‌های مصرف، نمایش خطای پنل + استقرار دوباره، استخر IP تمیز IPv6، شمارش رجیستری + نصب به‌عنوان آماده‌سازی، منتقل‌شده از Ralysnd (MLM)، GPL-3.0.';

  @override
  String get engineText0980 => 'هستهٔ Concord (concord-net)';

  @override
  String get engineText0981 =>
      'موتور Concord هستهٔ Rust از concord-net است که از منبع ساخته شده و از راه C ABI آن رانده می‌شود. به‌طور پیش‌فرض روشن است و وقتی کلیدش در تنظیمات روشن است به پروفایل‌های V2Ray وصل می‌شود و اگر نتواند شروع شود یا ترافیک را عبور دهد به موتور عادی برمی‌گردد.';

  @override
  String get engineText0982 => 'منبع: concord-net/concord';

  @override
  String get engineText0983 => 'بدون رتبه';

  @override
  String get engineText0984 => 'تمیز';

  @override
  String get engineText0985 => 'مرکز داده';

  @override
  String get engineText0986 => 'علامت‌خورده';

  @override
  String get engineText0987 => 'خطای نامشخص';

  @override
  String get engineText0988 => 'خطای سوکت';

  @override
  String get engineText0989 => 'شبکهٔ ناشناخته';

  @override
  String get engineText0990 => 'موبایل';

  @override
  String get engineText0991 => 'اترنت';

  @override
  String engineText0992(String a) {
    return 'موبایل · $a';
  }

  @override
  String engineText0993(String a) {
    return 'اترنت · $a';
  }

  @override
  String engineText0994(String a) {
    return 'شبکه · $a';
  }

  @override
  String get engineText0995 => 'بیکار';

  @override
  String get engineText0996 => 'در حال شروع';

  @override
  String get engineText0997 => 'در حال اجرا';

  @override
  String get engineText0998 => 'تمام شد';

  @override
  String get engineText0999 => 'خطا';

  @override
  String get engineText1000 => 'قاعدهٔ خالی';

  @override
  String get cfDoctorStepIdle => 'بیکار';

  @override
  String get cfDoctorStepTriage => 'تریاژ';

  @override
  String get cfDoctorStepAccount => 'حساب';

  @override
  String get cfDoctorStepPanel => 'پنل';

  @override
  String get cfDoctorStepScanner => 'اسکنر';

  @override
  String get cfDoctorStepConfig => 'کانفیگ';

  @override
  String get cfDoctorStepMethods => 'روش‌ها';

  @override
  String get cfDoctorStepVariants => 'گونه‌ها';

  @override
  String get cfDoctorStepDone => 'تمام شد';

  @override
  String get cfDoctorVerdictPass => 'قبول';

  @override
  String get cfDoctorVerdictDegraded => 'تنزل‌یافته';

  @override
  String get cfDoctorVerdictFail => 'ناموفق';

  @override
  String get cfDoctorVerdictSkipped => 'رد شد';

  @override
  String emberUrnetworkPageOfTotal(String total) {
    return ' از $total';
  }

  @override
  String get emberAccountsExportedConfig => 'کانفیگ';

  @override
  String get emberAccountsExportedConfigs => 'کانفیگ';

  @override
  String ember2196UsageRankingTraffic(String total, String up, String down) {
    return '$total · آپلود $up · دانلود $down';
  }

  @override
  String arenaLaneLatency(String ms) {
    return 'تأخیر ${ms}ms';
  }

  @override
  String arenaLaneReach(String ms) {
    return 'دسترسی ${ms}ms';
  }

  @override
  String arenaLaneUp(String percent) {
    return 'پایداری $percent%';
  }

  @override
  String get emberSettingsQeliEngine => 'موتور Qeli';

  @override
  String get emberSettingsServesQeliProfiles =>
      'موتور Qeli (AGPL-3.0) را نشان می‌دهد و پروفایل‌های qeli:// را با هستهٔ Rust آن وصل می‌کند. پیش‌فرض خاموش است.';

  @override
  String get qeliConnected => 'متصل';

  @override
  String get qeliUnproven => 'تونل برقرار است — ترافیک اثبات نشده است';

  @override
  String get qeliConnecting => 'در حال اتصال…';

  @override
  String get qeliFailed => 'ناموفق';

  @override
  String get qeliNotConnected => 'متصل نیست';

  @override
  String get qeliKillSwitchHolding =>
      'کلید قطع اضطراری نگه داشته است — ترافیک مسدود است';

  @override
  String get qeliNoProfile =>
      'هنوز پروفایل Qeli نیست. یک لینک qeli:// از پنل سرورت وارد کن.';

  @override
  String get qeliProfiles => 'پروفایل‌های Qeli';

  @override
  String get qeliImport => 'وارد کردن';

  @override
  String get qeliImportHint => 'لینک qeli:// یا کانفیگ INI ‏[qeli] را بچسبان';

  @override
  String get qeliAddManual => 'افزودن دستی';

  @override
  String get qeliPinnedKey => 'کلید پین‌شده';

  @override
  String get qeliTofu => 'اعتماد در اولین اتصال';

  @override
  String get qeliTofuNote =>
      'بدون کلید سرور: اولین اتصال هویت سرور را پین می‌کند (اعتماد در اولین اتصال).';

  @override
  String get qeliSplitTunnel => 'تونل جدا';

  @override
  String get qeliPing => 'پینگ';

  @override
  String get qeliPingFailed => 'پینگ ناموفق بود';

  @override
  String get qeliSelect => 'انتخاب';

  @override
  String get qeliShareLink => 'کپی لینک';

  @override
  String get qeliLinkCopied => 'لینک qeli:// کپی شد';

  @override
  String get qeliDelete => 'حذف';

  @override
  String get qeliDeleteLive => 'این پروفایل فعال است — قبل از حذف قطعش کن.';

  @override
  String get qeliDeleted => 'پروفایل حذف شد';

  @override
  String get qeliSelected => 'انتخاب‌شده';

  @override
  String qeliDeleteConfirm(String name) {
    return '«$name» حذف شود؟ قابل بازگشت نیست.';
  }

  @override
  String get qeliCancel => 'لغو';

  @override
  String get qeliName => 'نام';

  @override
  String get qeliServerHost => 'هاست سرور';

  @override
  String get qeliPort => 'پورت';

  @override
  String get qeliUser => 'کاربر';

  @override
  String get qeliPassword => 'رمز';

  @override
  String get qeliServerKey => 'کلید سرور (hex، اختیاری)';

  @override
  String get qeliObfsKey => 'کلید Obfs (اختیاری)';

  @override
  String get qeliAbout =>
      'Qeli یک VPN تونلی خودمیزبان با حالت‌های REALITY / ضد DPI و هندشیک پساکوانتومی X25519 + ML-KEM-768 است. Ember هستهٔ Rust آن (AGPL-3.0-only) را به‌عنوان موتور اصلی اجرا می‌کند؛ Connected فقط بعد از اثبات عبور ترافیک از تونل نشان داده می‌شود.';

  @override
  String get qeliCoreMissing => 'هستهٔ Qeli در این بیلد نیست.';

  @override
  String get qeliLog => 'لاگ Qeli';

  @override
  String get engineText1001 => 'کانفیگ Qeli خالی است.';

  @override
  String get engineText1002 => 'کانفیگ Qeli کاراکتر کنترلی دارد.';

  @override
  String get engineText1003 => 'کانفیگ Qeli از سقف 256 KiB کلاینت بزرگ‌تر است.';

  @override
  String get engineText1004 => 'کانفیگ Qeli بخش [qeli] ندارد.';

  @override
  String get engineText1005 => 'کانفیگ Qeli سرور ندارد.';

  @override
  String get engineText1006 => 'کانفیگ Qeli کاربر ندارد.';

  @override
  String get engineText1007 => 'کانفیگ Qeli رمز ندارد.';

  @override
  String get engineText1008 =>
      'این پروفایل Qeli هویت سرور را پین می‌کند (bind_static) ولی کلید ندارد. لینک کامل qeli:// را از پنل سرور وارد کن، یا bind_static = false بگذار تا در اولین اتصال اعتماد شود.';

  @override
  String get engineText1009 => 'کلید سرور Qeli ‏64 کاراکتر hex نیست.';

  @override
  String get engineText1010 => 'لینک qeli:// نیست.';

  @override
  String get engineText1011 => 'لینک qeli:// کاراکتر کنترلی دارد.';

  @override
  String get engineText1012 => 'لینک qeli:// هاست سرور ندارد.';

  @override
  String get engineText1013 => 'پورت لینک qeli:// معتبر نیست.';

  @override
  String get engineText1014 => 'هاست لینک qeli:// معتبر نیست.';

  @override
  String get engineText1015 => 'کدگذاری درصدی لینک qeli:// معتبر نیست.';

  @override
  String get engineText1016 => 'برچسب Qeli کاراکتر کنترلی دارد.';

  @override
  String get engineText1017 =>
      'این پروفایل رمز داخلی ندارد، پس نمی‌شود به‌صورت لینک qeli:// به اشتراک گذاشت.';

  @override
  String get engineText1018 =>
      'موتور Qeli خاموش است. برای وصل‌کردن پروفایل‌های Qeli در تنظیمات روشنش کن.';

  @override
  String get engineText1019 =>
      'هنوز پروفایل Qeli نیست — اول یک لینک qeli:// وارد کن.';

  @override
  String get engineText1020 => 'موتور دیگری متوقف نشد، پس Qeli شروع نشد.';

  @override
  String get engineText1021 =>
      'پروفایل Qeli امن ذخیره نشد (والت دستگاه در دسترس نیست) — هیچ‌چیز بدون رمزنگاری نوشته نشد.';

  @override
  String get engineText1022 =>
      'کیل‌سوییچ Qeli تونل را نگه داشته و آزاد نکرد، پس Qeli شروع نشد.';

  @override
  String get engineText1023 => 'توقف Qeli تأیید نشد';

  @override
  String get engineText1024 => 'وضعیت Qeli در دسترس نیست';

  @override
  String engineText1025(String value) {
    return 'کانفیگ Qeli «$value» را تکرار می‌کند — کلاینت کلید تکراری را رد می‌کند.';
  }

  @override
  String engineText1026(String value) {
    return 'سرور Qeli ‏«$value» به شکل host:port نیست (آدرس IPv6 را داخل کروشه بگذار: [addr]:port).';
  }

  @override
  String engineText1027(String value) {
    return 'لینک qeli:// ‏«$value» را تکرار می‌کند — رد شد، مقدار دوم نمی‌تواند اولی را پاک کند.';
  }

  @override
  String engineText1028(String value) {
    return '‏$value در Qeli کاراکتر کنترلی دارد — رد شد، می‌توانست خط کانفیگ اضافه تزریق کند.';
  }

  @override
  String engineText1029(String value) {
    return 'پروتکل Qeli ‏«$value» ‏tcp یا udp نیست.';
  }

  @override
  String engineText1030(String value) {
    return 'حالت Qeli ‏«$value» از حالت‌های کلاینت نیست (plain، fake-tls، obfs، reality، reality-tls).';
  }

  @override
  String engineText1031(String value) {
    return 'حالت Qeli ‏«$value» پشتیبانی نمی‌شود.';
  }

  @override
  String engineText1032(String value) {
    return 'رومینگ Qeli ‏«$value» ‏auto یا off یا required نیست.';
  }

  @override
  String engineText1033(String name, String value) {
    return '‏$name در Qeli ‏«$value» عدد معتبری نیست.';
  }

  @override
  String engineText1034(String name, String value) {
    return '‏$name در Qeli ‏«$value» ‏true یا false نیست.';
  }

  @override
  String get qeliShareLossyTitle => 'لینک همه‌چیز را نمی‌برد';

  @override
  String qeliShareLossyMessage(String fields) {
    return 'لینک qeli:// این فیلدهای پروفایل را نمی‌تواند ببرد، پس در لینک کپی‌شده نیستند: $fields. باز هم کپی شود؟';
  }

  @override
  String get qeliShareAnyway => 'باز هم کپی کن';

  @override
  String get engineText1035 =>
      'پروفایل پاسخ هدر TCP دارد که Concord نمی‌تواند اعمال کند';

  @override
  String get engineText1036 =>
      'پروفایل جزئیات هدر TCP دارد که Concord نمی‌تواند اعمال کند';

  @override
  String get engineText1037 =>
      'Concord استتار هدر HTTP روی TCP را برای Trojan پشتیبانی نمی‌کند';

  @override
  String get engineText1038 =>
      'Concord فلو vision را روی استتار هدر HTTP روی TCP پشتیبانی نمی‌کند';

  @override
  String get licensesWarpCountryTitle => 'فهرست کشورهای Warp و پینگ هر کشور';

  @override
  String get licensesWarpCountryBody =>
      'فهرست کشورهای Warp و پینگ هر کشور، منتقل‌شده از Ralysnd (MLM)، با مجوز GPL-3.0.';

  @override
  String get licensesCloudflareTitle =>
      'اجزای Cloudflare (رلهٔ Warp، دیپلوی‌کننده‌ها، CFNet/Doctor)';

  @override
  String get licensesCloudflareBody =>
      'رلهٔ هویت Warp، نردبان Warp، دیپلوی‌کننده‌های پنل/ورکر Cloudflare، رلهٔ GST، ‏CFNet + CFDoctor (فقط تشخیص)، دریافت کانفیگ پنل، گروه‌های Cloud، ترکیب IP تمیز، مسابقهٔ پنل Arena، کلاینت Config Studio، تفکیک خرابی‌های مصرف، نمایش خطای پنل + دیپلوی دوباره، استخر IPv6 تمیز، شمارش رجیستری + آماده‌سازی نصب، منتقل‌شده از Ralysnd (MLM)، با مجوز GPL-3.0.';

  @override
  String get licensesConcordTitle => 'هستهٔ Concord (concord-net)';

  @override
  String get licensesConcordLicense => 'GNU GPL-3.0-or-later';

  @override
  String get licensesConcordBody =>
      'موتور Concord هستهٔ Rust از concord-net است که از سورس ساخته شده و از راه C ABI آن رانده می‌شود. به‌صورت پیش‌فرض روشن است و وقتی کلیدش در تنظیمات روشن باشد پروفایل‌های V2Ray را با آن می‌گیرد و اگر نتواند شروع شود یا ترافیک ببرد به موتور معمولی برمی‌گردد.';

  @override
  String get licensesConcordSource => 'منبع: concord-net/concord';

  @override
  String get licensesQeliTitle => 'هستهٔ Qeli (litvinovtd)';

  @override
  String get licensesQeliLicense =>
      'GNU AGPL-3.0-only · MPL-2.0 (بخش‌های کلاینت)';

  @override
  String get licensesQeliBody =>
      'موتور اختیاری Qeli هستهٔ Rust از litvinovtd است که از سورس ساخته شده و از راه JNI transport-core ABI آن رانده می‌شود. فقط وقتی کلیدش در تنظیمات روشن باشد پروفایل‌های qeli:// را سرو می‌کند.';

  @override
  String get licensesQeliSource => 'منبع: litvinovtd/qeli';

  @override
  String get emberSettingsZurvanEngine => 'موتور Zurvan';

  @override
  String get emberSettingsServesZurvanProfiles =>
      'موتور Zurvan (Zurvan-Core/Zurvan، AGPL-3.0) را نشان می‌دهد و پروفایل‌های فعلی‌ات را با هستهٔ Rust آن وصل می‌کند. پیش‌فرض خاموش است.';

  @override
  String get zurvanTitle => 'Zurvan';

  @override
  String get zurvanAbout =>
      'Zurvan یک هستهٔ پروکسی Rust اختیاری (Zurvan-Core) است. پروفایل‌های فعلی‌ات را خودش شماره‌گیری می‌کند — از جمله dialMode/Decoy222 — به‌جای هستهٔ Xray. پروفایل‌هایی که نمی‌تواند بیان کند با دلیل رد می‌شوند، هرگز بی‌صدا تغییر نمی‌کنند.';

  @override
  String get zurvanConnected => 'متصل';

  @override
  String get zurvanUnproven => 'تونل بالا آمده — ترافیک اثبات نشده';

  @override
  String get zurvanConnecting => 'در حال اتصال…';

  @override
  String get zurvanFailed => 'ناموفق';

  @override
  String get zurvanNotConnected => 'متصل نیست';

  @override
  String get zurvanKillSwitchHolding =>
      'کیل‌سوییچ نگه داشته — ترافیک مسدود است';

  @override
  String get zurvanNoProfiles =>
      'هنوز پروفایلی نیست. اول در صفحهٔ V2Ray پروفایل اضافه کن؛ Zurvan همان لیست را شماره‌گیری می‌کند.';

  @override
  String get zurvanConnect => 'اتصال';

  @override
  String get zurvanDisconnect => 'قطع اتصال';

  @override
  String get zurvanCoreMissing =>
      'هستهٔ Zurvan در این بیلد نیست، پس موتور نمی‌تواند شروع شود.';

  @override
  String get zurvanDialModeCarried =>
      'dialMode/Decoy222 به هستهٔ Zurvan منتقل می‌شود (sockopt.dial_mode).';

  @override
  String get licensesZurvanTitle => 'هستهٔ Zurvan (ZethRise / Zurvan-Core)';

  @override
  String get licensesZurvanLicense => 'GNU AGPL-3.0';

  @override
  String get licensesZurvanBody =>
      'موتور اختیاری Zurvan هستهٔ پروکسی Rust از ZethRise (Zurvan-Core/Zurvan) است که از سورس در یک کامیت پین‌شده ساخته و از راه C ABI آن رانده می‌شود. فقط وقتی سوییچش در تنظیمات روشن باشد پروفایل‌های فعلی را شماره‌گیری می‌کند (پیش‌فرض خاموش).';

  @override
  String get licensesZurvanSource => 'سورس: Zurvan-Core/Zurvan';

  @override
  String get ember2245LinkSubTitle => 'این اشتراک اضافه شود؟';

  @override
  String get ember2245LinkNodeTitle => 'این کانفیگ اضافه شود؟';

  @override
  String ember2245LinkSubBody(String name, String host) {
    return 'اشتراک $name از $host. هنوز چیزی دانلود نشده است — کانفیگ‌ها فقط وقتی «افزودن» را بزنید گرفته می‌شوند.';
  }

  @override
  String ember2245LinkNodeBody(String name, String protocol, String endpoint) {
    return '$name — $protocol در $endpoint. هنوز چیزی اضافه نشده است.';
  }

  @override
  String get ember2245LinkCleartext =>
      'این اشتراک از http رمزنگاری‌نشده استفاده می‌کند — هرکسی در مسیر می‌تواند آن را بخواند و تغییر دهد. پیش از گرفتن آن دوباره از شما تأیید خواسته می‌شود.';

  @override
  String get ember2245LinkInsecure =>
      'این کانفیگ بررسی گواهی TLS را خاموش می‌کند (allowInsecure) — هرکسی در مسیر می‌تواند خودش را جای سرور جا بزند.';

  @override
  String get ember2245LinkAdd => 'افزودن';

  @override
  String get ember2245LinkInvalid =>
      'این لینک ember:// خوانده نشد — باید به شکل ember://sub?url=… یا ember://node?link=… با مقصد معتبر باشد.';

  @override
  String get ember2245LinkCopy => 'کپی لینک Ember';

  @override
  String get ember2245DetourButton => 'دیتور';

  @override
  String get ember2245DetourTitle => 'افزودن دیتور';

  @override
  String get ember2245DetourPick => 'عبور از';

  @override
  String get ember2245DetourReplace => 'جایگزینی';

  @override
  String get ember2245DetourReplaceHint =>
      'کانفیگ انتخاب‌شده دیتور می‌شود و زنجیرهٔ قبلی کانفیگ‌های انتخاب‌شده را جایگزین می‌کند.';

  @override
  String get ember2245DetourAddToAll => 'افزودن به همه';

  @override
  String get ember2245DetourAddToAllHint =>
      'کانفیگ انتخاب‌شده به ابتدای زنجیرهٔ فعلی هر کانفیگ انتخاب‌شده اضافه می‌شود.';

  @override
  String get ember2245DetourPath => 'مسیر نهایی';

  @override
  String get ember2245DetourApply => 'اعمال دیتور';

  @override
  String get ember2245DetourRemove => 'حذف دیتور';

  @override
  String ember2245DetourApplied(String count) {
    return 'دیتور روی $count کانفیگ اعمال شد.';
  }

  @override
  String ember2245DetourSkipped(String count) {
    return '$count مورد رد شد — کانفیگ‌های سایدکار/UDP، چرخه‌ها و زنجیره‌های مشترک این دیتور را نمی‌گیرند.';
  }

  @override
  String get ember2245DetourNoneEligible =>
      'هنوز کانفیگ دیگری نمی‌تواند دیتور باشد — دیتور باید کانفیگ TCP باشد که هستهٔ Xray سرویس می‌دهد و بیرون از انتخاب باشد.';

  @override
  String get ember2245DetourYou => 'شما';

  @override
  String get ember2245DetourExit => 'خروجی';

  @override
  String ember2245DetourMorePaths(String count) {
    return '…و $count کانفیگ انتخاب‌شدهٔ دیگر با همین شکل.';
  }

  @override
  String get ember2246PanelTitle => 'قابلیت‌های جدید (2246)';

  @override
  String get ember2246ExitBadge =>
      'پرچم خروجی در برابر سرور + نشان شرکت میزبانی';

  @override
  String get ember2246ExitBadgeSub =>
      'پرچم خروجیِ ثابت‌شده بزرگ، پرچم سرورِ ادعاشده کوچک وقتی متفاوت است، شرکت میزبانی فقط از دادهٔ خروجیِ از قبل گرفته‌شده';

  @override
  String get ember2246QuietPeer => 'همتای مردهٔ ساکت WG/AWG';

  @override
  String get ember2246QuietPeerSub =>
      'همتایی که هرگز جواب نمی‌دهد ساکت و اثبات‌نشده بالا می‌ماند، به‌جای تلاش دوباره و خالی‌کردن باتری';

  @override
  String get ember2246AutoPing => 'دور دوم پینگ خودکار';

  @override
  String get ember2246AutoPingSub =>
      'بعد از پینگ خودکار، کانفیگ‌های بی‌جواب یک بار بعد از 10 ثانیه دوباره بررسی می‌شوند؛ پینگ دستی هرگز لغو نمی‌شود';

  @override
  String get ember2246Poisoned => 'بازنشستگی اتصال مسموم';

  @override
  String get ember2246PoisonedSub =>
      'سقوط زودهنگام دانلود به حدود 20٪ خط مبنا همراه با پروب اثباتِ ناموفق، اتصال تازه باز می‌کند';

  @override
  String get ember2246ExitProven => 'خروجی · از داخل تونل ثابت شده';

  @override
  String get ember2246ServerClaimed => 'سرور · ادعاشده';

  @override
  String get ember2246ExitUnproven => 'خروجی اثبات‌نشده';

  @override
  String get ember2247PanelTitle => 'قابلیت‌های جدید (2247)';

  @override
  String get ember2247BlindRelay => 'رلهٔ کور داخل کشور';

  @override
  String get ember2247BlindRelaySub =>
      'کانفیگ خارجی از رلهٔ داخل کشور شماره می‌گیرد؛ پای ساده یا کلید مشترک رد می‌شود، هرگز مستقیم وصل نمی‌شود';

  @override
  String get ember2247BlindAutoMove => 'جابه‌جایی خودکار رله';

  @override
  String get ember2247BlindAutoMoveSub =>
      'وقتی رله به پروب جواب ندهد، به رلهٔ بعدی استخر برو';

  @override
  String get ember2247BlindOpen => 'تنظیم رلهٔ کور';

  @override
  String get ember2247BlindOpenSub =>
      'استخر رله را انتخاب و روی کانفیگ انتخاب‌شده اعمال کن';

  @override
  String get ember2247Persona => 'ترکیب شخصیت ضدپروفایل';

  @override
  String get ember2247PersonaSub =>
      'بذر مخصوص این نصب، ترکیب مبدل متفاوت برای هر اتصال: اثرانگشت، ALPN، فرگمنت، سقف نرم، طول عمر';

  @override
  String get ember2247Evasion => 'عامل کشف راهبرد فرار';

  @override
  String get ember2247EvasionSub =>
      'پروب‌های محدود با شروع کاربر، بعد راهبردهای آزمایشگاه DPI تا تأیید یکی';

  @override
  String get ember2247EvasionOpen => 'باز کردن عامل کشف';

  @override
  String get ember2247EvasionOpenSub =>
      'فیلتر را پروب و راهبردها را برای کانفیگ انتخاب‌شده تست کن';

  @override
  String get ember2247Byok => 'دستیار هوش مصنوعی (کلید خودت)';

  @override
  String get ember2247ByokSub =>
      'کلید Gemini یا سازگار با OpenAI در گاوصندوق؛ زمینهٔ پاک‌سازی‌شده، کارت اقدام، واگرد';

  @override
  String get ember2247ByokOpen => 'باز کردن دستیار هوش مصنوعی';

  @override
  String get ember2247ByokOpenSub => 'گفت‌وگو، کارت‌های اقدام پیشنهادی و واگرد';

  @override
  String get ember2247Gomaxprocs =>
      'باتری: محدود کردن نخ‌های هستهٔ Go (GOMAXPROCS 4)';

  @override
  String get ember2247GomaxprocsSub =>
      'برای مقایسه با پیش‌فرض؛ از اتصال بعدی اعمال می‌شود، صرفه‌جویی وعده داده نمی‌شود';

  @override
  String get ember2260PanelTitle => 'قابلیت‌های هوشمند (2260)';

  @override
  String get ember2260Open => 'باز کردن قابلیت‌های هوشمند';

  @override
  String get ember2260OpenSub =>
      'داده‌های ثبت‌شده، جایگزین آماده، گورستان، پاسپورت، گاوصندوق';

  @override
  String get ember2260TimeMachine => 'ماشین زمان خروج';

  @override
  String get ember2260TimeMachineSub =>
      'پینگ/موفقیت خروج را ساعتی برای هر کشور ثبت می‌کند؛ بهترین ساعت را از دادهٔ واقعی نشان می‌دهد';

  @override
  String get ember2260Dna => 'DNA کانفیگ';

  @override
  String get ember2260DnaSub =>
      'امتیاز بقای هر کانفیگ از تاریخچهٔ واقعی تست/اتصال';

  @override
  String get ember2260Guardian => 'نگهبان خاموش';

  @override
  String get ember2260GuardianSub =>
      'هنگام افت اثبات، بهترین جایگزین را برای سوییچ یک‌لمسی آماده می‌کند (هرگز بی‌صدا سوییچ نمی‌کند)';

  @override
  String get ember2260BatteryGb => 'باتری به ازای هر گیگ';

  @override
  String get ember2260BatteryGbSub =>
      'برآورد محلی درصد باتری به ازای هر گیگ برای هر موتور؛ اول به سشن واقعی نیاز دارد';

  @override
  String get ember2260RouteMap => 'نقشهٔ مسیر';

  @override
  String get ember2260RouteMapSub =>
      'کشور/IP خروج فعلی و مسیر زنجیره از سشن زنده';

  @override
  String get ember2260RescueQr => 'QR نجات';

  @override
  String get ember2260RescueQrSub =>
      'QR کانفیگ انتخاب‌شده برای گوشی دیگر (حاوی اطلاعات ورود است)';

  @override
  String get ember2260Isp => 'حالت ISP';

  @override
  String get ember2260IspSub =>
      'کانفیگ اثبات‌شده روی هر شبکه را یاد می‌گیرد و با برگشت به آن شبکه انتخابش می‌کند';

  @override
  String get ember2260Graveyard => 'گورستان سرور مرده';

  @override
  String get ember2260GraveyardSub =>
      'کانفیگ‌های پی‌درپی ناموفق قرنطینه، دوره‌ای بازبینی و با موفقیت زنده می‌شوند';

  @override
  String get ember2260CallSafe => 'حالت امن تماس';

  @override
  String get ember2260CallSafeSub =>
      'هنگام بیکاری، کم‌جیترترین کانفیگ اندازه‌گیری‌شده را انتخاب می‌کند';

  @override
  String get ember2260GameLock => 'قفل پینگ بازی';

  @override
  String get ember2260GameLockSub =>
      'روی کانفیگ اثبات‌شده قفل می‌شود؛ فقط وقتی پینگ خراب شود بازبینی می‌کند';

  @override
  String get ember2260Weather => 'آب‌وهوای کانفیگ';

  @override
  String get ember2260WeatherSub => 'برچسب ریسک هر کانفیگ از روند DNA آن';

  @override
  String get ember2260Stealth => 'زمان‌بندی مخفی';

  @override
  String get ember2260StealthSub =>
      'در ساعت‌های انتخابی تو، ترجیح پروتکل بین کانفیگ‌ها می‌چرخد';

  @override
  String get ember2260Passport => 'پاسپورت خروج';

  @override
  String get ember2260PassportSub =>
      'لاگ محلی تغییر کشور خروج؛ هشدار تغییر ناگهانی؛ قابل پاک‌کردن';

  @override
  String get ember2260Vault => 'گاوصندوق آفلاین';

  @override
  String get ember2260VaultSub =>
      'فایل بکاپ رمزدار کانفیگ‌ها + تنظیمات، با رمز عبور، آفلاین کار می‌کند';

  @override
  String get ember2260SubHeal => 'اشتراک خودترمیم';

  @override
  String get ember2260SubHealSub =>
      'رفرش با آدرس آینه و بعد تونل در حال اجرا دوباره تلاش می‌کند؛ گزارش می‌دهد کدام مسیر جواب داد';

  @override
  String get ember2260PageAllOff =>
      'همهٔ قابلیت‌های هوشمند خاموش‌اند — از پنل قابلیت‌های هوشمند در صفحهٔ V2Ray روشنشان کن. تا وقتی خاموش‌اند چیزی ثبت نمی‌شود.';

  @override
  String get ember2260PageOff => 'خاموش است.';

  @override
  String get ember2260PageNever => 'هرگز';

  @override
  String get ember2260PageGuardianWatching =>
      'در حال زیر نظر گرفتن. جایگزینی آماده نیست — وقتی اثبات سشن افت کند، خودکار آماده می‌شود.';

  @override
  String ember2260PageGuardianPrepared(String name, String ping) {
    return 'جایگزین آماده: $name ($ping)';
  }

  @override
  String ember2260PageGuardianSwitch(String name) {
    return 'سوییچ به $name';
  }

  @override
  String ember2260PageGuardianSwitched(String name) {
    return 'انتخاب به $name سوییچ شد. هر وقت آماده بودی وصل شو.';
  }

  @override
  String get ember2260PageRouteNoSession =>
      'سشنی در حال اجرا نیست — اول وصل شو، بعد مسیر اینجا نشان داده می‌شود.';

  @override
  String ember2260PageRouteConfig(String name, String protocol) {
    return 'کانفیگ: $name ($protocol)';
  }

  @override
  String ember2260PageRoutePath(String path) {
    return 'مسیر: $path';
  }

  @override
  String ember2260PageRouteExitCountry(String country) {
    return 'کشور خروج: $country';
  }

  @override
  String ember2260PageRouteExitIp(String ip) {
    return 'IP خروج: $ip';
  }

  @override
  String get ember2260PageRouteNotMeasured => 'هنوز اندازه‌گیری نشده';

  @override
  String get ember2260PageRouteVerified => 'اثبات ترافیک: از تونل تأیید شده';

  @override
  String get ember2260PageRouteNotVerified => 'اثبات ترافیک: هنوز تأیید نشده';

  @override
  String ember2260PageTimeNoData(String country) {
    return '$country: هنوز دادهٔ کافی نیست';
  }

  @override
  String ember2260PageTimeBest(
    String country,
    String hour,
    String percent,
    String ping,
    String samples,
  ) {
    return '$country: بهترین ساعت $hour:00 ($percent٪ موفقیت، میانگین $ping، $samples نمونه)';
  }

  @override
  String get ember2260PageTimeEmpty =>
      'هنوز دادهٔ خروجی ثبت نشده — کانفیگ‌ها را تست کن یا وصل شو تا ساعت‌ها از نتایج واقعی پر شوند.';

  @override
  String get ember2260PageDnaTitle => 'DNA و آب‌وهوای کانفیگ';

  @override
  String get ember2260PageDnaEmpty =>
      'هنوز سابقه‌ای نیست — تست پینگ و اتصال‌ها DNA هر کانفیگ را می‌سازند.';

  @override
  String ember2260PageDnaRow(
    String score,
    String name,
    String ok,
    String fail,
    String ping,
  ) {
    return '$score · $name ($ok موفق / $fail ناموفق، میانگین $ping)';
  }

  @override
  String ember2260PageWeatherSuffix(String label) {
    return ' · آب‌وهوا: $label';
  }

  @override
  String get ember2260PageWeatherStable => 'پایدار';

  @override
  String get ember2260PageWeatherClearing => 'رو به بهبود';

  @override
  String get ember2260PageWeatherRain => 'بارانی';

  @override
  String get ember2260PageWeatherStorm => 'طوفانی';

  @override
  String get ember2260PageWeatherUnknown => 'نامشخص';

  @override
  String get ember2260PageBatteryNote =>
      'برآورد باتری کل گوشی وقتی هر موتور سشن زنده بود — با همهٔ کارهای دیگر گوشی شریک است.';

  @override
  String ember2260PageBatteryNoData(String label, String mb, String percent) {
    return '$label: هنوز دادهٔ کافی نیست ($mb مگابایت اندازه‌گیری، $percent٪ مصرف)';
  }

  @override
  String ember2260PageBatteryPerGb(
    String label,
    String perGb,
    String gb,
    String windows,
  ) {
    return '$label: $perGb٪ به ازای هر گیگ ($gb گیگ، $windows بازه)';
  }

  @override
  String get ember2260PageBatteryEmpty =>
      'هنوز بازهٔ اندازه‌گیری‌شده‌ای نیست — متصل بمان تا پر شود.';

  @override
  String ember2260PageGraveyardNote(String threshold) {
    return 'بعد از $threshold تست ناموفق پی‌درپی قرنطینه می‌شود؛ هر 6 ساعت بازبینی و با موفقیت زنده می‌شود. کانفیگ‌های قرنطینه از انتخاب خودکار کنار گذاشته می‌شوند.';
  }

  @override
  String get ember2260PageGraveyardEmpty => 'الان کسی دفن نیست.';

  @override
  String ember2260PageGraveyardBuried(String name, String when) {
    return '$name — دفن‌شده در $when';
  }

  @override
  String get ember2260PageRevive => 'زنده کن';

  @override
  String ember2260PageRevived(String name) {
    return '$name دستی زنده شد.';
  }

  @override
  String ember2260PageGraveyardMore(String count) {
    return '…و $count دفن‌شدهٔ دیگر';
  }

  @override
  String get ember2260PageCallSafeGameTitle => 'امن تماس و قفل پینگ بازی';

  @override
  String get ember2260PageCallSafeOff => 'امن تماس: خاموش.';

  @override
  String get ember2260PageCallSafeNoHistory =>
      'امن تماس: هنوز هیچ کانفیگی سابقهٔ پینگ کافی برای اندازه‌گیری جیتر ندارد (به 3+ تست موفق نیاز است).';

  @override
  String ember2260PageCallSafePick(String name, String jitter) {
    return 'انتخاب امن تماس: $name (جیتر $jitter میلی‌ثانیه). دامنه: هنگام بیکاری پایدارترین کانفیگ اندازه‌گیری‌شده را انتخاب می‌کند؛ ترافیک تماس را جدا مسیریابی نمی‌کند.';
  }

  @override
  String get ember2260PageGameLockOff => 'قفل پینگ بازی: خاموش.';

  @override
  String get ember2260PageGameLockConnect =>
      'قفل پینگ بازی: وصل شو و ترافیک را اثبات کن تا قفل شود.';

  @override
  String ember2260PageGameLockLocked(String name, String ping, String when) {
    return 'قفل پینگ بازی: $name روی $ping قفل شده ($when). فقط وقتی افت از 1.5 برابر + 50 میلی‌ثانیه بیشتر شود بازبینی می‌کند.';
  }

  @override
  String get ember2260PageIspEmpty =>
      'هنوز شبکه‌ای به یاد سپرده نشده — سشن اثبات‌شده روی یک شبکه، کانفیگش را برای آن شبکه به یاد می‌سپارد.';

  @override
  String ember2260PageIspRemembered(String count) {
    return '$count شبکه به یاد سپرده شده. برگشت به شبکهٔ شناخته‌شده هنگام بیکاری کانفیگ اثبات‌شده‌اش را دوباره انتخاب می‌کند (کانفیگ دستی هرگز بازنویسی نمی‌شود).';
  }

  @override
  String get ember2260PageStealthNote =>
      'در هر ساعت انتخاب‌شده، هنگام بیکاری، انتخاب به کانفیگی با پروتکل متفاوت می‌چرخد. سشن زنده هرگز سوییچ نمی‌شود.';

  @override
  String get ember2260PagePassportNote =>
      'فقط محلی: کشور خروج + زمان + نام کانفیگ. IP خروج و مقصدها هرگز ذخیره نمی‌شوند.';

  @override
  String get ember2260PagePassportEmpty => 'هنوز تغییر خروجی ثبت نشده.';

  @override
  String get ember2260PageClearPassport => 'پاک کردن پاسپورت';

  @override
  String get ember2260PagePassportCleared => 'پاسپورت پاک شد.';

  @override
  String get ember2260PageRescueNoConfig => 'کانفیگی انتخاب نشده.';

  @override
  String ember2260PageRescueSelected(String name) {
    return 'انتخاب‌شده: $name';
  }

  @override
  String get ember2260PageRescueShow => 'نشان دادن QR نجات';

  @override
  String get ember2260PageRescueDialogBody =>
      'این QR اطلاعات ورود کانفیگ را دارد. هر کس اسکنش کند می‌تواند از کانفیگ استفاده کند. فقط به گوشی دیگرت نشانش بده.';

  @override
  String get ember2260PageRescueShowQr => 'نشان دادن QR';

  @override
  String get ember2260PageVaultNote =>
      'بکاپ رمزدار کانفیگ‌ها + تنظیمات (AES-256-GCM، با رمز عبور — همان مهر همگام‌سازی دستگاه). خروجی فایلی در پوشهٔ برنامه می‌نویسد و مسیرش را نشان می‌دهد؛ ورودی متن چسبانده‌شدهٔ گاوصندوق را می‌خواند. کاملاً آفلاین کار می‌کند.';

  @override
  String get ember2260PageVaultPassword => 'رمز عبور گاوصندوق';

  @override
  String get ember2260PageVaultConfirm => 'تکرار رمز عبور گاوصندوق';

  @override
  String get ember2260PageVaultExport => 'خروجی فایل گاوصندوق';

  @override
  String get ember2260PageVaultImport => 'ورودی گاوصندوق چسبانده‌شده';

  @override
  String get ember2260PageVaultPaste => 'متن گاوصندوق را برای ورودی بچسبان';

  @override
  String get ember2260PageVaultShowSealed => 'نشان دادن متن مهرشده';

  @override
  String get ember2260PageVaultHideSealed => 'پنهان کردن متن مهرشده';

  @override
  String get ember2260PageVaultTooShort =>
      'رمز عبور گاوصندوق باید دست‌کم 8 نویسه باشد.';

  @override
  String get ember2260PageVaultMismatch => 'رمزهای عبور گاوصندوق یکی نیستند.';

  @override
  String get ember2260PageVaultNothing => 'هنوز چیزی برای خروجی نیست.';

  @override
  String ember2260PageVaultWritten(String path, String bytes) {
    return 'گاوصندوق در $path نوشته شد ($bytes بایت). رمز عبور را نگه دار — بدون آن فایل باز نمی‌شود.';
  }

  @override
  String ember2260PageVaultExportFailed(String error) {
    return 'خروجی گاوصندوق ناموفق بود: $error. چیزی نوشته نشد.';
  }

  @override
  String get ember2260PageVaultImportNeed =>
      'رمز عبور را بنویس و متن گاوصندوق را بچسبان.';

  @override
  String get ember2260PageVaultOpenFailed =>
      'گاوصندوق باز نشد — رمز عبور اشتباه یا متن خراب است. چیزی تغییر نکرد.';

  @override
  String get ember2260PageVaultRefused =>
      'گاوصندوق باز شد ولی بکاپ رد شد. چیزی تغییر نکرد.';

  @override
  String ember2260PageVaultImported(String profiles, String subscriptions) {
    return 'گاوصندوق وارد شد: $profiles کانفیگ، $subscriptions اشتراک.';
  }

  @override
  String ember2260PageVaultImportFailed(String error) {
    return 'ورودی گاوصندوق ناموفق بود: $error. چیزی تغییر نکرد.';
  }

  @override
  String get ember2260PageSubHealEmpty =>
      'هنوز رفرش ترمیم‌شده‌ای نیست. هنگام شکست، رفرش با آدرس آینه و بعد از تونل در حال اجرا دوباره تلاش می‌کند.';

  @override
  String get ember2264PingBandGood => 'پینگ خوب';

  @override
  String get ember2264PingBandFair => 'پینگ متوسط';

  @override
  String get ember2264PingBandPoor => 'پینگ ضعیف';

  @override
  String get ember2264PingBandNone => 'بدون پینگ';

  @override
  String get ember2264ChainExitTitle => 'تغییر کشور / IP خروجی';

  @override
  String get ember2264ChainExitWarp => 'خروجی از راه WARP';

  @override
  String get ember2264ChainSelectWgFirst =>
      'اول یک پروفایل WireGuard انتخاب کنید. شما ← WireGuard ← WARP (خروجی).';

  @override
  String ember2264ChainYouWgWarp(String name) {
    return 'شما ← $name ← WARP (خروجی). از اتصال بعدی اعمال می‌شود.';
  }

  @override
  String get ember2264ChainWarpCountry => 'کشور WARP';

  @override
  String get ember2264ChainWarpCountrySub =>
      'کشور خروجی را انتخاب کنید (همان انتخاب‌گر صفحهٔ WARP).';

  @override
  String get ember2264ChainExitProfile => 'خروجی از راه یک پروفایل';

  @override
  String ember2264ChainYouWgProfile(String wg, String exit) {
    return 'شما ← $wg ← $exit (خروجی). برای تغییر بزنید؛ پروفایل خروجی انتخاب می‌شود.';
  }

  @override
  String get ember2264ChainPickProfileSub =>
      'یک پروفایل پروکسی را خروجی دوم کنید؛ WireGuard گام ورودی می‌ماند.';

  @override
  String get ember2264ChainRemoveExit => 'حذف خروجی پروفایلی';

  @override
  String get ember2264ChainWgAlone => 'بازگشت به WireGuard تنها.';

  @override
  String get ember2264ChainExitUnproven =>
      'IP خروجی: هنوز ثابت نشده — وصل شوید و بعد اینجا بررسی کنید.';

  @override
  String ember2264ChainExitLine(String line) {
    return 'خروجی: $line';
  }

  @override
  String get ember2264ChainAwgRefusal =>
      'این پروفایل پارامترهای AmneziaWG دارد — زنجیره در این نسخه WireGuard ساده می‌خواهد، پس گزینه‌های خروجی بالا برای آن خاموش‌اند.';

  @override
  String get ember2264ChainExitNote =>
      'فقط از بررسی ثابت‌شدهٔ داخل تونل نشان داده می‌شود، هرگز از روی انتخاب‌گر حدس زده نمی‌شود. Mozilla/Lantern هنوز نمی‌توانند خروجی دوم باشند (گام خروجی محلی ندارند).';

  @override
  String get ember2264ChainPickTitle =>
      'پروفایل خروجی (شما ← WireGuard ← این پروفایل)';

  @override
  String get ember2264BlindLimits =>
      'رله نشانی شما، نشانی سرور خارجی، زمان‌بندی و شمار بایت‌ها را می‌بیند. مقصدها، نام‌های DNS یا محتوا را نمی‌بیند — آن‌ها داخل رمزنگاری خود کانفیگ خارجی می‌روند. این همان زنجیرهٔ انحرافی با ممیزی رمزنگاری است، نه پروتکل تازه: کانفیگ خارجی ساده رد می‌شود.';

  @override
  String get ember2264BlindOff =>
      'رلهٔ کور خاموش است — اول در تنظیمات (قابلیت‌های جدید 2247) روشنش کنید.';

  @override
  String get ember2264NoConfigSelected => 'کانفیگی انتخاب نشده است.';

  @override
  String ember2264BlindForeign(String name, String protocol) {
    return 'کانفیگ خارجی: $name ($protocol)';
  }

  @override
  String ember2264BlindPath(String path) {
    return 'مسیر: $path';
  }

  @override
  String get ember2264BlindPool =>
      'مخزن رله (کانفیگ‌های داخل کشور، به ترتیب). رله‌ها را تیک بزنید؛ اولین رلهٔ تیک‌خورده روی کانفیگ انتخابی اعمال می‌شود.';

  @override
  String ember2264BlindLegOk(String protocol) {
    return '$protocol · گام رمزنگاری‌شده درست است';
  }

  @override
  String get ember2264BlindApply => 'اعمال اولین رله روی کانفیگ انتخابی';

  @override
  String ember2264BlindApplied(String path) {
    return 'رلهٔ کور اعمال شد: $path. رله فقط متن رمز‌شدهٔ کانفیگ خارجی را حمل می‌کند.';
  }

  @override
  String ember2264RefuseDetour(String who, String protocol) {
    return '$who ($protocol) نمی‌تواند روی زنجیرهٔ انحرافی برود — رلهٔ کور کانفیگ TCP می‌خواهد که هستهٔ Xray سرویس می‌دهد.';
  }

  @override
  String ember2264RefuseNoCredential(String who) {
    return '$who هیچ اعتباری ذخیره ندارد — کلید رمزنگاری‌اش گم است.';
  }

  @override
  String ember2264RefusePlainVless(String who, String security) {
    return '$who VLESS ساده است (امنیت «$security») — رله مقصدها و محتوا را می‌خواند. کانفیگ TLS، REALITY یا رمزنگاری VLESS انتخاب کنید.';
  }

  @override
  String ember2264RefusePlainProxy(String who, String protocol) {
    return '$who پروکسی سادهٔ $protocol است — مقصدها را آشکار می‌فرستد و رله آن‌ها را می‌بیند. کانفیگ رمزنگاری‌شده انتخاب کنید.';
  }

  @override
  String ember2264RefuseNotLeg(String who, String protocol) {
    return '$who ($protocol) گام رلهٔ کوری نیست که این نسخه بتواند ممیزی کند.';
  }

  @override
  String ember2264RefuseNoRelay(String name) {
    return 'برای $name رله‌ای تنظیم نشده — اول یک رلهٔ داخل کشور انتخاب کنید؛ نشست کور هرگز مستقیم شماره نمی‌گیرد.';
  }

  @override
  String ember2264RefuseSharedKey(String name) {
    return 'رلهٔ $name با گام دیگری اعتبار مشترک دارد — کلید هر رله باید جدا باشد، وگرنه یک کلید کل زنجیره را باز می‌کند.';
  }

  @override
  String ember2264RefuseSameEndpoint(String name) {
    return 'رلهٔ $name همان نقطهٔ پایانی کانفیگ خارجی است — این رله نیست.';
  }

  @override
  String get ember2264RefuseForeignWho => 'کانفیگ خارجی';

  @override
  String ember2264RefuseRelayWho(String name) {
    return 'رلهٔ $name';
  }

  @override
  String ember2264EvasionLimits(String max) {
    return 'عامل فقط وقتی شروعش کنید کاوش می‌کند: دسترسی DNS، TCP، TLS، HTTP و UDP/443 به سرور کانفیگ انتخابی، بعد حداکثر $max راهبرد آزمایشگاه DPI، با توقف در اولین موردی که آزمایشگاه تأیید کند ترافیک می‌برد. UDP/443 فقط دسترسی است، نه دست‌دادن QUIC. تا «برنده را به یاد بسپار» را نزنید چیزی اعمال نمی‌شود.';
  }

  @override
  String get ember2264EvasionOff =>
      'عامل خاموش است — اول در تنظیمات روشنش کنید.';

  @override
  String ember2264EvasionIneligible(String name) {
    return '$name را آزمایشگاه DPI نمی‌تواند درجه‌بندی کند (پروفایل سایدکار/UDP/دروازه) — کانفیگ TCP هستهٔ Xray انتخاب کنید.';
  }

  @override
  String ember2264EvasionProbing(String name) {
    return 'کاوش فیلتر پیرامون $name (محدود)…';
  }

  @override
  String ember2264EvasionTesting(String count) {
    return 'آزمایش $count راهبرد به ترتیب تطبیقی، با توقف در اولین برد تأییدشده…';
  }

  @override
  String get ember2264EvasionStopped => 'به دست شما متوقف شد.';

  @override
  String ember2264EvasionTrying(String label) {
    return 'در حال آزمودن $label…';
  }

  @override
  String get ember2264EvasionLabNoStart => 'اجرای آزمایشگاه شروع نشد.';

  @override
  String ember2264EvasionVerdict(String label, String verdict) {
    return '$label — نتیجه: $verdict';
  }

  @override
  String ember2264EvasionConfirmed(String label) {
    return 'تأیید شد: $label روی این شبکه ترافیک می‌برد.';
  }

  @override
  String get ember2264EvasionNoWin =>
      'هیچ راهبرد آزموده‌شده‌ای روی این شبکه ترافیک نبرد.';

  @override
  String ember2264EvasionSelected(String name) {
    return 'کانفیگ انتخابی: $name';
  }

  @override
  String get ember2264EvasionStart => 'شروع کشف';

  @override
  String get ember2264Stop => 'توقف';

  @override
  String get ember2264EvasionRemember => 'برنده را به یاد بسپار';

  @override
  String ember2264EvasionRemembered(String label) {
    return '$label برای این شبکه به یاد سپرده شد.';
  }

  @override
  String get ember2264ProbeAnswered => 'پاسخ داد';

  @override
  String get ember2264ProbeBlocked => 'مسدود/ناموفق';

  @override
  String get ember2264ProbeInconclusive => 'نامشخص';

  @override
  String get ember2264ByokOff =>
      'دستیار هوش مصنوعی خاموش است — اول در تنظیمات روشنش کنید.';

  @override
  String get ember2264ByokOffSettings =>
      'دستیار هوش مصنوعی خاموش است — اول در تنظیمات (قابلیت‌های جدید 2247) روشنش کنید.';

  @override
  String get ember2264ByokBaseUrl => 'نشانی پایه باید https باشد (یا خالی).';

  @override
  String get ember2264ByokSaveKeyFirst =>
      'اول کلید API خود را ذخیره کنید (فقط گاوصندوق).';

  @override
  String ember2264ByokHttp(String status) {
    return 'ارائه‌دهنده HTTP $status پاسخ داد. کلید، مدل و نشانی پایه را بررسی کنید.';
  }

  @override
  String get ember2264ByokReplyBad => 'پاسخ ارائه‌دهنده فهمیده نشد.';

  @override
  String ember2264ByokDropped(String count) {
    return '$count اقدام پیشنهادی بیرون از اجازهٔ برنامه بود و حذف شد.';
  }

  @override
  String get ember2264ByokFailed => 'درخواست ناموفق بود (شبکه یا پایان زمان).';

  @override
  String get ember2264AreYouSure => 'مطمئنید؟';

  @override
  String get ember2264Cancel => 'لغو';

  @override
  String get ember2264Apply => 'اعمال';

  @override
  String ember2264ByokNoConfigNamed(String name) {
    return 'کانفیگی به نام $name نیست.';
  }

  @override
  String get ember2264ByokIntro =>
      'کلید شما در گاوصندوق می‌ماند و فقط به ارائه‌دهنده‌تان فرستاده می‌شود. زمینهٔ تنظیمات فهرست مجاز است؛ دفتر و پیام شما پیش از ارسال از رازها پاک می‌شوند. تغییرات پیشنهادی کارت می‌شوند — بدون ضربهٔ شما چیزی اعمال نمی‌شود و کارت‌های ویرانگر دوباره می‌پرسند.';

  @override
  String get ember2264ByokOpenAiCompat => 'سازگار با OpenAI';

  @override
  String get ember2264ByokKeySavedLabel =>
      'کلید API (در گاوصندوق ذخیره است — برای جایگزینی وارد کنید)';

  @override
  String get ember2264ByokKeyLabel => 'کلید API (فقط در گاوصندوق ذخیره می‌شود)';

  @override
  String get ember2264ByokSaveKey => 'ذخیرهٔ کلید';

  @override
  String get ember2264ByokKeySaved => 'کلید در گاوصندوق ذخیره شد.';

  @override
  String get ember2264ByokVaultRefused => 'گاوصندوق کلید را رد کرد.';

  @override
  String get ember2264ByokDeleteKey => 'حذف کلید';

  @override
  String get ember2264ByokKeyDeleted => 'کلید از گاوصندوق حذف شد.';

  @override
  String get ember2264ByokModelLabel => 'مدل (خالی = پیش‌فرض ارائه‌دهنده)';

  @override
  String get ember2264ByokBaseLabel =>
      'نشانی پایه (https، خالی = پیش‌فرض ارائه‌دهنده)';

  @override
  String get ember2264ByokApplied => 'اعمال شد — بازگشت در پایین در دسترس است.';

  @override
  String get ember2264ByokDestructive => 'ویرانگر — دوباره می‌پرسد.';

  @override
  String get ember2264ByokProposed => 'تغییر پیشنهادی — هنوز اعمال نشده است.';

  @override
  String get ember2264Dismiss => 'رد کردن';

  @override
  String get ember2264ByokAskLabel => 'دربارهٔ تنظیمات یا اتصال بپرسید…';

  @override
  String get ember2264ByokWaiting => 'در انتظار…';

  @override
  String get ember2264Send => 'ارسال';

  @override
  String get ember2264ByokUndoLast => 'بازگردانی آخرین';

  @override
  String ember2264ByokUndid(String label) {
    return 'بازگردانده شد: $label';
  }

  @override
  String get ember2264ByokUndoAll => 'بازگردانی همه';

  @override
  String ember2264ByokUndidCount(String count) {
    return '$count تغییر بازگردانده شد.';
  }

  @override
  String ember2264UpdateNeedsSpace(String required, String free) {
    return 'فضای آزاد برای به‌روزرسانی امن کافی نیست: حدود $required فضای آزاد لازم است (دانلود به‌علاوهٔ باز کردن آن توسط اندروید)، ولی فقط $free آزاد است. کمی فضا آزاد کنید و دوباره بیازمایید — دانلود ناتمام نگه داشته می‌شود و ادامه پیدا می‌کند.';
  }
}
