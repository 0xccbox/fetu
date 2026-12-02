package main

import (
	"encoding/json"
	"runtime"
	"strings"
	"testing"
)

const validConfig = `{
 "log":{"level":"info"},
 "dns":{"servers":[{"type":"https","tag":"r","server":"1.1.1.1","detour":"proxy"},{"type":"local","tag":"b"}],"final":"r"},
 "inbounds":[{"type":"tun","tag":"t","address":["172.31.250.1/30"],"auto_route":true}],
 "outbounds":[{"type":"hysteria2","tag":"proxy","server":"h","server_port":443,"password":"p"},{"type":"direct","tag":"direct"}],
 "route":{"rules":[{"action":"sniff"}],"final":"proxy"},
 "experimental":{"clash_api":{"external_controller":"0.0.0.0:9090"}}
}`

func TestValidateAcceptsClientConfig(t *testing.T) {
	config, err := validateConfig([]byte(validConfig))
	if err != nil {
		t.Fatalf("expected valid config: %v", err)
	}
	if _, has := config["experimental"]; has {
		t.Fatal("client-supplied experimental block must be dropped")
	}
}

func TestValidateRejects(t *testing.T) {
	cases := map[string]string{
		"empty":            ``,
		"not json":         `{`,
		"unknown top key":  `{"inbounds":[{"type":"tun"}],"foo":1}`,
		"no inbounds":      `{"outbounds":[]}`,
		"mixed inbound":    `{"inbounds":[{"type":"mixed","listen":"0.0.0.0","listen_port":1080}]}`,
		"unknown outbound": `{"inbounds":[{"type":"tun"}],"outbounds":[{"type":"wireguard-exec"}]}`,
		"plugin":           `{"inbounds":[{"type":"tun"}],"outbounds":[{"type":"shadowsocks","plugin":"/tmp/x.exe"}]}`,
		"cache file":       `{"inbounds":[{"type":"tun"}],"experimental":{"cache_file":{"path":"C:/x"}}}`,
		"log output":       `{"inbounds":[{"type":"tun"}],"log":{"output":"C:/Windows/x.log"}}`,
		"remote rule_set":  `{"inbounds":[{"type":"tun"}],"route":{"rule_set":[{"type":"remote","url":"http://x"}]}}`,
		"relative srs":     `{"inbounds":[{"type":"tun"}],"route":{"rule_set":[{"type":"local","format":"binary","path":"a.srs"}]}}`,
		"traversal srs":    `{"inbounds":[{"type":"tun"}],"route":{"rule_set":[{"type":"local","format":"binary","path":"/a/../etc/x.srs"}]}}`,
		"non srs":          `{"inbounds":[{"type":"tun"}],"route":{"rule_set":[{"type":"local","format":"binary","path":"/etc/passwd"}]}}`,
		"dns bad type":     `{"inbounds":[{"type":"tun"}],"dns":{"servers":[{"type":"fakeip"}]}}`,
		"tls cert path":    `{"inbounds":[{"type":"tun"}],"outbounds":[{"type":"http","tls":{"certificate_path":"/x"}}]}`,
	}
	for name, input := range cases {
		t.Run(name, func(t *testing.T) {
			if _, err := validateConfig([]byte(input)); err == nil {
				t.Fatalf("config %q must be rejected", name)
			}
		})
	}
}

func TestValidateAcceptsLocalSrs(t *testing.T) {
	path := "/var/lib/fetu/x.srs"
	if runtime.GOOS == "windows" {
		path = `C:\\ProgramData\\Fetu\\x.srs`
	}
	input := `{"inbounds":[{"type":"tun"}],"route":{"rule_set":[{"type":"local","tag":"x","format":"binary","path":"` + path + `"}]}}`
	if _, err := validateConfig([]byte(input)); err != nil {
		t.Fatalf("local srs must be accepted: %v", err)
	}
}

func TestValidateAcceptsAnyTlsOutbound(t *testing.T) {
	input := `{"inbounds":[{"type":"tun","tag":"t","address":["172.31.250.1/30"],"auto_route":true}],"outbounds":[{"type":"anytls","tag":"proxy","server":"example.com","server_port":443,"password":"pw","tls":{"enabled":true,"server_name":"example.com"}},{"type":"direct","tag":"direct"}]}`
	if _, err := validateConfig([]byte(input)); err != nil {
		t.Fatalf("anytls outbound must be accepted: %v", err)
	}
}

func TestValidateRejectsOversize(t *testing.T) {
	big := `{"inbounds":[{"type":"tun"}],"x":"` + strings.Repeat("a", maxConfigBytes) + `"}`
	if _, err := validateConfig([]byte(big)); err == nil {
		t.Fatal("oversized config must be rejected")
	}
}

func TestValidatedConfigRoundTrips(t *testing.T) {
	config, err := validateConfig([]byte(validConfig))
	if err != nil {
		t.Fatal(err)
	}
	if _, err := json.Marshal(config); err != nil {
		t.Fatalf("config must marshal: %v", err)
	}
}
