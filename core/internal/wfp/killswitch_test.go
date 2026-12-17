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

// REPAIR 2091 (Medium 10 + Low read-back): the whole guard on
// ALL FOUR layers (connect and recv/accept, v4 and v6), with
// the composed actions and weights, is what reads armed.
func killSwitchObs(luid uint64, programs ...string) []killSwitchObservation {
	if len(programs) == 0 {
		programs = []string{`C:\a.exe`}
	}
	var obs []killSwitchObservation
	for _, layer := range killSwitchLayers {
		for _, program := range programs {
			obs = append(obs, killSwitchObservation{
				Name: KillSwitchNamePrefix + ": permit program " + program,
				Layer: layer, Action: ksActionPermit, Weight: ksWeightPrograms, Program: program,
			})
		}
		obs = append(obs,
			killSwitchObservation{Name: KillSwitchNamePrefix + ": permit loopback", Layer: layer, Action: ksActionPermit, Weight: ksWeightLoopback},
			killSwitchObservation{Name: killSwitchInterfacePermitName, Layer: layer, Action: ksActionPermit, Weight: ksWeightInterface, InterfaceLUID: luid},
			killSwitchObservation{Name: killSwitchBlockAllName, Layer: layer, Action: ksActionBlock, Weight: ksWeightBlockAll},
		)
	}
	return obs
}

func TestKillSwitchStatusRequiresTheWholeGuardOnBothLayers(t *testing.T) {
	full := killSwitchObs(99)
	without := func(obs []killSwitchObservation, drop func(killSwitchObservation) bool) []killSwitchObservation {
		var out []killSwitchObservation
		for _, o := range obs {
			if !drop(o) {
				out = append(out, o)
			}
		}
		return out
	}
	flipped := killSwitchObs(99)
	for i := range flipped {
		if flipped[i].Name == killSwitchBlockAllName {
			flipped[i].Action = ksActionPermit
		}
	}
	for _, tc := range []struct {
		name      string
		obs       []killSwitchObservation
		wantArmed bool
	}{
		{"nothing present", nil, false},
		{"the full ruleset on all four layers", full, true},
		{"outbound only, inbound leaking", without(full, func(o killSwitchObservation) bool {
			return o.Layer == KillSwitchLayerRecvAcceptV4 || o.Layer == KillSwitchLayerRecvAcceptV6
		}), false},
		{"IPv4 only, IPv6 would leak", without(full, func(o killSwitchObservation) bool {
			return o.Layer == KillSwitchLayerConnectV6 || o.Layer == KillSwitchLayerRecvAcceptV6
		}), false},
		{"block-all deleted on recv v6", without(full, func(o killSwitchObservation) bool {
			return o.Layer == KillSwitchLayerRecvAcceptV6 && o.Name == killSwitchBlockAllName
		}), false},
		{"interface permit without LUID (old index shape)", killSwitchObs(0), false},
		{"block-all flipped to permit", flipped, false},
	} {
		st := killSwitchStatusFromObservations(tc.obs)
		if st.Armed != tc.wantArmed {
			t.Errorf("%s: got %+v, want armed=%v", tc.name, st, tc.wantArmed)
		}
	}
	if st := killSwitchStatusFromObservations(full); st.InterfaceLUID != 99 {
		t.Errorf("full ruleset LUID = %d, want 99", st.InterfaceLUID)
	}
	// Layers permitting different adapters never read armed.
	mixed := killSwitchObs(99)
	for i := range mixed {
		if mixed[i].Layer == KillSwitchLayerRecvAcceptV6 && mixed[i].Name == killSwitchInterfacePermitName {
			mixed[i].InterfaceLUID = 100
		}
	}
	if st := killSwitchStatusFromObservations(mixed); st.Armed {
		t.Errorf("layers permit different adapters: got %+v, want not armed", st)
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
	var obs []killSwitchObservation
	for _, o := range killSwitchObs(0) {
		if o.Name != killSwitchInterfacePermitName {
			obs = append(obs, o)
		}
	}
	st := killSwitchStatusFromObservations(obs)
	if !st.Pending || st.Armed {
		t.Errorf("pending observations: got %+v, want pending and not armed", st)
	}
	// Connect layers only is neither shape (inbound unguarded).
	var connectOnly []killSwitchObservation
	for _, o := range obs {
		if o.Layer == KillSwitchLayerConnectV4 || o.Layer == KillSwitchLayerConnectV6 {
			connectOnly = append(connectOnly, o)
		}
	}
	st = killSwitchStatusFromObservations(connectOnly)
	if st.Pending || st.Armed {
		t.Errorf("connect-only pending: got %+v, want neither", st)
	}
}
