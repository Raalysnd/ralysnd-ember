//go:build windows

package desktop

import (
	"errors"
	"strings"

	"golang.org/x/sys/windows"
	"golang.org/x/sys/windows/registry"
)

// systemProxySupported: Windows always has the setting.
func systemProxySupported() bool { return true }

// The user's proxy setting (what "Use a proxy server" and "Use setup
// script" in Windows settings, and most browsers, read). A ProxyServer
// without a scheme is an HTTP proxy for every protocol, which the local
// proxy serves on its SOCKS5 port. This program never sets AutoConfigURL
// (a setup script), but removes the user's while its own setting is in
// place, since Windows would use the script first. The previous setting
// is kept under backupKey and restored when this program's setting is
// removed. Tests replace the key names.
var (
	internetSettingsKey = `Software\Microsoft\Windows\CurrentVersion\Internet Settings`
	backupKey           = `Software\FirefoxVPN\PreviousProxy`
)

// systemProxyBypass keeps local and private addresses off the proxy.
const systemProxyBypass = "localhost;127.*;10.*;172.16.*;172.17.*;172.18.*;172.19.*;172.20.*;172.21.*;172.22.*;172.23.*;172.24.*;172.25.*;172.26.*;172.27.*;172.28.*;172.29.*;172.30.*;172.31.*;192.168.*;<local>"

var (
	wininet               = windows.NewLazySystemDLL("wininet.dll")
	procInternetSetOption = wininet.NewProc("InternetSetOptionW")
)

const (
	internetOptionSettingsChanged = 39
	internetOptionRefresh         = 37
)

// proxySetting is the part of the user's Internet Settings this program
// changes.
type proxySetting struct {
	enabled  bool   // ProxyEnable: use ProxyServer
	server   string // ProxyServer
	override string // ProxyOverride
	script   string // AutoConfigURL (the user's setup script), "" when unset
}

func readProxySetting(k registry.Key) proxySetting {
	on, _, _ := k.GetIntegerValue("ProxyEnable")
	server, _, _ := k.GetStringValue("ProxyServer")
	override, _, _ := k.GetStringValue("ProxyOverride")
	script, _, _ := k.GetStringValue("AutoConfigURL")
	return proxySetting{enabled: on == 1, server: server, override: override, script: script}
}

func writeProxySetting(k registry.Key, p proxySetting) error {
	// Disable first, enable last: a partial write never leaves an
	// enabled proxy pointing at a half-written server.
	if err := k.SetDWordValue("ProxyEnable", 0); err != nil {
		return err
	}
	if err := k.SetStringValue("ProxyServer", p.server); err != nil {
		return err
	}
	if err := k.SetStringValue("ProxyOverride", p.override); err != nil {
		return err
	}
	if p.script == "" {
		if err := k.DeleteValue("AutoConfigURL"); err != nil && !errors.Is(err, registry.ErrNotExist) {
			return err
		}
	} else if err := k.SetStringValue("AutoConfigURL", p.script); err != nil {
		return err
	}
	enabled := uint32(0)
	if p.enabled {
		enabled = 1
	}
	return k.SetDWordValue("ProxyEnable", enabled)
}

// backupOwnerPrefix marks a backup this program family took. The
// suffix is the server that was being set when the backup was taken;
// it is NOT an exact-match requirement (REPAIR 2090): Ember sets
// socks=127.0.0.1:10808 (Xray) or :20862 (sing-box) and the Mozilla
// core sets 127.0.0.1:10810, all through this same backup key, and a
// port/engine switch must preserve the pre-Ember setting instead of
// discarding it (exact-owner match) or overwriting it with the
// previous Ember setting (setSystemProxy below).
const backupOwnerPrefix = "firefox-vpn-core:"

// backupOwner returns the Owner marker, "" when absent/unreadable
// (a pre-marker backup).
func backupOwner() string {
	backup, err := registry.OpenKey(registry.CURRENT_USER, backupKey, registry.QUERY_VALUE)
	if err != nil {
		return ""
	}
	defer backup.Close()
	owner, _, err := backup.GetStringValue("Owner")
	if err != nil {
		return ""
	}
	return owner
}

