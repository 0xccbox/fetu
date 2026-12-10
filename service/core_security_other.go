//go:build !windows

package main

func verifyServiceLocation(string) error { return nil }

func verifyCoreFiles(path string) error {
	if !fileExists(path) {
		return errNoCore
	}
	return nil
}
