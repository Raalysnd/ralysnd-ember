package wfp

import (
	"errors"
	"fmt"
	"runtime"
	"strings"
	"unsafe"

	"golang.org/x/sys/windows"
)

// BUILD 2055 (WS3, P-1) — the Windows half of the kill switch
// (killswitch.go has the semantics and the ruleset).
// BUILD 2059 Phase 4 (D-01, owner decision REBOOT-CLEARS): the
// rules live in a STATIC (non-persistent) session under Ember's
// own provider and sublayer, with NO FWPM_*_FLAG_PERSISTENT
// flag on any object. Static WFP objects (Microsoft Learn,
// "Object Management": static objects "live until they are
// deleted, BFE stops, or the system is shutdown") survive the
// creating session closing and the creating process dying —
// so the one-shot helper can arm and exit and the switch still
// blocks while the app runs — but they die when BFE stops,
// which a reboot does: a stale arm can never leave the
// machine's WiFi dead at the next boot (owner complaint P1,
// 2026-12-09). The pre-2059 shape was persistent (survives
// reboot; only an explicit disarm released it), which is
// exactly what stranded the owner.
//
// What D-01 does NOT do (recorded, because the brief's
// shorthand says "crash leaks"): a crash WITHOUT a reboot
// still leaves the machine BLOCKED until the app opens and
// disarms — static objects survive a crash exactly like
// persistent ones did. True crash-leaks would need a DYNAMIC
// session held open by a long-lived process, and the
// kill-switch helper is one-shot per verb (it arms and
// exits): a dynamic session would delete the filters the
// moment the arm verb's session closed, i.e. arm would be a
// no-op. A resident session-holder is what the 2050 design
// retired and the security constraint forbids, so the
// implementable reboot-clears shape is persistent -> static,
// not persistent -> dynamic. The session stays NON-dynamic
// (flags 0) deliberately; see openKillSwitchEngine below.
// Contrast Start's DYNAMIC session (the Mozilla TUN
// containment), whose session IS held open by its long-lived
// owner and whose behaviour is unchanged.

// Ember's kill-switch provider and sublayer keys: fixed
// forever, generated once for this purpose. They are the
// identity DisarmKillSwitch and KillSwitchState use to find
// exactly Ember's rules and no one else's.
var (
	killSwitchProviderKey = windows.GUID{Data1: 0x39d4a7b2, Data2: 0x6c1e, Data3: 0x4f8a, Data4: [8]byte{0x9b, 0x27, 0x51, 0xd0, 0x84, 0x3e, 0xc6, 0x19}}
	killSwitchSublayerKey = windows.GUID{Data1: 0x51be08d4, Data2: 0x93a7, Data3: 0x42c5, Data4: [8]byte{0x8f, 0x6d, 0x2a, 0xb9, 0x70, 0x14, 0xe5, 0x3c}}
)

// ArmKillSwitch installs the kill-switch ruleset, replacing
// any kill-switch rules already present (re-arm is idempotent:
// our own prior rules are removed first, inside the same
// transaction, so a changed interface index or program list
// never leaves a stale generation behind).
func ArmKillSwitch(r KillSwitchRules) error {
	if err := ValidateKillSwitchRules(r); err != nil {
		return err
	}
	if !r.Pending && r.InterfaceLUID == 0 {
		luid, err := interfaceLUID(r.Interface)
		if err != nil {
			return fmt.Errorf("the tunnel adapter's LUID: %w", err)
		}
		r.InterfaceLUID = luid
	}
	engine, err := openKillSwitchEngine()
	if err != nil {
		return err
	}
	defer func() { _ = call(procFwpmEngineClose0, uintptr(engine)) }()
	if err := call(procFwpmTransactionBegin0, uintptr(engine), 0); err != nil {
		return fmt.Errorf("starting a filter transaction: %w", err)
	}
	commit := false
	defer func() {
		if !commit {
			_ = call(procFwpmTransactionAbort0, uintptr(engine))
		}
	}()
	if err := removeKillSwitchLocked(engine); err != nil {
		return err
	}
	if err := ensureKillSwitchProvider(engine); err != nil {
		return err
	}
	if err := addKillSwitchSublayer(engine); err != nil {
		return err
	}
	if err := addKillSwitchFilters(engine, r); err != nil {
		return err
	}
	if err := call(procFwpmTransactionCommit0, uintptr(engine)); err != nil {
		return fmt.Errorf("committing the kill-switch filters: %w", err)
	}
	commit = true
	// Read back: a partial ruleset must not stand as "armed". Remove
	// it and fail, rather than leave a guard with a hole (or a brick).
	// REPAIR 2091 (Low): the read-back verifies the exact
	// program permits, actions, and weights on all four layers
	// (killSwitchReadbackOK), not only that some guard-shaped
	// names exist.
	obs, err := killSwitchObservations()
	if err != nil {
		return fmt.Errorf("reading the kill switch back: %w", err)
	}
	if !killSwitchReadbackOK(obs, r) {
		_ = DisarmKillSwitch()
		return errors.New("killswitch: the installed ruleset does not read back complete; it was removed")
	}
	return nil
}

