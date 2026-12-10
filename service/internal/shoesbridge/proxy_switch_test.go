package shoesbridge

import (
	"context"
	"errors"
	"io"
	"net"
	"testing"
	"time"

	M "github.com/sagernet/sing/common/metadata"
)

func TestBridgeSwapProxyDrainsOldFlows(t *testing.T) {
	const hostPort = "resolver.example:853"
	dest := M.ParseSocksaddr(hostPort)
	mock := func(banner string) func(net.Conn) error {
		return func(conn net.Conn) error {
			if err := acceptConnect(conn, dest); err != nil {
				return err
			}
			if err := receiveBytes(conn, "query"); err != nil {
				return err
			}
			if _, err := io.WriteString(conn, banner); err != nil {
				return err
			}
			return readPeerClosed(conn)
		}
	}
	oldAddr, oldCert := serveSOCKS(t, mock("old"))
	newAddr, newCert := serveSOCKS(t, mock("new"))
	wire, _ := newPacketWire(t)
	bridge, err := New(wire, bridgeOptions(oldAddr, oldCert))
	if err != nil {
		t.Fatal(err)
	}
	ctx, cancel := context.WithTimeout(t.Context(), 3*time.Second)
	defer cancel()
	defer bridge.Close(ctx)

	oldConn, err := bridge.DialTCP(ctx, hostPort)
	if err != nil {
		t.Fatal(err)
	}
	defer oldConn.Close()
	drained, err := bridge.SwapProxy(newAddr, testUsername, testPassword, newCert)
	if err != nil {
		t.Fatal(err)
	}
	select {
	case <-drained:
		t.Fatal("old generation reported drained with an active stream")
	default:
	}
	newConn, err := bridge.DialTCP(ctx, hostPort)
	if err != nil {
		t.Fatal(err)
	}
	defer newConn.Close()
	for _, stream := range []struct {
		conn net.Conn
		want string
	}{{oldConn, "old"}, {newConn, "new"}} {
		deadline, _ := ctx.Deadline()
		_ = stream.conn.SetDeadline(deadline)
		if _, err := io.WriteString(stream.conn, "query"); err != nil {
			t.Fatal(err)
		}
		if err := receiveBytes(stream.conn, stream.want); err != nil {
			t.Fatal(err)
		}
	}
	_ = oldConn.Close()
	select {
	case <-drained:
	case <-ctx.Done():
		t.Fatal("old proxy did not drain")
	}
	if err := bridge.Close(ctx); err != nil {
		t.Fatal(err)
	}
	if _, err := newConn.Write([]byte{0}); !errors.Is(err, net.ErrClosed) {
		t.Fatalf("active public TCP dial was not closed: %v", err)
	}
	if _, err := bridge.DialTCP(ctx, hostPort); !errors.Is(err, net.ErrClosed) {
		t.Fatalf("closed bridge accepted a dial: %v", err)
	}
	if _, err := bridge.SwapProxy(oldAddr, testUsername, testPassword, oldCert); !errors.Is(err, net.ErrClosed) {
		t.Fatalf("closed bridge accepted a proxy swap: %v", err)
	}
}
