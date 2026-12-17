package wfp

import (
	"errors"
	"strings"
	"testing"
)

// BUILD 2055 (WS3, P-1) — the ruleset composition is pure, so
// it is proven here on any OS: which rules, in which order,
// with which conditions. The Windows translation is exercised
// by the tier-(b) real-service leg, not by these tests.

func TestKillSwitchRuleSetComposition(t *testing.T) {
	rules := KillSwitchRuleSet(KillSwitchRules{
		Interface: 7,
		Programs:  []string{`C:\ember\core\firefox-vpn-core.exe`, `C:\ember\core\ember-service.exe`},
	})
	if len(rules) != 5 {
		t.Fatalf("ruleset has %d rules, want 5 (2 programs + loopback + interface + block)", len(rules))
	}
	// Programs first, in the order given, on the program condition.
	// No hard permits: a lower sublayer (the user's firewall) may
	// still block them.
	for i, want := range []string{`C:\ember\core\firefox-vpn-core.exe`, `C:\ember\core\ember-service.exe`} {
		r := rules[i]
		if r.Action != KillSwitchPermit || r.Condition != KillSwitchConditionProgram || r.Program != want {
			t.Errorf("rule %d = %+v, want a program permit for %s", i, r, want)
		}
	}
	if r := rules[2]; r.Action != KillSwitchPermit || r.Condition != KillSwitchConditionLoopback {
		t.Errorf("rule 2 = %+v, want the loopback permit", r)
	}
	if r := rules[3]; r.Action != KillSwitchPermit || r.Condition != KillSwitchConditionInterface || r.Interface != 7 {
		t.Errorf("rule 3 = %+v, want the interface permit for index 7", r)
	}
	if r := rules[4]; r.Action != KillSwitchBlock || r.Condition != KillSwitchConditionNone {
		t.Errorf("rule 4 = %+v, want the unconditional block", r)
	}
	// Weights never ascend (program permits share the top
	// weight by design — same class, same verdict), and the
	// classes strictly descend: a program permit outranks the
	// loopback and interface permits, which outrank the block.
	for i := 1; i < len(rules); i++ {
		if rules[i-1].Weight < rules[i].Weight {
			t.Errorf("weights ascend at %d: %d then %d", i, rules[i-1].Weight, rules[i].Weight)
		}
	}
	if !(rules[0].Weight > rules[3].Weight && rules[3].Weight > rules[4].Weight) {
		t.Errorf("class weights do not descend: program %d, interface %d, block %d",
			rules[0].Weight, rules[3].Weight, rules[4].Weight)
	}
	// Every rule carries the kill-switch name prefix: the
	// second identity marker Disarm/State check.
	for _, r := range rules {
		if !strings.HasPrefix(r.Name, KillSwitchNamePrefix) {
			t.Errorf("rule name %q lacks the kill-switch prefix", r.Name)
		}
	}
}

func TestKillSwitchStatusRequiresTheWholeGuardOnBothLayers(t *testing.T) {
	program := KillSwitchNamePrefix + ": permit program " + `C:\a.exe`
	loopback := KillSwitchNamePrefix + ": permit loopback"
	layer := func(v6 bool, luid uint64) []killSwitchObservation {
		return []killSwitchObservation{
			{Name: program, V6: v6},
			{Name: loopback, V6: v6},
			{Name: killSwitchInterfacePermitName, V6: v6, InterfaceLUID: luid},
			{Name: killSwitchBlockAllName, V6: v6},
		}
	}
	full := append(layer(false, 99), layer(true, 99)...)
	for _, tc := range []struct {
		name      string
		obs       []killSwitchObservation
		wantArmed bool
	}{
		{"nothing present", nil, false},
		{"the full ruleset both layers", full, true},
		{"IPv4 only, IPv6 would leak", layer(false, 99), false},
		{"IPv6 only", layer(true, 99), false},
		{"block-all deleted on v6", append(layer(false, 99), layer(true, 99)[:3]...), false},
		{"interface permit without LUID (old index shape)", append(layer(false, 0), layer(true, 0)...), false},
		{"layers permit different adapters", append(layer(false, 99), layer(true, 100)...), false},
	} {
		st := killSwitchStatusFromObservations(tc.obs)
		if st.Armed != tc.wantArmed {
			t.Errorf("%s: got %+v, want armed=%v", tc.name, st, tc.wantArmed)
		}
	}
	if st := killSwitchStatusFromObservations(full); st.InterfaceLUID != 99 {
		t.Errorf("full ruleset LUID = %d, want 99", st.InterfaceLUID)
	}
}

