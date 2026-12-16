package mobile

import (
	"os"
	"path/filepath"
	"strings"
	"testing"
)

// Build 2198 (audit medium): starting the phone core must
// not rewrite the user's config file (the old neverSleep
// forced proxy.idle_sleep=0 on disk at every start). The
// override is in-memory (service.DisableIdleSleep, tested
// in the service package); here the regression lock is
// that mobile.go carries no config-file rewrite at all.
func TestPhoneStartDoesNotRewriteConfig(t *testing.T) {
	data, err := os.ReadFile(filepath.Join(".", "mobile.go"))
	if err != nil {
		t.Fatal(err)
	}
	src := string(data)
	if strings.Contains(src, "config.Save") || strings.Contains(src, "neverSleep(") {
		t.Fatal("mobile.go must not rewrite the config file")
	}
	if !strings.Contains(src, "DisableIdleSleep()") {
		t.Fatal("mobile.Start must apply the in-memory override")
	}
}
