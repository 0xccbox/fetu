package main

import (
	"bufio"
	"bytes"
	"context"
	"encoding/json"
	"net"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strconv"
	"strings"
	"testing"
	"time"
)

func writeFakeCore(t *testing.T) string {
	t.Helper()
	path := filepath.Join(t.TempDir(), "sing-box")
	if err := os.WriteFile(path, []byte("x"), 0o755); err != nil {
		t.Fatal(err)
	}
	return path
}

func newTestAPI(t *testing.T) (http.Handler, *harness) {
	t.Helper()
	h := newHarness(t)
	return newAPI(h.sup, "secret-token", 4242), h
}

func do(handler http.Handler, method, path, body string, mutate func(*http.Request)) *httptest.ResponseRecorder {
	request := httptest.NewRequest(method, path, bytes.NewBufferString(body))
	request.Host = "127.0.0.1:4242"
	request.Header.Set("Authorization", "Bearer secret-token")
	if mutate != nil {
		mutate(request)
	}
	recorder := httptest.NewRecorder()
	handler.ServeHTTP(recorder, request)
	return recorder
}

func TestAPIRequiresToken(t *testing.T) {
	handler, _ := newTestAPI(t)
	for name, mutate := range map[string]func(*http.Request){
		"missing": func(r *http.Request) { r.Header.Del("Authorization") },
		"wrong":   func(r *http.Request) { r.Header.Set("Authorization", "Bearer nope") },
		"empty":   func(r *http.Request) { r.Header.Set("Authorization", "Bearer ") },
	} {
		if code := do(handler, "GET", "/v1/ping", "", mutate).Code; code != http.StatusUnauthorized {
			t.Errorf("%s token: status %d", name, code)
		}
	}
}

func TestAPIRejectsBrowserAndRebinding(t *testing.T) {
	handler, _ := newTestAPI(t)
	if code := do(handler, "GET", "/v1/ping", "", func(r *http.Request) {
		r.Header.Set("Origin", "https://evil.example")
	}).Code; code != http.StatusForbidden {
		t.Errorf("Origin must be rejected, got %d", code)
	}
	if code := do(handler, "GET", "/v1/ping", "", func(r *http.Request) {
		r.Host = "evil.example:4242"
	}).Code; code != http.StatusForbidden {
		t.Errorf("foreign Host must be rejected, got %d", code)
	}
}

func TestAPIConnectReloadDisconnect(t *testing.T) {
	handler, h := newTestAPI(t)
	body, _ := json.Marshal(map[string]json.RawMessage{"config": json.RawMessage(validConfig)})

	if code := do(handler, "POST", "/v1/connect", string(body), nil).Code; code != http.StatusOK {
		t.Fatalf("connect: %d", code)
	}
	if code := do(handler, "POST", "/v1/connect", string(body), nil).Code; code != http.StatusConflict {
		t.Fatalf("second connect: %d", code)
	}
	if code := do(handler, "POST", "/v1/reload", string(body), nil).Code; code != http.StatusOK {
		t.Fatalf("reload: %d", code)
	}
	state := do(handler, "GET", "/v1/state", "", nil)
	var snap snapshot
	_ = json.Unmarshal(state.Body.Bytes(), &snap)
	if snap.Status != statusConnected {
		t.Fatalf("state = %+v", snap)
	}
	if code := do(handler, "POST", "/v1/disconnect", "", nil).Code; code != http.StatusOK {
		t.Fatalf("disconnect: %d", code)
	}
	if len(h.started) != 2 {
		t.Fatalf("started = %d", len(h.started))
	}
}

func TestAPIInvalidConfigIs400WithoutDetails(t *testing.T) {
	handler, h := newTestAPI(t)
	body := `{"config":{"inbounds":[{"type":"mixed"}]}}`
	rec := do(handler, "POST", "/v1/connect", body, nil)
	if rec.Code != http.StatusBadRequest || len(h.started) != 0 {
		t.Fatalf("code=%d started=%d", rec.Code, len(h.started))
	}
	if bytes.Contains(rec.Body.Bytes(), []byte("mixed")) {
		t.Fatal("error body must not echo config content")
	}
}