func TestKillSwitchValidationIsNamed(t *testing.T) {
	if err := ValidateKillSwitchRules(KillSwitchRules{Programs: []string{"a.exe"}}); !errors.Is(err, ErrKillSwitchNoInterface) {
		t.Errorf("zero interface: err = %v, want ErrKillSwitchNoInterface", err)
	}
	if err := ValidateKillSwitchRules(KillSwitchRules{Interface: 3}); !errors.Is(err, ErrKillSwitchNoPrograms) {
		t.Errorf("no programs: err = %v, want ErrKillSwitchNoPrograms", err)
	}
	if err := ValidateKillSwitchRules(KillSwitchRules{Interface: 3, Programs: []string{"  "}}); !errors.Is(err, ErrKillSwitchNoPrograms) {
		t.Errorf("blank program: err = %v, want ErrKillSwitchNoPrograms", err)
	}
	if err := ValidateKillSwitchRules(KillSwitchRules{Interface: 3, Programs: []string{"a.exe"}}); err != nil {
		t.Errorf("valid ruleset: err = %v, want nil", err)
	}
	// The two named errors must be distinguishable from each
	// other — the service returns them verbatim and the shell
	// (and tests) tell a bad index from a bad program list.
	if errors.Is(ErrKillSwitchNoInterface, ErrKillSwitchNoPrograms) || errors.Is(ErrKillSwitchNoPrograms, ErrKillSwitchNoInterface) {
		t.Error("the named validation errors are not distinguishable")
	}
}

// The connect-window (pending) guard: programs + loopback +
// block-all, NO interface permit, and its status reads pending —
// neither armed nor partial.
func TestKillSwitchPendingRulesetAndStatus(t *testing.T) {
	rules := KillSwitchRuleSet(KillSwitchRules{
		Pending:  true,
		Programs: []string{`C:\ember\xray.exe`},
	})
	if len(rules) != 3 {
		t.Fatalf("pending ruleset has %d rules, want 3 (program + loopback + block)", len(rules))
	}
	for _, r := range rules {
		if r.Condition == KillSwitchConditionInterface {
			t.Fatalf("pending ruleset permits an interface: %+v", r)
		}
	}
	if err := ValidateKillSwitchRules(KillSwitchRules{Pending: true, Programs: []string{"a.exe"}}); err != nil {
		t.Errorf("valid pending ruleset: err = %v, want nil", err)
	}
	if err := ValidateKillSwitchRules(KillSwitchRules{Pending: true, Interface: 3, Programs: []string{"a.exe"}}); !errors.Is(err, ErrKillSwitchPendingInterface) {
		t.Errorf("pending with interface: err = %v, want ErrKillSwitchPendingInterface", err)
	}
	program := KillSwitchNamePrefix + ": permit program " + `C:\a.exe`
	loopback := KillSwitchNamePrefix + ": permit loopback"
	obs := []killSwitchObservation{
		{Name: program}, {Name: loopback}, {Name: killSwitchBlockAllName},
		{Name: program, V6: true}, {Name: loopback, V6: true}, {Name: killSwitchBlockAllName, V6: true},
	}
	st := killSwitchStatusFromObservations(obs)
	if !st.Pending || st.Armed {
		t.Errorf("pending observations: got %+v, want pending and not armed", st)
	}
	// One layer only is neither shape.
	st = killSwitchStatusFromObservations(obs[:3])
	if st.Pending || st.Armed {
		t.Errorf("IPv4-only pending: got %+v, want neither", st)
	}
}
