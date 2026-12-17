//go:build windows || linux

package desktop

import (
	"testing"

	"fyne.io/systray"
)

// REPAIR 2093 (L2): setRestartEnabled2092 must actually push
// the state to the Restart menu item. The 2092 body called
// itself; the change-guard swallowed the recursion, so the
// item stayed enabled even while the service was unreachable
// (a fake state). A zero MenuItem is unregistered with
// systray, so Enable/Disable record the flag without touching
// the platform tray — Disabled() is the observable.
func TestSetRestartEnabled2093(t *testing.T) {
	a := &trayApp{mRestart: &systray.MenuItem{}}
	a.setRestartEnabled2092(false)
	if !a.mRestart.Disabled() {
		t.Fatal("restart item must be disabled when the service is unreachable")
	}
	a.setRestartEnabled2092(false) // same state: guard no-op, stays disabled
	if !a.mRestart.Disabled() {
		t.Fatal("repeat disable must keep the item disabled")
	}
	a.setRestartEnabled2092(true)
	if a.mRestart.Disabled() {
		t.Fatal("restart item must be enabled when the service answers")
	}
	a.setRestartEnabled2092(true)
	if a.mRestart.Disabled() {
		t.Fatal("repeat enable must keep the item enabled")
	}
	a.setRestartEnabled2092(false)
	if !a.mRestart.Disabled() {
		t.Fatal("toggling back must disable again")
	}
	// No menu item yet (refresh racing onReady): record, no panic.
	b := &trayApp{}
	b.setRestartEnabled2092(false)
	b.setRestartEnabled2092(true)
	if !b.restartStateSet || !b.lastRestartOn {
		t.Fatal("nil menu item must still record the last state")
	}
}
