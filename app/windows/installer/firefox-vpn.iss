; The Windows installer of Ralysnd Ember (Inno Setup 6). scripts\build-windows.ps1
; compiles it with the built app:
;
;   ISCC /DAppVersion=1.1.9 /DSourceDir=<the app's folder> /DOutputDir=<dir>
;        /DOutputName=<file name without .exe> firefox-vpn.iss
;
; BUILD 2050: the install is PER-MACHINE (PrivilegesRequired=
; admin) into Program Files, and the app exe itself carries
; requireAdministrator — privilege is a launch property now,
; not a resident service. There is NO Ember service anymore:
; the only bundled service is Mozilla's TUN service
; (core\firefox-vpn-tun.exe install, at ssPostInstall), whose
; registration R-15 keeps exactly as it was.
;
; Installing over a 2049 (per-user) install follows the
; normative sequence of delta2050-architecture.md S2.8, in
; [Code] (PrepareToInstall): (1) discover the old per-user
; install via its HKCU uninstall registration (KeptDataIn
; fallback; UsePreviousAppDir is NOT relied on); (2) stop the
; app (CloseApplications=force); (3) stop-prove the old
; RalysndEmberService via SCM while it lives, so its own stop
; path kills its engine children; (4) delete the service
; registration only (the binary stays in the old tree, so an
; abort here can re-register it); (5) migrate user-data by
; COPY from the quiescent old tree, verified — plus, since
; BUILD 2053 (M5), step 5b: rescue the Mozilla account store
; from locations step 1 cannot discover (a previous
; per-machine install in another folder, registered under
; HKLM only; the Flutter-era default folder), destination
; store never overwritten; (6) remove the
; old tree + HKCU entry — the point of no return; (7) install
; the new tree (this [Files] section + the TUN install).
;
; Uninstall (R-42): the keep/delete-data question is asked
; once, then the app exe runs headless with
; --uninstall-cleanup (plus --delete-data on the delete
; choice) BEFORE any file is deleted; its failure aborts the
; uninstall. The TUN service's own uninstall verb follows.
;
#define AppName "Ralysnd Ember"
#define AppExe "Ralysnd Ember.exe"
#define AppDir "Ralysnd Ember"
#ifndef AppVersion
  #define AppVersion "0.0.0"
#endif
#ifndef BuildNumber
  #define BuildNumber "0"
#endif
#ifndef SourceDir
  #error SourceDir must name the built app's folder
#endif
#ifndef OutputDir
  #define OutputDir "."
#endif
#ifndef OutputName
  #define OutputName "Ralysnd-Ember-Setup"
#endif

