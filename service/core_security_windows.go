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

// SHA-256 файлов из проверенного архива sing-box 1.14.4 windows-amd64.
const (
	windowsCoreSHA256   = "8f30682ee198855440d2a7fe070d5d3653793b2d01bb8c85eea88f93bbe7c8b9"
	windowsCronetSHA256 = "3217c6260fbca5f16072e0b79735742f40109a63bb0ff88fd6b96dd6b54a2928"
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
