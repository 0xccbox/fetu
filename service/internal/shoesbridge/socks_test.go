package shoesbridge

import (
	"context"
	"crypto/ecdsa"
	"crypto/elliptic"
	"crypto/rand"
	"crypto/tls"
	"crypto/x509"
	"errors"
	"io"
	"net"
	"net/netip"
	"testing"
	"time"

	M "github.com/sagernet/sing/common/metadata"
	"github.com/sagernet/sing/common/uot"
)

const testUsername, testPassword = "fetu-session", "temporary-secret"

func newTestProxyCertificate(t *testing.T) tls.Certificate {
	t.Helper()
	privateKey, err := ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
	if err != nil {
		t.Fatal(err)
	}
	cert := &x509.Certificate{
		DNSNames: []string{shoeProxyName}, NotBefore: time.Now().Add(-time.Minute), NotAfter: time.Now().Add(time.Hour),
		KeyUsage: x509.KeyUsageDigitalSignature, ExtKeyUsage: []x509.ExtKeyUsage{x509.ExtKeyUsageServerAuth},
	}
	der, err := x509.CreateCertificate(rand.Reader, cert, cert, &privateKey.PublicKey, privateKey)
	if err != nil {
		t.Fatal(err)
	}
	return tls.Certificate{Certificate: [][]byte{der}, PrivateKey: privateKey}
}

func serveSOCKS(t *testing.T, serve func(net.Conn) error) (netip.AddrPort, []byte) {
	t.Helper()
	cert := newTestProxyCertificate(t)
	listener, err := tls.Listen("tcp4", "127.0.0.1:0", &tls.Config{
		Certificates: []tls.Certificate{cert}, MinVersion: tls.VersionTLS13,
	})
	if err != nil {
		t.Fatal(err)
	}
	finished := make(chan struct{})
	go func() {
		defer close(finished)
		conn, err := listener.Accept()
		if err != nil {
			if !errors.Is(err, net.ErrClosed) {
				t.Error(err)
			}
			return
		}
		defer conn.Close()
		_ = conn.SetDeadline(time.Now().Add(5 * time.Second))
		if err := serve(conn); err != nil {
			t.Error(err)
		}
	}()
	t.Cleanup(func() {
		_ = listener.Close()
		<-finished
	})
	return listener.Addr().(*net.TCPAddr).AddrPort(), cert.Certificate[0]
}

func receiveBytes(r io.Reader, expected string) error {
	buf := make([]byte, len(expected))
	if _, err := io.ReadFull(r, buf); err != nil {
		return err
	}
	if string(buf) != expected {
		return errors.New("unexpected bytes from test peer")
	}
	return nil
}

func acceptConnect(conn net.Conn, dest M.Socksaddr) error {
	if err := receiveBytes(conn, "\x05\x01\x02"); err != nil {
		return err
	}
	if _, err := conn.Write([]byte{5, 2}); err != nil {
		return err
	}
	auth := []byte{1, byte(len(testUsername))}
	auth = append(auth, testUsername...)
	auth = append(auth, byte(len(testPassword)))
	auth = append(auth, testPassword...)
	if err := receiveBytes(conn, string(auth)); err != nil {
		return err
	}
	if _, err := conn.Write([]byte{1, 0}); err != nil {
		return err
	}
	if err := receiveBytes(conn, "\x05\x01\x00"); err != nil {
		return err
	}
	actual, err := M.SocksaddrSerializer.ReadAddrPort(conn)
	if err != nil {
		return err
	}
	if actual != dest {
		return errors.New("unexpected SOCKS CONNECT destination")
	}
	_, err = conn.Write([]byte{5, 0, 0, 1, 127, 0, 0, 1, 0, 0})
	return err
}

func TestSOCKSRefusesNoAuthForTCPAndUoT(t *testing.T) {
	for _, packet := range []bool{false, true} {
		name := "TCP"
		if packet {
			name = "UoT"
		}
		t.Run(name, func(t *testing.T) {
			address, certificate := serveSOCKS(t, func(conn net.Conn) error {
				if err := receiveBytes(conn, "\x05\x01\x02"); err != nil {
					return err
				}
				if _, err := conn.Write([]byte{5, 0}); err != nil {
					return err
				}
				var extra [1]byte
				if n, err := conn.Read(extra[:]); n != 0 || !errors.Is(err, io.EOF) {
					return errors.New("client did not close after SOCKS5 auth downgrade")
				}
				return nil
			})
			dialer, err := newSOCKSDialer(address, testUsername, testPassword, time.Second, certificate)
			if err != nil {
				t.Fatal(err)
			}
			dest := M.ParseSocksaddr("198.51.100.2:443")
			if packet {
				var conn net.PacketConn
				conn, err = dialer.ListenPacket(t.Context(), dest)
				if conn != nil {
					_ = conn.Close()
				}
			} else {
				var conn net.Conn
				conn, err = dialer.DialContext(t.Context(), "tcp", dest)
				if conn != nil {
					_ = conn.Close()
				}
			}
			if !errors.Is(err, errSOCKSAuth) {
				t.Fatalf("downgrade result: %v", err)
			}
		})
	}
}

