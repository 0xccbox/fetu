package main

import (
	"fmt"
	"net"
	"net/http"
	"net/http/httptest"
	"testing"
)

func TestClashReadyParsesSingBoxLXVersion(t *testing.T) {
	const secret = "test-secret"
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path != "/version" || r.Header.Get("Authorization") != "Bearer "+secret {
			w.WriteHeader(http.StatusUnauthorized)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		_, _ = fmt.Fprint(w, `{"meta":true,"premium":true,"version":"sing-box 1.14.10-lx.57"}`)
	}))
	defer server.Close()
	port := server.Listener.Addr().(*net.TCPAddr).Port

	if !clashReady(port, secret) {
		t.Fatal("clashReady must accept the version format with the sing-box prefix")
	}
	if clashReady(port, "wrong-secret") {
		t.Fatal("clashReady must reject an unauthorized response")
	}
}

func TestClashReadyVersionFormats(t *testing.T) {
	cases := []struct {
		version string
		want    bool
	}{
		{"1.14.9", true},
		{"v1.14.9", true},
		{"sing-box 1.14.10-lx.57", true},
		{"1.14.10-lx.57", true},
		{"sing-box 1.14.9", true},
		{"", false},
		{"sing-box", false},
		{"sing-box garbage", false},
	}
	for _, tc := range cases {
		body := fmt.Sprintf(`{"version":%q}`, tc.version)
		server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			if r.Header.Get("Authorization") != "Bearer secret" {
				w.WriteHeader(http.StatusUnauthorized)
				return
			}
			_, _ = fmt.Fprint(w, body)
		}))
		port := server.Listener.Addr().(*net.TCPAddr).Port
		got := clashReady(port, "secret")
		server.Close()
		if got != tc.want {
			t.Errorf("version %q: clashReady = %v, want %v", tc.version, got, tc.want)
		}
	}
}
