package main

import (
	"crypto/subtle"
	"encoding/json"
	"errors"
	"io"
	"net/http"
	"strconv"
)

// connectRequest — тело /v1/connect и /v1/reload.
type connectRequest struct {
	Config json.RawMessage `json:"config"`
}

// api — HTTP-интерфейс службы на loopback.
type api struct {
	sup   *supervisor
	token string
	hosts map[string]bool
	core  func() bool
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
		core: func() bool { return fileExists(sup.corePath) },
	}
	mux := http.NewServeMux()
	mux.HandleFunc("GET /v1/ping", a.ping)
	mux.HandleFunc("GET /v1/state", a.state)
	mux.HandleFunc("POST /v1/connect", a.connect)
	mux.HandleFunc("POST /v1/reload", a.reload)
	mux.HandleFunc("POST /v1/disconnect", a.disconnect)
	return a.guard(mux)
}

// guard отсекает запросы из браузера (Origin), DNS rebinding (Host) и без токена.
func (a *api) guard(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Header.Get("Origin") != "" || !a.hosts[r.Host] {
			writeError(w, http.StatusForbidden, "forbidden")
			return
		}
		const prefix = "Bearer "
		header := r.Header.Get("Authorization")
		if len(header) <= len(prefix) ||
			subtle.ConstantTimeCompare([]byte(header[len(prefix):]), []byte(a.token)) != 1 {
			writeError(w, http.StatusUnauthorized, "unauthorized")
			return
		}
		r.Body = http.MaxBytesReader(w, r.Body, maxConfigBytes+1024)
		next.ServeHTTP(w, r)
	})
}

func (a *api) ping(w http.ResponseWriter, _ *http.Request) {
	writeJSON(w, http.StatusOK, map[string]any{"version": Version, "core": a.core()})
}

func (a *api) state(w http.ResponseWriter, _ *http.Request) {
	writeJSON(w, http.StatusOK, a.sup.snapshot())
}

func (a *api) connect(w http.ResponseWriter, r *http.Request) {
	config, ok := readConfig(w, r)
	if !ok {
		return
	}
	a.finish(w, a.sup.connect(config))
}

func (a *api) reload(w http.ResponseWriter, r *http.Request) {
	config, ok := readConfig(w, r)
	if !ok {
		return
	}
	a.finish(w, a.sup.reload(config))
}

func (a *api) disconnect(w http.ResponseWriter, _ *http.Request) {
	a.sup.disconnect()
	writeJSON(w, http.StatusOK, a.sup.snapshot())
}

func (a *api) finish(w http.ResponseWriter, err error) {
	switch {
	case err == nil:
		writeJSON(w, http.StatusOK, a.sup.snapshot())
	case errors.Is(err, errInvalidConfig):
		writeError(w, http.StatusBadRequest, "invalid_config")
	case errors.Is(err, errNoCore):
		writeError(w, http.StatusFailedDependency, "core_not_found")
	case errors.Is(err, errAlreadyConnected):
		writeError(w, http.StatusConflict, "already_connected")
	case errors.Is(err, errNotConnected):
		writeError(w, http.StatusConflict, "not_connected")
	default:
		writeError(w, http.StatusBadGateway, errCodeStartFailed)
	}
}

func readConfig(w http.ResponseWriter, r *http.Request) ([]byte, bool) {
	body, err := io.ReadAll(r.Body)
	if err != nil {
		writeError(w, http.StatusRequestEntityTooLarge, "invalid_config")
		return nil, false
	}
	var request connectRequest
	if json.Unmarshal(body, &request) != nil || len(request.Config) == 0 {
		writeError(w, http.StatusBadRequest, "invalid_config")
		return nil, false
	}
	return request.Config, true
}

func writeJSON(w http.ResponseWriter, status int, value any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(value)
}

func writeError(w http.ResponseWriter, status int, code string) {
	writeJSON(w, status, map[string]string{"error": code})
}
