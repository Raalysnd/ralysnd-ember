// Package securefile writes files that hold secrets or personal data.
package securefile

import (
	"errors"
	"io/fs"
	"os"
	"path/filepath"
	"runtime"
	"strings"
	"time"
)

// WritePrivate replaces path with data through a temporary file in the same
// directory, readable and writable only by the owner (0600 on POSIX; on
// Windows a protected DACL for the current user, SYSTEM and
// Administrators). The data reaches
// the disk before the rename (and the rename before it returns, on POSIX),
// so a crash or a power cut leaves either the old file or the new one, never
// an empty one. The old file is never deleted first: when Windows refuses
// the rename, the old file stays and an error is returned.
func WritePrivate(path string, data []byte) error {
	dir := filepath.Dir(path)
	tmp, err := os.CreateTemp(dir, filepath.Base(path)+".tmp-*")
	if err != nil {
		return err
	}
	tmpPath := tmp.Name()
	defer os.Remove(tmpPath)

	if err := tmp.Chmod(0600); err != nil {
		_ = tmp.Close()
		return err
	}
	// REPAIR 2091 (Low, WritePrivate ACL window): the protected
	// DACL goes on the EMPTY temporary file, before any secret
	// byte is written. CreateTemp inherits the folder's ACL, so
	// restricting only after the rename (the old shape) left a
	// window where the secret sat in a file every reader of the
	// folder could open. The rename carries this DACL to path.
	if err := restrictACL(tmpPath, false); err != nil {
		_ = tmp.Close()
		return err
	}
	if _, err := tmp.Write(data); err != nil {
		_ = tmp.Close()
		return err
	}
	if err := tmp.Sync(); err != nil {
		_ = tmp.Close()
		return err
	}
	if err := tmp.Close(); err != nil {
		return err
	}

	if err := renameReplacing(tmpPath, path); err != nil {
		return err
	}
	syncDir(dir)
	if err := os.Chmod(path, 0600); err != nil {
		return err
	}
	return restrictACL(path, false)
}

// renameAttempts and renameFirstWait bound the retries of a refused rename.
const (
	renameAttempts  = 6
	renameFirstWait = 20 * time.Millisecond
)

// renameReplacing renames from over to. Windows refuses while another
// program, typically an antivirus or indexer scan of the new file, holds
// either file open; that lasts moments, so the rename is tried again with a
// growing wait (about 0.6 s in all).
func renameReplacing(from, to string) error {
	wait := renameFirstWait
	var err error
	for attempt := 0; attempt < renameAttempts; attempt++ {
		if err = os.Rename(from, to); err == nil {
			return nil
		}
		if runtime.GOOS != "windows" {
			return err
		}
		time.Sleep(wait)
		wait *= 2
	}
	return err
}

// syncDir makes a rename in dir durable on POSIX; Windows has no directory
// sync and needs none for NTFS's journaled renames.
func syncDir(dir string) {
	if runtime.GOOS == "windows" {
		return
	}
	if f, err := os.Open(dir); err == nil {
		_ = f.Sync()
		_ = f.Close()
	}
}

// EnsurePrivateDir creates dir and its parents with owner-only permissions
// (0700 on POSIX; a protected, inheriting DACL on Windows). Every
// folder this call creates is restricted, not only the leaf: a
// created parent left with the inherited ACL would let other
// users list (and, with write on the parent, replace) the private
// leaf. Folders that already existed are not re-ACL'd except the
// leaf itself, which is the data folder this program owns.
func EnsurePrivateDir(dir string) error {
	var created []string
	for d := dir; ; {
		if _, err := os.Stat(d); !errors.Is(err, fs.ErrNotExist) {
			break
		}
		created = append(created, d)
		parent := filepath.Dir(d)
		if parent == d {
			break
		}
		d = parent
	}
	if err := os.MkdirAll(dir, 0o700); err != nil {
		return err
	}
	// Topmost created folder first, so no created folder stays
	// reachable through a still-open parent longer than needed.
	for i := len(created) - 1; i >= 0; i-- {
		if err := os.Chmod(created[i], 0o700); err != nil {
			return err
		}
		if err := restrictACL(created[i], true); err != nil {
			return err
		}
	}
	if err := os.Chmod(dir, 0o700); err != nil {
		return err
	}
	return restrictACL(dir, true)
}

// Restrict tightens an existing private file's permissions in
// place (0600 and the protected DACL on Windows), for a file an
// older build may have left with a looser ACL. It does not
// rewrite the contents.
func Restrict(path string) error {
	if err := os.Chmod(path, 0o600); err != nil {
		return err
	}
	return restrictACL(path, false)
}

// RemoveStale removes the temporary files a write left in dir when the
// program was killed in the middle of it ("<name>.tmp-*" from WritePrivate,
// ".<name>.*.tmp" from the status file), once they are older than a minute,
// so a write in progress is never touched.
func RemoveStale(dir string) {
	entries, err := os.ReadDir(dir)
	if err != nil {
		return
	}
	for _, e := range entries {
		name := e.Name()
		if e.IsDir() || !(strings.Contains(name, ".tmp-") || strings.HasPrefix(name, ".") && strings.HasSuffix(name, ".tmp")) {
			continue
		}
		if info, err := e.Info(); err == nil && time.Since(info.ModTime()) > time.Minute {
			_ = os.Remove(filepath.Join(dir, name))
		}
	}
}
