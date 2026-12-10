//go:build windows

package main

import (
	"errors"
	"fmt"
	"net/netip"
	"reflect"
	"strings"
	"testing"

	"golang.org/x/sys/windows"
	"golang.zx2c4.com/wireguard/windows/tunnel/winipcfg"
)

const shoesTestTunnel = "Fetu Shoes"

func TestShoesWindowsUplinkUsesBestRouteOutsideFetuTuns(t *testing.T) {
	os := newFakeShoesWindowsNetwork()
	os.interfaces = append(os.interfaces,
		shoesWindowsAdapter{luid: 2, alias: "FETUVPN", up: true},
		shoesWindowsAdapter{luid: 3, alias: "Ethernet", up: true},
		shoesWindowsAdapter{luid: 4, alias: "Wi-Fi", up: true},
		shoesWindowsAdapter{luid: 5, alias: "USB", up: true},
		shoesWindowsAdapter{luid: 6, alias: "Disconnected"},
		shoesWindowsAdapter{luid: 7, alias: "Loopback", up: true, typ: winipcfg.IfTypeSoftwareLoopback},
	)
	os.best[3] = fakeShoesBestRoute(3, "0.0.0.0/0", "192.0.2.1", 0, 1)
	os.best[4] = fakeShoesBestRoute(4, "203.0.113.0/24", "192.0.2.2", 2, 12)
	os.best[5] = fakeShoesBestRoute(5, "203.0.113.0/24", "192.0.2.3", 4, 10)
	peer := netip.MustParseAddr("203.0.113.8")
	routes := shoesWindowsRoutes{api: os}
	install, err := routes.prepareUplink(peer, "fetu shoes")
	if err != nil {
		t.Fatal(err)
	}
	if !reflect.DeepEqual(os.queried, []winipcfg.LUID{3, 4, 5}) || len(os.calls) != 0 {
		t.Fatalf("unexpected OS accesses before install: %v, %v", os.queried, os.calls)
	}
	cleanup, err := install()
	if err != nil {
		t.Fatal(err)
	}
	want := shoesWindowsRoute{5, netip.PrefixFrom(peer, 32), netip.MustParseAddr("192.0.2.3")}
	if metric, exists := os.routes[want]; !exists || metric != 4 {
		t.Fatalf("expected exact peer route with selected interface, next hop and metric, got %v", os.routes)
	}
	if err := cleanup(); err != nil || len(os.routes) != 0 {
		t.Fatalf("cleanup = %v, remaining routes %v", err, os.routes)
	}
}

func TestShoesWindowsUplinkFailsWithoutUsablePhysicalRoute(t *testing.T) {
	os := newFakeShoesWindowsNetwork()
	os.interfaces = append(os.interfaces, shoesWindowsAdapter{luid: 2, alias: "Ethernet", up: true})
	os.best[1] = fakeShoesBestRoute(1, "0.0.0.0/1", "0.0.0.0", 0, 1)
	os.best[2] = fakeShoesBestRoute(2, "192.0.2.0/24", "0.0.0.0", 0, 5)
	routes := shoesWindowsRoutes{api: os}
	install, err := routes.prepareUplink(netip.MustParseAddr("10.0.0.8"), shoesTestTunnel)
	if err == nil || !strings.Contains(err.Error(), "no route via an active uplink") || install != nil || len(os.calls) != 0 {
		t.Fatalf("expected a diagnostic without installing a route: %v %v", err, os.calls)
	}
}

func TestShoesWindowsIPv6UplinkRetainsScopedGateway(t *testing.T) {
	os := newFakeShoesWindowsNetwork()
	os.interfaces = append(os.interfaces, shoesWindowsAdapter{luid: 2, index: 24, alias: "Wi-Fi", up: true})
	os.best[2] = fakeShoesBestRoute(2, "::/0", "fe80::1%24", 10, 20)
	routes := shoesWindowsRoutes{api: os}
	peer := netip.MustParseAddr("2001:db8::8")
	install, err := routes.prepareUplink(peer, shoesTestTunnel)
	if err != nil {
		t.Fatal(err)
	}
	cleanup, err := install()
	if err != nil {
		t.Fatal(err)
	}
	want := shoesWindowsRoute{2, netip.PrefixFrom(peer, 128), netip.MustParseAddr("fe80::1%24")}
	if _, ok := os.routes[want]; !ok {
		t.Fatalf("missing exact IPv6 peer route: %v", os.routes)
	}
	if err := cleanup(); err != nil {
		t.Fatal(err)
	}
}

