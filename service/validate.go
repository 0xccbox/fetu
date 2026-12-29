package main

import (
	"encoding/json"
	"errors"
	"fmt"
	"path/filepath"
	"runtime"
	"strings"
)

// maxConfigBytes — лимит размера конфигурации (защита от переполнения памяти).
const maxConfigBytes = 1 << 20

// errInvalidConfig — конфигурация не прошла проверку.
var errInvalidConfig = errors.New("invalid config")

var (
	allowedTopLevel = setOf("log", "dns", "inbounds", "outbounds", "endpoints", "route", "experimental")

	// Типы исходящих, которые использует клиент. Всё остальное отклоняется.
	allowedOutbounds = setOf(
		"direct", "hysteria2", "vless", "anytls", "shadowsocks", "http", "socks",
		"naive", "trojan", "vmess", "tuic", "shadowtls", "trusttunnel", "masque",
		"selector", "urltest",
	)

	allowedDNSServers = setOf("https", "tls", "quic", "h3", "udp", "tcp", "local")

	// Ключи, через которые sing-box читает/пишет произвольные файлы или запускает программы.
	forbiddenKeys = setOf(
		"plugin", "plugin_opts", "certificate_path", "key_path",
		"client_certificate_path", "client_key_path", "certificate_directory_path",
		"cache_file", "geoip", "geosite", "output", "ca_path", "ech_key_path", "ech_config_path", "server_certificate_path",
	)
)

func setOf(items ...string) map[string]bool {
	set := make(map[string]bool, len(items))
	for _, item := range items {
		set[item] = true
	}
	return set
}

// validateConfig проверяет конфигурацию по белому списку и возвращает её
// карту. Блок experimental в результат не попадает: его задаёт сама служба.
func validateConfig(raw []byte) (map[string]any, error) {
	if len(raw) == 0 || len(raw) > maxConfigBytes {
		return nil, fmt.Errorf("%w: size", errInvalidConfig)
	}
	var config map[string]any
	if err := json.Unmarshal(raw, &config); err != nil || config == nil {
		return nil, fmt.Errorf("%w: json", errInvalidConfig)
	}

	for key := range config {
		if !allowedTopLevel[key] {
			return nil, fmt.Errorf("%w: unsupported top-level key", errInvalidConfig)
		}
	}
	if _, bad := findForbiddenKey(config); bad {
		return nil, fmt.Errorf("%w: forbidden option", errInvalidConfig)
	}
	if err := validateInbounds(config["inbounds"]); err != nil {
		return nil, err
	}
	if err := validateTypedList(config["outbounds"], "outbound", allowedOutbounds); err != nil {
		return nil, err
	}
	if err := validateTypedList(config["endpoints"], "endpoint", setOf("wireguard")); err != nil {
		return nil, err
	}
	if err := validateDNS(config["dns"]); err != nil {
		return nil, err
	}
	if err := validateRuleSets(config["route"]); err != nil {
		return nil, err
	}

	delete(config, "experimental")
	return config, nil
}

func findForbiddenKey(value any) (string, bool) {
	switch typed := value.(type) {
	case map[string]any:
		for key, child := range typed {
			if forbiddenKeys[key] {
				return key, true
			}
			if found, bad := findForbiddenKey(child); bad {
				return found, true
			}
		}
	case []any:
		for _, child := range typed {
			if found, bad := findForbiddenKey(child); bad {
				return found, true
			}
		}
	}
	return "", false
}

func validateInbounds(value any) error {
	list, ok := value.([]any)
	if !ok || len(list) == 0 {
		return fmt.Errorf("%w: inbounds", errInvalidConfig)
	}
	for _, item := range list {
		entry, ok := item.(map[string]any)
		if !ok || entry["type"] != "tun" {
			return fmt.Errorf("%w: only tun inbound is allowed", errInvalidConfig)
		}
	}
	return nil
}

func validateTypedList(value any, kind string, allowed map[string]bool) error {
	if value == nil {
		return nil
	}
	list, ok := value.([]any)
	if !ok {
		return fmt.Errorf("%w: %s list", errInvalidConfig, kind)
	}
	for _, item := range list {
		entry, ok := item.(map[string]any)
		typeName, _ := entry["type"].(string)
		if !ok || !allowed[typeName] {
			return fmt.Errorf("%w: %s type", errInvalidConfig, kind)
		}
	}
	return nil
}

