//go:build !windows && !linux

package main

import "net/netip"

func newShoesFirewall(killSwitchManager) shoesFirewall { return nil }

func clearShoesProtection() error { return errKillSwitchUnsupported }

func prepareShoesUplink(netip.Addr, string) (func() (func() error, error), error) {
	return nil, errNoCore
}

func configureShoesTunnel(string, netip.Prefix, netip.Prefix, []netip.Addr) (func() error, error) {
	return nil, errNoCore
}
