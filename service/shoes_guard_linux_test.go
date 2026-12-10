//go:build linux

package main

import (
	"encoding/json"
	"errors"
	"fmt"
	"net/netip"
	"reflect"
	"strings"
	"testing"
)

// fakeLinuxShoesNFT models only list and atomic commit. It never calls nft,
// installs a route, or opens a network interface.
type fakeLinuxShoesNFT struct {
	handle      uint64
	owner       string
	marker      bool
	active      bool
	dormant     bool
	batch       string
	otherTable  bool
	failInspect bool
	malformed   bool
	failApply   bool
	commitError bool
	applyCount  int
}

func (f *fakeLinuxShoesNFT) run(input string, args ...string) ([]byte, error) {
	if reflect.DeepEqual(args, []string{"-j", "-a", "-n", "list", "tables", "inet"}) ||
		reflect.DeepEqual(args, []string{"-j", "-a", "-n", "list", "table", "inet", linuxShoesTable}) {
		if input != "" || f.failInspect {
			return nil, errors.New("list failed")
		}
		if f.malformed {
			return []byte(`{"nftables":null}`), nil
		}
		entries := []any{map[string]any{"metainfo": map[string]int{"json_schema_version": 1}}}
		if f.otherTable && args[4] == "tables" {
			entries = append(entries, map[string]any{"table": map[string]any{"family": "inet", "name": "other", "handle": 321}})
		}
		if f.handle != 0 {
			table := map[string]any{"family": "inet", "name": linuxShoesTable, "handle": f.handle}
			if args[4] == "table" {
				table["comment"] = f.owner
				if f.dormant {
					table["flags"] = []string{"dormant"}
				}
			}
			entries = append(entries, map[string]any{"table": table})
			if args[4] == "table" {
				if f.active {
					for _, chain := range []string{"output", "forward"} {
						entries = append(entries, map[string]any{"chain": map[string]any{
							"family": "inet", "table": linuxShoesTable, "name": chain, "hook": chain, "type": "filter", "policy": "drop",
						}})
					}
				}
				if f.marker {
					entries = append(entries, map[string]any{"rule": map[string]any{
						"family": "inet", "table": linuxShoesTable, "chain": "output", "comment": linuxShoesOwner,
					}})
				}
			}
		}
		return json.Marshal(map[string]any{"nftables": entries})
	}
	if !reflect.DeepEqual(args, []string{"-f", "-"}) || input == "" {
		return nil, errors.New("unexpected command")
	}
	f.applyCount++
	if f.failApply {
		return nil, errors.New("nft batch failed before commit")
	}
	if f.handle != 0 && !strings.HasPrefix(input, fmt.Sprintf("delete table inet handle %d\n", f.handle)) {
		return nil, errors.New("missing exact handle deletion")
	}
	if strings.Contains(input, "create table inet "+linuxShoesTable) {
		f.handle++
		f.owner, f.marker, f.active, f.dormant = linuxShoesOwner, true, true, false
		f.batch = input
	} else if f.handle != 0 && input == fmt.Sprintf("delete table inet handle %d\n", f.handle) {
		f.handle, f.batch, f.active = 0, "", false
	} else {
		return nil, errors.New("unexpected transaction")
	}
	if f.commitError {
		return nil, errors.New("command timed out after commit")
	}
	return nil, nil
}

func (f *fakeLinuxShoesNFT) guard() *linuxShoesGuard { return &linuxShoesGuard{run: f.run} }

func TestLinuxShoesGuardBatchPolicy(t *testing.T) {
	f := &fakeLinuxShoesNFT{otherTable: true}
	g := f.guard()
	peers := []netip.Addr{netip.MustParseAddr("192.0.2.2"), netip.MustParseAddr("2001:db8::2"), netip.MustParseAddr("::ffff:192.0.2.2")}
	if err := g.Arm("FetuVPN", peers); err != nil {
		t.Fatal(err)
	}
	if !g.IsArmed() || f.applyCount != 1 {
		t.Fatal("guard not installed in one batch")
	}
	for _, expected := range []string{
		`create table inet fetu_shoes_guard { comment "Fetu shoes guard v1"; }`,
		`type filter hook output priority 100; policy drop;`,
		`type filter hook forward priority 100; policy drop;`,
		`output oifname "lo" accept`,
		`output oifname "FetuVPN" meta oiftype 65534 accept`,
		`forward oifname "FetuVPN" meta oiftype 65534 accept`,
		`output udp dport 53 drop`, `output tcp dport 53 drop`,
		`ip daddr 255.255.255.255 udp sport 68 udp dport 67 accept`,
		`ip6 saddr fe80::/10 ip6 daddr { ff02::1:2, fe80::/10 } udp sport 546 udp dport 547 accept`,
		`ip6 hoplimit 255 icmpv6 type 133 accept`,
		`ip6 hoplimit 255 icmpv6 type { 135, 136 } accept`,
		`ip6 hoplimit 1 icmpv6 type { 131, 132, 143 } accept`,
		`meta skuid 0 ip daddr { 192.0.2.2 } meta l4proto { tcp, udp } accept`,
		`meta skuid 0 ip6 daddr { 2001:db8::2 } meta l4proto { tcp, udp } accept`,
		`drop comment "Fetu shoes guard v1"`,
	} {
		if !strings.Contains(f.batch, expected) {
			t.Errorf("missing rule %q", expected)
		}
	}
	for _, forbidden := range []string{"flush ruleset", "ct state", `oifname "*"`, "other", "policy accept", "dport 53 accept", "delete table"} {
		if strings.Contains(f.batch, forbidden) {
			t.Errorf("unexpected broad or unrelated rule %q", forbidden)
		}
	}
	if strings.Index(f.batch, `output tcp dport 53 drop`) > strings.Index(f.batch, `meta skuid 0`) ||
		strings.Index(f.batch, `output udp dport 53 drop`) > strings.Index(f.batch, `meta skuid 0`) {
		t.Fatal("DNS denial must precede every peer exception")
	}
}

