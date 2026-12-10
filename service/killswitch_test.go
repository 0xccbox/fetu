package main

import (
	"encoding/json"
	"errors"
	"net/http"
	"runtime"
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
	refreshErr  error
	disarmErr   error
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
	return s.refreshErr
}

func (s *stubKillSwitch) Disarm() error {
	if s.disarmErr != nil {
		return s.disarmErr
	}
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

func TestSupervisorDoesNotReportConnectedAfterWFPRefreshFailure(t *testing.T) {
	h := newHarness(t)
	h.sup.killSwitch = &stubKillSwitch{refreshErr: errors.New("unavailable interface")}
	enabled := true
	if err := h.sup.connectWithOptions([]byte(validConfig), &enabled); !errors.Is(err, errKillSwitchActive) {
		t.Fatalf("connect returned %v", err)
	}
	state := h.sup.snapshot()
	if state.Status != statusError || state.Error != errCodeKillSwitch || !state.KillSwitchActive {
		t.Fatalf("unexpected state after WFP refresh failure: %+v", state)
	}
	if len(h.started) != 1 || !h.started[0].killed {
		t.Fatal("unusable core must be stopped while WFP remains armed")
	}
}

func TestFailedReloadRemovesNewKillSwitchPolicy(t *testing.T) {
	h := newHarness(t)
	ks := &stubKillSwitch{refreshErr: errors.New("no tunnel interface")}
	h.sup.killSwitch = ks
	if err := h.sup.connect([]byte(validConfig)); err != nil {
		t.Fatal(err)
	}
	enabled := true
	if err := h.sup.reloadWithOptions([]byte(validConfig), &enabled); !errors.Is(err, errStartFailed) {
		t.Fatalf("reload returned %v", err)
	}
	state := h.sup.snapshot()
	if state.Status != statusConnected || state.KillSwitchActive || state.KillSwitchEnabled || ks.disarmCalls != 1 {
		t.Fatalf("reload did not restore the previous working session: %+v", state)
	}
}

func TestAPIDisconnectReportsKillSwitchDisarmFailure(t *testing.T) {
	handler, h := newTestAPI(t)
	h.sup.killSwitch = &stubKillSwitch{armed: true, disarmErr: errors.New("WFP unavailable")}
	reply := do(handler, "POST", "/v1/disconnect", "", nil)
	if reply.Code != http.StatusBadGateway || !strings.Contains(reply.Body.String(), errCodeKillSwitch) {
		t.Fatalf("disconnect hid WFP error: %d %s", reply.Code, reply.Body.String())
	}
	if state := h.sup.snapshot(); state.Status != statusError || !state.KillSwitchActive {
		t.Fatalf("disconnect falsely reports release of WFP rules: %+v", state)
	}
}

// tunStrictRoute достаёт strict_route из конфигурации, переданной ядру.
func tunStrictRoute(t *testing.T, payload []byte) bool {
	t.Helper()
	var config map[string]any
	if err := json.Unmarshal(payload, &config); err != nil {
		t.Fatal(err)
	}
	inbounds, ok := config["inbounds"].([]any)
	if !ok || len(inbounds) == 0 {
		t.Fatal("tun inbound missing")
	}
	tun, ok := inbounds[0].(map[string]any)
	if !ok {
		t.Fatal("tun inbound malformed")
	}
	strict, _ := tun["strict_route"].(bool)
	return strict
}

func TestManualKillSwitchKeepsRunningCore(t *testing.T) {
	h := newHarness(t)
	ks := &stubKillSwitch{}
	h.sup.killSwitch = ks
	if err := h.sup.connect([]byte(validConfig)); err != nil {
		t.Fatal(err)
	}
	for _, enabled := range []bool{true, false, true} {
		if err := h.sup.setKillSwitch(enabled); err != nil {
			t.Fatal(err)
		}
		state := h.sup.snapshot()
		if len(h.started) != 1 || h.started[0].killed || state.Status != statusConnected ||
			state.KillSwitchEnabled != enabled || state.KillSwitchActive != enabled {
			t.Fatalf("manual toggle restarted the core or changed state incorrectly: %+v", state)
		}
	}
	if runtime.GOOS == "windows" {
		if err := h.sup.reload([]byte(validConfig)); err != nil {
			t.Fatal(err)
		}
		if len(h.configs) != 2 || !tunStrictRoute(t, h.configs[1]) {
			t.Fatal("next launch must enable strict_route when Kill Switch is enabled")
		}
	}
}

func TestSetKillSwitchNoReloadWhenFlagUnchanged(t *testing.T) {
	h := newHarness(t)
	ks := &stubKillSwitch{}
	h.sup.killSwitch = ks
	enabled := true
	if err := h.sup.connectWithOptions([]byte(validConfig), &enabled); err != nil {
		t.Fatal(err)
	}
	if err := h.sup.setKillSwitch(true); err != nil {
		t.Fatalf("idempotent toggle: %v", err)
	}
	if len(h.started) != 1 || h.started[0].killed {
		t.Fatalf("unchanged flag must not reload the core: starts=%d killed=%v",
			len(h.started), h.started[0].killed)
	}
	if h.sup.snapshot().Status != statusConnected {
		t.Fatalf("status = %s", h.sup.snapshot().Status)
	}
}

// orderRecordingProcess фиксирует порядок остановки ядра относительно WFP.
type orderRecordingProcess struct {
	*fakeProcess
	seq *[]string
}

func (p *orderRecordingProcess) Kill() error {
	*p.seq = append(*p.seq, "stop-core")
	return p.fakeProcess.Kill()
}

type orderRecordingKillSwitch struct {
	stubKillSwitch
	seq *[]string
}

func (k *orderRecordingKillSwitch) Arm(corePath string, tunAlias string, allowLAN bool) error {
	*k.seq = append(*k.seq, "arm")
	return k.stubKillSwitch.Arm(corePath, tunAlias, allowLAN)
}

func TestReloadArmsWFPBeforeStoppingOldCore(t *testing.T) {
	if runtime.GOOS != "windows" {
		t.Skip("WFP-порядок — Windows-специфика")
	}
	h := newHarness(t)
	seq := &[]string{}
	h.sup.killSwitch = &orderRecordingKillSwitch{seq: seq}
	origStart := h.sup.start
	h.sup.start = func(corePath string, config []byte) (coreProcess, error) {
		process, err := origStart(corePath, config)
		if err != nil {
			return nil, err
		}
		fake, ok := process.(*fakeProcess)
		if !ok {
			return nil, errors.New("unexpected process type")
		}
		return &orderRecordingProcess{fakeProcess: fake, seq: seq}, nil
	}

	if err := h.sup.connect([]byte(validConfig)); err != nil {
		t.Fatal(err)
	}
	enabled := true
	if err := h.sup.reloadWithOptions([]byte(validConfig), &enabled); err != nil {
		t.Fatal(err)
	}
	armIndex, stopIndex := -1, -1
	for i, event := range *seq {
		switch event {
		case "arm":
			if armIndex == -1 {
				armIndex = i
			}
		case "stop-core":
			if stopIndex == -1 {
				stopIndex = i
			}
		}
	}
	if armIndex == -1 || stopIndex == -1 || armIndex > stopIndex {
		t.Fatalf("WFP must arm before the old core stops: %v", *seq)
	}
}

func (k *orderRecordingKillSwitch) Disarm() error {
	*k.seq = append(*k.seq, "disarm")
	return k.stubKillSwitch.Disarm()
}

// Выключение Kill Switch снимает WFP только после готовности нового ядра:
// между старым и новым ядром защита не провисает.
func TestReloadDisarmsAfterNewCoreReady(t *testing.T) {
	if runtime.GOOS != "windows" {
		t.Skip("WFP-порядок — Windows-специфика")
	}
	h := newHarness(t)
	seq := &[]string{}
	h.sup.killSwitch = &orderRecordingKillSwitch{seq: seq}
	h.sup.ready = func(int, string) bool {
		*seq = append(*seq, "ready")
		return true
	}
	enabled := true
	if err := h.sup.connectWithOptions([]byte(validConfig), &enabled); err != nil {
		t.Fatal(err)
	}
	*seq = nil
	enabled = false
	if err := h.sup.reloadWithOptions([]byte(validConfig), &enabled); err != nil {
		t.Fatal(err)
	}
	startIndex, disarmIndex := -1, -1
	for i, event := range *seq {
		switch event {
		case "ready":
			if startIndex == -1 {
				startIndex = i
			}
		case "disarm":
			if disarmIndex == -1 {
				disarmIndex = i
			}
		}
	}
	if startIndex == -1 || disarmIndex == -1 || disarmIndex < startIndex {
		t.Fatalf("disarm must follow the new core readiness: %v", *seq)
	}
}

// Неудачное выключение при живом ядре обязано оставить защиту включённой.
func TestReloadFailedDisableKeepsProtection(t *testing.T) {
	h := newHarness(t)
	ks := &stubKillSwitch{}
	h.sup.killSwitch = ks
	enabled := true
	if err := h.sup.connectWithOptions([]byte(validConfig), &enabled); err != nil {
		t.Fatal(err)
	}
	attempts := 0
	origStart := h.sup.start
	h.sup.start = func(corePath string, config []byte) (coreProcess, error) {
		attempts++
		if attempts == 1 {
			return nil, errors.New("new core failed")
		}
		return origStart(corePath, config)
	}

	enabled = false
	if err := h.sup.reloadWithOptions([]byte(validConfig), &enabled); err == nil {
		t.Fatal("disable must report failure when the new core cannot start")
	}
	snap := h.sup.snapshot()
	if snap.Status != statusConnected || !snap.KillSwitchEnabled || !ks.armed {
		t.Fatalf("failed disable must keep the session protected: %+v armed=%v", snap, ks.armed)
	}
}