func validateDNS(value any) error {
	dns, ok := value.(map[string]any)
	if !ok {
		return nil
	}
	servers, ok := dns["servers"].([]any)
	if !ok {
		return nil
	}
	for _, item := range servers {
		entry, ok := item.(map[string]any)
		typeName, _ := entry["type"].(string)
		if !ok || !allowedDNSServers[typeName] {
			return fmt.Errorf("%w: dns server type", errInvalidConfig)
		}
	}
	return nil
}

// validateRuleSets допускает только локальные бинарные `.srs` с абсолютным путём.
func validateRuleSets(value any) error {
	route, ok := value.(map[string]any)
	if !ok {
		return nil
	}
	sets, ok := route["rule_set"].([]any)
	if !ok {
		return nil
	}
	for _, item := range sets {
		entry, ok := item.(map[string]any)
		if !ok || entry["type"] != "local" || entry["format"] != "binary" {
			return fmt.Errorf("%w: only local binary rule_set", errInvalidConfig)
		}
		path, _ := entry["path"].(string)
		if !filepath.IsAbs(path) || !strings.HasSuffix(strings.ToLower(path), ".srs") ||
			filepath.Clean(path) != path || (runtime.GOOS == "windows" && !isLocalWindowsFilePath(path)) {
			return fmt.Errorf("%w: rule_set path", errInvalidConfig)
		}
	}
	return nil
}

func isLocalWindowsFilePath(path string) bool {
	if len(path) < 3 || path[1] != ':' || (path[2] != '\\' && path[2] != '/') {
		return false
	}
	drive := path[0] | ' '
	return drive >= 'a' && drive <= 'z' && !strings.ContainsRune(path[2:], ':')
}

// prepareCoreConfig применяет политику службы до передачи конфигурации в check и run.
func prepareCoreConfig(raw []byte, killSwitch bool) (map[string]any, error) {
	config, err := validateConfig(raw)
	if err != nil {
		return nil, err
	}
	config["log"] = map[string]any{"level": coreLogLevel}
	if runtime.GOOS == "windows" {
		if err := enforceWindowsTun(config, killSwitch); err != nil {
			return nil, err
		}
	} else if runtime.GOOS == "linux" {
		enforceLinuxTun(config, linuxIPv6Disabled())
	}
	// Ядро читает только копии `.srs` из хранилища службы (S-18).
	if err := isolateRuleSets(config); err != nil {
		return nil, err
	}
	return config, nil
}

// restoreCoreConfig проверяет сохранённые копии и применяет текущий флаг
// Kill Switch при перезапуске после смены состояния службы.
func restoreCoreConfig(profile []byte, killSwitch bool) (map[string]any, error) {
	var config map[string]any
	if json.Unmarshal(profile, &config) != nil {
		return nil, errInvalidConfig
	}
	if err := validateInbounds(config["inbounds"]); err != nil {
		return nil, err
	}
	if err := verifyStoredRuleSets(ruleSetPaths(config)); err != nil {
		return nil, err
	}
	if runtime.GOOS == "windows" {
		inbound := config["inbounds"].([]any)[0].(map[string]any)
		inbound["strict_route"] = killSwitch
	}
	return config, nil
}

func enforceWindowsTun(config map[string]any, killSwitch bool) error {
	const defaultMTU = 1500
	inbounds := config["inbounds"].([]any)
	if len(inbounds) != 1 {
		return fmt.Errorf("%w: exactly one Windows tun inbound is required", errInvalidConfig)
	}
	input := inbounds[0].(map[string]any)
	mtu := float64(defaultMTU)
	if requested, ok := input["mtu"].(float64); ok && requested >= 1280 && requested <= 9000 && requested == float64(int(requested)) {
		mtu = requested
	}
	tun := map[string]any{
		"type": "tun", "interface_name": defaultTunAlias, "auto_route": true,
		"strict_route": killSwitch, "mtu": mtu,
		"address":       []string{"172.31.250.1/30", "fdfe:dcba:9877::1/126"},
		"route_address": []string{"0.0.0.0/1", "128.0.0.0/1", "::/1", "8000::/1"},
	}
	for _, key := range []string{"tag", "stack"} {
		if value, exists := input[key]; exists {
			tun[key] = value
		}
	}
	inbounds[0] = tun
	return nil
}
