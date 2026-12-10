//go:build windows

package main

import (
	"errors"
	"fmt"
	"net/netip"
	"strconv"
	"strings"
	"sync"
	"syscall"
	"unsafe"

	"golang.org/x/sys/windows"
	"golang.org/x/sys/windows/registry"
	"golang.zx2c4.com/wireguard/windows/tunnel/winipcfg"
)

var (
	shoesWindowsRouting = shoesWindowsRoutes{api: shoesWindowsIPHelper{}}
	shoesGetBestRoute   = iphlpapi.NewProc("GetBestRoute2")
	shoesSetDNS         = iphlpapi.NewProc("SetInterfaceDnsSettings")
)

type shoesWindowsAdapter struct {
	luid  winipcfg.LUID
	index uint32
	alias string
	up    bool
	typ   winipcfg.IfType
}

type shoesWindowsRoute struct {
	luid   winipcfg.LUID
	prefix netip.Prefix
	hop    netip.Addr
}

type shoesWindowsBestRoute struct {
	shoesWindowsRoute
	metric uint32
	cost   uint64
}

type shoesWindowsDNS struct {
	guid        windows.GUID
	serversByIP [2]string
}

type shoesWindowsNetworkAPI interface {
	adapters() ([]shoesWindowsAdapter, error)
	bestRoute(winipcfg.LUID, netip.Addr) (shoesWindowsBestRoute, error)
	lookupRoute(shoesWindowsRoute) error
	addRoute(shoesWindowsRoute, uint32) error
	deleteRoute(shoesWindowsRoute, uint32) error
	addressPrefix(winipcfg.LUID, netip.Addr) (uint8, error)
	addAddress(winipcfg.LUID, netip.Prefix) error
	deleteAddress(winipcfg.LUID, netip.Prefix) error
	readDNS(winipcfg.LUID) (shoesWindowsDNS, error)
	setDNS(windows.GUID, bool, string) error
}

type shoesWindowsRoutes struct {
	api          shoesWindowsNetworkAPI
	mu           sync.Mutex
	ownedUplinks map[shoesWindowsRoute]*shoesWindowsUplink
}

type shoesWindowsUplink struct {
	leases int
	undo   func() error
}

// prepareShoesUplink finds the peer's route before the caller enables tunnel routes.
func prepareShoesUplink(peer netip.Addr, tunnelName string) (install func() (cleanup func() error, err error), err error) {
	return shoesWindowsRouting.prepareUplink(peer, tunnelName)
}

// configureShoesTunnel configures the caller's Wintun adapter identified by its full alias.
func configureShoesTunnel(name string, ipv4, ipv6 netip.Prefix, dns []netip.Addr) (cleanup func() error, err error) {
	return shoesWindowsRouting.configureTunnel(name, ipv4, ipv6, dns)
}

func (r *shoesWindowsRoutes) prepareUplink(peer netip.Addr, tunnelName string) (func() (func() error, error), error) {
	peer = peer.Unmap()
	if !peer.IsGlobalUnicast() && !(peer.Is6() && peer.IsLinkLocalUnicast() && peer.Zone() != "") {
		return nil, errors.New("shoes uplink: invalid peer address")
	}
	adapters, err := r.api.adapters()
	if err != nil {
		return nil, shoesWindowsError("shoes uplink: list adapters", err)
	}
	var best shoesWindowsBestRoute
	var found bool
	for _, adapter := range adapters {
		if !adapter.up || adapter.typ == winipcfg.IfTypeSoftwareLoopback || adapter.typ == winipcfg.IfTypeTunnel ||
			strings.EqualFold(adapter.alias, tunnelName) || strings.EqualFold(adapter.alias, defaultTunAlias) {
			continue
		}
		destination := peer
		if zone := peer.Zone(); zone != "" {
			index := strconv.FormatUint(uint64(adapter.index), 10)
			if zone != index && !strings.EqualFold(zone, adapter.alias) {
				continue
			}
			destination = peer.WithZone(index)
		}
		candidate, err := r.api.bestRoute(adapter.luid, destination)
		if shoesWindowsMissing(err) || errors.Is(err, windows.ERROR_NOT_SUPPORTED) ||
			errors.Is(err, windows.ERROR_NETWORK_UNREACHABLE) || errors.Is(err, windows.ERROR_HOST_UNREACHABLE) {
			continue
		}
		if err != nil {
			return nil, shoesWindowsError("shoes uplink: query route", err)
		}
		if candidate.luid != adapter.luid || !candidate.prefix.Contains(peer.WithZone("")) || candidate.hop.BitLen() != peer.BitLen() {
			continue
		}
		if !found || candidate.prefix.Bits() > best.prefix.Bits() ||
			(candidate.prefix.Bits() == best.prefix.Bits() && candidate.cost < best.cost) {
			best, found = candidate, true
		}
	}
	if !found {
		return nil, errors.New("shoes uplink: no route via an active uplink")
	}
	best.prefix = netip.PrefixFrom(peer, peer.BitLen())
	return func() (func() error, error) { return r.installUplink(best.shoesWindowsRoute, best.metric) }, nil
}

