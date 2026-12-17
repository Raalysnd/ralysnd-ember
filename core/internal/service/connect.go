package service

import (
	"context"
	"net"
	"strings"
	"time"

	"github.com/armanlife/firefox-vpn-client/core/internal/logx"
	"github.com/armanlife/firefox-vpn-client/core/internal/netstate"
	"github.com/armanlife/firefox-vpn-client/core/internal/proxy"
	"github.com/armanlife/firefox-vpn-client/core/internal/tun"
)

// An explicit connect owns its first wake and one retry within connectWindow.
// A wake can already try more than one endpoint or transport.
var connectWindow = time.Minute

const (
	connectWakeLimit  = 2
	connectPoll       = 200 * time.Millisecond
	connectRetryDelay = 2 * time.Second
)

type connectAttempt struct {
	ctx      context.Context
	cancel   context.CancelFunc
	failures int // guarded by Daemon.mu
}

// Connect turns the proxy on for the user of an app, and gives the connect
// up after connectWindow unless it reaches Mozilla.
func (d *Daemon) Connect() {
	window := connectWindow
	ctx, cancel := context.WithTimeout(context.Background(), window)
	attempt := &connectAttempt{ctx: ctx, cancel: cancel}
	d.mu.Lock()
	d.endConnectLocked()
	d.autoConnect = nil
	d.connectAttempt, d.connectFailure = attempt, ""
	d.lastTest = nil
	wasOff := d.off
	d.off = false
	d.mu.Unlock()
	if wasOff {
		logx.Info("proxy turned on=true")
		d.RequestRestart()
	}
	go d.retryConnect(attempt)
	go d.watchConnect(attempt)
}

// markConnected completes an explicit connect only for the current engine.
func (d *Daemon) markConnected(engine *proxyEngine, attempt *connectAttempt) {
	d.mu.Lock()
	if d.connectAttempt == attempt && d.engine == engine && !d.off {
		d.endConnectLocked()
	}
	d.mu.Unlock()
}

// ConnectPending reports that the explicit connection can still retry.
func (d *Daemon) ConnectPending() bool {
	d.mu.Lock()
	defer d.mu.Unlock()
	return d.connectAttempt != nil
}

// endConnect ends a connect attempt: the user acted.
func (d *Daemon) endConnect() {
	d.mu.Lock()
	d.endConnectLocked()
	d.mu.Unlock()
}

func (d *Daemon) endConnectLocked() {
	if d.connectAttempt != nil {
		d.connectAttempt.cancel()
		d.connectAttempt = nil
	}
}

// retryConnect drives the same wake path as client traffic. It respects
// wakeRetryAt and shares the wake lock with any incoming client or test.
func (d *Daemon) retryConnect(attempt *connectAttempt) {
	ticker := time.NewTicker(connectPoll)
	defer ticker.Stop()
	for attempt.ctx.Err() == nil {
		if engine := d.currentEngine(); engine != nil {
			if _, release, err := d.useController(engine, wakeForClient); err == nil {
				release()
				// Wake success is not data proof: the connect completes
				// only when a request through the actual client path
				// (TUN listener when open, else the SOCKS listener)
				// answers whole.
				if connectProof(d, engine) {
					d.markConnected(engine, attempt)
					return
				}
				select {
				case <-attempt.ctx.Done():
					return
				case <-time.After(connectRetryDelay):
				}
				continue
			}
		}
		select {
		case <-d.stop:
			return
		case <-attempt.ctx.Done():
			return
		case <-ticker.C:
		}
	}
}

func (d *Daemon) watchConnect(attempt *connectAttempt) {
	select {
	case <-d.stop:
		attempt.cancel()
		return
	case <-attempt.ctx.Done():
	}
	if attempt.ctx.Err() != context.DeadlineExceeded {
		return
	}
	// A still-running call has no confirmed cause. Use a neutral final
	// message unless the supervisor knows what prevented it from starting.
	d.mu.Lock()
	reason := proxy.FailureOther
	switch d.state.Code {
	case CodeWaitingForNetwork:
		reason = proxy.FailureNoNetwork
	case CodeNoAccounts, CodeNoUsableAccount:
		reason = proxy.FailureNoAccount
	}
	d.mu.Unlock()
	if netstate.ReportedDown() {
		reason = proxy.FailureNoNetwork
	}
	d.failConnect(attempt, reason)
}

