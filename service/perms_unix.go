//go:build !windows

package main

import (
	"fmt"
	"os"
	"os/user"
	"strconv"
)

func windowsDataDir() (string, error) { return "", nil }

func prepareDataDir(dir string, _ bool) error { return os.MkdirAll(dir, 0o755) }

func normalizeInstallUser(user string) (string, error) { return user, nil }

func readInstallIdentity(user string) (string, error) { return user, nil }

func openInstallFile(path string) (*os.File, error) { return os.Open(path) }

func createPrivateFile(path, user string) (*os.File, error) {
	file, err := os.OpenFile(path, os.O_CREATE|os.O_EXCL|os.O_WRONLY, 0o600)
	if err != nil {
		return nil, err
	}
	if err := restrictToUser(path, user); err != nil {
		_ = file.Close()
		_ = os.Remove(path)
		return nil, err
	}
	return file, nil
}

// restrictToUser делает файл доступным только root и [name] (чтение).
func restrictToUser(path, name string) error {
	if name != "" {
		account, err := user.Lookup(name)
		if err != nil {
			return fmt.Errorf("lookup user: %w", err)
		}
		uid, err := strconv.Atoi(account.Uid)
		if err != nil {
			return fmt.Errorf("uid: %w", err)
		}
		if err := os.Chown(path, uid, -1); err != nil {
			return fmt.Errorf("chown: %w", err)
		}
	}
	if err := os.Chmod(path, 0o400); err != nil {
		return fmt.Errorf("chmod: %w", err)
	}
	return nil
}
