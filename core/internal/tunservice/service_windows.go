package tunservice

import (
	"bytes"
	"context"
	"errors"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"strconv"
	"strings"
	"syscall"
	"time"
	"unsafe"

	"golang.org/x/sys/windows"
	"golang.org/x/sys/windows/registry"
	"golang.org/x/sys/windows/svc"
	"golang.org/x/sys/windows/svc/mgr"

	"github.com/armanlife/firefox-vpn-client/core/internal/logx"
	"github.com/armanlife/firefox-vpn-client/core/internal/tunapi"
	"github.com/armanlife/firefox-vpn-client/core/internal/version"
)

// The installed service lives in Program Files, where only administrators
// may write: it runs with the system's rights, so nobody else may replace
// its file or put a library beside it. The app carries the same
// executable in its core folder, and installs it from there.
//
// REPAIR 2091 (High 2): the folder is Ember's own —
// "Program Files\Ralysnd Ember\TunService", under the app's
// install root, so the host's ownership check (binary under
// the Ember root) and this package agree — not the legacy
// "Program Files\Firefox VPN", which is where a real Firefox
// VPN lives and which Ember's install/uninstall used to stop,
// replace, and delete. Install and uninstall prove ownership
// before touching anything (ownership.go): a foreign service
// or folder is refused/skipped untouched, and a legacy Ember
// install (proven by marker/registry/ClientDir) is migrated
// to the new folder and its old folder cleaned of Ember's
// known files only.
const (
	emberRootFolder = "Ralysnd Ember"
	installFolder   = "TunService"
	legacyFolder    = "Firefox VPN"
	displayName     = "Ralysnd Ember TUN"
	description     = "Runs the TUN mode of Ralysnd Ember (Mozilla engine)."
	newExeName      = "firefox-vpn-tun.new.exe"
	oldExeName      = "firefox-vpn-tun.old.exe"
)

