package config

import "testing"

// Build 2264 (scan M16): dns.fallback_to_system defaults
// off on Android (system resolver = the physical
// network's, plaintext) and keeps its historical true
// on desktop. An explicit stored value still wins via
// Load's Default pre-fill + decode.
func TestDefaultFallbackToSystem2264(t *testing.T) {
	if defaultFallbackToSystem("android") {
		t.Fatal("android must default fallback_to_system off")
	}
	for _, goos := range []string{"windows", "linux", "darwin"} {
		if !defaultFallbackToSystem(goos) {
			t.Fatalf("%s must keep the historical default true", goos)
		}
	}
}
