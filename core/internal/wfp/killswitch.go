package wfp

import (
	"errors"
	"fmt"
	"strings"
)

// BUILD 2055 (WS3, P-1) — the kill switch: STATIC WFP rules
// that keep traffic from leaving on the real interface when the
// tunnel is unexpectedly down (scan finding W-H1: with no kill
// switch, a dead tunnel leaks via the real IP).
//
// The semantics are Android Ember's (src2 CoreService.kt): when
// the core dies unexpectedly the path stays BLOCKED — traffic
// blackholes instead of leaking — and only a clean user stop
// releases it. On Windows the equivalent hold is a set of WFP
// filters in a STATIC session under Ember's own provider
// and sublayer (killswitch_windows.go): they survive the engine
// process dying AND the helper dying, and are removed by an
// explicit DisarmKillSwitch (the clean stop / setting off) or
// by a reboot, which stops BFE and clears static objects.
// BUILD 2059 Phase 4 (D-01, REBOOT-CLEARS) changed them from
// PERSISTENT (which survived reboots and stranded the owner's
// WiFi until the app opened) to STATIC. A crash without a
// reboot still leaves the path blocked until the app opens —
// static objects survive a crash exactly like persistent ones
// did; see killswitch_windows.go for why a dynamic session
// (true crash-leaks) is not implementable with the one-shot
// helper.
//
// This file is the platform-neutral half: the ruleset
// composition (which rules, in which order, with which
// conditions) and its validation, unit-testable on any OS. The
// Windows half only translates a []KillSwitchRule into FWPM
// calls, in wfp_windows.go's existing struct/FFI idiom.

// KillSwitchNamePrefix names every kill-switch object (provider
// display name aside, the sublayer and every filter carry it).
// Disarm and State identify Ember's kill-switch rules by the
// provider key first and this prefix second — never by weight
// or layer alone — so the Mozilla TUN containment filters (a
// DYNAMIC session under a random sublayer key, see Start) and
// anyone else's filters are never touched.
const KillSwitchNamePrefix = "Ralysnd Ember Kill Switch"

// KillSwitchRules is what ArmKillSwitch enforces on the ALE
// connect AND recv/accept layers (IPv4 and IPv6):
//   - any program may connect on the tunnel Interface;
//   - the listed Programs may connect on any interface (the
//     engine core and this service, so the tunnel can
//     re-establish and be managed while the switch is armed);
//   - loopback may connect;
//   - everything else is blocked, outbound and inbound.
//
// REPAIR 2091 (Medium 10): the recv/accept layers were
// missing, so inbound connections on the physical interface
// were never filtered, and flows established inbound before
// the arm were never reauthorized. Adding the same ruleset
// there blocks new inbound and, because a policy change at
// the layer a flow was authorized on triggers ALE
// reauthorization of its next packet (Microsoft, "ALE
// Reauthorization"), cuts established inbound flows that no
// permit covers — exactly as the connect layers already did
// for established outbound flows. The flow-established layer
// cannot do this: a filter there must not return Block or
// Permit (Microsoft, "ALE Layers"), so reauthorization at
// the two auth layers is the mechanism, and it is lazy by
// design: an established flow is cut on its next packet, not
// at the arm instant. Packets already queued below ALE are
// outside any user-mode filter's reach.
type KillSwitchRules struct {
	// Pending arms the connect-window guard BEFORE the tunnel
	// adapter exists: program permits + loopback + block-all,
	// with NO interface permit (Interface must be 0). Traffic
	// may leave only from the engine programs themselves while
	// the connect runs; the full arm at Connected replaces it
	// with the interface permit. Without it the whole connect
	// window — the seconds before the adapter appears — was
	// unprotected.
	Pending bool
	// Interface is the tunnel adapter's interface index.
	Interface uint32
	// InterfaceLUID is the adapter's LUID: the permit matches it, not
	// the index, so a physical adapter that later reuses the index is
	// never permitted. Arm resolves it from Interface when unset.
	InterfaceLUID uint64
	// Programs are executable paths allowed physical egress.
	Programs []string
}

// KillSwitch validation failures are NAMED sentinel errors, so
// a caller (the ember-service killswitch.arm verb) can return
// them verbatim and a test can tell them apart from a WFP
// failure with errors.Is.
var (
	ErrKillSwitchNoInterface = errors.New("killswitch: interfaceIndex must be the tunnel adapter's non-zero interface index")
	ErrKillSwitchNoPrograms  = errors.New("killswitch: programs must name at least one executable allowed physical egress")
	// ErrKillSwitchPendingInterface: a pending (connect-window)
	// arm names no interface — the adapter does not exist yet,
	// and permitting a guessed index could permit the NIC.
	ErrKillSwitchPendingInterface = errors.New("killswitch: a pending arm must not name an interface")
)

