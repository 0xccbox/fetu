package shoesbridge

import (
	"bytes"
	"context"
	"crypto/tls"
	"crypto/x509"
	"errors"
	"io"
	"net"
	"net/netip"
	"time"

	M "github.com/sagernet/sing/common/metadata"
	"github.com/sagernet/sing/common/uot"
)

const (
	socksVersion         = 5
	passwordAuth         = 2
	connectCmd           = 1
	maxAuthBytes         = 255
	shoeProxyName        = "shoes.fetu.invalid"
	proxyTLSCacheEntries = 32
)

type socksDialer struct {
	address  netip.AddrPort
	username string
	password string
	timeout  time.Duration
	tls      *tls.Config
}

var errSOCKSAuth = errors.New("shoes SOCKS5 password authentication failed")

func newSOCKSDialer(address netip.AddrPort, username, password string, timeout time.Duration, certificate []byte) (*socksDialer, error) {
	if !address.Addr().Unmap().IsLoopback() || address.Addr().Zone() != "" || address.Port() == 0 {
		return nil, errors.New("shoes proxy must be a numeric loopback address with a port")
	}
	if len(username) == 0 || len(username) > maxAuthBytes || len(password) == 0 || len(password) > maxAuthBytes {
		return nil, errors.New("shoes proxy username and password must each be 1–255 bytes")
	}
	address = netip.AddrPortFrom(address.Addr().Unmap(), address.Port())
	cert, err := x509.ParseCertificate(bytes.Clone(certificate))
	if err != nil {
		return nil, errors.New("shoes proxy requires a DER certificate")
	}
	if !bytes.Equal(cert.RawIssuer, cert.RawSubject) || cert.CheckSignature(cert.SignatureAlgorithm, cert.RawTBSCertificate, cert.Signature) != nil {
		return nil, errors.New("shoes proxy certificate must be self-signed")
	}
	if err := cert.VerifyHostname(shoeProxyName); err != nil {
		return nil, errors.New("shoes proxy certificate has the wrong server name")
	}
	roots := x509.NewCertPool()
	roots.AddCert(cert)
	config := &tls.Config{
		RootCAs: roots, ServerName: shoeProxyName, MinVersion: tls.VersionTLS13,
		ClientSessionCache: tls.NewLRUClientSessionCache(proxyTLSCacheEntries),
		VerifyConnection: func(state tls.ConnectionState) error {
			if len(state.PeerCertificates) == 0 || !bytes.Equal(state.PeerCertificates[0].Raw, cert.Raw) {
				return errors.New("shoes proxy certificate does not match the pin")
			}
			return nil
		},
	}
	return &socksDialer{address: address, username: username, password: password, timeout: timeout, tls: config}, nil
}

// DialContext accepts only TCP; the UoT client also uses this entry point.
func (s *socksDialer) DialContext(ctx context.Context, network string, dest M.Socksaddr) (net.Conn, error) {
	if network != "tcp" {
		return nil, errors.New("shoes SOCKS5 requires TCP CONNECT")
	}
	ctx, cancel := context.WithTimeout(ctx, s.timeout)
	defer cancel()
	dialer := tls.Dialer{Config: s.tls}
	conn, err := dialer.DialContext(ctx, "tcp", s.address.String())
	if err != nil {
		return nil, err
	}
	closed := make(chan struct{})
	stop := context.AfterFunc(ctx, func() {
		_ = conn.Close()
		close(closed)
	})
	deadline, _ := ctx.Deadline()
	err = conn.SetDeadline(deadline)
	if err == nil {
		err = s.handshake(conn, dest)
	}
	if !stop() {
		<-closed
	}
	if ctx.Err() != nil {
		err = ctx.Err()
	}
	if err == nil {
		err = conn.SetDeadline(time.Time{})
	}
	if err != nil {
		_ = conn.Close()
		return nil, err
	}
	return conn, nil
}

// ListenPacket opens a new authenticated TCP connection carrying UoT v2 packets.
func (s *socksDialer) ListenPacket(ctx context.Context, dest M.Socksaddr) (net.PacketConn, error) {
	client := uot.Client{Dialer: tcpOnlyDialer{s}, Version: uot.Version}
	return client.ListenPacket(ctx, dest)
}

// tcpOnlyDialer keeps the UoT client from being able to open a plain UDP socket.
type tcpOnlyDialer struct{ *socksDialer }

func (tcpOnlyDialer) ListenPacket(context.Context, M.Socksaddr) (net.PacketConn, error) {
	return nil, errors.New("direct UDP is disabled")
}

func (s *socksDialer) handshake(conn net.Conn, dest M.Socksaddr) error {
	if _, err := conn.Write([]byte{socksVersion, 1, passwordAuth}); err != nil {
		return err
	}
	var reply [3]byte
	if _, err := io.ReadFull(conn, reply[:2]); err != nil {
		return err
	}
	if reply[0] != socksVersion || reply[1] != passwordAuth {
		return errSOCKSAuth
	}

	var auth [3 + 2*maxAuthBytes]byte
	message := append(auth[:0], 1, byte(len(s.username)))
	message = append(message, s.username...)
	message = append(message, byte(len(s.password)))
	message = append(message, s.password...)
	_, err := conn.Write(message)
	clear(message)
	if err != nil {
		return err
	}
	if _, err := io.ReadFull(conn, reply[:2]); err != nil {
		return err
	}
	if reply[0] != 1 || reply[1] != 0 {
		return errSOCKSAuth
	}

	if _, err := conn.Write([]byte{socksVersion, connectCmd, 0}); err != nil {
		return err
	}
	if err := M.SocksaddrSerializer.WriteAddrPort(conn, dest); err != nil {
		return errors.New("invalid shoes SOCKS5 destination")
	}
	if _, err := io.ReadFull(conn, reply[:]); err != nil {
		return err
	}
	if reply != [3]byte{socksVersion, 0, 0} {
		return errors.New("shoes SOCKS5 CONNECT failed")
	}
	if _, err := M.SocksaddrSerializer.ReadAddrPort(conn); err != nil {
		return errors.New("invalid shoes SOCKS5 CONNECT reply")
	}
	return nil
}