// noteConnectFailure counts actual wakes, not requests rejected during
// backoff. A quota or account error that cannot improve soon ends the wait.
func (d *Daemon) noteConnectFailure(engine *proxyEngine, attempt *connectAttempt, code string, lasting bool) {
	if attempt == nil {
		return
	}
	d.mu.Lock()
	if d.connectAttempt != attempt || d.engine != engine || d.off || attempt.ctx.Err() != nil {
		d.mu.Unlock()
		return
	}
	attempt.failures++
	done := lasting || attempt.failures >= connectWakeLimit
	d.mu.Unlock()
	if done {
		d.failConnect(attempt, code)
	}
}

func (d *Daemon) failConnect(attempt *connectAttempt, reason string) {
	d.mu.Lock()
	if d.connectAttempt != attempt || d.off {
		d.mu.Unlock()
		return
	}
	d.endConnectLocked()
	d.connectFailure, d.off = reason, true
	d.mu.Unlock()
	d.clearProven(nil)
	logx.Warn("connection attempts ended; the proxy is off again reason=%s", reason)
	d.RequestRestart()
}

// RetryNow drops the waits that failures left before the next attempt, for
// a user who is looking (the app came to the front): the next connection
// tries at once. Failures that retrying cannot fix (a spent quota, an
// account that must sign in again) keep theirs.
func (d *Daemon) RetryNow() {
	engine := d.currentEngine()
	if engine == nil {
		return
	}
	engine.retryNow()
	if controller := engine.currentController(); controller != nil {
		controller.RetryNow()
	}
}

// socksOpener opens tunnels through a SOCKS5 listener, the path real
// clients take, instead of through the controller directly.
type socksOpener struct{ dial tun.Dialer }

func (o socksOpener) OpenTunnel(authority string) (net.Conn, error) {
	ctx, cancel := context.WithTimeout(context.Background(), proxy.ConnectionTestTimeout)
	defer cancel()
	return o.dial(ctx, authority)
}

// proofOpener is the opener connection tests run through: the TUN
// listener with its login when the TUN is up (the system-wide path),
// otherwise the engine's SOCKS listener with the configured login (the
// system-proxy path). It proves listener, authentication, routing and
// tunnel together. Nil when neither listener exists.
func (d *Daemon) proofOpener(engine *proxyEngine) socksOpener {
	d.tun.mu.Lock()
	ln := d.tun.listener
	d.tun.mu.Unlock()
	if ln != nil {
		// A login that cannot be made (B-L3) means no TUN proof
		// path; fall through to the engine listener rather than
		// proving through a guessed login.
		if user, password, err := d.tunCredentials(); err == nil {
			if dial, err := tun.SOCKS5Dialer(ln.Addr().String(), user, password); err == nil {
				return socksOpener{dial: dial}
			}
		}
	}
	if engine == nil || engine.listener == nil {
		return socksOpener{}
	}
	addr := engine.listener.Addr().String()
	if host, port, err := net.SplitHostPort(addr); err == nil {
		if ip := net.ParseIP(host); host == "" || (ip != nil && ip.IsUnspecified()) {
			addr = net.JoinHostPort("127.0.0.1", port)
		}
	}
	socksUser, socksPassword := d.effectiveSocksAuth(engine.cfg)
	dial, err := tun.SOCKS5Dialer(addr, socksUser, socksPassword)
	if err != nil {
		return socksOpener{}
	}
	return socksOpener{dial: dial}
}

// connectProof is proveConnected; tests replace it (no network there).
var connectProof = (*Daemon).proveConnected

