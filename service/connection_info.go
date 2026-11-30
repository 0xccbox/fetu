package main

import (
	"crypto/rand"
	"encoding/base64"
	"encoding/json"
	"fmt"
	"os"
	"path/filepath"
)

// connectionInfo — то, что клиент читает из service.json.
type connectionInfo struct {
	Port    int    `json:"port"`
	Token   string `json:"token"`
	Version string `json:"version"`
}

// installInfo — кто установил службу (получает право читать service.json).
type installInfo struct {
	User string `json:"user"`
}

// newToken возвращает случайный токен доступа.
func newToken() (string, error) {
	buf := make([]byte, 32)
	if _, err := rand.Read(buf); err != nil {
		return "", fmt.Errorf("token: %w", err)
	}
	return base64.RawURLEncoding.EncodeToString(buf), nil
}

// writeConnectionInfo записывает service.json так, чтобы файл не был
// доступен другим пользователям ни на один момент.
func writeConnectionInfo(dir string, info connectionInfo, user string) error {
	if err := os.MkdirAll(dir, 0o755); err != nil {
		return fmt.Errorf("mkdir: %w", err)
	}
	path := filepath.Join(dir, "service.json")
	_ = os.Remove(path)

	file, err := os.OpenFile(path, os.O_CREATE|os.O_EXCL|os.O_WRONLY, 0o600)
	if err != nil {
		return fmt.Errorf("create service.json: %w", err)
	}
	defer file.Close()

	// Сначала права, потом содержимое.
	if err := restrictToUser(path, user); err != nil {
		return err
	}
	data, err := json.Marshal(info)
	if err != nil {
		return fmt.Errorf("marshal: %w", err)
	}
	if _, err := file.Write(data); err != nil {
		return fmt.Errorf("write service.json: %w", err)
	}
	return nil
}

func readInstallUser(dir string) string {
	data, err := os.ReadFile(filepath.Join(dir, "install.json"))
	if err != nil {
		return ""
	}
	var info installInfo
	if json.Unmarshal(data, &info) != nil {
		return ""
	}
	return info.User
}

func writeInstallUser(dir, user string) error {
	if err := os.MkdirAll(dir, 0o755); err != nil {
		return fmt.Errorf("mkdir: %w", err)
	}
	data, err := json.Marshal(installInfo{User: user})
	if err != nil {
		return fmt.Errorf("marshal: %w", err)
	}
	return os.WriteFile(filepath.Join(dir, "install.json"), data, 0o644)
}
