package main

import (
	"os"
	"strings"
)

// linuxPrivateRouteExcludes — локальные сети, которые не должны попадать в TUN,
// если пользователь выбрал «Всё, кроме местного» (bypass local network).
// Иначе ответы локальным клиентам (SSH, файлы, принтеры) уходят в туннель
// и рвутся: обратный пакет получает другой порт/исходящий адрес.
var linuxPrivateRouteExcludes = []string{
	"10.0.0.0/8",
	"172.16.0.0/12",
	"192.168.0.0/16",
	"127.0.0.0/8",
	"169.254.0.0/16",
	"fc00::/7",
	"fe80::/10",
	"::1/128",
}

// linuxIPv6Disabled сообщает, выключен ли IPv6 в ядре Linux.
// На таких системах добавление IPv6-адреса TUN завершается EPERM и
// sing-box не может запуститься (ошибка «permission denied»).
func linuxIPv6Disabled() bool {
	for _, path := range []string{
		"/proc/sys/net/ipv6/conf/all/disable_ipv6",
		"/proc/sys/net/ipv6/conf/default/disable_ipv6",
	} {
		data, err := os.ReadFile(path)
		if err != nil {
			// Нет /proc/sys/net/ipv6 — IPv6 в системе не поддерживается.
			return true
		}
		if strings.TrimSpace(string(data)) == "1" {
			return true
		}
	}
	return false
}

// enforceLinuxTun приводит TUN-инбаунд к безопасному виду на Linux:
// убирает IPv6-адреса при выключенном IPv6, включает strict_route и
// исключает локальные подсети из маршрута TUN при обходе локальной сети.
func enforceLinuxTun(config map[string]any, ipv6Disabled bool) {
	inbounds, ok := config["inbounds"].([]any)
	if !ok || len(inbounds) == 0 {
		return
	}
	tun, ok := inbounds[0].(map[string]any)
	if !ok || tun["type"] != "tun" {
		return
	}
	// Включаем строгую маршрутизацию на Linux: ICMP и привязанные к интерфейсу
	// сокеты не должны обходить VPN. Значение приходит из Windows-адаптера клиента.
	tun["strict_route"] = true

	if ipv6Disabled {
		if list, ok := tun["address"].([]string); ok {
			tun["address"] = filterIPv4Prefixes(list)
		} else if list, ok := tun["address"].([]any); ok {
			tun["address"] = filterIPv4Any(list)
		}
		if list, ok := tun["route_address"].([]string); ok {
			tun["route_address"] = filterIPv4Prefixes(list)
		} else if list, ok := tun["route_address"].([]any); ok {
			tun["route_address"] = filterIPv4Any(list)
		}
	}

	if !tunBypassesLocalNetwork(config) {
		return
	}
	existing := tunStringList(tun["route_exclude_address"])
	merged := make([]string, 0, len(existing)+len(linuxPrivateRouteExcludes))
	seen := make(map[string]bool, len(existing)+len(linuxPrivateRouteExcludes))
	add := func(value string) {
		if value == "" || seen[value] {
			return
		}
		if ipv6Disabled && strings.Contains(value, ":") {
			return
		}
		seen[value] = true
		merged = append(merged, value)
	}
	for _, value := range existing {
		add(value)
	}
	for _, value := range linuxPrivateRouteExcludes {
		add(value)
	}
	tun["route_exclude_address"] = merged
}

// tunBypassesLocalNetwork проверяет, что маршрут явно отправляет локальные
// сети напрямую (ip_is_private → direct), а не блокирует их.
func tunBypassesLocalNetwork(config map[string]any) bool {
	route, ok := config["route"].(map[string]any)
	if !ok {
		return false
	}
	rules, ok := route["rules"].([]any)
	if !ok {
		return false
	}
	for _, item := range rules {
		rule, ok := item.(map[string]any)
		if !ok {
			continue
		}
		if private, ok := rule["ip_is_private"].(bool); ok && private &&
			rule["outbound"] == "direct" {
			return true
		}
	}
	return false
}

func filterIPv4Prefixes(values []string) []string {
	out := make([]string, 0, len(values))
	for _, value := range values {
		if !strings.Contains(value, ":") {
			out = append(out, value)
		}
	}
	return out
}

func filterIPv4Any(values []any) []string {
	out := make([]string, 0, len(values))
	for _, item := range values {
		if value, ok := item.(string); ok && !strings.Contains(value, ":") {
			out = append(out, value)
		}
	}
	return out
}

func tunStringList(value any) []string {
	switch list := value.(type) {
	case []string:
		return list
	case []any:
		out := make([]string, 0, len(list))
		for _, item := range list {
			if text, ok := item.(string); ok {
				out = append(out, text)
			}
		}
		return out
	default:
		return nil
	}
}
