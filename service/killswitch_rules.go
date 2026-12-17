package main

import (
	"fmt"
	"strings"
)

const (
	// fetuNftTable — имя таблицы nftables, которой владеет служба.
	fetuNftTable = "fetu"
	// fetuPfAnchor — имя якоря pf, в который служба пишет правила.
	fetuPfAnchor = "com.fetu.killswitch"
)

// sanitizeTunAlias оставляет только безопасное имя интерфейса (IFNAMSIZ = 16
// включая NUL) и откатывается на defaultTunAlias при подозрительном вводе:
// имя подставляется в скрипты nft/pf, экранирование недопустимо.
func sanitizeTunAlias(alias string) string {
	alias = strings.TrimSpace(alias)
	if alias == "" || len(alias) > 15 {
		return defaultTunAlias
	}
	for _, r := range alias {
		if (r >= 'a' && r <= 'z') || (r >= 'A' && r <= 'Z') ||
			(r >= '0' && r <= '9') || r == '-' || r == '_' || r == '.' {
			continue
		}
		return defaultTunAlias
	}
	return alias
}

// buildNftRuleset собирает атомарный батч nftables для Kill Switch.
// Пакетный режим `nft -f -` применяет flush+add одной транзакцией, поэтому
// при live-reload нет окна, когда блокировка снята.
func buildNftRuleset(tunAlias string, allowLAN bool) string {
	alias := sanitizeTunAlias(tunAlias)
	var b strings.Builder
	b.WriteString("add table inet " + fetuNftTable + "\n")
	b.WriteString("add chain inet " + fetuNftTable +
		" output { type filter hook output priority 0; policy accept; }\n")
	b.WriteString("flush chain inet " + fetuNftTable + " output\n")
	add := func(expr string) {
		b.WriteString("add rule inet " + fetuNftTable + " output " + expr + "\n")
	}
	// Loopback (локальный API службы и Clash API).
	add(`oifname "lo" accept`)
	// Трафик самого туннеля.
	add(fmt.Sprintf(`oifname "%s" accept`, alias))
	// Служба и ядро работают от root: их исходящие соединения к серверам
	// должны проходить, иначе туннель не поднимется.
	add("meta skuid 0 accept")
	// DHCP/DHCPv6, чтобы аренда адреса пережила включённый Kill Switch.
	add("udp sport 68 udp dport 67 accept")
	add("udp sport 546 udp dport 547 accept")
	// Link-local (IPv4) и соседи IPv6.
	add("ip daddr 169.254.0.0/16 accept")
	add("ip6 daddr fe80::/10 accept")
	if allowLAN {
		add("ip daddr { 10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16 } accept")
		add("ip6 daddr { fc00::/7, ff02::/16 } accept")
	}
	// Всё остальное исходящее — в блокировку.
	add("counter drop")
	return b.String()
}

// buildPfRuleset собирает правила для pf anchor (macOS).
func buildPfRuleset(tunAlias string, allowLAN bool) string {
	alias := sanitizeTunAlias(tunAlias)
	lines := []string{
		"pass quick on lo0 all",
		"pass quick on " + alias + " all",
		// Служба и ядро запущены от root.
		"pass out quick user root all",
		// DHCP/DHCPv6.
		"pass out quick proto udp from any port 68 to any port 67",
		"pass out quick proto udp from any port 546 to any port 547",
		// Link-local и multicast discovery.
		"pass out quick inet from 169.254.0.0/16 to any",
		"pass out quick inet6 from fe80::/10 to any",
	}
	if allowLAN {
		lines = append(lines,
			"pass out quick inet from any to 10.0.0.0/8",
			"pass out quick inet from any to 172.16.0.0/12",
			"pass out quick inet from any to 192.168.0.0/16",
			"pass out quick inet6 from any to fc00::/7",
			"pass out quick inet6 from any to ff02::/16",
		)
	}
	lines = append(lines, "block drop out quick all")
	return strings.Join(lines, "\n") + "\n"
}
