//go:build linux

package main

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"io"
	"net"
	"net/netip"
	"os"
	"os/exec"
	"regexp"
	"slices"
	"strconv"
	"strings"
	"sync"
	"time"
)

const (
	shoesLinuxCommandTimeout = 4 * time.Second
	shoesLinuxOutputLimit    = 1 << 20
	shoesLinuxMainTable      = "254"
	// The protocol tag and exact route attributes constrain cleanup to our entries.
	shoesLinuxRouteProtocol = "243"
)

var (
	errShoesLinuxRoute   = errors.New("shoes Linux route unavailable")
	errShoesLinuxTunnel  = errors.New("shoes Linux tunnel configuration failed")
	errShoesLinuxDNS     = errors.New("shoes requires exclusive per-link DNS on Linux")
	errShoesLinuxCleanup = errors.New("shoes Linux network cleanup failed")
	errShoesLinuxTool    = errors.New("shoes Linux network command failed")
	errShoesLinuxTimeout = errors.New("shoes Linux network command timed out")
	shoesLinuxLinkName   = regexp.MustCompile(`^[A-Za-z0-9_][A-Za-z0-9_.-]{0,14}$`)
	shoesLinuxDNSHeader  = regexp.MustCompile(`^(?:Global|Link [0-9]+ \(([^)]*)\)):`)
)

type shoesLinuxCommand func(...string) ([]byte, error)

type shoesLinuxNetwork struct {
	ip, resolve shoesLinuxCommand
	usesStub    func() bool
	interfaces  func() ([]net.Interface, error)
}

func shoesLinuxSystemNetwork() shoesLinuxNetwork {
	return shoesLinuxNetwork{
		ip: func(args ...string) ([]byte, error) {
			return runShoesLinuxTool([]string{"/usr/sbin/ip", "/usr/bin/ip", "/sbin/ip", "/bin/ip"}, args)
		},
		resolve: func(args ...string) ([]byte, error) {
			return runShoesLinuxTool([]string{"/usr/bin/resolvectl", "/bin/resolvectl"},
				append([]string{"--no-pager", "--no-ask-password", "--"}, args...))
		},
		interfaces: net.Interfaces,
		usesStub: func() bool {
			file, err := os.Open("/etc/resolv.conf")
			if err != nil {
				return false
			}
			defer file.Close()
			data, err := io.ReadAll(io.LimitReader(file, shoesLinuxOutputLimit+1))
			if err != nil || len(data) > shoesLinuxOutputLimit || !shoesLinuxStubConfig(string(data)) {
				return false
			}
			stub, err := net.DialTimeout("tcp4", "127.0.0.53:53", shoesLinuxCommandTimeout)
			if err != nil {
				return false
			}
			_ = stub.Close()
			return true
		},
	}
}

func runShoesLinuxTool(paths, args []string) ([]byte, error) {
	for _, path := range paths {
		ctx, cancel := context.WithTimeout(context.Background(), shoesLinuxCommandTimeout)
		cmd := exec.CommandContext(ctx, path, args...)
		cmd.Env = []string{"LC_ALL=C", "SYSTEMD_COLORS=0", "COLUMNS=4096"}
		var out shoesLinuxOutput
		cmd.Stdout = &out
		err := cmd.Run()
		timedOut := ctx.Err() != nil
		cancel()
		switch {
		case err == nil:
			return out.buf.Bytes(), nil
		case timedOut:
			return nil, errShoesLinuxTimeout
		case errors.Is(err, os.ErrNotExist):
			continue
		default:
			return nil, errShoesLinuxTool
		}
	}
	return nil, errShoesLinuxTool
}

type shoesLinuxOutput struct{ buf bytes.Buffer }

func (b *shoesLinuxOutput) Write(p []byte) (int, error) {
	if len(p) > shoesLinuxOutputLimit-b.buf.Len() {
		return 0, errShoesLinuxTool
	}
	return b.buf.Write(p)
}

type shoesLinuxNextHop struct {
	Dev     string          `json:"dev"`
	Gateway string          `json:"gateway"`
	Flags   []string        `json:"flags"`
	Via     json.RawMessage `json:"via"`
}

type shoesLinuxRoute struct {
	shoesLinuxNextHop
	Dst      string              `json:"dst"`
	Type     string              `json:"type"`
	Table    string              `json:"table"`
	Metric   uint32              `json:"metric"`
	NextHops []shoesLinuxNextHop `json:"nexthops"`
}

