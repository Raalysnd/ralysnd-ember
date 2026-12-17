package tunservice

import (
	"bytes"
	"strings"
)

// REPAIR 2091 (High 2): the TUN service used to install into
// "Program Files\Firefox VPN" under the name FirefoxVPNTun and
// install/uninstall operated on whatever service and folder
// carried those names — a real Firefox VPN on the same PC was
// stopped, replaced, and deleted by Ember's installer. The
// service now lives under Ember's own root
// ("Program Files\Ralysnd Ember\TunService", service_windows.go)
// and every install/uninstall first proves ownership:
//
//   - a service whose binary is in Ember's service folder, or
//     anywhere under the Ember root, is Ember's;
//   - a service in the LEGACY folder is Ember's only with an
//     ownership proof a foreign install does not have: the
//     marker file, the registry Owner value, or the recorded
//     ClientDir (all written only by Ember's elevated install);
//   - anything else is foreign: install refuses (the name is
//     taken), uninstall skips it untouched, and its folder is
//     never deleted.
//
// The marker/registry values are not a signature — an
// administrator could forge them — they distinguish Ember's
// install from another product's, which is the collision this
// fixes. The unsigned-binary residual is owner-held.
//
// REPAIR 2092 (D-M2): those proofs are stale-able. In the
// Ember-first-then-real-Firefox-VPN sequence the marker file and
// the registry Owner/ClientDir values survive the foreign
// install (it does not know to remove them), so proof alone
// classified the foreign service in the legacy folder as
// Ember's and the next Ember install/uninstall stopped and
// replaced it. Legacy proof therefore also has to be bound to
// the live binary: the executable actually registered (or
// actually in the folder being cleaned) must carry Ember's
// branding (binaryBranded). A real Firefox VPN binary does not;
// every Ember build that ever installed into the legacy folder
// does (the WFP provider name). The same binding gates legacy
// folder cleanup, which used to run on the marker alone.

// ownerMarkerName is the ownership marker file in the service
// folder; ownerMarkerContent what Ember writes in it.
const (
	ownerMarkerName    = "ember-owner.marker"
	ownerMarkerContent = "Ralysnd Ember TUN service\n"
	// ownerRegistryValue is the registry value (under the
	// service's Parameters key) naming the owning product.
	ownerRegistryValue = "Owner"
	ownerRegistryData  = "Ralysnd Ember"
)

// serviceOwnership is whose a registered service is.
type serviceOwnership int

const (
	ownershipForeign serviceOwnership = iota
	ownershipEmber
	ownershipLegacyEmber
)

// ownershipProof is the evidence gathered about an existing
// service/folder before touching it.
type ownershipProof struct {
	// BinaryPath is the service's registered executable path
	// ("" when no service is registered).
	BinaryPath string
	// Marker: the marker file with Ember's content is present
	// in the folder the binary lives in (or the folder being
	// considered for removal).
	Marker bool
	// RegistryOwner: the Owner registry value names Ember.
	RegistryOwner bool
	// ClientDirRecorded: a ClientDir is recorded (only Ember's
	// install writes one).
	ClientDirRecorded bool
	// BinaryBound: the live binary at BinaryPath carries
	// Ember's branding (binaryBranded). Required for a legacy
	// classification (D-M2): marker/registry proof without it
	// may be stale leftovers beside a foreign binary.
	BinaryBound bool
}

// binaryBranded reports whether an executable's bytes carry
// Ember's name. This binds stale ownership proof to the live
// binary (D-M2); it is not a signature — an administrator could
// embed the string — the same class as the marker itself.
func binaryBranded(data []byte) bool {
	return bytes.Contains(data, []byte("Ralysnd Ember"))
}

// legacyCleanupAllowed decides whether the legacy folder may be
// cleaned of Ember's known files: the service that lived there
// was proven Ember's (live binary bound, classifyService), or
// the folder carries the marker AND the executable in it is
// Ember-branded. A stale marker beside a foreign executable
// (D-M2) is never enough.
func legacyCleanupAllowed(provenLegacy, marker, exeBound bool) bool {
	return provenLegacy || (marker && exeBound)
}

// classifyService decides ownership of a service whose binary
// is proof.BinaryPath, given Ember's service folder, the Ember
// root above it, and the legacy folder. Paths compare
// normalized (case/separator-insensitive, .. collapsed).
func classifyService(proof ownershipProof, serviceDir, emberRoot, legacyDir string) serviceOwnership {
	binary := normalizePath(proof.BinaryPath)
	if binary == "" {
		return ownershipForeign
	}
	dir := normalizePath(dirOf(proof.BinaryPath))
	if dir == normalizePath(serviceDir) || underDir(binary, emberRoot) {
		return ownershipEmber
	}
	if dir == normalizePath(legacyDir) && proof.BinaryBound &&
		(proof.Marker || proof.RegistryOwner || proof.ClientDirRecorded) {
		return ownershipLegacyEmber
	}
	// A marker/registry proof with the binary in a folder Ember
	// does not recognise is not enough: the binary could have
	// been moved there by anything. Foreign.
	return ownershipForeign
}

// underDir reports whether path is inside dir (not dir itself).
func underDir(path, dir string) bool {
	p, d := normalizePath(path), normalizePath(dir)
	return d != "" && strings.HasPrefix(p, d+`\`)
}

// parseServiceBinaryPath extracts the executable from a service
// BinaryPathName as the service manager reports it: a quoted
// path, or an unquoted path followed by arguments
// ("C:\Program Files\...\firefox-vpn-tun.exe service"). An
// unquoted path with spaces is ambiguous in general; the
// executable name is known, so the path ends at its first
// ".exe" (case-insensitive) when present.
func parseServiceBinaryPath(binaryPathName string) string {
	s := strings.TrimSpace(binaryPathName)
	if s == "" {
		return ""
	}
	if strings.HasPrefix(s, `"`) {
		if end := strings.Index(s[1:], `"`); end >= 0 {
			return s[1 : 1+end]
		}
		return strings.Trim(s, `"`)
	}
	if i := strings.Index(strings.ToLower(s), ".exe"); i >= 0 {
		return s[:i+len(".exe")]
	}
	if fields := strings.Fields(s); len(fields) > 0 {
		return fields[0]
	}
	return s
}

// knownServiceFiles are the only files Ember removes from its
// service folder: anything else there is not Ember's to delete
// (a foreign file in the folder survives uninstall, and the
// folder itself then stays, reported, rather than being
// RemoveAll'd).
var knownServiceFiles = []string{
	"firefox-vpn-tun.exe",
	"firefox-vpn-tun.new.exe",
	"firefox-vpn-tun.old.exe",
	"firefox-vpn-tun.exe.tmp",
	"wintun.dll",
	"wintun.dll.tmp",
	ownerMarkerName,
}
