package main

import "testing"

// BUILD 2097: wizard must fit the work area at 100/125/150% on
// smaller heights — the owner's screenshot had the bottom
// text/buttons below the screen edge.
func TestFitWindowSize(t *testing.T) {
	cases := []struct {
		name         string
		workW, workH int
	}{
		{"1920x1080 100%", 1920, 1040},
		{"1920x1080 125%", 1536, 824},
		{"1920x1080 150%", 1280, 680},
		{"1366x768 100%", 1366, 728},
		{"1366x768 125%", 1093, 582},
		{"1366x768 150%", 910, 472},
		{"1280x720 100%", 1280, 680},
		{"1280x720 150%", 853, 440},
		{"1024x600 100%", 1024, 560},
		{"800x480 small", 800, 440},
	}
	for _, c := range cases {
		w, h := fitWindowSize(c.workW, c.workH)
		if float64(w) > float64(c.workW)*0.94+1 || float64(h) > float64(c.workH)*0.94+1 {
			t.Errorf("%s: window %dx%d exceeds 94%% of work area %dx%d", c.name, w, h, c.workW, c.workH)
		}
		// Aspect preserved (800:560) within rounding.
		if diff := w*560 - h*800; diff > 800 || diff < -800 {
			t.Errorf("%s: aspect broken %dx%d", c.name, w, h)
		}
		if w > 800 || h > 560 {
			t.Errorf("%s: window larger than stage %dx%d", c.name, w, h)
		}
	}
	// Roomy screens keep the approved 800x560 exactly.
	if w, h := fitWindowSize(1920, 1040); w != 800 || h != 560 {
		t.Errorf("roomy screen: got %dx%d, want 800x560", w, h)
	}
	// The failing class shrinks below the stage.
	if w, h := fitWindowSize(910, 472); h >= 560 || w >= 800 {
		t.Errorf("1366x768@150%%: got %dx%d, want shrunk", w, h)
	}
	if w, h := fitWindowSize(0, 0); w != 800 || h != 560 {
		t.Errorf("unknown work area: got %dx%d, want 800x560", w, h)
	}
}
