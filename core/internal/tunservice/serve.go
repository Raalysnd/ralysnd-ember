package tunservice

import (
	"errors"
	"net"
	"time"

	"github.com/armanlife/firefox-vpn-client/core/internal/logx"
	"github.com/armanlife/firefox-vpn-client/core/internal/tunapi"
)

// serve listens on the service's channel for the users that users names,
// again after a failure, until the server closes. onReady (when set) is
// called once the channel first listens, so the service manager is told
// Running only when the service can actually answer.
func serve(server *Server, users func() []string, onReady ...func()) {
	ready := func() {}
	if len(onReady) > 0 && onReady[0] != nil {
		ready = onReady[0]
	}
	for {
		ln, err := tunapi.Listen(users())
		if err != nil {
			logx.Error("creating the service's channel failed; retrying err=%s", logx.Err(err))
		} else {
			ready()
			ready = func() {}
			if err := server.Serve(ln); err == nil || errors.Is(err, net.ErrClosed) {
				return
			} else {
				logx.Error("the service's channel failed; retrying err=%s", logx.Err(err))
			}
		}
		select {
		case <-server.Ended():
			return
		case <-time.After(5 * time.Second):
		}
	}
}
