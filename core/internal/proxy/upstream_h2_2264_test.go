package proxy

import (
	"testing"
	"time"
)

// Build 2264 (scan M18): the manual H2 keepalive PING
// is aligned to the transport's ReadIdleTimeout /
// PingTimeout (wired from these constants in
// dialH2ProxySession) and to the H3 KeepAlivePeriod,
// instead of waking the radio every 10s per session.
func TestUpstreamKeepAliveAlignment2264(t *testing.T) {
	if upstreamKeepAliveInterval != 30*time.Second {
		t.Fatalf("keepalive interval = %s, want 30s", upstreamKeepAliveInterval)
	}
	if upstreamKeepAlivePingTimeout != 15*time.Second {
		t.Fatalf("keepalive ping timeout = %s, want 15s", upstreamKeepAlivePingTimeout)
	}
	if upstreamKeepAliveMisses < 2 {
		t.Fatalf("keepalive misses = %d, want >= 2 (one lost PING is not death)", upstreamKeepAliveMisses)
	}
}
