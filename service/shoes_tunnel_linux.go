//go:build linux

package main

import (
	"errors"
	"net"
	"net/netip"
	"slices"
	"strconv"
	"strings"
)

func configureShoesTunnel(name string, ipv4, ipv6 netip.Prefix, dns []netip.Addr) (cleanup func() error, err error) {
	return shoesLinuxSystemNetwork().configureTunnel(name, ipv4, ipv6, dns)
}

func (n shoesLinuxNetwork) configureTunnel(name string, ipv4, ipv6 netip.Prefix, dns []netip.Addr) (func() error, error) {
	if !shoesLinuxLinkName.MatchString(name) || name == "lo" || !ipv4.IsValid() || !ipv4.Addr().Is4() || !ipv4.Addr().IsGlobalUnicast() ||
		(ipv6 != (netip.Prefix{}) && (!ipv6.IsValid() || !ipv6.Addr().Is6() || ipv6.Addr().Is4In6() || !ipv6.Addr().IsGlobalUnicast())) {
		return nil, errShoesLinuxTunnel
	}
	dnsServers := make([]string, 0, len(dns))
	for _, addr := range dns {
		if !addr.IsGlobalUnicast() || addr.Is4In6() || addr.Zone() != "" || addr == ipv4.Addr() || addr == ipv6.Addr() {
			return nil, errShoesLinuxDNS
		}
		dnsServers = append(dnsServers, addr.String())
	}
	if len(dnsServers) == 0 || !n.usesStub() {
		return nil, errShoesLinuxDNS
	}
	link, err := n.tunnelLink(name)
	if err != nil {
		return nil, err
	}
	device, dnsLink := shoesLinuxLinkArgs(link.Index)
	oldDomains, err := n.dnsValues("domain", name, true)
	if err != nil {
		return nil, err
	}
	oldServers, err := n.dnsValues("dns", name, false)
	if err != nil {
		return nil, err
	}

	changes := &shoesLinuxChanges{}
	if link.Flags&net.FlagUp == 0 || link.MTU != shoesTunnelMTU {
		previousState := "down"
		if link.Flags&net.FlagUp != 0 {
			previousState = "up"
		}
		changes.add(n.linkCleanup(link.Index, func() error {
			_, err := n.ip("link", "set", "dev", device, "mtu", strconv.Itoa(link.MTU), previousState)
			return err
		}))
		if _, err := n.ip("link", "set", "dev", device, "mtu", strconv.Itoa(shoesTunnelMTU), "up"); err != nil {
			return shoesLinuxFail(changes.cleanup, errShoesLinuxTunnel)
		}
	}
	for _, prefix := range []netip.Prefix{ipv4, ipv6} {
		if !prefix.IsValid() {
			continue
		}
		args := []string{prefix.String(), "dev", device}
		addArgs := append(append([]string{shoesLinuxFamily(prefix.Addr()), "address", "add"}, args...), "noprefixroute")
		undo := n.linkCleanup(link.Index, func() error {
			_, err := n.ip(append([]string{shoesLinuxFamily(prefix.Addr()), "address", "del"}, args...)...)
			return err
		})
		_, err := n.ip(addArgs...)
		if err == nil || errors.Is(err, errShoesLinuxTimeout) {
			changes.add(undo)
		}
		if err != nil {
			return shoesLinuxFail(changes.cleanup, errShoesLinuxTunnel)
		}
	}
	// Even when Fetu omits the IPv6 address, route IPv6 packets into the TUN so
	// the bridge can drop them and they cannot follow the physical default route.
	for _, prefix := range []string{"0.0.0.0/1", "128.0.0.0/1", "::/1", "8000::/1"} {
		cleanup, err := n.addRoute(shoesLinuxRoutePlan{prefix: netip.MustParsePrefix(prefix),
			hop: shoesLinuxNextHop{Dev: name}, table: shoesLinuxMainTable, device: device})
		changes.add(n.linkCleanup(link.Index, cleanup))
		if err != nil {
			return shoesLinuxFail(changes.cleanup, errShoesLinuxTunnel)
		}
	}
	for _, addr := range dns {
		route, err := n.routeTo(addr)
		if err != nil || route.Dev != name || route.Gateway != "" {
			return shoesLinuxFail(changes.cleanup, errShoesLinuxDNS)
		}
	}
	for _, setting := range []struct {
		key            string
		previous, next []string
	}{{"dns", oldServers, dnsServers}, {"domain", oldDomains, []string{"~."}}} {
		changes.add(n.linkCleanup(link.Index, func() error { return n.setDNS(setting.key, dnsLink, setting.previous) }))
		if err := n.setDNS(setting.key, dnsLink, setting.next); err != nil {
			return shoesLinuxFail(changes.cleanup, err)
		}
	}
	if current, err := n.dnsValues("domain", name, true); err != nil || !slices.Equal(current, []string{"~."}) {
		return shoesLinuxFail(changes.cleanup, errShoesLinuxDNS)
	}
	if current, err := n.dnsValues("dns", name, false); err != nil || !slices.Equal(current, dnsServers) {
		return shoesLinuxFail(changes.cleanup, errShoesLinuxDNS)
	}
	if present, err := n.linkPresent(link.Index); !present || err != nil {
		return shoesLinuxFail(changes.cleanup, errShoesLinuxTunnel)
	}
	return changes.cleanup, nil
}

