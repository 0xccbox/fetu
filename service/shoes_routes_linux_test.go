//go:build linux

package main

import (
	"errors"
	"net"
	"net/netip"
	"slices"
	"strings"
	"testing"
)

type shoesLinuxExpectedCommand struct {
	args   []string
	output string
	err    error
}

func shoesLinuxCommands(t *testing.T, expected ...shoesLinuxExpectedCommand) shoesLinuxCommand {
	t.Helper()
	next := 0
	t.Cleanup(func() {
		if next != len(expected) {
			t.Errorf("ran %d of %d expected commands; next %q", next, len(expected), expected[next].args)
		}
	})
	return func(args ...string) ([]byte, error) {
		t.Helper()
		if next >= len(expected) {
			t.Fatalf("unexpected command %q", args)
		}
		step := expected[next]
		next++
		if !slices.Equal(args, step.args) {
			t.Fatalf("command %d: got %q, want %q", next, args, step.args)
		}
		return []byte(step.output), step.err
	}
}

func shoesLinuxExpect(args, output string) shoesLinuxExpectedCommand {
	return shoesLinuxExpectedCommand{args: strings.Fields(args), output: output}
}

func TestShoesLinuxPrepareUplinkSkipsActiveTUNAndPinsSpecificGateway(t *testing.T) {
	network := shoesLinuxNetwork{ip: shoesLinuxCommands(t,
		shoesLinuxExpect("-j -N -4 route get 203.0.113.9", `[{"dev":"FetuVPN"}]`),
		shoesLinuxExpect("-j -N -4 route show table 254 match 203.0.113.9/32", `[
 {"dst":"128.0.0.0/1","dev":"FetuVPN"},
 {"dst":"203.0.113.0/24","dev":"eth1","gateway":"198.51.100.1","metric":50,"flags":["onlink"]},
 {"dst":"default","dev":"wlan0","gateway":"192.0.2.1","metric":10}]`),
		shoesLinuxExpect("-j -N -4 route get 203.0.113.9 oif eth1", `[{"dev":"eth1","gateway":"198.51.100.1"}]`),
		shoesLinuxExpect("-j -N -4 route show table 254 exact 203.0.113.9/32", `[]`),
		shoesLinuxExpect("-4 route add 203.0.113.9/32 table 254 dev eth1 proto 243 via 198.51.100.1 onlink", ""),
		shoesLinuxExpect("-j -N -4 route get 203.0.113.9", `[{"dev":"eth1","gateway":"198.51.100.1"}]`),
		shoesLinuxExpect("-4 route del 203.0.113.9/32 table 254 dev eth1 proto 243 via 198.51.100.1 onlink", ""),
	)}
	install, err := network.prepareUplink(netip.MustParseAddr("203.0.113.9"), "fetu-shoes")
	if err != nil {
		t.Fatal(err)
	}
	cleanup, err := install()
	if err != nil {
		t.Fatal(err)
	}
	if err := cleanup(); err != nil {
		t.Fatal(err)
	}
	if err := cleanup(); err != nil {
		t.Fatal(err)
	}
}

func TestShoesLinuxUplinkBorrowsExistingIPv6HostRoute(t *testing.T) {
	const route = `[{"dst":"2001:db8::9","dev":"eth0","gateway":"fe80::1","table":"100"}]`
	network := shoesLinuxNetwork{ip: shoesLinuxCommands(t,
		shoesLinuxExpect("-j -N -6 route get 2001:db8::9", route),
		shoesLinuxExpect("-j -N -6 route show table 100 exact 2001:db8::9/128", route),
		shoesLinuxExpect("-j -N -6 route get 2001:db8::9", route),
	)}
	install, err := network.prepareUplink(netip.MustParseAddr("2001:db8::9"), "FetuVPN")
	if err != nil {
		t.Fatal(err)
	}
	cleanup, err := install()
	if err != nil {
		t.Fatal(err)
	}
	if err := cleanup(); err != nil {
		t.Fatal(err)
	}
}