func TestSOCKSHandshakeCancellation(t *testing.T) {
	greeting := make(chan struct{})
	address, certificate := serveSOCKS(t, func(conn net.Conn) error {
		if err := receiveBytes(conn, "\x05\x01\x02"); err != nil {
			return err
		}
		close(greeting)
		var data [1]byte
		_, err := conn.Read(data[:])
		if !errors.Is(err, io.EOF) {
			return errors.New("canceled handshake left its socket open")
		}
		return nil
	})
	dialer, err := newSOCKSDialer(address, testUsername, testPassword, time.Minute, certificate)
	if err != nil {
		t.Fatal(err)
	}
	ctx, cancel := context.WithCancel(t.Context())
	defer cancel()
	result := make(chan error, 1)
	go func() {
		conn, err := dialer.DialContext(ctx, "tcp", M.ParseSocksaddr("198.51.100.2:443"))
		if conn != nil {
			_ = conn.Close()
		}
		result <- err
	}()
	select {
	case <-greeting:
	case <-time.After(3 * time.Second):
		t.Fatal("missing greeting")
	}
	cancel()
	select {
	case err := <-result:
		if !errors.Is(err, context.Canceled) {
			t.Fatalf("canceled handshake result: %v", err)
		}
	case <-time.After(3 * time.Second):
		t.Fatal("handshake did not stop")
	}
}

func TestSOCKSRejectsSubstitutedTLSWorker(t *testing.T) {
	for _, network := range []string{"tcp", "uot"} {
		t.Run(network, func(t *testing.T) {
			genuine := newTestProxyCertificate(t)
			address, _ := serveSOCKS(t, func(conn net.Conn) error {
				var firstByte [1]byte
				n, err := conn.Read(firstByte[:])
				if n != 0 || err == nil {
					return errors.New("substituted worker received SOCKS application data")
				}
				return nil
			})
			dest := M.ParseSocksaddr("198.51.100.2:443")
			dialer, err := newSOCKSDialer(address, testUsername, testPassword, time.Second, genuine.Certificate[0])
			if err != nil {
				t.Fatal(err)
			}
			var conn io.Closer
			if network == "tcp" {
				conn, err = dialer.DialContext(t.Context(), "tcp", dest)
			} else {
				conn, err = dialer.ListenPacket(t.Context(), dest)
			}
			if conn != nil {
				_ = conn.Close()
			}
			var unknownAuthority x509.UnknownAuthorityError
			if !errors.As(err, &unknownAuthority) {
				t.Fatalf("substituted TLS identity: %v", err)
			}
		})
	}
}

func TestNewProxyDialerConnectsWithPinnedTLS(t *testing.T) {
	const target = "resolver.example:853"
	address, certificate := serveSOCKS(t, func(conn net.Conn) error {
		if err := acceptConnect(conn, M.ParseSocksaddr(target)); err != nil {
			return err
		}
		return readPeerClosed(conn)
	})
	dial, err := NewProxyDialer(address, testUsername, testPassword, certificate, 0)
	if err != nil {
		t.Fatal(err)
	}
	conn, err := dial(t.Context(), target)
	if err != nil {
		t.Fatal(err)
	}
	if err := conn.Close(); err != nil {
		t.Fatal(err)
	}
}

func acceptUoT(conn net.Conn, dest M.Socksaddr) (*uot.Conn, error) {
	// A UDP ASSOCIATE command would fail acceptConnect's exact wire assertion.
	if err := acceptConnect(conn, M.Socksaddr{Fqdn: "sp.v2.udp-over-tcp.arpa"}); err != nil {
		return nil, err
	}
	request, err := uot.ReadRequest(conn)
	if err != nil {
		return nil, err
	}
	if request.IsConnect || request.Destination != dest {
		return nil, errors.New("unexpected UoT v2 destination or mode")
	}
	return uot.NewConn(conn, *request), nil
}
