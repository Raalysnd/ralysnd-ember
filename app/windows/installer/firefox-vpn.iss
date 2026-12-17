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
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion}
AppPublisher=Ralysnd
AppPublisherURL=https://github.com/Mojdee12/ralysnd-ember
AppSupportURL=https://github.com/Mojdee12/ralysnd-ember/issues
AppUpdatesURL=https://github.com/Mojdee12/ralysnd-ember/releases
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
UninstallDisplayName={#AppName}
Compression=lzma2/ultra64
SolidCompression=yes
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
DataText=They stay in the user-data folder, so installing the app again brings them back. The Ralysnd Ember service data in ProgramData is kept too. Delete them only if you will not use Ralysnd Ember again: deleting also removes that service data and its private keys. The Lantern folder in ProgramData is shared with the Lantern app itself, so it is kept either way.
DataKeep=Keep them (recommended)
DataDelete=Delete them
fa.DataQuestion=حساب‌ها و تنظیمات شما نگه داشته شوند؟
fa.DataText=در پوشه user-data می‌مانند و با نصب دوباره برنامه برمی‌گردند. داده‌های سرویس Ralysnd Ember در ProgramData هم نگه داشته می‌شوند. فقط اگر دیگر از Ralysnd Ember استفاده نمی‌کنید پاکشان کنید: پاک کردن، آن داده‌های سرویس و کلیدهای خصوصی آن‌ها را هم حذف می‌کند. پوشه Lantern در ProgramData با خود اپ Lantern مشترک است و در هر حال نگه داشته می‌شود.
fa.DataKeep=نگه داشته شوند (پیشنهادی)
fa.DataDelete=پاک شوند
ar.DataQuestion=هل تريد الاحتفاظ بحساباتك وإعداداتك؟
ar.DataText=تبقى في مجلد user-data، فتعود عند تثبيت التطبيق مرة أخرى. وتبقى أيضًا بيانات الخدمة في ProgramData (مجلد Ralysnd Ember ومجلد Lantern). احذفها فقط إذا كنت لن تستخدم Ralysnd Ember مجددًا: فالحذف يزيل أيضًا بيانات الخدمة تلك ومفاتيحها الخاصة.
ar.DataKeep=احتفظ بها (موصى به)
ar.DataDelete=احذفها
ru.DataQuestion=Сохранить ваши аккаунты и настройки?
ru.DataText=Они останутся в папке user-data, и при повторной установке приложение их вернёт. Данные службы в ProgramData (папка Ralysnd Ember и папка Lantern) тоже сохраняются. Удаляйте их, только если больше не будете пользоваться Ralysnd Ember: удаление также уберёт эти данные службы и их закрытые ключи.
ru.DataKeep=Сохранить (рекомендуется)
ru.DataDelete=Удалить
tr.DataQuestion=Hesaplarınız ve ayarlarınız saklansın mı?
tr.DataText=user-data klasöründe kalırlar; uygulamayı yeniden kurduğunuzda geri gelirler. ProgramData içindeki hizmet verileri (Ralysnd Ember klasörü ve Lantern klasörü) de saklanır. Yalnızca Ralysnd Ember'i bir daha kullanmayacaksanız silin: silmek, o hizmet verilerini ve özel anahtarlarını da kaldırır.
tr.DataKeep=Sakla (önerilen)
tr.DataDelete=Sil
az.DataQuestion=Hesablarınız və ayarlarınız saxlanılsın?
az.DataText=Onlar user-data qovluğunda qalır və tətbiqi yenidən quraşdıranda geri qayıdır. ProgramData-dakı xidmət məlumatları (Ralysnd Ember qovluğu və Lantern qovluğu) da saxlanılır. Yalnız Ralysnd Ember-dən bir daha istifadə etməyəcəksinizsə silin: silmək həmin xidmət məlumatlarını və onların şəxsi açarlarını da silir.
az.DataKeep=Saxla (tövsiyə olunur)
az.DataDelete=Sil
id.DataQuestion=Simpan akun dan pengaturan Anda?
id.DataText=Semuanya tetap di folder user-data, jadi akan kembali saat aplikasi dipasang lagi. Data layanan di ProgramData (folder Ralysnd Ember dan folder Lantern) juga disimpan. Hapus hanya jika Anda tidak akan memakai Ralysnd Ember lagi: menghapus juga menghilangkan data layanan tersebut dan kunci privatnya.
id.DataKeep=Simpan (disarankan)
id.DataDelete=Hapus
es.DataQuestion=¿Conservar tus cuentas y ajustes?
es.DataText=Se quedan en la carpeta user-data, así que vuelven al instalar de nuevo la aplicación. Los datos del servicio en ProgramData (la carpeta Ralysnd Ember y la carpeta Lantern) también se conservan. Bórralos solo si no vas a volver a usar Ralysnd Ember: al borrarlos también se eliminan esos datos del servicio y sus claves privadas.
es.DataKeep=Conservarlos (recomendado)
es.DataDelete=Borrarlos
fr.DataQuestion=Conserver vos comptes et paramètres ?
fr.DataText=Ils restent dans le dossier user-data et reviennent si vous réinstallez l'application. Les données du service dans ProgramData (le dossier Ralysnd Ember et le dossier Lantern) sont également conservées. Ne les supprimez que si vous n'utiliserez plus Ralysnd Ember : la suppression retire aussi ces données du service et leurs clés privées.
fr.DataKeep=Les conserver (recommandé)
fr.DataDelete=Les supprimer
hu.DataQuestion=Megtartja a fiókjait és a beállításait?
hu.DataText=A user-data mappában maradnak, így az alkalmazás újratelepítésekor visszakerülnek. A ProgramData szolgáltatásadatai (a Ralysnd Ember mappa és a Lantern mappa) szintén megmaradnak. Csak akkor törölje őket, ha többé nem használja a Ralysnd Ember-t: a törlés ezeket a szolgáltatásadatokat és a privát kulcsaikat is eltávolítja.
hu.DataKeep=Megtartás (ajánlott)
hu.DataDelete=Törlés
pt.DataQuestion=Manter suas contas e configurações?
pt.DataText=Elas ficam na pasta user-data e voltam se você instalar o aplicativo de novo. Os dados do serviço em ProgramData (a pasta Ralysnd Ember e a pasta Lantern) também são mantidos. Apague-as só se não for mais usar o Ralysnd Ember: apagar também remove esses dados do serviço e suas chaves privadas.
pt.DataKeep=Manter (recomendado)
pt.DataDelete=Apagar
vi.DataQuestion=Giữ lại tài khoản và cài đặt của bạn?
vi.DataText=Chúng vẫn nằm trong thư mục user-data, nên sẽ quay lại khi bạn cài lại ứng dụng. Dữ liệu dịch vụ trong ProgramData (thư mục Ralysnd Ember và thư mục Lantern) cũng được giữ lại. Chỉ xóa nếu bạn sẽ không dùng Ralysnd Ember nữa: xóa cũng sẽ loại bỏ dữ liệu dịch vụ đó và các khóa riêng của chúng.
vi.DataKeep=Giữ lại (khuyên dùng)
vi.DataDelete=Xóa
bn.DataQuestion=আপনার অ্যাকাউন্ট ও সেটিংস রেখে দেবেন?
bn.DataText=এগুলো user-data ফোল্ডারে থেকে যায়, তাই অ্যাপটি আবার ইনস্টল করলে ফিরে আসে। ProgramData-তে থাকা পরিষেবা ডেটা (Ralysnd Ember ফোল্ডার এবং Lantern ফোল্ডার) ও রেখে দেওয়া হয়। Ralysnd Ember আর ব্যবহার না করলে তবেই মুছুন: মুছলে সেই পরিষেবা ডেটা ও তার ব্যক্তিগত কীগুলোও মুছে যাবে।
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
; extracted to {tmp} by the uninstaller only when
; ember-killswitch.exe is missing from the tree — never
; installed. Path is relative to this .iss (repo scripts\).
Source: "..\..\..\scripts\ember-wfp-disarm.ps1"; DestDir: "{tmp}"; Flags: dontcopy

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

// SameDir tells whether two folder spellings name one folder.
// KNOWN LIMITATION (2053 adversarial review W5, documented,
// not fixed): this is a lowercase string compare, and Inno
// Pascal offers no portable way to canonicalise a path
// through junctions/reparse points, 8.3 short names or UNC
// spellings — so a spelling of {app} reached through a
// junction is NOT recognised as the destination, and a
// candidate behind such a spelling would be treated as a
// different folder. The consequence is bounded by the
// guards around it: the destination-store guard still
// prevents any overwrite of a store already in place, and
// the worst case is a redundant rescue attempt, never a
// clobbered store.
function SameDir(A, B: String): Boolean;
begin
  Result := Lowercase(AddBackslash(A)) = Lowercase(AddBackslash(B));
end;

// --- §2.8 step 1: discover the old per-user install ----------
// Primary: the HKCU uninstall registration 2049 wrote for this
// AppId (its InstallLocation). Fallback: the KeptDataIn note a
// keep-uninstall left. UsePreviousAppDir is NOT relied on —
// its behaviour across a per-user/HKCU -> per-machine/HKLM
// move is exactly what must not be left to Inno defaults.
procedure DiscoverOldInstall;
var
  Loc: String;
begin
  OldInstallDir := '';
  if RegQueryStringValue(HKCU, OldUninstallKey, 'InstallLocation', Loc) and
     DirExists(Loc) then
    OldInstallDir := Loc
  else if RegQueryStringValue(HKCU, KeptKey, KeptValue, Loc) and
     DirExists(AddBackslash(Loc) + 'user-data') then
    OldInstallDir := Loc;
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
// ServiceBinaryPath returns the BINARY_PATH_NAME of a service
// (quotes and trailing arguments stripped), or '' when `sc qc`
// fails or the output carries no path.
function ServiceBinaryPath(Name: String): String;
var
  ResultCode: Integer;
  QcFile: String;
  Lines: TArrayOfString;
  I, P, Q: Integer;
  Val: String;
begin
  Result := '';
  QcFile := ExpandConstant('{tmp}\awg-qc.txt');
  if not Exec(ExpandConstant('{cmd}'), '/C sc.exe qc "' + Name + '" > "' + QcFile + '"',
    '', SW_HIDE, ewWaitUntilTerminated, ResultCode) then
    Exit;
  if not LoadStringsFromFile(QcFile, Lines) then
    Exit;
  for I := 0 to GetArrayLength(Lines) - 1 do
  begin
    if Pos('BINARY_PATH_NAME', Lines[I]) = 0 then
      Continue;
    // The first ':' is the separator after BINARY_PATH_NAME
    // (the drive-letter colon inside the path comes later).
    P := Pos(':', Lines[I]);
    if P = 0 then
      Exit;
    Val := Trim(Copy(Lines[I], P + 1, Length(Lines[I])));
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
      Q := Pos(' ', Val);
      if Q = 0 then
        Result := Val
      else
        Result := Copy(Val, 1, Q - 1);
    end;
    Exit;
  end;
end;

// PathUnderDir tells whether Path sits under Dir (same
// lowercase-prefix rule as win-service.js isEmberOwnedService:
// the path itself, or anything below the directory).
function PathUnderDir(Path, Dir: String): Boolean;
var
  P, D: String;
begin
  P := Lowercase(Path);
  D := Lowercase(AddBackslash(Dir));
  Result := (P = Lowercase(Dir)) or (Copy(P, 1, Length(D)) = D);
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
// share the service name (FirefoxVPNTun) AND the install
// folder (Program Files\Firefox VPN) — the Go install verb
// stops whatever service exists, replaces its exe in that
// folder, and the uninstall verb deletes the service and the
// folder. Running either against a foreign service destroys
// the other client's TUN. Ownership is therefore proven
// before Setup stops, replaces or uninstalls anything:
//   * the ClientDir the service recorded at install time
//     (TunParamsKey) sits under an Ember install root, or
//   * the service binary itself sits under an Ember root.
// Ember roots: {app}, the discovered old per-user install,
// the previous per-machine install's HKLM InstallLocation
// (install-over into a different folder), and the KeptDataIn
// note. Anything else — a ClientDir under another client's
// folder, no ClientDir at all (a pre-ClientDir legacy install
// is indistinguishable from the foreign client), an
// unreadable config — is FOREIGN: fail closed, never touch
// it. A legacy Ember service with no ClientDir is left in
// place and the TUN install is skipped loudly (the user
// removes it once, or the app's own ensure-service path
// re-records ClientDir); that is the honest price of not
// hijacking the foreign client.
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
  if RegQueryStringValue(HKLM, OldUninstallKey, 'InstallLocation', Loc) and
     (Loc <> '') and PathUnderDir(Path, Loc) then
  begin
    Result := True;
    Exit;
  end;
  if RegQueryStringValue(HKCU, KeptKey, KeptValue, Loc) and
     (Loc <> '') and PathUnderDir(Path, Loc) then
    Result := True;
end;

function TunServiceOwnership: Integer;
var
  ClientDir, Bin, Owner, Marker: String;
  MarkerRaw: AnsiString;
begin
  if ServiceAbsent(TunServiceName) then
  begin
    Result := 0;
    Exit;
  end;
  // The Go install's own ownership proofs (REPAIR 2091,
  // core/internal/tunservice/ownership.go — keep in sync):
  // the Owner registry value and the marker file in the
  // service folder, both written only by Ember's elevated
  // install. Either one proves Ember ownership even when
  // the app folder moved since ClientDir was recorded.
  if RegQueryStringValue(HKLM, TunParamsKey, 'Owner', Owner) and
     (Owner = 'Ralysnd Ember') then
  begin
    Result := 1;
    Exit;
  end;
  Marker := '';
  if LoadStringFromFile(ExpandConstant('{autopf}\Firefox VPN\ember-owner.marker'), MarkerRaw) then
    Marker := MarkerRaw;
  if Pos('Ralysnd Ember TUN service', Marker) > 0 then
  begin
    Result := 1;
    Exit;
  end;
  if RegQueryStringValue(HKLM, TunParamsKey, 'ClientDir', ClientDir) and
     PathUnderAnyEmberRoot(ClientDir) then
  begin
    Result := 1;
    Exit;
  end;
  Bin := ServiceBinaryPath(TunServiceName);
  if (Bin <> '') and PathUnderAnyEmberRoot(Bin) then
  begin
    Result := 1;
    Exit;
  end;
  Result := 2;
end;

// EmberServiceOwnership is the same proof for the retired
// RalysndEmberService: its binary must sit under an Ember
// root (the old tree's core\ember-service.exe) before Setup
// stops or deletes the registration. A same-named service
// pointing anywhere else is not Setup's to remove.
function EmberServiceOwnership: Integer;
var
  Bin: String;
begin
  if ServiceAbsent(EmberServiceName) then
  begin
    Result := 0;
    Exit;
  end;
  Bin := ServiceBinaryPath(EmberServiceName);
  if (Bin <> '') and PathUnderAnyEmberRoot(Bin) then
    Result := 1
  else
    Result := 2;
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
  ListFile := ExpandConstant('{tmp}\awg-tunnels.txt');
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
    DelTree(OldInstallDir, True, True, True);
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
  if TunServiceStoppedByUs then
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
  // stopped (Ember-owned) is restarted on abort.
  if not TunServiceStoppedByUs then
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
    if SetupCompletedOK or PointOfNoReturn then
      // Completed: nothing to restore. Past the point of no
      // return: the old install cannot be promised back —
      // Setup either completed step 7 or failed loudly.
      Exit;
    if OldServiceDeleted then
    begin
      ReRegisterOldService;
      RestartTunService;
    end
    else if StoppedBundledServices then
      RestartStoppedBundledServices;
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
    Log('PrepareToInstall: FirefoxVPNTun exists but is not Ember-owned (no Ember ClientDir/binary) — foreign service left running and untouched; the TUN service install will be skipped');
  end
  else
  begin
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
  // stops any existing FirefoxVPNTun, replaces its exe in
  // Program Files\Firefox VPN and re-registers it — against a
  // foreign service that is a hijack. Skip loudly instead:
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
  if not RunServiceInstall(ExpandConstant('{app}\core\firefox-vpn-tun.exe'), 'TUN service') then
    RaiseException('The TUN service did not install; Setup is aborting instead of leaving Ralysnd Ember without it.');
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
// report paths), written to {tmp} once. Foreign same-named
// processes are logged and left alone. Enumeration failure
// is "unknown" (-1), never "none": the stop path then checks
// by name and aborts for a manual close rather than killing
// blind or proceeding over a possibly-live tunnel.

function OwnedPidScriptPath: String;
begin
  Result := ExpandConstant('{tmp}\ember-owned-pids.ps1');
end;

function EnsureOwnedPidScript: Boolean;
var
  Script: String;
begin
  Result := FileExists(OwnedPidScriptPath);
  if Result then
    Exit;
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
  Result := SaveStringToFile(OwnedPidScriptPath, Script, False);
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
begin
  Result := -1;
  SetArrayLength(Pids, 0);
  if not EnsureOwnedPidScript then
  begin
    Log('OwnedProcessPids: could not write the enumeration script');
    Exit;
  end;
  OutFile := ExpandConstant('{tmp}\ember-owned-pids.txt');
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
  Result := 0;
  for I := 0 to GetArrayLength(Lines) - 1 do
  begin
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
  Result := Exec(FileName, Params, '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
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
procedure RunUninstallCleanup;
var
  Params: String;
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
  if not RunServiceUninstall(ExpandConstant('{app}\{#AppExe}'), 'uninstall cleanup', Params,
    ExpandConstant('{app}\uninstall-cleanup-failures.txt')) then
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
begin
  // REPAIR 2091 (High 2): ownership before stop/uninstall.
  // Absent: do NOT run the uninstall verb — the verb deletes
  // the Program Files\Firefox VPN folder even with no service
  // registered, which may be the foreign client's folder.
  // Foreign: leave it running and untouched; Ember's
  // uninstall is not blocked by another client's service.
  if TunServiceOwnership = 0 then
  begin
    Log('RemoveTunService: no FirefoxVPNTun service registered — nothing to remove (uninstall verb not run)');
    Exit;
  end;
  if TunServiceOwnership = 2 then
  begin
    Log('RemoveTunService: FirefoxVPNTun is not Ember-owned — left running and untouched');
    SuppressibleMsgBox('The Firefox VPN TUN service on this computer does not belong to Ralysnd Ember, so it was left installed and untouched.', mbInformation, MB_OK, IDOK);
    Exit;
  end;
  if not FileExists(ExpandConstant('{app}\core\firefox-vpn-tun.exe')) then
  begin
    // REPAIR 2091 (Medium 18): missing helper, loud — but the
    // registration is Ember-owned (proven above), so remove
    // it directly instead of trapping the uninstall: stop,
    // delete the registration, and say plainly that the
    // service folder could not be cleaned by its own verb.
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
    SuppressibleMsgBox('The TUN service program file was missing, so its registration was removed directly. Its folder under Program Files\Firefox VPN may still be present; it is safe to delete that folder if no other Firefox VPN client uses it.', mbInformation, MB_OK, IDOK);
    Exit;
  end;
  if not StopServiceAndWait(TunServiceName) then
  begin
    SuppressibleMsgBox('The Ralysnd Ember TUN service (FirefoxVPNTun) did not stop, so the uninstall is stopping before anything is deleted. Close Ralysnd Ember, wait a few seconds, and run the uninstall again.', mbCriticalError, MB_OK, IDOK);
    RaiseException('The TUN service did not stop; the uninstall is aborting with Ralysnd Ember still installed.');
  end;
  if not RunServiceUninstall(ExpandConstant('{app}\core\firefox-vpn-tun.exe'), 'TUN service', 'uninstall', '') then
    RaiseException('The TUN service did not uninstall; the uninstall is aborting with Ralysnd Ember still installed.');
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
// helper gone (scripts\ember-wfp-disarm.ps1, extracted from
// [Files] dontcopy), removes the legacy adapter via pnputil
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
  OutFile := ExpandConstant('{tmp}\ember-killswitch-state.txt');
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
// missing: the extracted PowerShell disarm
// (scripts\ember-wfp-disarm.ps1) removes Ember's WFP filters
// by provider GUID and verifies. Runs BEFORE the cleanup so
// a cleanup failure can never strand an armed switch behind
// deleted files.
procedure DisarmKillSwitchOrAbort;
var
  ResultCode: Integer;
  State: Integer;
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
  Log('DisarmKillSwitchOrAbort: helper state unknown (missing helper?) — running the static WFP disarm script');
  ExtractTemporaryFile('ember-wfp-disarm.ps1');
  if not Exec(ExpandConstant('{cmd}'),
    '/C powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' +
    ExpandConstant('{tmp}\ember-wfp-disarm.ps1') + '"',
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
  Script, OutFile: String;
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
  if not SaveStringToFile(ExpandConstant('{tmp}\ember-ovpn-adapter.ps1'), Script, False) then
  begin
    Log('RemoveOvpnAdapterIfPresent: could not write the adapter script — adapter check skipped loudly');
    SuppressibleMsgBox('The uninstaller could not check for the old Ralysnd Ember OpenVPN network adapter. If it is still present, remove "' + OvpnAdapterName + '" in Device Manager.', mbInformation, MB_OK, IDOK);
    Exit;
  end;
  OutFile := ExpandConstant('{tmp}\ember-ovpn-adapter.txt');
  DeleteFile(OutFile);
  ResultCode := -1;
  Exec(ExpandConstant('{cmd}'),
    '/C powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' +
    ExpandConstant('{tmp}\ember-ovpn-adapter.ps1') + '" > "' + OutFile + '" 2>nul',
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
  lpBuffer: Pointer; dwBufferLength: DWORD): BOOL;
  external 'InternetSetOptionW@wininet.dll stdcall';

procedure NotifyProxyChanged;
begin
  try
    // INTERNET_OPTION_SETTINGS_CHANGED (39) + REFRESH (37),
    // the same pair the sysproxy helper announces with.
    InternetSetOptionW(0, 39, nil, 0);
    InternetSetOptionW(0, 37, nil, 0);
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
function IsEmberFamilyProxyShape(Enabled: Cardinal; Server, Override, Script: String): Boolean;
begin
  Result := (Enabled = 1) and (Script = '') and
    (Override = EmberProxyBypass) and
    ((Pos('127.0.0.1:', Server) = 1) or (Pos('socks=127.0.0.1:', Server) = 1));
end;

// RestoreProxyInHive restores one hive's proxy when — and
// only when — it still points at Ember's own server. Prefix
// is '' for HKCU, '<SID>\' under HKEY_USERS.
procedure RestoreProxyInHive(RootKey: Integer; Prefix, HiveLabel: String);
var
  Enabled, BakEnabled: Cardinal;
  Server: String;
  Owner, BakServer, BakOverride, BakScript: String;
  Key, BakKey: String;
begin
  Key := Prefix + InternetKey;
  BakKey := Prefix + ProxyBackupKey;
  if not RegQueryDWordValue(RootKey, Key, 'ProxyEnable', Enabled) then
    Exit;
  if not RegQueryStringValue(RootKey, Key, 'ProxyServer', Server) then
    Server := '';
  if (Enabled <> 1) or not IsEmberProxyServer(Server) then
  begin
    if (Enabled = 1) and (Server <> '') then
      Log('RestoreEmberProxy: ' + HiveLabel + ' proxy "' + Server + '" is not Ember''s — left untouched');
    Exit;
  end;
  Log('RestoreEmberProxy: ' + HiveLabel + ' proxy points at Ember (' + Server + ') — restoring the pre-Ember setting');
  // The backup, only when its Owner marker proves Ember's
  // helper took it and its shape is sane (the helper's
  // readBackup rules).
  BakEnabled := 0;
  BakServer := '';
  BakOverride := '';
  BakScript := '';
  if RegQueryStringValue(RootKey, BakKey, 'Owner', Owner) and
     (Pos('firefox-vpn-core:', Owner) = 1) then
  begin
    if not RegQueryDWordValue(RootKey, BakKey, 'ProxyEnable', BakEnabled) then
      BakEnabled := 0;
    if not RegQueryStringValue(RootKey, BakKey, 'ProxyServer', BakServer) then
      BakServer := '';
    if not RegQueryStringValue(RootKey, BakKey, 'ProxyOverride', BakOverride) then
      BakOverride := '';
    if not RegQueryStringValue(RootKey, BakKey, 'AutoConfigURL', BakScript) then
      BakScript := '';
    if (BakEnabled > 1) or (Length(BakServer) > 1024) or
       (Length(BakOverride) > 4096) or (Length(BakScript) > 2048) or
       IsEmberFamilyProxyShape(BakEnabled, BakServer, BakOverride, BakScript) then
    begin
      BakEnabled := 0;
      BakServer := '';
      BakOverride := '';
      BakScript := '';
    end;
  end;
  // Disable first, enable last (the helper's write shape): a
  // partial write never leaves an enabled proxy pointing at
  // a half-written server.
  RegWriteDWordValue(RootKey, Key, 'ProxyEnable', 0);
  RegWriteStringValue(RootKey, Key, 'ProxyServer', BakServer);
  RegWriteStringValue(RootKey, Key, 'ProxyOverride', BakOverride);
  if BakScript = '' then
    RegDeleteValue(RootKey, Key, 'AutoConfigURL')
  else
    RegWriteStringValue(RootKey, Key, 'AutoConfigURL', BakScript);
  RegWriteDWordValue(RootKey, Key, 'ProxyEnable', BakEnabled);
  RegDeleteKeyIncludingSubkeys(RootKey, BakKey);
  Log('RestoreEmberProxy: ' + HiveLabel + ' proxy restored (enabled=' + IntToStr(Integer(BakEnabled)) + ' server="' + BakServer + '")');
end;

// RestoreEmberProxy checks the uninstalling user's hive and
// every loaded user hive under HKEY_USERS (the old code saw
// only the admin's HKCU — another user's Ember proxy stayed
// pointing at the dead port), then notifies WinINet.
procedure RestoreEmberProxy;
var
  Names: TArrayOfString;
  I: Integer;
begin
  RestoreProxyInHive(HKCU, '', 'HKCU');
  if RegGetSubkeyNames(HKU, '', Names) then
    for I := 0 to GetArrayLength(Names) - 1 do
      if (Pos('S-1-5-21-', Names[I]) = 1) and
         (Pos('_Classes', Names[I]) = 0) then
        RestoreProxyInHive(HKU, Names[I] + '\', 'HKEY_USERS\' + Names[I]);
  NotifyProxyChanged;
end;

// AskDeleteAllData asks the keep/delete question ONCE, at
// usUninstall (F-14: the answer must exist before the cleanup
// helper consumes it). Keep is the first and default button;
// a silent uninstall keeps too.
function AskDeleteAllData: Boolean;
begin
  Result := False;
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
    RegDeleteValue(HKCU, RunKey, '{#AppName}');
    // REPAIR 2091 (Medium 16): only Ember's own proxy server
    // is restored (backup + notify, every user hive) — a
    // foreign 127.0.0.1:* proxy is never switched off.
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
