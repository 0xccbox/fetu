//go:build windows

package main

import (
	"fmt"
	"net/netip"
	"os"
	"runtime"
	"sync"
	"time"
	"unsafe"

	"golang.org/x/sys/windows"
)

// wfpKillSwitch использует динамическую WFP-сессию (`FWPM_SESSION_FLAG_DYNAMIC`):
// при остановке или падении службы Windows-ядро мгновенно удаляет все фильтры,
// исключая риск навсегда заблокировать интернет пользователю.
type wfpPolicy struct {
	handle   windows.Handle
	sublayer windows.GUID
	record   *[]uint64
}

type wfpKillSwitch struct {
	mu          sync.Mutex
	engine      wfpPolicy
	tunFilterV4 uint64
	tunFilterV6 uint64
	corePath    string
	tunAlias    string
	allowLAN    bool
	armed       bool
	filterIDs   []uint64
	shoes       bool
	shoesTun    []uint64
	shoesPeers  []netip.Addr
}

func newPlatformKillSwitch() killSwitchManager {
	return &wfpKillSwitch{}
}

func (k *wfpKillSwitch) Supported() bool { return true }

func (k *wfpKillSwitch) IsArmed() bool {
	k.mu.Lock()
	defer k.mu.Unlock()
	return k.armed
}

// Arm включает WFP Kill Switch; если сессия уже поднята с той же политикой,
// не сбрасывает `Block All` фильтры (без окна утечки при live-reload), а
// лишь обновляет разрешение Wintun-интерфейса.
func (k *wfpKillSwitch) Arm(corePath string, tunAlias string, allowLAN bool) error {
	k.mu.Lock()
	defer k.mu.Unlock()

	if k.armed && !k.shoes && k.engine.handle != 0 && k.corePath == corePath && k.allowLAN == allowLAN {
		if tunAlias != "" && tunAlias != k.tunAlias {
			return k.refreshTunLocked(tunAlias)
		}
		return nil
	}

	engine, err := openWFPPolicy()
	if err != nil {
		return err
	}
	var ids []uint64
	engine.record = &ids
	prevTun4, prevTun6 := k.tunFilterV4, k.tunFilterV6
	if err := k.installFilters(engine, corePath, tunAlias, allowLAN); err != nil {
		_, _, _ = procFwpmEngineClose0.Call(uintptr(engine.handle))
		return err
	}
	// Старая политика действует, пока новая не зафиксирована целиком.
	if previous := k.engine.handle; previous != 0 {
		if rc, _, _ := procFwpmEngineClose0.Call(uintptr(previous)); rc != 0 {
			_, _, _ = procFwpmEngineClose0.Call(uintptr(engine.handle))
			k.tunFilterV4, k.tunFilterV6 = prevTun4, prevTun6
			return fmt.Errorf("FwpmEngineClose0: 0x%x", rc)
		}
	}
	engine.record = nil
	k.engine = engine
	k.corePath = corePath
	k.tunAlias = tunAlias
	k.allowLAN = allowLAN
	k.armed = true
	k.filterIDs = ids
	k.shoes = false
	k.shoesTun = nil
	k.shoesPeers = nil
	return nil
}

func openWFPPolicy() (wfpPolicy, error) {
	guid, err := windows.GenerateGUID()
	if err != nil {
		return wfpPolicy{}, err
	}
	engine := wfpPolicy{sublayer: guid}
	sessName := mustUTF16Ptr("Fetu Kill Switch Session")
	sessDesc := mustUTF16Ptr("Dynamic WFP Kill Switch for Fetu VPN")
	session := fwpmSession0{
		displayData: fwpmDisplayData0{
			name:        sessName,
			description: sessDesc,
		},
		flags: fwpmSessionFlagDynamic,
	}
	r0, _, _ := procFwpmEngineOpen0.Call(0, 10, 0, uintptr(unsafe.Pointer(&session)), uintptr(unsafe.Pointer(&engine.handle)))
	runtime.KeepAlive(sessName)
	runtime.KeepAlive(sessDesc)
	runtime.KeepAlive(&session)
	if r0 != 0 {
		return wfpPolicy{}, fmt.Errorf("FwpmEngineOpen0: 0x%x", r0)
	}
	return engine, nil
}

