package main

import (
	"crypto/subtle"
	"encoding/json"
	"errors"
	"io"
	"net/http"
	"strconv"
	"strings"
	"time"
)

// connectRequest — тело /v1/connect и /v1/reload.
type connectRequest struct {
	Config     json.RawMessage `json:"config"`
	KillSwitch *bool           `json:"killSwitch,omitempty"`
	CoreName   string          `json:"coreName,omitempty"`
}

// killSwitchRequest — тело /v1/killswitch.
type killSwitchRequest struct {
	Enabled *bool `json:"enabled"`
	Hold    bool  `json:"hold,omitempty"`
}

// probeRequest — тело /v1/probe (TCP canary в обход TUN).
type probeRequest struct {
	Host      string `json:"host"`
	Port      int    `json:"port"`
	TimeoutMs int    `json:"timeoutMs"`
}

// api — HTTP-интерфейс службы на loopback.
type api struct {
	sup       *supervisor
	token     string
	hosts     map[string]bool
	core      func() bool
	requests  chan struct{}
	mutations chan struct{}
}

// newAPI создаёт обработчик. [port] нужен для проверки заголовка Host.
func newAPI(sup *supervisor, token string, port int) http.Handler {
	a := &api{
		sup:   sup,
		token: token,
		hosts: map[string]bool{
			"127.0.0.1:" + strconv.Itoa(port): true,
			"localhost:" + strconv.Itoa(port): true,
		},
		core:      func() bool { return fileExists(sup.corePath) },
		requests:  make(chan struct{}, 32),
		mutations: make(chan struct{}, 8),
	}
	mux := http.NewServeMux()
	mux.HandleFunc("GET /v1/ping", a.ping)
	mux.HandleFunc("GET /v1/state", a.state)
	mux.HandleFunc("GET /v1/logs", a.logs)
	mux.HandleFunc("GET /v1/events", a.events)
	mux.HandleFunc("POST /v1/connect", a.connect)
	mux.HandleFunc("POST /v1/reload", a.reload)
	mux.HandleFunc("POST /v1/wake", a.wake)
	mux.HandleFunc("POST /v1/connections/reset", a.resetConnections)
	mux.HandleFunc("POST /v1/disconnect", a.disconnect)
	mux.HandleFunc("POST /v1/killswitch", a.killSwitch)
	mux.HandleFunc("POST /v1/probe", a.probe)
	return a.guard(mux)
}

// guard отсекает запросы из браузера (Origin), DNS rebinding (Host) и без токена.
func (a *api) guard(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if len(r.Header.Values("Origin")) != 0 || !a.hosts[r.Host] {
			writeError(w, http.StatusForbidden, "forbidden")
			return
		}
		const prefix = "Bearer "
		head := r.Header.Values("Authorization")
		if len(head) != 1 || !strings.HasPrefix(head[0], prefix) ||
			subtle.ConstantTimeCompare([]byte(head[0][len(prefix):]), []byte(a.token)) != 1 {
			writeError(w, http.StatusUnauthorized, "unauthorized")
			return
		}
		limit := int64(4096)
		active := a.requests
		switch r.URL.Path {
		case "/v1/connect", "/v1/reload":
			limit = maxConfigBytes + 1024
		case "/v1/events":
			if r.Method == http.MethodGet {
				next.ServeHTTP(w, r)
				return
			}
		}
		if r.Method == http.MethodPost {
			active = a.mutations
		}
		select {
		case active <- struct{}{}:
			defer func() { <-active }()
		default:
			writeError(w, http.StatusTooManyRequests, "too_many_requests")
			return
		}
		r.Body = http.MaxBytesReader(w, r.Body, limit)
		next.ServeHTTP(w, r)
	})
}

func (a *api) ping(w http.ResponseWriter, _ *http.Request) {
	corePresent := a.core()
	cores := make([]string, 0, 2)
	if corePresent {
		cores = append(cores, serviceSingBoxCore)
	}
	if a.sup.shoesAvailable() {
		cores = append(cores, serviceShoesCore)
	}
	writeJSON(w, http.StatusOK, map[string]any{
		"version":             Version,
		"core":                corePresent,
		"cores":               cores,
		"killSwitchSupported": a.sup.killSwitchSupported(),
	})
}

func (a *api) state(w http.ResponseWriter, _ *http.Request) {
	writeJSON(w, http.StatusOK, a.sup.snapshot())
}

func (a *api) logs(w http.ResponseWriter, _ *http.Request) {
	writeJSON(w, http.StatusOK, map[string]any{"logs": a.sup.logs()})
}

func (a *api) events(w http.ResponseWriter, r *http.Request) {
	serveStateSSE(w, r, a.sup)
}

func (a *api) wake(w http.ResponseWriter, _ *http.Request) {
	a.finish(w, a.sup.handleWake())
}

