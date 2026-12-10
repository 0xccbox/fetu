//go:build windows

package main

import (
	"errors"
	"net"
	"net/netip"
	"os"
	"slices"
	"testing"
	"unsafe"

	"golang.org/x/sys/windows"
)

func TestWindowsShoesFirewallPolicy(t *testing.T) {
	peers := []netip.Addr{netip.MustParseAddr("192.0.2.50"), netip.MustParseAddr("2001:db8::50")}
	rules := windowsShoesRules("shoes", "service", peers)
	peerRules := 0
	for _, rule := range rules {
		if rule.action == fwpActionBlock || rule.flags == fwpConditionFlagIsLoopback {
			continue
		}
		if rule.luid != 0 || rule.weight >= shoesWFPDNSWeight {
			t.Fatalf("physical exception outranks DNS or preauthorizes a TUN: %+v", rule)
		}
		if rule.appPath != "" {
			peerRules++
			if !slices.Contains(peers, rule.remote.Addr()) || rule.remote.Bits() != rule.remote.Addr().BitLen() ||
				(rule.layer != guidLayerALEAuthConnectV4 && rule.layer != guidLayerALEAuthConnectV6) ||
				(rule.layer == guidLayerALEAuthConnectV4) != rule.remote.Addr().Is4() ||
				(rule.appPath == "service" && rule.protocol != shoesWFPTCP) ||
				(rule.appPath == "shoes" && rule.protocol != shoesWFPTCP && rule.protocol != shoesWFPUDP) ||
				(rule.appPath != "service" && rule.appPath != "shoes") {
				t.Fatalf("invalid peer exception: %+v", rule)
			}
			continue
		}
		switch rule.protocol {
		case shoesWFPUDP:
			if rule.layer == guidLayerALEAuthConnectV4 && (rule.localPort != 68 || rule.remotePort != 67 || rule.remote.String() != "255.255.255.255/32") {
				t.Fatalf("overly broad DHCPv4 rule: %+v", rule)
			}
			if rule.layer == guidLayerALEAuthConnectV6 && (rule.localPort != 546 || rule.remotePort != 547 || rule.local.String() != "fe80::/10" ||
				(rule.remote.String() != "ff02::1:2/128" && rule.remote.String() != "fe80::/10")) {
				t.Fatalf("overly broad DHCPv6 rule: %+v", rule)
			}
		case shoesWFPICMPv6:
			if !rule.remote.IsValid() || rule.remote.Bits() < 10 || rule.remotePort != 0 ||
				!slices.Contains([]uint16{130, 131, 132, 133, 134, 135, 136, 143}, rule.localPort) {
				t.Fatalf("overly broad IPv6 link rule: %+v", rule)
			}
		default:
			t.Fatalf("unexpected unrestricted permit: %+v", rule)
		}
	}
	if peerRules != 6 {
		t.Fatalf("wanted TCP and UDP for shoes plus TCP for the service for each peer, got %d", peerRules)
	}
	for _, layer := range shoesWFPLayers {
		if !slices.ContainsFunc(rules, func(rule windowsShoesRule) bool {
			return rule.layer == layer && rule.action == fwpActionBlock && rule.weight == 0
		}) {
			t.Fatalf("missing catch-all block on %v", layer)
		}
	}
	for _, layer := range shoesWFPLayers[:2] {
		for _, protocol := range []uint8{shoesWFPTCP, shoesWFPUDP} {
			if !slices.ContainsFunc(rules, func(rule windowsShoesRule) bool {
				return rule.layer == layer && rule.action == fwpActionBlock && rule.remotePort == 53 &&
					rule.protocol == protocol && rule.weight == shoesWFPDNSWeight
			}) {
				t.Fatalf("missing physical DNS block for protocol %d at %v", protocol, layer)
			}
		}
	}
	tunRules := windowsShoesTunRules(37)
	if len(tunRules) != 2*len(shoesWFPLayers) {
		t.Fatalf("expected normal and reauthorization permits for all tunnel layers, got %d", len(tunRules))
	}
	for i, rule := range tunRules {
		wantField := guidCondNexthopInterface
		if (i/2 >= 2) != (i%2 == 1) {
			wantField = guidCondArrivalInterface
		}
		var flags uint32
		if i%2 == 1 {
			flags = fwpConditionFlagIsReauthorize
		}
		if rule.luid != 37 || rule.interfaceField != wantField || rule.flags != flags || rule.action != fwpActionPermit || rule.weight <= shoesWFPDNSWeight {
			t.Fatalf("TUN permit must match only its own interface and allow its DNS: %+v", rule)
		}
	}
}

func TestWindowsShoesWFPTransactions(t *testing.T) {
	for _, failure := range []string{"", "begin", "remove", "add", "commit"} {
		t.Run("error="+failure, func(t *testing.T) {
			engine := wfpPolicy{handle: windows.Handle(99)}
			api := fakeShoesWFP{t: t, engine: engine, failure: failure}
			ids, err := replaceShoesWFPFilters(&api, engine, false, []uint64{1}, []windowsShoesRule{{}})
			if failure == "" {
				if err != nil || !slices.Equal(ids, []uint64{2}) || !slices.Equal(api.calls, []string{"begin", "remove", "add", "commit"}) {
					t.Fatalf("replacement = %v %v %v", ids, err, api.calls)
				}
				return
			}
			if err == nil || ids != nil || (failure != "begin" && api.calls[len(api.calls)-1] != "abort") ||
				(failure == "begin" && len(api.calls) != 1) {
				t.Fatalf("failed transaction was not isolated: %v %v %v", ids, err, api.calls)
			}
		})
	}
}

type fakeShoesWFP struct {
	t       *testing.T
	engine  wfpPolicy
	failure string
	calls   []string
}

func (f *fakeShoesWFP) call(engine wfpPolicy, method string) error {
	if engine.handle != f.engine.handle {
		f.t.Fatalf("replacement changed WFP session: %v", engine)
	}
	f.calls = append(f.calls, method)
	if method == f.failure {
		return errors.New("injected WFP failure")
	}
	return nil
}
func (f *fakeShoesWFP) begin(engine wfpPolicy) error       { return f.call(engine, "begin") }
func (f *fakeShoesWFP) addSublayer(engine wfpPolicy) error { return f.call(engine, "sublayer") }
func (f *fakeShoesWFP) remove(engine wfpPolicy, id uint64) error {
	if id != 1 {
		f.t.Fatalf("unexpected deletion: %d", id)
	}
	return f.call(engine, "remove")
}
func (f *fakeShoesWFP) add(engine wfpPolicy, _ windowsShoesRule) (uint64, error) {
	return 2, f.call(engine, "add")
}
func (f *fakeShoesWFP) commit(engine wfpPolicy) error { return f.call(engine, "commit") }
func (f *fakeShoesWFP) abort(engine wfpPolicy)        { _ = f.call(engine, "abort") }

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