func (k *wfpKillSwitch) RefreshTun(tunAlias string) error {
	k.mu.Lock()
	defer k.mu.Unlock()
	return k.refreshTunLocked(tunAlias)
}

func (k *wfpKillSwitch) refreshTunLocked(tunAlias string) error {
	if !k.armed || k.engine.handle == 0 || tunAlias == "" {
		return nil
	}
	var luid uint64
	var ok bool
	for delay := 25 * time.Millisecond; delay <= 800*time.Millisecond; delay *= 2 {
		if luid, ok = lookupInterfaceLUID(tunAlias); ok {
			break
		}
		time.Sleep(delay)
	}
	if !ok {
		return fmt.Errorf("tunnel interface LUID not found")
	}
	if k.shoes {
		return k.refreshShoesTun(tunAlias, luid)
	}
	r0, _, _ := procFwpmTransactionBegin0.Call(uintptr(k.engine.handle), 0)
	if r0 != 0 {
		return fmt.Errorf("FwpmTransactionBegin0: 0x%x", r0)
	}
	for _, id := range []uint64{k.tunFilterV4, k.tunFilterV6} {
		if id == 0 {
			continue
		}
		if rc, _, _ := procFwpmFilterDeleteById0.Call(uintptr(k.engine.handle), uintptr(id)); rc != 0 {
			_, _, _ = procFwpmTransactionAbort0.Call(uintptr(k.engine.handle))
			return fmt.Errorf("FwpmFilterDeleteById0: 0x%x", rc)
		}
	}
	id4, err4 := addTunPermitFilter(k.engine, guidLayerALEAuthConnectV4, luid, 12)
	id6, err6 := addTunPermitFilter(k.engine, guidLayerALEAuthConnectV6, luid, 12)
	if err4 != nil || err6 != nil {
		_, _, _ = procFwpmTransactionAbort0.Call(uintptr(k.engine.handle))
		if err4 != nil {
			return err4
		}
		return err6
	}
	if rc, _, _ := procFwpmTransactionCommit0.Call(uintptr(k.engine.handle)); rc != 0 {
		_, _, _ = procFwpmTransactionAbort0.Call(uintptr(k.engine.handle))
		return fmt.Errorf("FwpmTransactionCommit0: 0x%x", rc)
	}
	k.tunFilterV4 = id4
	k.tunFilterV6 = id6
	k.tunAlias = tunAlias
	return nil
}

func (k *wfpKillSwitch) Disarm() error {
	k.mu.Lock()
	defer k.mu.Unlock()
	if k.engine.handle != 0 {
		if rc, _, _ := procFwpmEngineClose0.Call(uintptr(k.engine.handle)); rc != 0 {
			return fmt.Errorf("FwpmEngineClose0: 0x%x", rc)
		}
		k.engine = wfpPolicy{}
	}
	k.tunFilterV4 = 0
	k.tunFilterV6 = 0
	k.armed = false
	k.filterIDs = nil
	k.shoes = false
	k.shoesTun = nil
	k.shoesPeers = nil
	return nil
}

func addWFPSubLayer(engine wfpPolicy) error {
	subName := mustUTF16Ptr("Fetu Kill Switch Sublayer")
	subDesc := mustUTF16Ptr("Blocks non-tunnel traffic while Kill Switch is enabled")
	sub := fwpmSublayer0{
		subLayerKey: engine.sublayer,
		displayData: fwpmDisplayData0{name: subName, description: subDesc},
		weight:      0x7fff,
	}
	rcSub, _, _ := procFwpmSubLayerAdd0.Call(uintptr(engine.handle), uintptr(unsafe.Pointer(&sub)), 0)
	runtime.KeepAlive(subName)
	runtime.KeepAlive(subDesc)
	runtime.KeepAlive(&sub)
	if rcSub != 0 {
		return fmt.Errorf("FwpmSubLayerAdd0: 0x%x", rcSub)
	}
	return nil
}

