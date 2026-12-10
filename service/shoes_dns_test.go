package main

import (
	"bytes"
	"context"
	"crypto/tls"
	"crypto/x509"
	"encoding/binary"
	"errors"
	"io"
	"net"
	"net/http"
	"net/http/httptest"
	"net/url"
	"strings"
	"testing"
	"time"
)

func TestShoesDNSDoHPreservesEndpoint(t *testing.T) {
	query := shoesDNSTestQuery()
	server := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Method != http.MethodPost || r.RequestURI != "/custom%2Fresolver?mode=user" || r.Host != "example.com:8443" {
			t.Errorf("unexpected request: %s %s %s", r.Method, r.Host, r.RequestURI)
		}
		if r.Header.Get("Content-Type") != "application/dns-message" || r.Header.Get("Accept") != "application/dns-message" {
			t.Error("missing DNS media type")
		}
		if r.TLS.ServerName != "example.com" {
			t.Errorf("unexpected TLS server name: %s", r.TLS.ServerName)
		}
		body, err := io.ReadAll(r.Body)
		if err != nil || !bytes.Equal(body, query) {
			t.Error("HTTPS POST body differs from DNS query")
		}
		w.Header().Set("Content-Type", "application/dns-message")
		_, _ = w.Write(shoesDNSTestResponse(query))
	}))
	defer server.Close()
	client := newShoesDNSTestClient(t, shoesDNSOptions{
		Primary: shoesDNSUpstream{URL: "https://example.com:8443/custom%2Fresolver?mode=user", BootstrapIP: "2001:db8::53"},
		Dial:    shoesDNSTestDial(t, "[2001:db8::53]:8443", server.Listener.Addr().String()),
		rootCAs: shoesDNSTestRoots(server),
	})
	got, err := client.DNSQuery(t.Context(), query)
	if err != nil || !bytes.Equal(got, shoesDNSTestResponse(query)) {
		t.Fatalf("wrong DoH response: %v, %v", got, err)
	}
}

func TestShoesDNSDoTFraming(t *testing.T) {
	query := shoesDNSTestQuery()
	response := shoesDNSTestResponse(query)
	server := httptest.NewTLSServer(http.NotFoundHandler())
	defer server.Close()
	listener, err := tls.Listen("tcp", "127.0.0.1:0", server.TLS.Clone())
	if err != nil {
		t.Fatal(err)
	}
	defer listener.Close()
	serverResult := make(chan error, 1)
	go func() {
		conn, err := listener.Accept()
		if err == nil {
			defer conn.Close()
			_ = conn.SetDeadline(time.Now().Add(3 * time.Second))
			err = exchangeShoesDNSTestFrame(conn, query, response)
		}
		serverResult <- err
	}()
	client := newShoesDNSTestClient(t, shoesDNSOptions{
		Primary: shoesDNSUpstream{URL: "tls://example.com", BootstrapIP: "192.0.2.53"},
		Dial:    shoesDNSTestDial(t, "192.0.2.53:853", listener.Addr().String()),
		rootCAs: shoesDNSTestRoots(server),
	})
	got, err := client.DNSQuery(t.Context(), query)
	if err != nil || !bytes.Equal(got, response) {
		t.Fatalf("wrong DoT response: %v, %v", got, err)
	}
	if err := <-serverResult; err != nil {
		t.Fatal(err)
	}
}

func exchangeShoesDNSTestFrame(conn net.Conn, expected, reply []byte) error {
	var prefix [2]byte
	if _, err := io.ReadFull(conn, prefix[:]); err != nil {
		return err
	}
	body := make([]byte, binary.BigEndian.Uint16(prefix[:]))
	if _, err := io.ReadFull(conn, body); err != nil {
		return err
	}
	if !bytes.Equal(body, expected) {
		return errors.New("unexpected DNS-over-TLS frame")
	}
	if conn.(*tls.Conn).ConnectionState().ServerName != "example.com" {
		return errors.New("unexpected DNS-over-TLS server name")
	}
	binary.BigEndian.PutUint16(prefix[:], uint16(len(reply)))
	// Write the size and payload separately to exercise stream reads.
	if _, err := conn.Write(prefix[:]); err != nil {
		return err
	}
	_, err := conn.Write(reply)
	return err
}

