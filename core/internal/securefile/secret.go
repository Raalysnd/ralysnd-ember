package securefile

import (
	"bytes"
	"errors"
	"os"
)

// secretMagic marks a file whose contents are protected for the current
// user (DPAPI on Windows). Files without it are legacy plaintext from
// before protection existed; ReadSecret migrates them in place on
// first read, and MigrateSecret lets a start-up sweep rewrite them
// before anything needs them, so plaintext does not linger until
// some later write happens to replace the file.
var secretMagic = []byte("EMBER-DPAPI1\n")

// WriteSecret writes data like WritePrivate, additionally protected for
// the current user where the platform supports it (Windows DPAPI): a
// copy of the data folder alone no longer reveals the secret. On other
// platforms the file relies on owner-only permissions.
func WriteSecret(path string, data []byte) error {
	protected, ok, err := platformProtect(data)
	if err != nil {
		return err
	}
	if ok {
		data = append(append([]byte{}, secretMagic...), protected...)
	}
	return WritePrivate(path, data)
}

// MigrateSecret rewrites a legacy plaintext secret file in
// protected form, in place, and reports whether it did. A file
// already protected, a missing file, and a platform without
// protection (POSIX permissions are the protection there) are
// all a quiet no-op. The plaintext is replaced through
// WritePrivate's atomic rename, so a crash mid-migration leaves
// either the old file or the protected one, never a torn secret.
func MigrateSecret(path string) (bool, error) {
	data, err := os.ReadFile(path)
	if errors.Is(err, os.ErrNotExist) {
		return false, nil
	}
	if err != nil {
		return false, err
	}
	if bytes.HasPrefix(data, secretMagic) {
		return false, nil
	}
	protected, ok, err := platformProtect(data)
	if err != nil {
		return false, err
	}
	if !ok {
		return false, nil
	}
	if err := WritePrivate(path, append(append([]byte{}, secretMagic...), protected...)); err != nil {
		return false, err
	}
	return true, nil
}

// ReadSecret reads a file written by WriteSecret, or a legacy plaintext
// file from before protection existed. A legacy file is migrated
// to protected form as it is read (best effort: a failed rewrite
// still returns the secret, and the next read or start-up sweep
// retries — refusing the secret over a transient file lock would
// break sign-in to protect a file that is already on disk).
func ReadSecret(path string) ([]byte, error) {
	data, err := os.ReadFile(path)
	if err != nil {
		return nil, err
	}
	if !bytes.HasPrefix(data, secretMagic) {
		_, _ = MigrateSecret(path)
		return data, nil
	}
	plain, ok, err := platformUnprotect(data[len(secretMagic):])
	if err != nil {
		return nil, err
	}
	if !ok {
		return nil, errors.New("this secret was protected on Windows and cannot be read here")
	}
	return plain, nil
}