func (k *wfpKillSwitch) installFilters(engine wfpPolicy, corePath, tunAlias string, allowLAN bool) error {
	if rc, _, _ := procFwpmTransactionBegin0.Call(uintptr(engine.handle), 0); rc != 0 {
		return fmt.Errorf("FwpmTransactionBegin0: 0x%x", rc)
	}
	if err := addWFPSubLayer(engine); err != nil {
		_, _, _ = procFwpmTransactionAbort0.Call(uintptr(engine.handle))
		return err
	}

	fail := func(err error) error {
		_, _, _ = procFwpmTransactionAbort0.Call(uintptr(engine.handle))
		return err
	}

	// 1. Loopback всегда разрешён (Clash API, IPC службы, localhost).
	for _, layer := range []windows.GUID{guidLayerALEAuthConnectV4, guidLayerALEAuthConnectV6} {
		cond := fwpmFilterCondition0{
			fieldKey:  guidCondFlags,
			matchType: fwpMatchFlagsAllSet,
			conditionValue: fwpValue0{
				dataType: fwpDataTypeUint32,
				value:    uintptr(fwpConditionFlagIsLoopback),
			},
		}
		if _, err := addFilter(engine, layer, "Fetu Permit Loopback", fwpActionPermit, 15, []fwpmFilterCondition0{cond}); err != nil {
			return fail(err)
		}
	}

	// 2. DHCP (v4 порт 67, v6 порт 547), чтобы аренда адреса не обрывала адаптер.
	if err := addProtocolPortPermit(engine, guidLayerALEAuthConnectV4, 17, 67, 14); err != nil {
		return fail(err)
	}
	if err := addProtocolPortPermit(engine, guidLayerALEAuthConnectV6, 17, 547, 14); err != nil {
		return fail(err)
	}

	// 3. Разрешаем sing-box.exe и саму службу: ошибка разрешения AppID должна
	// отменять всю транзакцию, а не оставлять «Block All» без ядра.
	var paths []string
	if corePath != "" {
		paths = append(paths, corePath)
	}
	if exe, err := os.Executable(); err == nil && exe != "" {
		paths = append(paths, exe)
	}
	for _, appPath := range paths {
		if err := addAppPermitFilters(engine, appPath, 13); err != nil {
			return fail(err)
		}
	}

	// 4. Разрешаем трафик через интерфейс Wintun FetuVPN (если уже поднят).
	var tun4, tun6 uint64
	if luid, ok := lookupInterfaceLUID(tunAlias); tunAlias != "" && ok {
		var err error
		tun4, err = addTunPermitFilter(engine, guidLayerALEAuthConnectV4, luid, 12)
		if err != nil {
			return fail(err)
		}
		tun6, err = addTunPermitFilter(engine, guidLayerALEAuthConnectV6, luid, 12)
		if err != nil {
			return fail(err)
		}
	}

	// 5. Блокируем незашифрованный DNS (порт 53 UDP/TCP) вне loopback/ядра/TUN,
	// чтобы при allowLAN == true запросы не утекали на роутер (192.168.1.1:53).
	for _, layer := range []windows.GUID{guidLayerALEAuthConnectV4, guidLayerALEAuthConnectV6} {
		for _, proto := range []uint8{17, 6} {
			if err := addProtocolPortRule(engine, layer, "Fetu Block Non-TUN DNS", fwpActionBlock, proto, 53, 11); err != nil {
				return fail(err)
			}
		}
	}

	// 6. Link-Local и (строго при включённом обходе LAN) локальные подсети + multicast discovery.
	v4Cidrs := []string{"169.254.0.0/16"}
	v6Cidrs := []string{"fe80::/10"}
	if allowLAN {
		v4Cidrs = append(v4Cidrs, "10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16")
		v6Cidrs = append(v6Cidrs, "fc00::/7", "ff02::/16")
	}
	for _, cidr := range v4Cidrs {
		if err := addRemoteV4PrefixPermit(engine, cidr, 10); err != nil {
			return fail(err)
		}
	}
	for _, cidr := range v6Cidrs {
		if err := addRemoteV6PrefixPermit(engine, cidr, 10); err != nil {
			return fail(err)
		}
	}

	// 7. Всё остальное исходящее блокируем с минимальным весом 0.
	for _, layer := range []windows.GUID{guidLayerALEAuthConnectV4, guidLayerALEAuthConnectV6} {
		if _, err := addFilter(engine, layer, "Fetu Kill Switch Block All", fwpActionBlock, 0, nil); err != nil {
			return fail(err)
		}
	}

	if rc, _, _ := procFwpmTransactionCommit0.Call(uintptr(engine.handle)); rc != 0 {
		return fail(fmt.Errorf("FwpmTransactionCommit0: 0x%x", rc))
	}
	k.tunFilterV4, k.tunFilterV6 = tun4, tun6
	return nil
}

