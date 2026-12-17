package desktop

import (
	"testing"

	"github.com/armanlife/firefox-vpn-client/core/internal/config"
	"github.com/armanlife/firefox-vpn-client/core/internal/proxy"
	"github.com/armanlife/firefox-vpn-client/core/internal/tunapi"
)

// REPAIR 2092 (C low8): tunSync's per-tick change checks
// compare in place (no conversion allocation); nil and empty
// compare equal, as slices.Equal did, and any field change
// is a change.
func TestTunSyncCompare2092(t *testing.T) {
	if !tunProgramsEqual2092(nil, nil) || !tunProgramsEqual2092(nil, []tunapi.Program{}) ||
		!tunProgramsEqual2092([]config.TunProgram{}, nil) {
		t.Fatal("nil/empty programs must compare equal")
	}
	host := []config.TunProgram{{Name: "game.exe", Path: `C:\Games\game.exe`, UDPOnly: true}}
	sent := []tunapi.Program{{Name: "game.exe", Path: `C:\Games\game.exe`, UDPOnly: true}}
	if !tunProgramsEqual2092(host, sent) {
		t.Fatal("identical programs must compare equal")
	}
	for _, mutate := range []func(*config.TunProgram){
		func(p *config.TunProgram) { p.Name = "other.exe" },
		func(p *config.TunProgram) { p.Path = `C:\Other\game.exe` },
		func(p *config.TunProgram) { p.UDPOnly = false },
	} {
		changed := []config.TunProgram{host[0]}
		mutate(&changed[0])
		if tunProgramsEqual2092(changed, sent) {
			t.Fatalf("changed program %+v compared equal", changed[0])
		}
	}
	if tunProgramsEqual2092(host, nil) || tunProgramsEqual2092(nil, sent) {
		t.Fatal("length change must compare unequal")
	}
	if !tunPortsEqual2092(nil, []tunapi.PortRange{}) ||
		!tunPortsEqual2092([]proxy.PortRange{{From: 3478, To: 3479}}, []tunapi.PortRange{{From: 3478, To: 3479}}) {
		t.Fatal("identical ports must compare equal")
	}
	if tunPortsEqual2092([]proxy.PortRange{{From: 3478, To: 3480}}, []tunapi.PortRange{{From: 3478, To: 3479}}) {
		t.Fatal("changed port range compared equal")
	}
}
