<p align="center">
  <img src="assets/banner.png" alt="Ralysnd Ember — کلاینت VPN چندموتوره برای اندروید و ویندوز">
</p>

<h1 align="center">Ralysnd Ember</h1>

<p align="center">
  <b>موتورهای زیاد. یک نقشه. خروجی‌ات روشن.</b><br>
  کلاینت VPN چندموتوره برای <b>اندروید</b> و <b>ویندوز</b> — پنل‌های شیشه‌ای مشکی روی نقشه نقطه‌ای زنده جهان،
  یک رنگ امبر نارنجی، و قوس نورانی تا نقطه خروج.<br>
  بدون اکانت Ember. بدون تل‌متری. کانفیگ‌ها، سرورها و کلیدهای خودت — روی دستگاه خودت.
</p>

<p align="center">
  <a href="https://github.com/Raalysnd/ralysnd-ember/releases/latest"><b>⬇ دانلود آخرین نسخه اندروید</b></a>
  &nbsp;·&nbsp; <a href="https://github.com/Raalysnd/ralysnd-ember/releases/tag/v2094-windows"><b>دانلود ویندوز</b></a>
  &nbsp;·&nbsp; <a href="README.md">English</a>
</p>

---

## Ember چیه؟

یک پروتکل نیست؛ **یک رک کامل موتور توی یک اپ** است با یک زبان طراحی و یک صفحه خانه: نقشه نقطه‌ای
جهان که با نشان خانه، پین خروج و قوس نورانی موقع اتصال روشن می‌شود. موتوری را انتخاب کن که روی
شبکه‌ات جواب می‌دهد؛ همیشه فقط یک تونل بالاست و شروع هر موتور بقیه را تمیز می‌بندد.

قانون‌های ثابت:

- **هر قابلیت اضافه‌شده پیش‌فرض خاموش است** و پیش‌فرض‌ها مثل v2rayNG می‌مانند، DNS هم همین‌طور —
  مگر خودت عوضشان کنی. (یک استثنای نام‌برده: Concord که مصرف باتری‌اش خیلی کمتر ثابت شد، پیش‌فرض روشن است.)
- **وضعیت صادقانه** — «Connected» نارنجی کامل فقط وقتی ترافیک واقعاً از تونل رد شده؛ وگرنه اپ
  می‌گوید **Unproven**، دروغ نمی‌گوید.
- **حریم خصوصی اول** — بدون تل‌متری، آنالیتیکس، آپلود کرش یا لاگ فعالیت. اعتبارنامه‌ها در vault
  رمزنگاری‌شده‌اند، نه تنظیمات ساده.

## اسکرین‌شات‌ها

### اندروید

<p align="center">
  <img src="assets/screenshots-20261224/android-home.png" width="270" alt="خانه اندروید — Map Control روی نقشه نقطه‌ای">
  <img src="assets/screenshots-20261224/android-v2ray.png" width="270" alt="V2Ray اندروید — سابسکریپشن‌ها و پینگ جدا هر ساب">
  <img src="assets/screenshots-20261224/android-wireguard.png" width="270" alt="پروفایل‌های وایرگارد — دانلود/آپلود زنده و مجموع">
</p>

### ویندوز — Poster

<p align="center">
  <img src="assets/screenshots-poster-20261228/home.png" width="620" alt="Windows Poster — Home">
</p>
<p align="center">
  <img src="assets/screenshots-poster-20261228/v2ray.png" width="620" alt="Windows Poster — V2Ray">
  <img src="assets/screenshots-poster-20261228/mozilla.png" width="620" alt="Windows Poster — Mozilla">
</p>
<p align="center">
  <img src="assets/screenshots-poster-20261228/lantern.png" width="620" alt="Windows Poster — Lantern">
  <img src="assets/screenshots-poster-20261228/settings.png" width="620" alt="Windows Poster — Settings">
</p>
<p align="center">
  <img src="assets/screenshots-poster-20261228/account.png" width="620" alt="Windows Poster — Account">
</p>

## موتورها (اندروید)

- **V2Ray / Xray** — کلاینت کامل Xray: VLESS، VMess، Trojan، Shadowsocks، WireGuard، Hysteria2،
  REALITY، XHTTP، gRPC، WebSocket و بقیه؛ پشتیبانی **Decoy222 / dialMode** که در ایمپورت حفظ و در
  ادیتور قابل ویرایش است.
