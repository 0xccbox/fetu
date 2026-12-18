package main

import (
	"encoding/json"
	"strings"
	"testing"
)

func decodeTunPolicy(t *testing.T, raw string) map[string]any {
	t.Helper()
	var config map[string]any
	if err := json.Unmarshal([]byte(raw), &config); err != nil {
		t.Fatal(err)
	}
	enforceLinuxTun(config, true)
	return config
}

func TestLinuxTunDropsIPv6WhenDisabled(t *testing.T) {
	config := decodeTunPolicy(t, `{
		"inbounds":[{"type":"tun","tag":"tun-in","auto_route":true,
			"address":["172.31.250.1/30","fdfe:dcba:9877::1/126"],
			"route_address":["0.0.0.0/1","128.0.0.0/1","::/1","8000::/1"],
			"route_exclude_address":["192.168.1.0/24","fc00::/7"]}],
		"route":{"rules":[{"ip_is_private":true,"outbound":"direct"}],"final":"proxy"}
	}`)
	tun := config["inbounds"].([]any)[0].(map[string]any)
	address := tunStringList(tun["address"])
	if len(address) != 1 || address[0] != "172.31.250.1/30" {
		t.Fatalf("IPv6 address must be removed: %v", address)
	}
	routes := tunStringList(tun["route_address"])
	if len(routes) != 2 {
		t.Fatalf("IPv6 routes must be removed: %v", routes)
	}
	for _, value := range append(address, routes...) {
		if strings.Contains(value, ":") {
			t.Fatalf("IPv6 prefix survived: %q", value)
		}
	}
	if tun["strict_route"] != true {
		t.Fatalf("strict_route must be enabled on Linux")
	}
}

func TestLinuxTunExcludesPrivateNetworksOnlyWithBypassLocal(t *testing.T) {
	config := decodeTunPolicy(t, `{
		"inbounds":[{"type":"tun","tag":"tun-in","address":["172.31.250.1/30"]}],
		"route":{"rules":[{"ip_is_private":true,"outbound":"direct"}],"final":"proxy"}
	}`)
	tun := config["inbounds"].([]any)[0].(map[string]any)
	excluded := tunStringList(tun["route_exclude_address"])
	if len(excluded) == 0 {
		t.Fatal("private networks must be excluded when local bypass is enabled")
	}
	joined := strings.Join(excluded, ",")
	for _, cidr := range []string{"10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16"} {
		if !strings.Contains(joined, cidr) {
			t.Fatalf("missing %s in %v", cidr, excluded)
		}
	}
	for _, value := range excluded {
		if strings.Contains(value, ":") {
			t.Fatalf("IPv6 exclusion must be removed when IPv6 is disabled: %q", value)
		}
	}

	strict := decodeTunPolicy(t, `{
		"inbounds":[{"type":"tun","tag":"tun-in","address":["172.31.250.1/30"]}],
		"route":{"rules":[{"ip_is_private":true,"action":"reject"}],"final":"proxy"}
	}`)
	strictTun := strict["inbounds"].([]any)[0].(map[string]any)
	if _, exists := strictTun["route_exclude_address"]; exists {
		t.Fatal("strict isolation must not exclude private networks")
	}
}

func TestLinuxTunKeepsIPv6WhenEnabled(t *testing.T) {
	var config map[string]any
	if err := json.Unmarshal([]byte(`{
		"inbounds":[{"type":"tun","tag":"tun-in",
			"address":["172.31.250.1/30","fdfe:dcba:9877::1/126"],
			"route_address":["0.0.0.0/1","::/1"]}],
		"route":{"rules":[{"ip_is_private":true,"outbound":"direct"}]}
	}`), &config); err != nil {
		t.Fatal(err)
	}
	enforceLinuxTun(config, false)
	tun := config["inbounds"].([]any)[0].(map[string]any)
	if len(tunStringList(tun["address"])) != 2 || len(tunStringList(tun["route_address"])) != 2 {
		t.Fatalf("IPv6 must stay when enabled: %v", tun)
	}
	joined := strings.Join(tunStringList(tun["route_exclude_address"]), ",")
	if !strings.Contains(joined, "fc00::/7") {
		t.Fatalf("IPv6 private exclude missing: %v", joined)
	}
}
