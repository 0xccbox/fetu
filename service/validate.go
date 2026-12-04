package main

import (
	"bytes"
	"encoding/json"
	"errors"
	"fmt"
	"path/filepath"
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
		"naive", "trojan", "vmess", "tuic", "shadowtls", "selector", "urltest",
	)

	allowedDNSServers = setOf("https", "tls", "quic", "h3", "udp", "tcp", "local")

	// Ключи, через которые sing-box читает/пишет произвольные файлы или запускает программы.
	forbiddenKeys = setOf(
		"plugin", "plugin_opts", "certificate_path", "key_path",
		"client_certificate_path", "client_key_path", "certificate_directory_path",
		"cache_file", "geoip", "geosite", "output", "ca_path",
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
	decoder := json.NewDecoder(bytes.NewReader(raw))
	var config map[string]any
	if err := decoder.Decode(&config); err != nil {
		return nil, fmt.Errorf("%w: json", errInvalidConfig)
	}

	for key := range config {
		if !allowedTopLevel[key] {
			return nil, fmt.Errorf("%w: top-level key %q", errInvalidConfig, key)
		}
	}
	if key, bad := findForbiddenKey(config); bad {
		return nil, fmt.Errorf("%w: forbidden key %q", errInvalidConfig, key)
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
			return fmt.Errorf("%w: %s type %q", errInvalidConfig, kind, typeName)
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
			return fmt.Errorf("%w: dns server type %q", errInvalidConfig, typeName)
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
			filepath.Clean(path) != path {
			return fmt.Errorf("%w: rule_set path", errInvalidConfig)
		}
	}
	return nil
}