// usersKey holds the SIDs of the users who installed the service, the
// only ones (with the system and administrators) who may open its pipe.
const usersKey = `SYSTEM\CurrentControlSet\Services\` + tunapi.ServiceName + `\Parameters`

func programFiles() (string, error) {
	return windows.KnownFolderPath(windows.FOLDERID_ProgramFiles, 0)
}

// InstallDir is the installed service's folder:
// Program Files\Ralysnd Ember\TunService.
func InstallDir() (string, error) {
	pf, err := programFiles()
	if err != nil {
		return "", err
	}
	return filepath.Join(pf, emberRootFolder, installFolder), nil
}

// emberRootDir is the Ember root in Program Files, the folder
// the service folder sits under.
func emberRootDir() (string, error) {
	pf, err := programFiles()
	if err != nil {
		return "", err
	}
	return filepath.Join(pf, emberRootFolder), nil
}

// legacyInstallDir is where pre-2091 builds installed the
// service. It is only ever read for ownership proof and, for a
// proven legacy Ember install, cleaned of Ember's known files.
func legacyInstallDir() (string, error) {
	pf, err := programFiles()
	if err != nil {
		return "", err
	}
	return filepath.Join(pf, legacyFolder), nil
}

// RunService runs this executable as the service until the service
// manager stops it, or an update or uninstall ends it.
func RunService() error {
	self, err := os.Executable()
	if err != nil {
		return err
	}
	dir := filepath.Dir(self)
	logx.EnableFile(filepath.Join(dir, "logs"), false)
	// Left by the update that started this executable.
	_ = os.Remove(filepath.Join(dir, oldExeName))
	return svc.Run(tunapi.ServiceName, &serviceHandler{self: self})
}

type serviceHandler struct{ self string }

func (h *serviceHandler) Execute(_ []string, requests <-chan svc.ChangeRequest, status chan<- svc.Status) (bool, uint32) {
	status <- svc.Status{State: svc.StartPending}
	// Install-dir check: this SYSTEM service is trusted only
	// from its Program Files folder. A copy registered from a
	// user-writable folder (or a moved install) gets no
	// recorded client folder, so identity fails closed for
	// every client until a proper elevated install runs.
	installDir, _ := InstallDir()
	recordedClientDir := clientDir()
	if installDir == "" || !strings.EqualFold(filepath.Clean(filepath.Dir(h.self)), filepath.Clean(installDir)) {
		logx.Error("the TUN service is not in its install folder self=%s install_dir=%s; refusing all clients until it is reinstalled", h.self, installDir)
		recordedClientDir = ""
	} else if recordedClientDir == "" {
		logx.Error("no app folder is recorded for the TUN service (legacy install); refusing all clients until the app reinstalls it")
	}
	// REPAIR 2091 (High 4): a wintun.dll beside the service
	// that is not properly signed is never loaded by a SYSTEM
	// process — refuse every client (the adapter would load
	// it) until a proper install replaces it. Absence is the
	// adapter open's named failure, as before.
	if dll := filepath.Join(filepath.Dir(h.self), "wintun.dll"); fileExists(dll) {
		if err := verifyAuthenticode(dll); err != nil {
			logx.Error("wintun.dll beside the TUN service is not properly signed err=%s; refusing all clients until it is reinstalled", logx.Err(err))
			recordedClientDir = ""
		}
	}
	server := NewServer(Config{
		Version:               version.Current,
		Self:                  h.self,
		Update:                func(path string) error { return applyUpdate(h.self, path) },
		Uninstall:             func() error { return removeSelf(h.self) },
		RequireClientIdentity: true,
		ClientDir:             recordedClientDir,
		InstallDir:            installDir,
		ClientHashes:          clientHashes(),
	})
	served := make(chan struct{})
	ready := make(chan struct{})
	go func() {
		defer close(served)
		serve(server, allowedUsers, func() { close(ready) })
	}()
	// Running only once the pipe actually listens; a service that
	// cannot create its channel must not report healthy to SCM.
	select {
	case <-ready:
	case <-time.After(15 * time.Second):
		logx.Error("the TUN service could not create its pipe; stopping")
		server.Close()
		return false, 1
	}
	status <- svc.Status{State: svc.Running, Accepts: svc.AcceptStop | svc.AcceptShutdown}
	logx.Info("TUN service started version=%s pid=%d", version.Current, os.Getpid())
	stop := func(reason string) {
		status <- svc.Status{State: svc.StopPending}
		logx.Info("TUN service stopping reason=%s", reason)
		server.Close()
		select {
		case <-served:
		case <-time.After(10 * time.Second):
			logx.Warn("the TUN service did not stop in time")
		}
	}
	// Demand-start means not resident: with no session and no client
	// for idleLimit, the service stops itself cleanly (the host starts
	// it again on the next connect). Nothing is left running.
	idleSince := time.Now()
	idleTick := time.NewTicker(time.Minute)
	defer idleTick.Stop()
	for {
		select {
		case <-idleTick.C:
			if server.Idle() {
				if time.Since(idleSince) >= idleLimit {
					stop("idle")
					return false, 0
				}
			} else {
				idleSince = time.Now()
			}
		case c := <-requests:
			switch c.Cmd {
			case svc.Interrogate:
				status <- c.CurrentStatus
			case svc.Stop:
				stop("stop requested")
				return false, 0
			case svc.Shutdown:
				stop("Windows is shutting down")
				return false, 0
			}
		case <-server.Ended():
			stop(server.Reason())
			return false, 0
		}
	}
}

// idleLimit is how long the service may sit with no session and no
// client before it stops itself.
const idleLimit = 15 * time.Minute

func allowedUsers() []string {
	k, err := registry.OpenKey(registry.LOCAL_MACHINE, usersKey, registry.QUERY_VALUE)
	if err != nil {
		return nil
	}
	defer k.Close()
	users, _, _ := k.GetStringsValue("Users")
	return users
}

// clientDir is the app folder recorded at install time ("" before it
// was recorded, or when the recorded value is not an absolute
// folder): pipe clients must be the app's executables there.
func clientDir() string {
	k, err := registry.OpenKey(registry.LOCAL_MACHINE, usersKey, registry.QUERY_VALUE)
	if err != nil {
		return ""
	}
	defer k.Close()
	dir, _, _ := k.GetStringValue("ClientDir")
	dir = filepath.Clean(strings.TrimSpace(dir))
	if !absoluteWinDir(dir) {
		return ""
	}
	return dir
}

func recordClientDir(dir string) error {
	dir = filepath.Clean(strings.TrimSpace(dir))
	if !absoluteWinDir(dir) {
		return fmt.Errorf("the app folder %q is not an absolute folder", dir)
	}
	k, _, err := registry.CreateKey(registry.LOCAL_MACHINE, usersKey, registry.QUERY_VALUE|registry.SET_VALUE)
	if err != nil {
		return err
	}
	defer k.Close()
	return k.SetStringValue("ClientDir", dir)
}

// maxAllowedUsers bounds the recorded SIDs: a shared computer's list
// must not grow forever; the oldest installs fall off.
const maxAllowedUsers = 16

func addUser(sid string) error {
	if _, err := windows.StringToSid(sid); err != nil {
		return fmt.Errorf("bad user SID %q: %w", sid, err)
	}
	k, _, err := registry.CreateKey(registry.LOCAL_MACHINE, usersKey, registry.QUERY_VALUE|registry.SET_VALUE)
	if err != nil {
		return err
	}
	defer k.Close()
	users, _, _ := k.GetStringsValue("Users")
	for _, u := range users {
		if strings.EqualFold(u, sid) {
			return nil
		}
	}
	users = append(users, sid)
	if len(users) > maxAllowedUsers {
		users = users[len(users)-maxAllowedUsers:]
	}
	return k.SetStringsValue("Users", users)
}

// restrictDirACL limits dir to the system, administrators, and the
// allowed users (the service log names programs and destinations; it
// must not be readable by every local user).
func restrictDirACL(dir string, users []string) error {
	var sddl strings.Builder
	sddl.WriteString("D:P(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)")
	for _, sid := range users {
		if _, err := windows.StringToSid(sid); err != nil {
			continue
		}
		fmt.Fprintf(&sddl, "(A;OICI;FA;;;%s)", sid)
	}
	return setDirDACL(dir, sddl.String())
}

// restrictInstallDirACL locks the service's install folder to a
// protected DACL: SYSTEM and administrators full, ordinary users
// read/execute only. Program Files already defaults that way;
// this makes it a checked property of the install rather than an
// assumption about the machine, so no same-user program can
// replace the SYSTEM service's executable or plant a library
// beside it.
func restrictInstallDirACL(dir string) error {
	return setDirDACL(dir, "D:P(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)(A;OICI;GRGX;;;BU)")
}

func setDirDACL(dir, sddl string) error {
	sd, err := windows.SecurityDescriptorFromString(sddl)
	if err != nil {
		return err
	}
	dacl, _, err := sd.DACL()
	if err != nil {
		return err
	}
	return windows.SetNamedSecurityInfo(dir, windows.SE_FILE_OBJECT,
		windows.DACL_SECURITY_INFORMATION|windows.PROTECTED_DACL_SECURITY_INFORMATION,
		nil, nil, dacl, nil)
}

// verifyAuthenticode checks path's Authenticode signature against the
// system trust store (wintun.dll is Microsoft-signed; an unsigned or
// tampered copy must never be installed beside a SYSTEM service).
func verifyAuthenticode(path string) error {
	path16, err := windows.UTF16PtrFromString(path)
	if err != nil {
		return err
	}
	data := &windows.WinTrustData{
		Size:             uint32(unsafe.Sizeof(windows.WinTrustData{})),
		UIChoice:         windows.WTD_UI_NONE,
		RevocationChecks: windows.WTD_REVOKE_NONE,
		UnionChoice:      windows.WTD_CHOICE_FILE,
		StateAction:      windows.WTD_STATEACTION_VERIFY,
		FileOrCatalogOrBlobOrSgnrOrCert: unsafe.Pointer(&windows.WinTrustFileInfo{
			Size:     uint32(unsafe.Sizeof(windows.WinTrustFileInfo{})),
			FilePath: path16,
		}),
	}
	verifyErr := windows.WinVerifyTrustEx(windows.InvalidHWND, &windows.WINTRUST_ACTION_GENERIC_VERIFY_V2, data)
	data.StateAction = windows.WTD_STATEACTION_CLOSE
	_ = windows.WinVerifyTrustEx(windows.InvalidHWND, &windows.WINTRUST_ACTION_GENERIC_VERIFY_V2, data)
	return verifyErr
}


// markerPresent reports whether dir carries Ember's ownership
// marker with Ember's content.
func markerPresent(dir string) bool {
	data, err := os.ReadFile(filepath.Join(dir, ownerMarkerName))
	return err == nil && strings.TrimSpace(string(data)) == strings.TrimSpace(ownerMarkerContent)
}

func writeMarker(dir string) error {
	return os.WriteFile(filepath.Join(dir, ownerMarkerName), []byte(ownerMarkerContent), 0o644)
}

// registryOwner reports whether the Owner value names Ember.
func registryOwner() bool {
	k, err := registry.OpenKey(registry.LOCAL_MACHINE, usersKey, registry.QUERY_VALUE)
	if err != nil {
		return false
	}
	defer k.Close()
	owner, _, _ := k.GetStringValue(ownerRegistryValue)
	return strings.EqualFold(strings.TrimSpace(owner), ownerRegistryData)
}

func recordOwner() error {
	k, _, err := registry.CreateKey(registry.LOCAL_MACHINE, usersKey, registry.QUERY_VALUE|registry.SET_VALUE)
	if err != nil {
		return err
	}
	defer k.Close()
	return k.SetStringValue(ownerRegistryValue, ownerRegistryData)
}

// clientHashes is the recorded SHA-256 pin per client
// executable (REPAIR 2091, High 4; see Config.ClientHashes).
func clientHashes() map[string]string {
	k, err := registry.OpenKey(registry.LOCAL_MACHINE, usersKey, registry.QUERY_VALUE)
	if err != nil {
		return nil
	}
	defer k.Close()
	entries, _, _ := k.GetStringsValue("ClientHashes")
	hashes := map[string]string{}
	for _, entry := range entries {
		name, hash, ok := strings.Cut(entry, "=")
		name = strings.ToLower(strings.TrimSpace(name))
		hash = strings.ToLower(strings.TrimSpace(hash))
		if ok && clientExecutables[name] && len(hash) == 64 {
			hashes[name] = hash
		}
	}
	return hashes
}

// recordClientHashes pins the client executables found in
// appDir, merging with pins already recorded (an install run
// from the service folder must not erase the app executables'
// pins). A client that cannot be pinned stays unpinned and is
// refused by the pipe until an install from the app folder
// pins it — fail closed, never silently trusted.
func recordClientHashes(appDir string) error {
	hashes := clientHashes()
	if hashes == nil {
		hashes = map[string]string{}
	}
	for name := range clientExecutables {
		path := filepath.Join(appDir, name)
		if !fileExists(path) {
			continue
		}
		hash, err := hashClientFile(path)
		if err != nil {
			return fmt.Errorf("hashing %s for its client pin: %w", name, err)
		}
		hashes[name] = hash
	}
	if len(hashes) == 0 {
		logx.Warn("no client executables found in %s to pin; the TUN service will refuse clients until the app reinstalls it", appDir)
		return nil
	}
	entries := make([]string, 0, len(hashes))
	for name, hash := range hashes {
		entries = append(entries, name+"="+hash)
	}
	k, _, err := registry.CreateKey(registry.LOCAL_MACHINE, usersKey, registry.QUERY_VALUE|registry.SET_VALUE)
	if err != nil {
		return err
	}
	defer k.Close()
	return k.SetStringsValue("ClientHashes", entries)
}

// classifyExisting gathers the ownership proof for a registered
// service and classifies it (ownership.go). Nothing is stopped
// or changed here; callers refuse/skip a foreign service.
func classifyExisting(s *mgr.Service) (ownershipProof, serviceOwnership, error) {
	cfg, err := s.Config()
	if err != nil {
		return ownershipProof{}, ownershipForeign, fmt.Errorf("reading the existing %s service: %w", tunapi.ServiceName, err)
	}
	proof := ownershipProof{
		BinaryPath:        parseServiceBinaryPath(cfg.BinaryPathName),
		RegistryOwner:     registryOwner(),
		ClientDirRecorded: clientDir() != "",
	}
	if proof.BinaryPath != "" {
		proof.Marker = markerPresent(filepath.Dir(proof.BinaryPath))
	}
	dir, err := InstallDir()
	if err != nil {
		return proof, ownershipForeign, err
	}
	root, err := emberRootDir()
	if err != nil {
		return proof, ownershipForeign, err
	}
	legacy, err := legacyInstallDir()
	if err != nil {
		return proof, ownershipForeign, err
	}
	// REPAIR 2092 (D-M2): legacy proof counts only bound to the
	// live binary — stale marker/registry values beside a real
	// Firefox VPN binary in the legacy folder classify foreign.
	if proof.BinaryPath != "" &&
		strings.EqualFold(filepath.Clean(filepath.Dir(proof.BinaryPath)), filepath.Clean(legacy)) {
		proof.BinaryBound = binaryBoundToEmber(proof.BinaryPath)
	}
	return proof, classifyService(proof, dir, root, legacy), nil
}

// binaryBoundToEmber reports whether the executable at path
// carries Ember's branding (binaryBranded). An unreadable or
// missing file is not bound: proof fails closed.
func binaryBoundToEmber(path string) bool {
	data, err := os.ReadFile(path)
	return err == nil && binaryBranded(data)
}

// ServiceOwnership classifies the registered TUN service for
// the host (REPAIR 2092, B-M1): the Electron converge and
// ensure-running paths used to stop/start whatever service
// carried the name, with no ownership check — merely launching
// Ember stopped a real Firefox VPN's TUN service. The host now
// asks here, where the classification lives (Ember folder /
// legacy with live-binary-bound proof / foreign), and must
// fail closed (touch nothing) on an error or "foreign".
// It returns "absent", "ember", "legacy-ember", or "foreign",
// and the registered binary path ("" when absent). Read-only:
// nothing is stopped, started, or changed.
func ServiceOwnership() (string, string, error) {
	m, err := mgr.Connect()
	if err != nil {
		return "", "", fmt.Errorf("connecting to the service manager: %w", err)
	}
	defer m.Disconnect()
	s, err := m.OpenService(tunapi.ServiceName)
	if err != nil {
		if errors.Is(err, windows.ERROR_SERVICE_DOES_NOT_EXIST) {
			return "absent", "", nil
		}
		return "", "", fmt.Errorf("opening the %s service: %w", tunapi.ServiceName, err)
	}
	defer s.Close()
	proof, ownership, err := classifyExisting(s)
	if err != nil {
		return "", proof.BinaryPath, err
	}
	switch ownership {
	case ownershipEmber:
		return "ember", proof.BinaryPath, nil
	case ownershipLegacyEmber:
		return "legacy-ember", proof.BinaryPath, nil
	default:
		return "foreign", proof.BinaryPath, nil
	}
}

// removeOwnedFolder removes Ember's known files from a folder
// already proven Ember's, then the folder itself if it is now
// empty. Unknown files are left (and the folder with them):
// they are not Ember's to delete. Locked known files are
// retried, as the old RemoveAll loop did.
func removeOwnedFolder(dir string) error {
	var last error
	for range 20 {
		last = nil
		for _, name := range knownServiceFiles {
			if err := os.Remove(filepath.Join(dir, name)); err != nil && !errors.Is(err, os.ErrNotExist) {
				last = err
			}
		}
		if err := os.RemoveAll(filepath.Join(dir, "logs")); err != nil {
			last = err
		}
		if last == nil {
			break
		}
		time.Sleep(500 * time.Millisecond)
	}
	if last != nil {
		return last
	}
	if err := os.Remove(dir); err != nil && !errors.Is(err, os.ErrNotExist) {
		// Not empty: unknown files remain. Leave them and the
		// folder; uninstalling Ember must not delete another
		// product's files that share the folder.
		logx.Warn("leaving %s in place: it still holds files that are not Ember's", dir)
	}
	return nil
}

// Install installs this executable as the service, or replaces the one
// installed, lets the user with SID user use it, and starts it. It needs
// administrator rights.
//
// REPAIR 2091 (High 2): ownership is proven before anything is
// stopped. A foreign service carrying the name (a real Firefox
// VPN) is refused untouched; a proven legacy Ember install is
// migrated to Ember's folder and its legacy folder cleaned of
// Ember's known files only.
func Install(user string) (err error) {
	self, err := os.Executable()
	if err != nil {
		return err
	}
	dir, err := InstallDir()
	if err != nil {
		return err
	}
	legacyDir, err := legacyInstallDir()
	if err != nil {
		return err
	}
	target := filepath.Join(dir, tunapi.ExeName)
	m, err := mgr.Connect()
	if err != nil {
		return fmt.Errorf("connecting to the service manager: %w", err)
	}
	defer m.Disconnect()
	s, err := m.OpenService(tunapi.ServiceName)
	exists := err == nil
	wasLegacy := false
	if exists {
		defer s.Close()
		proof, ownership, err := classifyExisting(s)
		if err != nil {
			return err
		}
		if ownership == ownershipForeign {
			return fmt.Errorf("a service named %s already exists and does not belong to Ralysnd Ember (its program is %s); refusing to replace it — remove that product's service first if Ember's TUN mode is wanted", tunapi.ServiceName, proof.BinaryPath)
		}
		wasLegacy = ownership == ownershipLegacyEmber
		if err := stopService(s); err != nil {
			return err
		}
	}
	if err := os.MkdirAll(filepath.Join(dir, "logs"), 0o755); err != nil {
		return err
	}
	// Lock the folder before anything is copied into it, so the
	// service executable and wintun.dll never sit, even
	// briefly, in a folder ordinary users can write.
	if err := restrictInstallDirACL(dir); err != nil {
		return fmt.Errorf("locking the service install folder: %w", err)
	}
	// Snapshot what is installed now, so a failure later in Install
	// rolls back instead of leaving a half-replaced service.
	oldExe, _ := os.ReadFile(target)
	oldDLL, _ := os.ReadFile(filepath.Join(dir, "wintun.dll"))
	hadMarker := markerPresent(dir)
	replaced := false
	defer func() {
		if err == nil || !replaced {
			return
		}
		if oldExe != nil {
			_ = replaceFile(target, oldExe, 0o755)
		} else {
			_ = os.Remove(target)
		}
		if oldDLL != nil {
			_ = replaceFile(filepath.Join(dir, "wintun.dll"), oldDLL, 0o755)
		} else {
			_ = os.Remove(filepath.Join(dir, "wintun.dll"))
		}
		if !hadMarker {
			_ = os.Remove(filepath.Join(dir, ownerMarkerName))
		}
	}()
	if !strings.EqualFold(filepath.Clean(self), filepath.Clean(target)) {
		data, err := os.ReadFile(self)
		if err != nil {
			return err
		}
		if err := replaceFile(target, data, 0o755); err != nil {
			return fmt.Errorf("copying the service to %s: %w", dir, err)
		}
		replaced = true
	}
	// wintun.dll must sit beside the INSTALLED service. Copy it
	// from beside this executable when present (or, migrating,
	// from the proven legacy folder); absence is not fatal
	// here (the adapter open names that failure), but an
	// unsigned/tampered copy refuses the install, and an
	// existing installed copy is verified too — an unverified
	// DLL must never be left beside a SYSTEM service.
	//
	// REPAIR 2091 (High 4, TOCTOU): the old shape verified the
	// source path and then read it again, so the file could be
	// swapped between the check and the copy (or swapped in
	// for the check and back). Now the bytes are read once,
	// written to a private file inside the ACL-locked install
	// folder, verified THERE, and those exact in-memory bytes
	// are installed. What was verified is what runs.
	dllSource := ""
	for _, candidate := range []string{filepath.Join(filepath.Dir(self), "wintun.dll"), filepath.Join(legacyDir, "wintun.dll")} {
		if fileExists(candidate) && (candidate == filepath.Join(filepath.Dir(self), "wintun.dll") || wasLegacy) {
			dllSource = candidate
			break
		}
	}
	if dllSource != "" && !strings.EqualFold(filepath.Clean(dllSource), filepath.Clean(filepath.Join(dir, "wintun.dll"))) {
		dll, err := os.ReadFile(dllSource)
		if err != nil {
			return err
		}
		probe := filepath.Join(dir, "wintun.dll.tmp")
		if err := os.WriteFile(probe, dll, 0o600); err != nil {
			return err
		}
		verifyErr := verifyAuthenticode(probe)
		_ = os.Remove(probe)
		if verifyErr != nil {
			return fmt.Errorf("wintun.dll beside the app is not properly signed: %w", verifyErr)
		}
		if err := replaceFile(filepath.Join(dir, "wintun.dll"), dll, 0o755); err != nil {
			return fmt.Errorf("copying wintun.dll to %s: %w", dir, err)
		}
		replaced = true
	} else if installed := filepath.Join(dir, "wintun.dll"); fileExists(installed) {
		if err := verifyAuthenticode(installed); err != nil {
			return fmt.Errorf("the installed wintun.dll is not properly signed: %w", err)
		}
	}
	// BUILD 2059 Phase 4 (D-02, owner decision DEMAND-START):
	// the service is demand-start, NOT automatic. Arman
	// upstream ships StartAutomatic here (scout
	// core/internal/tunservice/service_windows.go:181, identical
	// line) — this flip is a deliberate Ember deviation from
	// upstream, because the automatic service was a proven
	// cause of the owner's complaint P2 ("something auto-starts
	// when Windows turns on"). The host starts the service on
	// demand before a Mozilla TUN session
	// (electron/host/tun-manager.js, the `sc.exe start
	// FirefoxVPNTun` seam) and stops it again when the session
	// ends, so at a cold boot the service is STOPPED until a
	// Mozilla connect actually needs it. Install() below still
	// starts the service once at install time (the installer's
	// and the bridge's ensureService path both rely on Install
	// leaving it running); demand-start governs BOOT, not the
	// one install-time start. If the on-demand seam ever
	// cannot be proven, this flip is reverted to StartAutomatic
	// and the auto-start is recorded, not faked (brief §3 P2-2).
	cfg := mgr.Config{
		ServiceType:  windows.SERVICE_WIN32_OWN_PROCESS,
		StartType:    mgr.StartManual,
		ErrorControl: mgr.ErrorNormal,
		DisplayName:  displayName,
		Description:  description,
	}
	if exists {
		cfg.BinaryPathName = windows.EscapeArg(target) + " service"
		if err := s.UpdateConfig(cfg); err != nil {
			return fmt.Errorf("updating the service: %w", err)
		}
	} else {
		s, err = m.CreateService(tunapi.ServiceName, target, cfg, "service")
		if err != nil {
			return fmt.Errorf("creating the service: %w", err)
		}
		defer s.Close()
	}
	// A crash restarts it; an update or an uninstall ends it cleanly.
	if err := s.SetRecoveryActions([]mgr.RecoveryAction{
		{Type: mgr.ServiceRestart, Delay: 2 * time.Second},
		{Type: mgr.ServiceRestart, Delay: 5 * time.Second},
		{Type: mgr.ServiceRestart, Delay: 30 * time.Second},
	}, 24*60*60); err != nil {
		return fmt.Errorf("setting the service's recovery: %w", err)
	}
	if err := addUser(user); err != nil {
		return err
	}
	// Record where the app lives, for the pipe's client identity
	// check, unless installing from the service folder itself
	// (or the legacy folder, which is not the app).
	selfDir := filepath.Dir(self)
	appDir := selfDir
	if strings.EqualFold(filepath.Clean(selfDir), filepath.Clean(dir)) ||
		strings.EqualFold(filepath.Clean(selfDir), filepath.Clean(legacyDir)) {
		appDir = clientDir()
	} else if err := recordClientDir(selfDir); err != nil {
		return fmt.Errorf("recording the app folder: %w", err)
	}
	if err := recordOwner(); err != nil {
		return fmt.Errorf("recording the service owner: %w", err)
	}
	if err := writeMarker(dir); err != nil {
		return fmt.Errorf("writing the service ownership marker: %w", err)
	}
	replaced = true
	// Pin the client executables' hashes (High 4). From the
	// service folder itself there is nothing new to pin; the
	// recorded pins merge and stand.
	if appDir != "" {
		if err := recordClientHashes(appDir); err != nil {
			return err
		}
	}
	if err := restrictInstallDirACL(dir); err != nil {
		return fmt.Errorf("locking the service install folder: %w", err)
	}
	if err := restrictDirACL(filepath.Join(dir, "logs"), allowedUsers()); err != nil {
		logx.Warn("restricting the service log folder failed err=%s", logx.Err(err))
	}
	if err := s.Start(); err != nil {
		return fmt.Errorf("starting the service: %w", err)
	}
	if err := waitForService(15 * time.Second); err != nil {
		return err
	}
	// Migrated: clean the legacy folder of Ember's known files
	// only. Also clean a marked legacy folder left by an
	// earlier migration — but only with the marker bound to
	// the live executable in it (REPAIR 2092, D-M2): a stale
	// marker beside a real Firefox VPN's files is that
	// product's folder and is never touched.
	if legacyCleanupAllowed(wasLegacy, markerPresent(legacyDir),
		binaryBoundToEmber(filepath.Join(legacyDir, tunapi.ExeName))) {
		if err := removeOwnedFolder(legacyDir); err != nil {
			logx.Warn("cleaning the legacy TUN service folder %s failed err=%s", legacyDir, logx.Err(err))
		}
	} else if markerPresent(legacyDir) {
		logx.Warn("leaving %s in place: its Ember marker is not bound to the executable there", legacyDir)
	}
	return nil
}

