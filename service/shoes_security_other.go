//go:build !linux && !windows

package main

func verifyShoesPlatformFile(string, string, []byte) error { return errNoCore }