func (r *shoesWindowsRoutes) installUplink(route shoesWindowsRoute, metric uint32) (func() error, error) {
	r.mu.Lock()
	defer r.mu.Unlock()
	lease := r.ownedUplinks[route]
	if lease == nil {
		undo, err := r.installRoute("shoes uplink: install peer route", route, metric)
		if err != nil {
			return nil, err
		}
		if undo == nil { // Windows already had this exact route.
			return func() error { return nil }, nil
		}
		if r.ownedUplinks == nil {
			r.ownedUplinks = make(map[shoesWindowsRoute]*shoesWindowsUplink)
		}
		lease = &shoesWindowsUplink{undo: undo}
		r.ownedUplinks[route] = lease
	}
	lease.leases++
	released := false
	return func() error {
		r.mu.Lock()
		defer r.mu.Unlock()
		if released {
			return nil
		}
		if lease.leases > 1 {
			lease.leases--
		} else {
			if err := lease.undo(); err != nil {
				return err
			}
			delete(r.ownedUplinks, route)
		}
		released = true
		return nil
	}, nil
}

func (r *shoesWindowsRoutes) configureTunnel(name string, ipv4, ipv6 netip.Prefix, dns []netip.Addr) (func() error, error) {
	if name == "" || !ipv4.Addr().Is4() || !ipv4.Addr().IsGlobalUnicast() ||
		(ipv6 != (netip.Prefix{}) && (!ipv6.IsValid() || !ipv6.Addr().Is6() || ipv6.Addr().Is4In6() || !ipv6.Addr().IsGlobalUnicast())) || !ipv4.IsValid() {
		return nil, errors.New("shoes tunnel: invalid interface name or address prefix")
	}
	var grouped [2][]string
	for _, address := range dns {
		address = address.Unmap()
		if !address.IsValid() || address.IsUnspecified() || address.IsMulticast() || address.Zone() != "" {
			return nil, errors.New("shoes tunnel: invalid DNS address")
		}
		family := 0
		if address.Is6() {
			family = 1
		}
		grouped[family] = append(grouped[family], address.String())
	}
	adapters, err := r.api.adapters()
	if err != nil {
		return nil, shoesWindowsError("shoes tunnel: list adapters", err)
	}
	var luid winipcfg.LUID
	for _, adapter := range adapters {
		if strings.EqualFold(adapter.alias, name) {
			luid = adapter.luid
			break
		}
	}
	if luid == 0 {
		return nil, errors.New("shoes tunnel: adapter with exact alias not found")
	}
	previousDNS, err := r.api.readDNS(luid)
	if err != nil {
		return nil, shoesWindowsError("shoes tunnel: read DNS settings", err)
	}

	var changes shoesWindowsChanges
	for _, prefix := range []netip.Prefix{ipv4, ipv6} {
		if !prefix.IsValid() {
			continue
		}
		if err := r.api.addAddress(luid, prefix); err != nil {
			if shoesWindowsExists(err) {
				bits, lookupErr := r.api.addressPrefix(luid, prefix.Addr())
				if lookupErr == nil && int(bits) == prefix.Bits() {
					continue
				}
			}
			return changes.rollback(shoesWindowsError("shoes tunnel: add address", err))
		}
		changes.undo = append(changes.undo, func() error {
			return shoesWindowsCleanupError("shoes tunnel: remove address", r.api.deleteAddress(luid, prefix))
		})
	}
	// IPv6 still goes to Wintun when no IPv6 address is configured. The bridge
	// can drop it there without the physical default route receiving it.
	for _, cidr := range []string{"0.0.0.0/1", "128.0.0.0/1", "::/1", "8000::/1"} {
		prefix := netip.MustParsePrefix(cidr)
		route := shoesWindowsRoute{luid, prefix, shoesWindowsOnLink(prefix.Addr())}
		undo, err := r.installRoute("shoes tunnel: install capture route", route, 0)
		if err != nil {
			return changes.rollback(err)
		}
		if undo != nil {
			changes.undo = append(changes.undo, undo)
		}
	}
	for i, old := range previousDNS.serversByIP {
		servers := strings.Join(grouped[i], ",")
		if servers == old {
			continue
		}
		ipv6Family := i == 1
		changes.undo = append(changes.undo, func() error {
			return shoesWindowsCleanupError("shoes tunnel: restore DNS", r.api.setDNS(previousDNS.guid, ipv6Family, old))
		})
		if err := r.api.setDNS(previousDNS.guid, ipv6Family, servers); err != nil {
			return changes.rollback(shoesWindowsError("shoes tunnel: set DNS", err))
		}
	}
	return changes.cleanup, nil
}

