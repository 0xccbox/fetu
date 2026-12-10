//go:build linux

package main

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"net/netip"
	"os"
	"os/exec"
	"path/filepath"
	"sort"
	"strings"
	"sync"
	"syscall"
	"time"
)

const (
	linuxShoesNFTPath  = "/usr/sbin/nft"
	linuxShoesTable    = "fetu_shoes_guard"
	linuxShoesOwner    = "Fetu shoes guard v1"
	linuxShoesTun      = "FetuVPN"
	linuxShoesTimeout  = 10 * time.Second
	linuxShoesMaxPeers = 256
)

var (
	errLinuxShoesGuardInspect = errors.New("shoes_guard_inspect_failed")
	errLinuxShoesGuardForeign = errors.New("shoes_guard_table_not_owned")
	errLinuxShoesGuardApply   = errors.New("shoes_guard_update_failed")
	errLinuxShoesGuardNFT     = errors.New("shoes_guard_nft_unavailable_or_untrusted")
)

// linuxShoesGuard owns a persistent inet table in the service's network namespace.
// It deliberately has no worker-lifecycle cleanup: only an explicit Disarm removes
// protection. Call Arm successfully before starting or changing the worker or routes.
// The caller must own the FetuVPN TUN and supply trusted literal first-hop IPs.
// A UID 0 socket exception cannot distinguish shoes from other root processes.
type linuxShoesGuard struct {
	mu  sync.Mutex
	run func(input string, args ...string) ([]byte, error)
}

func newLinuxShoesGuard() *linuxShoesGuard {
	return &linuxShoesGuard{run: runLinuxShoesNFT}
}

// Arm installs a fail-closed output/forward policy or atomically replaces an
// earlier policy, including after a service crash. Empty peers are valid for a
// protected idle state. A rejected transaction leaves the prior table intact.
func (g *linuxShoesGuard) Arm(tunnelName string, peers []netip.Addr) error {
	g.mu.Lock()
	defer g.mu.Unlock()
	if tunnelName != linuxShoesTun {
		return errors.New("shoes_guard_invalid_tun")
	}
	v4, v6, err := linuxShoesPeerSets(peers)
	if err != nil {
		return err
	}
	table, err := g.inspect()
	if err != nil {
		return err
	}
	batch := linuxShoesGuardBatch(table.handle, v4, v6)
	if _, err := g.run(batch, "-f", "-"); err != nil {
		// nft may have committed before a process timeout. Inspect again on the
		// next operation; do not try to undo a potentially active guard here.
		return errLinuxShoesGuardApply
	}
	return nil
}

// Disarm removes only a table with the expected ownership marker and handle.
// Repeated calls and calls after an earlier service process exited are safe.
func (g *linuxShoesGuard) Disarm() error {
	g.mu.Lock()
	defer g.mu.Unlock()
	table, err := g.inspect()
	if err != nil || table.handle == 0 {
		return err
	}
	if _, err := g.run(fmt.Sprintf("delete table inet handle %d\n", table.handle), "-f", "-"); err != nil {
		return errLinuxShoesGuardApply
	}
	return nil
}

// IsArmed queries the kernel instead of trusting an in-memory flag. False also
// means the policy could not be verified. An administrator can still remove or
// change the table, so callers must not treat this status as a durable guarantee.
func (g *linuxShoesGuard) IsArmed() bool {
	g.mu.Lock()
	defer g.mu.Unlock()
	table, err := g.inspect()
	return err == nil && table.active
}

type linuxShoesTableState struct {
	handle uint64
	active bool
}

type linuxShoesNFTTable struct {
	Family  string          `json:"family"`
	Name    string          `json:"name"`
	Handle  uint64          `json:"handle"`
	Comment string          `json:"comment"`
	Flags   json.RawMessage `json:"flags"`
}

type linuxShoesNFTChain struct {
	Family string `json:"family"`
	Table  string `json:"table"`
	Name   string `json:"name"`
	Type   string `json:"type"`
	Hook   string `json:"hook"`
	Policy string `json:"policy"`
}

type linuxShoesNFTEntry struct {
	Table *linuxShoesNFTTable `json:"table"`
	Chain *linuxShoesNFTChain `json:"chain"`
	Rule  *struct {
		Family  string `json:"family"`
		Table   string `json:"table"`
		Chain   string `json:"chain"`
		Comment string `json:"comment"`
	} `json:"rule"`
}

