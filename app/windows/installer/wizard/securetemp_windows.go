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
//     chain to the system trust store) and its actual signer
//     certificate's subject organization must be exactly
//     Microsoft Corporation (round 2 Low: not merely some
//     embedded certificate whose subject mentions Microsoft —
//     a foreign signer's chain can carry a Microsoft CA cert).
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

// crypt32 procs x/sys/windows does not wrap, for reading the
// PKCS#7 signer identity out of the embedded signature.
var (
	crypt32              = windows.NewLazySystemDLL("crypt32.dll")
	procCryptMsgGetParam = crypt32.NewProc("CryptMsgGetParam")
	procCryptMsgClose    = crypt32.NewProc("CryptMsgClose")
)

// cmsgSignerCertInfoParam is CMSG_SIGNER_CERT_INFO_PARAM: the
// CERT_INFO (issuer + serial number) of the certificate that
// actually signed the message — the shape Microsoft's own
// Authenticode sample uses to find the signer certificate.
const cmsgSignerCertInfoParam = 7

// authenticodeSignerIsMicrosoft proves the certificate that
// actually signed path has subject organization exactly
// "Microsoft Corporation". REPAIR 2091 round 2 (Low): the old
// shape accepted ANY embedded certificate whose subject
// contained "Microsoft" — a foreign-signed binary whose chain
// merely passes through a Microsoft CA (or that embeds a
// Microsoft cert beside its own signer) passed. Now the
// signer is identified from the PKCS#7 message itself
// (CryptMsgGetParam CMSG_SIGNER_CERT_INFO_PARAM, then
// CertFindCertificateInStore CERT_FIND_SUBJECT_CERT) and only
// that certificate's subject is judged. Combined with
// verifyAuthenticode's chain validation this refuses a
// validly-signed-but-foreign binary swapped in for the
// Microsoft bootstrapper.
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
	defer procCryptMsgClose.Call(uintptr(msg))
	// Size, then fetch, the signer CERT_INFO.
	var size uint32
	r, _, callErr := procCryptMsgGetParam.Call(uintptr(msg),
		cmsgSignerCertInfoParam, 0, 0, uintptr(unsafe.Pointer(&size)))
	if r == 0 || size == 0 {
		return fmt.Errorf("reading the signer of %s: %v", filepath.Base(path), callErr)
	}
	buf := make([]byte, size)
	r, _, callErr = procCryptMsgGetParam.Call(uintptr(msg),
		cmsgSignerCertInfoParam, 0, uintptr(unsafe.Pointer(&buf[0])),
		uintptr(unsafe.Pointer(&size)))
	if r == 0 {
		return fmt.Errorf("reading the signer of %s: %v", filepath.Base(path), callErr)
	}
	signerInfo := (*windows.CertInfo)(unsafe.Pointer(&buf[0]))
	cert, err := windows.CertFindCertificateInStore(store,
		windows.X509_ASN_ENCODING|windows.PKCS_7_ASN_ENCODING, 0,
		windows.CERT_FIND_SUBJECT_CERT, unsafe.Pointer(signerInfo), nil)
	if err != nil || cert == nil {
		return fmt.Errorf("finding the signer certificate of %s: %w", filepath.Base(path), err)
	}
	defer windows.CertFreeCertificateContext(cert)
	org := certSubjectAttr(cert, "2.5.4.10") // szOID_ORGANIZATION_NAME
	if !strings.EqualFold(strings.TrimSpace(org), "Microsoft Corporation") {
		return fmt.Errorf("%s signer subject organization is %q, not Microsoft Corporation — refusing to run it",
			filepath.Base(path), org)
	}
	return nil
}

// certSubjectAttr returns one subject attribute (by OID) of a
// certificate, or "" when it has none.
func certSubjectAttr(cert *windows.CertContext, oid string) string {
	oidBytes := append([]byte(oid), 0)
	n := windows.CertGetNameString(cert, windows.CERT_NAME_ATTR_TYPE, 0,
		unsafe.Pointer(&oidBytes[0]), nil, 0)
	if n <= 1 {
		return ""
	}
	buf := make([]uint16, n)
	windows.CertGetNameString(cert, windows.CERT_NAME_ATTR_TYPE, 0,
		unsafe.Pointer(&oidBytes[0]), &buf[0], n)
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