func addFilter(engine wfpPolicy, layer windows.GUID, name string, action uint32, weight uint64, conds []fwpmFilterCondition0, keepAlives ...any) (uint64, error) {
	w := weight
	namePtr := mustUTF16Ptr(name)
	filter := fwpmFilter0{
		displayData: fwpmDisplayData0{name: namePtr},
		flags:       fwpmFilterFlagNone,
		layerKey:    layer,
		subLayerKey: engine.sublayer,
		weight: fwpValue0{
			dataType: fwpDataTypeUint64,
			value:    uintptr(unsafe.Pointer(&w)),
		},
		numFilterConditions: uint32(len(conds)),
		action:              fwpmAction0{actionType: action},
	}
	if len(conds) > 0 {
		filter.filterCondition = &conds[0]
	}
	var id uint64
	rc, _, _ := procFwpmFilterAdd0.Call(uintptr(engine.handle), uintptr(unsafe.Pointer(&filter)), 0, uintptr(unsafe.Pointer(&id)))
	runtime.KeepAlive(namePtr)
	runtime.KeepAlive(&w)
	runtime.KeepAlive(conds)
	runtime.KeepAlive(&filter)
	for _, v := range keepAlives {
		runtime.KeepAlive(v)
	}
	if rc != 0 {
		return 0, fmt.Errorf("FwpmFilterAdd0 (%s): 0x%x", name, rc)
	}
	if engine.record != nil {
		*engine.record = append(*engine.record, id)
	}
	return id, nil
}

func addAppPermitFilters(engine wfpPolicy, exePath string, weight uint64) error {
	pathPtr, err := windows.UTF16PtrFromString(exePath)
	if err != nil {
		return fmt.Errorf("app path utf16: %w", err)
	}
	var appID *fwpByteBlob
	rc, _, _ := procFwpmGetAppIdFromFileName0.Call(uintptr(unsafe.Pointer(pathPtr)), uintptr(unsafe.Pointer(&appID)))
	runtime.KeepAlive(pathPtr)
	if rc != 0 || appID == nil {
		return fmt.Errorf("FwpmGetAppIdFromFileName0: 0x%x", rc)
	}
	defer procFwpmFreeMemory0.Call(uintptr(unsafe.Pointer(&appID)))
	cond := fwpmFilterCondition0{
		fieldKey:  guidCondALEAppID,
		matchType: fwpMatchEqual,
		conditionValue: fwpValue0{
			dataType: fwpDataTypeByteBlob,
			value:    uintptr(unsafe.Pointer(appID)),
		},
	}
	for _, layer := range []windows.GUID{guidLayerALEAuthConnectV4, guidLayerALEAuthConnectV6} {
		if _, err := addFilter(engine, layer, "Fetu Permit Core Binary", fwpActionPermit, weight, []fwpmFilterCondition0{cond}, appID); err != nil {
			return err
		}
	}
	return nil
}