func (g *linuxShoesGuard) list(args ...string) ([]linuxShoesNFTEntry, error) {
	output, err := g.run("", append([]string{"-j", "-a", "-n", "list"}, args...)...)
	if err != nil {
		return nil, errLinuxShoesGuardInspect
	}
	var response struct {
		NFTables []linuxShoesNFTEntry `json:"nftables"`
	}
	if err := json.Unmarshal(output, &response); err != nil || response.NFTables == nil {
		return nil, errLinuxShoesGuardInspect
	}
	return response.NFTables, nil
}

func (g *linuxShoesGuard) inspect() (linuxShoesTableState, error) {
	entries, err := g.list("tables", "inet")
	if err != nil {
		return linuxShoesTableState{}, err
	}
	var handle uint64
	for _, entry := range entries {
		if table := entry.Table; table != nil && table.Family == "inet" && table.Name == linuxShoesTable {
			if handle != 0 || table.Handle == 0 {
				return linuxShoesTableState{}, errLinuxShoesGuardInspect
			}
			handle = table.Handle
		}
	}
	if handle == 0 {
		return linuxShoesTableState{}, nil
	}
	// Listing table names alone does not reliably return userdata/comments on
	// every nft release. The full table must have our explicit marker.
	entries, err = g.list("table", "inet", linuxShoesTable)
	if err != nil {
		return linuxShoesTableState{}, err
	}
	var owned, marker, output, forward, dormant bool
	for _, entry := range entries {
		if t := entry.Table; t != nil && t.Family == "inet" && t.Name == linuxShoesTable && t.Handle == handle {
			if t.Comment != "" && t.Comment != linuxShoesOwner {
				return linuxShoesTableState{}, errLinuxShoesGuardForeign
			}
			owned = true
			dormant = strings.Contains(string(t.Flags), `"dormant"`)
		}
		if r := entry.Rule; r != nil && r.Family == "inet" && r.Table == linuxShoesTable && r.Chain == "output" && r.Comment == linuxShoesOwner {
			marker = true
		}
		if c := entry.Chain; c != nil && c.Family == "inet" && c.Table == linuxShoesTable && c.Type == "filter" && c.Policy == "drop" {
			output = output || (c.Name == "output" && c.Hook == "output")
			forward = forward || (c.Name == "forward" && c.Hook == "forward")
		}
	}
	if !owned || !marker {
		return linuxShoesTableState{}, errLinuxShoesGuardForeign
	}
	return linuxShoesTableState{handle: handle, active: output && forward && !dormant}, nil
}

func linuxShoesPeerSets(peers []netip.Addr) (v4, v6 []string, err error) {
	if len(peers) > linuxShoesMaxPeers {
		return nil, nil, errors.New("shoes_guard_too_many_peers")
	}
	seen := make(map[netip.Addr]bool, len(peers))
	for _, peer := range peers {
		if !peer.IsValid() || peer.Zone() != "" || !peer.Unmap().IsGlobalUnicast() || peer.Unmap().IsLoopback() {
			return nil, nil, errors.New("shoes_guard_invalid_peer")
		}
		peer = peer.Unmap()
		if seen[peer] {
			continue
		}
		seen[peer] = true
		if peer.Is4() {
			v4 = append(v4, peer.String())
		} else {
			v6 = append(v6, peer.String())
		}
	}
	sort.Strings(v4)
	sort.Strings(v6)
	return v4, v6, nil
}