// ValidateKillSwitchRules reports the named validation error
// for an unusable ruleset, or nil.
func ValidateKillSwitchRules(r KillSwitchRules) error {
	if r.Pending {
		if r.Interface != 0 {
			return ErrKillSwitchPendingInterface
		}
	} else if r.Interface == 0 {
		return ErrKillSwitchNoInterface
	}
	if len(r.Programs) == 0 {
		return ErrKillSwitchNoPrograms
	}
	for _, p := range r.Programs {
		if strings.TrimSpace(p) == "" {
			return ErrKillSwitchNoPrograms
		}
	}
	return nil
}

// KillSwitchAction is a rule's verdict.
type KillSwitchAction int

const (
	KillSwitchPermit KillSwitchAction = iota
	KillSwitchBlock
)

// KillSwitchConditionKind is the single condition a rule
// matches on (the block-all rule matches on none).
type KillSwitchConditionKind int

const (
	KillSwitchConditionNone KillSwitchConditionKind = iota
	KillSwitchConditionProgram
	KillSwitchConditionLoopback
	KillSwitchConditionInterface
)

// KillSwitchRule is one composed filter, before translation to
// FWPM types. Every rule applies to all four ALE auth layers
// (connect and recv/accept, V4 and V6) — the Windows half adds
// it once per layer.
type KillSwitchRule struct {
	Name      string
	Weight    uint8
	Action    KillSwitchAction
	Condition KillSwitchConditionKind
	// Program is the executable path for a
	// KillSwitchConditionProgram rule.
	Program string
	// Interface is the interface index for a
	// KillSwitchConditionInterface rule.
	Interface uint32
	// InterfaceLUID is the adapter LUID for a
	// KillSwitchConditionInterface rule.
	InterfaceLUID uint64
}

// The kill-switch weights in its sublayer: the highest matching
// filter decides. Programs outrank the tunnel interface (an
// engine process must keep its physical egress even for the
// sockets it binds before the tunnel exists), loopback and the
// interface follow, and the block-all sits at the bottom.
const (
	ksWeightPrograms  = 15
	ksWeightLoopback  = 14
	ksWeightInterface = 13
	ksWeightBlockAll  = 1
)

// KillSwitchRuleSet composes the ruleset for r in evaluation
// order (highest weight first). It assumes r is valid
// (ValidateKillSwitchRules); ArmKillSwitch validates first.
func KillSwitchRuleSet(r KillSwitchRules) []KillSwitchRule {
	rules := make([]KillSwitchRule, 0, len(r.Programs)+3)
	for _, program := range r.Programs {
		rules = append(rules, KillSwitchRule{
			Name:      fmt.Sprintf("%s: permit program %s", KillSwitchNamePrefix, program),
			Weight:    ksWeightPrograms,
			Action:    KillSwitchPermit,
			Condition: KillSwitchConditionProgram,
			Program:   program,
		})
	}
	rules = append(rules, KillSwitchRule{
		Name:      KillSwitchNamePrefix + ": permit loopback",
		Weight:    ksWeightLoopback,
		Action:    KillSwitchPermit,
		Condition: KillSwitchConditionLoopback,
	})
	if !r.Pending {
		rules = append(rules, KillSwitchRule{
			Name:          killSwitchInterfacePermitName,
			Weight:        ksWeightInterface,
			Action:        KillSwitchPermit,
			Condition:     KillSwitchConditionInterface,
			Interface:     r.Interface,
			InterfaceLUID: r.InterfaceLUID,
		})
	}
	rules = append(rules, KillSwitchRule{
		Name:      killSwitchBlockAllName,
		Weight:    ksWeightBlockAll,
		Action:    KillSwitchBlock,
		Condition: KillSwitchConditionNone,
	})
	return rules
}

// The two filter names that decide whether the switch is
// ARMED (see killSwitchStatusFromObservations). Filter names encode
// roles — these are the exact names KillSwitchRuleSet composes
// above, named once here so the composition and the state read
// can never drift apart.
const (
	killSwitchBlockAllName        = KillSwitchNamePrefix + ": block all other outbound"
	killSwitchInterfacePermitName = KillSwitchNamePrefix + ": permit tunnel interface"
)

// KillSwitchLayer is one ALE auth layer the ruleset sits on.
type KillSwitchLayer int

const (
	KillSwitchLayerUnknown KillSwitchLayer = iota
	KillSwitchLayerConnectV4
	KillSwitchLayerConnectV6
	KillSwitchLayerRecvAcceptV4
	KillSwitchLayerRecvAcceptV6
)

// killSwitchLayers is every layer a complete guard covers.
var killSwitchLayers = []KillSwitchLayer{
	KillSwitchLayerConnectV4, KillSwitchLayerConnectV6,
	KillSwitchLayerRecvAcceptV4, KillSwitchLayerRecvAcceptV6,
}

// The FWP action values (fwptypes.h, without the terminating
// flag), as read back from an enumerated filter.
const (
	ksActionBlock  = 0x1
	ksActionPermit = 0x2
)

