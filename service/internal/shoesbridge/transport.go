package shoesbridge

import (
	"context"
	"io"
	"net"
	"net/netip"
	"sync"
	"time"

	M "github.com/sagernet/sing/common/metadata"
	"github.com/xjasonlyu/tun2socks/v2/core/adapter"
	"gvisor.dev/gvisor/pkg/tcpip/stack"
)

const (
	maxActiveFlows    = 1024
	tcpHalfCloseLimit = 60 * time.Second
	maxDatagramSize   = 65535
)

type flow struct {
	local      io.Closer
	remote     io.Closer
	generation *proxyGeneration
}

// transport owns each accepted connection before dispatching its forwarding
// goroutine. The upstream tunnel dispatcher does not wait for these goroutines.
type transport struct {
	ctx       context.Context
	dnsQuery  func(context.Context, []byte) ([]byte, error)
	blockIPv6 bool
	timeout   time.Duration
	udpIdle   time.Duration
	wg        sync.WaitGroup
	mu        sync.Mutex
	flows     map[*flow]struct{}
	current   *proxyGeneration
	closed    bool
}

func newTransport(ctx context.Context, dialer *socksDialer, opts Options) *transport {
	return &transport{
		ctx: ctx, current: newGeneration(dialer), udpIdle: opts.UDPIdleTimeout,
		timeout: opts.HandshakeTimeout, dnsQuery: opts.DNSQuery, flows: make(map[*flow]struct{}),
		blockIPv6: opts.BlockIPv6,
	}
}

func (t *transport) begin(local io.Closer, usesProxy bool) *flow {
	t.mu.Lock()
	defer t.mu.Unlock()
	if t.closed || t.ctx.Err() != nil || len(t.flows) >= maxActiveFlows {
		return nil
	}
	f := &flow{local: local}
	if usesProxy {
		f.generation = t.current
		f.generation.active++
	}
	t.flows[f] = struct{}{}
	t.wg.Add(1)
	return f
}

func (t *transport) end(f *flow) {
	t.mu.Lock()
	delete(t.flows, f)
	if gen := f.generation; gen != nil {
		gen.active--
		gen.signalIfDrained()
	}
	t.mu.Unlock()
	t.wg.Done()
}

func (t *transport) start(local io.Closer, usesProxy bool, run func(*flow)) {
	f := t.begin(local, usesProxy)
	if f == nil {
		_ = local.Close()
		return
	}
	go func() {
		defer t.end(f)
		defer local.Close()
		if t.ctx.Err() == nil {
			run(f)
		}
	}()
}

func (t *transport) trackRemote(f *flow, conn io.Closer) bool {
	t.mu.Lock()
	defer t.mu.Unlock()
	if t.closed || t.ctx.Err() != nil {
		return false
	}
	f.remote = conn
	return true
}

func (t *transport) stop() {
	t.mu.Lock()
	t.closed = true
	conns := make([]io.Closer, 0, len(t.flows)*2)
	for f := range t.flows {
		if f.local != nil {
			conns = append(conns, f.local)
		}
		if f.remote != nil {
			conns = append(conns, f.remote)
		}
	}
	t.mu.Unlock()
	for _, conn := range conns {
		_ = conn.Close()
	}
}

func destination(id stack.TransportEndpointID) M.Socksaddr {
	ip, _ := netip.AddrFromSlice(id.LocalAddress.AsSlice())
	return M.Socksaddr{Addr: ip.Unmap(), Port: id.LocalPort}
}

func (t *transport) HandleTCP(local adapter.TCPConn) {
	dest := destination(local.ID())
	isDNS := dest.Port == dnsPort
	if t.blockIPv6 && dest.IsIPv6() && !isDNS {
		_ = local.Close()
		return
	}
	t.start(local, !isDNS, func(f *flow) {
		if isDNS {
			t.serveDNSOverTCP(local)
			return
		}
		remote, err := f.generation.dialer.DialContext(t.ctx, "tcp", dest)
		if err != nil {
			return
		}
		defer remote.Close()
		if !t.trackRemote(f, remote) {
			return
		}
		copyBothDirections(local, remote)
	})
}

func copyBothDirections(local, remote net.Conn) {
	done := make(chan struct{})
	go func() {
		defer close(done)
		copyStream(local, remote)
	}()
	copyStream(remote, local)
	<-done
}

func copyStream(dst, src net.Conn) {
	if _, err := io.Copy(dst, src); err == nil {
		if half, ok := dst.(interface{ CloseWrite() error }); ok && half.CloseWrite() == nil {
			_ = dst.SetReadDeadline(time.Now().Add(tcpHalfCloseLimit))
			return
		}
	}
	_ = dst.Close()
	_ = src.Close()
}

func (t *transport) HandleUDP(local adapter.UDPConn) {
	dest := destination(local.ID())
	isDNS := dest.Port == dnsPort
	if t.blockIPv6 && dest.IsIPv6() && !isDNS {
		_ = local.Close()
		return
	}
	t.start(local, !isDNS, func(f *flow) {
		if isDNS {
			t.serveDNSOverUDP(local)
			return
		}
		remote, err := f.generation.dialer.ListenPacket(t.ctx, dest)
		if err != nil {
			return
		}
		defer remote.Close()
		if !t.trackRemote(f, remote) {
			return
		}
		copyDatagrams(local, remote, dest.UDPAddr(), t.udpIdle)
	})
}

func copyDatagrams(local net.Conn, remote net.PacketConn, dest *net.UDPAddr, idle time.Duration) {
	refreshDeadline := func() {
		deadline := time.Now().Add(idle)
		_ = remote.SetDeadline(deadline)
		_ = local.SetDeadline(deadline)
	}
	refreshDeadline()
	done := make(chan struct{})
	go func() {
		defer close(done)
		defer local.Close()
		payload := make([]byte, maxDatagramSize)
		for {
			n, src, err := remote.ReadFrom(payload)
			if err != nil {
				return
			}
			// This UoT stream belongs to a single intercepted local/remote pair.
			if from, ok := src.(*net.UDPAddr); !ok || from.AddrPort() != dest.AddrPort() {
				continue
			}
			if _, err := local.Write(payload[:n]); err != nil {
				return
			}
			refreshDeadline()
		}
	}()

	payload := make([]byte, maxDatagramSize)
	for {
		n, err := local.Read(payload)
		if err != nil {
			break
		}
		if _, err := remote.WriteTo(payload[:n], dest); err != nil {
			break
		}
		refreshDeadline()
	}
	_ = remote.Close()
	<-done
}

// HandlePacket consumes ICMP handed to the custom handler. SOCKS CONNECT/UoT
// forwards TCP and UDP, so synthesizing a remote IPv4 echo would be misleading.
func (t *transport) HandlePacket(pkt adapter.Packet) bool {
	pkt.Buffer().DecRef()
	return true
}
