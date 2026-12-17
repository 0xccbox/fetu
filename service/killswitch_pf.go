package main

import (
	"fmt"
	"os/exec"
	"strings"
	"sync"
)

// pfKillSwitch управляет Kill Switch на macOS через отдельный якорь pf.
// Основной ruleset должен ссылаться на anchor "com.fetu.killswitch"
// (это добавляет установщик службы); без ссылки правила якоря не действуют,
// поэтому Arm проверяет её и честно возвращает ошибку.
type pfKillSwitch struct {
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

func newPfKillSwitch() *pfKillSwitch {
	return &pfKillSwitch{execFn: runSystemCommand, lookPath: exec.LookPath}
}

func (k *pfKillSwitch) bin() string {
	k.pathOnce.Do(func() {
		fallbacks := k.fallbacks
		if fallbacks == nil {
			fallbacks = []string{
				"/sbin/pfctl", "/usr/sbin/pfctl",
			}
		}
		k.path = resolveSystemTool("pfctl", fallbacks, k.lookPath)
	})
	return k.path
}

func (k *pfKillSwitch) Supported() bool { return k.bin() != "" }

func (k *pfKillSwitch) IsArmed() bool {
	k.mu.Lock()
	defer k.mu.Unlock()
	return k.armed
}

func (k *pfKillSwitch) anchorReferenced(bin string) error {
	out, err := k.execFn(bin, []string{"-sr"}, "")
	if err != nil {
		return fmt.Errorf("pfctl -sr failed: %w (%s)", err, strings.TrimSpace(out))
	}
	needle := `anchor "` + fetuPfAnchor + `"`
	if !strings.Contains(out, needle) {
		return fmt.Errorf("pf anchor %s is not referenced by the main ruleset", fetuPfAnchor)
	}
	return nil
}

func (k *pfKillSwitch) ensureEnabled(bin string) error {
	out, err := k.execFn(bin, []string{"-s", "info"}, "")
	if err != nil {
		return fmt.Errorf("pfctl -s info failed: %w (%s)", err, strings.TrimSpace(out))
	}
	if strings.Contains(out, "Status: Enabled") {
		return nil
	}
	if out, err := k.execFn(bin, []string{"-E"}, ""); err != nil {
		return fmt.Errorf("pfctl -E failed: %w (%s)", err, strings.TrimSpace(out))
	}
	// Включаем pf и загружаем основной ruleset, чтобы ссылка на наш anchor
	// из /etc/pf.conf точно действовала.
	if out, err := k.execFn(bin, []string{"-f", "/etc/pf.conf"}, ""); err != nil {
		return fmt.Errorf("pfctl -f /etc/pf.conf failed: %w (%s)", err, strings.TrimSpace(out))
	}
	return nil
}

func (k *pfKillSwitch) loadAnchor(bin, rules string) error {
	out, err := k.execFn(bin, []string{"-a", fetuPfAnchor, "-f", "-"}, rules)
	if err != nil {
		return fmt.Errorf("pf anchor load failed: %w (%s)", err, strings.TrimSpace(out))
	}
	return nil
}

func (k *pfKillSwitch) Arm(_ string, tunAlias string, allowLAN bool) error {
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
	if err := k.ensureEnabled(bin); err != nil {
		return err
	}
	if err := k.anchorReferenced(bin); err != nil {
		return err
	}
	if err := k.loadAnchor(bin, buildPfRuleset(alias, allowLAN)); err != nil {
		return err
	}
	k.armed = true
	k.tunAlias = alias
	k.allowLAN = allowLAN
	return nil
}

func (k *pfKillSwitch) RefreshTun(tunAlias string) error {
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
	if err := k.loadAnchor(bin, buildPfRuleset(alias, k.allowLAN)); err != nil {
		return err
	}
	k.tunAlias = alias
	return nil
}

func (k *pfKillSwitch) Disarm() error {
	k.mu.Lock()
	defer k.mu.Unlock()
	bin := k.bin()
	if bin == "" {
		k.armed = false
		return nil
	}
	if err := k.loadAnchor(bin, ""); err != nil {
		return err
	}
	k.armed = false
	return nil
}

func (k *pfKillSwitch) resetStale() error {
	bin := k.bin()
	if bin == "" {
		return nil
	}
	return k.loadAnchor(bin, "")
}
