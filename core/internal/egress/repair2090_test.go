package egress

import "testing"

// H24: an old session closing late must not clear a new session's
// egress binding.
func TestClearTunIfOnlyOwner(t *testing.T) {
	defer ClearTun()
	old := SetTun(10, 100)
	cur := SetTun(11, 200)
	ClearTunIf(old)
	if idx, _, ok := Tun(); !ok || idx != 11 {
		t.Fatalf("old session cleared the new binding: idx=%d ok=%v", idx, ok)
	}
	ClearTunIf(cur)
	if _, _, ok := Tun(); ok {
		t.Fatal("owner clear did not end the binding")
	}
}
