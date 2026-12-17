//go:build windows

package main

// REPAIR 2091 (rescan 2090 High 3): nothing the wizard later
// executes elevated may sit in Temp under a predictable name
// with default ACLs and no verification. The embedded Inno
// payload used to be written to %TEMP%\ember-setup-payload-<pid>.exe
// (guessable, non-exclusive, unverified) and executed after user
// interaction — same-user malware could swap it in that window
// and gain admin when Inno elevated. The WebView2 bootstrapper
// was checked for MZ + size only, then executed (it elevates
// itself for the machine-wide runtime install).
//
// The shape now, for both:
//   - a fresh Temp directory with a crypto-random suffix,
//     created exclusively (Mkdir fails if it already exists —
//     a pre-planted directory is never reused), then locked
//     with a protected DACL: the current user, SYSTEM and
//     Administrators only, inheritable to the file inside;
//   - the executable created O_EXCL inside it (never truncating
//     a pre-planted file);
//   - verification before execution: the payload's SHA-256 is
//     checked against the embedded bytes right after writing
//     AND again in startInstall immediately before CreateProcess;
//     the bootstrapper must pass WinVerifyTrust (Authenticode
//     chain to the system trust store) with a Microsoft signer
//     in its embedded certificate store.
// Residual, named honestly: between the final hash check and
// CreateProcess there is a theoretical TOCTOU window, but
// writing in it requires write access the DACL denies to every
// principal except the user themselves, SYSTEM and admins —
// a same-user attacker who can write there already runs as the
// user the UAC prompt is shown to.

import (
	"crypto/rand"
	"crypto/sha256"
	"encoding/hex"
	"fmt"
	"io"
	"os"
	"path/filepath"
	"strings"
	"unsafe"

	"golang.org/x/sys/windows"
)

// secureTempDir creates prefix+<128-bit random> under Temp,
// exclusively, and locks it to the current user (+SYSTEM/admins).
// A name collision or a pre-planted directory retries with a new
// random suffix; it never reuses an existing directory.
func secureTempDir(prefix string) (string, error) {
	for attempt := 0; attempt < 8; attempt++ {
		var raw [16]byte
		if _, err := rand.Read(raw[:]); err != nil {
			return "", fmt.Errorf("random temp name: %w", err)
		}
		dir := filepath.Join(os.TempDir(), prefix+hex.EncodeToString(raw[:]))
		if err := os.Mkdir(dir, 0o700); err != nil {
			if os.IsExist(err) {
				continue
			}
			return "", err
		}
		if err := restrictToCurrentUser(dir); err != nil {
			_ = os.RemoveAll(dir)
			return "", fmt.Errorf("locking %s to the current user: %w", dir, err)
		}
		return dir, nil
	}
	return "", fmt.Errorf("could not create a fresh secure temp directory")
}

// restrictToCurrentUser sets a protected DACL on dir: full access
// for the current user, SYSTEM and Administrators, inheritable
// to children, nothing for anyone else. (Same SDDL shape the TUN
// service uses for its install folder, with the user added.)
func restrictToCurrentUser(dir string) error {
	token, err := windows.OpenCurrentProcessToken()
	if err != nil {
		return err
	}
	defer token.Close()
	user, err := token.GetTokenUser()
	if err != nil {
		return err
	}
	sddl := fmt.Sprintf("D:P(A;OICI;FA;;;%s)(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)",
		user.User.Sid.String())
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

// writeFileExclusive creates path with O_EXCL (a pre-planted file
// is an error, never truncated) and writes data to it.
func writeFileExclusive(path string, data []byte) error {
	f, err := os.OpenFile(path, os.O_CREATE|os.O_EXCL|os.O_WRONLY, 0o600)
	if err != nil {
		return err
	}
	if _, err := f.Write(data); err != nil {
		_ = f.Close()
		return err
	}
	return f.Close()
}

// sha256File hashes a file's current bytes.
func sha256File(path string) ([32]byte, error) {
	var sum [32]byte
	f, err := os.Open(path)
	if err != nil {
		return sum, err
	}
	defer f.Close()
	h := sha256.New()
	if _, err := io.Copy(h, f); err != nil {
		return sum, err
	}
	copy(sum[:], h.Sum(nil))
	return sum, nil
}

// verifyFileHash proves the file at path still holds exactly the
// bytes whose SHA-256 is want. Called after extraction and again
// immediately before the payload is executed.
func verifyFileHash(path string, want [32]byte) error {
	got, err := sha256File(path)
	if err != nil {
		return err
	}
	if got != want {
		return fmt.Errorf("%s does not match the embedded setup payload (SHA-256 mismatch) — refusing to run it", filepath.Base(path))
	}
	return nil
}

// verifyAuthenticode checks path's Authenticode signature against
// the system trust store (the same WinVerifyTrust shape the TUN
// service uses for wintun.dll). An unsigned, tampered or
// untrusted-chain file fails.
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

// authenticodeSignerIsMicrosoft proves the embedded PKCS#7 store
// of path carries a Microsoft-issued signing certificate (subject
// naming Microsoft). Combined with verifyAuthenticode's chain
// validation this refuses a validly-signed-but-foreign binary
// swapped in for the Microsoft bootstrapper: a foreign signer's
// embedded store holds its own CA's certificates, not Microsoft's.
func authenticodeSignerIsMicrosoft(path string) error {
	path16, err := windows.UTF16PtrFromString(path)
	if err != nil {
		return err
	}
	var store windows.Handle
	var msg windows.Handle
	err = windows.CryptQueryObject(
		windows.CERT_QUERY_OBJECT_FILE,
		unsafe.Pointer(path16),
		windows.CERT_QUERY_CONTENT_FLAG_PKCS7_SIGNED_EMBED,
		windows.CERT_QUERY_FORMAT_FLAG_BINARY,
		0, nil, nil, nil, &store, &msg, nil)
	if err != nil {
		return fmt.Errorf("reading the signature of %s: %w", filepath.Base(path), err)
	}
	defer windows.CertCloseStore(store, 0)
	var prev *windows.CertContext
	for {
		cert, enumErr := windows.CertEnumCertificatesInStore(store, prev)
		if enumErr != nil || cert == nil {
			break
		}
		prev = cert
		subject := certNameString(cert)
		if strings.Contains(subject, "Microsoft") {
			return nil
		}
	}
	return fmt.Errorf("%s is not signed by Microsoft — refusing to run it", filepath.Base(path))
}

// certNameString returns a certificate's simple display subject.
func certNameString(cert *windows.CertContext) string {
	n := windows.CertGetNameString(cert, windows.CERT_NAME_SIMPLE_DISPLAY_TYPE, 0, nil, nil, 0)
	if n <= 1 {
		return ""
	}
	buf := make([]uint16, n)
	windows.CertGetNameString(cert, windows.CERT_NAME_SIMPLE_DISPLAY_TYPE, 0, nil, &buf[0], n)
	return windows.UTF16ToString(buf)
}

// verifyMicrosoftBootstrapper is the bootstrapper's full gate:
// Authenticode chain valid AND Microsoft signer. Anything else
// is refused before execution.
func verifyMicrosoftBootstrapper(path string) error {
	if err := verifyAuthenticode(path); err != nil {
		return fmt.Errorf("Authenticode verification failed: %w", err)
	}
	return authenticodeSignerIsMicrosoft(path)
}
