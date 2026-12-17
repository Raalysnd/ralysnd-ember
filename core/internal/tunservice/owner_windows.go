package tunservice

import (
	"errors"
	"net/netip"

	"github.com/sagernet/sing/common/winiphlpapi"

	"github.com/armanlife/firefox-vpn-client/core/internal/tunapi"
)

// ownerIdentity is the program whose socket has source as its local
// address: its process from Windows' table of sockets, by owner, and
// that process's executable.
func ownerIdentity(udp bool, source netip.AddrPort) (programOwner, error) {
	network := "tcp"
	if udp {
		network = "udp"
	}
	pid, err := winiphlpapi.FindPid(network, source)
	if err != nil {
		return programOwner{}, err
	}
	// The idle process and the kernel have no executable.
	if pid == 0 || pid == 4 {
		return programOwner{}, errors.New("a connection of the system itself")
	}
	path, err := tunapi.ProcessPath(pid)
	if err != nil {
		return programOwner{}, err
	}
	return programOwner{pid: pid, path: path}, nil
}
