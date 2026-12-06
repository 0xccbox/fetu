//go:build linux

package main

import (
	"os/exec"
	"syscall"
)

// configureCmd просит ядро завершить sing-box при смерти службы и изолирует группу процессов.
func configureCmd(cmd *exec.Cmd) {
	cmd.SysProcAttr = &syscall.SysProcAttr{
		Pdeathsig: syscall.SIGKILL,
		Setpgid:   true,
	}
}

func afterStart(*exec.Cmd) {}

func killProcess(cmd *exec.Cmd) error {
	if err := syscall.Kill(-cmd.Process.Pid, syscall.SIGKILL); err != nil {
		return cmd.Process.Kill()
	}
	return nil
}
