package main

import (
	"context"
	"net"
	"strconv"
	"strings"
	"syscall"
	"time"
)

// dialPhysicalTCP устанавливает TCP-соединение через выбранный физический интерфейс
// в обход активного TUN, используя платформенную привязку сокета.
func dialPhysicalTCP(
	host string,
	port int,
	timeout time.Duration,
	bindSocket func(iface *net.Interface, isV4 bool, network string, fd uintptr) error,
) (bool, bool) {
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
				sockErr = bindSocket(iface, isV4, network, fd)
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
	conn, err := dialer.DialContext(ctx, network, net.JoinHostPort(host, strconv.Itoa(port)))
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
		if isVirtualOrTunnelAdapter(strings.ToLower(iface.Name)) {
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
	for _, prefix := range []string{"tun", "utun", "tap", "wg", "veth", "br-", "feth"} {
		if strings.HasPrefix(lower, prefix) {
			return true
		}
	}
	for _, token := range []string{
		"fetu", "wintun", "wireguard", "tailscale", "sing", "loopback",
		"vethernet", "hyper-v", "wsl", "docker", "vmware", "virtualbox", "vbox",
		"teredo", "isatap", "podman", "cni", "flannel", "calico",
	} {
		if strings.Contains(lower, token) {
			return true
		}
	}
	return false
}