func TestShoesDNSRejectsInvalidDoHResponse(t *testing.T) {
	query := shoesDNSTestQuery()
	validResponse := shoesDNSTestResponse(query)
	wrongID := shoesDNSTestResponse(query)
	wrongID[1]++
	oversize := make([]byte, 65536)
	copy(oversize, validResponse)
	for _, tc := range []struct {
		name, mediaType string
		status          int
		body            []byte
	}{
		{"redirect", "application/dns-message", http.StatusTemporaryRedirect, validResponse},
		{"wrong content type", "text/plain", http.StatusOK, validResponse},
		{"wrong ID", "application/dns-message", http.StatusOK, wrongID},
		{"missing QR", "application/dns-message", http.StatusOK, query},
		{"short", "application/dns-message", http.StatusOK, validResponse[:11]},
		{"oversize", "application/dns-message", http.StatusOK, oversize},
	} {
		t.Run(tc.name, func(t *testing.T) {
			server := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
				if r.URL.Path == "/redirect-target" {
					t.Error("DoH client followed a redirect")
				}
				w.Header().Set("Location", "/redirect-target")
				w.Header().Set("Content-Type", tc.mediaType)
				w.WriteHeader(tc.status)
				w.(http.Flusher).Flush() // Exercise bounded reading without Content-Length.
				_, _ = w.Write(tc.body)
			}))
			defer server.Close()
			client := newShoesDNSTestClient(t, shoesDNSOptions{
				Primary: shoesDNSUpstream{URL: server.URL},
				Dial:    shoesDNSTestDial(t, server.Listener.Addr().String(), server.Listener.Addr().String()),
				rootCAs: shoesDNSTestRoots(server),
			})
			if got, err := client.DNSQuery(t.Context(), query); err == nil || got != nil {
				t.Fatal("invalid DoH response accepted")
			}
		})
	}
}

func TestShoesDNSRejectsMismatchedTLSHostname(t *testing.T) {
	server := httptest.NewUnstartedServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		t.Error("DNS query reached an endpoint with the wrong certificate name")
	}))
	server.StartTLS()
	defer server.Close()
	parsed, err := url.Parse(server.URL)
	if err != nil {
		t.Fatal(err)
	}
	client := newShoesDNSTestClient(t, shoesDNSOptions{
		Primary: shoesDNSUpstream{URL: "https://wrong.example:" + parsed.Port() + "/private"},
		Dial:    shoesDNSTestDial(t, "wrong.example:"+parsed.Port(), server.Listener.Addr().String()),
		rootCAs: shoesDNSTestRoots(server),
	})
	if _, err := client.DNSQuery(t.Context(), shoesDNSTestQuery()); err == nil || strings.Contains(err.Error(), "wrong.example") || strings.Contains(err.Error(), "private") {
		t.Fatalf("expected sanitized TLS rejection, got %v", err)
	}
}

func TestShoesDNSReservesTimeForBackup(t *testing.T) {
	query := shoesDNSTestQuery()
	server := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/dns-message")
		_, _ = w.Write(shoesDNSTestResponse(query))
	}))
	defer server.Close()
	backupAddress := server.Listener.Addr().String()
	backupDial := shoesDNSTestDial(t, backupAddress, backupAddress)
	primaryAttempt := false
	client := newShoesDNSTestClient(t, shoesDNSOptions{
		Primary: shoesDNSUpstream{URL: "tls://primary.example"},
		Backup:  shoesDNSUpstream{URL: server.URL},
		Dial: func(ctx context.Context, address string) (net.Conn, error) {
			if address == "primary.example:853" {
				primaryAttempt = true
				<-ctx.Done()
				return nil, ctx.Err()
			}
			return backupDial(ctx, address)
		},
		Timeout: 1500 * time.Millisecond,
		rootCAs: shoesDNSTestRoots(server),
	})
	got, err := client.DNSQuery(t.Context(), query)
	if err != nil || !primaryAttempt || !bytes.Equal(got, shoesDNSTestResponse(query)) {
		t.Fatalf("backup did not receive its own time budget: primary %v, %v", primaryAttempt, err)
	}
}

