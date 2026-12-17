package main

import (
	"errors"
	"strings"
	"testing"
)

type fakeCall struct {
	name  string
	args  string
	stdin string
}

func fakeRunner(calls *[]fakeCall, handler func(name string, args []string, stdin string) (string, error)) commandRunner {
	return func(name string, args []string, stdin string) (string, error) {
		*calls = append(*calls, fakeCall{name: name, args: strings.Join(args, " "), stdin: stdin})
		if handler != nil {
			return handler(name, args, stdin)
		}
		return "", nil
	}
}

func fixedLookPath(name string) (string, error) {
	return "/usr/sbin/" + name, nil
}

func TestSanitizeTunAlias(t *testing.T) {
	if got := sanitizeTunAlias("FetuVPN"); got != "FetuVPN" {
		t.Fatalf("normal alias changed: %q", got)
	}
	if got := sanitizeTunAlias("utun4"); got != "utun4" {
		t.Fatalf("utun alias changed: %q", got)
	}
	for _, bad := range []string{
		"",
		"   ",
		`tun0" accept; flush ruleset #`,
		"tun/0",
		"tun0\nblock",
		"abcdefghijklmnop",
	} {
		if got := sanitizeTunAlias(bad); got != defaultTunAlias {
			t.Fatalf("sanitizeTunAlias(%q) = %q, want %q", bad, got, defaultTunAlias)
		}
	}
}

func TestBuildNftRuleset(t *testing.T) {
	rules := buildNftRuleset("FetuVPN", false)
	for _, want := range []string{
		"add table inet fetu\n",
		"flush chain inet fetu output\n",
		`oifname "lo" accept`,
		`oifname "FetuVPN" accept`,
		"meta skuid 0 accept",
		"udp sport 68 udp dport 67 accept",
		"udp sport 546 udp dport 547 accept",
		"ip daddr 169.254.0.0/16 accept",
		"ip6 daddr fe80::/10 accept",
		"counter drop",
	} {
		if !strings.Contains(rules, want) {
			t.Errorf("nft ruleset missing %q:\n%s", want, rules)
		}
	}
	if strings.Contains(rules, "10.0.0.0/8") {
		t.Errorf("LAN must be blocked when allowLAN=false:\n%s", rules)
	}
	lan := buildNftRuleset("FetuVPN", true)
	for _, want := range []string{
		"10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16",
		"fc00::/7", "ff02::/16",
	} {
		if !strings.Contains(lan, want) {
			t.Errorf("LAN ruleset missing %q:\n%s", want, lan)
		}
	}
	if !strings.HasSuffix(rules, "counter drop\n") {
		t.Errorf("drop rule must be last:\n%s", rules)
	}
}

func TestBuildPfRuleset(t *testing.T) {
	rules := buildPfRuleset("FetuVPN", false)
	for _, want := range []string{
		"pass quick on lo0 all",
		"pass quick on FetuVPN all",
		"pass out quick user root all",
		"pass out quick proto udp from any port 68 to any port 67",
		"pass out quick proto udp from any port 546 to any port 547",
		"pass out quick inet from 169.254.0.0/16 to any",
		"block drop out quick all",
	} {
		if !strings.Contains(rules, want) {
			t.Errorf("pf ruleset missing %q:\n%s", want, rules)
		}
	}
	if strings.Contains(rules, "192.168.0.0/16") {
		t.Errorf("LAN must be blocked when allowLAN=false:\n%s", rules)
	}
	lan := buildPfRuleset("FetuVPN", true)
	for _, want := range []string{
		"10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16",
		"fc00::/7", "ff02::/16",
	} {
		if !strings.Contains(lan, want) {
			t.Errorf("pf LAN ruleset missing %q:\n%s", want, lan)
		}
	}
}

func TestNftKillSwitchLifecycle(t *testing.T) {
	var calls []fakeCall
	fake := &nftKillSwitch{
		execFn:   fakeRunner(&calls, nil),
		lookPath: fixedLookPath,
	}
	if !fake.Supported() {
		t.Fatal("nft must be supported when binary is found")
	}
	if err := fake.Arm("/opt/fetu/core/sing-box", "FetuVPN", false); err != nil {
		t.Fatalf("Arm: %v", err)
	}
	if !fake.IsArmed() || len(calls) != 1 {
		t.Fatalf("expected one arm call, got %d (armed=%v)", len(calls), fake.IsArmed())
	}
	if calls[0].args != "-f -" || !strings.Contains(calls[0].stdin, "add table inet fetu") {
		t.Fatalf("unexpected nft call: %+v", calls[0])
	}
	// Повторный Arm с той же политикой не трогает ядро.
	if err := fake.Arm("/opt/fetu/core/sing-box", "FetuVPN", false); err != nil {
		t.Fatalf("second Arm: %v", err)
	}
	if len(calls) != 1 {
		t.Fatalf("repeated Arm must be no-op, got %d calls", len(calls))
	}
	// Смена интерфейса обновляет правила атомарным батчем.
	if err := fake.RefreshTun("utun7"); err != nil {
		t.Fatalf("RefreshTun: %v", err)
	}
	if len(calls) != 2 || !strings.Contains(calls[1].stdin, `oifname "utun7" accept`) {
		t.Fatalf("expected refresh with utun7, got %+v", calls)
	}
	// Disarm удаляет таблицу; отсутствие таблицы считается успехом.
	calls = nil
	fake.execFn = fakeRunner(&calls, func(name string, args []string, stdin string) (string, error) {
		return "Error: No such file or directory", errors.New("exit status 1")
	})
	if err := fake.Disarm(); err != nil {
		t.Fatalf("Disarm without table: %v", err)
	}
	if fake.IsArmed() {
		t.Fatal("armed must be false after Disarm")
	}
	// Настоящая ошибка nft не проглатывается.
	fake = &nftKillSwitch{
		execFn: fakeRunner(&calls, func(string, []string, string) (string, error) {
			return "Error: Operation not permitted", errors.New("exit status 1")
		}),
		lookPath: fixedLookPath,
	}
	if err := fake.Arm("/opt/fetu/core/sing-box", "FetuVPN", false); err == nil {
		t.Fatal("Arm must fail when nft returns an error")
	}
	if fake.IsArmed() {
		t.Fatal("armed must stay false after failed Arm")
	}
}