func TestShoesLinuxUplinkRollsBackWhenPolicyShadowsHostRoute(t *testing.T) {
	network := shoesLinuxNetwork{ip: shoesLinuxCommands(t,
		shoesLinuxExpect("-j -N -4 route get 203.0.113.9", `[{"dev":"eth0"}]`),
		shoesLinuxExpect("-j -N -4 route show table 254 exact 203.0.113.9/32", `[]`),
		shoesLinuxExpect("-4 route add 203.0.113.9/32 table 254 dev eth0 proto 243", ""),
		shoesLinuxExpect("-j -N -4 route get 203.0.113.9", `[{"dev":"FetuVPN","table":"100"}]`),
		shoesLinuxExpect("-4 route del 203.0.113.9/32 table 254 dev eth0 proto 243", ""),
	)}
	install, err := network.prepareUplink(netip.MustParseAddr("203.0.113.9"), "FetuVPN")
	if err != nil {
		t.Fatal(err)
	}
	if cleanup, err := install(); err != errShoesLinuxRoute || cleanup != nil {
		t.Fatalf("got cleanup %v, err %v", cleanup != nil, err)
	}
}

func TestShoesLinuxUplinkKeepsConcurrentRouteOnAddFailure(t *testing.T) {
	add := shoesLinuxExpect("-4 route add 203.0.113.9/32 table 254 dev eth0 proto 243", "")
	add.err = errors.New("file exists: 203.0.113.9")
	network := shoesLinuxNetwork{ip: shoesLinuxCommands(t,
		shoesLinuxExpect("-j -N -4 route get 203.0.113.9", `[{"dev":"eth0"}]`),
		shoesLinuxExpect("-j -N -4 route show table 254 exact 203.0.113.9/32", `[]`),
		add,
	)}
	install, err := network.prepareUplink(netip.MustParseAddr("203.0.113.9"), "FetuVPN")
	if err != nil {
		t.Fatal(err)
	}
	if cleanup, err := install(); err != errShoesLinuxRoute || cleanup != nil {
		t.Fatalf("got cleanup %v, err %v", cleanup != nil, err)
	}
}

func shoesLinuxMockTunnel() ([]net.Interface, error) {
	return []net.Interface{{Name: "FetuVPN", Index: 7, MTU: 1350}}, nil
}

func shoesLinuxExpectedTunnel(addIPv6 bool) (configure, cleanup []shoesLinuxExpectedCommand) {
	configure = []shoesLinuxExpectedCommand{
		shoesLinuxExpect("link set dev if7 mtu 1500 up", ""),
		shoesLinuxExpect("-4 address add 172.19.0.1/30 dev if7 noprefixroute", ""),
	}
	cleanup = []shoesLinuxExpectedCommand{
		shoesLinuxExpect("-4 address del 172.19.0.1/30 dev if7", ""),
		shoesLinuxExpect("link set dev if7 mtu 1350 down", ""),
	}
	if addIPv6 {
		configure = append(configure, shoesLinuxExpect("-6 address add fdfe:dcba:9876::1/126 dev if7 noprefixroute", ""))
		cleanup = append([]shoesLinuxExpectedCommand{shoesLinuxExpect("-6 address del fdfe:dcba:9876::1/126 dev if7", "")}, cleanup...)
	}
	for _, route := range []struct{ family, prefix string }{{"-4", "0.0.0.0/1"}, {"-4", "128.0.0.0/1"}, {"-6", "::/1"}, {"-6", "8000::/1"}} {
		configure = append(configure,
			shoesLinuxExpect("-j -N "+route.family+" route show table 254 exact "+route.prefix, `[]`),
			shoesLinuxExpect(route.family+" route add "+route.prefix+" table 254 dev if7 proto 243", ""),
		)
		del := shoesLinuxExpect(route.family+" route del "+route.prefix+" table 254 dev if7 proto 243", "")
		cleanup = append([]shoesLinuxExpectedCommand{del}, cleanup...)
	}
	configure = append(configure, shoesLinuxExpect("-j -N -4 route get 172.19.0.2", `[{"dev":"FetuVPN"}]`))
	return configure, cleanup
}