// DisarmKillSwitch removes exactly Ember's kill-switch rules
// (the filters carrying our provider key, then our sublayer).
// Disarming when nothing is armed is a success no-op.
func DisarmKillSwitch() error {
	engine, err := openKillSwitchEngine()
	if err != nil {
		return err
	}
	defer func() { _ = call(procFwpmEngineClose0, uintptr(engine)) }()
	if err := call(procFwpmTransactionBegin0, uintptr(engine), 0); err != nil {
		return fmt.Errorf("starting a filter transaction: %w", err)
	}
	commit := false
	defer func() {
		if !commit {
			_ = call(procFwpmTransactionAbort0, uintptr(engine))
		}
	}()
	if err := removeKillSwitchLocked(engine); err != nil {
		return err
	}
	if err := call(procFwpmTransactionCommit0, uintptr(engine)); err != nil {
		return fmt.Errorf("committing the kill-switch removal: %w", err)
	}
	commit = true
	// Read back: disarm is done only when nothing of ours remains.
	st, err := KillSwitchState()
	if err != nil {
		return fmt.Errorf("reading the kill switch back: %w", err)
	}
	if st.Present {
		return errors.New("killswitch: rules remain after disarm")
	}
	return nil
}

// KillSwitchState reports the rules ACTUALLY present in the
// filtering engine, queried fresh on every call: the filters
// carrying our provider key. Static rules installed by a
// previous life of the service therefore report Armed after a
// restart (they survive until BFE stops — a reboot clears
// them, D-01), with the tunnel interface index read back from the
// interface permit's own condition. Armed is NOT "any of our
// filters exists": killSwitchStatusFromObservations requires the
// complete guard on all four ALE auth layers, so a partial
// ruleset (a filter deleted out-of-band, or a pre-2091
// connect-only ruleset) honestly reports Armed:false.
func KillSwitchState() (KillSwitchStatus, error) {
	obs, err := killSwitchObservations()
	if err != nil {
		return KillSwitchStatus{}, err
	}
	st := killSwitchStatusFromObservations(obs)
	if st.InterfaceLUID != 0 {
		if idx, err := interfaceIndex(st.InterfaceLUID); err == nil {
			st.InterfaceIndex = idx
		}
	}
	return st, nil
}

// killSwitchObservations enumerates our filters fresh and
// translates each to an observation: layer, action, weight,
// the permitted program or interface LUID.
func killSwitchObservations() ([]killSwitchObservation, error) {
	engine, err := openKillSwitchEngine()
	if err != nil {
		return nil, err
	}
	defer func() { _ = call(procFwpmEngineClose0, uintptr(engine)) }()
	found, err := listKillSwitchFilters(engine)
	if err != nil {
		return nil, err
	}
	obs := make([]killSwitchObservation, 0, len(found))
	for _, f := range found {
		o := killSwitchObservation{
			Name:   f.name,
			Layer:  killSwitchLayerOf(f.layer),
			Action: f.action,
			Weight: f.weight,
		}
		if f.name == killSwitchInterfacePermitName {
			if luid, ok := f.interfaceLUID(); ok {
				o.InterfaceLUID = luid
			}
		}
		if program, ok := strings.CutPrefix(f.name, KillSwitchNamePrefix+": permit program "); ok {
			o.Program = program
		}
		obs = append(obs, o)
	}
	return obs, nil
}

