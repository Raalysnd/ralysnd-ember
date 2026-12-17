package config

import "testing"

// Low: listen validation checks the port.
func TestValidateListenPort(t *testing.T) {
	for _, addr := range []string{"127.0.0.1:99999", "127.0.0.1:-1", "127.0.0.1:http", "127.0.0.1:"} {
		if err := validateListen("proxy.listen", addr); err == nil {
			t.Errorf("%q accepted", addr)
		}
	}
	for _, addr := range []string{"127.0.0.1:10810", "0.0.0.0:0", "[::1]:10820", "localhost:10820"} {
		if err := validateListen("proxy.listen", addr); err != nil {
			t.Errorf("%q refused: %v", addr, err)
		}
	}
}
