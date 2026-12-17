//go:build !windows && !linux && !darwin

package main

type noopKillSwitch struct{}

func newPlatformKillSwitch() killSwitchManager { return &noopKillSwitch{} }

func resetPlatformKillSwitch() error { return nil }

func (k *noopKillSwitch) Supported() bool                { return false }
func (k *noopKillSwitch) Arm(string, string, bool) error { return errKillSwitchUnsupported }
func (k *noopKillSwitch) RefreshTun(string) error        { return nil }
func (k *noopKillSwitch) Disarm() error                  { return nil }
func (k *noopKillSwitch) IsArmed() bool                  { return false }
