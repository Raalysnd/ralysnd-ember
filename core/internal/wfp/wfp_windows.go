package wfp

import (
	"errors"
	"fmt"
	"net/netip"
	"runtime"
	"sync"
	"unsafe"

	"golang.org/x/sys/windows"
)

// Rules is what Start enforces: on the ALE connect layers (IPv4 and IPv6),
// Programs may connect anywhere, anything may use the TUN interface and
// loopback, and nothing else may reach a remote port 53, nor, with
// BlockIPv6, any IPv6 address.
type Rules struct {
	// Interface is the TUN adapter's interface index.
	Interface uint32
	// InterfaceLUID is the adapter's LUID; the permit matches it, not
	// the reusable index. Required.
	InterfaceLUID uint64
	// Programs are executable paths: the TUN service and the core.
	Programs []string
	// BlockIPv6 is for an adapter without IPv6 (IPv6 turned off on the
	// computer): IPv6 then has no route into it, and must not leave
	// outside it either.
	BlockIPv6 bool
}

// Session holds the filters until Close.
type Session struct {
	mu     sync.Mutex
	engine windows.Handle
}

// The filters' weights in their sublayer: the highest matching one
// decides.
const (
	weightPrograms  = 15
	weightLoopback  = 14
	weightInterface = 13
	weightBlockDNS  = 12
	weightBlockIPv6 = 11
)

// Start adds the filters in one transaction.
func Start(r Rules) (s *Session, err error) {
	if r.InterfaceLUID == 0 {
		return nil, errors.New("wfp: the TUN adapter LUID is required")
	}
	name, _ := windows.UTF16PtrFromString("Firefox VPN TUN")
	session := fwpmSession0{
		displayData: fwpmDisplayData0{name: name},
		flags:       fwpmSessionFlagDynamic,
	}
	var engine windows.Handle
	if err := call(procFwpmEngineOpen0, 0, rpcCAuthnWinNT, 0, uintptr(unsafe.Pointer(&session)), uintptr(unsafe.Pointer(&engine))); err != nil {
		return nil, fmt.Errorf("opening the filtering engine: %w", err)
	}
	defer func() {
		if err != nil {
			_ = call(procFwpmEngineClose0, uintptr(engine))
		}
	}()
	if err := call(procFwpmTransactionBegin0, uintptr(engine), 0); err != nil {
		return nil, fmt.Errorf("starting a filter transaction: %w", err)
	}
	if err := addFilters(engine, r); err != nil {
		_ = call(procFwpmTransactionAbort0, uintptr(engine))
		return nil, err
	}
	if err := call(procFwpmTransactionCommit0, uintptr(engine)); err != nil {
		return nil, fmt.Errorf("committing the filters: %w", err)
	}
	return &Session{engine: engine}, nil
}

// Close removes the filters. It is idempotent and safe to call
// concurrently; the dynamic session's filters die with the engine
// handle, leaving nothing behind.
func (s *Session) Close() error {
	if s == nil {
		return nil
	}
	s.mu.Lock()
	defer s.mu.Unlock()
	if s.engine == 0 {
		return nil
	}
	err := call(procFwpmEngineClose0, uintptr(s.engine))
	if err == nil {
		s.engine = 0
	}
	// REPAIR 2091 (Low): on error the handle is kept, so a
	// retry can actually remove the filters instead of
	// reporting success over filters still in the engine.
	return err
}

