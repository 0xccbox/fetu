//go:build windows

package main

import (
	"fmt"
	"os/exec"
	"syscall"
)

// restrictToUser оставляет доступ к файлу SYSTEM, администраторам и [user] (чтение).
// Используются SID, чтобы не зависеть от языка системы.
func restrictToUser(path, user string) error {
	args := []string{
		path, "/inheritance:r", "/grant:r",
		"*S-1-5-18:F", "*S-1-5-32-544:F",
	}
	if user != "" {
		args = append(args, user+":R")
	}
	cmd := exec.Command("icacls", args...)
	cmd.SysProcAttr = &syscall.SysProcAttr{HideWindow: true}
	if err := cmd.Run(); err != nil {
		return fmt.Errorf("icacls: %w", err)
	}
	return nil
}
