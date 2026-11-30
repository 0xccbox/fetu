//go:build !windows

package main

import (
	"fmt"
	"os"
	"os/user"
	"strconv"
)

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
