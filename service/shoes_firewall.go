package main

import "net/netip"

// shoesFirewall keeps the physical network protected independently of the
// optional worker, including while the worker is being replaced.
type shoesFirewall interface {
	Available() bool
	Arm(path string, peers []netip.Addr) error
	RefreshTun() error
	Disarm() error
	IsArmed() bool
}
