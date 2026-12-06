//go:build windows

package main

import (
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
	if got := unsafe.Sizeof(fwpmFilter0{}); got != 200 {
		t.Fatalf("fwpmFilter0 size = %d, want 200", got)
	}
}
