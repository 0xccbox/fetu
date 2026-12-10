//go:build linux

package main

import "net/netip"

func clearShoesProtection() error {
	return newLinuxShoesGuard().Disarm()
}

type linuxShoesFirewall struct{ *linuxShoesGuard }

func newShoesFirewall(killSwitchManager) shoesFirewall {
	return linuxShoesFirewall{newLinuxShoesGuard()}
}

func (f linuxShoesFirewall) Available() bool {
	return verifyLinuxShoesNFTPath(linuxShoesNFTPath) == nil
}
func (f linuxShoesFirewall) Arm(_ string, peers []netip.Addr) error {
	return f.linuxShoesGuard.Arm(defaultTunAlias, peers)
}
func (f linuxShoesFirewall) RefreshTun() error { return nil }
