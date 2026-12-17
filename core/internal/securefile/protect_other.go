//go:build !windows

package securefile

// POSIX permissions (0600/0700) are the protection here.
func restrictACL(string, bool) error { return nil }

func platformProtect(data []byte) ([]byte, bool, error) { return data, false, nil }

func platformUnprotect(data []byte) ([]byte, bool, error) { return data, false, nil }