func stopService(s *mgr.Service) error {
	st, err := s.Query()
	if err != nil {
		return err
	}
	if st.State == svc.Stopped {
		return nil
	}
	if st.State != svc.StopPending {
		if _, err := s.Control(svc.Stop); err != nil && !errors.Is(err, windows.ERROR_SERVICE_NOT_ACTIVE) {
			return fmt.Errorf("stopping the service: %w", err)
		}
	}
	deadline := time.Now().Add(20 * time.Second)
	for {
		st, err := s.Query()
		if err != nil {
			return err
		}
		if st.State == svc.Stopped {
			return nil
		}
		if time.Now().After(deadline) {
			return errors.New("the service does not stop")
		}
		time.Sleep(200 * time.Millisecond)
	}
}

// Uninstall stops and removes Ember's service and its folder. It needs
// administrator rights; a running service removes itself (removeSelf)
// when asked through its pipe.
//
// REPAIR 2091 (High 2): a foreign service carrying the name is
// skipped untouched — uninstalling Ember must never stop or
// delete a real Firefox VPN — and folders are cleaned of
// Ember's known files only, never RemoveAll'd. A proven legacy
// Ember install is removed from its legacy folder too.
func Uninstall() error {
	m, err := mgr.Connect()
	if err != nil {
		return fmt.Errorf("connecting to the service manager: %w", err)
	}
	defer m.Disconnect()
	legacyProven := false
	// Registry proof is read before deleting the service takes
	// its Parameters key with it.
	registryProof := registryOwner() || clientDir() != ""
	if s, err := m.OpenService(tunapi.ServiceName); err == nil {
		proof, ownership, err := classifyExisting(s)
		if err != nil {
			s.Close()
			return err
		}
		if ownership == ownershipForeign {
			logx.Warn("the %s service (%s) does not belong to Ralysnd Ember; leaving it and its folder untouched", tunapi.ServiceName, proof.BinaryPath)
			s.Close()
		} else {
			legacyProven = ownership == ownershipLegacyEmber
			stopErr := stopService(s)
			delErr := s.Delete()
			s.Close()
			if delErr != nil && !errors.Is(delErr, windows.ERROR_SERVICE_MARKED_FOR_DELETE) {
				return fmt.Errorf("removing the service: %w", delErr)
			}
			if stopErr != nil {
				return stopErr
			}
		}
	}
	dir, err := InstallDir()
	if err != nil {
		return err
	}
	// The Ember folder is cleaned only with ownership proof:
	// its marker, or the registry values Ember's install
	// wrote. A folder with neither is left.
	if markerPresent(dir) || registryProof {
		if err := removeOwnedFolder(dir); err != nil {
			return err
		}
	} else if fileExists(dir) {
		logx.Warn("leaving %s in place: no Ember ownership marker", dir)
	}
	legacyDir, err := legacyInstallDir()
	if err != nil {
		return err
	}
	// REPAIR 2092 (D-M2): as in Install, the legacy folder is
	// cleaned only proven, or marker + live Ember executable;
	// a stale marker alone never deletes a foreign product's
	// known-named files.
	if legacyCleanupAllowed(legacyProven, markerPresent(legacyDir),
		binaryBoundToEmber(filepath.Join(legacyDir, tunapi.ExeName))) {
		if err := removeOwnedFolder(legacyDir); err != nil {
			return err
		}
	} else if markerPresent(legacyDir) {
		logx.Warn("leaving %s in place: its Ember marker is not bound to the executable there", legacyDir)
	}
	return nil
}