func shoesLinuxLinkArgs(index int) (ipDevice, dnsLink string) {
	// iproute2 accepts ifN as the fallback spelling of an unnamed ifindex.
	// resolvectl accepts the index directly.
	id := strconv.Itoa(index)
	return "if" + id, id
}

func (n shoesLinuxNetwork) tunnelLink(name string) (net.Interface, error) {
	links, err := n.interfaces()
	if err == nil {
		for _, link := range links {
			if link.Name == name && link.Index > 0 && link.MTU > 0 && !shoesLinuxIndexNameUsed(links, link.Index) {
				return link, nil
			}
		}
	}
	return net.Interface{}, errShoesLinuxTunnel
}

func shoesLinuxIndexNameUsed(links []net.Interface, index int) bool {
	device, _ := shoesLinuxLinkArgs(index)
	return slices.ContainsFunc(links, func(link net.Interface) bool {
		return link.Index != index && link.Name == device
	})
}

func (n shoesLinuxNetwork) linkPresent(index int) (bool, error) {
	links, err := n.interfaces()
	if err != nil {
		return false, errShoesLinuxCleanup
	}
	present := slices.ContainsFunc(links, func(link net.Interface) bool { return link.Index == index })
	if present && shoesLinuxIndexNameUsed(links, index) {
		return false, errShoesLinuxCleanup
	}
	return present, nil
}

func (n shoesLinuxNetwork) linkCleanup(index int, undo func() error) func() error {
	if undo == nil {
		return nil
	}
	return func() error {
		present, err := n.linkPresent(index)
		if !present || err != nil {
			return err
		}
		if undo() == nil {
			return nil
		}
		// The kernel deletes the interface's addresses and routes when it
		// disappears, and systemd-resolved drops that index's DNS settings.
		if present, err := n.linkPresent(index); err == nil && !present {
			return nil
		}
		return errShoesLinuxCleanup
	}
}

func shoesLinuxStubConfig(config string) bool {
	found := false
	for _, line := range strings.Split(config, "\n") {
		fields := strings.Fields(strings.SplitN(line, "#", 2)[0])
		if len(fields) == 0 || fields[0] != "nameserver" {
			continue
		}
		if len(fields) != 2 || fields[1] != "127.0.0.53" {
			return false
		}
		found = true
	}
	return found
}

func (n shoesLinuxNetwork) dnsValues(key, name string, exclusive bool) ([]string, error) {
	args := []string{key}
	if !exclusive {
		args = append(args, name)
	}
	data, err := n.resolve(args...)
	if err != nil {
		return nil, errShoesLinuxDNS
	}
	var values []string
	found, own := false, false
	for _, line := range strings.Split(strings.TrimSpace(string(data)), "\n") {
		if header := shoesLinuxDNSHeader.FindStringSubmatch(line); header != nil {
			own = header[1] == name
			found = found || own
			line = line[len(header[0]):]
		} else if line == "" || line[0] != ' ' {
			return nil, errShoesLinuxDNS
		}
		fields := strings.Fields(line)
		if own {
			values = append(values, fields...)
		} else if len(fields) != 0 {
			// A second route-only root can parallelize queries. Any more
			// specific domain can bypass the TUN's root routing domain.
			return nil, errShoesLinuxDNS
		}
	}
	if !found {
		return nil, errShoesLinuxDNS
	}
	return values, nil
}

func (n shoesLinuxNetwork) setDNS(key, name string, values []string) error {
	if len(values) == 0 {
		values = []string{""}
	}
	if _, err := n.resolve(append([]string{key, name}, values...)...); err != nil {
		return errShoesLinuxDNS
	}
	return nil
}
