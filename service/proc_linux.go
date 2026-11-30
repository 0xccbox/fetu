//go:build linux

package main

import (
	"os/exec"
	"syscall"
)

// configureCmd просит ядро убить sing-box, если служба умерла.
func configureCmd(cmd *exec.Cmd) {
	cmd.SysProcAttr = &syscall.SysProcAttr{Pdeathsig: syscall.SIGKILL}
}

func afterStart(*exec.Cmd) {}
