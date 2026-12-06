//go:build !windows && !linux && !darwin

package main

import "time"

type stubProber struct{}

func newPlatformProber() netProber { return stubProber{} }

func (stubProber) ProbeTCP(string, int, time.Duration) (bool, bool) {
	return false, false
}