func addFilters(engine windows.Handle, r Rules) error {
	key, err := windows.GenerateGUID()
	if err != nil {
		return err
	}
	name, _ := windows.UTF16PtrFromString("Firefox VPN TUN")
	description, _ := windows.UTF16PtrFromString("DNS only through the TUN adapter")
	sublayer := fwpmSublayer0{
		subLayerKey: key,
		displayData: fwpmDisplayData0{name: name, description: description},
		weight:      0xffff,
	}
	if err := call(procFwpmSubLayerAdd0, uintptr(engine), uintptr(unsafe.Pointer(&sublayer)), 0); err != nil {
		return fmt.Errorf("adding the filter sublayer: %w", err)
	}
	both := []windows.GUID{fwpmLayerALEAuthConnectV4, fwpmLayerALEAuthConnectV6}
	addTo := func(layers []windows.GUID, what string, weight uint8, action uint32, flags uint32, conditions []fwpmFilterCondition0) error {
		for _, layer := range layers {
			filterName, _ := windows.UTF16PtrFromString("Firefox VPN TUN: " + what)
			f := fwpmFilter0{
				displayData: fwpmDisplayData0{name: filterName},
				flags:       flags,
				layerKey:    layer,
				subLayerKey: key,
				weight:      fwpValue0{typ: fwpUint8, value: uintptr(weight)},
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
				return fmt.Errorf("adding the filter %q: %w", what, err)
			}
		}
		return nil
	}
	add := func(what string, weight uint8, action uint32, flags uint32, conditions []fwpmFilterCondition0) error {
		return addTo(both, what, weight, action, flags, conditions)
	}

	for _, program := range r.Programs {
		blob, err := appID(program)
		if err != nil {
			return fmt.Errorf("the application ID of %s: %w", program, err)
		}
		conditions := []fwpmFilterCondition0{{
			fieldKey:       fwpmConditionALEAppID,
			matchType:      fwpMatchEqual,
			conditionValue: fwpValue0{typ: fwpByteBlobType, value: uintptr(unsafe.Pointer(blob))},
		}}
		// A plain permit in this sublayer: it outranks the DNS
		// blocks below, but does not override lower sublayers
		// (the user's firewall) for all of the program's traffic.
		err = add("permit "+program, weightPrograms, fwpActionPermit, 0, conditions)
		freeMemory(unsafe.Pointer(blob))
		if err != nil {
			return err
		}
	}
	if err := add("permit loopback", weightLoopback, fwpActionPermit, 0, []fwpmFilterCondition0{{
		fieldKey:       fwpmConditionFlags,
		matchType:      fwpMatchFlagsAllSet,
		conditionValue: fwpValue0{typ: fwpUint32, value: fwpConditionFlagIsLoopback},
	}}); err != nil {
		return err
	}
	luid := r.InterfaceLUID
	if err := add("permit the TUN adapter", weightInterface, fwpActionPermit, 0, []fwpmFilterCondition0{{
		fieldKey:       fwpmConditionIPLocalInterface,
		matchType:      fwpMatchEqual,
		conditionValue: fwpValue0{typ: fwpUint64, value: uintptr(unsafe.Pointer(&luid))},
	}}); err != nil {
		return err
	}
	runtime.KeepAlive(luid)
	// Plain DNS (53), DNS-over-TLS/QUIC (853), and DNS-over-HTTPS to
	// the well-known resolver addresses (443) must not leave outside
	// the TUN: each is a DNS leak with a different port.
	for _, port := range []uintptr{53, 853} {
		if err := add(fmt.Sprintf("block DNS port %d outside the TUN adapter", port), weightBlockDNS, fwpActionBlock, 0, []fwpmFilterCondition0{{
			fieldKey:       fwpmConditionIPRemotePort,
			matchType:      fwpMatchEqual,
			conditionValue: fwpValue0{typ: fwpUint16, value: port},
		}}); err != nil {
			return err
		}
	}
	for _, addr := range dohResolverIPv4 {
		ip := netip.MustParseAddr(addr).As4()
		value := uint32(ip[0])<<24 | uint32(ip[1])<<16 | uint32(ip[2])<<8 | uint32(ip[3])
		if err := addTo([]windows.GUID{fwpmLayerALEAuthConnectV4}, "block DoH resolver "+addr+" outside the TUN adapter", weightBlockDNS, fwpActionBlock, 0, []fwpmFilterCondition0{
			{
				fieldKey:       fwpmConditionIPRemoteAddress,
				matchType:      fwpMatchEqual,
				conditionValue: fwpValue0{typ: fwpUint32, value: uintptr(value)},
			},
			{
				fieldKey:       fwpmConditionIPRemotePort,
				matchType:      fwpMatchEqual,
				conditionValue: fwpValue0{typ: fwpUint16, value: 443},
			},
		}); err != nil {
			return err
		}
	}
	// REPAIR 2091 (Medium 12): the IPv6 DoH resolvers too. The
	// old list was IPv4-only, so a browser's DoH over IPv6 left
	// outside the TUN whenever the v6 route was split or wrong
	// — the exact case these filters exist for. The condition
	// value is a pointer to the 16 address bytes
	// (FWP_BYTE_ARRAY16), kept alive across the add.
	for _, addr := range dohResolverIPv6 {
		ip := netip.MustParseAddr(addr).As16()
		if err := addTo([]windows.GUID{fwpmLayerALEAuthConnectV6}, "block DoH resolver "+addr+" outside the TUN adapter", weightBlockDNS, fwpActionBlock, 0, []fwpmFilterCondition0{
			{
				fieldKey:       fwpmConditionIPRemoteAddress,
				matchType:      fwpMatchEqual,
				conditionValue: fwpValue0{typ: fwpByteArray16Type, value: uintptr(unsafe.Pointer(&ip))},
			},
			{
				fieldKey:       fwpmConditionIPRemotePort,
				matchType:      fwpMatchEqual,
				conditionValue: fwpValue0{typ: fwpUint16, value: 443},
			},
		}); err != nil {
			return err
		}
		runtime.KeepAlive(ip)
	}
	if r.BlockIPv6 {
		return addTo([]windows.GUID{fwpmLayerALEAuthConnectV6}, "block IPv6 outside the TUN adapter", weightBlockIPv6, fwpActionBlock, 0, nil)
	}
	return nil
}

