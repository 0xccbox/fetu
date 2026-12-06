//go:build windows

package main

import (
	"unsafe"

	"golang.org/x/sys/windows"
)

const (
	fwpmSessionFlagDynamic     uint32 = 0x00000001
	fwpmFilterFlagNone         uint32 = 0x00000000
	fwpActionBlock             uint32 = 0x00001001 // 0x0001 | TERMINATING
	fwpActionPermit            uint32 = 0x00001002 // 0x0002 | TERMINATING
	fwpMatchEqual              uint32 = 0
	fwpMatchFlagsAllSet        uint32 = 6
	fwpDataTypeUint8           uint32 = 1
	fwpDataTypeUint16          uint32 = 2
	fwpDataTypeUint32          uint32 = 3
	fwpDataTypeUint64          uint32 = 4
	fwpDataTypeByteBlob        uint32 = 12
	fwpDataTypeV4AddrMask      uint32 = 256
	fwpDataTypeV6AddrMask      uint32 = 257
	fwpConditionFlagIsLoopback uint32 = 0x00000001
)

var (
	fwpuclnt                        = windows.NewLazySystemDLL("fwpuclnt.dll")
	iphlpapi                        = windows.NewLazySystemDLL("iphlpapi.dll")
	procFwpmEngineOpen0             = fwpuclnt.NewProc("FwpmEngineOpen0")
	procFwpmEngineClose0            = fwpuclnt.NewProc("FwpmEngineClose0")
	procFwpmTransactionBegin0       = fwpuclnt.NewProc("FwpmTransactionBegin0")
	procFwpmTransactionCommit0      = fwpuclnt.NewProc("FwpmTransactionCommit0")
	procFwpmTransactionAbort0       = fwpuclnt.NewProc("FwpmTransactionAbort0")
	procFwpmSubLayerAdd0            = fwpuclnt.NewProc("FwpmSubLayerAdd0")
	procFwpmFilterAdd0              = fwpuclnt.NewProc("FwpmFilterAdd0")
	procFwpmFilterDeleteById0       = fwpuclnt.NewProc("FwpmFilterDeleteById0")
	procFwpmGetAppIdFromFileName0   = fwpuclnt.NewProc("FwpmGetAppIdFromFileName0")
	procFwpmFreeMemory0             = fwpuclnt.NewProc("FwpmFreeMemory0")
	procConvertInterfaceAliasToLuid = iphlpapi.NewProc("ConvertInterfaceAliasToLuid")
)

var (
	guidSublayerKillSwitch = windows.GUID{
		Data1: 0x7a42c5d1, Data2: 0x93f0, Data3: 0x4b91,
		Data4: [8]byte{0x8d, 0x1a, 0x2c, 0x73, 0x6f, 0x8e, 0x11, 0x01},
	}
	guidLayerALEAuthConnectV4 = windows.GUID{
		Data1: 0xc38d57d1, Data2: 0x05a7, Data3: 0x4c33,
		Data4: [8]byte{0x90, 0x4f, 0x7f, 0xbc, 0xee, 0xe6, 0x0e, 0x82},
	}
	guidLayerALEAuthConnectV6 = windows.GUID{
		Data1: 0x4a72393b, Data2: 0x319f, Data3: 0x44bc,
		Data4: [8]byte{0x84, 0xc3, 0xba, 0x54, 0xdc, 0xb3, 0xb6, 0xb4},
	}
	guidCondALEAppID = windows.GUID{
		Data1: 0xd78e1e87, Data2: 0x8644, Data3: 0x4ea5,
		Data4: [8]byte{0x94, 0x37, 0xd8, 0x09, 0xec, 0xef, 0xc9, 0x71},
	}
	guidCondLocalInterface = windows.GUID{
		Data1: 0x4cd62a49, Data2: 0x59c3, Data3: 0x4969,
		Data4: [8]byte{0xb7, 0xf3, 0xbd, 0xa5, 0xd3, 0x28, 0x90, 0xa4},
	}
	guidCondRemoteAddr = windows.GUID{
		Data1: 0xb235ae9a, Data2: 0x1d64, Data3: 0x49b8,
		Data4: [8]byte{0xa4, 0x4c, 0x5f, 0xf3, 0xd9, 0x09, 0x50, 0x45},
	}
	guidCondRemotePort = windows.GUID{
		Data1: 0xc35a604d, Data2: 0xd22b, Data3: 0x4e1a,
		Data4: [8]byte{0x91, 0xb4, 0x68, 0xf6, 0x74, 0xee, 0x67, 0x4b},
	}
	guidCondIPProtocol = windows.GUID{
		Data1: 0x3971ef2b, Data2: 0x623e, Data3: 0x4f9a,
		Data4: [8]byte{0x8c, 0xb1, 0x6e, 0x79, 0xb8, 0x06, 0xb9, 0xa7},
	}
	guidCondFlags = windows.GUID{
		Data1: 0x632ce23b, Data2: 0x5167, Data3: 0x435c,
		Data4: [8]byte{0x86, 0xd7, 0xe9, 0x03, 0x68, 0x4a, 0xa8, 0x0c},
	}
)

type fwpmDisplayData0 struct {
	name        *uint16
	description *uint16
}

type fwpByteBlob struct {
	size uint32
	_    uint32
	data *byte
}

type fwpmSession0 struct {
	sessionKey           windows.GUID
	displayData          fwpmDisplayData0
	flags                uint32
	txnWaitTimeoutInMSec uint32
	processId            uint32
	_                    uint32
	sid                  *byte
	username             *uint16
	kernelMode           int32
	_                    int32
}

type fwpmSublayer0 struct {
	subLayerKey  windows.GUID
	displayData  fwpmDisplayData0
	flags        uint32
	_            uint32
	providerKey  *windows.GUID
	providerData fwpByteBlob
	weight       uint16
	_            [6]byte
}

type fwpValue0 struct {
	dataType uint32
	_        uint32
	value    uintptr
}

type fwpmFilterCondition0 struct {
	fieldKey       windows.GUID
	matchType      uint32
	_              uint32
	conditionValue fwpValue0
}

type fwpmAction0 struct {
	actionType uint32
	filterType windows.GUID
}

type fwpmFilter0 struct {
	filterKey           windows.GUID
	displayData         fwpmDisplayData0
	flags               uint32
	_                   uint32
	providerKey         *windows.GUID
	providerData        fwpByteBlob
	layerKey            windows.GUID
	subLayerKey         windows.GUID
	weight              fwpValue0
	numFilterConditions uint32
	_                   uint32
	filterCondition     *fwpmFilterCondition0
	action              fwpmAction0
	providerContext     [2]uint64
	reserved            *windows.GUID
	filterId            uint64
	effectiveWeight     fwpValue0
}

type fwpV4AddrAndMask struct {
	addr uint32
	mask uint32
}

type fwpV6AddrAndMask struct {
	addr         [16]byte
	prefixLength uint8
}

func lookupInterfaceLUID(alias string) (uint64, bool) {
	ptr, err := windows.UTF16PtrFromString(alias)
	if err != nil {
		return 0, false
	}
	var luid uint64
	rc, _, _ := procConvertInterfaceAliasToLuid.Call(uintptr(unsafe.Pointer(ptr)), uintptr(unsafe.Pointer(&luid)))
	if rc != 0 || luid == 0 {
		return 0, false
	}
	return luid, true
}

func mustUTF16Ptr(s string) *uint16 {
	ptr, _ := windows.UTF16PtrFromString(s)
	return ptr
}
