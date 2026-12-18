// Package tun has what the VPN modes share: the addresses that stand for names
// (FakeDNS on the desktop; on the phone hev-socks5-tunnel hands them out from
// the same range), the addresses that lead nowhere through the VPN, and the
// way into the core's SOCKS5 proxy, through which every connection goes, so
// that routing, accounts, and Mozilla's tunnel apply as for any proxy client.
package tun

import (
	"container/list"
	"crypto/rand"
	"encoding/binary"
	"errors"
	"io"
	"net"
	"net/netip"
	"strconv"
	"strings"
	"sync"

	"golang.org/x/net/dns/dnsmessage"
)

// fakeRange holds the addresses FakeDNS hands out: 198.18.0.0/15, set
// aside for benchmarking (RFC 2544), so no real site uses it.
var fakeRange = netip.MustParsePrefix("198.18.0.0/15")

// fakeTTL is short: an address is reused once the range wraps.
const fakeTTL = 60

// fakeDNSMaxEntries bounds the remembered names (AUDIT 2094
// M6): the maps used to grow for the whole session — a local
// app minting unique names grew SYSTEM-service memory without
// limit and left a retained record of queried names. 8192
// names is far past a real session's working set (the answer
// TTL is 60 s); eviction is least-recently-used, and both a
// re-query and a connection lookup refresh an entry, so a
// name in active use is never the one forgotten. An evicted
// name's fake address is refused like a forgotten one and
// the app re-resolves.
const fakeDNSMaxEntries = 8192

type fakeEntry struct {
	name string
	addr netip.Addr
}

// FakeDNS answers A queries with an address from fakeRange per name and
// remembers which name each address stands for. AAAA and other types get
// no answers, so apps use IPv4 and the fake addresses.
type FakeDNS struct {
	mu     sync.Mutex
	byName map[string]*list.Element
	byAddr map[netip.Addr]string
	// lru holds *fakeEntry, most recently used at the front.
	lru        *list.List
	maxEntries int
	// next is the offset of the next address to hand out in fakeRange.
	// step is odd, so offsets cycle the whole range; on the desktop
	// both start and step are random per session, so one app cannot
	// guess another's fake addresses from its own.
	next, first, size, step uint32
	// fixed names get these real addresses instead (A and AAAA).
	fixed map[string][]netip.Addr
}

// DesktopNet holds the desktop TUN adapter's own addresses: the first four
// of fakeRange, which no app on a computer can be using either (WSL and
// Docker take their networks from 172.16.0.0/12, where the phone's are).
// NewDesktopFakeDNS never hands them out, so a connection to one is
// refused as a forgotten fake address.
var DesktopNet = netip.MustParsePrefix("198.18.0.0/30")

// NewDesktopFakeDNS is the desktop TUN mode's: the range after DesktopNet,
// and the real answer for the name of Windows' network check (NCSI), which
// compares it with Microsoft's address and would otherwise report no
// internet access.
func NewDesktopFakeDNS() *FakeDNS {
	f := newFakeDNS(4, 1<<(32-fakeRange.Bits()))
	var b [8]byte
	if _, err := rand.Read(b[:]); err == nil {
		span := f.size - 1 - f.first
		f.next = f.first + binary.BigEndian.Uint32(b[:4])%span
		f.step = binary.BigEndian.Uint32(b[4:])%span | 1
	}
	f.fixed = map[string][]netip.Addr{
		"dns.msftncsi.com": {netip.MustParseAddr("131.107.255.255"), netip.MustParseAddr("fd3e:4f5a:5b81::1")},
	}
	return f
}

// newFakeDNS hands out offsets first to size-2 before reusing them; tests
// use a small size.
func newFakeDNS(first, size uint32) *FakeDNS {
	return &FakeDNS{
		byName:     map[string]*list.Element{},
		byAddr:     map[netip.Addr]string{},
		lru:        list.New(),
		maxEntries: fakeDNSMaxEntries,
		next:       first,
		first:      first,
		size:       size,
		step:       1,
	}
}