// appID is the filtering engine's identifier for an executable; free it
// with freeMemory.
func appID(path string) (*fwpByteBlob, error) {
	p, err := windows.UTF16PtrFromString(path)
	if err != nil {
		return nil, err
	}
	var blob *fwpByteBlob
	if err := call(procFwpmGetAppIdFromFileName0, uintptr(unsafe.Pointer(p)), uintptr(unsafe.Pointer(&blob))); err != nil {
		return nil, err
	}
	return blob, nil
}

func freeMemory(p unsafe.Pointer) {
	_, _, _ = procFwpmFreeMemory0.Call(uintptr(unsafe.Pointer(&p)))
}

// call runs a filtering engine function, which returns a Win32 error code.
func call(proc *windows.LazyProc, args ...uintptr) error {
	if err := proc.Find(); err != nil {
		return err
	}
	r, _, _ := proc.Call(args...)
	if r != 0 {
		return windows.Errno(r)
	}
	return nil
}

var (
	fwpuclnt                      = windows.NewLazySystemDLL("fwpuclnt.dll")
	procFwpmEngineOpen0           = fwpuclnt.NewProc("FwpmEngineOpen0")
	procFwpmEngineClose0          = fwpuclnt.NewProc("FwpmEngineClose0")
	procFwpmTransactionBegin0     = fwpuclnt.NewProc("FwpmTransactionBegin0")
	procFwpmTransactionCommit0    = fwpuclnt.NewProc("FwpmTransactionCommit0")
	procFwpmTransactionAbort0     = fwpuclnt.NewProc("FwpmTransactionAbort0")
	procFwpmSubLayerAdd0          = fwpuclnt.NewProc("FwpmSubLayerAdd0")
	procFwpmFilterAdd0            = fwpuclnt.NewProc("FwpmFilterAdd0")
	procFwpmGetAppIdFromFileName0 = fwpuclnt.NewProc("FwpmGetAppIdFromFileName0")
	procFwpmFreeMemory0           = fwpuclnt.NewProc("FwpmFreeMemory0")
)

// The filtering engine's types (fwptypes.h, fwpmtypes.h), laid out as in C
// on 64-bit Windows.

type fwpByteBlob struct {
	size uint32
	data *uint8
}

type fwpmDisplayData0 struct {
	name, description *uint16
}

type fwpmSession0 struct {
	sessionKey           windows.GUID
	displayData          fwpmDisplayData0
	flags                uint32
	txnWaitTimeoutInMSec uint32
	processID            uint32
	sid                  *windows.SID
	username             *uint16
	kernelMode           int32
}

type fwpmSublayer0 struct {
	subLayerKey  windows.GUID
	displayData  fwpmDisplayData0
	flags        uint32
	providerKey  *windows.GUID
	providerData fwpByteBlob
	weight       uint16
}

// fwpValue0 is FWP_VALUE0 and FWP_CONDITION_VALUE0: a type and an
// 8-byte union, here a number or a pointer.
// fwpValuePtr is fwpValue0 with the union read as a pointer, for
// values WFP enumerates by reference (FWP_UINT64).
type fwpValuePtr struct {
	typ   uint32
	_     uint32
	value unsafe.Pointer
}

type fwpValue0 struct {
	typ   uint32
	value uintptr
}

type fwpmFilterCondition0 struct {
	fieldKey       windows.GUID
	matchType      uint32
	conditionValue fwpValue0
}

type fwpmAction0 struct {
	typ        uint32
	filterType windows.GUID
}

type fwpmFilter0 struct {
	filterKey           windows.GUID
	displayData         fwpmDisplayData0
	flags               uint32
	providerKey         *windows.GUID
	providerData        fwpByteBlob
	layerKey            windows.GUID
	subLayerKey         windows.GUID
	weight              fwpValue0
	numFilterConditions uint32
	filterCondition     *fwpmFilterCondition0
	action              fwpmAction0
	// providerContext is the union of rawContext and providerContextKey,
	// 8-byte aligned.
	providerContext [2]uint64
	reserved        *windows.GUID
	filterID        uint64
	effectiveWeight fwpValue0
}