// removeSelf removes the service from inside it: the service manager
// deletes it once it stops, and a copy of this executable outside the
// folder removes the folder once this process has ended. Only a
// service proven Ember's removes itself (High 2).
func removeSelf(self string) error {
	m, err := mgr.Connect()
	if err != nil {
		return err
	}
	defer m.Disconnect()
	s, err := m.OpenService(tunapi.ServiceName)
	if err != nil {
		return err
	}
	proof, ownership, err := classifyExisting(s)
	if err != nil {
		s.Close()
		return err
	}
	if ownership == ownershipForeign {
		s.Close()
		return fmt.Errorf("the %s service (%s) does not belong to Ralysnd Ember; refusing to remove it", tunapi.ServiceName, proof.BinaryPath)
	}
	// Leave the marker behind so the cleanup copy can prove
	// the folder is Ember's after the registry key is gone
	// with the service (a legacy install has no marker yet).
	_ = writeMarker(filepath.Dir(self))
	err = s.Delete()
	s.Close()
	if err != nil && !errors.Is(err, windows.ERROR_SERVICE_MARKED_FOR_DELETE) {
		return err
	}
	return startDetached(self, "cleanup", true, strconv.Itoa(os.Getpid()), filepath.Dir(self))
}

// Cleanup waits for process pid to end, then removes the service's folder
// dir and schedules this executable, a temporary copy, for deletion.
// The folder is removed only with Ember ownership proof (High 2):
// this command takes a folder argument, so it must never become a
// general folder deleter.
func Cleanup(pid int, dir string) error {
	waitForProcess(pid, 30*time.Second)
	err := removeFolder(dir)
	if self, e := os.Executable(); e == nil {
		p, _ := windows.UTF16PtrFromString(self)
		_ = windows.MoveFileEx(p, nil, windows.MOVEFILE_DELAY_UNTIL_REBOOT)
	}
	return err
}

