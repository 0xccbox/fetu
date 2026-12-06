package main

import (
	"encoding/json"
	"net/http"
	"strings"
	"testing"
	"time"
)

type stubKillSwitch struct {
	armed       bool
	unsupported bool
	armCalls    int
	disarmCalls int
	lastAlias   string
	lastLAN     bool
}

func (s *stubKillSwitch) Arm(_ string, tunAlias string, allowLAN bool) error {
	s.armed = true
	s.armCalls++
	s.lastAlias = tunAlias
	s.lastLAN = allowLAN
	return nil
}

func (s *stubKillSwitch) RefreshTun(tunAlias string) error {
	s.lastAlias = tunAlias
	return nil
}

func (s *stubKillSwitch) Disarm() error {
	s.armed = false
	s.disarmCalls++
	return nil
}

func (s *stubKillSwitch) IsArmed() bool { return s.armed }

func (s *stubKillSwitch) Supported() bool { return !s.unsupported }

type stubProber struct {
	supported bool
	ok        bool
}

func (p stubProber) ProbeTCP(string, int, time.Duration) (bool, bool) {
	return p.supported, p.ok
}

func TestClassifyCoreLogLineSanitizesUserData(t *testing.T) {
	cases := []struct {
		line string
		want string
	}{
		{"ERROR: connect 203.0.113.55:443 i/o timeout", "core_warn:handshake_timeout"},
		{"WARN tls handshake for secret.example.org failed: x509 certificate", "core_warn:tls_error"},
		{"FATAL error: invalid uuid 12345678", "core_warn:auth_failed"},
		{"ERROR read tcp: connection reset by peer 198.51.100.7", "core_warn:connection_reset"},
		{"WARN outbound: network is unreachable", "core_warn:network_unreachable"},
		{"INFO connection started cleanly", ""},
	}
	for _, tc := range cases {
		got := classifyCoreLogLine(tc.line)
		if got != tc.want {
			t.Fatalf("classifyCoreLogLine(%q) = %q, want %q", tc.line, got, tc.want)
		}
		if strings.Contains(got, "203.0.113") || strings.Contains(got, "secret.example.org") {
			t.Fatalf("classified token leaked sensitive data: %q", got)
		}
	}
}

func TestSupervisorKeepsKillSwitchOnCrashUntilDisarmed(t *testing.T) {
	h := newHarness(t)
	ks := &stubKillSwitch{}
	h.sup.killSwitch = ks

	on := true
	if err := h.sup.connectWithOptions([]byte(validConfig), &on); err != nil {
		t.Fatalf("connectWithOptions: %v", err)
	}
	if !ks.armed || ks.armCalls != 1 {
		t.Fatalf("expected kill switch armed on connect, got armed=%v calls=%d", ks.armed, ks.armCalls)
	}

	// Имитируем внезапное падение sing-box: Kill Switch обязан оставаться активным!
	h.started[0].crash()
	deadline := time.Now().Add(time.Second)
	for time.Now().Before(deadline) {
		if h.sup.snapshot().Status == statusError {
			break
		}
		time.Sleep(5 * time.Millisecond)
	}
	snap := h.sup.snapshot()
	if snap.Status != statusError || !snap.KillSwitchActive || !ks.armed {
		t.Fatalf("expected error + active kill switch after crash, got %+v ks.armed=%v", snap, ks.armed)
	}

	// Выключение Kill Switch через API снимает блокировку и очищает error.
	if err := h.sup.setKillSwitch(false); err != nil {
		t.Fatalf("setKillSwitch(false): %v", err)
	}
	snap = h.sup.snapshot()
	if ks.armed || snap.KillSwitchActive || snap.Status != statusDisconnected {
		t.Fatalf("expected disarmed + disconnected, got %+v ks.armed=%v", snap, ks.armed)
	}
}

func TestAPIKillSwitchAndProbeEndpoints(t *testing.T) {
	handler, h := newTestAPI(t)
	ks := &stubKillSwitch{}
	h.sup.killSwitch = ks
	h.sup.prober = stubProber{supported: true, ok: true}

	rec := do(handler, "POST", "/v1/killswitch", `{"enabled":true}`, nil)
	if rec.Code != http.StatusOK {
		t.Fatalf("POST /v1/killswitch = %d: %s", rec.Code, rec.Body.String())
	}
	if !ks.armed {
		t.Fatal("expected kill switch armed via API")
	}

	rec = do(handler, "POST", "/v1/probe", `{"host":"198.51.100.1","port":443,"timeoutMs":1500}`, nil)
	if rec.Code != http.StatusOK {
		t.Fatalf("POST /v1/probe = %d: %s", rec.Code, rec.Body.String())
	}
	var probeResp map[string]any
	if err := json.Unmarshal(rec.Body.Bytes(), &probeResp); err != nil {
		t.Fatal(err)
	}
	if probeResp["supported"] != true || probeResp["ok"] != true {
		t.Fatalf("unexpected probe response: %v", probeResp)
	}

	bad := do(handler, "POST", "/v1/probe", `{"host":"","port":0}`, nil)
	if bad.Code != http.StatusBadRequest {
		t.Fatalf("expected 400 for invalid probe args, got %d", bad.Code)
	}

	// POST /v1/killswitch c hold=true гасит ядро, держит WFP и ставит error.
	on := true
	if err := h.sup.connectWithOptions([]byte(validConfig), &on); err != nil {
		t.Fatalf("connect: %v", err)
	}
	holdRec := do(handler, "POST", "/v1/killswitch", `{"enabled":true,"hold":true}`, nil)
	if holdRec.Code != http.StatusOK {
		t.Fatalf("POST /v1/killswitch hold = %d: %s", holdRec.Code, holdRec.Body.String())
	}
	snap := h.sup.snapshot()
	if snap.Status != statusError || !snap.KillSwitchActive || snap.Error != errCodeKillSwitch {
		t.Fatalf("expected kill_switch_active hold, got %+v", snap)
	}
}

func TestExtractTunPolicyDeniesLANByDefault(t *testing.T) {
	var cfgNoLAN map[string]any
	_ = json.Unmarshal([]byte(`{"inbounds":[{"type":"tun","interface_name":"FetuTest"}],"route":{"rules":[{"action":"sniff"}]}}`), &cfgNoLAN)
	alias, allowLAN := extractTunPolicy(cfgNoLAN)
	if alias != "FetuTest" || allowLAN {
		t.Fatalf("expected allowLAN=false when private direct absent, got alias=%q allowLAN=%v", alias, allowLAN)
	}

	var cfgWithLAN map[string]any
	_ = json.Unmarshal([]byte(`{"inbounds":[{"type":"tun"}],"route":{"rules":[{"ip_is_private":true,"outbound":"direct"}]}}`), &cfgWithLAN)
	_, allowWithRule := extractTunPolicy(cfgWithLAN)
	if !allowWithRule {
		t.Fatal("expected allowLAN=true when ip_is_private->direct rule exists")
	}
}
