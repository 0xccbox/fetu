package main

import (
	"encoding/json"
	"errors"
	"sync"
	"testing"
	"time"
)

type fakeProcess struct {
	once   sync.Once
	done   chan struct{}
	killed bool
}

func newFakeProcess() *fakeProcess { return &fakeProcess{done: make(chan struct{})} }

func (p *fakeProcess) Kill() error {
	p.killed = true
	p.once.Do(func() { close(p.done) })
	return nil
}

func (p *fakeProcess) Done() <-chan struct{} { return p.done }

func (p *fakeProcess) crash() { p.once.Do(func() { close(p.done) }) }

type harness struct {
	sup     *supervisor
	started []*fakeProcess
	configs [][]byte
	ready   bool
}

func newHarness(t *testing.T) *harness {
	t.Helper()
	h := &harness{ready: true}
	sup := newSupervisor(t.TempDir() + "/sing-box")
	sup.corePath = writeFakeCore(t)
	sup.timeout = 300 * time.Millisecond
	sup.check = nil
	sup.resetConns = func(int, string) bool { return true }
	sup.pickPort = func() (int, error) { return 40000 + len(h.started), nil }
	sup.ready = func(int, string) bool { return h.ready }
	sup.start = func(_ string, config []byte) (coreProcess, error) {
		process := newFakeProcess()
		h.started = append(h.started, process)
		h.configs = append(h.configs, config)
		return process, nil
	}
	h.sup = sup
	return h
}

func TestConnectSendsServiceOwnedClashAPI(t *testing.T) {
	h := newHarness(t)
	if err := h.sup.connect([]byte(validConfig)); err != nil {
		t.Fatalf("connect: %v", err)
	}
	var sent map[string]map[string]map[string]any
	_ = json.Unmarshal(h.configs[0], &sent)
	clash := sent["experimental"]["clash_api"]
	if clash["external_controller"] == "0.0.0.0:9090" || clash["secret"] == "" {
		t.Fatalf("clash api must be service-owned, got %v", clash)
	}
	if h.sup.snapshot().Status != statusConnected {
		t.Fatalf("status = %s", h.sup.snapshot().Status)
	}
}

func TestConnectAndReloadAcceptTrustTunnelAndMasque(t *testing.T) {
	const tun = `"inbounds":[{"type":"tun","tag":"t","address":["172.31.250.1/30"],"auto_route":true}]`
	trustTunnel := `{` + tun + `,"outbounds":[{"type":"trusttunnel","tag":"proxy","server":"vpn.example.com","server_port":443,"username":"u","password":"p","tls":{"enabled":true,"server_name":"vpn.example.com"}},{"type":"direct","tag":"direct"}]}`
	masque := `{` + tun + `,"outbounds":[{"type":"masque","tag":"proxy","server":"masque.example.com","server_port":443,"profile":"cloudflare","vhttp":"h3","private_key":"k","public_key":"p","ip":"172.16.0.2"},{"type":"direct","tag":"direct"}]}`

	h := newHarness(t)
	if err := h.sup.connect([]byte(trustTunnel)); err != nil {
		t.Fatalf("connect trusttunnel: %v", err)
	}
	if err := h.sup.reload([]byte(masque)); err != nil {
		t.Fatalf("reload masque: %v", err)
	}
	if len(h.started) != 2 || !h.started[0].killed || h.sup.snapshot().Status != statusConnected {
		t.Fatalf("new outbounds must pass connect/reload validation: started=%d status=%s", len(h.started), h.sup.snapshot().Status)
	}
}

func TestConnectTwiceFails(t *testing.T) {
	h := newHarness(t)
	if err := h.sup.connect([]byte(validConfig)); err != nil {
		t.Fatal(err)
	}
	if err := h.sup.connect([]byte(validConfig)); !errors.Is(err, errAlreadyConnected) {
		t.Fatalf("want errAlreadyConnected, got %v", err)
	}
}

func TestInvalidConfigDoesNotStartCore(t *testing.T) {
	h := newHarness(t)
	err := h.sup.connect([]byte(`{"inbounds":[{"type":"mixed"}]}`))
	if !errors.Is(err, errInvalidConfig) || len(h.started) != 0 {
		t.Fatalf("err=%v started=%d", err, len(h.started))
	}
}

func TestReloadReplacesCoreAndKeepsConnected(t *testing.T) {
	h := newHarness(t)
	if err := h.sup.connect([]byte(validConfig)); err != nil {
		t.Fatal(err)
	}
	if err := h.sup.reload([]byte(validConfig)); err != nil {
		t.Fatalf("reload: %v", err)
	}
	if len(h.started) != 2 || !h.started[0].killed {
		t.Fatalf("started=%d firstKilled=%v", len(h.started), h.started[0].killed)
	}
	if h.sup.snapshot().Status != statusConnected {
		t.Fatal("must stay connected after reload")
	}
}

func TestReloadWithInvalidConfigKeepsRunningTunnel(t *testing.T) {
	h := newHarness(t)
	if err := h.sup.connect([]byte(validConfig)); err != nil {
		t.Fatal(err)
	}
	if err := h.sup.reload([]byte(`{"bad":true}`)); !errors.Is(err, errInvalidConfig) {
		t.Fatalf("want invalid config, got %v", err)
	}
	if h.started[0].killed || h.sup.snapshot().Status != statusConnected {
		t.Fatal("a rejected reload must not touch the running tunnel")
	}
}

func TestReloadWithoutConnectionFails(t *testing.T) {
	h := newHarness(t)
	if err := h.sup.reload([]byte(validConfig)); !errors.Is(err, errNotConnected) {
		t.Fatalf("want errNotConnected, got %v", err)
	}
}

