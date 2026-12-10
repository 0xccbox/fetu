//go:build windows

package main

import (
	"encoding/binary"
	"errors"
	"fmt"
	"net/netip"
	"os"
	"slices"
	"unsafe"

	"golang.org/x/sys/windows"
)

type shoesWindowsKillSwitch interface {
	killSwitchManager
	ArmShoes(corePath, tunAlias string, peers []netip.Addr) error
}

type windowsShoesFirewall struct{ shoesWindowsKillSwitch }

func clearShoesProtection() error { return errKillSwitchUnsupported }

func newShoesFirewall(killSwitch killSwitchManager) shoesFirewall {
	if strict, ok := killSwitch.(shoesWindowsKillSwitch); ok {
		return windowsShoesFirewall{strict}
	}
	return nil
}

func (f windowsShoesFirewall) Available() bool { return f.Supported() }
func (f windowsShoesFirewall) Arm(path string, peers []netip.Addr) error {
	return f.ArmShoes(path, defaultTunAlias, peers)
}
func (f windowsShoesFirewall) RefreshTun() error {
	return f.shoesWindowsKillSwitch.RefreshTun(defaultTunAlias)
}

// ArmShoes permits only the shoes workers' peer traffic on the physical network.
// The dynamic session is owned by the service and is removed if the service dies.
func (k *wfpKillSwitch) ArmShoes(corePath, tunAlias string, peers []netip.Addr) error {
	if corePath == "" || tunAlias == "" {
		return errors.New("invalid shoes firewall identity")
	}
	addresses := make([]netip.Addr, 0, len(peers))
	for _, peer := range peers {
		peer = peer.Unmap()
		if !peer.IsGlobalUnicast() || peer.Zone() != "" {
			return errors.New("invalid shoes firewall peer")
		}
		addresses = append(addresses, peer)
	}
	slices.SortFunc(addresses, netip.Addr.Compare)
	addresses = slices.Compact(addresses)
	servicePath, err := os.Executable()
	if err != nil {
		return errors.New("could not identify shoes firewall probe service")
	}
	k.mu.Lock()
	defer k.mu.Unlock()
	if k.shoes && k.corePath == corePath && k.tunAlias == tunAlias && slices.Equal(k.shoesPeers, addresses) {
		return nil
	}

	engine := k.engine
	creating := engine.handle == 0
	if creating {
		engine, err = openWFPPolicy()
		if err != nil {
			return err
		}
	}
	previous := slices.Clone(k.filterIDs)
	if !k.shoes {
		for _, id := range []uint64{k.tunFilterV4, k.tunFilterV6} {
			if id != 0 {
				previous = append(previous, id)
			}
		}
	}
	keepTun := k.shoes && k.tunAlias == tunAlias
	if !keepTun {
		previous = append(previous, k.shoesTun...)
	}
	ids, err := replaceShoesWFPFilters(shoesNativeWFP{}, engine, creating, previous, windowsShoesRules(corePath, servicePath, addresses))
	if err != nil {
		if creating {
			_, _, _ = procFwpmEngineClose0.Call(uintptr(engine.handle))
		}
		return err
	}
	// The first Arm precedes creation of Wintun. Only RefreshTun can trust it.
	if !keepTun {
		k.shoesTun = nil
	}
	k.engine, k.filterIDs = engine, ids
	k.tunFilterV4, k.tunFilterV6 = 0, 0
	k.armed, k.shoes, k.allowLAN = true, true, false
	k.corePath, k.tunAlias, k.shoesPeers = corePath, tunAlias, addresses
	return nil
}

func (k *wfpKillSwitch) refreshShoesTun(alias string, luid uint64) error {
	if alias != k.tunAlias {
		return errors.New("unexpected shoes tunnel interface")
	}
	ids, err := replaceShoesWFPFilters(shoesNativeWFP{}, k.engine, false, k.shoesTun, windowsShoesTunRules(luid))
	if err == nil {
		k.shoesTun = ids
	}
	return err
}

