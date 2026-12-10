package shoesbridge

import (
	"errors"
	"fmt"
	"io"
	"net"
	"strings"
	"sync"
	"syscall"
	"unsafe"

	"golang.org/x/sys/windows"
)

const wintunRingCapacity = 8 << 20

type wintunDevice struct {
	name       string
	mtu        uint32
	module     windows.Handle
	api        wintunAPI
	adapter    uintptr
	session    uintptr
	readEvent  windows.Handle
	stopEvent  windows.Handle
	stopped    chan struct{}
	closeOnce  sync.Once
	closeErr   error
	operations sync.RWMutex
}

type wintunAPI struct {
	createAdapter, closeAdapter, startSession, endSession, getReadEvent uintptr
	receive, releaseReceive, allocateSend, send                         uintptr
}

// OpenDevice creates a Wintun adapter and packet session. The caller owns
// system MTU, addresses, routes, DNS, and firewall policy.
func OpenDevice(opts DeviceOptions) (Device, error) {
	if !validMTU(opts.MTU) || strings.TrimSpace(opts.Name) == "" || strings.ContainsAny(opts.Name, "\r\n") {
		return nil, errors.New("invalid Wintun adapter name or MTU")
	}
	name, err := windows.UTF16FromString(opts.Name)
	if err != nil || len(name) > 128 {
		return nil, errors.New("invalid Wintun adapter name")
	}
	d := &wintunDevice{name: opts.Name, mtu: opts.MTU, stopped: make(chan struct{})}
	d.module, err = loadWintun(opts.CoreDir, opts.WintunSHA256)
	if err != nil {
		return nil, err
	}
	if err := d.api.load(d.module); err != nil {
		_ = d.Close()
		return nil, err
	}
	d.stopEvent, err = windows.CreateEvent(nil, 1, 0, nil)
	if err != nil {
		_ = d.Close()
		return nil, fmt.Errorf("create Wintun stop event: %w", err)
	}
	kind := [...]uint16{'F', 'e', 't', 'u', 0}
	adapter, _, errNo := syscall.SyscallN(d.api.createAdapter, uintptr(unsafe.Pointer(&name[0])), uintptr(unsafe.Pointer(&kind[0])), 0)
	if adapter == 0 {
		_ = d.Close()
		return nil, fmt.Errorf("create Wintun adapter: %w", errNo)
	}
	d.adapter = adapter
	session, _, errNo := syscall.SyscallN(d.api.startSession, d.adapter, wintunRingCapacity)
	if session == 0 {
		_ = d.Close()
		return nil, fmt.Errorf("start Wintun session: %w", errNo)
	}
	d.session = session
	readEvent, _, errNo := syscall.SyscallN(d.api.getReadEvent, d.session)
	if readEvent == 0 || windows.Handle(readEvent) == windows.InvalidHandle {
		_ = d.Close()
		return nil, fmt.Errorf("get Wintun read event: %w", errNo)
	}
	d.readEvent = windows.Handle(readEvent)
	return d, nil
}

func (a *wintunAPI) load(module windows.Handle) error {
	functions := []struct {
		name string
		addr *uintptr
	}{
		{"WintunCreateAdapter", &a.createAdapter}, {"WintunCloseAdapter", &a.closeAdapter},
		{"WintunStartSession", &a.startSession}, {"WintunEndSession", &a.endSession},
		{"WintunGetReadWaitEvent", &a.getReadEvent}, {"WintunReceivePacket", &a.receive},
		{"WintunReleaseReceivePacket", &a.releaseReceive}, {"WintunAllocateSendPacket", &a.allocateSend},
		{"WintunSendPacket", &a.send},
	}
	for _, function := range functions {
		address, err := windows.GetProcAddress(module, function.name)
		if err != nil {
			return fmt.Errorf("resolve %s: %w", function.name, err)
		}
		*function.addr = address
	}
	return nil
}

func (d *wintunDevice) Name() string { return d.name }
func (d *wintunDevice) MTU() uint32  { return d.mtu }

func (d *wintunDevice) Read(buf []byte) (int, error) {
	d.operations.RLock()
	defer d.operations.RUnlock()
	events := [...]windows.Handle{d.stopEvent, d.readEvent}
	for {
		select {
		case <-d.stopped:
			return 0, net.ErrClosed
		default:
		}
		var size uint32
		packet, _, errNo := syscall.SyscallN(d.api.receive, d.session, uintptr(unsafe.Pointer(&size)))
		if packet != 0 {
			if size == 0 || size > uint32(len(buf)) {
				syscall.SyscallN(d.api.releaseReceive, d.session, packet)
				continue
			}
			n := copy(buf, wintunPacketBytes(packet, int(size)))
			syscall.SyscallN(d.api.releaseReceive, d.session, packet)
			return n, nil
		}
		if !errors.Is(errNo, windows.ERROR_NO_MORE_ITEMS) {
			return 0, fmt.Errorf("receive Wintun packet: %w", errNo)
		}
		// Bounded wait still terminates if signaling the stop event fails.
		event, err := windows.WaitForMultipleObjects(events[:], false, 1000)
		if err != nil {
			return 0, fmt.Errorf("wait for Wintun packet: %w", err)
		}
		switch event {
		case windows.WAIT_OBJECT_0:
			return 0, net.ErrClosed
		case windows.WAIT_OBJECT_0 + 1, uint32(windows.WAIT_TIMEOUT):
		default:
			return 0, errors.New("unexpected Wintun read event")
		}
	}
}

func (d *wintunDevice) Write(buf []byte) (int, error) {
	if len(buf) == 0 || len(buf) > maxMTU {
		return 0, io.ErrShortBuffer
	}
	d.operations.RLock()
	defer d.operations.RUnlock()
	select {
	case <-d.stopped:
		return 0, net.ErrClosed
	default:
	}
	packet, _, errNo := syscall.SyscallN(d.api.allocateSend, d.session, uintptr(len(buf)))
	if packet == 0 {
		if errors.Is(errNo, windows.ERROR_BUFFER_OVERFLOW) {
			return len(buf), nil // Packet dropped by a congested ring.
		}
		return 0, fmt.Errorf("allocate Wintun packet: %w", errNo)
	}
	copy(wintunPacketBytes(packet, len(buf)), buf)
	syscall.SyscallN(d.api.send, d.session, packet)
	return len(buf), nil
}

// wintunPacketBytes views foreign memory, valid only until that packet is
// released or sent, while the session is kept alive by the operations lock.
func wintunPacketBytes(address uintptr, size int) []byte {
	return unsafe.Slice(*(**byte)(unsafe.Pointer(&address)), size)
}

func (d *wintunDevice) Close() error {
	d.closeOnce.Do(func() {
		close(d.stopped)
		if d.stopEvent != 0 {
			d.closeErr = windows.SetEvent(d.stopEvent)
		}
		d.operations.Lock()
		defer d.operations.Unlock()
		if d.session != 0 {
			syscall.SyscallN(d.api.endSession, d.session)
		}
		if d.adapter != 0 {
			syscall.SyscallN(d.api.closeAdapter, d.adapter)
		}
		if d.stopEvent != 0 {
			d.closeErr = errors.Join(d.closeErr, windows.CloseHandle(d.stopEvent))
		}
		d.closeErr = errors.Join(d.closeErr, windows.FreeLibrary(d.module))
	})
	return d.closeErr
}
