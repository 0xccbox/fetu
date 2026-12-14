//go:build windows

package main

import (
	"net"
	"os"
	"testing"
	"unsafe"
)

func TestWindowsWFPStructABISizes(t *testing.T) {
	// Проверяем размеры ключевых структур Windows SDK 10.0.26100.0 под amd64,
	// чтобы FwpmSession/SubLayer/Filter не разъезжались по выравниванию.
	if got := unsafe.Sizeof(fwpmSession0{}); got != 72 {
		t.Fatalf("fwpmSession0 size = %d, want 72", got)
	}
	if got := unsafe.Sizeof(fwpmSublayer0{}); got != 72 {
		t.Fatalf("fwpmSublayer0 size = %d, want 72", got)
	}
	if got := unsafe.Sizeof(fwpValue0{}); got != 16 {
		t.Fatalf("fwpValue0 size = %d, want 16", got)
	}
	if got := unsafe.Sizeof(fwpmFilterCondition0{}); got != 40 {
		t.Fatalf("fwpmFilterCondition0 size = %d, want 40", got)
	}
	if got := unsafe.Sizeof(fwpmAction0{}); got != 20 {
		t.Fatalf("fwpmAction0 size = %d, want 20", got)
	}
	filter := fwpmFilter0{}
	if got := unsafe.Sizeof(filter); got != 200 {
		t.Fatalf("fwpmFilter0 size = %d, want 200", got)
	}
	for _, field := range []struct {
		name      string
		got, want uintptr
	}{
		{"action", unsafe.Offsetof(filter.action), 128},
		{"context union", unsafe.Offsetof(filter.contextUnion), 152},
		{"reserved", unsafe.Offsetof(filter.reserved), 168},
		{"filterId", unsafe.Offsetof(filter.filterId), 176},
		{"effectiveWeight", unsafe.Offsetof(filter.effectiveWeight), 184},
	} {
		if field.got != field.want {
			t.Errorf("%s offset = %d, want %d", field.name, field.got, field.want)
		}
	}
}

func TestWindowsLoopbackListenerHasExpectedOwner(t *testing.T) {
	listener, err := listenService()
	if err != nil {
		t.Fatal(err)
	}
	defer listener.Close()
	port := listener.Addr().(*net.TCPAddr).Port
	if !ownsWindowsListener(port, uint32(os.Getpid())) {
		t.Fatal("Windows did not report this process as the owner of the loopback port")
	}
	if ownsWindowsListener(port, 0) {
		t.Fatal("a different process must not be accepted as the listener owner")
	}
}