func TestShoesLinuxTunnelCapturesIPv6WhenDisabledAndRestoresDNS(t *testing.T) {
	configureIP, cleanupIP := shoesLinuxExpectedTunnel(false)
	network := shoesLinuxNetwork{
		interfaces: shoesLinuxMockTunnel,
		usesStub:   func() bool { return true },
		ip:         shoesLinuxCommands(t, append(configureIP, cleanupIP...)...),
		resolve: shoesLinuxCommands(t,
			shoesLinuxExpect("domain", "Global:\nLink 2 (eth0):\nLink 7 (FetuVPN): ~old.example\n"),
			shoesLinuxExpect("dns FetuVPN", "Link 7 (FetuVPN): 192.0.2.12\n"),
			shoesLinuxExpect("dns 7 172.19.0.2", ""),
			shoesLinuxExpect("domain 7 ~.", ""),
			shoesLinuxExpect("domain", "Global:\nLink 2 (eth0):\nLink 7 (FetuVPN): ~.\n"),
			shoesLinuxExpect("dns FetuVPN", "Link 7 (FetuVPN): 172.19.0.2\n"),
			shoesLinuxExpect("domain 7 ~old.example", ""),
			shoesLinuxExpect("dns 7 192.0.2.12", ""),
		),
	}
	cleanup, err := network.configureTunnel("FetuVPN", netip.MustParsePrefix("172.19.0.1/30"), netip.Prefix{}, []netip.Addr{netip.MustParseAddr("172.19.0.2")})
	if err != nil {
		t.Fatal(err)
	}
	if err := cleanup(); err != nil {
		t.Fatal(err)
	}
	if err := cleanup(); err != nil {
		t.Fatal(err)
	}
}

func TestShoesLinuxTunnelRollsBackPartialDNSAndAllNetworkChanges(t *testing.T) {
	configureIP, cleanupIP := shoesLinuxExpectedTunnel(true)
	network := shoesLinuxNetwork{
		interfaces: shoesLinuxMockTunnel,
		usesStub:   func() bool { return true },
		ip:         shoesLinuxCommands(t, append(configureIP, cleanupIP...)...),
		resolve: shoesLinuxCommands(t,
			shoesLinuxExpect("domain", "Global:\nLink 7 (FetuVPN):\n"),
			shoesLinuxExpect("dns FetuVPN", "Link 7 (FetuVPN):\n"),
			shoesLinuxExpect("dns 7 172.19.0.2", ""),
			shoesLinuxExpectedCommand{args: []string{"domain", "7", "~."}, err: errShoesLinuxTimeout},
			shoesLinuxExpectedCommand{args: []string{"domain", "7", ""}},
			shoesLinuxExpectedCommand{args: []string{"dns", "7", ""}},
		),
	}
	cleanup, err := network.configureTunnel("FetuVPN", netip.MustParsePrefix("172.19.0.1/30"), netip.MustParsePrefix("fdfe:dcba:9876::1/126"), []netip.Addr{netip.MustParseAddr("172.19.0.2")})
	if err != errShoesLinuxDNS || cleanup != nil {
		t.Fatalf("got cleanup %v, err %v", cleanup != nil, err)
	}
}

func TestShoesLinuxTunnelCleanupLeavesRecreatedLinkAlone(t *testing.T) {
	for _, tc := range []struct {
		name      string
		remaining []net.Interface
	}{
		{name: "removed"},
		{name: "recreated", remaining: []net.Interface{{Name: "FetuVPN", Index: 8, MTU: 1400}}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			var closed bool
			configureIP, _ := shoesLinuxExpectedTunnel(false)
			network := shoesLinuxNetwork{
				interfaces: func() ([]net.Interface, error) {
					if closed {
						return tc.remaining, nil
					}
					return shoesLinuxMockTunnel()
				},
				usesStub: func() bool { return true },
				ip:       shoesLinuxCommands(t, configureIP...),
				resolve: shoesLinuxCommands(t,
					shoesLinuxExpect("domain", "Global:\nLink 7 (FetuVPN):\n"),
					shoesLinuxExpect("dns FetuVPN", "Link 7 (FetuVPN):\n"),
					shoesLinuxExpect("dns 7 172.19.0.2", ""),
					shoesLinuxExpect("domain 7 ~.", ""),
					shoesLinuxExpect("domain", "Global:\nLink 7 (FetuVPN): ~.\n"),
					shoesLinuxExpect("dns FetuVPN", "Link 7 (FetuVPN): 172.19.0.2\n"),
				),
			}
			cleanup, err := network.configureTunnel("FetuVPN", netip.MustParsePrefix("172.19.0.1/30"), netip.Prefix{}, []netip.Addr{netip.MustParseAddr("172.19.0.2")})
			if err != nil {
				t.Fatal(err)
			}
			closed = true
			for range 2 {
				if err := cleanup(); err != nil {
					t.Fatal(err)
				}
			}
		})
	}
}