const (
	shoesWFPTCP        = 6
	shoesWFPUDP        = 17
	shoesWFPICMPv6     = 58
	shoesWFPTunWeight  = 14
	shoesWFPDNSWeight  = 12
	shoesWFPLinkWeight = 10
	shoesWFPPeerWeight = 8
)

// WFP uses LOCAL_PORT and REMOTE_PORT as ICMP type and code at the ALE layers.
type windowsShoesRule struct {
	layer                 windows.GUID
	name                  string
	action                uint32
	weight                uint64
	protocol              uint8
	localPort, remotePort uint16
	local, remote         netip.Prefix
	appPath               string
	luid                  uint64
	interfaceField        windows.GUID
	flags                 uint32
}

var shoesWFPLayers = [...]windows.GUID{guidLayerALEAuthConnectV4, guidLayerALEAuthConnectV6, guidLayerALERecvV4, guidLayerALERecvV6}

func windowsShoesRules(corePath, servicePath string, peers []netip.Addr) []windowsShoesRule {
	var rules []windowsShoesRule
	for _, layer := range shoesWFPLayers {
		rules = append(rules,
			windowsShoesRule{layer: layer, name: "Fetu shoes loopback", action: fwpActionPermit, weight: 15, flags: fwpConditionFlagIsLoopback},
			windowsShoesRule{layer: layer, name: "Fetu shoes block other traffic", action: fwpActionBlock},
		)
	}
	for _, layer := range shoesWFPLayers[:2] {
		for _, protocol := range []uint8{shoesWFPTCP, shoesWFPUDP} {
			rules = append(rules, windowsShoesRule{layer: layer, name: "Fetu shoes block physical DNS", action: fwpActionBlock,
				weight: shoesWFPDNSWeight, protocol: protocol, remotePort: 53})
		}
	}
	for _, peer := range peers {
		layer := guidLayerALEAuthConnectV4
		if peer.Is6() {
			layer = guidLayerALEAuthConnectV6
		}
		prefix := netip.PrefixFrom(peer, peer.BitLen())
		for _, protocol := range []uint8{shoesWFPTCP, shoesWFPUDP} {
			rules = append(rules, windowsShoesRule{layer: layer, name: "Fetu shoes peer", action: fwpActionPermit,
				weight: shoesWFPPeerWeight, protocol: protocol, appPath: corePath, remote: prefix})
		}
		rules = append(rules, windowsShoesRule{layer: layer, name: "Fetu shoes peer TCP probe", action: fwpActionPermit,
			weight: shoesWFPPeerWeight, protocol: shoesWFPTCP, appPath: servicePath, remote: prefix})
	}
	return append(rules, windowsShoesLinkRules()...)
}

