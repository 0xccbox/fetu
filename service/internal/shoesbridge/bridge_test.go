package shoesbridge

import (
	"context"
	"errors"
	"io"
	"net"
	"net/netip"
	"strings"
	"testing"
	"time"

	M "github.com/sagernet/sing/common/metadata"
	"gvisor.dev/gvisor/pkg/buffer"
	"gvisor.dev/gvisor/pkg/tcpip"
	"gvisor.dev/gvisor/pkg/tcpip/adapters/gonet"
	"gvisor.dev/gvisor/pkg/tcpip/header"
	"gvisor.dev/gvisor/pkg/tcpip/link/channel"
	"gvisor.dev/gvisor/pkg/tcpip/network/ipv4"
	"gvisor.dev/gvisor/pkg/tcpip/stack"
	"gvisor.dev/gvisor/pkg/tcpip/transport/tcp"
	"gvisor.dev/gvisor/pkg/tcpip/transport/udp"
)

// packetWire uses an in-memory IP stack as the client on the other side of the TUN.
type packetWire struct {
	endpoint *channel.Endpoint
	ctx      context.Context
	cancel   context.CancelFunc
}

func (w *packetWire) Name() string { return "memory-tun" }
func (w *packetWire) MTU() uint32  { return 1500 }
func (w *packetWire) Close() error { w.cancel(); return nil }

func (w *packetWire) Read(p []byte) (int, error) {
	packet := w.endpoint.ReadContext(w.ctx)
	if packet == nil {
		return 0, net.ErrClosed
	}
	defer packet.DecRef()
	buf := packet.ToBuffer()
	defer buf.Release()
	return copy(p, buf.Flatten()), nil
}

func (w *packetWire) Write(p []byte) (int, error) {
	packet := stack.NewPacketBuffer(stack.PacketBufferOptions{Payload: buffer.MakeWithData(p)})
	defer packet.DecRef()
	w.endpoint.InjectInbound(ipv4.ProtocolNumber, packet)
	return len(p), nil
}

func newPacketWire(t *testing.T) (*packetWire, *stack.Stack) {
	t.Helper()
	ctx, cancel := context.WithCancel(t.Context())
	w := &packetWire{channel.New(32, 1500, ""), ctx, cancel}
	client := stack.New(stack.Options{
		NetworkProtocols:   []stack.NetworkProtocolFactory{ipv4.NewProtocol},
		TransportProtocols: []stack.TransportProtocolFactory{tcp.NewProtocol, udp.NewProtocol},
	})
	t.Cleanup(client.Destroy)
	t.Cleanup(cancel)
	if err := client.CreateNIC(1, w.endpoint); err != nil {
		t.Fatal(err)
	}
	addr := tcpip.ProtocolAddress{Protocol: ipv4.ProtocolNumber, AddressWithPrefix: tcpip.AddressWithPrefix{
		Address: tcpip.AddrFrom4([4]byte{192, 0, 2, 2}), PrefixLen: 24,
	}}
	if err := client.AddProtocolAddress(1, addr, stack.AddressProperties{}); err != nil {
		t.Fatal(err)
	}
	client.SetRouteTable([]tcpip.Route{{Destination: header.IPv4EmptySubnet, NIC: 1}})
	return w, client
}

func bridgeOptions(address netip.AddrPort, certificate []byte) Options {
	return Options{
		ProxyAddr: address, ProxyCertificate: certificate, Username: testUsername, Password: testPassword,
		DNSQuery: func(context.Context, []byte) ([]byte, error) { return nil, errors.New("unexpected DNS query") },
	}
}

func readPeerClosed(conn net.Conn) error {
	var extra [1]byte
	if n, err := conn.Read(extra[:]); n != 0 || !errors.Is(err, io.EOF) {
		return errors.New("bridge did not close the remote socket")
	}
	return nil
}

