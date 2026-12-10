package main

import (
	"crypto/rand"
	"encoding/base64"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"os"
	"path/filepath"
)

const maxInstallInfoBytes = 4096

// connectionInfo — то, что клиент читает из service.json.
type connectionInfo struct {
	Port    int    `json:"port"`
	Token   string `json:"token"`
	Version string `json:"version"`
}

// installInfo хранит учётную запись (SID в Windows), которой разрешено читать service.json.
type installInfo struct {
	User string `json:"user"`
}

func newToken() (string, error) {
	buf := make([]byte, 32)
	if _, err := rand.Read(buf); err != nil {
		return "", fmt.Errorf("token: %w", err)
	}
	return base64.RawURLEncoding.EncodeToString(buf), nil
}

// writePrivateJSON публикует только закрытый и полностью записанный файл.
func writePrivateJSON(path, user string, value any) error {
	name, err := newToken()
	if err != nil {
		return err
	}
	temp := filepath.Join(filepath.Dir(path), "."+name+".tmp")
	file, err := createPrivateFile(temp, user)
	if err != nil {
		return err
	}
	defer os.Remove(temp)
	if err := json.NewEncoder(file).Encode(value); err != nil {
		_ = file.Close()
		return err
	}
	if err := file.Close(); err != nil {
		return err
	}
	return os.Rename(temp, path)
}

func writeConnectionInfo(dir string, info connectionInfo, user string) error {
	return writePrivateJSON(filepath.Join(dir, "service.json"), user, info)
}

func readInstallUser(dir string) (string, error) {
	file, err := openInstallFile(filepath.Join(dir, "install.json"))
	if err != nil {
		return "", err
	}
	defer file.Close()
	data, err := io.ReadAll(io.LimitReader(file, maxInstallInfoBytes+1))
	if err != nil {
		return "", err
	}
	var info *installInfo
	if len(data) > maxInstallInfoBytes || json.Unmarshal(data, &info) != nil || info == nil {
		return "", errors.New("invalid install metadata")
	}
	return readInstallIdentity(info.User)
}

func writeInstallUser(dir, user string) error {
	identity, err := normalizeInstallUser(user)
	if err != nil {
		return err
	}
	if err := prepareDataDir(dir, true); err != nil {
		return err
	}
	return writePrivateJSON(filepath.Join(dir, "install.json"), "", installInfo{User: identity})
}