func TestLinuxShoesGuardReplacesAndRecovers(t *testing.T) {
	f := &fakeLinuxShoesNFT{otherTable: true}
	g := f.guard()
	old := netip.MustParseAddr("192.0.2.10")
	newPeer := netip.MustParseAddr("192.0.2.11")
	if err := g.Arm("FetuVPN", []netip.Addr{old}); err != nil {
		t.Fatal(err)
	}
	oldBatch := f.batch
	oldHandle := f.handle
	// Restart service while the firewall remains installed in the OS.
	g = f.guard()
	if !g.IsArmed() {
		t.Fatal("restart did not discover persistent guard")
	}
	f.failApply = true
	if err := g.Arm("FetuVPN", []netip.Addr{newPeer}); !errors.Is(err, errLinuxShoesGuardApply) || f.batch != oldBatch || !g.IsArmed() {
		t.Fatal("failed update must retain old policy")
	}
	if err := g.Disarm(); !errors.Is(err, errLinuxShoesGuardApply) || !g.IsArmed() {
		t.Fatal("failed disarm must retain protection")
	}
	f.failApply = false
	if err := g.Arm("FetuVPN", []netip.Addr{newPeer}); err != nil {
		t.Fatal(err)
	}
	if !strings.HasPrefix(f.batch, fmt.Sprintf("delete table inet handle %d\ncreate table", oldHandle)) || strings.Contains(f.batch, old.String()) || !strings.Contains(f.batch, newPeer.String()) {
		t.Fatal("new transaction must replace the old peers by exact handle")
	}
	if err := g.Disarm(); err != nil || g.IsArmed() || !f.otherTable {
		t.Fatal("disarm did not remove only the Fetu table")
	}
	count := f.applyCount
	if err := g.Disarm(); err != nil || f.applyCount != count {
		t.Fatal("repeated disarm must be an idempotent no-op")
	}
}

func TestLinuxShoesGuardRefusesForeignAndUnknownTables(t *testing.T) {
	for _, tc := range []struct {
		name string
		fake fakeLinuxShoesNFT
		want error
	}{
		{"same name no marker", fakeLinuxShoesNFT{handle: 17, owner: linuxShoesOwner}, errLinuxShoesGuardForeign},
		{"foreign comment", fakeLinuxShoesNFT{handle: 17, owner: "another owner", marker: true}, errLinuxShoesGuardForeign},
		{"inspect error", fakeLinuxShoesNFT{failInspect: true}, errLinuxShoesGuardInspect},
		{"invalid JSON", fakeLinuxShoesNFT{malformed: true}, errLinuxShoesGuardInspect},
	} {
		t.Run(tc.name, func(t *testing.T) {
			g := tc.fake.guard()
			if err := g.Arm("FetuVPN", nil); !errors.Is(err, tc.want) {
				t.Errorf("Arm got %v, want %v", err, tc.want)
			}
			if err := g.Disarm(); !errors.Is(err, tc.want) {
				t.Errorf("Disarm got %v, want %v", err, tc.want)
			}
			if g.IsArmed() || tc.fake.applyCount != 0 {
				t.Fatal("unverified table must not be mutated or reported armed")
			}
		})
	}
}

func TestLinuxShoesGuardReconcilesAfterAmbiguousCommit(t *testing.T) {
	f := &fakeLinuxShoesNFT{commitError: true}
	g := f.guard()
	if err := g.Arm("FetuVPN", nil); !errors.Is(err, errLinuxShoesGuardApply) || !g.IsArmed() {
		t.Fatal("uncertain command result must preserve and discover actual state")
	}
	if strings.Contains(f.batch, "meta skuid 0") {
		t.Fatal("empty peers must not give root a physical network exception")
	}
	f.commitError = false
	f.dormant = true
	if g.IsArmed() {
		t.Fatal("dormant table must not be reported armed")
	}
	if err := g.Arm("FetuVPN", nil); err != nil || !g.IsArmed() {
		t.Fatal("explicit Arm must restore a dormant owned table")
	}
	f.handle = 0
	if g.IsArmed() {
		t.Fatal("external removal must not leave stale armed state")
	}
}

func TestLinuxShoesGuardValidatesBeforeAnyMutation(t *testing.T) {
	f := &fakeLinuxShoesNFT{handle: 7, owner: linuxShoesOwner, marker: true, active: true}
	g := f.guard()
	for _, name := range []string{"", "eth0", "FetuVPN*", "FetuVPN\" accept"} {
		if err := g.Arm(name, nil); err == nil {
			t.Errorf("accepted non-Fetu interface %q", name)
		}
	}
	for _, peer := range []netip.Addr{
		{}, netip.MustParseAddr("0.0.0.0"), netip.MustParseAddr("::"), netip.MustParseAddr("255.255.255.255"),
		netip.MustParseAddr("224.0.0.1"), netip.MustParseAddr("ff02::1"), netip.MustParseAddr("127.0.0.1"),
		netip.MustParseAddr("169.254.0.1"), netip.MustParseAddr("fe80::1%eth0"),
	} {
		if err := g.Arm("FetuVPN", []netip.Addr{peer}); err == nil {
			t.Errorf("accepted invalid peer %v", peer)
		}
	}
	if err := g.Arm("FetuVPN", make([]netip.Addr, linuxShoesMaxPeers+1)); err == nil {
		t.Fatal("accepted unbounded peer set")
	}
	if f.applyCount != 0 || !g.IsArmed() {
		t.Fatal("invalid input changed existing guard")
	}
}
