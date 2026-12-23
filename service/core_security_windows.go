//go:build windows

package main

import (
	"crypto/sha256"
	"encoding/hex"
	"errors"
	"fmt"
	"io"
	"os"
	"path/filepath"
	"strings"

	"golang.org/x/sys/windows"
)

// SHA-256 файлов из проверенного архива Leadaxe/sing-box-lx v1.14.10-lx.60 windows-amd64.
const (
	windowsCoreSHA256   = "9b1f56877db5c05b67687180cd06b13c91e1545176fe4e4e2f1445468f1e9fcc"
	windowsCronetSHA256 = "605af9efeb8daeab3926f6c3f34e0f075edf31645e2952be2e2a5dca13a97fc2"
)

func verifyServiceLocation(corePath string) error {
	base, err := windows.KnownFolderPath(windows.FOLDERID_ProgramFilesX64, 0)
	if err != nil {
		return err
	}
	serviceDir := filepath.Join(base, windowsInstallDir)
	coreDir := filepath.Join(serviceDir, "core")
	exe, err := os.Executable()
	if err != nil {
		return err
	}
	if !strings.EqualFold(exe, filepath.Join(serviceDir, "fetu-service.exe")) ||
		!strings.EqualFold(corePath, filepath.Join(coreDir, "sing-box.exe")) {
		return errors.New("Fetu service must be installed in Program Files")
	}
	if err := verifyWindowsPath(base, true, true); err != nil {
		return err
	}
	if err := verifyWindowsPath(serviceDir, true, false); err != nil {
		return err
	}
	if err := verifyWindowsPath(exe, false, false); err != nil {
		return err
	}
	return verifyWindowsPath(coreDir, true, false)
}

func verifyCoreFiles(corePath string) error {
	if err := verifyServiceLocation(corePath); err != nil {
		return fmt.Errorf("%w: installation location", errUntrustedCore)
	}
	if err := verifyWindowsCoreFile(corePath, windowsCoreSHA256); err != nil {
		return err
	}
	return verifyWindowsCoreFile(filepath.Join(filepath.Dir(corePath), "libcronet.dll"), windowsCronetSHA256)
}

func verifyWindowsCoreFile(path, expected string) error {
	h, err := openWindowsPath(path, false, windows.GENERIC_READ)
	if errors.Is(err, os.ErrNotExist) {
		return errNoCore
	}
	if err != nil {
		return errUntrustedCore
	}
	file := os.NewFile(uintptr(h), path)
	defer file.Close()
	if err := verifyWindowsACL(h, false); err != nil {
		return errUntrustedCore
	}
	hash := sha256.New()
	if _, err := io.Copy(hash, file); err != nil || hex.EncodeToString(hash.Sum(nil)) != expected {
		return errUntrustedCore
	}
	return nil
}