// removeFolder removes Ember's service folder (the current or
// the legacy one), only with ownership proof, and only Ember's
// known files within it.
func removeFolder(dir string) error {
	want, err := InstallDir()
	if err != nil {
		return err
	}
	legacy, err := legacyInstallDir()
	if err != nil {
		return err
	}
	if !strings.EqualFold(filepath.Clean(dir), filepath.Clean(want)) &&
		!strings.EqualFold(filepath.Clean(dir), filepath.Clean(legacy)) {
		return fmt.Errorf("refusing to remove %s", dir)
	}
	// The legacy folder is another product's home too: Ember's
	// marker (written by install migration or by removeSelf
	// before deletion) proves it only bound to the live
	// executable in the folder (REPAIR 2092, D-M2) — a stale
	// marker beside a foreign binary proves nothing. The Ember
	// folder may also be proven by the registry values.
	isLegacy := strings.EqualFold(filepath.Clean(dir), filepath.Clean(legacy))
	if isLegacy {
		if !legacyCleanupAllowed(false, markerPresent(dir),
			binaryBoundToEmber(filepath.Join(dir, tunapi.ExeName))) {
			logx.Warn("leaving %s in place: no live-binary-bound Ember ownership proof", dir)
			return nil
		}
		return removeOwnedFolder(dir)
	}
	if !markerPresent(dir) && !registryOwner() && clientDir() == "" {
		logx.Warn("leaving %s in place: no Ember ownership proof", dir)
		return nil
	}
	return removeOwnedFolder(dir)
}