func TestShoesLinuxLinkCleanupHandlesRemovalDuringUndo(t *testing.T) {
	var closed bool
	network := shoesLinuxNetwork{interfaces: func() ([]net.Interface, error) {
		if closed {
			return []net.Interface{{Name: "FetuVPN", Index: 8, MTU: 1400}}, nil
		}
		return shoesLinuxMockTunnel()
	}}
	cleanup := network.linkCleanup(7, func() error {
		if closed {
			t.Fatal("ran rollback after original interface was removed")
		}
		closed = true
		return errShoesLinuxTool
	})
	for range 2 {
		if err := cleanup(); err != nil {
			t.Fatal(err)
		}
	}
}

func TestShoesLinuxRejectsUnsafeDNSBeforeChangingNetwork(t *testing.T) {
	for _, tc := range []struct {
		name         string
		stub         bool
		domainOutput string
	}{
		{"no stub", false, ""},
		{"competing domain", true, "Global:\nLink 2 (eth0): corp.example\nLink 7 (FetuVPN):\n"},
		{"competing root", true, "Global:\nLink 2 (eth0): ~.\nLink 7 (FetuVPN):\n"},
		{"global search", true, "Global: corp.example\nLink 7 (FetuVPN):\n"},
		{"missing tunnel", true, "Global:\nLink 2 (eth0):\n"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			network := shoesLinuxNetwork{interfaces: shoesLinuxMockTunnel, usesStub: func() bool { return tc.stub }, ip: shoesLinuxCommands(t), resolve: shoesLinuxCommands(t)}
			if tc.stub {
				network.resolve = shoesLinuxCommands(t, shoesLinuxExpect("domain", tc.domainOutput))
			}
			cleanup, err := network.configureTunnel("FetuVPN", netip.MustParsePrefix("172.19.0.1/30"), netip.Prefix{}, []netip.Addr{netip.MustParseAddr("172.19.0.2")})
			if err != errShoesLinuxDNS || cleanup != nil {
				t.Fatalf("got cleanup %v, err %v", cleanup != nil, err)
			}
		})
	}
}

func TestShoesLinuxDNSStubConfig(t *testing.T) {
	for _, tc := range []struct {
		config string
		want   bool
	}{
		{"# stub\nnameserver 127.0.0.53\nsearch lan\n", true},
		{"nameserver 127.0.0.53\nnameserver 192.0.2.10\n", false},
		{"# nameserver 127.0.0.53\n", false},
		{"nameserver 127.0.0.54\n", false},
	} {
		if got := shoesLinuxStubConfig(tc.config); got != tc.want {
			t.Errorf("stub config %q: got %v, want %v", tc.config, got, tc.want)
		}
	}
}

func TestShoesLinuxCleanupContinuesAndRetriesOnlyFailedSteps(t *testing.T) {
	var calls []string
	changes := &shoesLinuxChanges{}
	changes.add(func() error { calls = append(calls, "remove address"); return nil })
	fail := true
	changes.add(func() error {
		calls = append(calls, "remove route")
		if fail {
			fail = false
			return errors.New("ip command containing private addresses")
		}
		return nil
	})
	changes.add(func() error { calls = append(calls, "restore DNS"); return nil })
	retry, err := shoesLinuxFail(changes.cleanup, errShoesLinuxTunnel)
	if !errors.Is(err, errShoesLinuxTunnel) || !errors.Is(err, errShoesLinuxCleanup) || retry == nil {
		t.Fatalf("got retry %v, err %v", retry != nil, err)
	}
	if err := retry(); err != nil {
		t.Fatal(err)
	}
	if want := []string{"restore DNS", "remove route", "remove address", "remove route"}; !slices.Equal(calls, want) {
		t.Fatalf("cleanup order: got %q, want %q", calls, want)
	}
}
