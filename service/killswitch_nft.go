package main

import (
	"bytes"
	"fmt"
	"os"
	"os/exec"
	"strings"
	"sync"
)

// commandRunner — обёртка над запуском системных утилит (подменяется в тестах).
type commandRunner func(name string, args []string, stdin string) (string, error)

func runSystemCommand(name string, args []string, stdin string) (string, error) {
	cmd := exec.Command(name, args...)
	if stdin != "" {
		cmd.Stdin = strings.NewReader(stdin)
	}
	var out bytes.Buffer
	cmd.Stdout = &out
	cmd.Stderr = &out
	err := cmd.Run()
	return out.String(), err
}

// resolveSystemTool ищет утилиту в PATH и типичных местах SBIN.
func resolveSystemTool(name string, fallbacks []string, lookPath func(string) (string, error)) string {
	if lookPath != nil {
		if path, err := lookPath(name); err == nil && path != "" {
			return path
		}
	}
	for _, path := range fallbacks {
		if info, err := os.Stat(path); err == nil && !info.IsDir() {
			return path
		}
	}
	return ""
}

// nftKillSwitch управляет Kill Switch на Linux через nftables.
// Таблица живёт в ядре, поэтому если служба упадёт, правила продолжат
// блокировать трафик (это и есть цель Kill Switch); при следующем старте
// служба очищает устаревшую таблицу и взводит её заново по состоянию клиента.
type nftKillSwitch struct {
	mu       sync.Mutex
	armed    bool
	tunAlias string
	allowLAN bool

	execFn   commandRunner
	lookPath func(string) (string, error)
	// fallbacks переопределяются в тестах, чтобы не зависеть от наличия
	// утилиты в конкретной ОС хоста.
	fallbacks []string
	pathOnce  sync.Once
	path      string
}

func newNftKillSwitch() *nftKillSwitch {
	return &nftKillSwitch{execFn: runSystemCommand, lookPath: exec.LookPath}
}

func (k *nftKillSwitch) bin() string {
	k.pathOnce.Do(func() {
		fallbacks := k.fallbacks
		if fallbacks == nil {
			fallbacks = []string{
				"/usr/sbin/nft", "/sbin/nft", "/usr/bin/nft",
			}
		}
		k.path = resolveSystemTool("nft", fallbacks, k.lookPath)
	})
	return k.path
}

func (k *nftKillSwitch) Supported() bool { return k.bin() != "" }

func (k *nftKillSwitch) IsArmed() bool {
	k.mu.Lock()
	defer k.mu.Unlock()
	return k.armed
}

func (k *nftKillSwitch) Arm(_ string, tunAlias string, allowLAN bool) error {
	k.mu.Lock()
	defer k.mu.Unlock()
	bin := k.bin()
	if bin == "" {
		return errKillSwitchUnsupported
	}
	alias := sanitizeTunAlias(tunAlias)
	if k.armed && alias == k.tunAlias && allowLAN == k.allowLAN {
		return nil
	}
	if out, err := k.execFn(bin, []string{"-f", "-"}, buildNftRuleset(alias, allowLAN)); err != nil {
		return fmt.Errorf("nft apply failed: %w (%s)", err, strings.TrimSpace(out))
	}
	k.armed = true
	k.tunAlias = alias
	k.allowLAN = allowLAN
	return nil
}

func (k *nftKillSwitch) RefreshTun(tunAlias string) error {
	k.mu.Lock()
	defer k.mu.Unlock()
	if !k.armed {
		return nil
	}
	alias := sanitizeTunAlias(tunAlias)
	if alias == k.tunAlias {
		return nil
	}
	bin := k.bin()
	if bin == "" {
		return errKillSwitchUnsupported
	}
	if out, err := k.execFn(bin, []string{"-f", "-"}, buildNftRuleset(alias, k.allowLAN)); err != nil {
		return fmt.Errorf("nft refresh failed: %w (%s)", err, strings.TrimSpace(out))
	}
	k.tunAlias = alias
	return nil
}

func (k *nftKillSwitch) Disarm() error {
	k.mu.Lock()
	defer k.mu.Unlock()
	bin := k.bin()
	if bin == "" {
		k.armed = false
		return nil
	}
	if err := deleteNftTable(bin, k.execFn); err != nil {
		return err
	}
	k.armed = false
	return nil
}

func deleteNftTable(bin string, execFn commandRunner) error {
	out, err := execFn(bin, []string{"delete", "table", "inet", fetuNftTable}, "")
	if err == nil {
		return nil
	}
	msg := strings.ToLower(out)
	// Таблицы ещё нет — для disarm это нормально.
	if strings.Contains(msg, "no such file") || strings.Contains(msg, "does not exist") {
		return nil
	}
	return fmt.Errorf("nft delete failed: %w (%s)", err, strings.TrimSpace(out))
}

func (k *nftKillSwitch) resetStale() error {
	bin := k.bin()
	if bin == "" {
		return nil
	}
	return deleteNftTable(bin, k.execFn)
}