// killSwitchLayerOf maps a layer GUID to its observation layer.
func killSwitchLayerOf(layer windows.GUID) KillSwitchLayer {
	switch layer {
	case fwpmLayerALEAuthConnectV4:
		return KillSwitchLayerConnectV4
	case fwpmLayerALEAuthConnectV6:
		return KillSwitchLayerConnectV6
	case fwpmLayerALEAuthRecvAcceptV4:
		return KillSwitchLayerRecvAcceptV4
	case fwpmLayerALEAuthRecvAcceptV6:
		return KillSwitchLayerRecvAcceptV6
	}
	return KillSwitchLayerUnknown
}

// interfaceLUID resolves an interface index to its LUID
// (ConvertInterfaceIndexToLuid, iphlpapi).
func interfaceLUID(index uint32) (uint64, error) {
	var luid uint64
	r, _, errno := procConvertInterfaceIndexToLuid.Call(uintptr(index), uintptr(unsafe.Pointer(&luid)))
	if r != 0 {
		return 0, errno
	}
	if luid == 0 {
		return 0, errors.New("the interface has no LUID")
	}
	return luid, nil
}

// interfaceIndex resolves a LUID back to the current index
// (ConvertInterfaceLuidToIndex); it fails when the adapter is gone.
func interfaceIndex(luid uint64) (uint32, error) {
	var index uint32
	r, _, errno := procConvertInterfaceLuidToIndex.Call(uintptr(unsafe.Pointer(&luid)), uintptr(unsafe.Pointer(&index)))
	if r != 0 {
		return 0, errno
	}
	return index, nil
}

var (
	iphlpapi                        = windows.NewLazySystemDLL("iphlpapi.dll")
	procConvertInterfaceIndexToLuid = iphlpapi.NewProc("ConvertInterfaceIndexToLuid")
	procConvertInterfaceLuidToIndex = iphlpapi.NewProc("ConvertInterfaceLuidToIndex")
)

// openKillSwitchEngine opens a NON-dynamic session (flags 0 —
// contrast Start's fwpmSessionFlagDynamic): objects created
// WITHOUT the persistent flag in a non-dynamic session are
// STATIC — they outlive the session that made them (so the
// one-shot helper's arm survives its own exit) and die when
// BFE stops or the system shuts down (so a reboot clears a
// stale arm). A DYNAMIC session would delete the filters the
// moment this verb's session closed, which for a one-shot
// helper is the arm call itself — arm would be a no-op — so
// the session is deliberately NOT dynamic. (D-01, Phase 4.)
func openKillSwitchEngine() (windows.Handle, error) {
	name, _ := windows.UTF16PtrFromString(KillSwitchNamePrefix)
	session := fwpmSession0{
		displayData: fwpmDisplayData0{name: name},
		flags:       0,
	}
	var engine windows.Handle
	if err := call(procFwpmEngineOpen0, 0, rpcCAuthnWinNT, 0, uintptr(unsafe.Pointer(&session)), uintptr(unsafe.Pointer(&engine))); err != nil {
		return 0, fmt.Errorf("opening the filtering engine: %w", err)
	}
	return engine, nil
}

func ensureKillSwitchProvider(engine windows.Handle) error {
	var existing *fwpmProvider0
	err := call(procFwpmProviderGetByKey0, uintptr(engine),
		uintptr(unsafe.Pointer(&killSwitchProviderKey)),
		uintptr(unsafe.Pointer(&existing)))
	if err == nil {
		freeMemory(unsafe.Pointer(existing))
		return nil
	}
	if !isWFPError(err, fwpEProviderNotFound) {
		return fmt.Errorf("reading the kill-switch provider: %w", err)
	}
	name, _ := windows.UTF16PtrFromString("Ralysnd Ember")
	description, _ := windows.UTF16PtrFromString("Ralysnd Ember kill switch (build 2055, WS3)")
	provider := fwpmProvider0{
		providerKey: killSwitchProviderKey,
		displayData: fwpmDisplayData0{name: name, description: description},
		// BUILD 2059 Phase 4 (D-01): NO persistent flag — the
		// provider is static, so a reboot clears it with the
		// filters (a persistent provider would outlive them
		// as an empty identity marker).
		flags: 0,
	}
	if err := call(procFwpmProviderAdd0, uintptr(engine), uintptr(unsafe.Pointer(&provider)), 0); err != nil {
		return fmt.Errorf("adding the kill-switch provider: %w", err)
	}
	return nil
}

