package resolver

import (
	"fmt"
	"net/netip"
	"testing"
	"time"
)

// AUDIT 2094 (M6): the answer cache is bounded and expired
// entries are deleted, not retained for the process
// lifetime (the core stays resident across disconnects).
func TestResolverCacheBoundedAndExpiredDeleted(t *testing.T) {
	r := &Resolver{cache: make(map[string]cacheEntry)}
	result := Result{
		Addrs:  []netip.Addr{netip.MustParseAddr("192.0.2.1")},
		Source: "test",
	}
	for i := 0; i < maxCacheEntries*3; i++ {
		r.remember(fmt.Sprintf("host-%d.example", i), result, time.Minute)
	}
	if len(r.cache) > maxCacheEntries {
		t.Fatalf("cache unbounded: %d entries, cap %d",
			len(r.cache), maxCacheEntries)
	}
	// The newest answer is still cached.
	newest := fmt.Sprintf("host-%d.example", maxCacheEntries*3-1)
	if _, ok := r.cached(newest); !ok {
		t.Fatal("newest cache entry missing")
	}
	// An expired entry is deleted on sight.
	r.remember("stale.example", result, -time.Second)
	if _, ok := r.cached("stale.example"); ok {
		t.Fatal("expired entry served from cache")
	}
	if _, ok := r.cache["stale.example"]; ok {
		t.Fatal("expired entry retained after lookup")
	}
	// Expired entries are evicted before live ones at the cap.
	r2 := &Resolver{cache: make(map[string]cacheEntry)}
	for i := 0; i < maxCacheEntries; i++ {
		r2.remember(fmt.Sprintf("old-%d.example", i), result, -time.Second)
	}
	r2.remember("fresh.example", result, time.Minute)
	if len(r2.cache) != 1 {
		t.Fatalf("expired entries not evicted first: %d remain", len(r2.cache))
	}
	if _, ok := r2.cached("fresh.example"); !ok {
		t.Fatal("fresh entry missing after expired sweep")
	}
}
