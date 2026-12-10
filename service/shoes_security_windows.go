//go:build windows

package main

import (
	"encoding/hex"
	"errors"
	"os"
	"path/filepath"
)

func verifyShoesPlatformFile(singBoxPath, shoesPath string, expected []byte) error {
	if err := verifyServiceLocation(singBoxPath); err != nil {
		return errUntrustedCore
	}
	if err := verifyWindowsPath(filepath.Dir(shoesPath), true, false); err != nil {
		if errors.Is(err, os.ErrNotExist) {
			return errNoCore
		}
		return errUntrustedCore
	}
	return verifyWindowsCoreFile(shoesPath, hex.EncodeToString(expected))
}