// isOurFamily reports whether p has the exact shape this program
// writes (enabled, a loopback server, our bypass list, no script),
// for any of its ports — as opposed to isOurs, one exact server.
func (p proxySetting) isOurFamily() bool {
	if !p.enabled || p.script != "" || p.override != systemProxyBypass {
		return false
	}
	hostPort := strings.TrimPrefix(p.server, "socks=")
	host, port, ok := strings.Cut(hostPort, ":")
	if !ok || host != "127.0.0.1" || port == "" {
		return false
	}
	for _, c := range port {
		if c < '0' || c > '9' {
			return false
		}
	}
	return true
}

// readBackup reads the saved previous setting. A corrupt backup (wrong
// types, absurd lengths, another owner's marker) restores to "no proxy"
// rather than to a half-read setting. A family marker for a DIFFERENT
// server is still our backup (see backupOwnerPrefix).
func readBackup(server string) proxySetting {
	backup, err := registry.OpenKey(registry.CURRENT_USER, backupKey, registry.QUERY_VALUE)
	if err != nil {
		return proxySetting{}
	}
	defer backup.Close()
	if owner, _, err := backup.GetStringValue("Owner"); err == nil && owner != "" && !strings.HasPrefix(owner, backupOwnerPrefix) {
		return proxySetting{}
	}
	on, _, err1 := backup.GetIntegerValue("ProxyEnable")
	srv, _, err2 := backup.GetStringValue("ProxyServer")
	override, _, err3 := backup.GetStringValue("ProxyOverride")
	script, _, err4 := backup.GetStringValue("AutoConfigURL")
	for _, err := range []error{err1, err2, err3, err4} {
		if err != nil && !errors.Is(err, registry.ErrNotExist) {
			return proxySetting{}
		}
	}
	if on > 1 || len(srv) > 1024 || len(override) > 4096 || len(script) > 2048 {
		return proxySetting{}
	}
	return proxySetting{enabled: on == 1, server: srv, override: override, script: script}
}

// isOurs reports whether p is the setting this program makes for the
// proxy at server. REPAIR 2092 (rescan 2091 lane D Medium 3): the
// server alone is not proof — socks=127.0.0.1:10808 is v2rayN's
// default too, and a foreign v2rayN system proxy was claimed (and
// restored away) by Ember. This program always writes its exact
// bypass list and removes the setup script, so the claim requires
// the full shape: exact server + exact bypass + no script. A
// same-server foreign setting is taken over only by an explicit
// set (which backs it up first), never by a restore.
func (p proxySetting) isOurs(server string) bool {
	return server != "" && p.enabled && p.server == server &&
		p.override == systemProxyBypass && p.script == ""
}

// setSystemProxy points the user's proxy at server, keeping the previous
// setting unless it is already this program's.
func setSystemProxy(server string) error {
	next := proxySetting{enabled: true, server: server, override: systemProxyBypass}
	k, err := registry.OpenKey(registry.CURRENT_USER, internetSettingsKey, registry.QUERY_VALUE|registry.SET_VALUE)
	if err != nil {
		return err
	}
	defer k.Close()
	current := readProxySetting(k)
	if current == next {
		return nil
	}
	if !current.isOurs(server) {
		backup, _, err := registry.CreateKey(registry.CURRENT_USER, backupKey, registry.SET_VALUE)
		if err != nil {
			return err
		}
		// REPAIR 2090: switching ports/engines (10808 -> 20862,
		// Ember -> Mozilla core) while our setting is in place
		// must NOT overwrite the pre-Ember backup with the
		// outgoing Ember setting — restore would then resurrect
		// a dead local SOCKS and the user's own proxy would be
		// lost. With a family-marked backup, preserve it and
		// only re-point the marker; a family-shaped current with
		// no marked backup is a leftover of ours, so the honest
		// previous is "no proxy", never the leftover itself.
		preserve := current.isOurFamily() && strings.HasPrefix(backupOwner(), backupOwnerPrefix)
		if preserve {
			err = backup.SetStringValue("Owner", backupOwnerPrefix+server)
		} else {
			previous := current
			if current.isOurFamily() {
				previous = proxySetting{}
			}
			err = writeProxySetting(backup, previous)
			if err == nil {
				err = backup.SetStringValue("Owner", backupOwnerPrefix+server)
			}
		}
		backup.Close()
		if err != nil {
			return err
		}
	}
	if err := writeProxySetting(k, next); err != nil {
		_ = writeProxySetting(k, current) // roll the partial write back
		return err
	}
	announceProxyChange()
	return nil
}

