package wfp

import (
	"net/netip"
	"testing"
)

// REPAIR 2091 (Medium 12): the known-DoH lists parse, are
// family-correct, and have no duplicates; IPv6 resolvers are
// present (the old block was IPv4-only).
func TestDoHLists(t *testing.T) {
	seen := map[string]bool{}
	for _, s := range dohResolverIPv4 {
		addr, err := netip.ParseAddr(s)
		if err != nil || !addr.Is4() {
			t.Errorf("v4 DoH entry %q does not parse as IPv4: %v", s, err)
		}
		if seen[s] {
			t.Errorf("duplicate DoH entry %q", s)
		}
		seen[s] = true
	}
	for _, s := range dohResolverIPv6 {
		addr, err := netip.ParseAddr(s)
		if err != nil || !addr.Is6() || addr.Is4In6() {
			t.Errorf("v6 DoH entry %q does not parse as IPv6: %v", s, err)
		}
		if seen[s] {
			t.Errorf("duplicate DoH entry %q", s)
		}
		seen[s] = true
	}
	for _, want := range []string{"1.1.1.1", "8.8.8.8", "9.9.9.9", "2606:4700:4700::1111", "2001:4860:4860::8888", "2620:fe::fe"} {
		if !seen[want] {
			t.Errorf("known DoH resolver %s missing from the block lists", want)
		}
	}
}

// REPAIR 2091 (Low): kill-switch read-back verifies the exact
// program set on every layer — a missing engine program or an
// extra permitted program fails the arm.
func TestKillSwitchReadbackPrograms(t *testing.T) {
	programs := []string{`C:\Ember\firefox-vpn-core.exe`, `C:\Ember\ember-tun-bridge.exe`}
	r := KillSwitchRules{InterfaceLUID: 42, Programs: programs}
	if !killSwitchReadbackOK(killSwitchObs(42, programs...), r) {
		t.Fatal("exact read-back refused")
	}
	if killSwitchReadbackOK(killSwitchObs(42, programs[0]), r) {
		t.Fatal("missing engine program accepted")
	}
	extra := append(append([]string{}, programs...), `C:\Users\x\evil.exe`)
	if killSwitchReadbackOK(killSwitchObs(42, extra...), r) {
		t.Fatal("extra permitted program accepted")
	}
	if killSwitchReadbackOK(killSwitchObs(43, programs...), r) {
		t.Fatal("wrong interface LUID accepted")
	}
	// A program permit flipped to block on one layer fails.
	obs := killSwitchObs(42, programs...)
	for i := range obs {
		if obs[i].Program != "" && obs[i].Layer == KillSwitchLayerRecvAcceptV6 {
			obs[i].Action = ksActionBlock
			break
		}
	}
	if killSwitchReadbackOK(obs, r) {
		t.Fatal("flipped program permit accepted")
	}
	// Pending shape reads back only for a pending request.
	pending := KillSwitchRules{Pending: true, Programs: programs}
	var pendingObs []killSwitchObservation
	for _, o := range killSwitchObs(0, programs...) {
		if o.Name != killSwitchInterfacePermitName {
			pendingObs = append(pendingObs, o)
		}
	}
	if !killSwitchReadbackOK(pendingObs, pending) {
		t.Fatal("pending read-back refused")
	}
	if killSwitchReadbackOK(killSwitchObs(42, programs...), pending) {
		t.Fatal("armed shape accepted for a pending request")
	}
}
