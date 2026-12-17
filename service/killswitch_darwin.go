//go:build darwin

package main

// newPlatformKillSwitch возвращает менеджер Kill Switch на pf anchor.
func newPlatformKillSwitch() killSwitchManager { return newPfKillSwitch() }

// resetPlatformKillSwitch очищает устаревшие правила якоря pf после сбоя службы.
func resetPlatformKillSwitch() error { return newPfKillSwitch().resetStale() }