func addTunPermitFilter(engine wfpPolicy, layer windows.GUID, luid uint64, weight uint64) (uint64, error) {
	engine.record = nil // RefreshTun tracks these filter IDs separately.
	val := luid
	cond := fwpmFilterCondition0{
		fieldKey:  guidCondLocalInterface,
		matchType: fwpMatchEqual,
		conditionValue: fwpValue0{
			dataType: fwpDataTypeUint64,
			value:    uintptr(unsafe.Pointer(&val)),
		},
	}
	return addFilter(engine, layer, "Fetu Permit TUN Interface", fwpActionPermit, weight, []fwpmFilterCondition0{cond}, &val)
}

func addProtocolPortPermit(engine wfpPolicy, layer windows.GUID, proto uint8, port uint16, weight uint64) error {
	return addProtocolPortRule(engine, layer, "Fetu Permit DHCP", fwpActionPermit, proto, port, weight)
}

func addProtocolPortRule(engine wfpPolicy, layer windows.GUID, name string, action uint32, proto uint8, port uint16, weight uint64) error {
	conds := []fwpmFilterCondition0{
		{
			fieldKey:  guidCondIPProtocol,
			matchType: fwpMatchEqual,
			conditionValue: fwpValue0{
				dataType: fwpDataTypeUint8,
				value:    uintptr(proto),
			},
		},
		{
			fieldKey:  guidCondRemotePort,
			matchType: fwpMatchEqual,
			conditionValue: fwpValue0{
				dataType: fwpDataTypeUint16,
				value:    uintptr(port),
			},
		},
	}
	_, err := addFilter(engine, layer, name, action, weight, conds)
	return err
}

func addRemoteV4PrefixPermit(engine wfpPolicy, cidr string, weight uint64) error {
	pfx, err := netip.ParsePrefix(cidr)
	if err != nil {
		return err
	}
	b := pfx.Addr().As4()
	addr := uint32(b[0])<<24 | uint32(b[1])<<16 | uint32(b[2])<<8 | uint32(b[3])
	var mask uint32
	if bits := pfx.Bits(); bits > 0 {
		mask = ^uint32(0) << (32 - bits)
	}
	am := fwpV4AddrAndMask{addr: addr, mask: mask}
	cond := fwpmFilterCondition0{
		fieldKey:  guidCondRemoteAddr,
		matchType: fwpMatchEqual,
		conditionValue: fwpValue0{
			dataType: fwpDataTypeV4AddrMask,
			value:    uintptr(unsafe.Pointer(&am)),
		},
	}
	_, err = addFilter(engine, guidLayerALEAuthConnectV4, "Fetu Permit LAN v4", fwpActionPermit, weight, []fwpmFilterCondition0{cond}, &am)
	return err
}

func addRemoteV6PrefixPermit(engine wfpPolicy, cidr string, weight uint64) error {
	pfx, err := netip.ParsePrefix(cidr)
	if err != nil {
		return err
	}
	am := fwpV6AddrAndMask{
		addr:         pfx.Addr().As16(),
		prefixLength: uint8(pfx.Bits()),
	}
	cond := fwpmFilterCondition0{
		fieldKey:  guidCondRemoteAddr,
		matchType: fwpMatchEqual,
		conditionValue: fwpValue0{
			dataType: fwpDataTypeV6AddrMask,
			value:    uintptr(unsafe.Pointer(&am)),
		},
	}
	_, err = addFilter(engine, guidLayerALEAuthConnectV6, "Fetu Permit LAN v6", fwpActionPermit, weight, []fwpmFilterCondition0{cond}, &am)
	return err
}
