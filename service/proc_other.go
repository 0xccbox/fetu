//go:build !windows && !linux

package main

import "os/exec"

// На macOS нет аналога Pdeathsig; процесс завершает launchd вместе со службой.
func configureCmd(*exec.Cmd) {}

func afterStart(*exec.Cmd) {}