[Setup]
; The same id in every version, so a new one replaces the old; the app's
; own update finds this Setup's entry by it (core\internal\update).
AppId={{6F3A2C1E-9B4D-4E7A-8C21-5D0F7B9E4A63}
AppName={#AppName}
AppVersion={#AppVersion} (build {#BuildNumber})
AppVerName={#AppName} {#AppVersion} (build {#BuildNumber})
AppPublisher=Ralysnd
AppPublisherURL=https://github.com/Raalysnd/ralysnd-ember
AppSupportURL=https://github.com/Raalysnd/ralysnd-ember/issues
AppUpdatesURL=https://github.com/Raalysnd/ralysnd-ember/releases
VersionInfoVersion={#AppVersion}
DefaultDirName={autopf}\{#AppDir}
; The folder is asked on the first install only; an update goes where the
; installed version is. UsePreviousAppDir is NOT relied on for the
; 2049 per-user -> 2050 per-machine move: S2.8 step 1 discovers the
; old install explicitly in [Code].
DisableDirPage=auto
UsePreviousAppDir=no
DisableProgramGroupPage=yes
PrivilegesRequired=admin
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir={#OutputDir}
OutputBaseFilename={#OutputName}
; F3 (BUILD 2059 Phase 5 scan fix): the setup exe's own icon is the
; new shield, app_icon.ico beside this script (byte-identical to
; electron/assets/ember-icon-shield.ico and
; core/internal/desktop/appicon.ico — ONE icon everywhere). It was
; ..\runner\resources\app_icon.ico, the OLD icon (the dropped
; Flutter runner's icon; nothing in the build references it any
; more, and it is left untouched).
SetupIconFile=app_icon.ico
UninstallDisplayIcon={app}\{#AppExe}
UninstallDisplayName={#AppName} (build {#BuildNumber})
; BUILD 2102: require room for download + unpack + install.
ExtraDiskSpaceRequired=629145600
Compression=lzma2/fast
; BUILD 2099 (install speed): ultra64's 64 MB dictionary made
; decompression single-threaded-slow and memory-heavy on the
; owner's PC (install "takes very long"). BUILD 2101: fast +
; non-solid decompresses faster still for a larger download;
; owner prioritised install speed over download size.
SolidCompression=no
WizardStyle=modern dark hidebevels includetitlebar
; Fallback wizard art (Phase 5): the unique wizard front-end runs the
; stock Inno wizard only when WebView2 is missing. Dark, ember-on-black.
WizardBackColor=#050607
WizardBackImageFile=ember-wizard-back-2026-12-09.png
WizardBackImageOpacity=150
WizardImageFile=ember-wizard-banner-shield-164x314.png,ember-wizard-banner-shield-192x386.png,ember-wizard-banner-shield-246x459.png,ember-wizard-banner-shield-273x556.png,ember-wizard-banner-shield-328x604.png,ember-wizard-banner-shield-355x700.png,ember-wizard-banner-shield-410x797.png
WizardSmallImageFile=ember-wizard-small-shield-58.png
; A running copy is closed before its files are replaced.
CloseApplications=force
RestartApplications=no
ShowLanguageDialog=auto

[Languages]
Name: "en"; MessagesFile: "compiler:Default.isl"
Name: "fa"; MessagesFile: "languages\Farsi.isl"
Name: "ar"; MessagesFile: "compiler:Languages\Arabic.isl"
Name: "ru"; MessagesFile: "compiler:Languages\Russian.isl"
Name: "tr"; MessagesFile: "compiler:Languages\Turkish.isl"
Name: "az"; MessagesFile: "languages\Azerbaijan.isl"
Name: "id"; MessagesFile: "languages\Indonesian.isl"
Name: "es"; MessagesFile: "compiler:Languages\Spanish.isl"
Name: "fr"; MessagesFile: "compiler:Languages\French.isl"
Name: "hu"; MessagesFile: "compiler:Languages\Hungarian.isl"
Name: "pt"; MessagesFile: "compiler:Languages\BrazilianPortuguese.isl"
Name: "vi"; MessagesFile: "languages\Vietnamese.isl"
Name: "bn"; MessagesFile: "languages\Bengali.islu"

[CustomMessages]
; Uninstalling asks about the data, keeping it unless the user chooses
; otherwise.
DataQuestion=Keep your accounts and settings?
DataText=They stay in the user-data folder, so installing the app again brings them back. Ember data in ProgramData (logs and engine state) is kept too. Delete them only if you will not use Ralysnd Ember again: deleting also removes that ProgramData data. The Lantern folder in ProgramData is shared with the Lantern app itself, so it is kept either way.
DataKeep=Keep them (recommended)
DataDelete=Delete them
fa.DataQuestion=حساب‌ها و تنظیمات شما نگه داشته شوند؟
fa.DataText=در پوشه user-data می‌مانند و با نصب دوباره برنامه برمی‌گردند. داده‌های Ember در ProgramData (لاگ و وضعیت موتورها) هم نگه داشته می‌شوند. فقط اگر دیگر از Ralysnd Ember استفاده نمی‌کنید پاکشان کنید: پاک کردن، آن داده‌های ProgramData را هم حذف می‌کند. پوشه Lantern در ProgramData با خود اپ Lantern مشترک است و در هر حال نگه داشته می‌شود.
fa.DataKeep=نگه داشته شوند (پیشنهادی)
fa.DataDelete=پاک شوند
ar.DataQuestion=هل تريد الاحتفاظ بحساباتك وإعداداتك؟
ar.DataText=تبقى في مجلد user-data، فتعود عند تثبيت التطبيق مرة أخرى. وتبقى أيضًا بيانات Ember في ProgramData (السجلات وحالة المحركات). احذفها فقط إذا كنت لن تستخدم Ralysnd Ember مجددًا: فالحذف يزيل أيضًا بيانات ProgramData تلك. أما مجلد Lantern في ProgramData فهو مشترك مع تطبيق Lantern نفسه، لذا يبقى في كلتا الحالتين.
ar.DataKeep=احتفظ بها (موصى به)
ar.DataDelete=احذفها
ru.DataQuestion=Сохранить ваши аккаунты и настройки?
ru.DataText=Они останутся в папке user-data, и при повторной установке приложение их вернёт. Данные Ember в ProgramData (журналы и состояние движков) тоже сохраняются. Удаляйте их, только если больше не будете пользоваться Ralysnd Ember: удаление также уберёт эти данные ProgramData. Папка Lantern в ProgramData общая с самим приложением Lantern, поэтому она сохраняется в любом случае.
ru.DataKeep=Сохранить (рекомендуется)
ru.DataDelete=Удалить
tr.DataQuestion=Hesaplarınız ve ayarlarınız saklansın mı?
tr.DataText=user-data klasöründe kalırlar; uygulamayı yeniden kurduğunuzda geri gelirler. ProgramData içindeki Ember verileri (günlükler ve motor durumu) de saklanır. Yalnızca Ralysnd Ember'i bir daha kullanmayacaksanız silin: silmek, o ProgramData verilerini de kaldırır. ProgramData içindeki Lantern klasörü Lantern uygulamasının kendisiyle paylaşıldığı için her durumda saklanır.
tr.DataKeep=Sakla (önerilen)
tr.DataDelete=Sil
az.DataQuestion=Hesablarınız və ayarlarınız saxlanılsın?
az.DataText=Onlar user-data qovluğunda qalır və tətbiqi yenidən quraşdıranda geri qayıdır. ProgramData-dakı Ember məlumatları (jurnallar və mühərrik vəziyyəti) da saxlanılır. Yalnız Ralysnd Ember-dən bir daha istifadə etməyəcəksinizsə silin: silmək həmin ProgramData məlumatlarını da silir. ProgramData-dakı Lantern qovluğu Lantern tətbiqinin özü ilə paylaşılır, ona görə hər halda saxlanılır.
az.DataKeep=Saxla (tövsiyə olunur)
az.DataDelete=Sil
id.DataQuestion=Simpan akun dan pengaturan Anda?
id.DataText=Semuanya tetap di folder user-data, jadi akan kembali saat aplikasi dipasang lagi. Data Ember di ProgramData (log dan status mesin) juga disimpan. Hapus hanya jika Anda tidak akan memakai Ralysnd Ember lagi: menghapus juga menghilangkan data ProgramData tersebut. Folder Lantern di ProgramData dipakai bersama dengan aplikasi Lantern itu sendiri, jadi tetap disimpan dalam kedua pilihan.
id.DataKeep=Simpan (disarankan)
id.DataDelete=Hapus
es.DataQuestion=¿Conservar tus cuentas y ajustes?
es.DataText=Se quedan en la carpeta user-data, así que vuelven al instalar de nuevo la aplicación. Los datos de Ember en ProgramData (registros y estado de los motores) también se conservan. Bórralos solo si no vas a volver a usar Ralysnd Ember: al borrarlos también se eliminan esos datos de ProgramData. La carpeta Lantern en ProgramData se comparte con la propia aplicación Lantern, así que se conserva en ambos casos.
es.DataKeep=Conservarlos (recomendado)
es.DataDelete=Borrarlos
fr.DataQuestion=Conserver vos comptes et paramètres ?
fr.DataText=Ils restent dans le dossier user-data et reviennent si vous réinstallez l'application. Les données Ember dans ProgramData (journaux et état des moteurs) sont également conservées. Ne les supprimez que si vous n'utiliserez plus Ralysnd Ember : la suppression retire aussi ces données ProgramData. Le dossier Lantern dans ProgramData est partagé avec l'application Lantern elle-même, il est donc conservé dans les deux cas.
fr.DataKeep=Les conserver (recommandé)
fr.DataDelete=Les supprimer
hu.DataQuestion=Megtartja a fiókjait és a beállításait?
hu.DataText=A user-data mappában maradnak, így az alkalmazás újratelepítésekor visszatérnek. A ProgramData mappában lévő Ember-adatok (naplók és motorállapot) is megmaradnak. Csak akkor törölje őket, ha többé nem használja a Ralysnd Embert: a törlés ezeket a ProgramData-adatokat is eltávolítja. A ProgramData Lantern mappája közös magával a Lantern alkalmazással, ezért mindkét esetben megmarad.
hu.DataKeep=Megtartás (ajánlott)
hu.DataDelete=Törlés
pt.DataQuestion=Manter suas contas e configurações?
pt.DataText=Elas ficam na pasta user-data e voltam se você instalar o aplicativo novamente. Os dados do Ember em ProgramData (logs e estado dos motores) também são mantidos. Exclua-os apenas se não for mais usar o Ralysnd Ember: a exclusão também remove esses dados de ProgramData. A pasta Lantern em ProgramData é compartilhada com o próprio aplicativo Lantern, por isso é mantida em ambos os casos.
pt.DataKeep=Manter (recomendado)
pt.DataDelete=Apagar
vi.DataQuestion=Giữ lại tài khoản và cài đặt của bạn?
vi.DataText=Chúng vẫn nằm trong thư mục user-data, nên sẽ quay lại khi cài đặt lại ứng dụng. Dữ liệu Ember trong ProgramData (nhật ký và trạng thái engine) cũng được giữ lại. Chỉ xóa khi bạn sẽ không dùng Ralysnd Ember nữa: xóa cũng sẽ loại bỏ dữ liệu ProgramData đó. Thư mục Lantern trong ProgramData được dùng chung với chính ứng dụng Lantern, nên được giữ lại trong cả hai trường hợp.
vi.DataKeep=Giữ lại (khuyên dùng)
vi.DataDelete=Xóa
bn.DataQuestion=আপনার অ্যাকাউন্ট ও সেটিংস রেখে দেবেন?
bn.DataText=এগুলো user-data ফোল্ডারে থেকে যায়, তাই অ্যাপটি আবার ইনস্টল করলে ফিরে আসে। ProgramData-তে থাকা Ember ডেটা (লগ ও ইঞ্জিনের অবস্থা)ও রাখা হয়। শুধুমাত্র Ralysnd Ember আর ব্যবহার না করলেই মুছুন: মুছলে সেই ProgramData ডেটাও সরিয়ে দেওয়া হয়। ProgramData-র Lantern ফোল্ডারটি Lantern অ্যাপের সঙ্গেই ভাগ করা, তাই দুই ক্ষেত্রেই রাখা হয়।
bn.DataKeep=রেখে দিন (প্রস্তাবিত)
bn.DataDelete=মুছে ফেলুন

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

; Versions before 1.1.2 kept the core beside the app; it is in core\ now.
[InstallDelete]
Type: files; Name: "{app}\firefox-vpn-core.exe"

[Files]
; Never an existing data folder, if one was in the source.
Source: "{#SourceDir}\*"; DestDir: "{app}"; Excludes: "user-data,portable"; Flags: ignoreversion recursesubdirs createallsubdirs
; REPAIR 2091 (Medium 18): the static WFP disarm script,
; run by the uninstaller only when ember-killswitch.exe is
; missing from the tree. Path is relative to this .iss
; (repo scripts\).
; REPAIR 2091 CI smoke fix 2 (CI 50090088776): it ships as
; a NORMAL installed file, {app}\ember-wfp-disarm.ps1 —
; the previous dontcopy shape required the uninstaller to
; extract it at uninstall time, and Inno forbids that:
; the Smoke uninstall died with the runtime error 'Cannot
; call "ExtractTemporaryFile" function during Uninstall'
; the first time the helper state came back unknown. As
; an installed file Inno removes it on uninstall like any
; other. REPAIR 2091 round 2 (Low, elevated scripts)
; still holds: the uninstaller never runs it in place —
; it copies the installed file into its ACL-locked script
; folder and verifies the pinned SHA-256
; (WfpDisarmSha256Lf/Crlf below) before running it
; elevated, so a swapped installed copy never runs. If
; the installed copy is missing (deleted by hand) and the
; helper state is unknown, the uninstall aborts loudly
; (DisarmKillSwitchOrAbort) instead of skipping the
; disarm.
Source: "..\..\..\scripts\ember-wfp-disarm.ps1"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\{#AppName}"; Filename: "{app}\{#AppExe}"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExe}"; Tasks: desktopicon

[Run]
; The one bundled service is NOT installed from here (audit
; D1/D2): a [Run] entry cannot inspect exit codes, so a failed
; or declined service install used to complete "successfully"
; with no service at all. It is installed from [Code]
; (CurStepChanged at ssPostInstall), below. This [Run]
; section intentionally has NO entries.

[UninstallDelete]
; REPAIR 2094 (56e526f L3): the cleanup evidence log (and a
; failure report a clean run somehow left) are Ember's own
; files in {app} — delete them with the uninstall so a
; successful uninstall leaves neither behind; an abort
; before the deletion phase keeps both as evidence.
Type: files; Name: "{app}\uninstall-cleanup.log"
Type: files; Name: "{app}\uninstall-cleanup-failures.txt"

[Code]
var
  // BUILD 2050 (§2.8): the old per-user install's folder,
  // discovered at step 1. '' = no old per-user install found.
  OldInstallDir: String;
  // Set once RalysndEmberService is confirmed stopped (step 3):
  // an abort from here on must try to bring the still-registered
  // services back instead of leaving a dead app (2049 audit W7).
  StoppedBundledServices: Boolean;
  // Set once the service REGISTRATION is deleted (step 4) while
  // its binary still sits in the old tree: an abort before the
  // point of no return re-registers it from that binary.
  OldServiceDeleted: Boolean;
  // §2.8 step 6 is the named PointOfNoReturn: once the old tree
  // and the HKCU entry are gone, no abort may promise the old
  // install back — Setup rolls forward or fails loudly.
  PointOfNoReturn: Boolean;
  // Set in CurStepChanged at ssDone (successful install only);
  // its absence in DeinitializeSetup means Setup aborted.
  SetupCompletedOK: Boolean;
  // The uninstall keep/delete choice (2048 F-14): asked ONCE at
  // usUninstall — before the cleanup helper consumes it as its
  // --delete-data flag — and used again at usPostUninstall for
  // the user-data folder. Default (and silent) is Keep.
  DeleteAllData: Boolean;
  // REPAIR 2091 (rescan 2090 High 2): a FirefoxVPNTun service
  // that is NOT Ember's (a real Firefox VPN / arman client on
  // the same PC) must never be stopped, replaced or
  // uninstalled by Setup. Set in PrepareToInstall when the
  // ownership check says foreign; InstallTunService then
  // skips the TUN install loudly instead of hijacking it.
  ForeignTunService: Boolean;
  // Set only when Setup itself stopped an Ember-owned service
  // for file replacement: the abort paths restart exactly
  // those, never a foreign service Setup did not touch.
  TunServiceStoppedByUs: Boolean;
  EmberServiceStoppedByUs: Boolean;
  // REPAIR 2091 (Medium 18): helpers missing from the install
  // tree at uninstall time, named for the loud message/log —
  // a missing helper is never a silent skip.
  MissingHelpers: String;
  // REPAIR 2091 round 2 (Low, elevated scripts): the
  // ACL-locked folder every elevated PowerShell script and
  // every intermediate output file lives in (SecureDir
  // below). '' until created; SecureDirFailed caches a
  // creation/lock failure so polling callers fail closed
  // without respawning the lock attempt every second.
  SecureScriptDir: String;
  SecureDirFailed: Boolean;
  // REPAIR 2091 round 2 (Medium, TunService folder orphan +
  // Low, partial-install rollback): whether FirefoxVPNTun
  // was RUNNING before PrepareToInstall stopped it — the
  // state an abort / a failed service install must restore
  // (and the state a service that was stopped must stay in:
  // rollback never starts a service the user had stopped).
  TunServiceWasRunning: Boolean;
  // Ownership proof captured at the START of usUninstall,
  // before the app's --uninstall-cleanup runs: in the
  // default install the cleanup deletes the service
  // registration itself (its binary sits under {app}), so by
  // RemoveTunService time the registration — and with it
  // the registry ownership proof — is already gone, while
  // {app}\TunService still sits on disk. This capture is
  // what lets the folder removal stay ownership-proven.
  TunOwnershipBeforeCleanup: Integer;
  TunBinaryBeforeCleanup: String;
  // REPAIR 2091 round 2 (Low, partial-install rollback):
  // the pre-install snapshot of the TUN service's
  // registration + Parameters values, taken in
  // InstallTunService before the Go install verb runs. The
  // verb's own defer rolls back exe/dll/marker only; a
  // failure after it rewrote the service config (new
  // BinaryPathName, ClientDir/Owner/hash pins) or stopped
  // the service left that half-applied state behind.
  // RollbackTunInstall restores exactly this snapshot.
  SnapTaken: Boolean;
  SnapExisted: Boolean;
  SnapCanonicalFolderExisted: Boolean;
  SnapBinaryPath: String;
  SnapStartType: String;
  SnapErrorControl: String;
  SnapDisplayName: String;
  SnapDescription: String;
  SnapDescriptionExists: Boolean;
  SnapClientDir: String;
  SnapClientDirExists: Boolean;
  SnapOwner: String;
  SnapOwnerExists: Boolean;
  SnapUsers: String;
  SnapUsersExists: Boolean;
  SnapClientHashes: String;
  SnapClientHashesExists: Boolean;
  SnapFailureActions: AnsiString;
  SnapFailureActionsExists: Boolean;
  // REPAIR 2094 (rescan 63e08d4 L2): names of the
  // %TEMP%\ralysnd-ember-uninstall-cleanup-* folders that
  // already existed BEFORE this uninstall launched its
  // cleanup child (SnapshotCleanupTempProfiles, taken in
  // RunUninstallCleanup before Exec). The post-Exec sweep
  // may delete a folder that appeared during this run once
  // its marker pid is dead (this run's own stranded
  // profile), but a PRE-EXISTING folder is age-gated: a
  // young one may be a concurrent uninstall's live profile
  // or a foreign same-named folder, and elevated DelTree
  // must never take it on name alone.
  CleanupTempProfilesBefore: TArrayOfString;
  CleanupTempSnapshotTaken: Boolean;

const
  RunKey = 'Software\Microsoft\Windows\CurrentVersion\Run';
  InternetKey = 'Software\Microsoft\Windows\CurrentVersion\Internet Settings';
  // Where an uninstall that kept the data notes the folder it
  // is in (§2.8 step 1's fallback locator for the next install).
  KeptKey = 'Software\{#AppName}';
  KeptValue = 'KeptDataIn';
  // The 2049 per-user uninstall registration for this same
  // AppId (§2.8 step 1's primary locator).
  OldUninstallKey = 'Software\Microsoft\Windows\CurrentVersion\Uninstall\{6F3A2C1E-9B4D-4E7A-8C21-5D0F7B9E4A63}_is1';
  EmberServiceName = 'RalysndEmberService';
  TunServiceName = 'FirefoxVPNTun';
  // BUILD 2061 (W-UNINSTALL): the app exe's image name, for
  // the uninstall-time process stop (StopRunningApp below).
  AppExeName = '{#AppExe}';
  // BUILD 2061 (GATE, B1): the Mozilla core's image name — the
  // core is spawned DETACHED by the arman driver (it bypasses
  // the proc-manager job object) and its stop() is cooperative
  // only, so the app stop must kill it explicitly or a live
  // Mozilla tunnel can survive the uninstall.
  CoreExeName = 'firefox-vpn-core.exe';
  // REPAIR 2091 (High 2): where the TUN service records the
  // app folder it was installed from (core/internal/tunservice
  // recordClientDir: HKLM ...\FirefoxVPNTun\Parameters\ClientDir
  // = the installing exe's folder, {app}\core for Ember). This
  // — not the service name, not the Program Files\Firefox VPN
  // folder both clients share — is the ownership proof.
  TunParamsKey = 'SYSTEM\CurrentControlSet\Services\FirefoxVPNTun\Parameters';
  // The service's own registry key (Description and
  // FailureActions live here, beside the Parameters subkey)
  // — snapshot/restored by the partial-install rollback.
  TunServiceKey = 'SYSTEM\CurrentControlSet\Services\FirefoxVPNTun';
  // REPAIR 2091 round 2 (Low, elevated scripts): pinned
  // SHA-256 of scripts\ember-wfp-disarm.ps1, verified on
  // the ACL-locked copy before it runs elevated. Two pins
  // because the checkout ISCC installed it from may carry LF
  // or CRLF line endings (no eol pin for .ps1 in
  // .gitattributes); either exact byte shape is the
  // script, anything else is a swap and refuses.
  // scripts\build-windows.ps1 recomputes both from the
  // script and fails the build if they drift from these.
  WfpDisarmSha256Lf = '829933c564984ee231a620fd1ef089fc95ec636e13f0b32e25596d35131b3b47';
  WfpDisarmSha256Crlf = 'a8f58e6520b2f645f58c7d7382b46bf24faf2c408ce53dc4abb832ef2c9d0518';
  // REPAIR 2091 (Medium 16): the sysproxy helper's backup of
  // the user's pre-Ember proxy setting (core/internal/desktop
  // backupKey) and the bypass list Ember writes with its own
  // setting (systemProxyBypass there — keep in sync).
  ProxyBackupKey = 'Software\FirefoxVPN\PreviousProxy';
  EmberProxyBypass = 'localhost;127.*;10.*;172.16.*;172.17.*;172.18.*;172.19.*;172.20.*;172.21.*;172.22.*;172.23.*;172.24.*;172.25.*;172.26.*;172.27.*;172.28.*;172.29.*;172.30.*;172.31.*;192.168.*;<local>';
  // REPAIR 2091 (Medium 18): the legacy OpenVPN TAP adapter
  // (uninstall-cleanup OVPN_ADAPTER_NAME) and the kill
  // switch's fixed WFP provider/sublayer GUIDs
  // (core/internal/wfp killSwitchProviderKey /
  // killSwitchSublayerKey — keep in sync).
  OvpnAdapterName = 'Ralysnd Ember OpenVPN';
  KillSwitchProviderGuid = '{39d4a7b2-6c1e-4f8a-9b27-51d0843ec619}';
  KillSwitchSublayerGuid = '{51be08d4-93a7-42c5-8f6d-2ab97014e53c}';

// NormalizeWinPath folds a Windows path to one lexical
// spelling for ownership compares (REPAIR 2092, rescan 2091
// lane D Low 9): forward slashes become backslashes, empty
// and '.' segments drop, '..' pops the previous segment
// (never above a drive/UNC anchor), and the trailing
// backslash drops except on a drive root. The old prefix
// compares had no '..' collapse, so a binary spelled
// {app}\..\Firefox VPN\firefox-vpn-tun.exe read as
// Ember-owned. Junctions/reparse points and 8.3 short
// names still cannot be canonicalised in Inno Pascal
// (2053 adversarial review W5) — the shape guards around
// the callers bound that residue.
function NormalizeWinPath(Path: String): String;
var
  S, Seg, Anchor: String;
  Parts: TArrayOfString;
  I, P: Integer;
begin
  S := Trim(Path);
  StringChangeEx(S, '/', '\', True);
  Anchor := '';
  if Copy(S, 1, 2) = '\\' then
  begin
    // UNC: \\server\share is the anchor, '..' never pops it.
    S := Copy(S, 3, Length(S));
    P := Pos('\', S);
    if P > 0 then
    begin
      Anchor := '\\' + Copy(S, 1, P - 1);
      S := Copy(S, P + 1, Length(S));
      P := Pos('\', S);
      if P > 0 then
      begin
        Anchor := Anchor + '\' + Copy(S, 1, P - 1);
        S := Copy(S, P + 1, Length(S));
      end
      else
      begin
        Anchor := Anchor + '\' + S;
        S := '';
      end;
    end
    else
    begin
      Anchor := '\\' + S;
      S := '';
    end;
  end
  else if (Length(S) >= 2) and (S[2] = ':') then
  begin
    Anchor := Copy(S, 1, 2);
    S := Copy(S, 3, Length(S));
  end;
  SetArrayLength(Parts, 0);
  while S <> '' do
  begin
    P := Pos('\', S);
    if P = 0 then
    begin
      Seg := S;
      S := '';
    end
    else
    begin
      Seg := Copy(S, 1, P - 1);
      S := Copy(S, P + 1, Length(S));
    end;
    if (Seg = '') or (Seg = '.') then
      Continue;
    if Seg = '..' then
    begin
      if (GetArrayLength(Parts) > 0) and
         (Parts[GetArrayLength(Parts) - 1] <> '..') then
        SetArrayLength(Parts, GetArrayLength(Parts) - 1)
      else if Anchor = '' then
      begin
        // A relative path keeps its leading '..' — it names
        // a place above the (unknown) base, never the base.
        SetArrayLength(Parts, GetArrayLength(Parts) + 1);
        Parts[GetArrayLength(Parts) - 1] := '..';
      end;
      Continue;
    end;
    SetArrayLength(Parts, GetArrayLength(Parts) + 1);
    Parts[GetArrayLength(Parts) - 1] := Seg;
  end;
  Result := Anchor;
  for I := 0 to GetArrayLength(Parts) - 1 do
  begin
    if (Result <> '') and (Copy(Result, Length(Result), 1) <> '\') then
      Result := Result + '\';
    Result := Result + Parts[I];
  end;
  if (Length(Anchor) = 2) and (Anchor[2] = ':') and
     (GetArrayLength(Parts) = 0) then
    Result := Anchor + '\';
end;

// SameDir tells whether two folder spellings name one folder
// (normalized, case-insensitive; see NormalizeWinPath for
// the junction/8.3 limitation).
function SameDir(A, B: String): Boolean;
begin
  Result := Lowercase(NormalizeWinPath(A)) =
    Lowercase(NormalizeWinPath(B));
end;

// PathUnderDir tells whether Path is Dir itself or sits
// below it, on normalized spellings (REPAIR 2092 Low 9 —
// the '..' collapse in NormalizeWinPath is what stops
// {app}\..\Firefox VPN\... reading as Ember-owned).
function PathUnderDir(Path, Dir: String): Boolean;
var
  P, D: String;
begin
  P := Lowercase(NormalizeWinPath(Path));
  D := Lowercase(NormalizeWinPath(Dir));
  Result := (D <> '') and ((P = D) or
    (Copy(P, 1, Length(D) + 1) = D + '\'));
end;

// --- REPAIR 2091 round 2 (Low): elevated scripts never run
// from {tmp} ------------------------------------------------
// The uninstaller's PowerShell scripts (owned-PID
// enumeration, legacy adapter removal, static WFP disarm)
// run ELEVATED, and their output files select taskkill
// targets — yet they used to live directly in {tmp} under
// predictable names, the owned-PID script was even REUSED
// when a file of that name already sat there, and the
// outputs were read back from the same folder. {tmp}'s ACL
// is whatever the temp folder inherits; a pre-planted or
// swapped script/output there would run (or pick PIDs)
// with admin rights. Every script and intermediate file
// now lives in ONE folder created for this run:
//   * a unique name under Program Files\Ralysnd Ember
//     (GenerateUniqueName) — NOT under {tmp}: a same-user
//     process can write the Temp parent and rename/delete
//     a folder inside it between write and exec, while
//     Program Files itself is admin-writable only, so the
//     folder cannot be swapped out from under the
//     elevated run. Created EXCLUSIVELY — CreateDir fails
//     on a pre-planted folder, and the next unique name
//     is tried instead of reusing anything;
//   * locked with icacls before anything is written into
//     it: inheritance removed, full access for SYSTEM and
//     Administrators only (inheritable to the files
//     inside). Setup/the uninstaller and every child they
//     spawn run elevated as an administrator, so nothing
//     else needs access — and no non-admin process can
//     plant, swap or read a script or an output file.
// '' = the folder could not be created/locked: every
// caller fails closed (enumeration unknown, disarm
// aborts, adapter check skipped loudly) rather than
// falling back to {tmp}. The folder is deleted in
// DeinitializeSetup/DeinitializeUninstall.
function SecureDir: String;
var
  Candidate: String;
  ResultCode, Tries: Integer;
begin
  Result := SecureScriptDir;
  if (Result <> '') or SecureDirFailed then
    Exit;
  if not ForceDirectories(ExpandConstant('{autopf}\{#AppDir}')) then
  begin
    Log('SecureDir: could not create the Program Files\Ralysnd Ember parent — elevated scripts will fail closed instead of running from {tmp}');
    SecureDirFailed := True;
    Result := '';
    Exit;
  end;
  for Tries := 0 to 7 do
  begin
    Candidate := GenerateUniqueName(ExpandConstant('{autopf}\{#AppDir}'), '.tmp');
    if not CreateDir(Candidate) then
      Continue;
    ResultCode := -1;
    if Exec(ExpandConstant('{sys}\icacls.exe'),
      '"' + Candidate + '" /inheritance:r /grant:r *S-1-5-18:(OI)(CI)F *S-1-5-32-544:(OI)(CI)F',
      '', SW_HIDE, ewWaitUntilTerminated, ResultCode) and (ResultCode = 0) then
    begin
      SecureScriptDir := Candidate;
      Result := Candidate;
      Log('SecureDir: elevated scripts and outputs live in the ACL-locked folder ' + Candidate + ' (SYSTEM + Administrators only), never directly in {tmp}');
      Exit;
    end;
    Log('SecureDir: could not ACL-lock ' + Candidate + ' (icacls exit ' + IntToStr(ResultCode) + ') — elevated scripts will fail closed instead of running from {tmp}');
    RemoveDir(Candidate);
    SecureDirFailed := True;
    Result := '';
    Exit;
  end;
  Log('SecureDir: no unique folder could be created under Program Files\Ralysnd Ember — elevated scripts will fail closed instead of running from {tmp}');
  SecureDirFailed := True;
  Result := '';
end;

// SecureFilePath names one file inside SecureDir, or ''
// when there is no locked folder (callers fail closed).
function SecureFilePath(Name: String): String;
var
  Dir: String;
begin
  Dir := SecureDir;
  if Dir = '' then
    Result := ''
  else
    Result := AddBackslash(Dir) + Name;
end;

// LogSurvivingSecureTree names every entry still inside
// a script folder RemoveSecureTree could not delete (CI
// smoke fix 4, CI 50104747581: the uninstall leaves-
// behind assert still found the folder after fix 3's
// retries, and the log named only the folder — not
// WHAT inside it was locked). An empty/unreadable folder
// is named as such: that shape means the folder itself
// is locked/ACL-stranded, while a named surviving file
// points at whatever still holds that file. Depth-
// capped; the folder's real contents are flat scripts
// and outputs.
procedure LogSurvivingSecureTree(Dir: String; Depth: Integer);
var
  FindRec: TFindRec;
  Sub: String;
  Any: Boolean;
begin
  if Depth > 4 then
  begin
    Log('RemoveSecureTree:   ' + Dir + ' ... (contents listing depth-capped)');
    Exit;
  end;
  Any := False;
  if FindFirst(AddBackslash(Dir) + '*', FindRec) then
  begin
    try
      repeat
        if (FindRec.Name <> '.') and (FindRec.Name <> '..') then
        begin
          Any := True;
          Sub := AddBackslash(Dir) + FindRec.Name;
          if (FindRec.Attributes and FILE_ATTRIBUTE_DIRECTORY) <> 0 then
          begin
            Log('RemoveSecureTree:   surviving directory ' + Sub);
            LogSurvivingSecureTree(Sub, Depth + 1);
          end
          else
            Log('RemoveSecureTree:   surviving file ' + Sub);
        end;
      until not FindNext(FindRec);
    finally
      FindClose(FindRec);
    end;
  end;
  if not Any then
    Log('RemoveSecureTree:   ' + Dir + ' is EMPTY (or unreadable) — the folder itself is locked/ACL-stranded, no file inside it');
end;

// RemoveSecureTree deletes one ACL-locked script folder
// and PROVES it gone (DirExists), retrying while a
// just-exited PowerShell/cmd child or an antivirus scan
// of the just-written .ps1/output files still holds a
// handle — the same retry shape RemoveKnownTunFiles
// uses for the just-stopped TUN service's exe. CI smoke
// fix 3 (CI 50096102899): the old cleanup was ONE
// unchecked DelTree whose result was discarded — no
// retry, no verification, no log — so a single
// transient lock (or a folder left by the install
// phase, which nothing ever swept) survived the
// uninstall silently and only the smoke's leaves-behind
// assert named it. The ACL itself is not the blocker:
// SYSTEM + Administrators full does not stop the
// elevated Setup/uninstaller deleting (the same run
// deletes Program Files files and services), and it is
// never widened here — the icacls fallback re-asserts
// owner + grant for those same two principals only,
// at deletion time, after every script has finished,
// so a drifted owner/DACL cannot strand the folder and
// no third principal ever gains access during use.
function RemoveSecureTree(Dir: String): Boolean;
var
  Tries, ResultCode: Integer;
begin
  Result := not DirExists(Dir);
  if Result then
    Exit;
  for Tries := 0 to 19 do
  begin
    DelTree(Dir, True, True, True);
    if not DirExists(Dir) then
    begin
      Result := True;
      Exit;
    end;
    if Tries < 19 then
      Sleep(500);
  end;
  Log('RemoveSecureTree: ' + Dir + ' survived 20 DelTree attempts (locked file?) — re-asserting SYSTEM + Administrators ownership/grant for deletion, no other principal');
  ResultCode := -1;
  Exec(ExpandConstant('{sys}\icacls.exe'),
    '"' + Dir + '" /setowner *S-1-5-32-544 /T /C /Q',
    '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  ResultCode := -1;
  Exec(ExpandConstant('{sys}\icacls.exe'),
    '"' + Dir + '" /grant:r *S-1-5-18:(OI)(CI)F *S-1-5-32-544:(OI)(CI)F /T /C /Q',
    '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  for Tries := 0 to 9 do
  begin
    DelTree(Dir, True, True, True);
    if not DirExists(Dir) then
    begin
      Result := True;
      Exit;
    end;
    if Tries < 9 then
      Sleep(500);
  end;
  ResultCode := -1;
  Exec(ExpandConstant('{cmd}'), '/C rmdir /S /Q "' + Dir + '"',
    '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  Result := not DirExists(Dir);
  if not Result then
  begin
    Log('RemoveSecureTree: ' + Dir + ' STILL EXISTS after DelTree retries, icacls re-assert and rmdir (exit ' + IntToStr(ResultCode) + ') — an ACL-locked script folder is being left behind, named here instead of silently');
    // CI fix 4: name WHAT survived inside it, not just
    // the folder — a surviving file vs an empty folder
    // are different failures (locked file vs stranded
    // folder ACL) and the next diagnosis needs the one
    // that actually happened.
    LogSurvivingSecureTree(Dir, 0);
  end;
end;

// SweepStaleSecureDirs removes is-*.tmp script folders
// an earlier Setup/uninstall run left in the Program
// Files\Ralysnd Ember parent (a crash, or the install
// phase's folder surviving its own DeinitializeSetup —
// CI 50096102899's leftover was only ever checked after
// the uninstall, so either phase could have left it).
// Only GenerateUniqueName's own is-*.tmp shape in
// Ember's own parent is touched, never this run's live
// folder; names are collected before any deletion so
// the enumeration is never mutated under FindNext.
procedure SweepStaleSecureDirs;
var
  Parent: String;
  FindRec: TFindRec;
  Stale: TArrayOfString;
  I: Integer;
begin
  Parent := ExpandConstant('{autopf}\{#AppDir}');
  SetArrayLength(Stale, 0);
  if FindFirst(AddBackslash(Parent) + 'is-*.tmp', FindRec) then
  begin
    try
      repeat
        if ((FindRec.Attributes and FILE_ATTRIBUTE_DIRECTORY) <> 0) and
           (FindRec.Name <> '.') and (FindRec.Name <> '..') and
           not SameDir(AddBackslash(Parent) + FindRec.Name, SecureScriptDir) then
        begin
          SetArrayLength(Stale, GetArrayLength(Stale) + 1);
          Stale[GetArrayLength(Stale) - 1] := AddBackslash(Parent) + FindRec.Name;
        end;
      until not FindNext(FindRec);
    finally
      FindClose(FindRec);
    end;
  end;
  for I := 0 to GetArrayLength(Stale) - 1 do
  begin
    Log('CleanupSecureDir: sweeping stale ACL-locked script folder ' + Stale[I] + ' left by an earlier Setup/uninstall run');
    RemoveSecureTree(Stale[I]);
  end;
end;

// CleanupSecureDir removes the locked folder and
// everything in it (scripts, outputs, snapshots) with
// RemoveSecureTree's verified retry, sweeps any stale
// is-*.tmp folder an earlier run left in the same
// parent, then removes the Program Files\Ralysnd Ember
// parent when it is now empty (RemoveDir only succeeds
// empty — the default {app} with its files/user-data is
// never touched). Called from
// DeinitializeSetup/DeinitializeUninstall, so install
// abort and uninstall both end with no script folder
// left behind; a crash leaves the ACL-locked folder
// for the next run's sweep above, never a runnable
// {tmp} script.
procedure CleanupSecureDir;
begin
  if SecureScriptDir <> '' then
  begin
    RemoveSecureTree(SecureScriptDir);
    SecureScriptDir := '';
  end;
  SweepStaleSecureDirs;
  RemoveDir(ExpandConstant('{autopf}\{#AppDir}'));
end;

// --- §2.8 step 1: discover the old per-user install ----------
// Primary: the HKCU uninstall registration 2049 wrote for this
// AppId (its InstallLocation). Fallback: the KeptDataIn note a
// keep-uninstall left. UsePreviousAppDir is NOT relied on —
// its behaviour across a per-user/HKCU -> per-machine/HKLM
// move is exactly what must not be left to Inno defaults.
//
// REPAIR 2092 (rescan 2091 lane D High 1): both locators are
// HKCU values — writable by any same-user process — and the
// folder they name is later DelTree'd ELEVATED at step 6 and
// used as an ownership root. DirExists alone trusted a
// planted/stale value pointing at the user profile or
// Documents. A candidate is now accepted only when the tree
// itself looks like Ember (LooksLikeEmberInstall) and is
// never a system/profile root, a drive root, or an ancestor
// of {app}. A rejected candidate is logged and ignored —
// the install proceeds fresh, nothing foreign is deleted,
// and the account-store rescue (step 5b) still runs under
// its own shape guard.

// IsForbiddenInstallRoot: roots an old-install candidate
// must never be, whatever shape it claims — deleting or
// trusting one of these as "the old Ember tree" is the
// High-1 shape. Equality only: a real Ember folder BELOW
// one of these (Programs\Ralysnd Ember under LOCALAPPDATA)
// is the legitimate per-user shape.
function IsForbiddenInstallRoot(Dir: String): Boolean;
var
  N: String;
begin
  N := Lowercase(NormalizeWinPath(Dir));
  Result := (N = '') or
    ((Length(N) = 3) and (N[2] = ':') and (N[3] = '\')) or
    SameDir(Dir, ExpandConstant('{win}')) or
    SameDir(Dir, ExpandConstant('{sys}')) or
    SameDir(Dir, ExpandConstant('{autopf}')) or
    SameDir(Dir, ExpandConstant('{autopf32}')) or
    SameDir(Dir, ExpandConstant('{commonappdata}')) or
    SameDir(Dir, ExpandConstant('{localappdata}')) or
    SameDir(Dir, ExpandConstant('{userappdata}')) or
    SameDir(Dir, GetEnv('USERPROFILE')) or
    SameDir(Dir, GetEnv('PUBLIC')) or
    SameDir(Dir, GetEnv('ProgramData')) or
    // An ancestor of the destination would take {app} with
    // it at step 6; {app} itself is the same-dir reinstall,
    // handled by the caller.
    (PathUnderDir(ExpandConstant('{app}'), Dir) and
     not SameDir(Dir, ExpandConstant('{app}')));
end;

// LooksLikeEmberInstall proves a candidate tree is Ember's
// own shape before Setup migrates from it, deletes it, or
// trusts it as an ownership root:
//   * a live install: the app exe beside a user-data folder;
//   * a keep-uninstall remnant (exe already deleted): a
//     user-data folder carrying Ember's state file, in a
//     folder named Ralysnd Ember or still carrying the
//     uninstaller data file. A custom-named remnant with
//     neither is refused (logged) — step 5b still rescues
//     its account store, and nothing is deleted on a guess.
function LooksLikeEmberInstall(Dir: String): Boolean;
var
  Base: String;
begin
  Result := False;
  if (Dir = '') or IsForbiddenInstallRoot(Dir) or not DirExists(Dir) then
    Exit;
  if not DirExists(AddBackslash(Dir) + 'user-data') then
    Exit;
  if FileExists(AddBackslash(Dir) + AppExeName) then
  begin
    Result := True;
    Exit;
  end;
  Base := Lowercase(ExtractFileName(NormalizeWinPath(Dir)));
  Result := FileExists(AddBackslash(Dir) +
      'user-data\ember-state.json') and
    ((Base = Lowercase('{#AppDir}')) or
     FileExists(AddBackslash(Dir) + 'unins000.dat'));
end;

procedure DiscoverOldInstall;
var
  Loc: String;
begin
  OldInstallDir := '';
  if RegQueryStringValue(HKCU, OldUninstallKey, 'InstallLocation', Loc) and
     (Loc <> '') then
  begin
    if LooksLikeEmberInstall(Loc) then
      OldInstallDir := NormalizeWinPath(Loc)
    else
      Log('DiscoverOldInstall: HKCU InstallLocation "' + Loc + '" does not look like a Ralysnd Ember install (no app exe / user-data shape, or a forbidden root) — ignored, never deleted or trusted as an ownership root');
  end;
  if OldInstallDir = '' then
  begin
    if RegQueryStringValue(HKCU, KeptKey, KeptValue, Loc) and
       (Loc <> '') then
    begin
      if LooksLikeEmberInstall(Loc) then
        OldInstallDir := NormalizeWinPath(Loc)
      else
        Log('DiscoverOldInstall: HKCU KeptDataIn "' + Loc + '" does not look like a Ralysnd Ember install — ignored, never deleted or trusted as an ownership root');
    end;
  end;
  // An "old" folder that IS the new one (a same-dir reinstall)
  // needs no migration and must never be removed at step 6.
  if (OldInstallDir <> '') and SameDir(OldInstallDir, ExpandConstant('{app}')) then
    OldInstallDir := '';
end;

// --- Service stop-prove (2049 StopServiceAndWait shape) ------
// ServiceStoppedOrAbsent tells whether sc.exe agrees the
// service is STOPPED, or does not exist at all (sc query exit
// code 1060 = no such service — nothing to wait for then).
function ServiceStoppedOrAbsent(Name: String): Boolean;
var
  ResultCode: Integer;
begin
  Result := False;
  if Exec(ExpandConstant('{sys}\sc.exe'), 'query "' + Name + '"', '',
     SW_HIDE, ewWaitUntilTerminated, ResultCode) and (ResultCode = 1060) then
  begin
    Result := True;
    Exit;
  end;
  // find exits 0 only when the query output says STOPPED.
  if Exec(ExpandConstant('{cmd}'), '/C sc.exe query "' + Name + '" | find "STOPPED" >nul 2>&1', '',
     SW_HIDE, ewWaitUntilTerminated, ResultCode) then
    Result := (ResultCode = 0);
end;

// ServiceRunning tells whether sc.exe agrees the service is
// RUNNING right now (False when stopped, absent or
// unreadable). PrepareToInstall records it before stopping
// FirefoxVPNTun so an abort / failed install restores the
// exact prior state — and never starts a service that was
// stopped.
function ServiceRunning(Name: String): Boolean;
var
  ResultCode: Integer;
begin
  Result := Exec(ExpandConstant('{cmd}'), '/C sc.exe query "' + Name + '" | find "RUNNING" >nul 2>&1', '',
    SW_HIDE, ewWaitUntilTerminated, ResultCode) and (ResultCode = 0);
end;

// StopServiceAndWait asks one service to stop, then polls the
// SCM (500 ms, 30 s budget — the 2049 shape) until it is
// stopped or gone. False = still not stopped; the caller must
// not proceed over its locked files or its live children.
function StopServiceAndWait(Name: String): Boolean;
var
  ResultCode: Integer;
  Tries: Integer;
begin
  Result := ServiceStoppedOrAbsent(Name);
  if Result then
    Exit;
  Exec(ExpandConstant('{sys}\sc.exe'), 'stop "' + Name + '"', '',
    SW_HIDE, ewWaitUntilTerminated, ResultCode);
  for Tries := 0 to 59 do
  begin
    Sleep(500);
    if ServiceStoppedOrAbsent(Name) then
    begin
      Result := True;
      Exit;
    end;
  end;
  Result := False;
end;

// ServiceAbsent tells whether the SCM has no such service.
function ServiceAbsent(Name: String): Boolean;
var
  ResultCode: Integer;
begin
  Result := Exec(ExpandConstant('{sys}\sc.exe'), 'query "' + Name + '"', '',
    SW_HIDE, ewWaitUntilTerminated, ResultCode) and (ResultCode = 1060);
end;

// --- §2.8 step 4: delete the service registration only -------
// The binary stays in the old tree until step 6 — that is what
// keeps an abort here honourable (ReRegisterOldService below).
function DeleteServiceRegistration(Name: String): Boolean;
var
  ResultCode: Integer;
  Tries: Integer;
begin
  Result := ServiceAbsent(Name);
  if Result then
    Exit;
  Exec(ExpandConstant('{sys}\sc.exe'), 'delete "' + Name + '"', '',
    SW_HIDE, ewWaitUntilTerminated, ResultCode);
  for Tries := 0 to 59 do
  begin
    Sleep(500);
    if ServiceAbsent(Name) then
    begin
      Result := True;
      Exit;
    end;
  end;
  Result := False;
end;

// --- §2.8 step 4b (BUILD 2059 Phase 4, P2/P3): sweep orphaned
// AmneziaWG tunnel services -------------------------------------
// The 2059 engine cut deleted the only driver that ever created
// AmneziaWGTunnel$* services (wg-manager.js), so an EMBER-OWNED
// such service found at upgrade time is residue from a pre-2059
// install — a RUNNING one is the DEV-10 survivor behind
// problems P1/P3, and a STOPPED one with an AUTO_START start
// type would resurrect at the next boot. Ownership is proven
// per service with `sc qc` (F1 fix, BUILD 2059 Phase 4 scan):
// the binary path must sit under the OLD install dir
// (OldInstallDir, step 1 — where a pre-2059 tunnel points) or
// under {app} (a same-dir reinstall). A tunnel whose binary
// sits anywhere else belongs to a FOREIGN AmneziaWG client
// and is left strictly alone — killing it mid-upgrade would
// drop the user's live tunnel. A tunnel whose config cannot
// be read is likewise left alone (fail closed). Stop-prove +
// delete every EMBER-OWNED one found, and log each; a service
// that will not stop or delete aborts Setup loudly (the old
// install stays intact) rather than leaving a live tunnel
// behind. The uninstall-time sweep
// (RunUninstallCleanup, the app exe's --uninstall-cleanup duty 1)
// covers the uninstall path; this covers the upgrade path.
// Only lines carrying 'SERVICE_NAME:' are read — the findstr
// output can also carry DISPLAY_NAME lines naming the same
// tunnels, which are not service names.
// A tunnel list that cannot be read aborts Setup loudly (F6
// fix): assuming "no tunnels" over an unreadable list would
// silently leave a live orphan behind.
// ServiceQcField returns one `sc qc` field's value (the
// text after the field's ':' separator, trimmed), or ''
// when `sc qc` fails or the field is absent. The qc output
// lands in the ACL-locked SecureDir (round 2 Low): it
// proves service ownership, so a planted output file in
// {tmp} must never be able to forge that proof. No locked
// folder = '' = unreadable = fail closed at every caller.
function ServiceQcField(Name, Field: String): String;
var
  ResultCode: Integer;
  QcFile: String;
  Lines: TArrayOfString;
  I, P: Integer;
begin
  Result := '';
  QcFile := SecureFilePath('ember-sc-qc.txt');
  if QcFile = '' then
    Exit;
  DeleteFile(QcFile);
  if not Exec(ExpandConstant('{cmd}'), '/C sc.exe qc "' + Name + '" > "' + QcFile + '"',
    '', SW_HIDE, ewWaitUntilTerminated, ResultCode) then
    Exit;
  if not LoadStringsFromFile(QcFile, Lines) then
    Exit;
  for I := 0 to GetArrayLength(Lines) - 1 do
  begin
    if Pos(Field, Lines[I]) = 0 then
      Continue;
    // The first ':' is the separator after the field name
    // (a drive-letter colon inside a path comes later).
    P := Pos(':', Lines[I]);
    if P = 0 then
      Exit;
    Result := Trim(Copy(Lines[I], P + 1, Length(Lines[I])));
    Exit;
  end;
end;

// ServiceBinaryPath returns the BINARY_PATH_NAME of a service
// (quotes and trailing arguments stripped), or '' when `sc qc`
// fails or the output carries no path. An unquoted path with
// spaces ends at its first '.exe' (the Go parseServiceBinaryPath
// rule) — splitting at the first space read Ember's own
// 'C:\Program Files\...' binary as 'C:\Program'.
function ServiceBinaryPath(Name: String): String;
var
  Q: Integer;
  Val: String;
begin
  Result := '';
  Val := Trim(ServiceQcField(Name, 'BINARY_PATH_NAME'));
  if Val = '' then
    Exit;
  if Copy(Val, 1, 1) = '"' then
  begin
    Q := Pos('"', Copy(Val, 2, Length(Val)));
    if Q = 0 then
      Exit;
    Result := Copy(Val, 2, Q - 1);
  end
  else
  begin
    Q := Pos('.exe', Lowercase(Val));
    if Q > 0 then
      Result := Copy(Val, 1, Q + 3)
    else
    begin
      Q := Pos(' ', Val);
      if Q = 0 then
        Result := Val
      else
        Result := Copy(Val, 1, Q - 1);
    end;
  end;
end;

// IsEmberOwnedTunnel proves, via `sc qc`, that a tunnel
// service's binary sits under an Ember install root — the OLD
// dir (where a pre-2059 tunnel points at upgrade time) or
// {app} (a same-dir reinstall). False on every doubt (no path,
// unreadable config): fail closed, leave it alone.
function IsEmberOwnedTunnel(Name: String): Boolean;
var
  Bin: String;
begin
  Result := False;
  Bin := ServiceBinaryPath(Name);
  if Bin = '' then
  begin
    Log('SweepAmneziaWGTunnels: ' + Name + ' has no readable binary path — left alone (fail closed)');
    Exit;
  end;
  if (OldInstallDir <> '') and PathUnderDir(Bin, OldInstallDir) then
  begin
    Result := True;
    Exit;
  end;
  if PathUnderDir(Bin, ExpandConstant('{app}')) then
    Result := True;
end;

// --- REPAIR 2091 (rescan 2090 High 2): TUN service ownership -
// Ember's TUN service and a real Firefox VPN / arman client's
// share the service name (FirefoxVPNTun) AND the legacy
// folder (Program Files\Firefox VPN) — the Go install verb
// stops whatever service exists, replaces its exe, and the
// uninstall verb deletes the service and the folder.
// Running either against a foreign service destroys the
// other client's TUN. Ownership is therefore proven before
// Setup stops, replaces or uninstalls anything, and every
// proof is BOUND TO THE LIVE BINARY (REPAIR 2092, rescan
// 2091 lane D Medium 2 — the Go classifyService rule in
// core/internal/tunservice/ownership.go, which Inno had
// diverged from):
//   * the binary itself (firefox-vpn-tun.exe) sits under an
//     Ember root ({app}, the validated old install, the
//     validated previous per-machine install, or Ember's
//     Program Files root — the canonical TunService home);
//   * or the binary sits in the LEGACY folder AND a proof
//     tied to that folder/binary survives: the marker IN
//     the legacy folder, or a recorded ClientDir under an
//     Ember root — AND, REPAIR 2093 (rescan 2092 M1, the
//     Go ownership.go BinaryBound rule Inno had diverged
//     from), the LIVE legacy binary itself carries Ember's
//     branding (TunBinaryBranded below). Marker/ClientDir
//     alone are stale-able: Ember-first-then-real-Firefox-
//     VPN leaves the marker in the legacy folder and the
//     Ember ClientDir in the registry beside the foreign
//     binary, and Setup then stopped that foreign service
//     in PrepareToInstall and aborted when the Go verb
//     rightly refused it. Unbranded = foreign = fail-closed
//     skip (never stopped, never replaced, never an abort).
//     A stale Owner value or a marker in the CANONICAL
//     folder likewise proves nothing about a legacy-folder
//     binary.
// KeptDataIn is NEVER an ownership root (High 1): it is an
// HKCU note any same-user process can point at
// C:\Program Files\Firefox VPN or C:\.
// Anything else — unreadable config, a different exe name,
// a binary anywhere else — is FOREIGN: fail closed, never
// touch it, skip the TUN install loudly.
// Ownership codes: 0 = absent, 1 = Ember-owned, 2 = foreign.
function PathUnderAnyEmberRoot(Path: String): Boolean;
var
  Loc: String;
begin
  Result := False;
  if Path = '' then
    Exit;
  if PathUnderDir(Path, ExpandConstant('{app}')) then
  begin
    Result := True;
    Exit;
  end;
  if (OldInstallDir <> '') and PathUnderDir(Path, OldInstallDir) then
  begin
    Result := True;
    Exit;
  end;
  // The previous per-machine install (install-over into a
  // different folder): HKLM is admin-written, but the tree
  // must still look like Ember before it roots ownership.
  if RegQueryStringValue(HKLM, OldUninstallKey, 'InstallLocation', Loc) and
     (Loc <> '') and LooksLikeEmberInstall(Loc) and
     PathUnderDir(Path, Loc) then
    Result := True;
end;

function TunMarkerPresent(Dir: String): Boolean;
var
  MarkerRaw: AnsiString;
  Marker: String;
begin
  Result := False;
  if LoadStringFromFile(AddBackslash(Dir) + 'ember-owner.marker', MarkerRaw) then
  begin
    Marker := MarkerRaw;
    Result := Pos('Ralysnd Ember TUN service', Marker) > 0;
  end;
end;

// TunBinaryBranded is the Inno twin of Go's binaryBranded
// (core/internal/tunservice/ownership.go, REPAIR 2093 /
// rescan 2092 M1): the executable's bytes carry the ASCII
// string 'Ralysnd Ember' (every Ember TUN build does — the
// WFP provider name; a real Firefox VPN binary does not).
// It binds stale legacy proof (marker / ClientDir) to the
// live binary. Not a signature — an administrator could
// embed the string — the same class as the marker itself,
// and the unsigned-binary residual stays owner-held. An
// unreadable/missing file is NOT branded: proof fails
// closed, exactly like Go's binaryBoundToEmber. The raw
// bytes stay in AnsiString (no Unicode conversion of a
// binary image); Pos scans by length, embedded #0 bytes
// included. Only the legacy-folder path pays the whole-
// file read, mirroring Go, which reads the binary only
// when it sits in the legacy folder.
function TunBinaryBranded(Path: String): Boolean;
var
  Raw: AnsiString;
begin
  Result := False;
  if (Path = '') or not FileExists(Path) then
    Exit;
  if LoadStringFromFile(Path, Raw) then
    Result := Pos('Ralysnd Ember', Raw) > 0;
end;

function TunServiceOwnership: Integer;
var
  ClientDir, Bin, BinDir, LegacyDir: String;
begin
  if ServiceAbsent(TunServiceName) then
  begin
    Result := 0;
    Exit;
  end;
  Result := 2;
  Bin := ServiceBinaryPath(TunServiceName);
  if Bin = '' then
  begin
    Log('TunServiceOwnership: FirefoxVPNTun has no readable binary path — foreign (fail closed)');
    Exit;
  end;
  Bin := NormalizeWinPath(Bin);
  if Lowercase(ExtractFileName(Bin)) <> 'firefox-vpn-tun.exe' then
  begin
    Log('TunServiceOwnership: FirefoxVPNTun binary "' + Bin + '" is not firefox-vpn-tun.exe — foreign');
    Exit;
  end;
  // The binary under an Ember root is Ember's, wherever
  // {app} is (the canonical folder is under Ember's
  // Program Files root even for a custom {app}).
  if PathUnderAnyEmberRoot(Bin) or
     PathUnderDir(Bin, ExpandConstant('{autopf}\{#AppDir}')) then
  begin
    Result := 1;
    Exit;
  end;
  // Legacy folder: only a proof tied to THIS binary's
  // folder counts (see the section header), AND the live
  // binary must carry Ember's branding (REPAIR 2093 /
  // rescan 2092 M1 — the Go BinaryBound rule). The stale
  // Owner value and the canonical-folder marker are
  // deliberately not consulted here; a stale legacy marker
  // or Ember ClientDir beside an unbranded (foreign) binary
  // claims nothing either — the service is foreign and
  // every caller skips it untouched instead of stopping it
  // and aborting on the Go verb's refusal.
  LegacyDir := ExpandConstant('{autopf}\Firefox VPN');
  BinDir := ExtractFileDir(Bin);
  if SameDir(BinDir, LegacyDir) then
  begin
    if TunMarkerPresent(LegacyDir) or
       (RegQueryStringValue(HKLM, TunParamsKey, 'ClientDir', ClientDir) and
        (PathUnderAnyEmberRoot(ClientDir) or
         PathUnderDir(ClientDir, ExpandConstant('{autopf}\{#AppDir}')))) then
    begin
      if TunBinaryBranded(Bin) then
        Result := 1
      else
        Log('TunServiceOwnership: FirefoxVPNTun binary in the legacy folder carries no Ember branding — the legacy marker/ClientDir beside it is stale proof; foreign, left running and untouched (REPAIR 2093 M1)');
      Exit;
    end;
    Log('TunServiceOwnership: FirefoxVPNTun binary is in the legacy folder with no legacy marker and no Ember ClientDir — foreign (a stale Owner/canonical marker does not claim it)');
  end;
end;

// EmberServiceOwnership is the same proof for the retired
// RalysndEmberService: its binary must be ember-service.exe
// under an Ember root (the old tree's core\ember-service.exe)
// before Setup stops or deletes the registration. A
// same-named service pointing anywhere else is not Setup's
// to remove.
function EmberServiceOwnership: Integer;
var
  Bin: String;
begin
  if ServiceAbsent(EmberServiceName) then
  begin
    Result := 0;
    Exit;
  end;
  Bin := NormalizeWinPath(ServiceBinaryPath(EmberServiceName));
  if (Bin <> '') and
     (Lowercase(ExtractFileName(Bin)) = 'ember-service.exe') and
     PathUnderAnyEmberRoot(Bin) then
    Result := 1
  else
    Result := 2;
end;

// --- REPAIR 2091 round 2 (Medium): the TUN service folder
// is never orphaned on uninstall ----------------------------
// The service lives in Program Files\Ralysnd Ember\
// TunService — inside {app} in the default install. The
// uninstall order orphaned it there: the app cleanup
// deleted the registration only (binary under the install
// root), RemoveTunService then saw the service absent and
// exited without running the uninstall verb, and nobody
// removed {app}\TunService (exe + wintun.dll + marker +
// logs — none of them Inno-installed files, so Inno's own
// deletion never touched them). With a custom {app} the
// verb cleaned TunService but left the empty Program
// Files\Ralysnd Ember parent. RemoveTunServiceFolders
// closes both, ownership-proven, in every
// RemoveTunService branch. It is deliberately NOT an
// [UninstallDelete] entry: that would delete whatever
// sits in {app}\TunService unproven, unknown files
// included, and could not reach the custom-{app} parent.
// The shape mirrors the Go removeOwnedFolder: Ember's
// KNOWN files + the logs tree only, then the folder
// itself when empty; unknown files survive with the
// folder, logged — they are not Ember's to delete. The
// marker is deleted LAST, only once every other known
// file is gone, so a locked-file failure keeps its
// ownership proof for the retry.
function TunCanonicalDir: String;
begin
  Result := ExpandConstant('{autopf}\{#AppDir}\TunService');
end;

function TunLegacyDir: String;
begin
  Result := ExpandConstant('{autopf}\Firefox VPN');
end;

// DeleteKnownTunFile deletes one known file if present;
// False only when it is still there afterwards.
function DeleteKnownTunFile(Dir, Name: String): Boolean;
begin
  Result := True;
  if FileExists(AddBackslash(Dir) + Name) then
    Result := DeleteFile(AddBackslash(Dir) + Name) and
      not FileExists(AddBackslash(Dir) + Name);
end;

// RemoveKnownTunFiles removes Ember's known service files
// (core/internal/tunservice knownServiceFiles — keep in
// sync) + the logs tree from a folder already proven
// Ember's, retrying while a just-stopped service process
// releases its exe. True = no known file remains (the
// folder itself is removed when empty; unknown files keep
// it, logged). False = a known file is locked/stuck —
// the caller aborts loudly instead of orphaning it.
function RemoveKnownTunFiles(Dir: String): Boolean;
var
  Tries: Integer;
  Gone: Boolean;
begin
  Result := True;
  if not DirExists(Dir) then
    Exit;
  Gone := False;
  for Tries := 0 to 19 do
  begin
    Gone := DeleteKnownTunFile(Dir, 'firefox-vpn-tun.exe') and
      DeleteKnownTunFile(Dir, 'firefox-vpn-tun.new.exe') and
      DeleteKnownTunFile(Dir, 'firefox-vpn-tun.old.exe') and
      DeleteKnownTunFile(Dir, 'firefox-vpn-tun.exe.tmp') and
      DeleteKnownTunFile(Dir, 'wintun.dll') and
      DeleteKnownTunFile(Dir, 'wintun.dll.tmp');
    if DirExists(AddBackslash(Dir) + 'logs') then
      DelTree(AddBackslash(Dir) + 'logs', True, True, True);
    Gone := Gone and not DirExists(AddBackslash(Dir) + 'logs');
    if Gone then
      Break;
    Sleep(500);
  end;
  if not Gone then
  begin
    Log('RemoveKnownTunFiles: known TUN service files in ' + Dir + ' could not be removed (locked?) — the marker stays as ownership proof for a retry');
    Result := False;
    Exit;
  end;
  // Marker last: it is the retry's ownership proof.
  if not DeleteKnownTunFile(Dir, 'ember-owner.marker') then
  begin
    Log('RemoveKnownTunFiles: the ownership marker in ' + Dir + ' could not be removed');
    Result := False;
    Exit;
  end;
  if not RemoveDir(Dir) and DirExists(Dir) then
    Log('RemoveKnownTunFiles: leaving ' + Dir + ' in place — it still holds files that are not Ember''s known service files');
end;

// RemoveTunServiceFolders removes the service folder(s)
// with ownership proof. ProofOwnership/ProofBinary are
// the ownership evidence captured BEFORE whatever deleted
// the registration (the app cleanup, the uninstall verb,
// or this uninstaller's own direct deletion); a marker in
// an Ember-root folder is proof on its own. The legacy
// folder is touched only with a proven binary inside it,
// or its marker BOUND to the live executable there
// (REPAIR 2093 / rescan 2092 M1 — Go's legacyCleanupAllowed:
// proven, or marker + branded exe; a stale marker beside a
// foreign exe, or beside no exe at all with no captured
// proof, deletes nothing). A folder a still-registered
// service's binary sits in is never touched (the
// foreign-service guard).
// Returns 0 = clean, 1 = a known file in a proven folder
// could not be removed (caller aborts loudly), 2 = a
// folder was skipped by the live-service guard (logged).
function RemoveTunServiceFolders(ProofOwnership: Integer; ProofBinary: String): Integer;
var
  Canonical, Legacy, AppTun, LiveBinary: String;
  CanonicalAllowed, LegacyAllowed, AppTunAllowed: Boolean;
begin
  Result := 0;
  Canonical := TunCanonicalDir;
  Legacy := TunLegacyDir;
  AppTun := ExpandConstant('{app}\TunService');
  LiveBinary := '';
  if not ServiceAbsent(TunServiceName) then
    LiveBinary := ServiceBinaryPath(TunServiceName);
  CanonicalAllowed := TunMarkerPresent(Canonical) or (ProofOwnership = 1);
  LegacyAllowed := ((ProofOwnership = 1) and (ProofBinary <> '') and
      PathUnderDir(ProofBinary, Legacy)) or
    (TunMarkerPresent(Legacy) and
     TunBinaryBranded(AddBackslash(Legacy) + 'firefox-vpn-tun.exe'));
  AppTunAllowed := TunMarkerPresent(AppTun) or
    ((ProofOwnership = 1) and (ProofBinary <> '') and
     PathUnderDir(ProofBinary, ExpandConstant('{app}')));
  if CanonicalAllowed then
  begin
    if (LiveBinary <> '') and PathUnderDir(LiveBinary, Canonical) then
    begin
      Log('RemoveTunServiceFolders: a registered FirefoxVPNTun binary sits in ' + Canonical + ' — folder left untouched');
      Result := 2;
    end
    else if not RemoveKnownTunFiles(Canonical) then
      Result := 1;
  end
  else if DirExists(Canonical) then
    Log('RemoveTunServiceFolders: leaving ' + Canonical + ' — no Ember ownership proof (no marker, no proven registration)');
  // {app}\TunService is the canonical folder in the
  // default install; only a distinct folder needs its
  // own pass.
  if not SameDir(AppTun, Canonical) then
  begin
    if AppTunAllowed then
    begin
      if (LiveBinary <> '') and PathUnderDir(LiveBinary, AppTun) then
      begin
        Log('RemoveTunServiceFolders: a registered FirefoxVPNTun binary sits in ' + AppTun + ' — folder left untouched');
        if Result = 0 then
          Result := 2;
      end
      else if not RemoveKnownTunFiles(AppTun) then
        Result := 1;
    end
    else if DirExists(AppTun) then
      Log('RemoveTunServiceFolders: leaving ' + AppTun + ' — no Ember ownership proof (no marker, no proven registration)');
  end;
  if LegacyAllowed then
  begin
    if (LiveBinary <> '') and PathUnderDir(LiveBinary, Legacy) then
    begin
      Log('RemoveTunServiceFolders: a registered FirefoxVPNTun binary sits in ' + Legacy + ' — folder left untouched');
      if Result = 0 then
        Result := 2;
    end
    else if not RemoveKnownTunFiles(Legacy) then
      Result := 1;
  end
  else if DirExists(Legacy) then
    Log('RemoveTunServiceFolders: leaving ' + Legacy + ' — no live-binary-bound Ember ownership proof (a stale marker alone deletes nothing; REPAIR 2093 M1)');
  // The empty Ember parent (custom {app}: the verb removed
  // TunService and left Program Files\Ralysnd Ember).
  // RemoveDir only succeeds on an empty folder, so this
  // can never delete app files or user-data.
  if not DirExists(Canonical) then
    RemoveDir(ExpandConstant('{autopf}\{#AppDir}'));
end;

// AbortTunFolderStuck aborts the uninstall when a proven
// TUN service folder's known files could not be removed:
// proceeding would orphan a SYSTEM service's exe/dll on
// disk with no registration and no owner. The marker
// survives (deleted last), so the retry after a restart
// still proves ownership and finishes the removal.
procedure AbortTunFolderStuck;
begin
  SuppressibleMsgBox('Restart Windows and run the uninstall again — the Ralysnd Ember TUN service folder could not be removed because its files are still in use, so the uninstall is stopping instead of leaving them behind.', mbCriticalError, MB_OK, IDOK);
  RaiseException('The TUN service folder could not be removed; the uninstall is aborting with Ralysnd Ember still installed.');
end;

function SweepAmneziaWGTunnels: Boolean;
var
  ResultCode: Integer;
  ListFile: String;
  Lines: TArrayOfString;
  I, P: Integer;
  Name: String;
begin
  Result := True;
  // Round 2 (Low): the tunnel list selects services to
  // stop/delete, so it lives in the ACL-locked folder —
  // a planted list in {tmp} must not name targets.
  ListFile := SecureFilePath('ember-awg-tunnels.txt');
  if ListFile = '' then
  begin
    Log('SweepAmneziaWGTunnels: no ACL-locked folder for the tunnel list — aborting Setup rather than reading one from {tmp}');
    Result := False;
    Exit;
  end;
  DeleteFile(ListFile);
  Exec(ExpandConstant('{cmd}'), '/C sc.exe query state= all | findstr /I "AmneziaWGTunnel" > "' + ListFile + '"',
    '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  if not LoadStringsFromFile(ListFile, Lines) then
  begin
    Log('SweepAmneziaWGTunnels: no tunnel list could be read — aborting Setup rather than assuming no orphaned tunnels');
    Result := False;
    Exit;
  end;
  for I := 0 to GetArrayLength(Lines) - 1 do
  begin
    P := Pos('SERVICE_NAME:', Lines[I]);
    if P = 0 then
      Continue;
    Name := Trim(Copy(Lines[I], P + Length('SERVICE_NAME:'), Length(Lines[I])));
    if Name = '' then
      Continue;
    if not IsEmberOwnedTunnel(Name) then
    begin
      Log('SweepAmneziaWGTunnels: ' + Name + ' is not Ember-owned (foreign AmneziaWG client) — left alone');
      Continue;
    end;
    Log('SweepAmneziaWGTunnels: removing orphaned tunnel service ' + Name);
    if not StopServiceAndWait(Name) then
    begin
      Log('SweepAmneziaWGTunnels: ' + Name + ' did not stop — aborting Setup');
      Result := False;
      Exit;
    end;
    if not DeleteServiceRegistration(Name) then
    begin
      Log('SweepAmneziaWGTunnels: ' + Name + ' could not be deleted — aborting Setup');
      Result := False;
      Exit;
    end;
    Log('SweepAmneziaWGTunnels: removed ' + Name);
  end;
end;

// --- §2.8 step 5: migrate user-data by copy, verified --------
// CountFilesRecursive counts every file under Dir.
function CountFilesRecursive(Dir: String): Integer;
var
  FindRec: TFindRec;
  Sub: String;
begin
  Result := 0;
  if FindFirst(AddBackslash(Dir) + '*', FindRec) then
  begin
    try
      repeat
        if (FindRec.Name <> '.') and (FindRec.Name <> '..') then
        begin
          Sub := AddBackslash(Dir) + FindRec.Name;
          if (FindRec.Attributes and FILE_ATTRIBUTE_DIRECTORY) <> 0 then
            Result := Result + CountFilesRecursive(Sub)
          else
            Result := Result + 1;
        end;
      until not FindNext(FindRec);
    finally
      FindClose(FindRec);
    end;
  end;
end;

// JsonLooksParseable is Inno Pascal's honest level of "parses":
// the file exists, is non-empty, and is a single JSON object
// (first non-space char '{', last '}'). The first 2050 launch
// does the real parse; this gate exists so a truncated or
// empty copy aborts Setup instead of stranding the owner.
function JsonLooksParseable(FileName: String): Boolean;
var
  Raw: AnsiString;
  Content: String;
begin
  Result := False;
  // LoadStringFromFile's var parameter is AnsiString in
  // Unicode Inno 6 (its prototype changed from String):
  // a String variable there is a compile-time type
  // mismatch, because var parameters admit no implicit
  // conversion. Load raw, then work in String.
  if not LoadStringFromFile(FileName, Raw) then
    Exit;
  Content := Trim(Raw);
  Result := (Length(Content) >= 2) and (Content[1] = '{') and
    (Content[Length(Content)] = '}');
end;

// VerifyCopiedFile: a store file present in the source must be
// present and parseable in the copy.
function VerifyCopiedFile(Name, SrcDir, DstDir: String): Boolean;
begin
  Result := True;
  if FileExists(AddBackslash(SrcDir) + Name) then
    Result := JsonLooksParseable(AddBackslash(DstDir) + Name);
end;

// FileContentsEqual reports whether two files hold identical
// text. It replaces the byte-size comparison this verification
// first shipped with: CI compile-convicted it (run
// 46804668188 — the CI Inno's Pascal Script predates
// TFindRec.Size: "Unknown identifier 'SIZE'"). Content equality
// via LoadStringFromFile is version-proof and strictly
// stronger for these JSON store files: a truncated or partial
// mirror can share neither content nor length with its source.
// A file that cannot be loaded never equals anything.
function FileContentsEqual(FileA: String; FileB: String): Boolean;
var
  A: AnsiString;
  B: AnsiString;
begin
  { LoadStringFromFile's var parameter is AnsiString in this
    Inno's Pascal Script (the shape the JSON readers above
    already compile with); String buffers are a type mismatch
    — CI compile-convicted, run 46809201476. }
  Result := False;
  if LoadStringFromFile(FileA, A) and LoadStringFromFile(FileB, B) then
    Result := (A = B);
end;

// VerifyAllFilesCopied (FIX 14): every file under SrcDir
// must exist at the mirror path under DstDir, recursively.
// This — not an absolute file-count equality — is step 5's
// verification. The destination may legitimately PRE-CONTAIN
// files the source does not have: a keep-uninstall preserves
// {app}\user-data, so a later install over a still-present
// 2049 per-user install migrates INTO a populated folder.
// The old equality (Src count = Dst count) aborted exactly
// that sound migration (CI run 20, 46615042550: the RUNNING
// smoke variant's 1 seeded source file vs the >= 3 files the
// STOPPED variant's keep-uninstall had preserved in {app} —
// PrepareToInstall returned the migration abort string and
// Setup exited 7 in ~3 s). Per-file presence is also the
// STRONGER check: a same-count copy holding the WRONG files
// passed the equality and fails here.
function VerifyAllFilesCopied(SrcDir, DstDir: String): Boolean;
var
  FindRec: TFindRec;
  SubSrc, SubDst: String;
begin
  Result := True;
  if FindFirst(AddBackslash(SrcDir) + '*', FindRec) then
  begin
    try
      repeat
        if (FindRec.Name <> '.') and (FindRec.Name <> '..') then
        begin
          SubSrc := AddBackslash(SrcDir) + FindRec.Name;
          SubDst := AddBackslash(DstDir) + FindRec.Name;
          if (FindRec.Attributes and FILE_ATTRIBUTE_DIRECTORY) <> 0 then
            Result := Result and DirExists(SubDst) and
              VerifyAllFilesCopied(SubSrc, SubDst)
          else
            Result := Result and FileExists(SubDst);
        end;
      until not FindNext(FindRec) or not Result;
    finally
      FindClose(FindRec);
    end;
  end;
end;

// MigrateUserData copies (NEVER moves — robocopy /E) the old
// tree's user-data into the new per-machine dir and verifies
// the copy: every source file present at its mirror path in
// the destination (VerifyAllFilesCopied, FIX 14 — the
// destination may legitimately pre-contain more, never
// fewer), and ember-state.json + ember-secrets.json present
// and parseable when the source has them. False aborts Setup
// with the old install intact.
function MigrateUserData: Boolean;
var
  Src, Dst: String;
  ResultCode: Integer;
begin
  Result := True;
  if OldInstallDir = '' then
    Exit;
  Src := AddBackslash(OldInstallDir) + 'user-data';
  if not DirExists(Src) then
    Exit;
  Dst := ExpandConstant('{app}\user-data');
  if not ForceDirectories(Dst) then
  begin
    Result := False;
    Exit;
  end;
  // robocopy exit codes 0..7 are success shapes; >= 8 failed.
  if not Exec(ExpandConstant('{sys}\Robocopy.exe'),
     '"' + Src + '" "' + Dst + '" /E /COPY:DAT /R:2 /W:1 /NFL /NDL /NJH /NJS', '',
     SW_HIDE, ewWaitUntilTerminated, ResultCode) or (ResultCode >= 8) then
  begin
    Result := False;
    Exit;
  end;
  Result := (CountFilesRecursive(Dst) >= CountFilesRecursive(Src)) and
    VerifyAllFilesCopied(Src, Dst) and
    VerifyCopiedFile('ember-state.json', Src, Dst) and
    VerifyCopiedFile('ember-secrets.json', Src, Dst);
end;

// RemoveTreeRecursive deletes a folder tree SETUP ITSELF
// created: the step-5b staging area below, or a store-less
// partial accounts folder at the destination that the
// verified staging tree replaces. It is only ever pointed
// at those two Setup-owned trees — never at a candidate or
// source tree (candidate trees are never deleted by the
// rescue; step 6 removes only the step-1 tree).
procedure RemoveTreeRecursive(Dir: String);
begin
  if DirExists(Dir) then
    DelTree(Dir, True, True, True);
end;

// --- §2.8 step 5b (BUILD 2053, M5): account-store rescue -----
// Step 1 discovers ONLY the pre-2050 per-user install (its
// HKCU uninstall registration + the KeptDataIn note). Two
// store-bearing locations fall outside that discovery, and a
// store left in either is stranded — the new data dir boots
// the Mozilla core with accounts=0 and forces a fresh sign-in:
//   (a) a PREVIOUS PER-MACHINE install (2050+) in a DIFFERENT
//       folder: per-machine installs register their uninstall
//       entry under HKLM, which step 1 never reads, and
//       UsePreviousAppDir=no means a folder change breaks the
//       chain (the owner's own path: 2050 in
//       D:\Program Files\Ralysnd Ember, 2051/2052 in
//       C:\Ralysnd Ember);
//   (b) the Flutter-era DEFAULT per-user folder
//       ({localappdata}\Programs\Ralysnd Ember, the pre-2050
//       DefaultDir) when its HKCU registration is absent or
//       unreachable (portable-zip use, a lost entry, or Setup
//       elevated under a different admin account, whose HKCU
//       is not the owner's).
// The rescue runs INSIDE step 5 (after the whole-tree copy,
// before step 6's point of no return) and copies ONLY the
// Mozilla account store (user-data\accounts\** — plain-JSON
// account.json/credentials.json/pass.json per account folder,
// src2/core/internal/accounts/store.go) from the first
// candidate that holds one — and ONLY when the destination
// has no store of its own: an existing destination store is
// never overwritten or merged into. Candidate trees are
// never deleted here; step 6 removes only the step-1 tree,
// as before. A found store whose copy does not verify
// aborts Setup with everything intact, like step 5.
// CANDIDATE ORDER (2053 fix round, W5): USER-SPECIFIC
// sources win — (1) the HKCU KeptDataIn note, (2) the
// {localappdata} default-folder probe, (3) the HKLM
// InstallLocation LAST. The HKLM registration is
// machine-wide: under exactly the elevated-under-a-
// different-admin scenario case (b) names, or on any shared
// machine, the store behind it may belong to ANOTHER user,
// and a machine-wide source must never beat the installing
// user's own sources to the destination.
// STAGE-THEN-SWAP (2053 fix round, W6): a candidate's
// accounts subtree is copied into a STAGING tree under the
// destination data dir and verified THERE (per-file mirror,
// plus every account.json present, parseable AND content-equal
// equal to its source); only a fully verified staging tree
// is renamed into place as the live accounts folder. A
// failed candidate's staging tree is deleted before the
// next candidate is tried, so no partial copy ever merges
// into a later candidate's, and a failed rescue leaves NO
// accounts debris in the destination — a debris account.json
// would otherwise make the destination-store guard above
// mistake Setup's own wreckage for the owner's store and
// skip the rescue on every later install.

// DirHasAccountStore tells whether DataDir holds a Mozilla
// account store: an accounts\<id>\account.json for some id.
function DirHasAccountStore(DataDir: String): Boolean;
var
  FindRec: TFindRec;
  AccountsDir, Sub: String;
begin
  Result := False;
  AccountsDir := AddBackslash(DataDir) + 'accounts';
  if not DirExists(AccountsDir) then
    Exit;
  if FindFirst(AddBackslash(AccountsDir) + '*', FindRec) then
  begin
    try
      repeat
        if (FindRec.Name <> '.') and (FindRec.Name <> '..') and
           ((FindRec.Attributes and FILE_ATTRIBUTE_DIRECTORY) <> 0) then
        begin
          Sub := AddBackslash(AccountsDir) + FindRec.Name;
          if FileExists(Sub + '\account.json') then
            Result := True;
        end;
      until Result or not FindNext(FindRec);
    finally
      FindClose(FindRec);
    end;
  end;
end;

// AccountStoreStagingDir is the stage-then-swap area (W6):
// a folder beside the live accounts folder, inside the
// destination data dir, shaped like a data dir (its own
// accounts subtree is the staged copy). It exists only for
// the duration of one candidate attempt.
function AccountStoreStagingDir(DstDataDir: String): String;
begin
  Result := AddBackslash(DstDataDir) + 'accounts.staging-2053';
end;

// VerifyAccountJsonCopied: one account's account.json must
// be present at its mirror, parseable (the brace-shape
// check), AND content EQUAL to the source (W6: existence
// + shape alone passed a truncated or foreign copy left by
// an earlier failed attempt; the size comparison is what
// distinguishes the source's file from debris).
function VerifyAccountJsonCopied(AccountId, SrcDataDir, DstDataDir: String): Boolean;
var
  Rel: String;
begin
  Rel := 'accounts\' + AccountId + '\account.json';
  Result := VerifyCopiedFile(Rel, SrcDataDir, DstDataDir) and
    FileContentsEqual(AddBackslash(SrcDataDir) + Rel,
     AddBackslash(DstDataDir) + Rel);
end;

// VerifyAccountStoreCopied: step 5's per-file mirror check
// over the accounts subtree, plus every source account.json
// present, parseable AND content-equal at its mirror path.
// DstDataDir names wherever the copy under test lives —
// during the rescue that is the STAGING tree, never the
// live destination (W6).
function VerifyAccountStoreCopied(SrcDataDir, DstDataDir: String): Boolean;
var
  FindRec: TFindRec;
  AccountsSrc: String;
begin
  Result := VerifyAllFilesCopied(AddBackslash(SrcDataDir) + 'accounts',
    AddBackslash(DstDataDir) + 'accounts');
  if not Result then
    Exit;
  AccountsSrc := AddBackslash(SrcDataDir) + 'accounts';
  if FindFirst(AddBackslash(AccountsSrc) + '*', FindRec) then
  begin
    try
      repeat
        if (FindRec.Name <> '.') and (FindRec.Name <> '..') and
           ((FindRec.Attributes and FILE_ATTRIBUTE_DIRECTORY) <> 0) then
          Result := Result and VerifyAccountJsonCopied(
            FindRec.Name, SrcDataDir, DstDataDir);
      until not FindNext(FindRec) or not Result;
    finally
      FindClose(FindRec);
    end;
  end;
end;

// RescueAccountStoreFrom rescues ONE candidate's accounts
// subtree by stage-then-swap (W6): robocopy /E (copy, never
// move) into the STAGING tree, verify the staging copy,
// and only then rename the verified staging tree into
// place as the live accounts folder — the live accounts
// path is written by that rename alone, never by a copy.
// Every failure path deletes the staging tree before
// returning, so a failed candidate leaves nothing behind
// for the next candidate (or a later install) to merge
// over or mistake for a store. False = copy, verify or
// swap failed.
function RescueAccountStoreFrom(SrcDataDir, DstDataDir: String): Boolean;
var
  Src, Dst, StagingDataDir, Staging: String;
  ResultCode: Integer;
begin
  Result := False;
  Src := AddBackslash(SrcDataDir) + 'accounts';
  Dst := AddBackslash(DstDataDir) + 'accounts';
  StagingDataDir := AccountStoreStagingDir(DstDataDir);
  Staging := AddBackslash(StagingDataDir) + 'accounts';
  // A staging tree left by an earlier attempt or a crashed
  // Setup run is Setup's own debris: start from a clean
  // stage, never merge over it.
  RemoveTreeRecursive(StagingDataDir);
  if not ForceDirectories(Staging) then
  begin
    RemoveTreeRecursive(StagingDataDir);
    Exit;
  end;
  if not Exec(ExpandConstant('{sys}\Robocopy.exe'),
     '"' + Src + '" "' + Staging + '" /E /COPY:DAT /R:2 /W:1 /NFL /NDL /NJH /NJS', '',
     SW_HIDE, ewWaitUntilTerminated, ResultCode) or (ResultCode >= 8) then
  begin
    RemoveTreeRecursive(StagingDataDir);
    Exit;
  end;
  // Verification runs against the STAGING copy (SrcDataDir
  // vs StagingDataDir), not the live destination.
  if not VerifyAccountStoreCopied(SrcDataDir, StagingDataDir) then
  begin
    RemoveTreeRecursive(StagingDataDir);
    Exit;
  end;
  // The destination-store guard in RescueAccountStore has
  // already established the destination holds NO store of
  // its own, so a partial accounts folder still sitting at
  // Dst is store-less debris: the verified staging tree
  // replaces it wholesale, never merges into it.
  if DirExists(Dst) then
    RemoveTreeRecursive(Dst);
  if not RenameFile(Staging, Dst) then
  begin
    RemoveTreeRecursive(StagingDataDir);
    Exit;
  end;
  // The swap consumed the staging tree; remove its now
  // empty shell so no staging path survives a success.
  RemoveTreeRecursive(StagingDataDir);
  // Re-verify the LIVE tree after the swap: the rename must
  // have landed the verified staging tree intact, or the
  // rescue does not count. BUILD 2053 fix round 2 (NC-5b):
  // state the consequence honestly — on THIS path the store
  // is ALREADY LIVE at the destination (the rename landed
  // it). A False here makes Setup abort, but the abort does
  // NOT roll the swap back: it prevents a half-configured
  // install from proceeding with a store that failed its
  // final verification, and the next install's destination
  // guard will see the live store and skip the rescue.
  Result := VerifyAccountStoreCopied(SrcDataDir, DstDataDir);
end;

// TryRescueFrom attempts one candidate INSTALL dir (its
// user-data is the data dir). Attempted is set when the
// candidate actually holds a store; Result is True only
// when that store was copied and verified.
function TryRescueFrom(InstallDir, DstDataDir: String;
  var Attempted: Boolean): Boolean;
var
  SrcDataDir: String;
begin
  Result := False;
  if (InstallDir = '') or SameDir(InstallDir, ExpandConstant('{app}')) then
    Exit;
  // REPAIR 2092 (High 1): a rescue candidate named by an
  // HKCU/HKLM value must still look like Ember before its
  // account store is imported — a planted
  // user-data\accounts tree in a foreign folder is not a
  // previous install.
  if not LooksLikeEmberInstall(InstallDir) then
  begin
    Log('TryRescueFrom: "' + InstallDir + '" does not look like a Ralysnd Ember install — its account store, if any, is not imported');
    Exit;
  end;
  SrcDataDir := AddBackslash(InstallDir) + 'user-data';
  if not DirHasAccountStore(SrcDataDir) then
    Exit;
  Attempted := True;
  Result := RescueAccountStoreFrom(SrcDataDir, DstDataDir);
end;

// RescueAccountStore is step 5b's driver. No destination
// store + no candidate store = True (nothing to rescue —
// a genuinely fresh start). A candidate store that cannot
// be copied/verified = False (Setup aborts, nothing
// removed). First verified candidate wins.
function RescueAccountStore: Boolean;
var
  DstDataDir, Loc: String;
  Attempted: Boolean;
begin
  Result := True;
  DstDataDir := ExpandConstant('{app}\user-data');
  // BUILD 2053 fix round 2 (NC-5a): sweep a crash-orphaned
  // staging tree FIRST — before the destination-store guard
  // below — so debris from a Setup killed mid-copy never
  // accumulates in user-data even on the runs where the
  // rescue itself is skipped because a store already exists.
  RemoveTreeRecursive(AccountStoreStagingDir(DstDataDir));
  // Never overwrite: a destination that already holds a
  // store of its own (step 5's whole-tree copy, or the
  // owner's current sign-in) is left exactly as it is.
  if DirHasAccountStore(DstDataDir) then
    Exit;
  Attempted := False;
  // Candidate order (W5): USER-SPECIFIC sources first, the
  // machine-wide source LAST — see the section header.
  // (a) The KeptDataIn note, read directly (step 1's
  // fallback reaches it only as a whole-tree source): the
  // installing user's own note of their own kept data.
  if RegQueryStringValue(HKCU, KeptKey, KeptValue, Loc) and
     TryRescueFrom(Loc, DstDataDir, Attempted) then
    Exit;
  // (b) The Flutter-era default per-user folder, probed on
  // disk whether or not any registration survives: also the
  // installing user's own profile tree.
  Loc := ExpandConstant('{localappdata}\Programs\{#AppDir}');
  if TryRescueFrom(Loc, DstDataDir, Attempted) then
    Exit;
  // (c) The previous per-machine install LAST: its uninstall
  // registration lives under HKLM (step 1 reads only HKCU)
  // and is machine-wide — it names A store on this machine,
  // not necessarily THIS user's, so it is tried only when
  // no user-specific source held one.
  if RegQueryStringValue(HKLM, OldUninstallKey, 'InstallLocation', Loc) and
     TryRescueFrom(Loc, DstDataDir, Attempted) then
    Exit;
  // A store was found but no copy verified: fail loudly
  // (step 5's discipline) rather than strand it silently.
  // The abort leaves the CANDIDATE trees intact and — after
  // W6 — NO staging debris in the destination: each
  // failed attempt already deleted its staging tree, and
  // this final sweep guarantees it, so a later install
  // retries the rescue honestly instead of mistaking
  // debris for a destination store.
  if Attempted then
  begin
    RemoveTreeRecursive(AccountStoreStagingDir(DstDataDir));
    Result := False;
  end;
end;

// --- §2.8 step 6: remove the old tree + HKCU entry -----------
// The PointOfNoReturn. Only ever called after step 5 verified.
procedure RemoveOldInstall;
begin
  PointOfNoReturn := True;
  if OldInstallDir <> '' then
  begin
    // REPAIR 2092 (High 1): re-prove the shape immediately
    // before the elevated recursive delete — discovery's
    // word alone never authorises a DelTree.
    if LooksLikeEmberInstall(OldInstallDir) and
       not SameDir(OldInstallDir, ExpandConstant('{app}')) then
      DelTree(OldInstallDir, True, True, True)
    else
      Log('RemoveOldInstall: "' + OldInstallDir + '" no longer proves itself a Ralysnd Ember install — NOT deleted');
  end;
  RegDeleteKeyIncludingSubkeys(HKCU, OldUninstallKey);
end;

// --- Abort honour (2049 W7, extended for §2.8 step 4) --------
// ReRegisterOldService re-creates the Ember service from the
// binary still present in the old tree (step 4 deleted only
// the registration) and starts it, so an abort between steps
// 4 and 6 leaves the old install runnable again.
// BUILD 2059 Phase 4 (P2): the re-created service is
// DEMAND-start, never auto-start — an aborted upgrade must not
// leave an auto-start service behind. The old install is
// restored runnable on demand (its own app starts the service
// when it needs it); nothing auto-starts at boot because of an
// abort.
procedure ReRegisterOldService;
var
  ResultCode: Integer;
  Exe: String;
begin
  try
    if OldInstallDir = '' then
      Exit;
    Exe := AddBackslash(OldInstallDir) + 'core\ember-service.exe';
    if not FileExists(Exe) then
      Exit;
    Log('ReRegisterOldService: restoring the old Ember service as DEMAND-start (never auto-start) after an aborted upgrade');
    Exec(ExpandConstant('{sys}\sc.exe'),
      'create "' + EmberServiceName + '" binPath= "' + Exe + '" start= demand DisplayName= "Ralysnd Ember Service"', '',
      SW_HIDE, ewWaitUntilTerminated, ResultCode);
    Exec(ExpandConstant('{sys}\sc.exe'), 'start "' + EmberServiceName + '"', '',
      SW_HIDE, ewWaitUntilTerminated, ResultCode);
  except
  end;
end;

// RestartStoppedBundledServices starts the still-registered
// services again after an abort (best-effort, defensive: an
// absent service fails harmlessly, a running one is refused
// by the SCM, and no error may escape DeinitializeSetup).
// BUILD 2059 Phase 4 note: this restores the PRE-INSTALL
// running state (both services were running before step 3
// stopped them for file replacement) — it creates no
// auto-start and changes no start type.
procedure RestartStoppedBundledServices;
var
  ResultCode: Integer;
begin
  // REPAIR 2091 (High 2): restart only what Setup itself
  // stopped — a foreign service Setup never touched must not
  // be started by an abort either.
  if EmberServiceStoppedByUs then
  begin
    try
      Exec(ExpandConstant('{sys}\sc.exe'), 'start "' + EmberServiceName + '"', '',
        SW_HIDE, ewWaitUntilTerminated, ResultCode);
    except
    end;
  end;
  // Round 2 (Low, rollback): only a service that was
  // RUNNING before PrepareToInstall stopped it is started
  // again — an abort must not leave running a service the
  // user had stopped.
  if TunServiceStoppedByUs and TunServiceWasRunning then
  begin
    try
      Exec(ExpandConstant('{sys}\sc.exe'), 'start "' + TunServiceName + '"', '',
        SW_HIDE, ewWaitUntilTerminated, ResultCode);
    except
    end;
  end;
end;

// RestartTunService starts FirefoxVPNTun again after an abort
// (best-effort, defensive like RestartStoppedBundledServices:
// an absent service fails harmlessly, a running one is refused
// by the SCM, and no error may escape DeinitializeSetup).
// BUILD 2059 Phase 4 scan F5: the OldServiceDeleted abort path
// used to re-register + start only the Ember service, leaving
// FirefoxVPNTun STOPPED after an abort at step 4b/5 even though
// it was RUNNING before step 3 stopped it for file replacement.
procedure RestartTunService;
var
  ResultCode: Integer;
begin
  // REPAIR 2091 (High 2): only a TUN service Setup itself
  // stopped (Ember-owned) is restarted on abort. Round 2:
  // and only when it was running before Setup stopped it.
  if not TunServiceStoppedByUs or not TunServiceWasRunning then
    Exit;
  try
    Exec(ExpandConstant('{sys}\sc.exe'), 'start "' + TunServiceName + '"', '',
      SW_HIDE, ewWaitUntilTerminated, ResultCode);
  except
  end;
end;

procedure DeinitializeSetup;
begin
  try
    if not SetupCompletedOK and not PointOfNoReturn then
    begin
      // Completed: nothing to restore. Past the point of no
      // return: the old install cannot be promised back —
      // Setup either completed step 7 or failed loudly.
      if OldServiceDeleted then
      begin
        ReRegisterOldService;
        RestartTunService;
      end
      else if StoppedBundledServices then
        RestartStoppedBundledServices;
    end;
  except
  end;
  // Round 2 (Low): the ACL-locked script folder never
  // outlives Setup, on any path.
  try
    CleanupSecureDir;
  except
  end;
end;

// PrepareToInstall runs BEFORE any file is copied and performs
// §2.8 steps 1-6 in order. Returning a string shows it to the
// user and aborts Setup — the loud outcome — before any file
// is copied or removed, with the old install intact.
function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  Result := '';
  // Step 1: discover the old per-user install.
  DiscoverOldInstall;
  // Step 2 (stop the app) is declarative: CloseApplications=
  // force in [Setup]; a copy that will not close aborts Setup
  // before this code runs, rather than copying over it.
  // Step 3: stop-prove the Ember service via SCM while it
  // still lives, so its own stop path kills its engine
  // children with SYSTEM's reach.
  // REPAIR 2091 (High 2): ownership first — a same-named
  // service whose binary is not under an Ember root is not
  // Setup's to stop or delete; it is left strictly alone.
  if EmberServiceOwnership = 2 then
  begin
    Log('PrepareToInstall: a RalysndEmberService exists but its binary is not under an Ember install root — foreign, left alone (not stopped, not deleted)');
  end
  else
  begin
    if not StopServiceAndWait(EmberServiceName) then
    begin
      Result := 'The Ralysnd Ember service did not stop, so its files cannot be replaced safely. Close Ralysnd Ember, wait a few seconds, and run Setup again.';
      Exit;
    end;
    EmberServiceStoppedByUs := EmberServiceOwnership = 1;
    // Step 4: delete the Ember service registration only.
    if not DeleteServiceRegistration(EmberServiceName) then
    begin
      Result := 'Setup could not remove the old Ralysnd Ember service registration. Nothing was changed — run Setup again.';
      Exit;
    end;
    OldServiceDeleted := EmberServiceStoppedByUs;
  end;
  // FirefoxVPNTun is stopped for file replacement only — its
  // registration is untouched by the 2050 sequence (R-15).
  // REPAIR 2091 (High 2): only when Ember-owned. A foreign
  // FirefoxVPNTun (real Firefox VPN / arman client) is never
  // stopped here and never replaced at ssPostInstall —
  // InstallTunService skips loudly instead.
  if TunServiceOwnership = 2 then
  begin
    ForeignTunService := True;
    Log('PrepareToInstall: FirefoxVPNTun exists but is not Ember-owned (no live-binary-bound Ember proof) — foreign service left running and untouched; the TUN service install will be skipped');
  end
  else
  begin
    // Round 2 (Low, rollback): record the running state
    // BEFORE stopping, so an abort or a failed service
    // install restores exactly it (never starts a stopped
    // service, never leaves a running one stopped).
    TunServiceWasRunning := (TunServiceOwnership = 1) and
      ServiceRunning(TunServiceName);
    if not StopServiceAndWait(TunServiceName) then
    begin
      Result := 'The Ralysnd Ember TUN service (FirefoxVPNTun) did not stop, so its files cannot be replaced safely. Close Ralysnd Ember, wait a few seconds, and run Setup again.';
      Exit;
    end;
    TunServiceStoppedByUs := TunServiceOwnership = 1;
  end;
  StoppedBundledServices := EmberServiceStoppedByUs or TunServiceStoppedByUs;
  // Step 4b (BUILD 2059 Phase 4): sweep orphaned AmneziaWG tunnel services.
  if not SweepAmneziaWGTunnels then
  begin
    Result := 'Setup could not remove an orphaned AmneziaWG tunnel service left by an older Ralysnd Ember. Tunnel services already removed in this run are gone, and the old service registration was deleted (Setup restores it on abort) — run Setup again.';
    Exit;
  end;
  // Step 5: migrate user-data by copy, from the quiescent old
  // tree, verified. A failure leaves the old install intact.
  if not MigrateUserData then
  begin
    Result := 'Setup could not copy your existing Ralysnd Ember data (accounts, settings, keys) to the new location, or the copy did not verify. Nothing was removed — your current install is untouched. Run Setup again.';
    Exit;
  end;
  // Step 5b (BUILD 2053, M5): rescue the Mozilla account
  // store from a location step 1 cannot discover (a previous
  // per-machine install in another folder, registered under
  // HKLM; the Flutter-era default folder). Still step 5:
  // after the whole-tree copy, before step 6 removes
  // anything. A failure leaves every install intact.
  if not RescueAccountStore then
  begin
    Result := 'Setup found your existing Mozilla account in a previous Ralysnd Ember install, but could not copy it to the new location, or the copy did not verify. Nothing was removed — your current install is untouched. Run Setup again.';
    Exit;
  end;
  // Step 6: remove the old tree + HKCU entry (point of no
  // return — named, deliberate, and only after step 5).
  RemoveOldInstall;
end;

// --- §2.8 step 7: install the new tree's one service ---------
// RunServiceInstall runs one self-elevating install verb and
// CHECKS its exit code. False (with the reason shown) when the
// verb could not even start, was declined at UAC, or exited
// non-zero. Per-machine Setup is already elevated — silent
// runs included — so the verb runs in every mode: the F-16c
// silent-install trap's premise (a non-elevated silent setup)
// is gone, and 2050 proves the silent path instead of
// inheriting the old guard.
function RunServiceInstall(FileName, LabelName: String): Boolean;
var
  ResultCode: Integer;
begin
  Result := Exec(FileName, 'install', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  if not Result then
  begin
    SuppressibleMsgBox('Setup could not start the ' + LabelName + ' installer (' + FileName + '). Ralysnd Ember will not work without it — run Setup again.', mbCriticalError, MB_OK, IDOK);
    Exit;
  end;
  if ResultCode <> 0 then
  begin
    SuppressibleMsgBox('Installing the ' + LabelName + ' failed (exit code ' + IntToStr(ResultCode) + '). Ralysnd Ember will not work without it — run Setup again.', mbCriticalError, MB_OK, IDOK);
    Result := False;
  end;
end;

// --- REPAIR 2091 round 2 (Low): partial-install rollback ---
// The Go install verb's own defer rolls back the exe, the
// dll and the marker when Install fails partway — but not
// the service config it already rewrote (new
// BinaryPathName/StartType/DisplayName/Description/
// ErrorControl, recovery actions), not the Parameters
// values (ClientDir/Owner/Users/ClientHashes pins), and
// not the stopped state of a service it stopped. A failed
// upgrade could therefore leave a registration pointing
// at the new folder with the old exe rolled back into it
// (or, fresh, pointing at an exe the rollback removed),
// pins for a client folder that never finished
// installing, and a previously-running service stopped.
// Setup snapshots the whole registration before the verb
// runs and restores it on failure. (The verb is also run
// by the app's ensure-service path, where no installer
// snapshot exists — that residue is the Go defer's, named
// in the round-2 report; the installer path is whole.)

// SnapshotTunService records the registration exactly as
// it stands before the install verb runs.
procedure SnapshotTunService;
var
  Qc: String;
begin
  SnapTaken := True;
  SnapExisted := not ServiceAbsent(TunServiceName);
  SnapCanonicalFolderExisted := DirExists(TunCanonicalDir);
  SnapBinaryPath := '';
  SnapStartType := '';
  SnapErrorControl := '';
  SnapDisplayName := '';
  SnapDescription := '';
  SnapDescriptionExists := False;
  SnapClientDir := '';
  SnapClientDirExists := False;
  SnapOwner := '';
  SnapOwnerExists := False;
  SnapUsers := '';
  SnapUsersExists := False;
  SnapClientHashes := '';
  SnapClientHashesExists := False;
  SnapFailureActions := '';
  SnapFailureActionsExists := False;
  if not SnapExisted then
    Exit;
  SnapBinaryPath := ServiceBinaryPath(TunServiceName);
  Qc := ServiceQcField(TunServiceName, 'START_TYPE');
  if Pos('DEMAND_START', Qc) > 0 then
    SnapStartType := 'demand'
  else if Pos('AUTO_START', Qc) > 0 then
    SnapStartType := 'auto'
  else if Pos('DISABLED', Qc) > 0 then
    SnapStartType := 'disabled'
  else if Pos('BOOT_START', Qc) > 0 then
    SnapStartType := 'boot'
  else if Pos('SYSTEM_START', Qc) > 0 then
    SnapStartType := 'system';
  Qc := ServiceQcField(TunServiceName, 'ERROR_CONTROL');
  if Pos('CRITICAL', Qc) > 0 then
    SnapErrorControl := 'critical'
  else if Pos('SEVERE', Qc) > 0 then
    SnapErrorControl := 'severe'
  else if Pos('IGNORE', Qc) > 0 then
    SnapErrorControl := 'ignore'
  else if Pos('NORMAL', Qc) > 0 then
    SnapErrorControl := 'normal';
  SnapDisplayName := ServiceQcField(TunServiceName, 'DISPLAY_NAME');
  SnapDescriptionExists := RegValueExists(HKLM, TunServiceKey, 'Description');
  if SnapDescriptionExists then
    RegQueryStringValue(HKLM, TunServiceKey, 'Description', SnapDescription);
  SnapClientDirExists := RegValueExists(HKLM, TunParamsKey, 'ClientDir');
  if SnapClientDirExists then
    RegQueryStringValue(HKLM, TunParamsKey, 'ClientDir', SnapClientDir);
  SnapOwnerExists := RegValueExists(HKLM, TunParamsKey, 'Owner');
  if SnapOwnerExists then
    RegQueryStringValue(HKLM, TunParamsKey, 'Owner', SnapOwner);
  SnapUsersExists := RegValueExists(HKLM, TunParamsKey, 'Users');
  if SnapUsersExists then
    RegQueryMultiStringValue(HKLM, TunParamsKey, 'Users', SnapUsers);
  SnapClientHashesExists := RegValueExists(HKLM, TunParamsKey, 'ClientHashes');
  if SnapClientHashesExists then
    RegQueryMultiStringValue(HKLM, TunParamsKey, 'ClientHashes', SnapClientHashes);
  SnapFailureActionsExists := RegValueExists(HKLM, TunServiceKey, 'FailureActions');
  if SnapFailureActionsExists then
    RegQueryBinaryValue(HKLM, TunServiceKey, 'FailureActions', SnapFailureActions);
  Log('SnapshotTunService: pre-install registration recorded (binary "' + SnapBinaryPath + '", start ' + SnapStartType + ') for partial-install rollback');
end;

// RestoreSnapString restores one string value, or deletes
// it when the snapshot says it did not exist. False when
// the write/delete did not take.
function RestoreSnapString(Key, Name, Value: String; Existed: Boolean): Boolean;
begin
  if Existed then
    Result := RegWriteStringValue(HKLM, Key, Name, Value)
  else
  begin
    RegDeleteValue(HKLM, Key, Name);
    Result := not RegValueExists(HKLM, Key, Name);
  end;
end;

function RestoreSnapMulti(Key, Name, Value: String; Existed: Boolean): Boolean;
begin
  if Existed then
    Result := RegWriteMultiStringValue(HKLM, Key, Name, Value)
  else
  begin
    RegDeleteValue(HKLM, Key, Name);
    Result := not RegValueExists(HKLM, Key, Name);
  end;
end;

// RollbackTunInstall restores the SnapshotTunService state
// after a failed install verb. False = some part could
// not be restored (logged; the caller says so loudly —
// the install already failed, a silent half-rollback
// would compound it).
function RollbackTunInstall: Boolean;
var
  ResultCode, Tries: Integer;
  Params, LiveBinary: String;
begin
  Result := True;
  if not SnapTaken then
    Exit;
  if not SnapExisted then
  begin
    // Fresh install failed: a registration the verb
    // created must not survive pointing at rolled-back
    // (possibly removed) files. Only an Ember-owned
    // registration is removed — a foreign service that
    // appeared meanwhile is never touched.
    if not ServiceAbsent(TunServiceName) then
    begin
      LiveBinary := ServiceBinaryPath(TunServiceName);
      if (TunServiceOwnership = 1) or
         ((LiveBinary <> '') and (PathUnderDir(LiveBinary, TunCanonicalDir) or
          PathUnderDir(LiveBinary, ExpandConstant('{app}')))) then
      begin
        Log('RollbackTunInstall: removing the registration the failed fresh install created');
        if not StopServiceAndWait(TunServiceName) then
          Result := False;
        if not DeleteServiceRegistration(TunServiceName) then
          Result := False;
        // Parameters the verb wrote can outlive the
        // registration deletion; they are this failed
        // install's, with the service gone.
        if ServiceAbsent(TunServiceName) and RegKeyExists(HKLM, TunServiceKey) then
          RegDeleteKeyIncludingSubkeys(HKLM, TunServiceKey);
      end
      else
        Log('RollbackTunInstall: a FirefoxVPNTun registration exists but is not Ember-owned — left untouched');
    end;
    // A service folder this install created goes too; a
    // folder that pre-existed keeps the bytes the verb's
    // own rollback restored into it.
    if not SnapCanonicalFolderExisted then
    begin
      if not RemoveKnownTunFiles(TunCanonicalDir) then
        Result := False;
      if not DirExists(TunCanonicalDir) then
        RemoveDir(ExpandConstant('{autopf}\{#AppDir}'));
    end;
    Exit;
  end;
  // Upgrade failed: stop whatever the verb left (it may
  // have started the service before failing), restore the
  // registration + Parameters exactly, then restore the
  // running state PrepareToInstall recorded.
  if not StopServiceAndWait(TunServiceName) then
  begin
    Log('RollbackTunInstall: the service did not stop for rollback — restoring config anyway, it takes effect at next start');
    Result := False;
  end;
  if ServiceAbsent(TunServiceName) then
  begin
    // The verb never deletes a registration it is
    // installing over; absent here means something else
    // removed it. Nothing honest to restore onto — say so.
    Log('RollbackTunInstall: the pre-existing registration is GONE after the failed install — cannot restore it');
    Result := False;
    Exit;
  end;
  Params := 'config "' + TunServiceName + '"';
  if SnapBinaryPath <> '' then
    Params := Params + ' binPath= "\"' + SnapBinaryPath + '\" service"'
  else
  begin
    Log('RollbackTunInstall: the snapshot could not read the prior binary path — that part cannot be restored');
    Result := False;
  end;
  if SnapStartType = '' then
  begin
    Log('RollbackTunInstall: the snapshot could not read the prior start type — that part cannot be restored');
    Result := False;
  end;
  if SnapStartType <> '' then
    Params := Params + ' start= ' + SnapStartType;
  if SnapErrorControl <> '' then
    Params := Params + ' error= ' + SnapErrorControl;
  if SnapDisplayName <> '' then
    Params := Params + ' DisplayName= "' + SnapDisplayName + '"';
  ResultCode := -1;
  if not Exec(ExpandConstant('{sys}\sc.exe'), Params, '',
    SW_HIDE, ewWaitUntilTerminated, ResultCode) or (ResultCode <> 0) then
  begin
    Log('RollbackTunInstall: restoring the service config failed (sc config exit ' + IntToStr(ResultCode) + ')');
    Result := False;
  end;
  if not RestoreSnapString(TunServiceKey, 'Description', SnapDescription, SnapDescriptionExists) then
    Result := False;
  if not RestoreSnapString(TunParamsKey, 'ClientDir', SnapClientDir, SnapClientDirExists) then
    Result := False;
  if not RestoreSnapString(TunParamsKey, 'Owner', SnapOwner, SnapOwnerExists) then
    Result := False;
  if not RestoreSnapMulti(TunParamsKey, 'Users', SnapUsers, SnapUsersExists) then
    Result := False;
  if not RestoreSnapMulti(TunParamsKey, 'ClientHashes', SnapClientHashes, SnapClientHashesExists) then
    Result := False;
  if SnapFailureActionsExists then
  begin
    if not RegWriteBinaryValue(HKLM, TunServiceKey, 'FailureActions', SnapFailureActions) then
      Result := False;
  end
  else
  begin
    RegDeleteValue(HKLM, TunServiceKey, 'FailureActions');
    if RegValueExists(HKLM, TunServiceKey, 'FailureActions') then
      Result := False;
  end;
  if TunServiceWasRunning then
  begin
    Log('RollbackTunInstall: the service was running before Setup — starting the restored registration');
    Exec(ExpandConstant('{sys}\sc.exe'), 'start "' + TunServiceName + '"', '',
      SW_HIDE, ewWaitUntilTerminated, ResultCode);
    for Tries := 0 to 29 do
    begin
      if ServiceRunning(TunServiceName) then
        Break;
      Sleep(500);
    end;
    if not ServiceRunning(TunServiceName) then
    begin
      Log('RollbackTunInstall: the restored service did not start again');
      Result := False;
    end;
  end
  else
    Log('RollbackTunInstall: the service was stopped before Setup — left stopped');
  if Result then
    Log('RollbackTunInstall: pre-install service state fully restored');
end;

// InstallTunService installs the ONLY bundled service 2050
// ships (R-15). There is no ember-service.exe install step:
// the service is retired, and §2.8 steps 3-4 removed the old
// one's registration. A failure raises: an exception in
// CurStepChanged aborts Setup loudly — never a silent
// "success" with a dead capture path.
procedure InstallTunService;
begin
  // REPAIR 2091 (High 2): re-check ownership at install time
  // (not only PrepareToInstall's word): the Go install verb
  // stops any existing FirefoxVPNTun, replaces its exe and
  // re-registers it — against a foreign service that is a
  // hijack. Skip loudly instead:
  // the rest of Ember installs, the foreign client keeps its
  // TUN, and Mozilla TUN stays unavailable until the foreign
  // service is removed and Setup runs again.
  if ForeignTunService or (TunServiceOwnership = 2) then
  begin
    Log('InstallTunService: FirefoxVPNTun is not Ember-owned — TUN service install SKIPPED, foreign service untouched');
    SuppressibleMsgBox('Another Firefox VPN TUN service is already installed on this computer, so Ralysnd Ember did not replace it. Ralysnd Ember is installed, but its Mozilla TUN mode will not work until that other service is removed and Setup is run again. The other service was left untouched.', mbInformation, MB_OK, IDOK);
    Exit;
  end;
  // REPAIR 2091 (Medium 18): a missing helper is a loud
  // failure, never a silent skip.
  if not FileExists(ExpandConstant('{app}\core\firefox-vpn-tun.exe')) then
  begin
    SuppressibleMsgBox('Setup could not find the TUN service program (core\firefox-vpn-tun.exe) in the installed files, so the TUN service was not installed. Run Setup again; if it keeps happening, download Ralysnd Ember again.', mbCriticalError, MB_OK, IDOK);
    RaiseException('The TUN service program is missing from the installed files; Setup is aborting instead of leaving Ralysnd Ember without it.');
  end;
  // Round 2 (Low): snapshot first, so a partway failure
  // rolls the registration/Parameters/running state back
  // instead of leaving the verb's half-applied config.
  SnapshotTunService;
  if not RunServiceInstall(ExpandConstant('{app}\core\firefox-vpn-tun.exe'), 'TUN service') then
  begin
    if not RollbackTunInstall then
      SuppressibleMsgBox('The TUN service install failed and its previous state could not be fully restored. Restart Windows and run Setup again; if it keeps happening, download Ralysnd Ember again.', mbCriticalError, MB_OK, IDOK);
    RaiseException('The TUN service did not install; Setup is aborting instead of leaving Ralysnd Ember without it.');
  end;
  // REPAIR 2092 (rescan 2091 lane D Low 7): the Go install
  // verb starts the service to prove it, and it used to be
  // left RUNNING after Setup — a resident SYSTEM service
  // the user never asked to start (idle-stop was the only
  // backstop). Restore the pre-install running state: a
  // service that was running before the upgrade stays
  // running; a fresh/stopped one is stopped again. It is
  // demand-start — the app starts it when a TUN session
  // needs it. A stop failure is named, never silent, but
  // does not abort a completed install.
  if not TunServiceWasRunning then
  begin
    if StopServiceAndWait(TunServiceName) then
      Log('InstallTunService: TUN service installed and stopped again (it was not running before Setup; demand-start on first TUN session)')
    else
    begin
      Log('InstallTunService: TUN service installed but did not stop again — left running, idle-stop is the backstop');
      SuppressibleMsgBox('Ralysnd Ember is installed, but its TUN service did not stop after Setup proved it. It stops itself when idle, and no tunnel is active.', mbInformation, MB_OK, IDOK);
    end;
  end;
end;

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if CurStep = ssPostInstall then
  begin
    InstallTunService;
    RegDeleteValue(HKCU, KeptKey, KeptValue);
    RegDeleteKeyIfEmpty(HKCU, KeptKey);
  end;
  // ssDone fires only after a successful install: it tells
  // DeinitializeSetup a completed Setup (nothing to restore)
  // from an aborted one (the §2.8 abort-honour paths).
  if CurStep = ssDone then
    SetupCompletedOK := True;
end;

// --- Uninstall (R-41/R-42) ------------------------------------
// BUILD 2061 (W-UNINSTALL, a): stop the running app BEFORE the
// uninstall gates run -----------------------------------------
// The v2060 verdict's blocked uninstall ("اپ قبلی هم اصلا پاک
// نمیشه"): CloseApplications=force is INSTALL-ONLY, so the
// v2059 uninstaller ran RunUninstallCleanup + RemoveTunService
// against a LIVE app — a live app holds its engines, its
// AmneziaWG tunnels and the kill switch armed, and every one
// of those gates then fails and aborts the whole uninstall.
// The uninstaller now closes the app FIRST (REPAIR 2091
// Medium 17: by Ember-owned PID only — executable under
// {app} — never taskkill /IM by image name):
//   1. taskkill /PID (no /F): WM_CLOSE — the app's own quit
//      path (main.js before-quit settleForQuit: engines
//      stopped, kill switch disarmed by the app itself),
//      20 s to go.
//   2. taskkill /F /T /PID: the hung-app fallback, 10 s to
//      go — /T rides the same invocation so the tree kill
//      includes the detached Mozilla core (GATE B1).
//   3. Still there: ABORT LOUDLY (RaiseException) — the
//      uninstall does NOT proceed to deletion while a tunnel
//      may be live (R-41: never leave a live tunnel or
//      auto-start service behind). Nothing is deleted, the app
//      stays installed, and the message names the process and
//      tells the user to restart Windows and retry. A
//      not-running app is the fast path: nothing is killed and
//      nothing is waited on.
//   4. The Mozilla core is then killed explicitly and proved
//      gone (GATE B1): the arman driver spawns it detached, so
//      it outlives the app by design and no other gate
//      enumerates processes. A core that will not stop aborts
//      loudly too.
// What is stopped, in order: the app exe, then its detached
// Mozilla core (its own quit path stops its engine children;
// the /F /T fallback kills the exe tree, and any orphaned
// engine service is then caught by the gates below — the
// cleanup still removes every
// AmneziaWGTunnel$* service, and the TUN service is still
// stop-proved + uninstalled — never by deleting files under
// it). The stop runs in silent uninstalls too (no UI there:
// the abort surfaces as the uninstaller's exit code).

// REPAIR 2091 (rescan 2090 Medium 17): processes are stopped
// by OWNED PID, never by image name. taskkill /IM killed
// every same-named process on the machine — a real Firefox
// VPN core, another user's Ember session. A process is
// Ember's only when its ExecutablePath sits under {app};
// enumeration is a PowerShell/CIM query (tasklist cannot
// report paths), written to the ACL-locked SecureDir
// (round 2 Low) and rewritten on every enumeration —
// never reused from {tmp}. Foreign same-named
// processes are logged and left alone. Enumeration failure
// is "unknown" (-1), never "none": the stop path then checks
// by name and aborts for a manual close rather than killing
// blind or proceeding over a possibly-live tunnel.

function OwnedPidScriptPath: String;
begin
  // Round 2 (Low): the ACL-locked folder, never {tmp}
  // directly — this script runs elevated and its output
  // selects taskkill targets.
  Result := SecureFilePath('ember-owned-pids.ps1');
end;

function EnsureOwnedPidScript: Boolean;
var
  Script: String;
  ScriptPath: String;
  Written: AnsiString;
  WrittenStr: String;
begin
  Result := False;
  ScriptPath := OwnedPidScriptPath;
  if ScriptPath = '' then
  begin
    Log('EnsureOwnedPidScript: no ACL-locked folder — enumeration will report unknown instead of running a script from {tmp}');
    Exit;
  end;
  // Round 2 (Low): ALWAYS rewritten from the string below,
  // never reused when a file of that name already exists —
  // reuse trusted whatever sat in {tmp} under a predictable
  // name. The read-back proves the bytes on disk are the
  // bytes this uninstaller meant to run elevated.
  Script :=
    'param([string]$Name,[string]$Root)' + #13#10 +
    '$ErrorActionPreference = ''Stop''' + #13#10 +
    '$rootFull = [IO.Path]::GetFullPath($Root).TrimEnd(''\'') + ''\''' + #13#10 +
    'Get-CimInstance Win32_Process -Filter "Name=''$Name''" | ForEach-Object {' + #13#10 +
    '  $p = $_.ExecutablePath' + #13#10 +
    '  $owned = $false' + #13#10 +
    '  if ($p) { try { $owned = [IO.Path]::GetFullPath($p).StartsWith($rootFull, [StringComparison]::OrdinalIgnoreCase) } catch {} }' + #13#10 +
    '  if ($owned) { "PID $($_.ProcessId)" } else { "FOREIGN $($_.ProcessId)" }' + #13#10 +
    '}' + #13#10 +
    Chr(39) + 'DONE' + Chr(39) + #13#10;
  if not SaveStringToFile(ScriptPath, Script, False) then
    Exit;
  if not LoadStringFromFile(ScriptPath, Written) then
    Exit;
  WrittenStr := Written;
  Result := WrittenStr = Script;
  if not Result then
    Log('EnsureOwnedPidScript: the written enumeration script does not read back as written — refusing to run it elevated');
end;

// IsAllDigits guards every PID before it is embedded in a
// taskkill command line.
function IsAllDigits(S: String): Boolean;
var
  I: Integer;
begin
  Result := Length(S) > 0;
  for I := 1 to Length(S) do
    if (S[I] < '0') or (S[I] > '9') then
      Result := False;
end;

// OwnedProcessPids fills Pids with the PIDs of Name processes
// whose executable sits under {app} and returns their count,
// or -1 when enumeration itself failed (unknown — the caller
// must not read that as "none running").
function OwnedProcessPids(Name: String; var Pids: TArrayOfString): Integer;
var
  ResultCode: Integer;
  OutFile: String;
  Lines: TArrayOfString;
  I, P: Integer;
  Pid: String;
  SawDone: Boolean;
begin
  Result := -1;
  SetArrayLength(Pids, 0);
  if not EnsureOwnedPidScript then
  begin
    Log('OwnedProcessPids: could not write the enumeration script');
    Exit;
  end;
  // Round 2 (Low): the output selects taskkill targets,
  // so it is written and read back inside SecureDir only.
  OutFile := SecureFilePath('ember-owned-pids.txt');
  if OutFile = '' then
  begin
    Log('OwnedProcessPids: no ACL-locked folder for the enumeration output — reporting unknown');
    Exit;
  end;
  DeleteFile(OutFile);
  ResultCode := -1;
  if not Exec(ExpandConstant('{cmd}'),
    '/C powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' +
    OwnedPidScriptPath + '" -Name "' + Name + '" -Root "' +
    ExpandConstant('{app}') + '" > "' + OutFile + '" 2>nul',
    '', SW_HIDE, ewWaitUntilTerminated, ResultCode) or (ResultCode <> 0) then
  begin
    Log('OwnedProcessPids: enumeration of ' + Name + ' failed (exit ' + IntToStr(ResultCode) + ')');
    Exit;
  end;
  if not LoadStringsFromFile(OutFile, Lines) then
  begin
    Log('OwnedProcessPids: enumeration output for ' + Name + ' could not be read');
    Exit;
  end;
  // REPAIR 2092 (Low 9): the script's DONE sentinel must
  // be present — a truncated enumeration (killed
  // PowerShell, partial redirect) was accepted as a
  // complete list, so a live owned process could be
  // missed and the uninstall proceed over it.
  SawDone := False;
  Result := 0;
  for I := 0 to GetArrayLength(Lines) - 1 do
  begin
    if Trim(Lines[I]) = 'DONE' then
    begin
      SawDone := True;
      Continue;
    end;
    P := Pos(' ', Lines[I]);
    if P = 0 then
      Continue;
    Pid := Trim(Copy(Lines[I], P + 1, Length(Lines[I])));
    if not IsAllDigits(Pid) then
      Continue;
    if Copy(Lines[I], 1, P - 1) = 'PID' then
    begin
      SetArrayLength(Pids, GetArrayLength(Pids) + 1);
      Pids[GetArrayLength(Pids) - 1] := Pid;
      Result := Result + 1;
    end
    else if Copy(Lines[I], 1, P - 1) = 'FOREIGN' then
      Log('OwnedProcessPids: ' + Name + ' PID ' + Pid + ' is not under {app} — foreign, left alone');
  end;
  if not SawDone then
  begin
    Log('OwnedProcessPids: enumeration of ' + Name + ' has no DONE sentinel (truncated?) — reporting unknown');
    SetArrayLength(Pids, 0);
    Result := -1;
  end;
end;

// ProcessRunningByName is ONLY the enumeration-failure
// fallback verdict (is anything same-named running at all);
// it never selects a kill target.
function ProcessRunningByName(Name: String): Boolean;
var
  ResultCode: Integer;
begin
  Result := Exec(ExpandConstant('{cmd}'),
    '/C tasklist /FI "IMAGENAME eq ' + Name + '" /NH | find /I "' + Name + '" >nul 2>&1',
    '', SW_HIDE, ewWaitUntilTerminated, ResultCode) and (ResultCode = 0);
end;

// AppProcessRunning: an Ember-owned app process exists.
// Unknown enumeration counts as running (fail closed — the
// recheck before the gates must not wave a live app through).
function AppProcessRunning: Boolean;
var
  Pids: TArrayOfString;
begin
  Result := OwnedProcessPids(AppExeName, Pids) <> 0;
end;

// CoreProcessRunning: an Ember-owned Mozilla core exists
// (same fail-closed unknown rule).
function CoreProcessRunning: Boolean;
var
  Pids: TArrayOfString;
begin
  Result := OwnedProcessPids(CoreExeName, Pids) <> 0;
end;

// WaitForOwnedProcessGone polls owned-PID enumeration (1 s,
// Seconds budget — each poll spawns PowerShell, so 500 ms
// polling would churn). True only on a proven zero.
function WaitForOwnedProcessGone(Name: String; Seconds: Integer): Boolean;
var
  Tries: Integer;
  Pids: TArrayOfString;
begin
  Result := False;
  for Tries := 0 to Seconds - 1 do
  begin
    if OwnedProcessPids(Name, Pids) = 0 then
    begin
      Result := True;
      Exit;
    end;
    Sleep(1000);
  end;
  Result := OwnedProcessPids(Name, Pids) = 0;
end;

function WaitForAppGone(Seconds: Integer): Boolean;
begin
  Result := WaitForOwnedProcessGone(AppExeName, Seconds);
end;

function WaitForCoreGone(Seconds: Integer): Boolean;
begin
  Result := WaitForOwnedProcessGone(CoreExeName, Seconds);
end;

// AbortStillRunning aborts the uninstall with nothing deleted:
// the named process would not stop, so a tunnel may still be
// live (R-41). The message leads with the actionable advice
// (BUILD 2061 GATE, L5): after taskkill /F has failed, "close
// the app yourself" asks for what just proved impossible —
// restart Windows and run the uninstall again.
procedure AbortStillRunning(What: String);
begin
  SuppressibleMsgBox('Restart Windows and run the uninstall again — ' + What + ' is still running and did not close, so the uninstall is stopping before anything is deleted. Deleting files under a live tunnel could leave a tunnel or service behind.', mbCriticalError, MB_OK, IDOK);
  RaiseException('The running ' + What + ' did not stop; the uninstall is aborting with Ralysnd Ember still installed.');
end;

// KillOwnedPids taskkills exactly the given PIDs. Force=False
// is the graceful WM_CLOSE; Force=True adds /F /T (tree, for
// the app's engine children).
procedure KillOwnedPids(Pids: TArrayOfString; Force: Boolean);
var
  ResultCode: Integer;
  I: Integer;
  Params: String;
begin
  for I := 0 to GetArrayLength(Pids) - 1 do
  begin
    if not IsAllDigits(Pids[I]) then
      Continue;
    if Force then
      Params := '/C taskkill /F /T /PID ' + Pids[I] + ' >nul 2>&1'
    else
      Params := '/C taskkill /PID ' + Pids[I] + ' >nul 2>&1';
    Exec(ExpandConstant('{cmd}'), Params, '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  end;
end;

procedure StopRunningApp;
var
  Pids: TArrayOfString;
  Count: Integer;
begin
  Count := OwnedProcessPids(AppExeName, Pids);
  if Count < 0 then
  begin
    // Enumeration failed: never kill by name, never proceed
    // blind. If nothing same-named runs, there is nothing to
    // stop; otherwise the user closes it and retries.
    if ProcessRunningByName(AppExeName) or ProcessRunningByName(CoreExeName) then
    begin
      SuppressibleMsgBox('The uninstaller could not check which Ralysnd Ember processes belong to this install, and a process with that name is running. Close Ralysnd Ember yourself, then run the uninstall again. Nothing was deleted.', mbCriticalError, MB_OK, IDOK);
      RaiseException('Process ownership could not be enumerated; the uninstall is aborting with Ralysnd Ember still installed.');
    end;
    Log('StopRunningApp: enumeration unavailable but no same-named process runs — nothing to stop');
    Exit;
  end;
  if Count > 0 then
  begin
    Log('StopRunningApp: closing the running app by owned PID (graceful taskkill first — WM_CLOSE, the app''s own quit path)');
    KillOwnedPids(Pids, False);
    if WaitForAppGone(20) then
    begin
      Log('StopRunningApp: the app closed gracefully');
    end
    else
    begin
      // The /F kill takes /T on the SAME invocation — a later
      // /T after the parent is dead has no tree left to walk.
      // Re-enumerate first: PIDs may have changed (respawn).
      Log('StopRunningApp: the app did not close on WM_CLOSE — forcing it (taskkill /F /T by owned PID)');
      if OwnedProcessPids(AppExeName, Pids) > 0 then
        KillOwnedPids(Pids, True);
      if WaitForAppGone(10) then
      begin
        Log('StopRunningApp: the app is gone after taskkill /F /T');
      end
      else
      begin
        AbortStillRunning('Ralysnd Ember process');
      end;
    end;
  end
  else
  begin
    Log('StopRunningApp: no running Ember-owned Ralysnd Ember process — nothing to stop');
  end;
  // BUILD 2061 (GATE, B1): the Mozilla core outlives the app by
  // design when the app is killed — detached spawn, cooperative
  // stop only. A graceful close can also leave it behind when
  // the driver's stop fails silently. Kill the Ember-owned
  // core explicitly (by PID, REPAIR 2091 Medium 17 — a foreign
  // firefox-vpn-core.exe is another client's and survives) and
  // prove it gone before any gate runs. This sweep runs even
  // when the app was never running — an orphaned core from an
  // earlier crashed run is still a live tunnel.
  Count := OwnedProcessPids(CoreExeName, Pids);
  if Count < 0 then
  begin
    if ProcessRunningByName(CoreExeName) then
    begin
      SuppressibleMsgBox('The uninstaller could not check which Mozilla core processes belong to this install, and a process with that name is running. Close Ralysnd Ember yourself, then run the uninstall again. Nothing was deleted.', mbCriticalError, MB_OK, IDOK);
      RaiseException('Core process ownership could not be enumerated; the uninstall is aborting with Ralysnd Ember still installed.');
    end;
  end
  else if Count > 0 then
  begin
    Log('StopRunningApp: stopping the orphaned Ember-owned Mozilla core (firefox-vpn-core.exe) by PID');
    KillOwnedPids(Pids, True);
    if not WaitForCoreGone(10) then
    begin
      AbortStillRunning('Mozilla core (firefox-vpn-core.exe)');
    end;
    Log('StopRunningApp: the Mozilla core is gone');
  end;
end;

// ReadCleanupFailureReport — BUILD 2061 (W-UNINSTALL, b): the
// cleanup writes its aggregated failure list (one per line) to
// {app}\uninstall-cleanup-failures.txt when it fails, and
// removes any stale copy when it starts, so a list shown here
// is always this run's. Inno reads it back so the abort
// message names the failures instead of showing only an exit
// code. Returns '' when there is no report file (the cleanup
// never wrote one — e.g. it died before running — or this is
// not the cleanup verb). At most 8 lines are shown; the rest
// are counted and the report path is named so the full list
// stays findable in {app}.
function ReadCleanupFailureReport(FileName: String): String;
var
  Lines: TArrayOfString;
  I, Shown, Total: Integer;
begin
  Result := '';
  if (FileName = '') or not FileExists(FileName) then
    Exit;
  if not LoadStringsFromFile(FileName, Lines) then
    Exit;
  // BUILD 2061 (GATE, L4): count only non-empty lines — blank
  // lines are skipped from display, so they must not inflate
  // the "... and N more" total either.
  Total := 0;
  for I := 0 to GetArrayLength(Lines) - 1 do
    if Lines[I] <> '' then
      Total := Total + 1;
  Shown := 0;
  for I := 0 to GetArrayLength(Lines) - 1 do
  begin
    if (Lines[I] <> '') and (Shown < 8) then
    begin
      // BUILD 2061 (GATE, M4): cap each shown line at 200 chars
      // — a failure line carrying unbounded helper output must
      // not make the message box enormous.
      if Length(Lines[I]) > 200 then
        Lines[I] := Copy(Lines[I], 1, 200) + '…';
      Result := Result + #13#10 + '  - ' + Lines[I];
      Shown := Shown + 1;
    end;
  end;
  if Total > 8 then
    Result := Result + #13#10 + '  ... and ' + IntToStr(Total - 8) +
      ' more — full list in ' + FileName;
end;

// RunServiceUninstall is RunServiceInstall's mirror: it runs
// one uninstall verb and CHECKS its exit code.
// BUILD 2061 (b): DetailFile names a failure-report file to
// read into the abort message when the verb fails (the
// cleanup's report); '' for verbs with no such report.
function RunServiceUninstall(FileName, LabelName, Params, DetailFile: String): Boolean;
var
  ResultCode: Integer;
  Msg, Detail: String;
begin
  // REPAIR 2094 (CI 50179791783): WorkingDir {tmp}, never
  // the inherited cwd — a cleanup process whose cwd sits
  // inside {app}\user-data blocks delete-data's folder
  // deletion on Windows (EPERM on the folder itself).
  Result := Exec(FileName, Params, ExpandConstant('{tmp}'), SW_HIDE, ewWaitUntilTerminated, ResultCode);
  if not Result then
  begin
    Msg := 'The uninstaller could not start the ' + LabelName + ' uninstaller (' + FileName + '). It is still installed — Ralysnd Ember is NOT being uninstalled, so nothing is left pointing at deleted files.';
    Detail := ReadCleanupFailureReport(DetailFile);
    if Detail <> '' then
      Msg := Msg + #13#10 + 'The cleanup reported:' + Detail;
    Msg := Msg + #13#10 + 'Run the uninstall again.';
    SuppressibleMsgBox(Msg, mbCriticalError, MB_OK, IDOK);
    Exit;
  end;
  if ResultCode <> 0 then
  begin
    Msg := 'Removing the ' + LabelName + ' failed (exit code ' + IntToStr(ResultCode) + '). It is still installed — Ralysnd Ember is NOT being uninstalled, so nothing is left pointing at deleted files.';
    Detail := ReadCleanupFailureReport(DetailFile);
    if Detail <> '' then
      Msg := Msg + #13#10 + 'The cleanup reported:' + Detail;
    Msg := Msg + #13#10 + 'Run the uninstall again.';
    SuppressibleMsgBox(Msg, mbCriticalError, MB_OK, IDOK);
    Result := False;
  end;
end;

// RunUninstallCleanup runs the app exe's headless cleanup mode
// (R-42: AmneziaWGTunnel$* enumeration, the OpenVPN adapter,
// keep/delete-data) BEFORE any file is deleted. Its failure
// raises, aborting the uninstall — the RemoveBundledServices
// discipline: never leave an auto-start tunnel service or an
// adapter pointing at files the uninstaller then deletes.
// SweepCleanupTempProfiles removes the cleanup child's
// throwaway Chromium profile(s) from %TEMP% after Exec
// returns (REPAIR 2094, rescan 56e526f L2: main.js points
// cleanup userData at %TEMP%\ralysnd-ember-uninstall-
// cleanup-<random> and deletes it after the duties, but
// Chromium handles held until process exit can strand it —
// and a crashed earlier cleanup strands one too).
//
// REPAIR 2094 (rescan 63e08d4 L2): this sweep runs
// ELEVATED, so a same-named folder is never enough proof
// for a recursive DelTree — a planted junction, a foreign
// folder, or a concurrent uninstall's live profile all
// match the name. A candidate is deleted only when ALL
// of these hold (CleanupProfileSweepEligible, re-proved
// immediately before DelTree to narrow the swap race):
//   * neither the folder nor anything inside it is a
//     reparse point/junction (FILE_ATTRIBUTE_REPARSE_POINT,
//     $400 — literal, the named constant is not relied on);
//   * it carries main.js's ownership marker
//     (ember-cleanup-profile.marker: magic line + pid +
//     local creation stamp + this folder's exact name),
//     written only into a directory the cleanup process
//     itself exclusively created;
//   * concurrent-safe: the marker pid is dead (a live pid
//     keeps the folder; pid reuse is outlived only past
//     24 h, far beyond the cleanup's 120 s deadline), AND
//   * age gate: a folder that already existed before this
//     uninstall launched its cleanup child (snapshot
//     below) must be at least 1 h old — a young
//     pre-existing folder may be another uninstall's live
//     profile. A folder that appeared during this run
//     with a dead marker pid is this run's own stranded
//     profile (or a finished concurrent one) and goes now,
//     so the leaves-behind backstop keeps working.
// Anything refused is logged by name + reason and left
// alone; it holds no user data either way.
function EmberOpenProcess(dwDesiredAccess: DWORD;
  bInheritHandle: BOOL; dwProcessId: DWORD): THandle;
  external 'OpenProcess@kernel32.dll stdcall';
function EmberCloseHandle(hObject: THandle): BOOL;
  external 'CloseHandle@kernel32.dll stdcall';
function EmberGetLastError: DWORD;
  external 'GetLastError@kernel32.dll stdcall';

// CleanupProfileProcessAlive: PROCESS_QUERY_LIMITED_
// INFORMATION ($1000) open; ERROR_ACCESS_DENIED (5) means
// the process exists but is not ours to query — alive,
// fail closed. Any external failure also fails closed.
function CleanupProfileProcessAlive(Pid: Integer): Boolean;
var
  H: THandle;
begin
  Result := True;
  if Pid <= 0 then
  begin
    Result := False;
    Exit;
  end;
  try
    H := EmberOpenProcess($1000, False, Pid);
    if H <> 0 then
    begin
      EmberCloseHandle(H);
      Result := True;
    end
    else
      Result := EmberGetLastError = 5;
  except
    Result := True;
  end;
end;

// CleanupProfileSuffixOk: exactly the mkdtemp/pid shape —
// the fixed prefix plus a non-empty alphanumeric suffix.
function CleanupProfileSuffixOk(Name: String): Boolean;
var
  Suffix: String;
  J: Integer;
begin
  Result := False;
  if Copy(Name, 1, Length('ralysnd-ember-uninstall-cleanup-')) <>
     'ralysnd-ember-uninstall-cleanup-' then
    Exit;
  Suffix := Copy(Name,
    Length('ralysnd-ember-uninstall-cleanup-') + 1, MaxInt);
  if Suffix = '' then
    Exit;
  for J := 1 to Length(Suffix) do
    if Pos(Suffix[J],
      'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789') = 0 then
      Exit;
  Result := True;
end;

// CleanupStampToDaysSecs parses a local
// 'yyyy-mm-dd hh:nn:ss' stamp (main.js writes the marker
// stamp from local Date components; GetDateTimeString
// reads the same local clock) into days-from-epoch +
// seconds-of-day, so an age is a subtraction — no
// timezone conversion on either side. Out-of-range or
// malformed stamps fail closed.
function CleanupStampToDaysSecs(S: String;
  var Days: Integer; var Secs: Integer): Boolean;
var
  Y, Mo, D, H, Mi, Se, I, Ya, Era, Yoe, Doy, Doe: Integer;
begin
  Result := False;
  Days := 0;
  Secs := 0;
  if Length(S) <> 19 then
    Exit;
  if (S[5] <> '-') or (S[8] <> '-') or (S[11] <> ' ') or
     (S[14] <> ':') or (S[17] <> ':') then
    Exit;
  for I := 1 to 19 do
    if (I <> 5) and (I <> 8) and (I <> 11) and (I <> 14) and
       (I <> 17) and (Pos(S[I], '0123456789') = 0) then
      Exit;
  Y := StrToIntDef(Copy(S, 1, 4), 0);
  Mo := StrToIntDef(Copy(S, 6, 2), 0);
  D := StrToIntDef(Copy(S, 9, 2), 0);
  H := StrToIntDef(Copy(S, 12, 2), 0);
  Mi := StrToIntDef(Copy(S, 15, 2), 0);
  Se := StrToIntDef(Copy(S, 18, 2), 0);
  if (Y < 2020) or (Y > 2100) or (Mo < 1) or (Mo > 12) or
     (D < 1) or (D > 31) or (H > 23) or (Mi > 59) or
     (Se > 60) then
    Exit;
  Ya := Y;
  if Mo <= 2 then
    Ya := Y - 1;
  Era := Ya div 400;
  Yoe := Ya - Era * 400;
  if Mo > 2 then
    Doy := (153 * (Mo - 3) + 2) div 5 + D - 1
  else
    Doy := (153 * (Mo + 9) + 2) div 5 + D - 1;
  Doe := Yoe * 365 + Yoe div 4 - Yoe div 100 + Doy;
  Days := Era * 146097 + Doe - 719468;
  Secs := H * 3600 + Mi * 60 + Se;
  Result := True;
end;

// CleanupProfileMarkerProof reads the ownership marker
// and returns the owning pid + the profile's age in
// seconds. Exactly one pid=/created=/profile= line each,
// the profile line naming THIS folder, a parseable
// creation stamp not implausibly in the future.
function CleanupProfileMarkerProof(Dir, Name: String;
  var Pid: Integer; var AgeSec: Integer): Boolean;
var
  Lines: TArrayOfString;
  I, J, PidCount, CreatedCount, ProfileCount: Integer;
  PidText, CreatedText: String;
  CrDays, CrSecs, NowDays, NowSecs: Integer;
begin
  Result := False;
  Pid := 0;
  AgeSec := 0;
  if not LoadStringsFromFile(
       AddBackslash(Dir) + 'ember-cleanup-profile.marker',
       Lines) then
    Exit;
  if GetArrayLength(Lines) < 4 then
    Exit;
  if Lines[0] <> 'Ralysnd Ember uninstall cleanup profile' then
    Exit;
  PidCount := 0;
  CreatedCount := 0;
  ProfileCount := 0;
  PidText := '';
  CreatedText := '';
  for I := 1 to GetArrayLength(Lines) - 1 do
  begin
    if Copy(Lines[I], 1, 4) = 'pid=' then
    begin
      PidCount := PidCount + 1;
      PidText := Copy(Lines[I], 5, MaxInt);
    end
    else if Copy(Lines[I], 1, 8) = 'created=' then
    begin
      CreatedCount := CreatedCount + 1;
      CreatedText := Copy(Lines[I], 9, MaxInt);
    end
    else if Copy(Lines[I], 1, 8) = 'profile=' then
    begin
      ProfileCount := ProfileCount + 1;
      if Copy(Lines[I], 9, MaxInt) <> Name then
        Exit;
    end;
  end;
  if (PidCount <> 1) or (CreatedCount <> 1) or
     (ProfileCount <> 1) then
    Exit;
  if (PidText = '') or (Length(PidText) > 10) then
    Exit;
  for J := 1 to Length(PidText) do
    if Pos(PidText[J], '0123456789') = 0 then
      Exit;
  Pid := StrToIntDef(PidText, 0);
  if Pid <= 0 then
    Exit;
  if not CleanupStampToDaysSecs(CreatedText, CrDays, CrSecs) then
    Exit;
  if not CleanupStampToDaysSecs(
       GetDateTimeString('yyyy/mm/dd hh:nn:ss', '-', ':'),
       NowDays, NowSecs) then
    Exit;
  AgeSec := (NowDays - CrDays) * 86400 + (NowSecs - CrSecs);
  if AgeSec < -600 then
    Exit;
  if AgeSec < 0 then
    AgeSec := 0;
  Result := True;
end;

// CleanupProfileTreeHasReparse returns True when the tree
// is unsafe for an elevated recursive DelTree: any entry
// is a reparse point/junction/symlink, the tree is
// unreadable, or it exceeds the depth/entry caps (a real
// throwaway Chromium profile is far below both; exceeding
// them means this is not one — refuse, fail closed).
function CleanupProfileTreeHasReparse(Dir: String;
  Depth: Integer; var Count: Integer): Boolean;
var
  FindRec: TFindRec;
begin
  Result := True;
  if Depth > 16 then
    Exit;
  if not FindFirst(AddBackslash(Dir) + '*', FindRec) then
    Exit;
  Result := False;
  try
    repeat
      if (FindRec.Name <> '.') and (FindRec.Name <> '..') then
      begin
        Count := Count + 1;
        if Count > 20000 then
          Result := True
        else if (FindRec.Attributes and $400) <> 0 then
          Result := True
        else if ((FindRec.Attributes and
                  FILE_ATTRIBUTE_DIRECTORY) <> 0) and
                CleanupProfileTreeHasReparse(
                  AddBackslash(Dir) + FindRec.Name,
                  Depth + 1, Count) then
          Result := True;
      end;
    until Result or not FindNext(FindRec);
  finally
    FindClose(FindRec);
  end;
end;

// CleanupProfileSweepEligible is the full gate described
// above; Reason names a refusal for the log.
function CleanupProfileSweepEligible(Dir, Name: String;
  Attributes: Integer; var Reason: String): Boolean;
var
  Pid, AgeSec, Count, I: Integer;
  IsNew: Boolean;
begin
  Result := False;
  Reason := '';
  if (Attributes and $400) <> 0 then
  begin
    Reason := 'reparse point/junction — refused';
    Exit;
  end;
  Count := 0;
  if CleanupProfileTreeHasReparse(Dir, 0, Count) then
  begin
    Reason := 'reparse point/junction inside (or unreadable/oversized tree) — refused';
    Exit;
  end;
  if not CleanupProfileMarkerProof(Dir, Name, Pid, AgeSec) then
  begin
    Reason := 'no valid Ember ownership marker — refused';
    Exit;
  end;
  IsNew := CleanupTempSnapshotTaken;
  if IsNew then
    for I := 0 to GetArrayLength(CleanupTempProfilesBefore) - 1 do
      if Lowercase(CleanupTempProfilesBefore[I]) =
         Lowercase(Name) then
        IsNew := False;
  if CleanupProfileProcessAlive(Pid) and (AgeSec < 86400) then
  begin
    Reason := 'marker pid ' + IntToStr(Pid) +
      ' still alive (concurrent cleanup?) — kept';
    Exit;
  end;
  if (not IsNew) and (AgeSec < 3600) then
  begin
    Reason := 'pre-existing and only ' + IntToStr(AgeSec) +
      's old (age gate 3600s) — kept';
    Exit;
  end;
  Result := True;
end;

// SnapshotCleanupTempProfiles records the matching folder
// names present BEFORE this uninstall's cleanup child
// runs, so the sweep can tell this run's own profile from
// a pre-existing (possibly concurrent/foreign) one.
procedure SnapshotCleanupTempProfiles;
var
  TempDir: String;
  FindRec: TFindRec;
begin
  SetArrayLength(CleanupTempProfilesBefore, 0);
  CleanupTempSnapshotTaken := False;
  TempDir := ExpandConstant('{%TEMP}');
  if TempDir = '' then
    Exit;
  if FindFirst(AddBackslash(TempDir) +
       'ralysnd-ember-uninstall-cleanup-*', FindRec) then
  begin
    try
      repeat
        if ((FindRec.Attributes and FILE_ATTRIBUTE_DIRECTORY) <> 0) and
           CleanupProfileSuffixOk(FindRec.Name) then
        begin
          SetArrayLength(CleanupTempProfilesBefore,
            GetArrayLength(CleanupTempProfilesBefore) + 1);
          CleanupTempProfilesBefore[
            GetArrayLength(CleanupTempProfilesBefore) - 1] :=
            FindRec.Name;
        end;
      until not FindNext(FindRec);
    finally
      FindClose(FindRec);
    end;
  end;
  CleanupTempSnapshotTaken := True;
end;

procedure SweepCleanupTempProfiles;
var
  TempDir, Dir, Reason: String;
  FindRec: TFindRec;
  Stale: TArrayOfString;
  I: Integer;
begin
  TempDir := ExpandConstant('{%TEMP}');
  if TempDir = '' then
    Exit;
  SetArrayLength(Stale, 0);
  if FindFirst(AddBackslash(TempDir) + 'ralysnd-ember-uninstall-cleanup-*', FindRec) then
  begin
    try
      repeat
        if ((FindRec.Attributes and FILE_ATTRIBUTE_DIRECTORY) <> 0) and
           CleanupProfileSuffixOk(FindRec.Name) then
        begin
          Dir := AddBackslash(TempDir) + FindRec.Name;
          if CleanupProfileSweepEligible(Dir, FindRec.Name,
               FindRec.Attributes, Reason) then
          begin
            SetArrayLength(Stale, GetArrayLength(Stale) + 1);
            Stale[GetArrayLength(Stale) - 1] := FindRec.Name;
          end
          else
            Log('RunUninstallCleanup: cleanup temp profile ' +
              Dir + ' NOT swept: ' + Reason);
        end;
      until not FindNext(FindRec);
    finally
      FindClose(FindRec);
    end;
  end;
  for I := 0 to GetArrayLength(Stale) - 1 do
  begin
    Dir := AddBackslash(TempDir) + Stale[I];
    // Re-prove immediately before the elevated DelTree: a
    // folder swapped for a junction (or re-owned by a live
    // cleanup) between enumeration and deletion must not
    // be taken on the earlier verdict.
    Reason := 'gone or not a directory before re-check';
    if FindFirst(Dir, FindRec) then
    begin
      try
        if ((FindRec.Attributes and FILE_ATTRIBUTE_DIRECTORY) <> 0) and
           CleanupProfileSweepEligible(Dir, Stale[I],
             FindRec.Attributes, Reason) then
          Reason := '';
      finally
        FindClose(FindRec);
      end;
    end;
    if Reason <> '' then
    begin
      Log('RunUninstallCleanup: cleanup temp profile ' +
        Dir + ' NOT swept on re-check: ' + Reason);
      Continue;
    end;
    Log('RunUninstallCleanup: sweeping cleanup temp profile ' + Dir);
    if not DelTree(Dir, True, True, True) then
      Log('RunUninstallCleanup: cleanup temp profile ' + Dir +
        ' could not be fully deleted (locked file?) — it holds no user data');
  end;
end;

procedure RunUninstallCleanup;
var
  Params: String;
  CleanupOk: Boolean;
begin
  // BUILD 2055 (CI run 47284789348): the cleanup child died
  // ~0.3 s after launch with exit 0x80000003 — the convicted
  // run-12/13 GPU-death signature on this runner (that
  // generation's GPU FATAL exits the same way, before any
  // cleanup duty can run; the cleanup's own failures all
  // resolve to exit 0/1). Every other packaged-exe launch in
  // this tree already passes the run-12 GPU-FATAL fix flags
  // (HOST_LAUNCH_ARGS in electron/tools/harness2050-host-leg
  // .cjs: '--disable-gpu', '--in-process-gpu' — the pair is
  // required; run 13 convicted the single-flag shape); this
  // Inno invocation was the one launch site without them (a
  // residual flagged since build 2050). The cleanup is
  // headless by design and never needs a GPU. The cleanup
  // branch (host/main-entry.js, wired by main.js) is an
  // argv.includes check, unaffected by the extra switches,
  // which Chromium consumes itself.
  Params := '--disable-gpu --in-process-gpu --uninstall-cleanup';
  if DeleteAllData then
    Params := Params + ' --delete-data';
  // BUILD 2061 (b): the cleanup's failure report
  // ({app}\uninstall-cleanup-failures.txt) is read back into
  // the abort message when the verb fails.
  // BUILD 2061 (GATE, H2): delete any stale report BEFORE
  // invoking the cleanup verb. The cleanup removes its own
  // stale copy only when it actually starts — if the child
  // dies on launch, a report left by an EARLIER failed run
  // would otherwise be shown as this run's diagnosis.
  // Best-effort: the return is ignored, the verb below is the
  // verdict either way.
  DeleteFile(ExpandConstant('{app}\uninstall-cleanup-failures.txt'));
  // REPAIR 2094 (56e526f L3): same stale-evidence discipline
  // for the cleanup evidence log — the child truncates it when
  // it starts, this covers a child that dies on launch.
  DeleteFile(ExpandConstant('{app}\uninstall-cleanup.log'));
  // REPAIR 2094 (rescan 63e08d4 L2): snapshot the matching
  // temp profiles BEFORE the cleanup child runs, so the
  // post-Exec sweep can age-gate pre-existing folders
  // (concurrent/foreign) while still taking this run's own
  // stranded profile immediately.
  SnapshotCleanupTempProfiles;
  CleanupOk := False;
  try
    CleanupOk := RunServiceUninstall(ExpandConstant('{app}\{#AppExe}'), 'uninstall cleanup', Params,
      ExpandConstant('{app}\uninstall-cleanup-failures.txt'));
  finally
    // REPAIR 2094 (56e526f L2): the temp profile goes whether
    // the cleanup succeeded, failed or could not start.
    SweepCleanupTempProfiles;
  end;
  if not CleanupOk then
    RaiseException('The uninstall cleanup did not complete; the uninstall is aborting with Ralysnd Ember still installed.');
end;

// RemoveTunService removes the TUN service (R-15: its own
// uninstall verb, unchanged). A failure raises and aborts the
// uninstall before [UninstallDelete] deletes any file (F-13).
// BUILD 2061 (W-UNINSTALL): the service is stop-proved BEFORE
// its uninstall verb — the verb's own stop has a 20 s budget
// and aborts the uninstall on failure, while this poll is the
// 30 s proven shape. The app is already stopped by
// StopRunningApp, so the service is idle; a service that will
// not stop aborts loudly instead of deleting files under a
// live tunnel (R-41).
procedure RemoveTunService;
var
  BinBefore: String;
  FolderStatus: Integer;
begin
  // REPAIR 2091 (High 2): ownership before stop/uninstall.
  // Absent: do NOT run the uninstall verb — the verb deletes
  // the Program Files\Firefox VPN folder even with no service
  // registered, which may be the foreign client's folder.
  // Foreign: leave it running and untouched; Ember's
  // uninstall is not blocked by another client's service.
  // REPAIR 2091 round 2 (Medium): every branch also removes
  // the service FOLDER ownership-proven
  // (RemoveTunServiceFolders) — the absent branch is the
  // default install's orphan path: the app cleanup already
  // deleted the registration, and {app}\TunService used to
  // survive the whole uninstall.
  if TunServiceOwnership = 0 then
  begin
    Log('RemoveTunService: no FirefoxVPNTun service registered — uninstall verb not run; removing the service folder with the ownership proof captured before the cleanup');
    FolderStatus := RemoveTunServiceFolders(TunOwnershipBeforeCleanup, TunBinaryBeforeCleanup);
    if FolderStatus = 1 then
      AbortTunFolderStuck;
    Exit;
  end;
  if TunServiceOwnership = 2 then
  begin
    Log('RemoveTunService: FirefoxVPNTun is not Ember-owned — left running and untouched; only a live-binary-bound Ember service folder is cleaned, never the folder the foreign binary sits in');
    FolderStatus := RemoveTunServiceFolders(2, ServiceBinaryPath(TunServiceName));
    if FolderStatus = 1 then
      AbortTunFolderStuck;
    SuppressibleMsgBox('The Firefox VPN TUN service on this computer does not belong to Ralysnd Ember, so it was left installed and untouched.', mbInformation, MB_OK, IDOK);
    Exit;
  end;
  BinBefore := ServiceBinaryPath(TunServiceName);
  if not FileExists(ExpandConstant('{app}\core\firefox-vpn-tun.exe')) then
  begin
    // REPAIR 2091 (Medium 18): missing helper, loud — but the
    // registration is Ember-owned (proven above), so remove
    // it directly instead of trapping the uninstall: stop,
    // delete the registration, and clean the service folder
    // ownership-proven (round 2 Medium — the old shape left
    // the folder behind with only a message).
    Log('RemoveTunService: core\firefox-vpn-tun.exe is MISSING — removing the Ember-owned registration directly');
    if not StopServiceAndWait(TunServiceName) then
    begin
      SuppressibleMsgBox('The Ralysnd Ember TUN service (FirefoxVPNTun) did not stop, so the uninstall is stopping before anything is deleted. Close Ralysnd Ember, wait a few seconds, and run the uninstall again.', mbCriticalError, MB_OK, IDOK);
      RaiseException('The TUN service did not stop; the uninstall is aborting with Ralysnd Ember still installed.');
    end;
    if not DeleteServiceRegistration(TunServiceName) then
    begin
      SuppressibleMsgBox('The Ralysnd Ember TUN service registration could not be removed because its program file is missing. Reinstall Ralysnd Ember, then run the uninstall again.', mbCriticalError, MB_OK, IDOK);
      RaiseException('The TUN service registration could not be removed; the uninstall is aborting with Ralysnd Ember still installed.');
    end;
    FolderStatus := RemoveTunServiceFolders(1, BinBefore);
    if FolderStatus = 1 then
      AbortTunFolderStuck;
    if DirExists(TunCanonicalDir) or DirExists(TunLegacyDir) then
      SuppressibleMsgBox('The TUN service program file was missing, so its registration was removed directly and its known files were cleaned. A service folder may still be present because it holds files that are not Ralysnd Ember''s; those were left untouched.', mbInformation, MB_OK, IDOK)
    else
      SuppressibleMsgBox('The TUN service program file was missing, so its registration and folder were removed directly.', mbInformation, MB_OK, IDOK);
    Exit;
  end;
  if not StopServiceAndWait(TunServiceName) then
  begin
    SuppressibleMsgBox('The Ralysnd Ember TUN service (FirefoxVPNTun) did not stop, so the uninstall is stopping before anything is deleted. Close Ralysnd Ember, wait a few seconds, and run the uninstall again.', mbCriticalError, MB_OK, IDOK);
    RaiseException('The TUN service did not stop; the uninstall is aborting with Ralysnd Ember still installed.');
  end;
  if not RunServiceUninstall(ExpandConstant('{app}\core\firefox-vpn-tun.exe'), 'TUN service', 'uninstall', '') then
    RaiseException('The TUN service did not uninstall; the uninstall is aborting with Ralysnd Ember still installed.');
  // Round 2 (Medium): the verb cleans its folder, but the
  // empty Program Files\Ralysnd Ember parent (custom {app})
  // and any known file the verb left are this sweep's —
  // ownership was proven before the verb ran.
  FolderStatus := RemoveTunServiceFolders(1, BinBefore);
  if FolderStatus = 1 then
    AbortTunFolderStuck;
end;

// --- REPAIR 2091 (rescan 2090 Medium 18): helpers, static
// WFP disarm, legacy adapter — fail loudly, never silent-skip
// The cleanup duties used to skip silently when their helper
// was missing from the tree: tapctl is not even in the
// artifact, so the legacy OpenVPN adapter was never removed,
// and a missing killswitch/sysproxy helper left static WFP
// rules armed / the proxy pointing at a dead port after the
// files were deleted. The uninstaller now checks the helpers
// itself, disarms the static kill switch even with the
// helper gone (the installed {app}\ember-wfp-disarm.ps1,
// copied into the ACL-locked folder and hash-verified),
// removes the legacy adapter via pnputil
// when tapctl could not, and restores the proxy itself
// (RestoreEmberProxy below). A duty that cannot complete
// says so — message + log — instead of skipping in silence.

// CheckUninstallHelpers records which helpers are missing
// from the install tree (MissingHelpers) and logs each one.
procedure CheckUninstallHelpers;
begin
  MissingHelpers := '';
  if not FileExists(ExpandConstant('{app}\core\ember-killswitch.exe')) then
    MissingHelpers := MissingHelpers + ' ember-killswitch.exe';
  if not FileExists(ExpandConstant('{app}\core\ember-sysproxy.exe')) then
    MissingHelpers := MissingHelpers + ' ember-sysproxy.exe';
  if not FileExists(ExpandConstant('{app}\core\firefox-vpn-tun.exe')) then
    MissingHelpers := MissingHelpers + ' firefox-vpn-tun.exe';
  if MissingHelpers <> '' then
    Log('CheckUninstallHelpers: MISSING helper(s) in the install tree:' + MissingHelpers + ' — their duties run through the uninstaller fallbacks, loudly');
end;

// KillSwitchArmedByHelper asks the helper for its state:
// 1 = armed/pending, 0 = disarmed, -1 = unknown (helper
// missing or its answer unreadable).
function KillSwitchArmedByHelper: Integer;
var
  ResultCode: Integer;
  OutFile: String;
  Lines: TArrayOfString;
  I: Integer;
  Text: String;
begin
  Result := -1;
  if not FileExists(ExpandConstant('{app}\core\ember-killswitch.exe')) then
    Exit;
  // Round 2 (Low): the state answer gates the uninstall,
  // so it is written/read inside SecureDir only.
  OutFile := SecureFilePath('ember-killswitch-state.txt');
  if OutFile = '' then
    Exit;
  DeleteFile(OutFile);
  ResultCode := -1;
  if not Exec(ExpandConstant('{cmd}'),
    '/C "' + ExpandConstant('{app}\core\ember-killswitch.exe') + '" state > "' + OutFile + '" 2>nul',
    '', SW_HIDE, ewWaitUntilTerminated, ResultCode) or (ResultCode <> 0) then
    Exit;
  if not LoadStringsFromFile(OutFile, Lines) then
    Exit;
  Text := '';
  for I := 0 to GetArrayLength(Lines) - 1 do
    Text := Text + Lines[I];
  if (Pos('"armed":true', Text) > 0) or (Pos('"pending":true', Text) > 0) then
    Result := 1
  else if Pos('"armed":false', Text) > 0 then
    Result := 0;
end;

// AbortKillSwitchArmed: the static rules are still armed and
// nothing could disarm them — abort before any file is
// deleted, naming the reboot that clears static WFP objects
// (D-01) and the reinstall that restores the helper.
procedure AbortKillSwitchArmed(Detail: String);
begin
  SuppressibleMsgBox('The Ralysnd Ember kill switch is still armed and could not be disarmed (' + Detail + '), so the uninstall is stopping before anything is deleted — deleting the files now could leave this computer blocked. Restart Windows (that clears the kill switch), then run the uninstall again. If it still fails, reinstall Ralysnd Ember first, then uninstall.', mbCriticalError, MB_OK, IDOK);
  RaiseException('The kill switch could not be disarmed; the uninstall is aborting with Ralysnd Ember still installed.');
end;

// DisarmKillSwitchOrAbort proves the static kill switch is
// disarmed before the uninstall proceeds, helper or no
// helper. Helper present: its state is the verdict, and an
// armed switch is disarmed through it and re-proved. Helper
// missing: the installed PowerShell disarm
// ({app}\ember-wfp-disarm.ps1) removes Ember's WFP filters
// by provider GUID and verifies. Runs BEFORE the cleanup so
// a cleanup failure can never strand an armed switch behind
// deleted files.
procedure DisarmKillSwitchOrAbort;
var
  ResultCode: Integer;
  State: Integer;
  ScriptPath, InstalledPath, Hash: String;
begin
  ResultCode := -1;
  State := KillSwitchArmedByHelper;
  if State = 0 then
  begin
    Log('DisarmKillSwitchOrAbort: kill switch already disarmed (helper state)');
    Exit;
  end;
  if State = 1 then
  begin
    Log('DisarmKillSwitchOrAbort: kill switch armed — disarming through the helper');
    if not Exec(ExpandConstant('{app}\core\ember-killswitch.exe'), 'disarm', '',
      SW_HIDE, ewWaitUntilTerminated, ResultCode) or (ResultCode <> 0) then
      AbortKillSwitchArmed('ember-killswitch disarm exited ' + IntToStr(ResultCode));
    if KillSwitchArmedByHelper <> 0 then
      AbortKillSwitchArmed('the helper still reports the kill switch armed after disarm');
    Log('DisarmKillSwitchOrAbort: kill switch disarmed and re-proved');
    Exit;
  end;
  // Helper missing or unreadable: the static disarm script.
  // CI smoke fix 2 (CI 50090088776): the script is the
  // INSTALLED {app}\ember-wfp-disarm.ps1 — extracting a
  // dontcopy file during uninstall is forbidden by Inno
  // (runtime error), which is exactly how the Smoke
  // uninstall died. A missing installed copy (deleted by
  // hand) aborts loudly here, never a silent skip: the
  // abort message names the restart/reinstall recovery.
  // Round 2 (Low): it runs elevated, so it never runs in
  // place from {app} either — it is copied into SecureDir
  // and the copy's SHA-256 must match the pinned hash
  // (either line-ending shape) before PowerShell sees it,
  // so a swapped installed copy refuses instead of running
  // with admin rights. The script writes filters.xml
  // beside itself, which lands in SecureDir with it.
  Log('DisarmKillSwitchOrAbort: helper state unknown (missing helper?) — running the installed static WFP disarm script from the ACL-locked folder, hash-verified');
  InstalledPath := ExpandConstant('{app}\ember-wfp-disarm.ps1');
  if not FileExists(InstalledPath) then
    AbortKillSwitchArmed('the installed static WFP disarm script (' + InstalledPath + ') is missing');
  ScriptPath := SecureFilePath('ember-wfp-disarm.ps1');
  if ScriptPath = '' then
    AbortKillSwitchArmed('no ACL-locked folder could be created for the static WFP disarm script, and it must not run elevated from {app}');
  DeleteFile(ScriptPath);
  if not FileCopy(InstalledPath, ScriptPath, True) then
    AbortKillSwitchArmed('the installed static WFP disarm script could not be copied into the ACL-locked folder');
  Hash := Lowercase(GetSHA256OfFile(ScriptPath));
  if (Hash <> WfpDisarmSha256Lf) and (Hash <> WfpDisarmSha256Crlf) then
    AbortKillSwitchArmed('the static WFP disarm script does not match its pinned SHA-256 (' + Hash + ') — refusing to run it elevated');
  if not Exec(ExpandConstant('{cmd}'),
    '/C powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' +
    ScriptPath + '"',
    '', SW_HIDE, ewWaitUntilTerminated, ResultCode) or (ResultCode <> 0) then
    AbortKillSwitchArmed('the static WFP disarm script exited ' + IntToStr(ResultCode));
  Log('DisarmKillSwitchOrAbort: static WFP disarm script verified no Ember filters remain');
end;

// RemoveOvpnAdapterIfPresent removes the legacy OpenVPN TAP
// adapter when it is still there after the cleanup (tapctl
// is not in the artifact, so the cleanup's tapctl duty
// always skipped — REPAIR 2091 Medium 18). Exact adapter
// name + a TAP/OpenVPN interface description is the
// ownership proof; a same-named adapter of another kind is
// foreign and left alone. Failure is loud (message + log)
// but does not trap the uninstall: a leftover adapter blocks
// nothing, and the message names the manual removal.
procedure RemoveOvpnAdapterIfPresent;
var
  ResultCode: Integer;
  Script, ScriptPath, OutFile: String;
  Written: AnsiString;
  WrittenStr: String;
  Lines: TArrayOfString;
  I: Integer;
begin
  Script :=
    '$ErrorActionPreference = ''Stop''' + #13#10 +
    '$a = Get-NetAdapter -Name ''' + OvpnAdapterName + ''' -ErrorAction SilentlyContinue' + #13#10 +
    'if (-not $a) { ''ABSENT''; exit 0 }' + #13#10 +
    'foreach ($ad in $a) {' + #13#10 +
    '  if ($ad.InterfaceDescription -notmatch ''TAP|OpenVPN'') { "FOREIGN $($ad.InterfaceDescription)"; continue }' + #13#10 +
    '  & pnputil.exe /remove-device $ad.PnPDeviceID | Out-Null' + #13#10 +
    '  if ($LASTEXITCODE -ne 0) { "FAILED $($ad.PnPDeviceID) $LASTEXITCODE"; exit 1 }' + #13#10 +
    '  "REMOVED $($ad.PnPDeviceID)"' + #13#10 +
    '}' + #13#10;
  // Round 2 (Low): script + output in SecureDir only,
  // written fresh and read back before the elevated run.
  ScriptPath := SecureFilePath('ember-ovpn-adapter.ps1');
  OutFile := SecureFilePath('ember-ovpn-adapter.txt');
  if (ScriptPath = '') or (OutFile = '') or
     not SaveStringToFile(ScriptPath, Script, False) or
     not LoadStringFromFile(ScriptPath, Written) then
  begin
    Log('RemoveOvpnAdapterIfPresent: could not write the adapter script in the ACL-locked folder — adapter check skipped loudly instead of running from {tmp}');
    SuppressibleMsgBox('The uninstaller could not check for the old Ralysnd Ember OpenVPN network adapter. If it is still present, remove "' + OvpnAdapterName + '" in Device Manager.', mbInformation, MB_OK, IDOK);
    Exit;
  end;
  WrittenStr := Written;
  if WrittenStr <> Script then
  begin
    Log('RemoveOvpnAdapterIfPresent: the written adapter script does not read back as written — refusing to run it elevated');
    SuppressibleMsgBox('The uninstaller could not check for the old Ralysnd Ember OpenVPN network adapter. If it is still present, remove "' + OvpnAdapterName + '" in Device Manager.', mbInformation, MB_OK, IDOK);
    Exit;
  end;
  DeleteFile(OutFile);
  ResultCode := -1;
  Exec(ExpandConstant('{cmd}'),
    '/C powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' +
    ScriptPath + '" > "' + OutFile + '" 2>nul',
    '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  if LoadStringsFromFile(OutFile, Lines) then
    for I := 0 to GetArrayLength(Lines) - 1 do
      if Lines[I] <> '' then
        Log('RemoveOvpnAdapterIfPresent: ' + Lines[I]);
  if ResultCode <> 0 then
  begin
    Log('RemoveOvpnAdapterIfPresent: adapter removal FAILED (exit ' + IntToStr(ResultCode) + ')');
    SuppressibleMsgBox('The old Ralysnd Ember OpenVPN network adapter could not be removed automatically. The uninstall will continue; remove "' + OvpnAdapterName + '" in Device Manager if it is still present.', mbInformation, MB_OK, IDOK);
  end;
end;

// --- REPAIR 2091 (rescan 2090 Medium 16): system proxy ------
// The uninstaller used to disable ANY 127.0.0.1:* system
// proxy in the uninstalling admin's HKCU — a foreign local
// proxy (another VPN, a dev proxy) was switched off with no
// backup restore and no notice. Now: only Ember's own exact
// servers are touched (the two known SOCKS ports, the
// Mozilla core's port, and the user's configured socksPort),
// the pre-Ember backup is restored when its Owner marker
// proves Ember took it, every user hive is checked (not
// only the admin's), and WinINet is notified so running
// apps drop the dead proxy immediately.
function InternetSetOptionW(hInternet: THandle; dwOption: DWORD;
  lpBuffer: Integer; dwBufferLength: DWORD): BOOL;
  external 'InternetSetOptionW@wininet.dll stdcall';

procedure NotifyProxyChanged;
begin
  try
    // INTERNET_OPTION_SETTINGS_CHANGED (39) + REFRESH (37),
    // the same pair the sysproxy helper announces with.
    InternetSetOptionW(0, 39, 0, 0);
    InternetSetOptionW(0, 37, 0, 0);
  except
  end;
end;

// ConfiguredSocksPort reads settings.socksPort from the
// app's state file ('' when absent/unreadable/out of range).
function ConfiguredSocksPort: String;
var
  Raw: AnsiString;
  Text, Digits: String;
  P, I, Port: Integer;
begin
  Result := '';
  if not LoadStringFromFile(ExpandConstant('{app}\user-data\ember-state.json'), Raw) then
    Exit;
  Text := Raw;
  P := Pos('"socksPort"', Text);
  if P = 0 then
    Exit;
  Text := Copy(Text, P + Length('"socksPort"'), Length(Text));
  P := Pos(':', Text);
  if P = 0 then
    Exit;
  Text := Trim(Copy(Text, P + 1, Length(Text)));
  Digits := '';
  for I := 1 to Length(Text) do
  begin
    if (Text[I] >= '0') and (Text[I] <= '9') then
      Digits := Digits + Text[I]
    else
      Break;
  end;
  Port := StrToIntDef(Digits, 0);
  if (Port >= 1024) and (Port <= 65535) then
    Result := IntToStr(Port);
end;

// IsEmberProxyServer: exact-match against the servers Ember
// sets — socks=127.0.0.1:10808 (Xray), socks=127.0.0.1:20862
// (sing-box), 127.0.0.1:10810 (Mozilla core), and the
// configured socksPort in either spelling. Any other
// 127.0.0.1:* is foreign and never touched.
function IsEmberProxyServer(Server: String): Boolean;
var
  Port: String;
begin
  Result := (Server = 'socks=127.0.0.1:10808') or
    (Server = 'socks=127.0.0.1:20862') or
    (Server = '127.0.0.1:10810') or
    (Server = 'socks=127.0.0.1:10810');
  if Result then
    Exit;
  Port := ConfiguredSocksPort;
  if Port <> '' then
    Result := (Server = 'socks=127.0.0.1:' + Port) or
      (Server = '127.0.0.1:' + Port);
end;

// IsEmberFamilyProxyShape mirrors the helper's isOurFamily:
// enabled loopback server + Ember's exact bypass list + no
// setup script. Used only to refuse restoring a backup that
// is itself an Ember setting (a legacy overwritten backup),
// never to claim a foreign proxy.
function IsEmberFamilyProxyShape(Enabled: Cardinal; Server, Bypass, Script: String): Boolean;
begin
  Result := (Enabled = 1) and (Script = '') and
    (Bypass = EmberProxyBypass) and
    ((Pos('127.0.0.1:', Server) = 1) or (Pos('socks=127.0.0.1:', Server) = 1));
end;

// RestoreProxyInHive restores one hive's proxy when — and
// only when — it is corroborated as Ember's own setting
// (REPAIR 2092, rescan 2091 lane D Medium 3): an exact
// Ember server AND Ember's exact bypass list AND no setup
// script. The server alone is not proof —
// socks=127.0.0.1:10808 is v2rayN's default too, and a
// foreign v2rayN proxy was being "restored" (disabled) by
// Ember's uninstall. Ember's helper always writes the
// exact bypass list and removes the script, so the full
// shape is what Ember leaves; anything else is foreign
// and is left exactly as found, backup key included.
// The shared PreviousProxy backup is deleted ONLY when
// its Owner marker proves Ember's helper took it — a
// foreign/absent Owner means the key is not Ember's to
// destroy (it was deleted unconditionally before, even
// when the backup was not used). Prefix is '' for HKCU,
// '<SID>\' under HKEY_USERS.
procedure RestoreProxyInHive(RootKey: Integer; Prefix, HiveLabel: String);
var
  Enabled, BakEnabled: Cardinal;
  Server, Bypass, Script: String;
  Owner, BakServer, BakBypass, BakScript: String;
  Key, BakKey: String;
  BackupIsOurs: Boolean;
begin
  Key := Prefix + InternetKey;
  BakKey := Prefix + ProxyBackupKey;
  if not RegQueryDWordValue(RootKey, Key, 'ProxyEnable', Enabled) then
    Exit;
  if not RegQueryStringValue(RootKey, Key, 'ProxyServer', Server) then
    Server := '';
  if not RegQueryStringValue(RootKey, Key, 'ProxyOverride', Bypass) then
    Bypass := '';
  if not RegQueryStringValue(RootKey, Key, 'AutoConfigURL', Script) then
    Script := '';
  if (Enabled <> 1) or not IsEmberProxyServer(Server) or
     (Bypass <> EmberProxyBypass) or (Script <> '') then
  begin
    if (Enabled = 1) and (Server <> '') then
      Log('RestoreEmberProxy: ' + HiveLabel + ' proxy "' + Server + '" is not corroborated as Ember''s (exact server + Ember bypass + no setup script required) — left untouched');
    Exit;
  end;
  Log('RestoreEmberProxy: ' + HiveLabel + ' proxy is Ember''s (' + Server + ') — restoring the pre-Ember setting');
  // The backup, only when its Owner marker proves Ember's
  // helper took it and its shape is sane (the helper's
  // readBackup rules).
  BakEnabled := 0;
  BakServer := '';
  BakBypass := '';
  BakScript := '';
  BackupIsOurs := RegQueryStringValue(RootKey, BakKey, 'Owner', Owner) and
    (Pos('firefox-vpn-core:', Owner) = 1);
  if BackupIsOurs then
  begin
    if not RegQueryDWordValue(RootKey, BakKey, 'ProxyEnable', BakEnabled) then
      BakEnabled := 0;
    if not RegQueryStringValue(RootKey, BakKey, 'ProxyServer', BakServer) then
      BakServer := '';
    if not RegQueryStringValue(RootKey, BakKey, 'ProxyOverride', BakBypass) then
      BakBypass := '';
    if not RegQueryStringValue(RootKey, BakKey, 'AutoConfigURL', BakScript) then
      BakScript := '';
    if (BakEnabled > 1) or (Length(BakServer) > 1024) or
       (Length(BakBypass) > 4096) or (Length(BakScript) > 2048) or
       IsEmberFamilyProxyShape(BakEnabled, BakServer, BakBypass, BakScript) then
    begin
      BakEnabled := 0;
      BakServer := '';
      BakBypass := '';
      BakScript := '';
    end;
  end
  else if RegKeyExists(RootKey, BakKey) then
    Log('RestoreEmberProxy: ' + HiveLabel + ' PreviousProxy backup has no Ember Owner marker — left in place (not Ember''s to delete); the Ember proxy itself is switched off');
  // Disable first, enable last (the helper's write shape): a
  // partial write never leaves an enabled proxy pointing at
  // a half-written server. With no proven backup this
  // clears exactly the values Ember wrote (corroborated
  // above), nothing foreign.
  RegWriteDWordValue(RootKey, Key, 'ProxyEnable', 0);
  RegWriteStringValue(RootKey, Key, 'ProxyServer', BakServer);
  RegWriteStringValue(RootKey, Key, 'ProxyOverride', BakBypass);
  if BakScript = '' then
    RegDeleteValue(RootKey, Key, 'AutoConfigURL')
  else
    RegWriteStringValue(RootKey, Key, 'AutoConfigURL', BakScript);
  RegWriteDWordValue(RootKey, Key, 'ProxyEnable', BakEnabled);
  if BackupIsOurs then
    RegDeleteKeyIncludingSubkeys(RootKey, BakKey);
  Log('RestoreEmberProxy: ' + HiveLabel + ' proxy restored (enabled=' + IntToStr(Integer(BakEnabled)) + ' server="' + BakServer + '")');
end;

// RemoveAutostartInHive deletes this hive's startOnBoot Run
// value when it launches the exe being uninstalled (a value
// pointing at another copy — portable, another folder — is
// that copy's and stays). REPAIR 2092 Low 5: this used to
// run in the admin's HKCU only, so another user's entry
// launched a deleted exe at every logon.
procedure RemoveAutostartInHive(RootKey: Integer; Prefix, HiveLabel: String);
var
  Val, ExePath: String;
begin
  if not RegQueryStringValue(RootKey, Prefix + RunKey, '{#AppName}', Val) then
    Exit;
  ExePath := Trim(Val);
  if Copy(ExePath, 1, 1) = '"' then
  begin
    Delete(ExePath, 1, 1);
    if Pos('"', ExePath) > 0 then
      ExePath := Copy(ExePath, 1, Pos('"', ExePath) - 1);
  end
  else if Pos(' ', ExePath) > 0 then
    ExePath := Copy(ExePath, 1, Pos(' ', ExePath) - 1);
  if PathUnderDir(ExePath, ExpandConstant('{app}')) then
  begin
    RegDeleteValue(RootKey, Prefix + RunKey, '{#AppName}');
    Log('RemoveAutostart: ' + HiveLabel + ' autostart entry for the uninstalled exe removed');
  end
  else
    Log('RemoveAutostart: ' + HiveLabel + ' autostart entry points outside {app} ("' + Val + '") — left alone');
end;

// RestoreProxyAndAutostartInHive is the per-hive duty pair.
procedure RestoreProxyAndAutostartInHive(RootKey: Integer;
  Prefix, HiveLabel: String);
begin
  RestoreProxyInHive(RootKey, Prefix, HiveLabel);
  RemoveAutostartInHive(RootKey, Prefix, HiveLabel);
end;

// RestoreEmberProxy checks the uninstalling user's hive,
// every loaded user hive under HKEY_USERS, and every
// LOGGED-OFF user's hive by loading its NTUSER.DAT with
// reg.exe (REPAIR 2092 Low 5 — a logged-off user's Ember
// proxy used to stay on the dead port and their autostart
// entry survived). A hive that cannot be loaded is named
// in the log and in one summary message, never silently
// skipped. Then WinINet is notified.
procedure RestoreEmberProxy;
var
  Names, Sids: TArrayOfString;
  I, ResultCode, LoadFailures, UnloadTries, UnloadAttempt: Integer;
  Sid, ProfilePath, HiveFile, TempName: String;
begin
  RestoreProxyAndAutostartInHive(HKCU, '', 'HKCU');
  if RegGetSubkeyNames(HKU, '', Names) then
    for I := 0 to GetArrayLength(Names) - 1 do
      if (Pos('S-1-5-21-', Names[I]) = 1) and
         (Pos('_Classes', Names[I]) = 0) then
        RestoreProxyAndAutostartInHive(HKU, Names[I] + '\',
          'HKEY_USERS\' + Names[I]);
  // Logged-off profiles: ProfileList names every profile;
  // one whose SID hive is not loaded gets its NTUSER.DAT
  // mounted read/write under a temp name, restored, and
  // unmounted. reg.exe load enables the backup/restore
  // privileges itself; a failure (locked/corrupt hive) is
  // counted and reported, and the unload always runs.
  LoadFailures := 0;
  if RegGetSubkeyNames(HKLM,
       'SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList',
       Sids) then
    for I := 0 to GetArrayLength(Sids) - 1 do
    begin
      Sid := Sids[I];
      if (Pos('S-1-5-21-', Sid) <> 1) or (Pos('.bak', Sid) > 0) then
        Continue;
      if RegKeyExists(HKU, Sid) then
        Continue; // loaded — handled above
      if not RegQueryStringValue(HKLM,
           'SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList\' + Sid,
           'ProfileImagePath', ProfilePath) then
        Continue;
      StringChangeEx(ProfilePath, '%SystemDrive%',
        GetEnv('SystemDrive'), True);
      HiveFile := AddBackslash(ProfilePath) + 'NTUSER.DAT';
      if not FileExists(HiveFile) then
        Continue;
      TempName := 'EmberUninstall-' + Sid;
      if RegKeyExists(HKU, TempName) then
      begin
        Log('RestoreEmberProxy: temp hive name ' + TempName + ' already loaded — profile ' + Sid + ' not checked');
        LoadFailures := LoadFailures + 1;
        Continue;
      end;
      ResultCode := -1;
      if not Exec(ExpandConstant('{sys}\reg.exe'),
           'load "HKU\' + TempName + '" "' + HiveFile + '"', '',
           SW_HIDE, ewWaitUntilTerminated, ResultCode) or
         (ResultCode <> 0) then
      begin
        Log('RestoreEmberProxy: could not load logged-off profile hive ' + HiveFile + ' (reg load exit ' + IntToStr(ResultCode) + ') — that user''s Ember proxy/autostart, if any, was not restored');
        LoadFailures := LoadFailures + 1;
        Continue;
      end;
      try
        RestoreProxyAndAutostartInHive(HKU, TempName + '\',
          'logged-off profile ' + Sid);
      except
        Log('RestoreEmberProxy: restoring logged-off profile ' + Sid + ' raised — unloading its hive anyway');
        LoadFailures := LoadFailures + 1;
      end;
      // Unload needs zero open handles into the hive.
      // Inno's Reg* calls open/close per call, so this
      // process holds none — but a transient foreign
      // handle (AV scan, indexer, a just-exited helper)
      // can still refuse the first unload (same class as
      // the smoke's CI 50148849451). Bounded retry; only
      // a hive still loaded after every try is a failure
      // (counted + reported below, never silent).
      ResultCode := -1;
      UnloadAttempt := 0;
      for UnloadTries := 0 to 19 do
      begin
        UnloadAttempt := UnloadTries + 1;
        ResultCode := -1;
        Exec(ExpandConstant('{sys}\reg.exe'),
          'unload "HKU\' + TempName + '"', '',
          SW_HIDE, ewWaitUntilTerminated, ResultCode);
        if ResultCode = 0 then
          Break;
        if UnloadTries < 19 then
          Sleep(500);
      end;
      if ResultCode <> 0 then
      begin
        Log('RestoreEmberProxy: could not unload temp hive ' + TempName + ' after 20 tries (reg unload exit ' + IntToStr(ResultCode) + ') — it unloads at restart');
        LoadFailures := LoadFailures + 1;
      end
      else if UnloadAttempt > 1 then
        Log('RestoreEmberProxy: temp hive ' + TempName + ' unloaded on try ' + IntToStr(UnloadAttempt) + ' (transient handle holder)');
    end;
  if LoadFailures > 0 then
    SuppressibleMsgBox('Ralysnd Ember could not check ' + IntToStr(LoadFailures) + ' logged-off user profile(s) for a leftover Ember system-proxy or autostart entry. If another user of this computer used Ralysnd Ember, sign in as that user once and turn the system proxy off in Windows settings if it still points at 127.0.0.1.', mbInformation, MB_OK, IDOK);
  NotifyProxyChanged;
end;

// AskDeleteAllData asks the keep/delete question ONCE, at
// usUninstall (F-14: the answer must exist before the cleanup
// helper consumes it). Keep is the first and default button;
// a silent uninstall keeps too — unless the admin who
// invoked the uninstaller passed /DELETEDATA explicitly
// (REPAIR 2092 Low 11: the delete path was untestable in CI
// smoke and unscriptable for admins; the flag only chooses
// delete-vs-keep in a run already invoked elevated).
function AskDeleteAllData: Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 1 to ParamCount do
    if Uppercase(ParamStr(I)) = '/DELETEDATA' then
    begin
      Result := True;
      Exit;
    end;
  if UninstallSilent then
    Exit;
  if not DirExists(ExpandConstant('{app}\user-data')) and
     not DirExists(ExpandConstant('{commonappdata}\Ralysnd Ember')) then
    Exit;
  Result := TaskDialogMsgBox(CustomMessage('DataQuestion'), CustomMessage('DataText'), mbConfirmation,
    MB_YESNO, [CustomMessage('DataKeep'), CustomMessage('DataDelete')], 0) = IDNO;
end;

// Uninstalling: the data question is asked, the running app
// is closed (BUILD 2061 StopRunningApp), and the cleanup +
// service removal run FIRST (usUninstall — a failure aborts
// loudly, F-13); the app's autostart entry goes, and so does a
// Windows proxy setting the app left pointing at its own (now
// gone) proxy; then, at usPostUninstall, the user-data folder
// follows the choice already made. Kept data's folder is noted
// for the next install (HKCU, as the §2.8 fallback expects).
procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  Data: String;
begin
  if CurUninstallStep = usUninstall then
  begin
    // REPAIR 2092 (High 1): discover (and shape-validate)
    // the old per-user install so ownership roots work at
    // uninstall too — KeptDataIn alone never roots anything.
    DiscoverOldInstall;
    // Round 2 (Medium): capture the TUN ownership proof
    // BEFORE anything can delete the registration (the app
    // cleanup does, in the default install) — it is what
    // lets RemoveTunService remove {app}\TunService
    // ownership-proven instead of orphaning it.
    TunOwnershipBeforeCleanup := TunServiceOwnership;
    TunBinaryBeforeCleanup := ServiceBinaryPath(TunServiceName);
    DeleteAllData := AskDeleteAllData;
    // REPAIR 2091 (Medium 18): missing helpers are named up
    // front, loudly — their duties run through the
    // uninstaller fallbacks below, never silent skips.
    CheckUninstallHelpers;
    if MissingHelpers <> '' then
      SuppressibleMsgBox('Some Ralysnd Ember helper programs are missing from the installed files (' + Trim(MissingHelpers) + '). The uninstall will still remove the kill switch, the system proxy setting and the TUN service through its own fallbacks; if any of those cannot complete, it will say so and stop before deleting anything.', mbInformation, MB_OK, IDOK);
    // BUILD 2061 (W-UNINSTALL, a): close the running app
    // FIRST — before the cleanup gates run — or a live app
    // holds its tunnels/services and every gate fails.
    // (REPAIR 2091 Medium 17: by Ember-owned PID only.)
    StopRunningApp;
    // BUILD 2061 (GATE, M3): re-check immediately before the
    // gates — the app (or its detached Mozilla core) could
    // have respawned in the gap since StopRunningApp proved
    // it gone. Fail-closed with the still-running message,
    // not a confusing cleanup abort.
    if AppProcessRunning or CoreProcessRunning then
    begin
      AbortStillRunning('Ralysnd Ember process');
    end;
    // REPAIR 2091 (Medium 18): prove the static kill switch
    // disarmed BEFORE the cleanup and any deletion, even if
    // ember-killswitch.exe is gone from the tree.
    DisarmKillSwitchOrAbort;
    RunUninstallCleanup;
    // REPAIR 2091 (Medium 18): the legacy OpenVPN adapter —
    // tapctl is not in the artifact, so the cleanup's duty
    // always skipped; remove it here when still present.
    RemoveOvpnAdapterIfPresent;
    RemoveTunService;
    // REPAIR 2092 (Medium 3 + Low 5): only a corroborated
    // Ember proxy is restored (exact server + Ember bypass
    // + no setup script; a foreign v2rayN proxy on the same
    // server is never switched off), the shared backup key
    // is deleted only with Ember's Owner marker, and the
    // proxy + autostart duties run in every user hive —
    // loaded and logged-off alike.
    RestoreEmberProxy;
  end;
  if CurUninstallStep = usPostUninstall then
  begin
    Data := ExpandConstant('{app}\user-data');
    if DeleteAllData and DirExists(Data) then
      DelTree(Data, True, True, True);
    if DirExists(Data) then
      RegWriteStringValue(HKCU, KeptKey, KeptValue, ExpandConstant('{app}'))
    else
    begin
      RegDeleteValue(HKCU, KeptKey, KeptValue);
      RegDeleteKeyIfEmpty(HKCU, KeptKey);
    end;
    RemoveDir(ExpandConstant('{app}'));
  end;
end;

// Round 2 (Low): the ACL-locked script folder never
// outlives the uninstaller, on any path (completed,
// aborted by a gate, or failed).
procedure DeinitializeUninstall;
begin
  try
    CleanupSecureDir;
  except
  end;
end;
