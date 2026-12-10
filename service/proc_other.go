//go:build !windows && !linux

package main

import (
	"os/exec"
	"syscall"
)

// На macOS запускаем ядро в отдельной группе процессов для чистого завершения.
func configureCmd(cmd *exec.Cmd) error {
	cmd.SysProcAttr = &syscall.SysProcAttr{Setpgid: true}
	return nil
}

func killProcess(cmd *exec.Cmd) error {
	if err := syscall.Kill(-cmd.Process.Pid, syscall.SIGKILL); err != nil {
		return cmd.Process.Kill()
	}
	return nil
}