func TestShoesWindowsUplinkPreservesBorrowedAndOverlappingRoutes(t *testing.T) {
	for _, borrowed := range []bool{false, true} {
		t.Run(fmt.Sprintf("borrowed=%t", borrowed), func(t *testing.T) {
			os := newFakeShoesWindowsNetwork()
			os.interfaces = append(os.interfaces, shoesWindowsAdapter{luid: 2, alias: "Ethernet", up: true})
			peer := netip.MustParseAddr("203.0.113.1")
			os.best[2] = fakeShoesBestRoute(2, "203.0.113.0/24", "0.0.0.0", 0, 20)
			key := shoesWindowsRoute{2, netip.PrefixFrom(peer, 32), netip.IPv4Unspecified()}
			if borrowed {
				os.routes[key] = 5
			}
			routes := shoesWindowsRoutes{api: os}
			install, err := routes.prepareUplink(peer, shoesTestTunnel)
			if err != nil {
				t.Fatal(err)
			}
			oldCleanup, err := install()
			if err != nil {
				t.Fatal(err)
			}
			newCleanup, err := install()
			if err != nil {
				t.Fatal(err)
			}
			if err := oldCleanup(); err != nil {
				t.Fatal(err)
			}
			if err := oldCleanup(); err != nil {
				t.Fatal(err)
			}
			if _, exists := os.routes[key]; !exists {
				t.Fatal("old cleanup removed route still in use")
			}
			if err := newCleanup(); err != nil {
				t.Fatal(err)
			}
			if metric, exists := os.routes[key]; exists != borrowed || (borrowed && metric != 5) {
				t.Fatalf("cleanup changed ownership or metric: %v", os.routes)
			}
		})
	}
}

func TestShoesWindowsUplinkPreservesRouteChangedAfterInstallation(t *testing.T) {
	os := newFakeShoesWindowsNetwork()
	os.interfaces = append(os.interfaces, shoesWindowsAdapter{luid: 2, alias: "Ethernet", up: true})
	peer := netip.MustParseAddr("203.0.113.1")
	os.best[2] = fakeShoesBestRoute(2, "203.0.113.0/24", "0.0.0.0", 0, 20)
	routes := shoesWindowsRoutes{api: os}
	install, err := routes.prepareUplink(peer, shoesTestTunnel)
	if err != nil {
		t.Fatal(err)
	}
	cleanup, err := install()
	if err != nil {
		t.Fatal(err)
	}
	key := shoesWindowsRoute{2, netip.PrefixFrom(peer, 32), netip.IPv4Unspecified()}
	os.routes[key] = 7
	if err := cleanup(); err != nil || os.routes[key] != 7 {
		t.Fatalf("cleanup removed externally modified route: %v %v", err, os.routes)
	}
}

func TestShoesWindowsTunnelCapturesBothFamiliesWithIPv6Disabled(t *testing.T) {
	os := newFakeShoesWindowsNetwork()
	routes := shoesWindowsRoutes{api: os}
	ipv4 := netip.MustParsePrefix("198.18.0.1/30")
	cleanup, err := routes.configureTunnel(shoesTestTunnel, ipv4, netip.Prefix{}, []netip.Addr{ipv4.Addr().Next()})
	if err != nil {
		t.Fatal(err)
	}
	if len(os.routes) != 4 || len(os.addresses) != 1 || os.dns.serversByIP != [2]string{"198.18.0.2", ""} {
		t.Fatalf("unexpected tunnel setup: %v %v %v", os.routes, os.addresses, os.dns)
	}
	for _, cidr := range []string{"0.0.0.0/1", "128.0.0.0/1", "::/1", "8000::/1"} {
		prefix := netip.MustParsePrefix(cidr)
		hop := netip.IPv6Unspecified()
		if prefix.Addr().Is4() {
			hop = netip.IPv4Unspecified()
		}
		key := shoesWindowsRoute{1, prefix, hop}
		if metric, exists := os.routes[key]; !exists || metric != 0 {
			t.Fatalf("missing on-link capture route %v", key)
		}
	}
	if err := cleanup(); err != nil || len(os.routes) != 0 || len(os.addresses) != 0 || os.dns.serversByIP != [2]string{} {
		t.Fatalf("cleanup = %v, remaining %v %v %v", err, os.routes, os.addresses, os.dns)
	}
	before := len(os.calls)
	if err := cleanup(); err != nil || len(os.calls) != before {
		t.Fatalf("repeat cleanup touched the OS: %v, %v", err, os.calls[before:])
	}
}