func (a *api) resetConnections(w http.ResponseWriter, _ *http.Request) {
	ok := a.sup.resetConnections()
	writeJSON(w, http.StatusOK, map[string]any{"ok": ok})
}

func (a *api) connect(w http.ResponseWriter, r *http.Request) {
	req, ok := readConnectRequest(w, r)
	if !ok {
		return
	}
	a.finish(w, a.sup.connectSelected(req))
}

func (a *api) reload(w http.ResponseWriter, r *http.Request) {
	req, ok := readConnectRequest(w, r)
	if !ok {
		return
	}
	a.finish(w, a.sup.reloadSelected(req))
}

func (a *api) killSwitch(w http.ResponseWriter, r *http.Request) {
	body, err := io.ReadAll(r.Body)
	if err != nil {
		writeError(w, http.StatusRequestEntityTooLarge, "invalid_request")
		return
	}
	var req killSwitchRequest
	if json.Unmarshal(body, &req) != nil || req.Enabled == nil || (req.Hold && !*req.Enabled) {
		writeError(w, http.StatusBadRequest, "invalid_request")
		return
	}
	if req.Hold {
		err = a.sup.holdKillSwitch()
	} else {
		err = a.sup.setKillSwitch(*req.Enabled)
	}
	if err != nil {
		if errors.Is(err, errInvalidConfig) {
			writeError(w, http.StatusBadRequest, "invalid_config")
			return
		}
		if errors.Is(err, errServiceStopping) {
			writeError(w, http.StatusServiceUnavailable, "service_stopping")
			return
		}
		if errors.Is(err, errKillSwitchActive) {
			writeError(w, http.StatusBadGateway, errCodeKillSwitch)
			return
		}
		if errors.Is(err, errKillSwitchUnsupported) {
			writeError(w, http.StatusNotImplemented, "kill_switch_unsupported")
			return
		}
		writeError(w, http.StatusInternalServerError, "kill_switch_failed")
		return
	}
	writeJSON(w, http.StatusOK, a.sup.snapshot())
}

func (a *api) probe(w http.ResponseWriter, r *http.Request) {
	body, err := io.ReadAll(r.Body)
	if err != nil {
		writeError(w, http.StatusRequestEntityTooLarge, "invalid_request")
		return
	}
	var req probeRequest
	if json.Unmarshal(body, &req) != nil || req.Host == "" || req.Port <= 0 || req.Port > 65535 {
		writeError(w, http.StatusBadRequest, "invalid_request")
		return
	}
	timeout := 2 * time.Second
	if req.TimeoutMs > 0 && req.TimeoutMs <= 10000 {
		timeout = time.Duration(req.TimeoutMs) * time.Millisecond
	}
	supported, ok := false, false
	if a.sup.prober != nil {
		supported, ok = a.sup.prober.ProbeTCP(req.Host, req.Port, timeout)
	}
	writeJSON(w, http.StatusOK, map[string]bool{
		"supported": supported,
		"ok":        ok,
	})
}

func (a *api) disconnect(w http.ResponseWriter, _ *http.Request) {
	a.finish(w, a.sup.disconnect())
}

func (a *api) finish(w http.ResponseWriter, err error) {
	switch {
	case err == nil:
		writeJSON(w, http.StatusOK, a.sup.snapshot())
	case errors.Is(err, errInvalidConfig):
		writeError(w, http.StatusBadRequest, "invalid_config")
	case errors.Is(err, errNoCore), errors.Is(err, errUntrustedCore):
		writeError(w, http.StatusFailedDependency, "core_not_found")
	case errors.Is(err, errAlreadyConnected):
		writeError(w, http.StatusConflict, "already_connected")
	case errors.Is(err, errServiceStopping):
		writeError(w, http.StatusServiceUnavailable, "service_stopping")
	case errors.Is(err, errKillSwitchActive):
		writeError(w, http.StatusBadGateway, errCodeKillSwitch)
	case errors.Is(err, errNotConnected):
		writeError(w, http.StatusConflict, "not_connected")
	case errors.Is(err, errKillSwitchUnsupported):
		writeError(w, http.StatusNotImplemented, "kill_switch_unsupported")
	default:
		writeError(w, http.StatusBadGateway, errCodeStartFailed)
	}
}

func readConnectRequest(w http.ResponseWriter, r *http.Request) (connectRequest, bool) {
	body, err := io.ReadAll(r.Body)
	if err != nil {
		writeError(w, http.StatusRequestEntityTooLarge, "invalid_config")
		return connectRequest{}, false
	}
	var request connectRequest
	if json.Unmarshal(body, &request) != nil || len(request.Config) == 0 {
		writeError(w, http.StatusBadRequest, "invalid_config")
		return connectRequest{}, false
	}
	return request, true
}

func writeJSON(w http.ResponseWriter, status int, value any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(value)
}

func writeError(w http.ResponseWriter, status int, code string) {
	writeJSON(w, status, map[string]string{"error": code})
}
