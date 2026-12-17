package main

import (
	"encoding/json"
	"errors"
	"fmt"
	"strconv"

	"github.com/armanlife/firefox-vpn-client/core/internal/tunservice"
)

// runPlatform runs the commands an update and an uninstall from inside the
// service leave behind: "restart-service" and "cleanup", plus
// "ownership", the read-only classification the host asks before
// it stops or starts the TUN service (REPAIR 2092, B-M1).
func runPlatform(command string, args []string) int {
	switch command {
	case "ownership":
		if len(args) != 0 {
			return exitUsage
		}
		// One JSON line on stdout:
		// {"ownership":"absent|ember|legacy-ember|foreign","binary":"…"}
		// Exit 0 whenever the classification succeeded, foreign
		// included; the host must touch nothing on "foreign",
		// on a non-zero exit, or on unparseable output.
		ownership, binary, err := tunservice.ServiceOwnership()
		if err != nil {
			return fail(err)
		}
		out, err := json.Marshal(map[string]string{
			"ownership": ownership,
			"binary":    binary,
		})
		if err != nil {
			return fail(err)
		}
		fmt.Println(string(out))
	case "restart-service":
		pid, err := pidArg(args)
		if err != nil {
			return exitUsage
		}
		if err := tunservice.RestartService(pid); err != nil {
			return fail(err)
		}
	case "cleanup":
		pid, err := pidArg(args)
		if err != nil || len(args) != 2 {
			return exitUsage
		}
		if err := tunservice.Cleanup(pid, args[1]); err != nil {
			return fail(err)
		}
	default:
		usage()
	}
	return 0
}

func pidArg(args []string) (int, error) {
	if len(args) == 0 {
		return 0, errors.New("no process id")
	}
	return strconv.Atoi(args[0])
}
