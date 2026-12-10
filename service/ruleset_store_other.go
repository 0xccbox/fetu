//go:build !windows

package main

import (
	"os"
	"path/filepath"
	"syscall"
)

// openRuleSetSource открывает источник `.srs`, отклоняя symlink (O_NOFOLLOW)
// и нестандартные файлы — fstat по дескриптору, без гонки Lstat→Open.
func openRuleSetSource(path string) (*os.File, error) {
	file, err := os.OpenFile(path, os.O_RDONLY|syscall.O_NOFOLLOW|syscall.O_NONBLOCK, 0)
	if err != nil {
		return nil, err
	}
	info, err := file.Stat()
	if err != nil || !info.Mode().IsRegular() {
		_ = file.Close()
		return nil, os.ErrInvalid
	}
	return file, nil
}

// ensureRuleSetStoreDir keeps the rulesets under a service-owned parent.
func ensureRuleSetStoreDir(dir string) error {
	if err := verifyRuleSetDirectory(filepath.Dir(dir), 0o022); err != nil {
		return err
	}
	if err := os.Mkdir(dir, 0o700); err != nil && !os.IsExist(err) {
		return err
	}
	return verifyRuleSetDirectory(dir, 0o077)
}

func verifyRuleSetDirectory(dir string, forbidden os.FileMode) error {
	info, err := os.Lstat(dir)
	if err != nil {
		return err
	}
	if !info.IsDir() || info.Mode().Perm()&forbidden != 0 || int(info.Sys().(*syscall.Stat_t).Uid) != os.Geteuid() {
		return os.ErrPermission
	}
	return nil
}