func windowsShoesLinkRules() []windowsShoesRule {
	var rules []windowsShoesRule
	dhcp := func(layer windows.GUID, client, server uint16, local, remote string) {
		rule := windowsShoesRule{layer: layer, name: "Fetu shoes DHCP", action: fwpActionPermit, weight: shoesWFPLinkWeight,
			protocol: shoesWFPUDP, localPort: client, remotePort: server}
		if local != "" {
			rule.local = netip.MustParsePrefix(local)
		}
		if remote != "" {
			rule.remote = netip.MustParsePrefix(remote)
		}
		rules = append(rules, rule)
	}
	// DHCPv4 renewals use broadcast rebinding. Incoming replies must address
	// only the DHCP client port and need not come from the previous lease server.
	dhcp(guidLayerALEAuthConnectV4, 68, 67, "", "255.255.255.255/32")
	dhcp(guidLayerALERecvV4, 68, 67, "", "")
	dhcp(guidLayerALEAuthConnectV6, 546, 547, "fe80::/10", "ff02::1:2/128")
	dhcp(guidLayerALEAuthConnectV6, 546, 547, "fe80::/10", "fe80::/10")
	dhcp(guidLayerALERecvV6, 546, 547, "fe80::/10", "fe80::/10")

	// The ALE layers expose ICMP type, code and addresses. IPv6 hop-limit
	// validation remains with the Windows IPv6 stack.
	nd := func(layer windows.GUID, kind uint16, prefixes ...string) {
		for _, prefix := range prefixes {
			rules = append(rules, windowsShoesRule{layer: layer, name: "Fetu shoes IPv6 link control", action: fwpActionPermit,
				weight: shoesWFPLinkWeight, protocol: shoesWFPICMPv6, localPort: kind, remote: netip.MustParsePrefix(prefix)})
		}
	}
	nd(guidLayerALEAuthConnectV6, 133, "ff02::2/128")
	nd(guidLayerALERecvV6, 134, "fe80::/10")
	nd(guidLayerALEAuthConnectV6, 135, "fe80::/10", "ff02::1:ff00:0/104")
	nd(guidLayerALERecvV6, 135, "::/128", "fe80::/10")
	nd(guidLayerALEAuthConnectV6, 136, "fe80::/10", "ff02::1/128")
	nd(guidLayerALERecvV6, 136, "fe80::/10")
	nd(guidLayerALERecvV6, 130, "fe80::/10")
	for _, kind := range []uint16{131, 132, 143} {
		nd(guidLayerALEAuthConnectV6, kind, "ff02::/16")
	}
	return rules
}

func windowsShoesTunRules(luid uint64) []windowsShoesRule {
	var rules []windowsShoesRule
	for _, layer := range shoesWFPLayers {
		forward, reverse := guidCondNexthopInterface, guidCondArrivalInterface
		if layer == guidLayerALERecvV4 || layer == guidLayerALERecvV6 {
			forward, reverse = reverse, forward
		}
		base := windowsShoesRule{layer: layer, name: "Fetu shoes Wintun", action: fwpActionPermit, weight: shoesWFPTunWeight, luid: luid, interfaceField: forward}
		rules = append(rules, base)
		// ALE can reauthorize a flow using a packet travelling in the reverse
		// direction. Require the same Wintun LUID on its actual interface.
		base.interfaceField = reverse
		base.flags = fwpConditionFlagIsReauthorize
		rules = append(rules, base)
	}
	return rules
}

type shoesWFPTransaction interface {
	begin(wfpPolicy) error
	addSublayer(wfpPolicy) error
	remove(wfpPolicy, uint64) error
	add(wfpPolicy, windowsShoesRule) (uint64, error)
	commit(wfpPolicy) error
	abort(wfpPolicy)
}

func replaceShoesWFPFilters(api shoesWFPTransaction, engine wfpPolicy, create bool, previous []uint64, rules []windowsShoesRule) ([]uint64, error) {
	if err := api.begin(engine); err != nil {
		return nil, err
	}
	committed := false
	defer func() {
		if !committed {
			api.abort(engine)
		}
	}()
	if create {
		if err := api.addSublayer(engine); err != nil {
			return nil, err
		}
	}
	for _, id := range previous {
		if err := api.remove(engine, id); err != nil {
			return nil, err
		}
	}
	ids := make([]uint64, 0, len(rules))
	for _, rule := range rules {
		id, err := api.add(engine, rule)
		if err != nil {
			return nil, err
		}
		ids = append(ids, id)
	}
	if err := api.commit(engine); err != nil {
		return nil, err
	}
	committed = true
	return ids, nil
}

type shoesNativeWFP struct{}

