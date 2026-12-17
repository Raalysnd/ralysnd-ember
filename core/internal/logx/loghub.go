package logx

import (
	"strconv"
	"strings"
	"sync"
	"time"
)

// logBufferSize is how many recent log entries the dashboard can show.
const logBufferSize = 2000

// logMessageMaxBytes caps one ring message (REPAIR 2094, rescan
// 2093 M1). The ring held messages verbatim and unbounded: one
// shaped long line (an error echoing a config/response body)
// rode the dashboard API to the Electron main process, which
// scrubbed up to 200 of them synchronously per poll tick — a
// multi-second main-thread freeze. The stderr/file line is
// unchanged; the ring (dashboard + poller) keeps a bounded
// diagnostic sample with the dropped tail counted.
const logMessageMaxBytes = 2048

// Entry is one log line as served to the dashboard. Messages follow the
// same redaction rules as stderr; they never contain tokens.
type Entry struct {
	ID      uint64    `json:"id"`
	Time    time.Time `json:"time"`
	Level   string    `json:"level"`
	Message string    `json:"message"`
}

// Hub keeps recent log entries in a ring buffer and fans new entries out
// to live subscribers (the dashboard's event stream).
type Hub struct {
	mu          sync.Mutex
	entries     []Entry
	next        uint64
	subscribers map[chan Entry]struct{}
}

// Logs receives every logEvent.
var Logs = newLogHub()

func newLogHub() *Hub {
	return &Hub{subscribers: make(map[chan Entry]struct{})}
}

func (h *Hub) add(t time.Time, level, message string) {
	if len(message) > logMessageMaxBytes {
		// Cut back to the last space in the back half so a
		// token split by the cap cannot leave its head behind
		// unjudged by the host scrubber; ToValidUTF8 drops a
		// rune split by the byte cut.
		sample := message[:logMessageMaxBytes]
		if ws := strings.LastIndexByte(sample, ' '); ws > logMessageMaxBytes/2 {
			sample = sample[:ws]
		}
		message = strings.ToValidUTF8(sample, "") +
			" …[truncated " + strconv.Itoa(len(message)-len(sample)) + " bytes]"
	}
	h.mu.Lock()
	defer h.mu.Unlock()
	h.next++
	entry := Entry{ID: h.next, Time: t, Level: level, Message: message}
	if len(h.entries) == logBufferSize {
		copy(h.entries, h.entries[1:])
		h.entries[len(h.entries)-1] = entry
	} else {
		h.entries = append(h.entries, entry)
	}
	for ch := range h.subscribers {
		select {
		case ch <- entry:
		default:
			// A slow subscriber misses entries rather than blocking logging;
			// it can reload the buffer.
		}
	}
}

// Since returns buffered entries with an id above after.
func (h *Hub) Since(after uint64) []Entry {
	h.mu.Lock()
	defer h.mu.Unlock()
	out := make([]Entry, 0, len(h.entries))
	for _, entry := range h.entries {
		if entry.ID > after {
			out = append(out, entry)
		}
	}
	return out
}

// Subscribe returns a channel of new entries and a function that ends the
// subscription.
func (h *Hub) Subscribe() (<-chan Entry, func()) {
	ch := make(chan Entry, 256)
	h.mu.Lock()
	h.subscribers[ch] = struct{}{}
	h.mu.Unlock()
	return ch, func() {
		h.mu.Lock()
		delete(h.subscribers, ch)
		h.mu.Unlock()
	}
}
