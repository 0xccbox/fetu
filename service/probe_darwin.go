//go:build darwin

package main

import (
	"net"
	"time"

	"golang.org/x/sys/unix"
)

type darwinProber struct{}

func newPlatformProber() netProber { return darwinProber{} }

// ProbeTCP привязывает сокет напрямую к физическому интерфейсу macOS
// (`IP_BOUND_IF` / `IPV6_BOUND_IF`), обходя активный utun.
func (darwinProber) ProbeTCP(host string, port int, timeout time.Duration) (bool, bool) {
	return dialPhysicalTCP(host, port, timeout, func(iface *net.Interface, isV4 bool, network string, fd uintptr) error {
		if isV4 && (network == "tcp4" || network == "tcp") {
			return unix.SetsockoptInt(int(fd), unix.IPPROTO_IP, unix.IP_BOUND_IF, iface.Index)
		}
		if !isV4 && (network == "tcp6" || network == "tcp") {
			return unix.SetsockoptInt(int(fd), unix.IPPROTO_IPV6, unix.IPV6_BOUND_IF, iface.Index)
		}
		return nil
	})
}