func (shoesNativeWFP) begin(engine wfpPolicy) error {
	if rc, _, _ := procFwpmTransactionBegin0.Call(uintptr(engine.handle), 0); rc != 0 {
		return fmt.Errorf("FwpmTransactionBegin0: 0x%x", rc)
	}
	return nil
}
func (shoesNativeWFP) addSublayer(engine wfpPolicy) error { return addWFPSubLayer(engine) }
func (shoesNativeWFP) remove(engine wfpPolicy, id uint64) error {
	if rc, _, _ := procFwpmFilterDeleteById0.Call(uintptr(engine.handle), uintptr(id)); rc != 0 {
		return fmt.Errorf("FwpmFilterDeleteById0: 0x%x", rc)
	}
	return nil
}
func (shoesNativeWFP) commit(engine wfpPolicy) error {
	if rc, _, _ := procFwpmTransactionCommit0.Call(uintptr(engine.handle)); rc != 0 {
		return fmt.Errorf("FwpmTransactionCommit0: 0x%x", rc)
	}
	return nil
}
func (shoesNativeWFP) abort(engine wfpPolicy) {
	_, _, _ = procFwpmTransactionAbort0.Call(uintptr(engine.handle))
}

func (shoesNativeWFP) add(engine wfpPolicy, rule windowsShoesRule) (uint64, error) {
	var conds []fwpmFilterCondition0
	var keep []any
	condition := func(field windows.GUID, typ uint32, value uintptr) {
		conds = append(conds, fwpmFilterCondition0{fieldKey: field, matchType: fwpMatchEqual, conditionValue: fwpValue0{dataType: typ, value: value}})
	}
	if rule.flags != 0 {
		conds = append(conds, fwpmFilterCondition0{fieldKey: guidCondFlags, matchType: fwpMatchFlagsAllSet,
			conditionValue: fwpValue0{dataType: fwpDataTypeUint32, value: uintptr(rule.flags)}})
	}
	if rule.luid != 0 {
		val := new(uint64)
		*val = rule.luid
		condition(rule.interfaceField, fwpDataTypeUint64, uintptr(unsafe.Pointer(val)))
		keep = append(keep, val)
	}
	if rule.appPath != "" {
		path, err := windows.UTF16PtrFromString(rule.appPath)
		if err != nil {
			return 0, errors.New("invalid shoes firewall AppID path")
		}
		var id *fwpByteBlob
		rc, _, _ := procFwpmGetAppIdFromFileName0.Call(uintptr(unsafe.Pointer(path)), uintptr(unsafe.Pointer(&id)))
		if rc != 0 || id == nil {
			return 0, fmt.Errorf("FwpmGetAppIdFromFileName0: 0x%x", rc)
		}
		defer procFwpmFreeMemory0.Call(uintptr(unsafe.Pointer(&id)))
		condition(guidCondALEAppID, fwpDataTypeByteBlob, uintptr(unsafe.Pointer(id)))
		keep = append(keep, id)
	}
	if rule.protocol != 0 {
		condition(guidCondIPProtocol, fwpDataTypeUint8, uintptr(rule.protocol))
	}
	if rule.localPort != 0 {
		condition(guidCondLocalPort, fwpDataTypeUint16, uintptr(rule.localPort))
	}
	if rule.remotePort != 0 || rule.protocol == shoesWFPICMPv6 {
		condition(guidCondRemotePort, fwpDataTypeUint16, uintptr(rule.remotePort))
	}
	for _, addr := range []struct {
		key    windows.GUID
		prefix netip.Prefix
	}{{guidCondLocalAddr, rule.local}, {guidCondRemoteAddr, rule.remote}} {
		if !addr.prefix.IsValid() {
			continue
		}
		if addr.prefix.Addr().Is4() {
			ip := addr.prefix.Addr().As4()
			mask := &fwpV4AddrAndMask{addr: binary.BigEndian.Uint32(ip[:]), mask: ^uint32(0) << (32 - addr.prefix.Bits())}
			condition(addr.key, fwpDataTypeV4AddrMask, uintptr(unsafe.Pointer(mask)))
			keep = append(keep, mask)
		} else {
			mask := &fwpV6AddrAndMask{addr: addr.prefix.Addr().As16(), prefixLength: uint8(addr.prefix.Bits())}
			condition(addr.key, fwpDataTypeV6AddrMask, uintptr(unsafe.Pointer(mask)))
			keep = append(keep, mask)
		}
	}
	return addFilter(engine, rule.layer, rule.name, rule.action, rule.weight, conds, keep...)
}
