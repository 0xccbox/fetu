package main

import (
	"encoding/json"
	"net/http"
	"sync"
	"time"
)

const (
	sseMetricsInterval   = 1 * time.Second
	sseKeepaliveEverySec = 15
	sseMaxSubscribers    = 16
	sseWriteTimeout      = 5 * time.Second
)

// eventHub рассылает уведомления о смене состояния подписчикам /v1/events.
type eventHub struct {
	mu   sync.Mutex
	subs map[chan struct{}]struct{}
}

func newEventHub() *eventHub {
	return &eventHub{subs: make(map[chan struct{}]struct{})}
}

func (h *eventHub) subscribe() (<-chan struct{}, func()) {
	ch := make(chan struct{}, 1)
	h.mu.Lock()
	if len(h.subs) >= sseMaxSubscribers {
		h.mu.Unlock()
		return nil, nil
	}
	h.subs[ch] = struct{}{}
	h.mu.Unlock()
	unsubscribe := func() {
		h.mu.Lock()
		delete(h.subs, ch)
		h.mu.Unlock()
	}
	return ch, unsubscribe
}

func (h *eventHub) notify() {
	if h == nil {
		return
	}
	h.mu.Lock()
	for ch := range h.subs {
		select {
		case ch <- struct{}{}:
		default:
		}
	}
	h.mu.Unlock()
}

// serveStateSSE стримит изменения статуса мгновенно и метрики раз в секунду при активном ядре.
func serveStateSSE(w http.ResponseWriter, r *http.Request, sup *supervisor) {
	_, ok := w.(http.Flusher)
	if !ok {
		writeError(w, http.StatusInternalServerError, "stream_unsupported")
		return
	}
	sub, unsubscribe := sup.events.subscribe()
	if unsubscribe == nil {
		writeError(w, http.StatusTooManyRequests, "too_many_subscribers")
		return
	}
	defer unsubscribe()

	response := http.NewResponseController(w)
	startWrite := func() { _ = response.SetWriteDeadline(time.Now().Add(sseWriteTimeout)) }
	w.Header().Set("Content-Type", "text/event-stream")
	w.Header().Set("Cache-Control", "no-cache")
	w.Header().Set("Connection", "keep-alive")
	w.WriteHeader(http.StatusOK)

	writeSnapshot := func() bool {
		payload, err := json.Marshal(sup.snapshot())
		if err != nil {
			return false
		}
		startWrite()
		if _, err := w.Write([]byte("event: state\ndata: ")); err != nil {
			return false
		}
		if _, err := w.Write(payload); err != nil {
			return false
		}
		if _, err := w.Write([]byte("\n\n")); err != nil {
			return false
		}
		return response.Flush() == nil
	}

	if !writeSnapshot() {
		return
	}

	ticker := time.NewTicker(sseMetricsInterval)
	defer ticker.Stop()
	idleTicks := 0

	for {
		select {
		case <-r.Context().Done():
			return
		case <-sub:
			idleTicks = 0
			if !writeSnapshot() {
				return
			}
		case <-ticker.C:
			if sup.hasProcess() {
				idleTicks = 0
				if !writeSnapshot() {
					return
				}
				continue
			}
			idleTicks++
			if idleTicks >= sseKeepaliveEverySec {
				idleTicks = 0
				startWrite()
				if _, err := w.Write([]byte(": keepalive\n\n")); err != nil {
					return
				}
				if response.Flush() != nil {
					return
				}
			}
		}
	}
}
