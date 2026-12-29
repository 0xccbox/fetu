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

func TestValidateAcceptsCompatibilityOutbounds(t *testing.T) {
	const tun = `"inbounds":[{"type":"tun","tag":"t","address":["172.31.250.1/30"],"auto_route":true}]`
	cases := map[string]string{
		"vmess": `{"type":"vmess","tag":"proxy","server":"example.com","server_port":443,"uuid":"u","security":"auto"}`,
		"tuic":  `{"type":"tuic","tag":"proxy","server":"example.com","server_port":443,"uuid":"u","password":"p","tls":{"enabled":true,"alpn":["h3"]}}`,
		"shadowtls": `{"type":"shadowsocks","tag":"proxy","server":"example.com","server_port":443,"method":"aes-128-gcm","password":"p","detour":"proxy-shadowtls"},` +
			`{"type":"shadowtls","tag":"proxy-shadowtls","server":"example.com","server_port":443,"version":3,"password":"p","tls":{"enabled":true}}`,
	}
	for name, outbound := range cases {
		input := `{` + tun + `,"outbounds":[` + outbound + `,{"type":"direct","tag":"direct"}]}`
		if _, err := validateConfig([]byte(input)); err != nil {
			t.Fatalf("%s outbound must be accepted: %v", name, err)
		}
	}
}

func TestValidateAcceptsTrustTunnelAndMasqueOutbounds(t *testing.T) {
	const tun = `"inbounds":[{"type":"tun","tag":"t","address":["172.31.250.1/30"],"auto_route":true}]`
	cases := map[string]string{
		"trusttunnel": `{"type":"trusttunnel","tag":"proxy","server":"vpn.example.com","server_port":443,"username":"u","password":"p","tls":{"enabled":true,"server_name":"vpn.example.com","utls":{"enabled":true,"fingerprint":"chrome"}}}`,
		"masque":      `{"type":"masque","tag":"proxy","server":"masque.example.com","server_port":443,"profile":"cloudflare","vhttp":"h3","private_key":"k","public_key":"p","ip":"172.16.0.2","tls":{"enabled":true,"server_name":"www.microsoft.com"}}`,
	}
	for name, outbound := range cases {
		input := `{` + tun + `,"outbounds":[` + outbound + `,{"type":"direct","tag":"direct"}]}`
		if _, err := validateConfig([]byte(input)); err != nil {
			t.Fatalf("%s outbound must be accepted: %v", name, err)
		}
	}
}

func TestValidateAcceptsWireGuardEndpoint(t *testing.T) {
	input := `{"inbounds":[{"type":"tun","tag":"t","address":["172.31.250.1/30"],"auto_route":true}],"endpoints":[{"type":"wireguard","tag":"proxy","address":["10.0.0.2/32"],"private_key":"k","peers":[{"address":"example.com","port":51820,"public_key":"p","allowed_ips":["0.0.0.0/0"]}]}],"outbounds":[{"type":"direct","tag":"direct"}]}`
	if _, err := validateConfig([]byte(input)); err != nil {
		t.Fatalf("wireguard endpoint must be accepted: %v", err)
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

func TestRejectsTrailingJSON(t *testing.T) {
	for _, tail := range []string{"{}", "null", "x"} {
		if _, err := validateConfig([]byte(validConfig + tail)); err == nil {
			t.Fatal("accepted trailing data")
		}
	}
}

func TestEnforceWindowsTunPreservesMTUAndRoutesBothFamilies(t *testing.T) {
	var config map[string]any
	err := json.Unmarshal([]byte(`{"inbounds":[{"type":"tun","tag":"tun-in","stack":"gvisor","mtu":1350,"auto_route":false,"route_address":[],"route_exclude_address":["0.0.0.0/0"],"interface_name":"unrelated"}]}`), &config)
	if err != nil {
		t.Fatal(err)
	}
	if err := enforceWindowsTun(config, false); err != nil {
		t.Fatal(err)
	}
	tun := config["inbounds"].([]any)[0].(map[string]any)
	if tun["auto_route"] != true || tun["strict_route"] != false || tun["interface_name"] != defaultTunAlias || tun["mtu"] != float64(1350) || tun["stack"] != "gvisor" || tun["tag"] != "tun-in" {
		t.Fatalf("unexpected tun policy: %v", tun)
	}
	if _, found := tun["route_exclude_address"]; found || len(tun["route_address"].([]string)) != 4 {
		t.Fatalf("Windows tun routes are not protected: %v", tun)
	}
}