func (p shoesLinuxNextHop) usable(peer netip.Addr) bool {
	if !shoesLinuxLinkName.MatchString(p.Dev) || len(p.Via) != 0 || slices.Contains(p.Flags, "linkdown") || slices.Contains(p.Flags, "dead") {
		return false
	}
	if p.Gateway == "" {
		return true
	}
	gateway, err := netip.ParseAddr(p.Gateway)
	return err == nil && gateway.Zone() == "" && gateway.Is4() == peer.Is4() &&
		(gateway.IsGlobalUnicast() || gateway.IsLinkLocalUnicast())
}

func (r shoesLinuxRoute) unicast() bool { return r.Type == "" || r.Type == "unicast" }

func (r shoesLinuxRoute) outputTable() (string, bool) {
	if r.Table == "" || r.Table == "main" {
		return shoesLinuxMainTable, true
	}
	id, err := strconv.ParseUint(r.Table, 10, 32)
	return r.Table, err == nil && id != 0 && id != 255
}

func shoesLinuxFamily(addr netip.Addr) string {
	if addr.Is4() {
		return "-4"
	}
	return "-6"
}

func (n shoesLinuxNetwork) routes(family string, args ...string) ([]shoesLinuxRoute, error) {
	data, err := n.ip(append([]string{"-j", "-N", family, "route"}, args...)...)
	if err != nil {
		return nil, errShoesLinuxRoute
	}
	var rows []shoesLinuxRoute
	if json.Unmarshal(data, &rows) != nil || rows == nil {
		return nil, errShoesLinuxRoute
	}
	return rows, nil
}

func (n shoesLinuxNetwork) routeTo(addr netip.Addr, options ...string) (shoesLinuxRoute, error) {
	rows, err := n.routes(shoesLinuxFamily(addr), append([]string{"get", addr.String()}, options...)...)
	if err != nil || len(rows) != 1 || !rows[0].unicast() || !rows[0].usable(addr) {
		return shoesLinuxRoute{}, errShoesLinuxRoute
	}
	return rows[0], nil
}

func shoesLinuxTunnelDevice(device, tunnel string) bool {
	return device == "lo" || strings.EqualFold(device, tunnel) || strings.EqualFold(device, "FetuVPN")
}

// prepareShoesUplink does a read-only lookup before the active tunnel changes.
func prepareShoesUplink(peer netip.Addr, tunnelName string) (install func() (cleanup func() error, err error), err error) {
	return shoesLinuxSystemNetwork().prepareUplink(peer, tunnelName)
}

func (n shoesLinuxNetwork) prepareUplink(peer netip.Addr, tunnelName string) (func() (func() error, error), error) {
	peer = peer.Unmap()
	if peer.Zone() != "" || !peer.IsGlobalUnicast() || !shoesLinuxLinkName.MatchString(tunnelName) {
		return nil, errShoesLinuxRoute
	}
	selected, err := n.routeTo(peer)
	if err != nil {
		return nil, err
	}
	if shoesLinuxTunnelDevice(selected.Dev, tunnelName) {
		selected, err = n.physicalRouteBehindTunnel(peer, tunnelName)
		if err != nil {
			return nil, err
		}
	}
	table, ok := selected.outputTable()
	if !ok {
		return nil, errShoesLinuxRoute
	}
	pin := shoesLinuxRoutePlan{prefix: netip.PrefixFrom(peer, peer.BitLen()), hop: selected.shoesLinuxNextHop, table: table}
	return func() (func() error, error) {
		cleanup, err := n.addRoute(pin)
		changes := &shoesLinuxChanges{}
		changes.add(cleanup)
		if err == nil {
			live, lookupErr := n.routeTo(peer)
			if table, ok := live.outputTable(); lookupErr == nil && ok && table == pin.table && pin.matches(live) {
				return changes.cleanup, nil
			}
		}
		return shoesLinuxFail(changes.cleanup, errShoesLinuxRoute)
	}, nil
}

// Ignore the active Fetu route, then ask the kernel to resolve the best eligible
// main-table path on its actual device. Never assume that the peer uses default.
func (n shoesLinuxNetwork) physicalRouteBehindTunnel(peer netip.Addr, tunnel string) (shoesLinuxRoute, error) {
	rows, err := n.routes(shoesLinuxFamily(peer), "show", "table", shoesLinuxMainTable, "match", netip.PrefixFrom(peer, peer.BitLen()).String())
	if err != nil {
		return shoesLinuxRoute{}, err
	}
	bestBits := -1
	var bestMetric uint32
	var best shoesLinuxRoute
	var ambiguous bool
	for _, row := range rows {
		bits := shoesLinuxCoveringBits(row.Dst, peer)
		if !row.unicast() || bits < 0 || bits < bestBits || (bits == bestBits && row.Metric > bestMetric) {
			continue
		}
		hops := row.NextHops
		if len(hops) == 0 {
			hops = []shoesLinuxNextHop{row.shoesLinuxNextHop}
		}
		for _, hop := range hops {
			if !hop.usable(peer) || shoesLinuxTunnelDevice(hop.Dev, tunnel) {
				continue
			}
			live, lookupErr := n.routeTo(peer, "oif", hop.Dev)
			if table, ok := live.outputTable(); lookupErr != nil || !ok || table != shoesLinuxMainTable || live.Dev != hop.Dev || live.Gateway != hop.Gateway {
				continue
			}
			if bits > bestBits || row.Metric < bestMetric {
				best, bestBits, bestMetric, ambiguous = live, bits, row.Metric, false
				best.Flags = hop.Flags
			} else if best.Dev != live.Dev || best.Gateway != live.Gateway {
				ambiguous = true
			}
		}
	}
	if bestBits < 0 || ambiguous {
		return shoesLinuxRoute{}, errShoesLinuxRoute
	}
	return best, nil
}

