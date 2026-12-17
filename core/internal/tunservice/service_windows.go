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
const (
	installFolder = "Firefox VPN"
	displayName   = "Firefox VPN TUN"
	description   = "Runs the TUN mode of Firefox VPN."
	newExeName    = "firefox-vpn-tun.new.exe"
	oldExeName    = "firefox-vpn-tun.old.exe"
)

// usersKey holds the SIDs of the users who installed the service, the
// only ones (with the system and administrators) who may open its pipe.
const usersKey = `SYSTEM\CurrentControlSet\Services\` + tunapi.ServiceName + `\Parameters`

// InstallDir is the installed service's folder.
func InstallDir() (string, error) {
	pf, err := windows.KnownFolderPath(windows.FOLDERID_ProgramFiles, 0)
	if err != nil {
		return "", err
	}
	return filepath.Join(pf, installFolder), nil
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
	server := NewServer(Config{
		Version:               version.Current,
		Self:                  h.self,
		Update:                func(path string) error { return applyUpdate(h.self, path) },
		Uninstall:             func() error { return removeSelf(h.self) },
		RequireClientIdentity: true,
		ClientDir:             recordedClientDir,
		InstallDir:            installDir,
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

// Install installs this executable as the service, or replaces the one
// installed, lets the user with SID user use it, and starts it. It needs
// administrator rights.
func Install(user string) (err error) {
	self, err := os.Executable()
	if err != nil {
		return err
	}
	dir, err := InstallDir()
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
	if exists {
		defer s.Close()
		if err := stopService(s); err != nil {
			return err
		}
	}
	if err := os.MkdirAll(filepath.Join(dir, "logs"), 0o755); err != nil {
		return err
	}
	// Snapshot what is installed now, so a failure later in Install
	// rolls back instead of leaving a half-replaced service.
	oldExe, _ := os.ReadFile(target)
	oldDLL, _ := os.ReadFile(filepath.Join(dir, "wintun.dll"))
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
	// BUILD 2069 packaged-layout: wintun.dll must sit beside the
	// INSTALLED service too. The bundle carries it in the app's
	// core folder (fetch-windows-sidecars), but Install copied
	// only the exe into Program Files\Firefox VPN, leaving DLL
	// resolution to whatever else on the machine provides one.
	// Copy it from beside this executable when present; absence
	// is not fatal here (the adapter open names that failure).
	if dllPath := filepath.Join(filepath.Dir(self), "wintun.dll"); fileExists(dllPath) {
		// Only a properly signed wintun.dll goes beside the SYSTEM
		// service; an unsigned/tampered one refuses the install.
		if err := verifyAuthenticode(dllPath); err != nil {
			return fmt.Errorf("wintun.dll beside the app is not properly signed: %w", err)
		}
		dll, err := os.ReadFile(dllPath)
		if err != nil {
			return err
		}
		if err := replaceFile(filepath.Join(dir, "wintun.dll"), dll, 0o755); err != nil {
			return fmt.Errorf("copying wintun.dll to %s: %w", dir, err)
		}
		replaced = true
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
	// check, unless installing from the service folder itself.
	if !strings.EqualFold(filepath.Clean(filepath.Dir(self)), filepath.Clean(dir)) {
		if err := recordClientDir(filepath.Dir(self)); err != nil {
			return fmt.Errorf("recording the app folder: %w", err)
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
	return waitForService(15 * time.Second)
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

// Uninstall stops and removes the service and its folder. It needs
// administrator rights; a running service removes itself (removeSelf)
// when asked through its pipe.
func Uninstall() error {
	m, err := mgr.Connect()
	if err != nil {
		return fmt.Errorf("connecting to the service manager: %w", err)
	}
	defer m.Disconnect()
	if s, err := m.OpenService(tunapi.ServiceName); err == nil {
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
	dir, err := InstallDir()
	if err != nil {
		return err
	}
	return removeFolder(dir)
}

// removeSelf removes the service from inside it: the service manager
// deletes it once it stops, and a copy of this executable outside the
// folder removes the folder once this process has ended.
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
	err = s.Delete()
	s.Close()
	if err != nil && !errors.Is(err, windows.ERROR_SERVICE_MARKED_FOR_DELETE) {
		return err
	}
	return startDetached(self, "cleanup", true, strconv.Itoa(os.Getpid()), filepath.Dir(self))
}

// Cleanup waits for process pid to end, then removes the service's folder
// dir and schedules this executable, a temporary copy, for deletion.
func Cleanup(pid int, dir string) error {
	waitForProcess(pid, 30*time.Second)
	err := removeFolder(dir)
	if self, e := os.Executable(); e == nil {
		p, _ := windows.UTF16PtrFromString(self)
		_ = windows.MoveFileEx(p, nil, windows.MOVEFILE_DELAY_UNTIL_REBOOT)
	}
	return err
}

// removeFolder removes the service's folder, never another: only the
// Firefox VPN folder in Program Files.
func removeFolder(dir string) error {
	want, err := InstallDir()
	if err != nil {
		return err
	}
	if !strings.EqualFold(filepath.Clean(dir), filepath.Clean(want)) {
		return fmt.Errorf("refusing to remove %s", dir)
	}
	var last error
	for range 20 {
		if last = os.RemoveAll(dir); last == nil {
			return nil
		}
		time.Sleep(500 * time.Millisecond)
	}
	return last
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
