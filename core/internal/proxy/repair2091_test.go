package proxy

import (
	"net"
	"testing"

	"github.com/armanlife/firefox-vpn-client/core/internal/routing"
)

// REPAIR 2091 (Medium 11): the unauthenticated system-proxy
// listener's opener denies direct LAN/loopback targets, while
// public targets still route.
func TestDenyLocalOpener(t *testing.T) {
	var opened []string
	next := openerFunc(func(host string) (net.Conn, error) {
		opened = append(opened, host)
		client, _ := net.Pipe()
		return client, nil
	})
	deny := DenyLocalOpener(next)
	for _, host := range []string{
		"127.0.0.1:80", "10.0.0.1:80", "192.168.1.1:80", "172.16.0.1:80",
		"169.254.1.1:80", "[::1]:80", "[fe80::1]:80", "[fd00::1]:80",
		"0.0.0.0:80", "[::]:80", "224.0.0.1:80", "localhost:80",
	} {
		conn, err := deny.OpenTunnel(host)
		if err == nil {
			conn.Close()
			t.Errorf("OpenTunnel(%s) allowed, want denied", host)
		}
	}
	if len(opened) != 0 {
		t.Fatalf("denied targets reached the routed opener: %v", opened)
	}
	conn, err := deny.OpenTunnel("203.0.113.7:443")
	if err != nil {
		t.Fatalf("public target denied: %v", err)
	}
	conn.Close()
	if len(opened) != 1 {
		t.Fatalf("public target did not reach the routed opener: %v", opened)
	}
	// UDP to a local target is denied too.
	udp, ok := deny.(interface {
		OpenUDP(string, string) (UDPTunnel, error)
	})
	if !ok {
		t.Fatal("deny-local opener lost the UDP interface")
	}
	if _, err := udp.OpenUDP("192.168.1.1:53", "127.0.0.1"); err == nil {
		t.Fatal("OpenUDP to LAN allowed, want denied")
	}
}

// The deny-local mark must not leak into upstream affinity:
// the routed opener sees the plain client key.
func TestDenyLocalClientKeyStripped(t *testing.T) {
	routed := &RoutedOpener{}
	if got := routed.decideFor("192.168.1.1", true); got != routing.Block {
		t.Fatalf("decideFor LAN denyLocal = %v, want block", got)
	}
	if plain, deny := splitDenyLocal("203.0.113.9\x00deny-local"); plain != "203.0.113.9" || !deny {
		t.Fatalf("splitDenyLocal = %q,%v", plain, deny)
	}
	if plain, deny := splitDenyLocal("203.0.113.9"); plain != "203.0.113.9" || deny {
		t.Fatalf("splitDenyLocal plain = %q,%v", plain, deny)
	}
}

type openerFunc func(string) (net.Conn, error)

func (f openerFunc) OpenTunnel(host string) (net.Conn, error) { return f(host) }