// IsFake reports whether addr is in the range FakeDNS hands out.
func IsFake(addr netip.Addr) bool { return fakeRange.Contains(addr.Unmap()) }

// FakeNet is that range as a network and a netmask.
func FakeNet() (network, netmask string) {
	return fakeRange.Addr().String(), net.IP(net.CIDRMask(fakeRange.Bits(), 32)).String()
}

// Name returns the name a fake address stands for. A hit
// refreshes the entry: a name being connected to is in
// active use and must not be evicted under it.
func (f *FakeDNS) Name(addr netip.Addr) (string, bool) {
	f.mu.Lock()
	defer f.mu.Unlock()
	name, ok := f.byAddr[addr.Unmap()]
	if ok {
		if el, found := f.byName[name]; found {
			f.lru.MoveToFront(el)
		}
	}
	return name, ok
}

// forget drops name's entry from both maps and the LRU.
// The caller holds f.mu.
func (f *FakeDNS) forget(name string) {
	el, ok := f.byName[name]
	if !ok {
		return
	}
	entry := el.Value.(*fakeEntry)
	delete(f.byAddr, entry.addr)
	delete(f.byName, name)
	f.lru.Remove(el)
}

// addrFor returns name's fake address, handing out the next one (and
// forgetting the name that had it) for a new name. The
// remembered set is capped (fakeDNSMaxEntries): past the
// cap the least recently used names are forgotten.
func (f *FakeDNS) addrFor(name string) netip.Addr {
	f.mu.Lock()
	defer f.mu.Unlock()
	if el, ok := f.byName[name]; ok {
		f.lru.MoveToFront(el)
		return el.Value.(*fakeEntry).addr
	}
	base := fakeRange.Addr().As4()
	n := uint32(base[0])<<24 | uint32(base[1])<<16 | uint32(base[2])<<8 | uint32(base[3])
	n += f.next
	addr := netip.AddrFrom4([4]byte{byte(n >> 24), byte(n >> 16), byte(n >> 8), byte(n)})
	span := f.size - 1 - f.first
	f.next = f.first + (f.next-f.first+f.step)%span
	if old, ok := f.byAddr[addr]; ok {
		f.forget(old)
	}
	f.byAddr[addr] = name
	f.byName[name] = f.lru.PushFront(&fakeEntry{name: name, addr: addr})
	for f.maxEntries > 0 && len(f.byName) > f.maxEntries {
		back := f.lru.Back()
		if back == nil {
			break
		}
		f.forget(back.Value.(*fakeEntry).name)
	}
	return addr
}

// Answer builds the reply to a DNS query in wire format.
func (f *FakeDNS) Answer(query []byte) ([]byte, error) {
	var p dnsmessage.Parser
	header, err := p.Start(query)
	if err != nil {
		return nil, err
	}
	if header.Response {
		return nil, errors.New("not a query")
	}
	questions, err := p.AllQuestions()
	if err != nil {
		return nil, err
	}
	reply := dnsmessage.Message{
		Header: dnsmessage.Header{
			ID:                 header.ID,
			Response:           true,
			OpCode:             header.OpCode,
			RecursionDesired:   header.RecursionDesired,
			RecursionAvailable: true,
			RCode:              dnsmessage.RCodeSuccess,
		},
		Questions: questions,
	}
	if header.OpCode != 0 {
		reply.RCode = dnsmessage.RCodeNotImplemented
		return reply.Pack()
	}
	for _, q := range questions {
		name := strings.ToLower(strings.TrimSuffix(q.Name.String(), "."))
		if q.Class != dnsmessage.ClassINET || name == "" {
			continue
		}
		if addrs, ok := f.fixed[name]; ok {
			for _, addr := range addrs {
				if (q.Type == dnsmessage.TypeA && addr.Is4()) || (q.Type == dnsmessage.TypeAAAA && addr.Is6()) {
					reply.Answers = append(reply.Answers, addrRecord(q.Name, addr))
				}
			}
			continue
		}
		if q.Type != dnsmessage.TypeA {
			continue
		}
		if name == "localhost" || strings.HasSuffix(name, ".localhost") {
			reply.Answers = append(reply.Answers, addrRecord(q.Name, netip.AddrFrom4([4]byte{127, 0, 0, 1})))
			continue
		}
		reply.Answers = append(reply.Answers, addrRecord(q.Name, f.addrFor(name)))
	}
	return reply.Pack()
}