// provenMaxAge bounds how long a traffic proof may keep the
// tray/dashboard saying Connected. REPAIR 2091 round 2 (Low,
// M14 residue): provenAt was written but never read and
// clearProven had no caller, so a tunnel that died silently
// under a running engine kept "Connected" until an engine
// restart or a failed manual test. Proof now expires at this
// age and is cleared on engine stop, on a network change, on
// sleep, and when the proxy is turned off or a connect fails;
// a fresh proof (connect, auto-test, manual test) renews it.
const provenMaxAge = 15 * time.Minute

// markProven records engine's traffic as proven (see
// Daemon.provenEngine); clearProven withdraws it for engine
// (a nil engine withdraws any proof).
func (d *Daemon) markProven(engine *proxyEngine) {
	d.mu.Lock()
	if d.engine == engine && !d.off {
		d.provenEngine, d.provenAt = engine, time.Now()
		d.proofRetryAt = time.Time{}
	}
	d.mu.Unlock()
}

func (d *Daemon) clearProven(engine *proxyEngine) {
	d.mu.Lock()
	if engine == nil || d.provenEngine == engine {
		d.provenEngine, d.provenAt = nil, time.Time{}
		d.proofRetryAt = time.Time{}
	}
	d.mu.Unlock()
}

// trafficProven reports whether engine is the proven one and
// the proof is still within provenMaxAge; an expired proof is
// cleared, not merely ignored.
func (d *Daemon) trafficProven(engine *proxyEngine) bool {
	d.mu.Lock()
	defer d.mu.Unlock()
	return d.trafficProvenLocked(engine, time.Now())
}

// trafficProvenLocked is trafficProven for a caller holding mu
// (StatusView).
func (d *Daemon) trafficProvenLocked(engine *proxyEngine, now time.Time) bool {
	if engine == nil || d.provenEngine != engine || d.off {
		return false
	}
	if d.provenAt.IsZero() || now.Sub(d.provenAt) >= provenMaxAge {
		d.provenEngine, d.provenAt = nil, time.Time{}
		// Renewal is due: StatusView launches one automatic
		// test, so a healthy tunnel re-proves itself and a
		// dead one stays honestly unproven.
		d.proofRetryAt = now
		return false
	}
	return true
}

// proveConnected proves the connection in two halves (REPAIR
// 2091, Medium 14 — the old proof was one request through the
// client path with exit verification OFF, so it passed on a
// direct route: routing rules, or a split route, could carry
// the test outside Mozilla and still read "connected"):
//   - a whole request through the actual client path (TUN or
//     SOCKS listener, authentication, routing), and
//   - the exit verified through the controller itself —
//     bypassing the router, so a direct routing rule cannot
//     fake it — with an exit address actually reported, in
//     the selected country when one was chosen (a direct exit
//     in the user's own country is not the selected VPN exit).
func (d *Daemon) proveConnected(engine *proxyEngine) bool {
	opener := d.proofOpener(engine)
	if opener.dial == nil {
		return false
	}
	if !proxy.RunConnectionTest(opener, proxy.ConnectionTestURL, 0, proxy.ConnectionTestTimeout).OK {
		return false
	}
	controller := engine.reserve()
	if controller == nil {
		return false
	}
	defer engine.releaseFunc()()
	timeout := exitCheckTimeout
	if timeout <= 0 {
		timeout = proxy.ConnectionTestTimeout
	}
	exit, err := proxy.VerifyExit(controller, timeout)
	if err != nil || exit.IP() == "" {
		logx.Warn("connect proof: the exit could not be verified err=%v", err)
		return false
	}
	if selected, _ := engine.selection(); chosenCountry(engine.cfg.Proxy) &&
		!selected.IsRecommended() && len(selected.CountryCode) == 2 &&
		exit.CountryCode != "" && !strings.EqualFold(selected.CountryCode, exit.CountryCode) {
		logx.Warn("connect proof: exit country %s is not the selected %s; not connected", exit.CountryCode, selected.CountryCode)
		return false
	}
	d.markProven(engine)
	return true
}
