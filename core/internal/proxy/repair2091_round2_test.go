package proxy

import (
	"errors"
	"net"
	"testing"

	"github.com/armanlife/firefox-vpn-client/core/internal/routing"
)

// REPAIR 2091 round 2 (Low): CGNAT shared space (100.64/10)
// and the broadcast address are local destinations a
// deny-local (unauthenticated) client must not reach, in
// literal, IPv4-mapped, and resolved form.
func TestDenyLocalCGNATAndBroadcast(t *testing.T) {
	var opened []string
	next := openerFunc(func(host string) (net.Conn, error) {
		opened = append(opened, host)
		client, _ := net.Pipe()
		return client, nil
	})
	deny := DenyLocalOpener(next)
	for _, host := range []string{
		"100.64.0.1:80", "100.100.1.1:80", "100.127.255.254:80",
		"255.255.255.255:80",
		"[::ffff:100.64.0.1]:80", "[::ffff:255.255.255.255]:80",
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
	// Just outside 100.64/10 is ordinary internet space.
	for _, host := range []string{"100.63.255.255:443", "100.128.0.1:443", "203.0.113.7:443"} {
		conn, err := deny.OpenTunnel(host)
		if err != nil {
			t.Errorf("OpenTunnel(%s) denied, want allowed: %v", host, err)
			continue
		}
		conn.Close()
	}
	if len(opened) != 3 {
		t.Fatalf("public targets opened = %v, want 3", opened)
	}
}

func TestLocalAddressCGNATAndBroadcast(t *testing.T) {
	for host, want := range map[string]bool{
		"100.64.0.0":        true,
		"100.127.255.255":   true,
		"100.63.255.255":    false,
		"100.128.0.0":       false,
		"255.255.255.255":   true,
		"255.255.255.254":   false,
		"::ffff:100.64.0.1": true,
		"8.8.8.8":           false,
		"example.com":       false,
	} {
		if got := LocalAddress(host); got != want {
			t.Errorf("LocalAddress(%s) = %v, want %v", host, got, want)
		}
	}
	routed := &RoutedOpener{}
	if got := routed.decideFor("100.64.0.1", true); got != routing.Block {
		t.Fatalf("decideFor CGNAT denyLocal = %v, want block", got)
	}
	if got := routed.decideFor("255.255.255.255", true); got != routing.Block {
		t.Fatalf("decideFor broadcast denyLocal = %v, want block", got)
	}
	// For an authenticated/TUN client CGNAT is local, so it
	// goes directly instead of to Mozilla, which cannot reach it.
	if got := routed.decideFor("100.64.0.1", false); got != routing.Direct {
		t.Fatalf("decideFor CGNAT = %v, want direct", got)
	}
}

// A name that resolves into CGNAT/broadcast/multicast is
// refused at dial time on the resolved address.
func TestRefuseThisMachineCGNATAndBroadcast(t *testing.T) {
	for _, addr := range []string{
		"100.64.0.1:80", "100.127.0.1:443", "255.255.255.255:67",
		"224.0.0.1:5353", "[ff02::fb]:5353", "[::ffff:100.64.0.1]:80",
	} {
		if err := refuseThisMachine("tcp", addr, nil); !errors.Is(err, ErrThisMachine) {
			t.Errorf("refuseThisMachine(%s) = %v, want ErrThisMachine", addr, err)
		}
	}
	for _, addr := range []string{"100.128.0.1:443", "203.0.113.7:443"} {
		if err := refuseThisMachine("tcp", addr, nil); err != nil {
			t.Errorf("refuseThisMachine(%s) = %v, want nil", addr, err)
		}
	}
}
