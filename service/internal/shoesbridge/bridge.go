// Package shoesbridge forwards packets from a virtual interface to a local shoes proxy.
package shoesbridge

import (
	"context"
	"errors"
	"io"
	"net"
	"net/netip"
	"sync"
	"sync/atomic"
	"time"

	"github.com/xjasonlyu/tun2socks/v2/core"
	"github.com/xjasonlyu/tun2socks/v2/core/device/iobased"
	"gvisor.dev/gvisor/pkg/tcpip/stack"
)

const (
	defaultHandshakeTimeout = 5 * time.Second
	defaultUDPIdleTimeout   = 60 * time.Second
	minMTU                  = 1280
	maxMTU                  = 65535
)

// Device reads and writes one raw IP packet per call. One read and one write
// may run simultaneously. Close must interrupt any blocked I/O on the device.
// Writes may silently drop packets under device congestion, like a network interface.
type Device interface {
	io.ReadWriteCloser
	Name() string
	MTU() uint32
}

// DeviceOptions describes a newly opened virtual interface. The caller applies
// the MTU to the OS interface along with addresses, routes, and DNS policy.
type DeviceOptions struct {
	Name string
	MTU  uint32
	// CoreDir is the absolute, administrator-protected directory containing the
	// official writelocked DLL. WintunSHA256 must be the trusted release digest of
	// that wintun.dll for this architecture. Both fields are Windows-only.
	CoreDir      string
	WintunSHA256 [32]byte
}

// Options describe the local authenticated SOCKS5 endpoint exposed by shoes.
// Timeouts use defaults when zero. Credentials and ProxyCertificate are required
// and should be fresh for each proxy instance. ProxyCertificate is the DER
// encoding of the worker's self-signed server certificate for shoes.fetu.invalid.
// The caller supplies DNSQuery to resolve raw DNS messages through the tunnel.
// DNSQuery must honor ctx and must not retain the input slice.
type Options struct {
	ProxyAddr        netip.AddrPort
	ProxyCertificate []byte
	Username         string
	Password         string
	HandshakeTimeout time.Duration
	UDPIdleTimeout   time.Duration
	BlockIPv6        bool
	DNSQuery         func(ctx context.Context, query []byte) ([]byte, error)
}

// Bridge owns the supplied Device and every flow using it.
type Bridge struct {
	cancel   context.CancelFunc
	done     chan struct{}
	flows    *transport
	mu       sync.Mutex
	err      error
	download atomic.Int64
	upload   atomic.Int64
}

// TrafficTotals returns the total bytes crossing the virtual adapter.
func (b *Bridge) TrafficTotals() (download, upload int64) {
	return b.download.Load(), b.upload.Load()
}

// New attaches a private IP stack and starts accepting flows. Ownership of
// device transfers only on success. New does not test the proxy or edit OS policy.
func New(device Device, opts Options) (*Bridge, error) {
	if device == nil || !validMTU(device.MTU()) {
		return nil, errors.New("invalid shoes bridge device or MTU")
	}
	if opts.DNSQuery == nil {
		return nil, errors.New("shoes bridge requires a protected DNS handler")
	}
	if opts.HandshakeTimeout < 0 || opts.UDPIdleTimeout < 0 {
		return nil, errors.New("shoes bridge timeouts cannot be negative")
	}
	if opts.HandshakeTimeout == 0 {
		opts.HandshakeTimeout = defaultHandshakeTimeout
	}
	if opts.UDPIdleTimeout == 0 {
		opts.UDPIdleTimeout = defaultUDPIdleTimeout
	}

	dialer, err := newSOCKSDialer(opts.ProxyAddr, opts.Username, opts.Password, opts.HandshakeTimeout, opts.ProxyCertificate)
	if err != nil {
		return nil, err
	}
	ctx, cancel := context.WithCancel(context.Background())
	flows := newTransport(ctx, dialer, opts)
	bridge := &Bridge{cancel: cancel, done: make(chan struct{}), flows: flows}
	endpoint, err := iobased.New(&observedDevice{Device: device, bridge: bridge, ctx: ctx}, device.MTU(), 0)
	if err != nil {
		cancel()
		return nil, err
	}
	ipStack, err := core.CreateStack(&core.Config{LinkEndpoint: endpoint, TransportHandler: flows, ICMPHandler: flows})
	if err != nil {
		cancel()
		return nil, err
	}
	go bridge.run(ctx, device, endpoint, ipStack, flows)
	return bridge, nil
}

func (b *Bridge) run(ctx context.Context, device Device, endpoint *iobased.Endpoint, ipStack *stack.Stack, flows *transport) {
	<-ctx.Done()
	flows.stop()
	b.recordError(device.Close())
	endpoint.Wait()
	ipStack.Destroy()
	flows.wg.Wait()
	close(b.done)
}

// DialTCP creates a tracked SOCKS CONNECT stream through the current proxy.
// hostPort can contain an IP or a domain, which is passed to shoes without
// resolving it through the local system. The caller must close the connection.
func (b *Bridge) DialTCP(ctx context.Context, hostPort string) (net.Conn, error) {
	return b.flows.dialTCP(ctx, hostPort)
}

// SwapProxy uses a new authenticated endpoint for subsequent flows. Existing
// TCP streams and UDP sessions keep their old proxy until they finish. The
// returned channel closes once the old proxy no longer has any tracked flows.
func (b *Bridge) SwapProxy(address netip.AddrPort, username, password string, certificate []byte) (<-chan struct{}, error) {
	return b.flows.swapProxy(address, username, password, certificate)
}

// Close initiates shutdown and waits until it finishes or ctx expires.
// A timed-out caller may call Close or Wait again. Shutdown continues in the background.
func (b *Bridge) Close(ctx context.Context) error {
	b.cancel()
	return b.Wait(ctx)
}

// Wait waits for shutdown to finish without initiating it.
func (b *Bridge) Wait(ctx context.Context) error {
	select {
	case <-b.done:
		return b.Err()
	default:
	}
	select {
	case <-b.done:
		return b.Err()
	case <-ctx.Done():
		return ctx.Err()
	}
}

// Done closes after the stack and all tracked flows have stopped.
func (b *Bridge) Done() <-chan struct{} { return b.done }

// Err returns the first device or shutdown error. Individual flow failures
// close that flow and do not make the bridge fail.
func (b *Bridge) Err() error {
	b.mu.Lock()
	defer b.mu.Unlock()
	return b.err
}

func (b *Bridge) recordError(err error) {
	if err == nil {
		return
	}
	b.mu.Lock()
	defer b.mu.Unlock()
	if b.err == nil {
		b.err = err
	}
}

func validMTU(mtu uint32) bool { return mtu >= minMTU && mtu <= maxMTU }

// iobased.Endpoint does not expose device I/O errors. Observe them before they
// reach that layer so an adapter failure can stop and notify the caller.
type observedDevice struct {
	Device
	bridge *Bridge
	ctx    context.Context
}

func (d *observedDevice) Read(p []byte) (int, error) {
	n, err := d.Device.Read(p)
	if err == nil && n > 0 {
		d.bridge.upload.Add(int64(n))
	}
	d.check(err)
	return n, err
}

func (d *observedDevice) Write(p []byte) (int, error) {
	n, err := d.Device.Write(p)
	if err == nil && n != len(p) {
		err = io.ErrShortWrite
	}
	if err == nil {
		d.bridge.download.Add(int64(n))
	}
	d.check(err)
	return n, err
}

func (d *observedDevice) check(err error) {
	if err != nil && d.ctx.Err() == nil {
		d.bridge.recordError(err)
		d.bridge.cancel()
	}
}
