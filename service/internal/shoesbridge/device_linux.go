package shoesbridge

import (
	"errors"
	"fmt"
	"os"
	"strings"
	"time"

	"golang.org/x/sys/unix"
)

type linuxDevice struct {
	*os.File
	name string
	mtu  uint32
}

func (d *linuxDevice) Name() string { return d.name }
func (d *linuxDevice) MTU() uint32  { return d.mtu }

// OpenDevice opens a Linux TUN interface. The caller configures and brings up
// the interface, and independently owns routes, DNS and firewall settings.
func OpenDevice(opts DeviceOptions) (Device, error) {
	if !validMTU(opts.MTU) || opts.Name == "" || strings.ContainsAny(opts.Name, "\x00%/: \t\r\n") {
		return nil, errors.New("invalid Linux TUN name or MTU")
	}
	request, err := unix.NewIfreq(opts.Name)
	if err != nil {
		return nil, fmt.Errorf("invalid Linux TUN name: %w", err)
	}
	fd, err := unix.Open("/dev/net/tun", unix.O_RDWR|unix.O_CLOEXEC|unix.O_NONBLOCK, 0)
	if err != nil {
		return nil, fmt.Errorf("open Linux TUN: %w", err)
	}
	request.SetUint16(unix.IFF_TUN | unix.IFF_NO_PI | unix.IFF_TUN_EXCL)
	if err := unix.IoctlIfreq(fd, unix.TUNSETIFF, request); err != nil {
		_ = unix.Close(fd)
		return nil, fmt.Errorf("create Linux TUN: %w", err)
	}
	// The descriptor is already nonblocking so os.NewFile can register it
	// with the Go poller and interrupt a blocked Read during Close.
	file := os.NewFile(uintptr(fd), "/dev/net/tun")
	if err := file.SetReadDeadline(time.Time{}); err != nil {
		_ = file.Close()
		return nil, fmt.Errorf("Linux TUN requires pollable I/O: %w", err)
	}
	return &linuxDevice{File: file, name: request.Name(), mtu: opts.MTU}, nil
}