// applyUpdate makes the signed executable at path the service's: it is
// copied into the service's folder from the bytes that were checked, must
// not be older, and takes the running file's name; a copy of it restarts
// the service once this process has ended.
func applyUpdate(self, path string) error {
	data, err := readSigned(path)
	if err != nil {
		return err
	}
	current, err := os.ReadFile(self)
	if err == nil && bytes.Equal(current, data) {
		return errors.New("the service is already this build")
	}
	dir := filepath.Dir(self)
	next := filepath.Join(dir, newExeName)
	if err := os.WriteFile(next, data, 0o644); err != nil {
		return err
	}
	ctx, cancel := context.WithTimeout(context.Background(), 15*time.Second)
	out, err := exec.CommandContext(ctx, next, "-version").Output()
	cancel()
	if err != nil {
		os.Remove(next)
		return fmt.Errorf("the update does not run: %w", err)
	}
	if v := strings.TrimSpace(string(out)); version.Newer(version.Current, v) {
		os.Remove(next)
		return fmt.Errorf("the update is version %s, older than %s", v, version.Current)
	}
	old := filepath.Join(dir, oldExeName)
	_ = os.Remove(old)
	// A running executable may be renamed, not replaced.
	if err := os.Rename(self, old); err != nil {
		os.Remove(next)
		return err
	}
	if err := os.Rename(next, self); err != nil {
		_ = os.Rename(old, self)
		os.Remove(next)
		return err
	}
	return startDetached(self, "restart-service", false, strconv.Itoa(os.Getpid()))
}