func (r *shoesWindowsRoutes) installRoute(stage string, route shoesWindowsRoute, metric uint32) (func() error, error) {
	err := r.api.addRoute(route, metric)
	if err == nil {
		return func() error {
			return shoesWindowsCleanupError("shoes routing: remove owned route", r.api.deleteRoute(route, metric))
		}, nil
	}
	if shoesWindowsExists(err) {
		// A duplicate is only borrowable if the complete key actually exists.
		if err := r.api.lookupRoute(route); err != nil {
			return nil, shoesWindowsError("shoes routing: verify existing route", err)
		}
		return nil, nil
	}
	return nil, shoesWindowsError(stage, err)
}

type shoesWindowsChanges struct {
	mu   sync.Mutex
	undo []func() error
}

func (c *shoesWindowsChanges) rollback(cause error) (func() error, error) {
	if err := c.cleanup(); err != nil {
		return c.cleanup, errors.Join(cause, err)
	}
	return nil, cause
}

func (c *shoesWindowsChanges) cleanup() error {
	c.mu.Lock()
	defer c.mu.Unlock()
	var result error
	for i := len(c.undo) - 1; i >= 0; i-- {
		if c.undo[i] == nil {
			continue
		}
		if err := c.undo[i](); err != nil {
			result = errors.Join(result, err)
		} else {
			c.undo[i] = nil
		}
	}
	return result
}

func shoesWindowsOnLink(address netip.Addr) netip.Addr {
	if address.Is4() {
		return netip.IPv4Unspecified()
	}
	return netip.IPv6Unspecified()
}

func shoesWindowsExists(err error) bool {
	return errors.Is(err, windows.ERROR_OBJECT_ALREADY_EXISTS) || errors.Is(err, windows.ERROR_ALREADY_EXISTS)
}

func shoesWindowsMissing(err error) bool {
	return errors.Is(err, windows.ERROR_NOT_FOUND) || errors.Is(err, windows.ERROR_FILE_NOT_FOUND)
}

func shoesWindowsCleanupError(stage string, err error) error {
	if err == nil || shoesWindowsMissing(err) {
		return nil
	}
	return shoesWindowsError(stage, err)
}

// Report the operation and numeric Windows status without native error text.
func shoesWindowsError(stage string, err error) error {
	var status syscall.Errno
	if errors.As(err, &status) {
		return fmt.Errorf("%s (Windows status %d)", stage, uint32(status))
	}
	return errors.New(stage)
}

type shoesWindowsIPHelper struct{}

func (shoesWindowsIPHelper) adapters() ([]shoesWindowsAdapter, error) {
	rows, err := winipcfg.GetIfTable2Ex(winipcfg.MibIfEntryNormalWithoutStatistics)
	if err != nil {
		return nil, err
	}
	adapters := make([]shoesWindowsAdapter, 0, len(rows))
	for _, row := range rows {
		adapters = append(adapters, shoesWindowsAdapter{row.InterfaceLUID, row.InterfaceIndex, row.Alias(), row.OperStatus == winipcfg.IfOperStatusUp, row.Type})
	}
	return adapters, nil
}