func addKillSwitchSublayer(engine windows.Handle) error {
	name, _ := windows.UTF16PtrFromString(KillSwitchNamePrefix)
	description, _ := windows.UTF16PtrFromString("Block all outbound traffic except the tunnel interface, loopback and the engine programs")
	sublayer := fwpmSublayer0{
		subLayerKey: killSwitchSublayerKey,
		displayData: fwpmDisplayData0{name: name, description: description},
		// BUILD 2059 Phase 4 (D-01): NO persistent flag —
		// static, like the filters below (reboot clears).
		flags:       0,
		providerKey: &killSwitchProviderKey,
		weight:      0xffff,
	}
	if err := call(procFwpmSubLayerAdd0, uintptr(engine), uintptr(unsafe.Pointer(&sublayer)), 0); err != nil {
		return fmt.Errorf("adding the kill-switch sublayer: %w", err)
	}
	return nil
}

func addKillSwitchFilters(engine windows.Handle, r KillSwitchRules) error {
	// REPAIR 2091 (Medium 10): connect AND recv/accept, both
	// families — inbound is filtered, and established flows
	// on either auth layer reauthorize against this ruleset
	// on their next packet.
	both := []windows.GUID{
		fwpmLayerALEAuthConnectV4, fwpmLayerALEAuthConnectV6,
		fwpmLayerALEAuthRecvAcceptV4, fwpmLayerALEAuthRecvAcceptV6,
	}
	for _, rule := range KillSwitchRuleSet(r) {
		var conditions []fwpmFilterCondition0
		switch rule.Condition {
		case KillSwitchConditionProgram:
			blob, err := appID(rule.Program)
			if err != nil {
				return fmt.Errorf("the application ID of %s: %w", rule.Program, err)
			}
			conditions = []fwpmFilterCondition0{{
				fieldKey:       fwpmConditionALEAppID,
				matchType:      fwpMatchEqual,
				conditionValue: fwpValue0{typ: fwpByteBlobType, value: uintptr(unsafe.Pointer(blob))},
			}}
			defer freeMemory(unsafe.Pointer(blob))
		case KillSwitchConditionLoopback:
			conditions = []fwpmFilterCondition0{{
				fieldKey:       fwpmConditionFlags,
				matchType:      fwpMatchFlagsAllSet,
				conditionValue: fwpValue0{typ: fwpUint32, value: fwpConditionFlagIsLoopback},
			}}
		case KillSwitchConditionInterface:
			// FWPM_CONDITION_IP_LOCAL_INTERFACE takes a pointer to
			// the LUID (FWP_UINT64); the LUID, unlike the index, is
			// never reused by a physical adapter.
			luid := rule.InterfaceLUID
			conditions = []fwpmFilterCondition0{{
				fieldKey:       fwpmConditionIPLocalInterface,
				matchType:      fwpMatchEqual,
				conditionValue: fwpValue0{typ: fwpUint64, value: uintptr(unsafe.Pointer(&luid))},
			}}
			defer runtime.KeepAlive(luid)
		case KillSwitchConditionNone:
			conditions = nil
		}
		action := uint32(fwpActionBlock)
		if rule.Action == KillSwitchPermit {
			action = fwpActionPermit
		}
		// BUILD 2059 Phase 4 (D-01): NO FWPM_FILTER_FLAG_PERSISTENT
		// — the filter is static: it survives the arm verb's
		// session close (the one-shot helper exits) and a crash,
		// but dies when BFE stops, i.e. on reboot.
		// No CLEAR_ACTION_RIGHT: program permits must not override
		// every lower sublayer (the user's firewall included).
		flags := uint32(0)
		for _, layer := range both {
			filterName, _ := windows.UTF16PtrFromString(rule.Name)
			f := fwpmFilter0{
				displayData: fwpmDisplayData0{name: filterName},
				flags:       flags,
				providerKey: &killSwitchProviderKey,
				layerKey:    layer,
				subLayerKey: killSwitchSublayerKey,
				weight:      fwpValue0{typ: fwpUint8, value: uintptr(rule.Weight)},
				action:      fwpmAction0{typ: action},
			}
			if len(conditions) > 0 {
				f.numFilterConditions = uint32(len(conditions))
				f.filterCondition = &conditions[0]
			}
			var id uint64
			err := call(procFwpmFilterAdd0, uintptr(engine), uintptr(unsafe.Pointer(&f)), 0, uintptr(unsafe.Pointer(&id)))
			runtime.KeepAlive(conditions)
			if err != nil {
				return fmt.Errorf("adding the filter %q: %w", rule.Name, err)
			}
		}
	}
	return nil
}

