//go:build windows

package main

import (
	"encoding/binary"
	"net"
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
	return dialPhysicalTCP(host, port, timeout, func(iface *net.Interface, isV4 bool, network string, fd uintptr) error {
		idx := uint32(iface.Index)
		if isV4 && (network == "tcp4" || network == "tcp") {
			var buf [4]byte
			binary.BigEndian.PutUint32(buf[:], idx)
			v := int(int32(binary.LittleEndian.Uint32(buf[:])))
			return syscall.SetsockoptInt(syscall.Handle(fd), ipProtoIP, ipUnicastIf, v)
		}
		if !isV4 && (network == "tcp6" || network == "tcp") {
			return syscall.SetsockoptInt(syscall.Handle(fd), ipProtoIPv6, ipUnicastIf, int(idx))
		}
		return nil
	})
}