// addrRecord is an A record for an IPv4 address, else an AAAA record.
func addrRecord(name dnsmessage.Name, addr netip.Addr) dnsmessage.Resource {
	if addr.Is4() {
		return dnsmessage.Resource{
			Header: dnsmessage.ResourceHeader{Name: name, Type: dnsmessage.TypeA, Class: dnsmessage.ClassINET, TTL: fakeTTL},
			Body:   &dnsmessage.AResource{A: addr.As4()},
		}
	}
	return dnsmessage.Resource{
		Header: dnsmessage.ResourceHeader{Name: name, Type: dnsmessage.TypeAAAA, Class: dnsmessage.ClassINET, TTL: fakeTTL},
		Body:   &dnsmessage.AAAAResource{AAAA: addr.As16()},
	}
}

// Target is where a connection to dst goes through the proxy: the name a
// fake address stands for, or dst itself. ok is false for a fake address
// whose name is forgotten (from before a restart or reused).
func (f *FakeDNS) Target(dst netip.AddrPort) (target string, ok bool) {
	addr := dst.Addr().Unmap()
	if !IsFake(addr) {
		return netip.AddrPortFrom(addr, dst.Port()).String(), true
	}
	name, ok := f.Name(addr)
	if !ok {
		return "", false
	}
	return net.JoinHostPort(name, strconv.Itoa(int(dst.Port()))), true
}

// vpnNet holds the phone's VPN interface's own addresses (CoreService.kt): its
// DNS server is one of them. Nothing else listens there.
var vpnNet = netip.MustParsePrefix("172.19.0.0/30")

// filterNets hold the addresses Iran's filtering DNS gives for blocked
// names. An app may have cached one from before the VPN started; through
// the VPN the name resolves properly (fake address, then Mozilla), so a
// connection to one is refused at once, and the app asks again.
var filterNets = []netip.Prefix{
	netip.MustParsePrefix("10.10.34.0/24"),
	netip.MustParsePrefix("2001:4188:2:600:10:10:34:0/120"),
}

// IsFilterAddress reports whether addr is a filtering DNS's answer.
func IsFilterAddress(addr netip.Addr) bool {
	addr = addr.Unmap()
	for _, n := range filterNets {
		if n.Contains(addr) {
			return true
		}
	}
	return false
}

// IsVPNAddress reports whether addr is one of the VPN interface's own.
func IsVPNAddress(addr netip.Addr) bool { return vpnNet.Contains(addr.Unmap()) }

// ServeStream answers DNS over a stream (DNS over TCP: each message after
// its two-byte length) until the peer stops sending.
func (f *FakeDNS) ServeStream(rw io.ReadWriter) error {
	var size [2]byte
	for {
		if _, err := io.ReadFull(rw, size[:]); err != nil {
			if errors.Is(err, io.EOF) {
				return nil
			}
			return err
		}
		query := make([]byte, binary.BigEndian.Uint16(size[:]))
		if _, err := io.ReadFull(rw, query); err != nil {
			return err
		}
		reply, err := f.Answer(query)
		if err != nil {
			return err
		}
		out := make([]byte, 2, 2+len(reply))
		binary.BigEndian.PutUint16(out, uint16(len(reply)))
		if _, err := rw.Write(append(out, reply...)); err != nil {
			return err
		}
	}
}
