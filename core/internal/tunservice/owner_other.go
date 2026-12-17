//go:build !windows && !linux

package tunservice

import (
	"errors"
	"net/netip"
)

// ownerIdentity finds no program here (macOS): no program skips the
// VPN, and no refused UDP names one.
func ownerIdentity(bool, netip.AddrPort) (programOwner, error) {
	return programOwner{}, errors.ErrUnsupported
}