func TestShoesDNSCancelsTLSHandshake(t *testing.T) {
	for _, scheme := range []string{"https", "tls"} {
		t.Run(scheme, func(t *testing.T) {
			conn, remote := net.Pipe()
			defer conn.Close()
			defer remote.Close()
			if err := remote.SetReadDeadline(time.Now().Add(3 * time.Second)); err != nil {
				t.Fatal(err)
			}
			client := newShoesDNSTestClient(t, shoesDNSOptions{
				Primary: shoesDNSUpstream{URL: scheme + "://dns.example"},
				Dial: func(context.Context, string) (net.Conn, error) {
					return conn, nil
				},
			})
			ctx, cancel := context.WithCancel(t.Context())
			defer cancel()
			result := make(chan error, 1)
			go func() {
				_, err := client.DNSQuery(ctx, shoesDNSTestQuery())
				result <- err
			}()
			// The client has started writing a TLS handshake to the stalled server.
			if _, err := io.ReadFull(remote, make([]byte, 1)); err != nil {
				t.Fatal(err)
			}
			cancel()
			if _, err := io.Copy(io.Discard, remote); err != nil {
				t.Fatalf("cancellation did not close the connection: %v", err)
			}
			if err := <-result; !errors.Is(err, context.Canceled) {
				t.Errorf("cancelled handshake returned %v", err)
			}
		})
	}
}

func TestShoesDNSRejectsInvalidInput(t *testing.T) {
	var dialed bool
	dial := func(ctx context.Context, address string) (net.Conn, error) {
		dialed = true
		return nil, errors.New("unexpected dial")
	}
	for _, upstream := range []shoesDNSUpstream{
		{},
		{URL: "http://dns.example/dns-query"},
		{URL: "udp://dns.example"},
		{URL: "quic://dns.example"},
		{URL: "https://user:secret@dns.example"},
		{URL: "https://dns.example/dns-query#fragment"},
		{URL: "https://dns.example:65536/dns-query"},
		{URL: "tls://dns.example/dns-query"},
		{URL: "https://dns.example", BootstrapIP: "host.example"},
		{URL: "https://dns.example", BootstrapIP: "fe80::1%interface"},
	} {
		if _, err := newShoesDNSClient(shoesDNSOptions{Primary: upstream, Dial: dial}); err == nil {
			t.Error("invalid resolver accepted")
		}
	}
	valid := shoesDNSUpstream{URL: "https://dns.example"}
	if _, err := newShoesDNSClient(shoesDNSOptions{Primary: valid}); err == nil {
		t.Error("resolver allowed to run without injected dialer")
	}
	if _, err := newShoesDNSClient(shoesDNSOptions{Primary: valid, Backup: shoesDNSUpstream{URL: "udp://dns.example"}, Dial: dial}); err == nil {
		t.Error("invalid backup resolver accepted")
	}
	client := newShoesDNSTestClient(t, shoesDNSOptions{Primary: valid, Dial: dial})
	for _, packet := range [][]byte{nil, make([]byte, 65536), shoesDNSTestResponse(shoesDNSTestQuery())} {
		if _, err := client.DNSQuery(t.Context(), packet); err == nil {
			t.Error("invalid packet accepted")
		}
	}
	ctx, cancel := context.WithCancel(t.Context())
	cancel()
	if _, err := client.DNSQuery(ctx, shoesDNSTestQuery()); !errors.Is(err, context.Canceled) {
		t.Errorf("pre-cancelled query returned %v", err)
	}
	if dialed {
		t.Error("invalid or cancelled input initiated a connection")
	}
}

func newShoesDNSTestClient(t *testing.T, options shoesDNSOptions) *shoesDNSClient {
	t.Helper()
	client, err := newShoesDNSClient(options)
	if err != nil {
		t.Fatal(err)
	}
	return client
}

func shoesDNSTestRoots(server *httptest.Server) *x509.CertPool {
	roots := x509.NewCertPool()
	roots.AddCert(server.Certificate())
	return roots
}

func shoesDNSTestDial(t *testing.T, expected, target string) func(context.Context, string) (net.Conn, error) {
	t.Helper()
	return func(ctx context.Context, address string) (net.Conn, error) {
		if address != expected {
			t.Errorf("dial address %q; want %q", address, expected)
			return nil, errors.New("unexpected dial address")
		}
		return (&net.Dialer{}).DialContext(ctx, "tcp", target)
	}
}

func shoesDNSTestQuery() []byte {
	return []byte{1, 2, 1, 0, 0, 1, 0, 0, 0, 0, 0, 0, 7, 'e', 'x', 'a', 'm', 'p', 'l', 'e', 0, 0, 1, 0, 1}
}

func shoesDNSTestResponse(query []byte) []byte {
	response := bytes.Clone(query)
	response[2] |= 0x80
	return response
}
