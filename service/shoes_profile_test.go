package main

import (
	"bytes"
	"encoding/json"
	"net/netip"
	"os"
	"os/exec"
	"testing"
)

func TestShoesProxyConfigUsesOnlyServiceListenerAndPinnedFirstHop(t *testing.T) {
	raw := []byte(`[
		{"address":"entry.example:443","protocol":{"type":"tls","sni_hostname":"entry.example","protocol":{"type":"anytls","password":"sample-password","udp_enabled":true}}},
		{"address":"exit.example:443","protocol":{"type":"reality","sni_hostname":"exit.example","public_key":"sample-key","protocol":{"type":"vless","user_id":"00000000-0000-4000-8000-000000000000"}}}
	]`)
	chain, err := parseShoesProxyChain(raw)
	if err != nil {
		t.Fatal(err)
	}
	pinned := netip.MustParseAddr("2001:db8::10")
	identity, err := newShoesLoopbackIdentity()
	if err != nil {
		t.Fatal(err)
	}
	payload, err := renderShoesProxyConfig(chain, pinned, 35000, "fetu", "test-session-secret", identity)
	if err != nil {
		t.Fatal(err)
	}
	var records []struct {
		PEM      string `json:"pem"`
		Data     string `json:"data"`
		Address  string `json:"address"`
		Protocol struct {
			Type    string `json:"type"`
			Targets map[string]struct {
				Cert     string `json:"cert"`
				Key      string `json:"key"`
				Protocol struct {
					Type     string `json:"type"`
					Username string `json:"username"`
					Password string `json:"password"`
				} `json:"protocol"`
			} `json:"tls_targets"`
		} `json:"protocol"`
		Rules []struct {
			Masks  []string        `json:"masks"`
			Action string          `json:"action"`
			Chain  []shoesProxyHop `json:"client_chain"`
		} `json:"rules"`
	}
	if err := json.Unmarshal(payload, &records); err != nil {
		t.Fatal(err)
	}
	if len(records) != 3 || records[0].Data == "" || records[1].Data == "" {
		t.Fatal("expected an in-memory certificate and key plus one listener")
	}
	listener := records[2]
	target := listener.Protocol.Targets[shoesLoopbackName]
	if listener.Address != "127.0.0.1:35000" || listener.Protocol.Type != "tls" || len(listener.Protocol.Targets) != 1 || target.Cert != records[0].PEM || target.Key != records[1].PEM || target.Protocol.Type != "socks" || target.Protocol.Username != "fetu" || target.Protocol.Password != "test-session-secret" {
		t.Fatal("expected exactly one service-owned authenticated TLS loopback listener")
	}
	if len(listener.Rules) != 1 || len(listener.Rules[0].Chain) != 2 || len(listener.Rules[0].Masks) != 2 || listener.Rules[0].Action != "allow" {
		t.Fatal("expected one explicit two-hop IPv4/IPv6 proxy rule")
	}
	hops := listener.Rules[0].Chain
	if hops[0].Address != "[2001:db8::10]:443" || hops[0].Protocol.SNI != "entry.example" || hops[1].Address != "exit.example:443" || chain[0].Address != "entry.example:443" {
		t.Fatal("the first hop must be pinned without changing its TLS name or the next hop")
	}
}

func TestShoesDesktopProfileWithNativeValidator(t *testing.T) {
	executable := os.Getenv("FETU_TEST_SHOES_EXE")
	if executable == "" {
		t.Skip("set FETU_TEST_SHOES_EXE to the built desktop worker")
	}
	profile, err := parseShoesDesktopProfile([]byte(`{
		"chain":[{"address":"192.0.2.1:443","protocol":{"type":"tls","sni_hostname":"entry.example","protocol":{"type":"anytls","password":"fixture-password","udp_enabled":true}}}],
		"primaryDns":{"url":"https://dns.example/dns-query","bootstrapIp":"192.0.2.53"},
		"strictIsolation":true,"blockStun":true,"blockStunPorts":true
	}`))
	if err != nil {
		t.Fatal(err)
	}
	identity, err := newShoesLoopbackIdentity()
	if err != nil {
		t.Fatal(err)
	}
	payload, err := renderShoesProxyConfig(profile.chain, netip.MustParseAddr("192.0.2.1"), 35000,
		shoesProxyUser, "fixture-auth-password", identity, profile.blockRules()...)
	if err != nil {
		t.Fatal(err)
	}
	command := exec.CommandContext(t.Context(), executable, "check", "--stdin")
	command.Stdin = bytes.NewReader(payload)
	if output, err := command.CombinedOutput(); err != nil || string(bytes.TrimSpace(output)) != "Configuration valid" {
		t.Fatalf("native profile validation failed: %v (%s)", err, output)
	}
}

func TestShoesProxyChainRejectsOptionsOutsideClientProfile(t *testing.T) {
	inputs := map[string]string{
		"empty":                 `[]`,
		"listener":              `{"address":"0.0.0.0:1080","protocol":{"type":"socks"}}`,
		"direct":                `[{"address":"entry.example:443","protocol":{"type":"direct"}}]`,
		"missing wrapper inner": `[{"address":"entry.example:443","protocol":{"type":"tls","sni_hostname":"entry.example"}}]`,
		"nested local file":     `[{"address":"entry.example:443","protocol":{"type":"tls","protocol":{"type":"anytls","password":"dummy","certificate_path":"some-file.pem"}}}]`,
		"extra hop field":       `[{"address":"entry.example:443","bind_interface":"Ethernet","protocol":{"type":"anytls","password":"dummy"}}]`,
		"extra input":           `[{"address":"entry.example:443","protocol":{"type":"anytls","password":"dummy"}}] {}`,
		"invalid port":          `[{"address":"entry.example:0","protocol":{"type":"anytls","password":"dummy"}}]`,
		"remote path":           `[{"address":"http://entry.example:443","protocol":{"type":"anytls","password":"dummy"}}]`,
		"missing hop":           `[null]`,
	}
	for name, input := range inputs {
		t.Run(name, func(t *testing.T) {
			if _, err := parseShoesProxyChain([]byte(input)); err == nil {
				t.Fatal("unexpectedly accepted an invalid proxy profile")
			}
		})
	}
}
