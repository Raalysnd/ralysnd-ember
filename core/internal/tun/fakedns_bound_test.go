package tun

import (
	"fmt"
	"net/netip"
	"testing"

	"golang.org/x/net/dns/dnsmessage"
)

// AUDIT 2094 (M6): the remembered-name set is bounded. A
// unique-name flood evicts least-recently-used names instead
// of growing for the session; a name refreshed by a re-query
// or a connection lookup survives the flood.
func TestFakeDNSBoundsRememberedNames(t *testing.T) {
	f := wholeRange()
	f.maxEntries = 8
	addrs := map[string]netip.Addr{}
	for i := 0; i < 8; i++ {
		name := fmt.Sprintf("n%d.test.", i)
		_, a := answers(t, f, name, dnsmessage.TypeA)
		addrs[name] = a[0]
	}
	// Refresh n0 by re-query and n1 by connection lookup:
	// both move ahead of n2 in the LRU.
	answers(t, f, "n0.test.", dnsmessage.TypeA)
	if _, ok := f.Name(addrs["n1.test."]); !ok {
		t.Fatal("n1.test forgotten before the flood")
	}
	// Two new names evict the two least recently used (n2,
	// n3); the refreshed n0 and n1 survive.
	answers(t, f, "n8.test.", dnsmessage.TypeA)
	answers(t, f, "n9.test.", dnsmessage.TypeA)
	for _, kept := range []string{"n0.test.", "n1.test."} {
		if _, ok := f.Name(addrs[kept]); !ok {
			t.Fatalf("refreshed name %s was evicted", kept)
		}
	}
	if _, ok := f.Name(addrs["n2.test."]); ok {
		t.Fatal("least recently used name survived eviction")
	}
	for i := 10; i < 64; i++ {
		answers(t, f, fmt.Sprintf("n%d.test.", i), dnsmessage.TypeA)
	}
	if len(f.byName) > 8 || len(f.byAddr) > 8 || f.lru.Len() > 8 {
		t.Fatalf("remembered set unbounded: byName=%d byAddr=%d lru=%d",
			len(f.byName), len(f.byAddr), f.lru.Len())
	}
	if _, ok := f.Name(addrs["n2.test."]); ok {
		t.Fatal("least recently used name survived the flood")
	}
	// The newest names still resolve to their names.
	_, last := answers(t, f, "n63.test.", dnsmessage.TypeA)
	if name, ok := f.Name(last[0]); !ok || name != "n63.test" {
		t.Fatalf("newest name = %q %v", name, ok)
	}
	// An evicted name re-resolves to a working fake address.
	_, again := answers(t, f, "n2.test.", dnsmessage.TypeA)
	if name, ok := f.Name(again[0]); !ok || name != "n2.test" {
		t.Fatalf("re-resolved evicted name = %q %v", name, ok)
	}
}
