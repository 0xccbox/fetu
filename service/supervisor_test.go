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
