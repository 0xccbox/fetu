package main

import (
	"bytes"
	"encoding/json"
	"io"
	"net"
	"net/netip"
	"strconv"
	"strings"
)

// shoesProxyHop is the client-only subset emitted by ShoesTransportBuilder.
// The service owns the listener, authentication, and routing of the first hop.
type shoesProxyHop struct {
	Address  string         `json:"address"`
	Protocol *shoesProtocol `json:"protocol"`
	QUIC     *shoesQUIC     `json:"quic_settings,omitempty"`
}

type shoesProtocol struct {
	Type         string         `json:"type"`
	Protocol     *shoesProtocol `json:"protocol,omitempty"`
	SNI          string         `json:"sni_hostname,omitempty"`
	Verify       *bool          `json:"verify,omitempty"`
	ALPN         []string       `json:"alpn_protocols,omitempty"`
	Vision       bool           `json:"vision,omitempty"`
	Password     *string        `json:"password,omitempty"`
	Username     string         `json:"username,omitempty"`
	UserID       string         `json:"user_id,omitempty"`
	UUID         string         `json:"uuid,omitempty"`
	Cipher       string         `json:"cipher,omitempty"`
	PublicKey    string         `json:"public_key,omitempty"`
	ShortID      *string        `json:"short_id,omitempty"`
	UDPEnabled   bool           `json:"udp_enabled,omitempty"`
	UDPRelayMode string         `json:"udp_relay_mode,omitempty"`
	Padding      bool           `json:"padding,omitempty"`
	Obfs         *shoesObfs     `json:"obfs,omitempty"`
	Hopping      *shoesHopping  `json:"hopping,omitempty"`
	IdleCheck    *uint32        `json:"idle_session_check_interval_secs,omitempty"`
	IdleTimeout  *uint32        `json:"idle_session_timeout_secs,omitempty"`
	MinIdle      *uint32        `json:"min_idle_session,omitempty"`
	Path         string         `json:"path,omitempty"`
	MatchingPath string         `json:"matching_path,omitempty"`
	Host         string         `json:"host,omitempty"`
	Mode         string         `json:"mode,omitempty"`
	HTTPVersion  string         `json:"http_version,omitempty"`
}

type shoesQUIC struct {
	SNI    string   `json:"sni_hostname,omitempty"`
	Verify *bool    `json:"verify,omitempty"`
	ALPN   []string `json:"alpn_protocols,omitempty"`
}

type shoesObfs struct {
	Type     string `json:"type"`
	Password string `json:"password"`
}

type shoesHopping struct {
	Ports        string  `json:"ports"`
	IntervalSecs *uint32 `json:"interval_secs,omitempty"`
}

func parseShoesProxyChain(raw []byte) ([]shoesProxyHop, error) {
	if len(raw) == 0 || len(raw) > maxConfigBytes {
		return nil, errInvalidConfig
	}
	var chain []shoesProxyHop
	decoder := json.NewDecoder(bytes.NewReader(raw))
	decoder.DisallowUnknownFields()
	if decoder.Decode(&chain) != nil || len(chain) == 0 || len(chain) > 2 || decoder.Decode(new(any)) != io.EOF {
		return nil, errInvalidConfig
	}
	for _, hop := range chain {
		if _, _, ok := splitShoesAddress(hop.Address); !ok || !validShoesProtocol(hop.Protocol, 0) {
			return nil, errInvalidConfig
		}
	}
	return chain, nil
}

func splitShoesAddress(address string) (string, string, bool) {
	host, port, err := net.SplitHostPort(address)
	if err != nil || host == "" || strings.ContainsAny(host, " \\%/@\t\r\n") {
		return "", "", false
	}
	portNumber, err := strconv.ParseUint(port, 10, 16)
	return host, port, err == nil && portNumber != 0
}

func validShoesProtocol(protocol *shoesProtocol, depth int) bool {
	if protocol == nil || depth > 3 {
		return false
	}
	switch protocol.Type {
	case "tls", "reality", "shadowtls", "ws", "xhttp":
		return validShoesProtocol(protocol.Protocol, depth+1)
	case "anytls", "hysteria2", "naiveproxy", "shadowsocks", "tuic", "vless", "vmess":
		return protocol.Protocol == nil
	default:
		return false
	}
}

type shoesDesktopProfile struct {
	Chain           json.RawMessage  `json:"chain"`
	PrimaryDNS      shoesDNSUpstream `json:"primaryDns"`
	BackupDNS       shoesDNSUpstream `json:"backupDns"`
	IPv6Enabled     bool             `json:"ipv6Enabled"`
	StrictIsolation bool             `json:"strictIsolation"`
	BlockStun       bool             `json:"blockStun"`
	BlockStunPorts  bool             `json:"blockStunPorts"`
	chain           []shoesProxyHop
}

