//go:build linux

package main

// newPlatformKillSwitch возвращает менеджер Kill Switch на nftables.
func newPlatformKillSwitch() killSwitchManager { return newNftKillSwitch() }

// resetPlatformKillSwitch очищает устаревшую таблицу nftables после сбоя службы.
func resetPlatformKillSwitch() error { return newNftKillSwitch().resetStale() }
