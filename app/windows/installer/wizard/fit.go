package main

// BUILD 2097 (owner screenshot 2026-12-27): the wizard window was
// larger than his screen and the bottom text/buttons were cut off
// below the screen edge. At 125%/150% scaling the 800x560 stage,
// scaled by Windows, exceeds smaller display heights (e.g.
// 1366x768 at 150% leaves a ~910x472 logical work area). The
// window now fits inside the work area (94%, aspect preserved)
// and every page scales its 800x560 stage to the viewport, so
// the whole wizard — Cancel/BEGIN included — is always visible.

const (
	stageWinWidth  = 800
	stageWinHeight = 560
)

// fitWindowSize returns the largest 800x560-aspect window that
// fits within 94% of the work area (logical units, 96 DPI).
func fitWindowSize(workW, workH int) (int, int) {
	return fitWindowSizeDPI(workW, workH, 96)
}

// BUILD 2098 (scan Medium): the wizard is per-monitor DPI
// aware, so the work area arrives in PHYSICAL pixels. 2097
// fitted an 800x560 PHYSICAL window into it — at 150% that is
// a 533x373 logical stage, far smaller than the approved
// sample with tiny text. The desired physical size is now
// stage x dpi/96 (the sample at full size on that monitor),
// shrunk only when 94% of that monitor's work area cannot
// hold it, aspect preserved.
func fitWindowSizeDPI(workW, workH, dpi int) (int, int) {
	if dpi <= 0 {
		dpi = 96
	}
	wantW := float64(stageWinWidth) * float64(dpi) / 96
	wantH := float64(stageWinHeight) * float64(dpi) / 96
	if workW <= 0 || workH <= 0 {
		return int(wantW), int(wantH)
	}
	scale := 1.0
	if s := float64(workW) * 0.94 / wantW; s < scale {
		scale = s
	}
	if s := float64(workH) * 0.94 / wantH; s < scale {
		scale = s
	}
	w := int(wantW * scale)
	h := int(wantH * scale)
	// Floor for usability, never beyond the work area itself.
	if w < 320 {
		w = 320
	}
	if h < 224 {
		h = 224
	}
	if w > workW {
		w = workW
	}
	if h > workH {
		h = workH
	}
	return w, h
}