func TestShoesWindowsTunnelRollbackPreservesExistingState(t *testing.T) {
	for _, failure := range []string{"add address v6", "add route v6", "set DNS v6"} {
		t.Run(failure, func(t *testing.T) {
			os := newFakeShoesWindowsNetwork()
			ipv4 := netip.MustParsePrefix("198.18.0.1/30")
			ipv6 := netip.MustParsePrefix("fd00::1/126")
			borrowed := shoesWindowsRoute{1, netip.MustParsePrefix("128.0.0.0/1"), netip.IPv4Unspecified()}
			other := shoesWindowsRoute{9, netip.MustParsePrefix("0.0.0.0/1"), netip.MustParseAddr("192.0.2.1")}
			os.routes[borrowed] = 12
			os.routes[other] = 20
			os.addresses[fakeShoesAddress{1, ipv4.Addr()}] = uint8(ipv4.Bits())
			originalDNS := [2]string{"192.0.2.53", "2001:db8::53"}
			os.dns.serversByIP = originalDNS
			os.fail[failure] = errors.New("private string or address 192.0.2.123")
			routes := shoesWindowsRoutes{api: os}
			cleanup, err := routes.configureTunnel(shoesTestTunnel, ipv4, ipv6, []netip.Addr{ipv6.Addr().Next(), ipv4.Addr().Next()})
			if err == nil || strings.Contains(err.Error(), "192.0.2.123") || cleanup != nil {
				t.Fatalf("expected sanitized error and complete rollback, got %v (pending cleanup %t)", err, cleanup != nil)
			}
			if !reflect.DeepEqual(os.routes, map[shoesWindowsRoute]uint32{borrowed: 12, other: 20}) ||
				!reflect.DeepEqual(os.addresses, map[fakeShoesAddress]uint8{{1, ipv4.Addr()}: uint8(ipv4.Bits())}) || os.dns.serversByIP != originalDNS {
				t.Fatalf("rollback did not restore state: %v %v %v", os.routes, os.addresses, os.dns)
			}
		})
	}
}

func TestShoesWindowsTunnelRollbackCanRetryOneFailedUndo(t *testing.T) {
	os := newFakeShoesWindowsNetwork()
	os.fail["set DNS v4"] = windows.ERROR_INVALID_PARAMETER
	os.fail["delete route v6"] = windows.ERROR_ACCESS_DENIED
	routes := shoesWindowsRoutes{api: os}
	ipv4 := netip.MustParsePrefix("198.18.0.1/30")
	cleanup, err := routes.configureTunnel(shoesTestTunnel, ipv4, netip.Prefix{}, []netip.Addr{ipv4.Addr().Next()})
	if err == nil || !strings.Contains(err.Error(), "set DNS (Windows status 87)") ||
		!strings.Contains(err.Error(), "remove owned route (Windows status 5)") || cleanup == nil {
		t.Fatalf("expected both failures and retry, got %v", err)
	}
	if len(os.routes) != 1 || len(os.addresses) != 0 {
		t.Fatalf("rollback did not continue after a failed undo: %v %v", os.routes, os.addresses)
	}
	before := len(os.calls)
	if err := cleanup(); err != nil || len(os.routes) != 0 || !reflect.DeepEqual(os.calls[before:], []string{"delete route v6"}) {
		t.Fatalf("expected to retry only the failed cleanup: %v %v %v", err, os.routes, os.calls[before:])
	}
}

func TestShoesWindowsTunnelRequiresFullAlias(t *testing.T) {
	os := newFakeShoesWindowsNetwork()
	routes := shoesWindowsRoutes{api: os}
	_, err := routes.configureTunnel("Fetu", netip.MustParsePrefix("198.18.0.1/30"), netip.Prefix{}, nil)
	if err == nil || !strings.Contains(err.Error(), "exact alias") || len(os.calls) != 0 {
		t.Fatalf("wrong alias led to OS writes: %v %v", err, os.calls)
	}
}

func fakeShoesBestRoute(luid winipcfg.LUID, prefix, gateway string, metric uint32, cost uint64) shoesWindowsBestRoute {
	return shoesWindowsBestRoute{shoesWindowsRoute{luid, netip.MustParsePrefix(prefix), netip.MustParseAddr(gateway)}, metric, cost}
}

type fakeShoesAddress struct {
	luid winipcfg.LUID
	addr netip.Addr
}

