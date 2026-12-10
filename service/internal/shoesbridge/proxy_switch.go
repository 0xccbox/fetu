package shoesbridge

import (
	"context"
	"errors"
	"net"
	"net/netip"
	"strconv"
	"sync"
	"time"

	M "github.com/sagernet/sing/common/metadata"
)

// NewProxyDialer creates a pinned TLS and SOCKS CONNECT dialer for one worker.
// These connections are independent of any Bridge. The caller must close them.
func NewProxyDialer(address netip.AddrPort, username, password string, certificate []byte, timeout time.Duration) (func(context.Context, string) (net.Conn, error), error) {
	if timeout < 0 {
		return nil, errors.New("shoes proxy timeout cannot be negative")
	}
	if timeout == 0 {
		timeout = defaultHandshakeTimeout
	}
	dialer, err := newSOCKSDialer(address, username, password, timeout, certificate)
	if err != nil {
		return nil, err
	}
	return func(ctx context.Context, hostPort string) (net.Conn, error) {
		dest, err := parseTCPDestination(hostPort)
		if err != nil {
			return nil, err
		}
		return dialer.DialContext(ctx, "tcp", dest)
	}, nil
}

func parseTCPDestination(hostPort string) (M.Socksaddr, error) {
	host, portString, err := net.SplitHostPort(hostPort)
	if err != nil {
		return M.Socksaddr{}, errors.New("invalid shoes TCP destination")
	}
	port, err := strconv.ParseUint(portString, 10, 16)
	dest := M.ParseSocksaddrHostPort(host, uint16(port)).Unwrap()
	if err != nil || port == 0 || !dest.IsValid() || dest.Addr.Zone() != "" || len(dest.Fqdn) > 255 {
		return M.Socksaddr{}, errors.New("invalid shoes TCP destination")
	}
	return dest, nil
}

// proxyGeneration fields are accessed under the transport lock.
type proxyGeneration struct {
	dialer  *socksDialer
	active  int
	retired bool
	drained chan struct{}
}

func newGeneration(dialer *socksDialer) *proxyGeneration {
	return &proxyGeneration{dialer: dialer, drained: make(chan struct{})}
}

func (g *proxyGeneration) signalIfDrained() {
	if g.retired && g.active == 0 {
		close(g.drained)
	}
}

func (t *transport) swapProxy(address netip.AddrPort, username, password string, certificate []byte) (<-chan struct{}, error) {
	dialer, err := newSOCKSDialer(address, username, password, t.timeout, certificate)
	if err != nil {
		return nil, err
	}
	t.mu.Lock()
	defer t.mu.Unlock()
	if t.closed || t.ctx.Err() != nil {
		return nil, net.ErrClosed
	}
	previous := t.current
	t.current = newGeneration(dialer)
	previous.retired = true
	previous.signalIfDrained()
	return previous.drained, nil
}

func (t *transport) dialTCP(ctx context.Context, hostPort string) (net.Conn, error) {
	dest, err := parseTCPDestination(hostPort)
	if err != nil {
		return nil, err
	}
	f := t.begin(nil, true)
	if f == nil {
		if t.ctx.Err() != nil {
			return nil, net.ErrClosed
		}
		return nil, errors.New("shoes bridge flow capacity exhausted")
	}

	dialCtx, cancel := context.WithCancel(ctx)
	stop := context.AfterFunc(t.ctx, cancel)
	defer stop()
	defer cancel()
	conn, err := f.generation.dialer.DialContext(dialCtx, "tcp", dest)
	if err != nil {
		t.end(f)
		return nil, err
	}
	tracked := &trackedTCP{Conn: conn, release: func() { t.end(f) }}
	if !t.trackRemote(f, tracked) {
		_ = tracked.Close()
		return nil, net.ErrClosed
	}
	return tracked, nil
}

type trackedTCP struct {
	net.Conn
	release func()
	once    sync.Once
	err     error
}

func (c *trackedTCP) Close() error {
	c.once.Do(func() {
		c.err = c.Conn.Close()
		c.release()
	})
	return c.err
}