// removeKillSwitchLocked deletes every filter carrying our
// provider key and then our sublayer. The caller holds the
// transaction. The provider registration itself is left in
// place: it carries no rules, and it is the identity marker the
// enumeration keys on. NOT_FOUND at any step is the not-armed
// shape, not an error.
func removeKillSwitchLocked(engine windows.Handle) error {
	found, err := listKillSwitchFilters(engine)
	if err != nil {
		return err
	}
	for _, f := range found {
		err := call(procFwpmFilterDeleteById0, uintptr(engine), uintptr(f.id))
		if err != nil && !isWFPError(err, fwpEFilterNotFound) {
			return fmt.Errorf("deleting a kill-switch filter: %w", err)
		}
	}
	err = call(procFwpmSubLayerDeleteByKey0, uintptr(engine), uintptr(unsafe.Pointer(&killSwitchSublayerKey)))
	if err != nil && !isWFPError(err, fwpESublayerNotFound) {
		return fmt.Errorf("deleting the kill-switch sublayer: %w", err)
	}
	return nil
}

// killSwitchFilter is the read-back shape of one enumerated
// filter: the values listKillSwitchFilters copies out before
// the engine's enumeration memory is freed.
type killSwitchFilter struct {
	id         uint64
	name       string
	layer      windows.GUID
	action     uint32
	weight     uint8
	conditions []fwpmFilterCondition0
	luidBox    *uint64
}

// interfaceLUID returns the tunnel adapter LUID this filter permits,
// when it is the interface permit. The enumerated FWP_UINT64 value is
// a pointer to the LUID; copy it out before the enumeration is freed
// (listKillSwitchFilters does).
func (f killSwitchFilter) interfaceLUID() (uint64, bool) {
	if f.luidBox != nil {
		return *f.luidBox, true
	}
	return 0, false
}

// listKillSwitchFilters enumerates ALL filters (a NIL enum
// template — the API's documented unrestricted form) and
// selects ours in code: each returned filter's provider key
// AND name prefix are re-checked before it is trusted, so a
// filter that is not ours can never be reported, and never be
// deleted by removeKillSwitchLocked.
//
// Why no template: a provider-key template was tried first
// and the REAL engine rejected it twice on the Windows CI
// runner (build 2055, runs 47272708899 and 47279371084) —
// FWP_E_NEVER_MATCH while actionMask was zero, then
// FWP_E_LAYER_NOT_FOUND with the mask fixed and layerKey left
// GUID_NULL. The nil template is the proven shape instead:
// inet.af's Go WFP library (inetaf/wf, Session.Rules) passes
// nil and filters client-side, exactly as here. The
// regression lock for this defect class is therefore the
// real-engine test on the Windows runner —
// cmd/ember-killswitch's TestExecuteStateAndDisarmOnTheStub
// drives state and disarm through this path — plus the
// tier-(b) leg's arm/state/disarm round-trip.
func listKillSwitchFilters(engine windows.Handle) ([]killSwitchFilter, error) {
	var handle windows.Handle
	if err := call(procFwpmFilterCreateEnumHandle0, uintptr(engine),
		0, uintptr(unsafe.Pointer(&handle))); err != nil {
		return nil, fmt.Errorf("creating a kill-switch filter enumeration: %w", err)
	}
	defer func() { _ = call(procFwpmFilterDestroyEnumHandle0, uintptr(engine), uintptr(handle)) }()

	var out []killSwitchFilter
	for {
		var entries **fwpmFilter0
		var returned uint32
		err := call(procFwpmFilterEnum0, uintptr(engine), uintptr(handle), 64,
			uintptr(unsafe.Pointer(&entries)), uintptr(unsafe.Pointer(&returned)))
		if err != nil {
			return nil, fmt.Errorf("enumerating the kill-switch filters: %w", err)
		}
		if returned == 0 {
			if entries != nil {
				freeMemory(unsafe.Pointer(entries))
			}
			return out, nil
		}
		list := unsafe.Slice(entries, int(returned))
		for _, f := range list {
			if f == nil || f.providerKey == nil || *f.providerKey != killSwitchProviderKey {
				continue
			}
			name := ""
			if f.displayData.name != nil {
				name = windows.UTF16PtrToString(f.displayData.name)
			}
			if !strings.HasPrefix(name, KillSwitchNamePrefix) {
				continue
			}
			kf := killSwitchFilter{
				id: f.filterID, name: name, layer: f.layerKey,
				// The action without its terminating flag, and
				// the composed (uint8) weight: the read-back
				// verifies both, so a flipped permit/block or
				// a reweighted filter cannot stand as armed.
				action: f.action.typ &^ fwpActionFlagTerminating,
				weight: uint8(f.weight.value),
			}
			if f.numFilterConditions > 0 && f.filterCondition != nil {
				conds := unsafe.Slice(f.filterCondition, int(f.numFilterConditions))
				for _, c := range conds {
					if c.fieldKey == fwpmConditionIPLocalInterface && c.conditionValue.value != 0 {
						// The enumerated FWP_UINT64 value points at
						// the LUID; copy it out before the
						// enumeration memory is freed.
						luid := *(*uint64)((*fwpValuePtr)(unsafe.Pointer(&c.conditionValue)).value)
						kf.luidBox = &luid
					}
					kf.conditions = append(kf.conditions, c)
				}
			}
			out = append(out, kf)
		}
		freeMemory(unsafe.Pointer(entries))
	}
}