func parseShoesDesktopProfile(raw []byte) (shoesDesktopProfile, error) {
	var profile shoesDesktopProfile
	if len(raw) == 0 || len(raw) > maxConfigBytes {
		return profile, errInvalidConfig
	}
	decoder := json.NewDecoder(bytes.NewReader(raw))
	decoder.DisallowUnknownFields()
	if decoder.Decode(&profile) != nil || decoder.Decode(new(any)) != io.EOF {
		return profile, errInvalidConfig
	}
	chain, err := parseShoesProxyChain(profile.Chain)
	if err != nil {
		return profile, err
	}
	for _, upstream := range []shoesDNSUpstream{profile.PrimaryDNS, profile.BackupDNS} {
		if upstream == (shoesDNSUpstream{}) {
			continue
		}
		endpoint, err := parseShoesDNSEndpoint(upstream)
		if err != nil {
			return profile, errInvalidConfig
		}
		host, _, err := net.SplitHostPort(endpoint.target)
		if err != nil {
			return profile, errInvalidConfig
		}
		ip, err := netip.ParseAddr(host)
		if err != nil || ip.Zone() != "" || !ip.Unmap().IsGlobalUnicast() ||
			(!profile.IPv6Enabled && ip.Unmap().Is6()) {
			return profile, errInvalidConfig
		}
	}
	profile.chain, profile.Chain = chain, nil
	return profile, nil
}

func (p shoesDesktopProfile) blockRules() []map[string]any {
	rules := make([]map[string]any, 0, 5)
	block := func(conditions map[string]any) {
		rules = append(rules, map[string]any{"conditions": conditions, "action": "block"})
	}
	if p.BlockStun || p.StrictIsolation {
		block(map[string]any{"all": []map[string]any{{"network": "udp"}, {"protocol": []string{"stun", "dtls"}}}})
	}
	if p.BlockStunPorts || p.StrictIsolation {
		block(map[string]any{"all": []map[string]any{{"network": "udp"}, {"destination_port": []int{3478, 5349}}}})
		block(map[string]any{"all": []map[string]any{{"network": "udp"}, {"destination_port_range": []string{"19302:19305"}}}})
	}
	if p.StrictIsolation {
		block(map[string]any{"ip_cidr": []string{"10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16", "169.254.0.0/16", "100.64.0.0/10", "127.0.0.0/8", "fe80::/10", "fc00::/7", "::1/128"}})
	}
	if !p.IPv6Enabled {
		block(map[string]any{"ip_cidr": []string{"::/0"}})
	}
	return rules
}

// renderShoesProxyConfig uses JSON, a subset of YAML, to keep network input
// within typed fields. A numeric first hop lets the service route it outside
// the TUN without accidentally allowing direct user traffic.
func renderShoesProxyConfig(chain []shoesProxyHop, firstIP netip.Addr, listenPort uint16, username, password string, identity shoesLoopbackIdentity, blocks ...map[string]any) ([]byte, error) {
	if len(chain) == 0 || !firstIP.IsValid() || firstIP.Zone() != "" || listenPort == 0 ||
		len(username) == 0 || len(username) > 255 || len(password) == 0 || len(password) > 255 ||
		len(identity.certPEM) == 0 || len(identity.keyPEM) == 0 {
		return nil, errInvalidConfig
	}
	_, firstPort, ok := splitShoesAddress(chain[0].Address)
	if !ok {
		return nil, errInvalidConfig
	}
	pinned := append([]shoesProxyHop(nil), chain...)
	pinned[0].Address = net.JoinHostPort(firstIP.Unmap().String(), firstPort)

	rules := append(append([]map[string]any(nil), blocks...), map[string]any{
		"masks": []string{"0.0.0.0/0", "::/0"}, "action": "allow", "client_chain": pinned,
	})
	const certName, keyName = "fetu-loopback-cert", "fetu-loopback-key"
	return json.Marshal([]map[string]any{
		{"pem": certName, "data": string(identity.certPEM)},
		{"pem": keyName, "data": string(identity.keyPEM)},
		{
			"address": net.JoinHostPort(clashHost, strconv.Itoa(int(listenPort))),
			"protocol": map[string]any{
				"type": "tls",
				"tls_targets": map[string]any{
					shoesLoopbackName: map[string]any{
						"cert": certName, "key": keyName,
						"protocol": map[string]any{
							"type": "socks", "username": username, "password": password, "udp_enabled": true,
						},
					},
				},
			},
			"sniff": true,
			"rules": rules,
		},
	})
}
