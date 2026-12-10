//go:build windows

package main

import (
	"context"
	"net"
	"syscall"
	"unsafe"

	"golang.org/x/sys/windows"
)

var extendedTCPTable = iphlpapi.NewProc("GetExtendedTcpTable")

func listenService() (net.Listener, error) {
	config := net.ListenConfig{Control: func(_, _ string, raw syscall.RawConn) error {
		var sockErr error
		err := raw.Control(func(socket uintptr) {
			const exclusiveAddrUse = ^windows.SO_REUSEADDR
			sockErr = windows.SetsockoptInt(windows.Handle(socket), windows.SOL_SOCKET, exclusiveAddrUse, 1)
		})
		if err != nil {
			return err
		}
		return sockErr
	}}
	return config.Listen(context.Background(), "tcp4", "127.0.0.1:0")
}

func ownsCoreListener(process coreProcess, port int) bool {
	exec, ok := process.(*execProcess)
	if !ok {
		return true // Двойники процесса в модульных тестах.
	}
	if exec.cmd.Process == nil {
		return false
	}
	return ownsWindowsListener(port, uint32(exec.cmd.Process.Pid))
}

func ownsWindowsListener(port int, processID uint32) bool {
	const (
		tcpOwnerPIDListener = 3
		maxTableBytes       = 4 << 20
		loopbackIPv4        = 0x0100007f
		wordsPerRow         = 6
	)
	var size uint32
	if rc, _, _ := extendedTCPTable.Call(0, uintptr(unsafe.Pointer(&size)), 0, windows.AF_INET, tcpOwnerPIDListener, 0); rc != uintptr(windows.ERROR_INSUFFICIENT_BUFFER) {
		return false
	}
	if size < 4 || size > maxTableBytes {
		return false
	}
	words := make([]uint32, (size+3)/4)
	if rc, _, _ := extendedTCPTable.Call(uintptr(unsafe.Pointer(&words[0])), uintptr(unsafe.Pointer(&size)), 0, windows.AF_INET, tcpOwnerPIDListener, 0); rc != 0 {
		return false
	}
	count := int(words[0])
	if count > (len(words)-1)/wordsPerRow {
		return false
	}
	networkPort := uint32((port&0xff)<<8 | port>>8)
	for row := range count {
		offset := 1 + row*wordsPerRow
		if words[offset+1] == loopbackIPv4 && words[offset+2]&0xffff == networkPort && words[offset+5] == processID {
			return true
		}
	}
	return false
}
