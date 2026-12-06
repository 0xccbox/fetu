//go:build !windows

package main

type noopKillSwitch struct {
	armed bool
}

func newPlatformKillSwitch() killSwitchManager { return &noopKillSwitch{} }

func (k *noopKillSwitch) Arm(string, string, bool) error { k.armed = true; return nil }
func (k *noopKillSwitch) RefreshTun(string) error        { return nil }
func (k *noopKillSwitch) Disarm() error                  { k.armed = false; return nil }
func (k *noopKillSwitch) IsArmed() bool                  { return k.armed }