type fakeShoesWindowsNetwork struct {
	interfaces []shoesWindowsAdapter
	best       map[winipcfg.LUID]shoesWindowsBestRoute
	queried    []winipcfg.LUID
	routes     map[shoesWindowsRoute]uint32
	addresses  map[fakeShoesAddress]uint8
	dns        shoesWindowsDNS
	calls      []string
	fail       map[string]error
}

func newFakeShoesWindowsNetwork() *fakeShoesWindowsNetwork {
	return &fakeShoesWindowsNetwork{
		interfaces: []shoesWindowsAdapter{{luid: 1, alias: shoesTestTunnel, up: true}},
		best:       make(map[winipcfg.LUID]shoesWindowsBestRoute),
		routes:     make(map[shoesWindowsRoute]uint32),
		addresses:  make(map[fakeShoesAddress]uint8),
		dns:        shoesWindowsDNS{guid: windows.GUID{Data1: 1}},
		fail:       make(map[string]error),
	}
}

func (f *fakeShoesWindowsNetwork) adapters() ([]shoesWindowsAdapter, error) { return f.interfaces, nil }

func (f *fakeShoesWindowsNetwork) bestRoute(luid winipcfg.LUID, _ netip.Addr) (shoesWindowsBestRoute, error) {
	f.queried = append(f.queried, luid)
	route, found := f.best[luid]
	if !found {
		return shoesWindowsBestRoute{}, windows.ERROR_NOT_FOUND
	}
	return route, nil
}

func (f *fakeShoesWindowsNetwork) lookupRoute(route shoesWindowsRoute) error {
	if _, found := f.routes[route]; !found {
		return windows.ERROR_NOT_FOUND
	}
	return nil
}

func (f *fakeShoesWindowsNetwork) addRoute(route shoesWindowsRoute, metric uint32) error {
	if err := f.record("add route", route.prefix.Addr().Is6()); err != nil {
		return err
	}
	if _, found := f.routes[route]; found {
		return windows.ERROR_OBJECT_ALREADY_EXISTS
	}
	f.routes[route] = metric
	return nil
}

func (f *fakeShoesWindowsNetwork) deleteRoute(route shoesWindowsRoute, metric uint32) error {
	if err := f.record("delete route", route.prefix.Addr().Is6()); err != nil {
		return err
	}
	current, found := f.routes[route]
	if !found {
		return windows.ERROR_NOT_FOUND
	}
	if current == metric {
		delete(f.routes, route)
	}
	return nil
}

func (f *fakeShoesWindowsNetwork) addressPrefix(luid winipcfg.LUID, addr netip.Addr) (uint8, error) {
	bits, found := f.addresses[fakeShoesAddress{luid, addr}]
	if !found {
		return 0, windows.ERROR_NOT_FOUND
	}
	return bits, nil
}

func (f *fakeShoesWindowsNetwork) addAddress(luid winipcfg.LUID, prefix netip.Prefix) error {
	if err := f.record("add address", prefix.Addr().Is6()); err != nil {
		return err
	}
	key := fakeShoesAddress{luid, prefix.Addr()}
	if _, found := f.addresses[key]; found {
		return windows.ERROR_OBJECT_ALREADY_EXISTS
	}
	f.addresses[key] = uint8(prefix.Bits())
	return nil
}

func (f *fakeShoesWindowsNetwork) deleteAddress(luid winipcfg.LUID, prefix netip.Prefix) error {
	if err := f.record("delete address", prefix.Addr().Is6()); err != nil {
		return err
	}
	delete(f.addresses, fakeShoesAddress{luid, prefix.Addr()})
	return nil
}

func (f *fakeShoesWindowsNetwork) readDNS(luid winipcfg.LUID) (shoesWindowsDNS, error) {
	if luid != winipcfg.LUID(f.dns.guid.Data1) {
		return shoesWindowsDNS{}, windows.ERROR_NOT_FOUND
	}
	return f.dns, nil
}

func (f *fakeShoesWindowsNetwork) setDNS(guid windows.GUID, ipv6 bool, servers string) error {
	if guid != f.dns.guid {
		return windows.ERROR_INVALID_PARAMETER
	}
	index := 0
	if ipv6 {
		index = 1
	}
	// Simulate an update that reports an error after writing the system setting.
	f.dns.serversByIP[index] = servers
	return f.record("set DNS", ipv6)
}

func (f *fakeShoesWindowsNetwork) record(operation string, ipv6 bool) error {
	family := "v4"
	if ipv6 {
		family = "v6"
	}
	operation += " " + family
	f.calls = append(f.calls, operation)
	err := f.fail[operation]
	delete(f.fail, operation)
	return err
}