func linuxShoesGuardBatch(handle uint64, v4, v6 []string) string {
	var batch strings.Builder
	if handle != 0 {
		// Use the inspected handle, never delete an unchecked table by name.
		fmt.Fprintf(&batch, "delete table inet handle %d\n", handle)
	}
	// Exclusive create catches a name collision even if another transaction was
	// committed after the read. All operations are one nft netlink batch.
	fmt.Fprintf(&batch, "create table inet %s { comment %q; }\n", linuxShoesTable, linuxShoesOwner)
	fmt.Fprintf(&batch, "add chain inet %s output { type filter hook output priority 100; policy drop; }\n", linuxShoesTable)
	fmt.Fprintf(&batch, "add chain inet %s forward { type filter hook forward priority 100; policy drop; }\n", linuxShoesTable)
	add := func(chain, rule string) {
		fmt.Fprintf(&batch, "add rule inet %s %s %s\n", linuxShoesTable, chain, rule)
	}
	add("output", `oifname "lo" accept`)
	// ARPHRD_NONE (65534) is Linux's layer-3 TUN device type. A physical
	// Ethernet or layer-2 TAP called FetuVPN must not gain this exception.
	add("output", `oifname "FetuVPN" meta oiftype 65534 accept`)
	add("forward", `oifname "FetuVPN" meta oiftype 65534 accept`)
	// No connection-tracking bypass: old established physical flows must stop.
	// Ordinary DNS over the physical network remains prohibited for peers too.
	add("output", `udp dport 53 drop`)
	add("output", `tcp dport 53 drop`)
	// DHCPv4 broadcast discovery/rebinding only. A unicast renewal may be
	// blocked until the client reaches rebinding; do not allow arbitrary DHCP
	// destinations or any separate DNS exception.
	add("output", `ip daddr 255.255.255.255 udp sport 68 udp dport 67 accept`)
	add("output", `ip6 saddr fe80::/10 ip6 daddr { ff02::1:2, fe80::/10 } udp sport 546 udp dport 547 accept`)
	// IPv6 router/neighbor discovery and multicast listener reports are
	// link-local control; constrain message types, hop limits and destinations.
	add("output", `ip6 saddr { ::, fe80::/10 } ip6 daddr ff02::2 ip6 hoplimit 255 icmpv6 type 133 accept`)
	add("output", `ip6 daddr { fe80::/10, ff02::1, ff02::1:ff00:0/104 } ip6 hoplimit 255 icmpv6 type { 135, 136 } accept`)
	add("output", `ip6 saddr { ::, fe80::/10 } ip6 daddr ff02::/16 ip6 hoplimit 1 icmpv6 type { 131, 132, 143 } accept`)
	if len(v4) != 0 {
		add("output", "meta skuid 0 ip daddr { "+strings.Join(v4, ", ")+" } meta l4proto { tcp, udp } accept")
	}
	if len(v6) != 0 {
		add("output", "meta skuid 0 ip6 daddr { "+strings.Join(v6, ", ")+" } meta l4proto { tcp, udp } accept")
	}
	add("output", fmt.Sprintf("drop comment %q", linuxShoesOwner))
	return batch.String()
}

func runLinuxShoesNFT(input string, args ...string) ([]byte, error) {
	// Never search PATH or inherit loader/configuration environment variables
	// when invoking an external program as root. Accept the distro binary only
	// at a root-owned, non-writable fixed path, including its parent directories.
	if err := verifyLinuxShoesNFTPath(linuxShoesNFTPath); err != nil {
		return nil, err
	}
	ctx, cancel := context.WithTimeout(context.Background(), linuxShoesTimeout)
	defer cancel()
	cmd := exec.CommandContext(ctx, linuxShoesNFTPath, args...)
	cmd.Env = []string{"PATH=/usr/sbin:/usr/bin:/sbin:/bin", "LC_ALL=C"}
	cmd.Dir = "/"
	cmd.Stdin = strings.NewReader(input)
	output, err := cmd.Output()
	if err != nil {
		// nft prints full failing rules (including peer IPs) on stderr.
		return nil, errLinuxShoesGuardNFT
	}
	return output, nil
}

func verifyLinuxShoesNFTPath(path string) error {
	for component := path; ; component = filepath.Dir(component) {
		info, err := os.Lstat(component)
		if err != nil || info.Mode().Perm()&0o022 != 0 {
			return errLinuxShoesGuardNFT
		}
		stat, ok := info.Sys().(*syscall.Stat_t)
		if !ok || stat.Uid != 0 {
			return errLinuxShoesGuardNFT
		}
		if component == path {
			if !info.Mode().IsRegular() || info.Mode().Perm()&0o111 == 0 {
				return errLinuxShoesGuardNFT
			}
		} else if !info.IsDir() {
			return errLinuxShoesGuardNFT
		}
		if component == filepath.Dir(component) {
			return nil
		}
	}
}