func shoesLinuxCoveringBits(destination string, addr netip.Addr) int {
	if destination == "default" {
		return 0
	}
	if prefix, err := netip.ParsePrefix(destination); err == nil && prefix.Contains(addr) {
		return prefix.Bits()
	}
	if host, err := netip.ParseAddr(destination); err == nil && host == addr {
		return addr.BitLen()
	}
	return -1
}

type shoesLinuxRoutePlan struct {
	prefix netip.Prefix
	hop    shoesLinuxNextHop
	table  string
	device string // optional ifindex alias for ip; hop.Dev stays the real name for lookups
}

func (plan shoesLinuxRoutePlan) ipDevice() string {
	if plan.device != "" {
		return plan.device
	}
	return plan.hop.Dev
}

func (plan shoesLinuxRoutePlan) matches(route shoesLinuxRoute) bool {
	return route.unicast() && route.usable(plan.prefix.Addr()) && len(route.NextHops) == 0 &&
		route.Dev == plan.hop.Dev && route.Gateway == plan.hop.Gateway
}

func (plan shoesLinuxRoutePlan) args(action string) []string {
	args := []string{shoesLinuxFamily(plan.prefix.Addr()), "route", action, plan.prefix.String(), "table", plan.table,
		"dev", plan.ipDevice(), "proto", shoesLinuxRouteProtocol}
	if plan.hop.Gateway != "" {
		args = append(args, "via", plan.hop.Gateway)
		if slices.Contains(plan.hop.Flags, "onlink") {
			args = append(args, "onlink")
		}
	}
	return args
}

func (n shoesLinuxNetwork) addRoute(plan shoesLinuxRoutePlan) (func() error, error) {
	family := shoesLinuxFamily(plan.prefix.Addr())
	query := []string{"show", "table", plan.table, "exact", plan.prefix.String()}
	rows, err := n.routes(family, query...)
	if err != nil {
		return nil, err
	}
	if len(rows) > 0 {
		if slices.ContainsFunc(rows, plan.matches) {
			return nil, nil
		}
		return nil, errShoesLinuxRoute
	}
	cleanup := func() error {
		if _, err := n.ip(plan.args("del")...); err == nil {
			return nil
		}
		owned, err := n.routes(family, append(query, "proto", shoesLinuxRouteProtocol, "dev", plan.ipDevice())...)
		if err == nil && !slices.ContainsFunc(owned, plan.matches) {
			return nil
		}
		return errShoesLinuxCleanup
	}
	_, err = n.ip(plan.args("add")...)
	if errors.Is(err, errShoesLinuxTimeout) {
		return cleanup, errShoesLinuxRoute
	}
	if err != nil {
		return nil, errShoesLinuxRoute
	}
	return cleanup, nil
}

// configureShoesTunnel owns the addresses, capture routes and per-link DNS of
// the newly opened adapter. Its caller holds the firewall while this runs.
func shoesLinuxFail(cleanup func() error, cause error) (func() error, error) {
	if cleanup != nil && cleanup() != nil {
		return cleanup, errors.Join(cause, errShoesLinuxCleanup)
	}
	return nil, cause
}

type shoesLinuxChanges struct {
	mu   sync.Mutex
	undo []func() error
}

func (c *shoesLinuxChanges) add(cleanup func() error) {
	if cleanup != nil {
		c.undo = append(c.undo, cleanup)
	}
}

func (c *shoesLinuxChanges) cleanup() error {
	c.mu.Lock()
	defer c.mu.Unlock()
	var result error
	for i := len(c.undo) - 1; i >= 0; i-- {
		if c.undo[i] == nil {
			continue
		}
		if c.undo[i]() != nil {
			result = errShoesLinuxCleanup
		} else {
			c.undo[i] = nil
		}
	}
	return result
}