func TestCoreNeverReadyStopsAndReportsError(t *testing.T) {
	h := newHarness(t)
	h.ready = false
	if err := h.sup.connect([]byte(validConfig)); !errors.Is(err, errStartFailed) {
		t.Fatalf("want errStartFailed, got %v", err)
	}
	if !h.started[0].killed || h.sup.snapshot().Status != statusError {
		t.Fatal("core must be killed and status must be error")
	}
}

func TestUnexpectedExitReportsError(t *testing.T) {
	h := newHarness(t)
	if err := h.sup.connect([]byte(validConfig)); err != nil {
		t.Fatal(err)
	}
	h.started[0].crash()
	deadline := time.Now().Add(time.Second)
	for time.Now().Before(deadline) && h.sup.snapshot().Status != statusError {
		time.Sleep(10 * time.Millisecond)
	}
	snap := h.sup.snapshot()
	if snap.Status != statusError || snap.Error != errCodeCoreExited {
		t.Fatalf("snapshot = %+v", snap)
	}
}

func TestDisconnect(t *testing.T) {
	h := newHarness(t)
	if err := h.sup.connect([]byte(validConfig)); err != nil {
		t.Fatal(err)
	}
	h.sup.disconnect()
	if !h.started[0].killed || h.sup.snapshot().Status != statusDisconnected {
		t.Fatal("disconnect must stop the core")
	}
	if err := h.sup.connect([]byte(validConfig)); err != nil {
		t.Fatalf("reconnect after disconnect: %v", err)
	}
}

func TestMissingCoreReportsCode(t *testing.T) {
	h := newHarness(t)
	h.sup.corePath = h.sup.corePath + ".missing"
	if err := h.sup.connect([]byte(validConfig)); !errors.Is(err, errNoCore) {
		t.Fatalf("want errNoCore, got %v", err)
	}
}

func TestReloadPrecheckRejectsWithoutStoppingCore(t *testing.T) {
	h := newHarness(t)
	if err := h.sup.connect([]byte(validConfig)); err != nil {
		t.Fatal(err)
	}
	h.sup.check = func(string, []byte) error { return errors.New("syntax error") }
	err := h.sup.reload([]byte(validConfig))
	if !errors.Is(err, errInvalidConfig) {
		t.Fatalf("want errInvalidConfig, got %v", err)
	}
	if h.started[0].killed || len(h.started) != 1 {
		t.Fatalf("running core must survive precheck failure: killed=%v starts=%d", h.started[0].killed, len(h.started))
	}
	if h.sup.snapshot().Status != statusConnected {
		t.Fatalf("status = %s, want connected", h.sup.snapshot().Status)
	}
}

func TestReloadRollsBackOnStartFailure(t *testing.T) {
	h := newHarness(t)
	if err := h.sup.connect([]byte(validConfig)); err != nil {
		t.Fatal(err)
	}
	attempts := 0
	origStart := h.sup.start
	h.sup.start = func(corePath string, config []byte) (coreProcess, error) {
		attempts++
		if attempts == 1 {
			return nil, errors.New("new config failed")
		}
		return origStart(corePath, config)
	}

	err := h.sup.reload([]byte(validConfig))
	if err == nil {
		t.Fatal("expected reload error on start failure")
	}
	if len(h.started) != 2 || h.sup.snapshot().Status != statusConnected {
		t.Fatalf("expected rollback to restore connected tunnel: starts=%d snap=%+v", len(h.started), h.sup.snapshot())
	}
}

func TestWakeResetsOrRestartsCore(t *testing.T) {
	h := newHarness(t)
	if err := h.sup.handleWake(); !errors.Is(err, errNotConnected) {
		t.Fatalf("want errNotConnected, got %v", err)
	}
	if err := h.sup.connect([]byte(validConfig)); err != nil {
		t.Fatal(err)
	}

	resetCalls := 0
	h.sup.resetConns = func(int, string) bool {
		resetCalls++
		return resetCalls == 1
	}

	if err := h.sup.handleWake(); err != nil {
		t.Fatalf("healthy wake: %v", err)
	}
	if len(h.started) != 1 {
		t.Fatalf("healthy wake must reuse process, starts=%d", len(h.started))
	}

	if err := h.sup.handleWake(); err != nil {
		t.Fatalf("recovery wake: %v", err)
	}
	if len(h.started) != 2 || h.sup.snapshot().Status != statusConnected {
		t.Fatalf("hung core must restart cleanly on wake: starts=%d snap=%+v", len(h.started), h.sup.snapshot())
	}
}

func TestUnsupportedKillSwitchRejectedTruthfully(t *testing.T) {
	h := newHarness(t)
	ks := &stubKillSwitch{unsupported: true}
	h.sup.killSwitch = ks

	if h.sup.snapshot().KillSwitchSupported {
		t.Fatal("expected KillSwitchSupported=false")
	}
	if err := h.sup.setKillSwitch(true); !errors.Is(err, errKillSwitchUnsupported) {
		t.Fatalf("want errKillSwitchUnsupported, got %v", err)
	}
	if err := h.sup.holdKillSwitch(); !errors.Is(err, errKillSwitchUnsupported) {
		t.Fatalf("want errKillSwitchUnsupported on hold, got %v", err)
	}
	if h.sup.snapshot().Status != statusDisconnected {
		t.Fatalf("status must remain disconnected, got %+v", h.sup.snapshot())
	}
	if err := h.sup.setKillSwitch(false); err != nil {
		t.Fatalf("disabling unsupported KS should be no-op, got %v", err)
	}
}
