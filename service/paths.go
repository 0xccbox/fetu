// Package main — привилегированная служба Fetu.
//
// Служба запускает sing-box от имени системы и принимает команды
// от клиентского приложения по loopback-HTTP с токеном. Клиенту не нужны
// права администратора (docs/active/PLAN_DESKTOP_SERVICE.md).
package main

import (
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"runtime"
)

const (
	// Version — версия протокола и службы.
	Version = "1"

	// serviceName — имя службы в ОС.
	serviceName = "FetuVpnService"
)

// configDir — каталог данных службы (service.json, install.json).
func configDir() (string, error) {
	switch runtime.GOOS {
	case "windows":
		return windowsDataDir()
	case "darwin":
		return "/Library/Application Support/Fetu", nil
	default:
		return "/var/lib/fetu", nil
	}
}

// defaultCorePath — путь к sing-box рядом со службой (каталог защищён от записи пользователем).
func defaultCorePath() (string, error) {
	exe, err := os.Executable()
	if err != nil {
		return "", fmt.Errorf("executable path: %w", err)
	}
	name := "sing-box"
	if runtime.GOOS == "windows" {
		name += ".exe"
	}
	return filepath.Join(filepath.Dir(exe), "core", name), nil
}

// errNoCore — ядро не найдено.
var (
	errNoCore        = errors.New("sing-box core not found")
	errUntrustedCore = errors.New("core integrity verification failed")
)
