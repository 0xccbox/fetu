//go:build linux

package main

import (
	"net"
	"time"

	"golang.org/x/sys/unix"
)

type linuxProber struct{}

func newPlatformProber() netProber { return linuxProber{} }

// ProbeTCP привязывает сокет напрямую к физическому интерфейсу (`SO_BINDTODEVICE`),
// чтобы canary-зонд шёл в обход TUN-маршрутизации.
func (linuxProber) ProbeTCP(host string, port int, timeout time.Duration) (bool, bool) {
	return dialPhysicalTCP(host, port, timeout, func(iface *net.Interface, _ bool, _ string, fd uintptr) error {
		return unix.SetsockoptString(int(fd), unix.SOL_SOCKET, unix.SO_BINDTODEVICE, iface.Name)
	})
}