- **Concord** — هسته Rust سبک برای پروفایل‌های V2Ray؛ حدود ۲–۳٪/ساعت در برابر ~۱۱٫۸٪ مسیر Xray.
- **Mozilla** — Firefox IP Protection با لاگین Firefox Account و پینگ واقعی سبز/زرد/قرمز.
- **Lantern** — هسته Radiance، اتصال استاندارد، لیست Automatic یا سرور ثابت، سرور خصوصی؛ تل‌متری اجباری خاموش.
- **WARP / MASQUE** — با هسته Aether (**EmberWarp**)، انتخاب کشور با پینگ واقعی روی صفحه اصلی WARP،
  لیست SNI خودتست که وقتی فیلتر شد خودش جابه‌جا می‌شود.
- **WireGuard / AmneziaWG** — پروفایل‌های خودت با دانلود/آپلود زنده، مجموع و پینگ هر پروفایل.
- **Qeli** و **Zurvan** — موتورهای جدا، پیش‌فرض خاموش.
- **Psiphon**، **URnetwork**، سایدکار sing-box (TUIC، AnyTLS، ShadowTLS، Snell، NaiveProxy، Mieru)،
  TrustTunnel، OpenVPN، ByeDPI/Zapret و زنجیره‌های چندپرشه.

**ویندوز** سه موتور متمرکز دارد — **Mozilla + Lantern + V2Ray** — با پینگ جدا هر سابسکریپشن و
سرویسی که بعد از خروج هیچی جا نمی‌گذارد: نه قانون فایروال ماندگار، نه تونل زنده، نه اتصال خودکار.

## قابلیت‌های مهم

- **اثبات ترافیک** — «Connected» یعنی بایت واقعاً از تونل رد شده؛ جلسه اثبات‌نشده برچسب می‌خورد.
- **پینگ واقعی همه‌جا** — هر کانفیگ، هر سابسکریپشن جدا، لوکیشن‌های Mozilla، کشورهای WARP؛
  سبز ≤۱۲۰، زرد ۱۲۱–۳۹۹، قرمز ≥۴۰۰ میلی‌ثانیه و خطای واقعی به‌جای عدد ساختگی.
- **حساب ترافیک هر کانفیگ و هر پروفایل وایرگارد** — ماندگار و قابل ریست.
- **سابسکریپشن** — آپدیت خودکار اختیاری، سهمیه و انقضا، حذف تکراری‌ها و گزارش خط‌های خراب.
- **DPI Strategy Lab** *(پیش‌فرض خاموش)* — پیدا کردن استراتژی ضد DPI روی شبکه خودت با حکم صادقانه.
- **۱۳ قابلیت هسته‌ای جدید** *(همه پیش‌فرض خاموش، در حال انتشار)*: fail-closed،
  exit-never-dialed-direct، Disorder، حافظه فینگرپرینت TLS، stall-triggered switch،
  bridge fallback، uTLS resumption، VLESS 0-RTT retry، per-node bridging، hot-swap،
  multi-port scanner، strict DNS و packet-size discovery.
- **آپدیت دلتا داخل اپ** — دانلود کوچک به‌جای APK کامل، با تأیید digest.
- **رابط فارسی کامل** (قابل انتخاب، راست‌چین) کنار انگلیسی پیش‌فرض.
- **باتری‌محور** — بیدارباش و پولینگ آگاه از ترافیک و وضعیت صفحه؛ حساب باتری هر موتور داخل اپ.

## منبع

patterniha

## یادداشت صادقانه

Ember روی شبکه‌های فیلترشده واقعی در حال توسعه فعال است. قابلیت‌ها پشت تاگل خاموش می‌آیند و هرچه
روی دستگاه واقعی اثبات نشده باشد همان‌طور برچسب می‌خورد. بعضی موتورها اکانت خودت را می‌خواهند:
Mozilla، URnetwork، سرور خصوصی Lantern و سرور/پروفایل Qeli و Zurvan.

## لایسنس

GPL-3.0 — فایل [LICENSE](LICENSE).