func (shoesWindowsIPHelper) bestRoute(luid winipcfg.LUID, peer netip.Addr) (shoesWindowsBestRoute, error) {
	var destination, source winipcfg.RawSockaddrInet
	if err := destination.SetAddr(peer); err != nil {
		return shoesWindowsBestRoute{}, err
	}
	var row winipcfg.MibIPforwardRow2
	// GetBestRoute2 accepts an interface constraint and returns its real next hop.
	status, _, _ := shoesGetBestRoute.Call(uintptr(unsafe.Pointer(&luid)), 0, 0,
		uintptr(unsafe.Pointer(&destination)), 0, uintptr(unsafe.Pointer(&row)), uintptr(unsafe.Pointer(&source)))
	if status != 0 {
		return shoesWindowsBestRoute{}, syscall.Errno(status)
	}
	if row.Loopback || !source.Addr().IsValid() || source.Addr().IsUnspecified() {
		return shoesWindowsBestRoute{}, windows.ERROR_NOT_FOUND
	}
	iface, err := luid.IPInterface(destination.Family)
	if err != nil {
		return shoesWindowsBestRoute{}, err
	}
	hop := row.NextHop.Addr()
	if row.NextHop.Family == windows.AF_UNSPEC {
		hop = shoesWindowsOnLink(peer)
	}
	return shoesWindowsBestRoute{
		shoesWindowsRoute{row.InterfaceLUID, row.DestinationPrefix.Prefix(), hop},
		row.Metric, uint64(row.Metric) + uint64(iface.Metric),
	}, nil
}

func (shoesWindowsIPHelper) lookupRoute(route shoesWindowsRoute) error {
	_, err := route.luid.Route(route.prefix, route.hop)
	return err
}

func (shoesWindowsIPHelper) addRoute(route shoesWindowsRoute, metric uint32) error {
	return route.luid.AddRoute(route.prefix, route.hop, metric)
}

func (shoesWindowsIPHelper) deleteRoute(route shoesWindowsRoute, metric uint32) error {
	row, err := route.luid.Route(route.prefix, route.hop)
	if err != nil || row.Metric != metric {
		return err
	}
	return row.Delete()
}

func (shoesWindowsIPHelper) addressPrefix(luid winipcfg.LUID, addr netip.Addr) (uint8, error) {
	row, err := luid.IPAddress(addr)
	if err != nil {
		return 0, err
	}
	return row.OnLinkPrefixLength, nil
}

func (shoesWindowsIPHelper) addAddress(luid winipcfg.LUID, addr netip.Prefix) error {
	return luid.AddIPAddress(addr)
}

func (shoesWindowsIPHelper) deleteAddress(luid winipcfg.LUID, addr netip.Prefix) error {
	row, err := luid.IPAddress(addr.Addr())
	if err != nil || int(row.OnLinkPrefixLength) != addr.Bits() {
		return err
	}
	return row.Delete()
}

func (shoesWindowsIPHelper) readDNS(luid winipcfg.LUID) (shoesWindowsDNS, error) {
	if err := shoesSetDNS.Find(); err != nil {
		return shoesWindowsDNS{}, err
	}
	guid, err := luid.GUID()
	if err != nil {
		return shoesWindowsDNS{}, err
	}
	state := shoesWindowsDNS{guid: *guid}
	// Capture the static settings, not the effective resolver list: an empty
	// NameServer must restore automatic DNS rather than pin a DHCP server.
	for i, stack := range []string{"Tcpip", "Tcpip6"} {
		path := `SYSTEM\CurrentControlSet\Services\` + stack + `\Parameters\Interfaces\` + guid.String()
		key, err := registry.OpenKey(registry.LOCAL_MACHINE, path, registry.QUERY_VALUE)
		if shoesWindowsMissing(err) {
			continue
		}
		if err != nil {
			return shoesWindowsDNS{}, err
		}
		value, _, readErr := key.GetStringValue("NameServer")
		key.Close()
		if readErr != nil && !shoesWindowsMissing(readErr) {
			return shoesWindowsDNS{}, readErr
		}
		state.serversByIP[i] = value
	}
	return state, nil
}

func (shoesWindowsIPHelper) setDNS(guid windows.GUID, ipv6 bool, servers string) error {
	value, err := windows.UTF16PtrFromString(servers)
	if err != nil {
		return err
	}
	settings := winipcfg.DnsInterfaceSettings{
		Version:    winipcfg.DnsInterfaceSettingsVersion1,
		Flags:      winipcfg.DnsInterfaceSettingsFlagNameserver,
		NameServer: value,
	}
	if ipv6 {
		settings.Flags |= winipcfg.DnsInterfaceSettingsFlagIPv6
	}
	// Leave search lists, suffixes and all other adapter settings untouched.
	return winipcfg.SetInterfaceDnsSettings(guid, &settings)
}
