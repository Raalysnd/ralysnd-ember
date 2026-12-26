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
// fits within 94% of the work area. Work-area units are whatever
// the OS reports to this process (logical when DPI-unaware,
// physical when per-monitor aware) — the fit holds either way,
// because the window is created in the same units.
func fitWindowSize(workW, workH int) (int, int) {
	if workW <= 0 || workH <= 0 {
		return stageWinWidth, stageWinHeight
	}
	scale := 1.0
	if s := float64(workW) * 0.94 / stageWinWidth; s < scale {
		scale = s
	}
	if s := float64(workH) * 0.94 / stageWinHeight; s < scale {
		scale = s
	}
	w := int(stageWinWidth * scale)
	h := int(stageWinHeight * scale)
	if w < 320 {
		w = 320
	}
	if h < 224 {
		h = 224
	}
	return w, h
}