func TestBridgeTCPAndUDPForwardingAndClose(t *testing.T) {
	destIP := netip.MustParseAddr("198.51.100.2")
	for _, network := range []string{"tcp", "udp"} {
		t.Run(network, func(t *testing.T) {
			const payload = "traffic via shoes"
			const port = 443
			dest := M.Socksaddr{Addr: destIP, Port: port}
			destStack := tcpip.FullAddress{NIC: 1, Addr: tcpip.AddrFrom4(destIP.As4()), Port: port}
			proxyAddr, certificate := serveSOCKS(t, func(conn net.Conn) error {
				if network == "tcp" {
					if err := acceptConnect(conn, dest); err != nil {
						return err
					}
					if err := receiveBytes(conn, payload); err != nil {
						return err
					}
					if _, err := io.WriteString(conn, payload); err != nil {
						return err
					}
				} else {
					packet, err := acceptUoT(conn, dest)
					if err != nil {
						return err
					}
					var buf [128]byte
					n, to, err := packet.ReadFrom(buf[:])
					if err != nil {
						return err
					}
					if to.String() != dest.String() || string(buf[:n]) != payload {
						return errors.New("unexpected UoT datagram")
					}
					wrong := net.UDPAddrFromAddrPort(netip.MustParseAddrPort("198.51.100.2:444"))
					if _, err := packet.WriteTo([]byte("unexpected source"), wrong); err != nil {
						return err
					}
					if _, err := packet.WriteTo(buf[:n], to); err != nil {
						return err
					}
				}
				return readPeerClosed(conn)
			})
			wire, client := newPacketWire(t)
			bridge, err := New(wire, bridgeOptions(proxyAddr, certificate))
			if err != nil {
				t.Fatal(err)
			}
			ctx, cancel := context.WithTimeout(t.Context(), 4*time.Second)
			defer cancel()
			t.Cleanup(func() {
				ctx, cancel := context.WithTimeout(context.Background(), time.Second)
				defer cancel()
				if err := bridge.Close(ctx); err != nil {
					t.Error(err)
				}
			})
			var conn net.Conn
			if network == "tcp" {
				conn, err = gonet.DialContextTCP(ctx, client, destStack, ipv4.ProtocolNumber)
			} else {
				conn, err = gonet.DialUDP(client, nil, &destStack, ipv4.ProtocolNumber)
			}
			if err != nil {
				t.Fatal(err)
			}
			defer conn.Close()
			deadline, _ := ctx.Deadline()
			_ = conn.SetDeadline(deadline)
			if _, err := io.WriteString(conn, payload); err != nil {
				t.Fatal(err)
			}
			if err := receiveBytes(conn, payload); err != nil {
				t.Fatal(err)
			}
			if err := bridge.Close(ctx); err != nil {
				t.Fatal(err)
			}
			select {
			case <-bridge.Done():
			default:
				t.Fatal("Close returned before Done")
			}
		})
	}
}

func TestBridgeRequiresLoopbackAndCredentials(t *testing.T) {
	wire, _ := newPacketWire(t)
	loopback := netip.MustParseAddrPort("127.0.0.1:12345")
	certificate := newTestProxyCertificate(t).Certificate[0]
	for _, opts := range []Options{
		bridgeOptions(netip.MustParseAddrPort("192.0.2.1:12345"), certificate),
		bridgeOptions(netip.MustParseAddrPort("127.0.0.1:0"), certificate),
		bridgeOptions(loopback, nil),
		bridgeOptions(loopback, []byte("invalid DER")),
		{ProxyAddr: loopback, ProxyCertificate: certificate, Username: testUsername, Password: testPassword},
	} {
		if _, err := New(wire, opts); err == nil {
			t.Fatal("invalid bridge options were accepted")
		}
	}
	for _, creds := range [][2]string{{testUsername, ""}, {strings.Repeat("x", 256), testPassword}} {
		opts := bridgeOptions(loopback, certificate)
		opts.Username, opts.Password = creds[0], creds[1]
		if _, err := New(wire, opts); err == nil {
			t.Fatal("invalid bridge credentials were accepted")
		}
	}
	if wire.ctx.Err() != nil {
		t.Fatal("New acquired ownership of the device on error")
	}
}

type failingPacketWire struct {
	*packetWire
	err error
}

func (w failingPacketWire) Read([]byte) (int, error) { return 0, w.err }

func TestBridgeReportsDeviceFailure(t *testing.T) {
	wire, _ := newPacketWire(t)
	failure := errors.New("test device read failure")
	certificate := newTestProxyCertificate(t).Certificate[0]
	bridge, err := New(failingPacketWire{wire, failure}, bridgeOptions(netip.MustParseAddrPort("127.0.0.1:12345"), certificate))
	if err != nil {
		t.Fatal(err)
	}
	ctx, cancel := context.WithTimeout(t.Context(), 3*time.Second)
	defer cancel()
	if err := bridge.Wait(ctx); !errors.Is(err, failure) || !errors.Is(bridge.Err(), failure) {
		t.Fatalf("did not report device failure: %v, Err: %v", err, bridge.Err())
	}
}
