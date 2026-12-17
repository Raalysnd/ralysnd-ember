package securefile

import (
	"bytes"
	"errors"
	"os"
)

// secretMagic marks a file whose contents are protected for the current
// user (DPAPI on Windows). Files without it are legacy plaintext and
// still read, so an upgrade migrates on the next write.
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

// ReadSecret reads a file written by WriteSecret, or a legacy plaintext
// file from before protection existed.
func ReadSecret(path string) ([]byte, error) {
	data, err := os.ReadFile(path)
	if err != nil {
		return nil, err
	}
	if !bytes.HasPrefix(data, secretMagic) {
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
