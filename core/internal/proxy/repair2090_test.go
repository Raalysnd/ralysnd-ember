package proxy

import (
	"fmt"
	"net"
	"net/http"
	"net/http/httptest"
	"sync/atomic"
	"testing"
	"time"
)

type repairOpener struct {
	addr  string
	calls atomic.Int32
	// failAfter: calls beyond this fail (exit verification).
	failAfter int32
}

func (o *repairOpener) OpenTunnel(string) (net.Conn, error) {
	if o.failAfter > 0 && o.calls.Add(1) > o.failAfter {
		return nil, fmt.Errorf("no route")
	}
	o.calls.Add(1)
	return net.Dial("tcp", o.addr)
}

// H22: a redirect, a truncated body, or failed exit verification is
// not proof of connection.
func TestConnectionTestStrictProof(t *testing.T) {
	redirect := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		http.Redirect(w, r, "https://elsewhere.example/", http.StatusFound)
	}))
	defer redirect.Close()
	if res := RunConnectionTest(&repairOpener{addr: redirect.Listener.Addr().String()}, "http://test.invalid/generate_204", 0, 5*time.Second); res.OK {
		t.Fatalf("redirect counted as proof: %+v", res)
	}

	truncated := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		hj, ok := w.(http.Hijacker)
		if !ok {
			return
		}
		conn, buf, err := hj.Hijack()
		if err != nil {
			return
		}
		_, _ = buf.WriteString("HTTP/1.1 200 OK\r\nContent-Length: 100\r\n\r\nshort")
		_ = buf.Flush()
		_ = conn.Close()
	}))
	defer truncated.Close()
	if res := RunConnectionTest(&repairOpener{addr: truncated.Listener.Addr().String()}, "http://test.invalid/generate_204", 0, 5*time.Second); res.OK {
		t.Fatalf("truncated body counted as proof: %+v", res)
	}

	ok := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusNoContent)
	}))
	defer ok.Close()
	res := RunConnectionTest(&repairOpener{addr: ok.Listener.Addr().String(), failAfter: 1}, "http://test.invalid/generate_204", time.Second, 5*time.Second)
	if res.OK || res.ExitError == "" {
		t.Fatalf("failed exit verification still OK: %+v", res)
	}
}

// H29: a remote client's direct route never reaches the LAN.
func TestRefuseThisMachinePrivate(t *testing.T) {
	for _, addr := range []string{"127.0.0.1:80", "10.0.0.5:80", "192.168.1.1:80", "172.16.0.1:80", "[fd00::1]:80", "169.254.169.254:80"} {
		if err := refuseThisMachine("tcp", addr, nil); err == nil {
			t.Errorf("%s allowed for a remote client", addr)
		}
	}
	if err := refuseThisMachine("tcp", "93.184.216.34:443", nil); err != nil {
		t.Errorf("public address refused: %v", err)
	}
}
