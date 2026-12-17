package wfp

// The well-known public DoH resolver addresses blocked on port
// 443 outside the TUN adapter (wfp_windows.go). REPAIR 2091
// (Medium 12): broadened from ten IPv4 addresses and given the
// IPv6 half — a split or wrong route must fail closed for the
// resolvers browsers and systems actually default to, in both
// families. A denylist cannot name an unknown DoH server;
// that residual is stated where the filters are composed.
var dohResolverIPv4 = []string{
	// Cloudflare.
	"1.1.1.1", "1.0.0.1", "1.1.1.2", "1.0.0.2", "1.1.1.3", "1.0.0.3",
	// Google.
	"8.8.8.8", "8.8.4.4",
	// Quad9.
	"9.9.9.9", "149.112.112.112", "9.9.9.10", "149.112.112.10",
	"9.9.9.11", "149.112.112.11",
	// AdGuard.
	"94.140.14.14", "94.140.15.15", "94.140.14.15", "94.140.15.16",
	// OpenDNS.
	"208.67.222.222", "208.67.220.220", "208.67.222.123", "208.67.220.123",
	// CleanBrowsing.
	"185.228.168.9", "185.228.169.9", "185.228.168.10", "185.228.169.11",
	// Mullvad.
	"194.242.2.2", "194.242.2.3", "194.242.2.4",
	// DNS.SB, Yandex, AliDNS, DNSPod, 114DNS, Comodo, Norton.
	"185.222.222.222", "45.11.45.11",
	"77.88.8.8", "77.88.8.1", "77.88.8.7",
	"223.5.5.5", "223.6.6.6",
	"119.29.29.29", "114.114.114.114", "114.114.115.115",
	"8.26.56.26", "8.20.247.20",
	"199.85.126.10", "199.85.127.10",
	// NextDNS anycast, Control D.
	"45.90.28.0", "45.90.30.0", "76.76.2.0", "76.76.10.0",
}

var dohResolverIPv6 = []string{
	// Cloudflare.
	"2606:4700:4700::1111", "2606:4700:4700::1001",
	"2606:4700:4700::1112", "2606:4700:4700::1002",
	"2606:4700:4700::1113", "2606:4700:4700::1003",
	// Google.
	"2001:4860:4860::8888", "2001:4860:4860::8844",
	// Quad9.
	"2620:fe::fe", "2620:fe::9", "2620:fe::10", "2620:fe::fe:10",
	// AdGuard.
	"2a10:50c0::ad1:ff", "2a10:50c0::ad2:ff",
	"2a10:50c0::bad1:ff", "2a10:50c0::bad2:ff",
	// OpenDNS.
	"2620:119:35::35", "2620:119:53::53",
	// CleanBrowsing.
	"2a0d:2a00:1::2", "2a0d:2a00:2::2",
	// Mullvad, DNS.SB, Yandex, AliDNS.
	"2a07:e340::2", "2a07:e340::3", "2a07:e340::4",
	"2a09::", "2a11::",
	"2a02:6b8::feed:0ff", "2a02:6b8:0:1::feed:0ff",
	"2400:3200::1", "2400:3200:baba::1",
}
