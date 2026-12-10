//go:build linux

package main

import (
	"errors"
	"os"
	"path/filepath"
	"syscall"

	"golang.org/x/sys/unix"
)

func verifyShoesPlatformFile(_ string, shoesPath string, expected []byte) error {
	for dir := filepath.Dir(shoesPath); ; dir = filepath.Dir(dir) {
		info, err := os.Lstat(dir)
		if errors.Is(err, os.ErrNotExist) {
			return errNoCore
		}
		if err != nil || !info.IsDir() || !rootOnlyWrites(info) {
			return errUntrustedCore
		}
		if dir == filepath.Dir(dir) {
			break
		}
	}
	fd, err := unix.Open(shoesPath, unix.O_RDONLY|unix.O_CLOEXEC|unix.O_NOFOLLOW|unix.O_NONBLOCK, 0)
	if errors.Is(err, os.ErrNotExist) {
		return errNoCore
	}
	if err != nil {
		return errUntrustedCore
	}
	file := os.NewFile(uintptr(fd), shoesPath)
	defer file.Close()
	info, err := file.Stat()
	if err != nil || !info.Mode().IsRegular() || !rootOnlyWrites(info) || !sha256Matches(file, expected) {
		return errUntrustedCore
	}
	return nil
}

func rootOnlyWrites(info os.FileInfo) bool {
	stat, ok := info.Sys().(*syscall.Stat_t)
	return ok && stat.Uid == 0 && info.Mode().Perm()&0o022 == 0
}