// RestartService waits for process pid (the service before an update) to
// end, then starts the service again.
func RestartService(pid int) error {
	waitForProcess(pid, 30*time.Second)
	m, err := mgr.Connect()
	if err != nil {
		return err
	}
	defer m.Disconnect()
	s, err := m.OpenService(tunapi.ServiceName)
	if err != nil {
		return err
	}
	defer s.Close()
	// REPAIR 2091 (High 2): never start a foreign service
	// carrying the name.
	if proof, ownership, err := classifyExisting(s); err != nil {
		return err
	} else if ownership == ownershipForeign {
		return fmt.Errorf("the %s service (%s) does not belong to Ralysnd Ember; refusing to start it", tunapi.ServiceName, proof.BinaryPath)
	}
	deadline := time.Now().Add(30 * time.Second)
	for {
		err := s.Start()
		if err == nil || errors.Is(err, windows.ERROR_SERVICE_ALREADY_RUNNING) {
			return nil
		}
		if time.Now().After(deadline) {
			return err
		}
		time.Sleep(500 * time.Millisecond)
	}
}

func waitForProcess(pid int, limit time.Duration) {
	h, err := windows.OpenProcess(windows.SYNCHRONIZE, false, uint32(pid))
	if err != nil {
		return // already gone
	}
	defer windows.CloseHandle(h)
	_, _ = windows.WaitForSingleObject(h, uint32(limit.Milliseconds()))
}

// startDetached starts exe (or, with copy, a copy of it in the system's
// temporary folder) with args, to outlive this process.
func startDetached(exe, command string, copyFirst bool, args ...string) error {
	if copyFirst {
		data, err := os.ReadFile(exe)
		if err != nil {
			return err
		}
		tmp, err := os.CreateTemp(os.TempDir(), "firefox-vpn-tun-cleanup-*.exe")
		if err != nil {
			return err
		}
		_, werr := tmp.Write(data)
		cerr := tmp.Close()
		if werr != nil || cerr != nil {
			os.Remove(tmp.Name())
			return errors.Join(werr, cerr)
		}
		exe = tmp.Name()
	}
	cmd := exec.Command(exe, append([]string{command}, args...)...)
	cmd.SysProcAttr = &syscall.SysProcAttr{
		HideWindow:    true,
		CreationFlags: windows.DETACHED_PROCESS | windows.CREATE_NEW_PROCESS_GROUP,
	}
	if err := cmd.Start(); err != nil {
		return err
	}
	return cmd.Process.Release()
}

func fileExists(path string) bool {
	_, err := os.Stat(path)
	return err == nil
}