// killSwitchObservation is one kill-switch filter actually present in
// the engine: its name, which ALE layer it sits on, its action
// and weight, and (for the interface permit) the LUID it
// permits, (for a program permit) the program it permits.
type killSwitchObservation struct {
	Name          string
	Layer         KillSwitchLayer
	Action        uint32
	Weight        uint8
	InterfaceLUID uint64
	Program       string
}

// killSwitchStatusFromObservations composes the reported status from
// the filters ACTUALLY present. Armed requires the COMPLETE guard on
// ALL FOUR layers (connect and recv/accept, v4 and v6):
// block-all, loopback permit, at least one program permit, and
// the interface permit for the same non-zero LUID, each with
// its composed action and weight. A ruleset present only
// outbound (inbound leaking), only on IPv4, or with a permit
// flipped to a block (or the reverse) reports Armed:false —
// never a partial "armed".
func killSwitchStatusFromObservations(obs []killSwitchObservation) KillSwitchStatus {
	type layer struct{ block, loopback, program, iface bool }
	layers := map[KillSwitchLayer]*layer{}
	for _, l := range killSwitchLayers {
		layers[l] = &layer{}
	}
	var luid uint64
	luidMismatch := false
	for _, o := range obs {
		l, known := layers[o.Layer]
		if !known {
			continue
		}
		switch {
		case o.Name == killSwitchBlockAllName:
			l.block = o.Action == ksActionBlock && o.Weight == ksWeightBlockAll
		case o.Name == killSwitchInterfacePermitName:
			l.iface = o.Action == ksActionPermit && o.Weight == ksWeightInterface
			if o.InterfaceLUID == 0 {
				luidMismatch = true
			} else if luid == 0 {
				luid = o.InterfaceLUID
			} else if luid != o.InterfaceLUID {
				luidMismatch = true
			}
		case o.Name == KillSwitchNamePrefix+": permit loopback":
			l.loopback = o.Action == ksActionPermit && o.Weight == ksWeightLoopback
		case strings.HasPrefix(o.Name, KillSwitchNamePrefix+": permit program "):
			if o.Action == ksActionPermit && o.Weight == ksWeightPrograms && o.Program != "" {
				l.program = true
			}
		}
	}
	complete := func(l *layer) bool { return l.block && l.loopback && l.program && l.iface }
	// Pending is the complete connect-window guard: everything
	// but the interface permit, on every layer, and no
	// interface permit at all (a stray one makes it neither
	// shape — reported not armed, not pending).
	pending := func(l *layer) bool { return l.block && l.loopback && l.program && !l.iface }
	st := KillSwitchStatus{Present: len(obs) > 0, InterfaceLUID: luid}
	st.Armed = !luidMismatch && luid != 0
	st.Pending = true
	for _, l := range killSwitchLayers {
		st.Armed = st.Armed && complete(layers[l])
		st.Pending = st.Pending && pending(layers[l])
	}
	return st
}

// killSwitchReadbackOK reports whether the filters present are
// EXACTLY the ruleset r asked for (REPAIR 2091, Low: the
// read-back was name-only and never verified the programs):
// the status shape for r (armed, or pending), the interface
// LUID, and on every layer precisely r's program permits —
// no missing engine program (the tunnel could not
// re-establish) and no extra permitted program (a hole).
func killSwitchReadbackOK(obs []killSwitchObservation, r KillSwitchRules) bool {
	st := killSwitchStatusFromObservations(obs)
	if r.Pending {
		if !st.Pending || st.Armed {
			return false
		}
	} else if !st.Armed || st.InterfaceLUID != r.InterfaceLUID {
		return false
	}
	want := map[string]bool{}
	for _, program := range r.Programs {
		want[program] = true
	}
	for _, layer := range killSwitchLayers {
		got := map[string]bool{}
		for _, o := range obs {
			if o.Layer == layer && strings.HasPrefix(o.Name, KillSwitchNamePrefix+": permit program ") {
				if o.Action != ksActionPermit || o.Weight != ksWeightPrograms || !want[o.Program] {
					return false
				}
				got[o.Program] = true
			}
		}
		if len(got) != len(want) {
			return false
		}
	}
	return true
}

// KillSwitchStatus is what KillSwitchState reports, read back
// from the filters actually present in the filtering engine —
// never from a remembered flag: after a service restart,
// static rules installed by a previous life of the service
// must still report Armed (they survive a restart; only a
// reboot clears them — D-01), so the shell can reconcile. Armed
// means the COMPLETE guard is present (killSwitchStatusFromObservations):
// the block-all filter AND the tunnel-interface permit; a
// partial ruleset reports Armed:false.
type KillSwitchStatus struct {
	Armed bool
	// Pending: the complete connect-window guard is present
	// (block-all + loopback + program permits on both layers,
	// no interface permit yet). It protects like Armed; it is
	// reported apart so the shell knows the full arm is still
	// owed at Connected, and boot reconcile releases either.
	Pending bool
	// Present: any kill-switch filter exists, complete or not.
	Present        bool
	InterfaceIndex uint32
	InterfaceLUID  uint64
}
