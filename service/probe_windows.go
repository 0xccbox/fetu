//go:build windows

package main

import (
	"context"
	"encoding/binary"
	"fmt"
	"net"
	"strings"
	"syscall"
	"time"
)

const (
	ipProtoIP   = 0
	ipProtoIPv6 = 41
	ipUnicastIf = 31
)

type windowsProber struct{}

func newPlatformProber() netProber { return windowsProber{} }

// ProbeTCP пытается установить TCP-рукопожатие напрямую через физический интерфейс
// в обход Wintun (`IP_UNICAST_IF`), чтобы canary-зонд не искажался активным туннелем.
func (windowsProber) ProbeTCP(host string, port int, timeout time.Duration) (bool, bool) {
	iface, localIP := findPhysicalInterface()
	if iface == nil || localIP == nil {
		return false, false
	}
	isV4 := localIP.To4() != nil
	dialer := &net.Dialer{
		Timeout:   timeout,
		LocalAddr: &net.TCPAddr{IP: localIP},
		Control: func(network, _ string, c syscall.RawConn) error {
			var sockErr error
			if err := c.Control(func(fd uintptr) {
				idx := uint32(iface.Index)
				if isV4 && (network == "tcp4" || network == "tcp") {
					var buf [4]byte
					binary.BigEndian.PutUint32(buf[:], idx)
					v := int(int32(binary.LittleEndian.Uint32(buf[:])))
					sockErr = syscall.SetsockoptInt(syscall.Handle(fd), ipProtoIP, ipUnicastIf, v)
				} else if !isV4 && (network == "tcp6" || network == "tcp") {
					sockErr = syscall.SetsockoptInt(syscall.Handle(fd), ipProtoIPv6, ipUnicastIf, int(idx))
				}
			}); err != nil {
				return err
			}
			return sockErr
		},
	}
	network := "tcp6"
	if isV4 {
		network = "tcp4"
	}
	ctx, cancel := context.WithTimeout(context.Background(), timeout)
	defer cancel()
	conn, err := dialer.DialContext(ctx, network, fmt.Sprintf("%s:%d", host, port))
	if err != nil {
		return true, false
	}
	_ = conn.Close()
	return true, true
}

func findPhysicalInterface() (*net.Interface, net.IP) {
	ifaces, err := net.Interfaces()
	if err != nil {
		return nil, nil
	}
	var fallbackIface *net.Interface
	var fallbackV6 net.IP
	for i := range ifaces {
		iface := &ifaces[i]
		if iface.Flags&net.FlagUp == 0 || iface.Flags&net.FlagLoopback != 0 {
			continue
		}
		lower := strings.ToLower(iface.Name)
		if isVirtualOrTunnelAdapter(lower) {
			continue
		}
		addrs, err := iface.Addrs()
		if err != nil {
			continue
		}
		for _, addr := range addrs {
			ipNet, ok := addr.(*net.IPNet)
			if !ok {
				continue
			}
			ip := ipNet.IP
			if ip.IsLoopback() || ip.IsLinkLocalUnicast() || ip.IsMulticast() {
				continue
			}
			if v4 := ip.To4(); v4 != nil {
				return iface, v4
			}
			if fallbackIface == nil && ip.To16() != nil && ip.IsGlobalUnicast() {
				fallbackIface = iface
				fallbackV6 = ip.To16()
			}
		}
	}
	return fallbackIface, fallbackV6
}

func isVirtualOrTunnelAdapter(lower string) bool {
	for _, token := range []string{
		"fetu", "wintun", "wireguard", "tailscale", "sing", "loopback",
		"vethernet", "hyper-v", "wsl", "docker", "vmware", "virtualbox", "vbox",
		"teredo", "isatap",
	} {
		if strings.Contains(lower, token) {
			return true
		}
	}
	return false
}
