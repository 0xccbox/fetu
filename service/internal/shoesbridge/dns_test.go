package shoesbridge

import (
	"bytes"
	"context"
	"encoding/binary"
	"errors"
	"net"
	"net/netip"
	"testing"
	"time"

	"gvisor.dev/gvisor/pkg/tcpip"
	"gvisor.dev/gvisor/pkg/tcpip/adapters/gonet"
	"gvisor.dev/gvisor/pkg/tcpip/network/ipv4"
)

func TestBridgeInterceptsTCPAndUDPDNS(t *testing.T) {
	query := []byte{0xab, 0xcd, 0x01, 0x00, 0, 1, 0, 0, 0, 0, 0, 0, 1, 'x', 0, 0, 1, 0, 1}
	answer := bytes.Clone(query)
	answer[2] = 0x81
	answer[3] = 0x83 // NXDOMAIN response to the original question.
	for _, network := range []string{"tcp", "udp"} {
		t.Run(network, func(t *testing.T) {
			wire, client := newPacketWire(t)
			certificate := newTestProxyCertificate(t).Certificate[0]
			opts := bridgeOptions(netip.MustParseAddrPort("127.0.0.1:12345"), certificate)
			opts.DNSQuery = func(_ context.Context, received []byte) ([]byte, error) {
				if !bytes.Equal(received, query) {
					t.Error("DNS handler received malformed query")
					return nil, errors.New("malformed DNS query")
				}
				return bytes.Clone(answer), nil
			}
			bridge, err := New(wire, opts)
			if err != nil {
				t.Fatal(err)
			}
			ctx, cancel := context.WithTimeout(t.Context(), 3*time.Second)
			defer cancel()
			defer bridge.Close(ctx)

			dest := tcpip.FullAddress{NIC: 1, Addr: tcpip.AddrFrom4([4]byte{198, 51, 100, 53}), Port: 53}
			var conn net.Conn
			if network == "tcp" {
				conn, err = gonet.DialContextTCP(ctx, client, dest, ipv4.ProtocolNumber)
			} else {
				conn, err = gonet.DialUDP(client, nil, &dest, ipv4.ProtocolNumber)
			}
			if err != nil {
				t.Fatal(err)
			}
			defer conn.Close()
			deadline, _ := ctx.Deadline()
			_ = conn.SetDeadline(deadline)
			out, want := query, answer
			if network == "tcp" {
				out = append(binary.BigEndian.AppendUint16(nil, uint16(len(query))), query...)
				want = append(binary.BigEndian.AppendUint16(nil, uint16(len(answer))), answer...)
			}
			if _, err := conn.Write(out); err != nil {
				t.Fatal(err)
			}
			if err := receiveBytes(conn, string(want)); err != nil {
				t.Fatal(err)
			}
			if err := bridge.Close(ctx); err != nil {
				t.Fatal(err)
			}
		})
	}
}