// dohResolverIPv4 and dohResolverIPv6 are the well-known public
// DoH resolver addresses blocked on port 443 outside the TUN
// (REPAIR 2091, Medium 12: broadened, and IPv6 added — the old
// ten IPv4 addresses left every v6 resolver and most v4 ones
// reachable outside a split route). This is a denylist and
// cannot be complete — an unknown DoH server on 443 is
// indistinguishable from HTTPS — so it is the fail-closed
// backstop for the known resolvers browsers actually default
// to, under the TUN route and the 53/853 blocks, not a claim
// that DoH is impossible. The lists live in doh.go so they
// are testable off Windows.

const (
	rpcCAuthnWinNT                 = 10
	fwpmSessionFlagDynamic         = 0x1
	fwpmFilterFlagClearActionRight = 0x8
	fwpActionFlagTerminating       = 0x1000
	fwpActionBlock                 = 0x1 | fwpActionFlagTerminating
	fwpActionPermit                = 0x2 | fwpActionFlagTerminating
	fwpMatchEqual                  = 0
	fwpMatchFlagsAllSet            = 6
	fwpUint8                       = 1
	fwpUint16                      = 2
	fwpUint32                      = 3
	fwpUint64                      = 4
	fwpByteArray16Type             = 11
	fwpByteBlobType                = 12
	fwpConditionFlagIsLoopback     = 0x1
)

var (
	fwpmLayerALEAuthConnectV4        = windows.GUID{Data1: 0xc38d57d1, Data2: 0x05a7, Data3: 0x4c33, Data4: [8]byte{0x90, 0x4f, 0x7f, 0xbc, 0xee, 0xe6, 0x0e, 0x82}}
	fwpmLayerALEAuthConnectV6        = windows.GUID{Data1: 0x4a72393b, Data2: 0x319f, Data3: 0x44bc, Data4: [8]byte{0x84, 0xc3, 0xba, 0x54, 0xdc, 0xb3, 0xb6, 0xb4}}
	// FWPM_LAYER_ALE_AUTH_RECV_ACCEPT_V4/V6 (fwpmu.h): inbound
	// TCP accept and the first inbound UDP packet of a flow.
	fwpmLayerALEAuthRecvAcceptV4 = windows.GUID{Data1: 0xe1cd9fe7, Data2: 0xf4b5, Data3: 0x4273, Data4: [8]byte{0x96, 0xc0, 0x59, 0x2e, 0x48, 0x7b, 0x86, 0x50}}
	fwpmLayerALEAuthRecvAcceptV6 = windows.GUID{Data1: 0xa3b42c97, Data2: 0x9f04, Data3: 0x4672, Data4: [8]byte{0xb8, 0x7e, 0xce, 0xe9, 0xc4, 0x83, 0x25, 0x7f}}
	fwpmConditionALEAppID            = windows.GUID{Data1: 0xd78e1e87, Data2: 0x8644, Data3: 0x4ea5, Data4: [8]byte{0x94, 0x37, 0xd8, 0x09, 0xec, 0xef, 0xc9, 0x71}}
	fwpmConditionIPRemotePort        = windows.GUID{Data1: 0xc35a604d, Data2: 0xd22b, Data3: 0x4e1a, Data4: [8]byte{0x91, 0xb4, 0x68, 0xf6, 0x74, 0xee, 0x67, 0x4b}}
	fwpmConditionLocalInterfaceIndex = windows.GUID{Data1: 0x667fd755, Data2: 0xd695, Data3: 0x434a, Data4: [8]byte{0x8a, 0xf5, 0xd3, 0x83, 0x5a, 0x12, 0x59, 0xbc}}
	fwpmConditionFlags               = windows.GUID{Data1: 0x632ce23b, Data2: 0x5167, Data3: 0x435c, Data4: [8]byte{0x86, 0xd7, 0xe9, 0x03, 0x68, 0x4a, 0xa8, 0x0c}}
	// FWPM_CONDITION_IP_LOCAL_INTERFACE (the interface LUID,
	// FWP_UINT64) and FWPM_CONDITION_IP_REMOTE_ADDRESS.
	fwpmConditionIPLocalInterface = windows.GUID{Data1: 0x4cd62a49, Data2: 0x59c3, Data3: 0x4969, Data4: [8]byte{0xb7, 0xf3, 0xbd, 0xa5, 0xd3, 0x28, 0x90, 0xa4}}
	fwpmConditionIPRemoteAddress  = windows.GUID{Data1: 0xb235ae9a, Data2: 0x1d64, Data3: 0x49b8, Data4: [8]byte{0xa4, 0x4c, 0x5f, 0xf3, 0xd9, 0x09, 0x50, 0x45}}
)