// isWFPError reports whether err is the filtering engine's
// error with the given FWP_E_* code (the engine returns its
// codes as the call's DWORD, which call() surfaces as a
// windows.Errno).
func isWFPError(err error, code uint32) bool {
	var errno windows.Errno
	return errors.As(err, &errno) && uint32(errno) == code
}

// The FWP_E_* codes the kill switch tolerates as "not there"
// (fwperr.h), and the persistent-object flags (fwpmtypes.h).
// The three FWPM_*_FLAG_PERSISTENT values are KEPT as
// documentation of the flag values and are deliberately NOT
// set anywhere in this file since BUILD 2059 Phase 4 (D-01):
// the kill-switch objects are static, not persistent.
const (
	fwpEFilterNotFound         = 0x80320003
	fwpEProviderNotFound       = 0x80320005
	fwpESublayerNotFound       = 0x80320007
	fwpmProviderFlagPersistent = 0x1
	fwpmSublayerFlagPersistent = 0x1
	fwpmFilterFlagPersistent   = 0x1
)

var (
	procFwpmProviderAdd0             = fwpuclnt.NewProc("FwpmProviderAdd0")
	procFwpmProviderGetByKey0        = fwpuclnt.NewProc("FwpmProviderGetByKey0")
	procFwpmSubLayerDeleteByKey0     = fwpuclnt.NewProc("FwpmSubLayerDeleteByKey0")
	procFwpmFilterDeleteById0        = fwpuclnt.NewProc("FwpmFilterDeleteById0")
	procFwpmFilterCreateEnumHandle0  = fwpuclnt.NewProc("FwpmFilterCreateEnumHandle0")
	procFwpmFilterEnum0              = fwpuclnt.NewProc("FwpmFilterEnum0")
	procFwpmFilterDestroyEnumHandle0 = fwpuclnt.NewProc("FwpmFilterDestroyEnumHandle0")
)

// FWPM_PROVIDER0 (fwpmtypes.h), laid out as in C on 64-bit
// Windows: key, display data, flags, provider data, service
// name GUID.
type fwpmProvider0 struct {
	providerKey  windows.GUID
	displayData  fwpmDisplayData0
	flags        uint32
	providerData fwpByteBlob
	serviceName  windows.GUID
}

// FWPM_FILTER_ENUM_TEMPLATE0 (fwpmtypes.h), laid out as in C
// on 64-bit Windows.
type fwpmFilterEnumTemplate0 struct {
	providerKey             *windows.GUID
	layerKey                windows.GUID
	enumType                uint32
	flags                   uint32
	providerContextTemplate *fwpmProviderContextEnumTemplate0
	numFilterConditions     uint32
	filterCondition         *fwpmFilterCondition0
	actionMask              uint32
	calloutKey              *windows.GUID
}

type fwpmProviderContextEnumTemplate0 struct {
	providerKey         *windows.GUID
	providerContextType windows.GUID
}