func TestNftKillSwitchUnsupportedWithoutBinary(t *testing.T) {
	fake := &nftKillSwitch{
		execFn:    fakeRunner(&[]fakeCall{}, nil),
		lookPath:  func(string) (string, error) { return "", errors.New("not found") },
		fallbacks: []string{},
	}
	if fake.Supported() {
		t.Fatal("nft must be unsupported when binary is missing")
	}
	if err := fake.Arm("", "FetuVPN", false); !errors.Is(err, errKillSwitchUnsupported) {
		t.Fatalf("Arm error = %v, want errKillSwitchUnsupported", err)
	}
}

func TestPfKillSwitchLifecycle(t *testing.T) {
	var calls []fakeCall
	fake := &pfKillSwitch{
		execFn: fakeRunner(&calls, func(_ string, args []string, _ string) (string, error) {
			switch strings.Join(args, " ") {
			case "-sr":
				return `anchor "com.fetu.killswitch" all`, nil
			case "-s info":
				return "Status: Enabled for 0 days", nil
			}
			return "", nil
		}),
		lookPath: fixedLookPath,
	}
	if err := fake.Arm("", "FetuVPN", false); err != nil {
		t.Fatalf("Arm: %v", err)
	}
	if !fake.IsArmed() {
		t.Fatal("pf must be armed")
	}
	var load *fakeCall
	for i := range calls {
		if strings.Contains(calls[i].args, "-a com.fetu.killswitch -f -") {
			load = &calls[i]
		}
	}
	if load == nil || !strings.Contains(load.stdin, "block drop out quick all") {
		t.Fatalf("pf anchor rules were not loaded: %+v", calls)
	}
	// Смена TUN перезагружает якорь.
	calls = nil
	if err := fake.RefreshTun("utun6"); err != nil {
		t.Fatalf("RefreshTun: %v", err)
	}
	if len(calls) != 1 || !strings.Contains(calls[0].stdin, "pass quick on utun6 all") {
		t.Fatalf("unexpected refresh calls: %+v", calls)
	}
	// Disarm очищает якорь пустым набором правил.
	calls = nil
	if err := fake.Disarm(); err != nil {
		t.Fatalf("Disarm: %v", err)
	}
	if len(calls) != 1 || calls[0].stdin != "" {
		t.Fatalf("Disarm must clear anchor with empty rules, got %+v", calls)
	}
	if fake.IsArmed() {
		t.Fatal("pf must be disarmed")
	}
}

func TestPfKillSwitchRequiresAnchorAndEnablesPf(t *testing.T) {
	var calls []fakeCall
	fake := &pfKillSwitch{
		execFn: fakeRunner(&calls, func(_ string, args []string, _ string) (string, error) {
			if strings.Join(args, " ") == "-sr" {
				return "pass all", nil // нет ссылки на anchor
			}
			return "Status: Disabled", nil
		}),
		lookPath: fixedLookPath,
	}
	if err := fake.Arm("", "FetuVPN", false); err == nil {
		t.Fatal("Arm must fail when pf.conf does not reference the anchor")
	}
	if fake.IsArmed() {
		t.Fatal("armed must stay false")
	}

	calls = nil
	fake = &pfKillSwitch{
		execFn: fakeRunner(&calls, func(_ string, args []string, _ string) (string, error) {
			switch strings.Join(args, " ") {
			case "-sr":
				return `anchor "com.fetu.killswitch"`, nil
			case "-s info":
				return "Status: Disabled", nil
			}
			return "", nil
		}),
		lookPath: fixedLookPath,
	}
	if err := fake.Arm("", "FetuVPN", false); err != nil {
		t.Fatalf("Arm with disabled pf: %v", err)
	}
	sawEnable := false
	for _, c := range calls {
		if c.args == "-E" {
			sawEnable = true
		}
	}
	if !sawEnable {
		t.Fatalf("pf must be enabled before loading anchor, calls: %+v", calls)
	}
}