func TestAPIBadBody(t *testing.T) {
	handler, _ := newTestAPI(t)
	for _, body := range []string{``, `{}`, `[]`, `{"config":null}`} {
		if code := do(handler, "POST", "/v1/connect", body, nil).Code; code != http.StatusBadRequest {
			t.Errorf("body %q: status %d", body, code)
		}
	}
}

func TestConnectionInfoFileIsWritten(t *testing.T) {
	dir := t.TempDir()
	if err := writeConnectionInfo(dir, connectionInfo{Port: 1234, Token: "t", Version: Version}, ""); err != nil {
		t.Fatalf("write: %v", err)
	}
	data, err := os.ReadFile(filepath.Join(dir, "service.json"))
	if err != nil {
		t.Skipf("file not readable by the test user after ACL restriction: %v", err)
	}
	var info connectionInfo
	if json.Unmarshal(data, &info) != nil || info.Port != 1234 || info.Token != "t" {
		t.Fatalf("info = %+v", info)
	}
}

func TestAPIEventsSSEAndWakeAndUnsupportedKS(t *testing.T) {
	h := newHarness(t)
	ks := &stubKillSwitch{unsupported: true}
	h.sup.killSwitch = ks

	ln, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	port := ln.Addr().(*net.TCPAddr).Port
	handler := newAPI(h.sup, "secret-token", port)
	srv := &http.Server{Handler: handler}
	go func() { _ = srv.Serve(ln) }()
	defer srv.Close()

	// Ping и 501 при неподдерживаемом Kill Switch.
	pingRec := do(newAPI(h.sup, "secret-token", 4242), "GET", "/v1/ping", "", nil)
	if pingRec.Code != http.StatusOK || !strings.Contains(pingRec.Body.String(), `"killSwitchSupported":false`) {
		t.Fatalf("unexpected ping response: %d %s", pingRec.Code, pingRec.Body.String())
	}
	ksRec := do(newAPI(h.sup, "secret-token", 4242), "POST", "/v1/killswitch", `{"enabled":true}`, nil)
	if ksRec.Code != http.StatusNotImplemented {
		t.Fatalf("expected 501 for unsupported KS, got %d %s", ksRec.Code, ksRec.Body.String())
	}

	ctx, cancel := context.WithTimeout(context.Background(), 2*time.Second)
	defer cancel()
	req, _ := http.NewRequestWithContext(ctx, "GET", "http://127.0.0.1:"+strconv.Itoa(port)+"/v1/events", nil)
	req.Header.Set("Authorization", "Bearer secret-token")
	resp, err := http.DefaultClient.Do(req)
	if err != nil {
		t.Fatalf("GET /v1/events: %v", err)
	}
	defer resp.Body.Close()
	if !strings.Contains(resp.Header.Get("Content-Type"), "text/event-stream") {
		t.Fatalf("unexpected Content-Type: %s", resp.Header.Get("Content-Type"))
	}

	events := make(chan string, 4)
	go func() {
		scanner := bufio.NewScanner(resp.Body)
		for scanner.Scan() {
			line := scanner.Text()
			if strings.HasPrefix(line, "data: ") {
				events <- strings.TrimPrefix(line, "data: ")
			}
		}
	}()

	select {
	case first := <-events:
		if !strings.Contains(first, `"status":"disconnected"`) {
			t.Fatalf("unexpected initial SSE frame: %s", first)
		}
	case <-time.After(time.Second):
		t.Fatal("timeout waiting initial SSE frame")
	}

	h.sup.setStatus(statusConnected, "")
	select {
	case second := <-events:
		if !strings.Contains(second, `"status":"connected"`) {
			t.Fatalf("unexpected pushed SSE frame: %s", second)
		}
	case <-time.After(500 * time.Millisecond):
		t.Fatal("expected instant SSE push after status change")
	}
}