// restoreSystemProxy brings back the setting from before this program's,
// but only while the user's setting is still this program's (the proxy at
// server): a proxy the user chose meanwhile stays.
func restoreSystemProxy(server string) error {
	k, err := registry.OpenKey(registry.CURRENT_USER, internetSettingsKey, registry.QUERY_VALUE|registry.SET_VALUE)
	if err != nil {
		return err
	}
	defer k.Close()
	if !readProxySetting(k).isOurs(server) {
		return nil
	}
	previous := readBackup(server)
	if previous.isOurs(server) || previous.isOurFamily() {
		// A family-shaped backup is a legacy overwritten backup
		// (the outgoing Ember setting), never the user's own:
		// restoring it would point the system at a dead local
		// SOCKS after quit/uninstall.
		previous = proxySetting{}
	}
	if err := writeProxySetting(k, previous); err != nil {
		return err
	}
	deleteBackup()
	announceProxyChange()
	return nil
}

// systemProxyTaken reports whether another program replaced this
// program's setting for the proxy at server, and what the setting points
// at now: a setup script (which Windows uses first), another proxy, or ""
// when it turned the proxy off.
func systemProxyTaken(server string) (bool, string) {
	k, err := registry.OpenKey(registry.CURRENT_USER, internetSettingsKey, registry.QUERY_VALUE)
	if err != nil {
		return false, ""
	}
	defer k.Close()
	p := readProxySetting(k)
	switch {
	case p.script != "":
		return true, p.script
	case p.isOurs(server):
		return false, ""
	case p.enabled:
		return true, p.server
	}
	return true, ""
}

// clearSystemProxy turns the user's system proxy off: no proxy server and
// no setup script, whoever set them (v2rayN's "Clear system proxy").
func clearSystemProxy() error {
	k, err := registry.OpenKey(registry.CURRENT_USER, internetSettingsKey, registry.QUERY_VALUE|registry.SET_VALUE)
	if err != nil {
		return err
	}
	defer k.Close()
	current := readProxySetting(k)
	if !current.enabled && current.script == "" {
		return nil
	}
	current.enabled, current.script = false, ""
	if err := writeProxySetting(k, current); err != nil {
		return err
	}
	deleteBackup()
	announceProxyChange()
	return nil
}

// deleteBackup removes the PreviousProxy backup only when its Owner
// marker proves this program family took it (REPAIR 2092 Medium 3):
// the key is shared, and a foreign/absent Owner means it is not
// Ember's to destroy — restore used to delete it unconditionally,
// even when the backup was not used.
func deleteBackup() {
	if !strings.HasPrefix(backupOwner(), backupOwnerPrefix) {
		return
	}
	_ = registry.DeleteKey(registry.CURRENT_USER, backupKey)
	if parent := backupKey[:strings.LastIndex(backupKey, `\`)]; parent != "Software" {
		_ = registry.DeleteKey(registry.CURRENT_USER, parent) // only when empty
	}
}

// announceProxyChange tells running applications to read the setting
// again; tests replace it.
var announceProxyChange = func() {
	_, _, _ = procInternetSetOption.Call(0, internetOptionSettingsChanged, 0, 0)
	_, _, _ = procInternetSetOption.Call(0, internetOptionRefresh, 0, 0)
}

// Exported for the ember-sysproxy one-shot helper (BUILD 2062,
// H-7): the Electron shell's system-proxy setter for V2Ray Proxy
// capture mode. The implementation stays exactly this file's
// (the arman shape — backup/restore + WinINET announce); these
// wrappers are the only added surface, so a rebase re-applies
// them onto HEAD with the rest of the Ember glue.
func SetSystemProxy(server string) error     { return setSystemProxy(server) }
func RestoreSystemProxy(server string) error { return restoreSystemProxy(server) }
func ClearSystemProxy() error                { return clearSystemProxy() }

// SystemProxyState reports the current setting for server: the
// raw ProxyServer value, whether the proxy is enabled, whether
// the setting is this program's, and whether another program
// replaced it (taken, takenBy — a setup script, another proxy,
// or "" when it turned the proxy off).
func SystemProxyState(server string) (enabled bool, current string, ours bool, taken bool, takenBy string) {
	k, err := registry.OpenKey(registry.CURRENT_USER, internetSettingsKey, registry.QUERY_VALUE)
	if err != nil {
		return false, "", false, false, ""
	}
	defer k.Close()
	p := readProxySetting(k)
	taken, takenBy = systemProxyTaken(server)
	return p.enabled, p.server, p.isOurs(server), taken, takenBy
}
