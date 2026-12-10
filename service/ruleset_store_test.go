package main

import (
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"testing"
	"time"
)

// useTempRuleSetStore подменяет хранилище копий на временный каталог.
func useTempRuleSetStore(t *testing.T) string {
	t.Helper()
	dir := t.TempDir()
	previous := resolveRuleSetStore
	resolveRuleSetStore = func() (string, error) { return dir, nil }
	t.Cleanup(func() { resolveRuleSetStore = previous })
	return dir
}

func writeSourceRuleSet(t *testing.T, name, content string) string {
	t.Helper()
	path := filepath.Join(t.TempDir(), name)
	if err := os.WriteFile(path, []byte(content), 0o600); err != nil {
		t.Fatal(err)
	}
	return path
}

// ruleSetConfig строит валидный конфиг с одним локальным .srs-набором.
func ruleSetConfig(t *testing.T, srsPath string) []byte {
	t.Helper()
	raw := map[string]any{
		"inbounds":  []any{map[string]any{"type": "tun", "tag": "t", "address": []string{"172.31.250.1/30"}, "auto_route": true}},
		"outbounds": []any{map[string]any{"type": "direct", "tag": "direct"}},
		"route": map[string]any{
			"rules":    []any{map[string]any{"action": "sniff"}},
			"final":    "direct",
			"rule_set": []any{map[string]any{"type": "local", "tag": "rs", "format": "binary", "path": srsPath}},
		},
	}
	data, err := json.Marshal(raw)
	if err != nil {
		t.Fatal(err)
	}
	return data
}

// sentRuleSetPath достаёт путь .srs из конфигурации, переданной ядру.
func sentRuleSetPath(t *testing.T, payload []byte) string {
	t.Helper()
	var config map[string]any
	if err := json.Unmarshal(payload, &config); err != nil {
		t.Fatal(err)
	}
	route, ok := config["route"].(map[string]any)
	if !ok {
		t.Fatal("route section missing in sent config")
	}
	sets, ok := route["rule_set"].([]any)
	if !ok || len(sets) == 0 {
		t.Fatal("rule_set missing in sent config")
	}
	entry, ok := sets[0].(map[string]any)
	if !ok {
		t.Fatal("rule_set entry malformed")
	}
	path, _ := entry["path"].(string)
	return path
}

func storeFiles(t *testing.T, dir string) []string {
	t.Helper()
	entries, err := os.ReadDir(dir)
	if err != nil {
		t.Fatal(err)
	}
	var names []string
	for _, entry := range entries {
		if !entry.IsDir() {
			names = append(names, entry.Name())
		}
	}
	return names
}

func TestIsolateRuleSetsCopiesAndRewritesPaths(t *testing.T) {
	store := useTempRuleSetStore(t)
	source := writeSourceRuleSet(t, "one.srs", "rule-set-payload")

	config, err := validateConfig(ruleSetConfig(t, source))
	if err != nil {
		t.Fatal(err)
	}
	if err := isolateRuleSets(config); err != nil {
		t.Fatalf("isolateRuleSets: %v", err)
	}

	stored := sentRuleSetPath(t, mustMarshal(t, config))
	if !filepath.IsAbs(stored) || stored == source {
		t.Fatalf("path must be rewritten into store: %q", stored)
	}
	if filepath.Dir(stored) != store {
		t.Fatalf("copy must live in the service store %q, got %q", store, stored)
	}
	data, err := os.ReadFile(stored)
	if err != nil || string(data) != "rule-set-payload" {
		t.Fatalf("stored copy mismatch: %q %v", data, err)
	}
	sum := sha256.Sum256([]byte("rule-set-payload"))
	want := hex.EncodeToString(sum[:]) + ".srs"
	if filepath.Base(stored) != want {
		t.Fatalf("copy must be content-addressed: %q want %q", filepath.Base(stored), want)
	}
	for _, name := range storeFiles(t, store) {
		if len(name) > len(ruleSetTempPrefix) && name[:len(ruleSetTempPrefix)] == ruleSetTempPrefix {
			t.Fatalf("temporary file left behind: %q", name)
		}
	}
}

func mustMarshal(t *testing.T, value any) []byte {
	t.Helper()
	data, err := json.Marshal(value)
	if err != nil {
		t.Fatal(err)
	}
	return data
}

func TestIsolateRuleSetsIsIdempotent(t *testing.T) {
	store := useTempRuleSetStore(t)
	source := writeSourceRuleSet(t, "one.srs", "same-content")

	var paths []string
	for i := 0; i < 2; i++ {
		config, err := validateConfig(ruleSetConfig(t, source))
		if err != nil {
			t.Fatal(err)
		}
		if err := isolateRuleSets(config); err != nil {
			t.Fatal(err)
		}
		paths = append(paths, sentRuleSetPath(t, mustMarshal(t, config)))
	}
	if paths[0] != paths[1] {
		t.Fatalf("stable content-addressed path expected, got %q and %q", paths[0], paths[1])
	}
	if files := storeFiles(t, store); len(files) != 1 {
		t.Fatalf("exactly one copy must exist, got %v", files)
	}
}

func TestIsolateRuleSetsRejectsBadSources(t *testing.T) {
	useTempRuleSetStore(t)

	dir := t.TempDir()
	missing := filepath.Join(dir, "missing.srs")
	// «Набор», который на самом деле каталог.
	directory := filepath.Join(dir, "dir.srs")
	if err := os.Mkdir(directory, 0o700); err != nil {
		t.Fatal(err)
	}
	oversize := filepath.Join(dir, "big.srs")
	if err := os.WriteFile(oversize, make([]byte, maxRuleSetBytes+1), 0o600); err != nil {
		t.Fatal(err)
	}
	empty := filepath.Join(dir, "empty.srs")
	if err := os.WriteFile(empty, nil, 0o600); err != nil {
		t.Fatal(err)
	}

	for name, path := range map[string]string{
		"missing":   missing,
		"directory": directory,
		"oversize":  oversize,
		"empty":     empty,
	} {
		t.Run(name, func(t *testing.T) {
			config, err := validateConfig(ruleSetConfig(t, path))
			if err != nil {
				t.Fatal(err)
			}
			if err := isolateRuleSets(config); !errors.Is(err, errInvalidConfig) {
				t.Fatalf("want errInvalidConfig, got %v", err)
			}
		})
	}
}

func TestStoreRuleSetRejectsSymlinkSource(t *testing.T) {
	useTempRuleSetStore(t)
	target := writeSourceRuleSet(t, "real.srs", "payload")
	link := filepath.Join(filepath.Dir(target), "link.srs")
	if err := os.Symlink(target, link); err != nil {
		t.Skipf("symlink creation unavailable: %v", err)
	}
	dir, err := resolveRuleSetStore()
	if err != nil {
		t.Fatal(err)
	}
	if _, err := storeRuleSet(dir, link); !errors.Is(err, errInvalidConfig) {
		t.Fatalf("symlink source must be rejected, got %v", err)
	}
}

func TestStoreRuleSetRewritesTamperedTarget(t *testing.T) {
	store := useTempRuleSetStore(t)
	source := writeSourceRuleSet(t, "one.srs", "genuine-content")
	sum := sha256.Sum256([]byte("genuine-content"))
	target := filepath.Join(store, hex.EncodeToString(sum[:])+".srs")
	// Подмена: файл лежит под именем хеша настоящего содержимого.
	if err := os.WriteFile(target, []byte("tampered"), 0o600); err != nil {
		t.Fatal(err)
	}

	stored, err := storeRuleSet(store, source)
	if err != nil {
		t.Fatal(err)
	}
	if stored != target {
		t.Fatalf("unexpected target: %q", stored)
	}
	data, err := os.ReadFile(target)
	if err != nil || string(data) != "genuine-content" {
		t.Fatalf("tampered copy must be rewritten, got %q %v", data, err)
	}
}

func TestWriteRuleSetAtomicCleansTempOnRenameFailure(t *testing.T) {
	store := t.TempDir()
	target := filepath.Join(store, "target.srs")
	if err := os.Mkdir(target, 0o700); err != nil {
		t.Fatal(err)
	}
	if err := writeRuleSetAtomic(store, target, []byte("payload")); err == nil {
		t.Fatal("replacing a directory must fail")
	}
	entries, err := os.ReadDir(store)
	if err != nil || len(entries) != 1 || entries[0].Name() != "target.srs" || !entries[0].IsDir() {
		t.Fatalf("failed write must preserve the target and remove the temporary file: %v, %v", entries, err)
	}
}

func TestSweepRuleSetStoreRemovesTempAndStaleCopies(t *testing.T) {
	store := useTempRuleSetStore(t)
	fresh := filepath.Join(store, fmt.Sprintf("%x.srs", sha256.Sum256([]byte("fresh"))))
	stale := filepath.Join(store, fmt.Sprintf("%x.srs", sha256.Sum256([]byte("stale"))))
	tmp := filepath.Join(store, ruleSetTempPrefix+"123")
	other := filepath.Join(store, "unknown.srs")
	old := time.Now().Add(-ruleSetStaleTTL - time.Hour)
	for _, path := range []string{fresh, stale, tmp, other} {
		if err := os.WriteFile(path, []byte("fixture"), 0o600); err != nil {
			t.Fatal(err)
		}
		if path != fresh {
			if err := os.Chtimes(path, old, old); err != nil {
				t.Fatal(err)
			}
		}
	}

	sweepRuleSetStore()

	for _, path := range []string{stale, tmp} {
		if _, err := os.Stat(path); !os.IsNotExist(err) {
			t.Fatalf("sweep must remove stale entry %q: %v", path, err)
		}
	}
	for _, path := range []string{fresh, other} {
		if _, err := os.Stat(path); err != nil {
			t.Fatalf("fresh or unrelated file must survive sweep: %v", err)
		}
	}
}

// Переключение наборов использует ту же копию на проверке и запуске.
func TestReloadSwitchesRuleSetsThroughIsolatedStore(t *testing.T) {
	store := useTempRuleSetStore(t)
	srs1 := writeSourceRuleSet(t, "one.srs", "first-set")
	srs2 := writeSourceRuleSet(t, "two.srs", "second-set")

	h := newHarness(t)
	var checkedPath string
	h.sup.check = func(_ string, config []byte) error {
		checkedPath = sentRuleSetPath(t, config)
		return os.WriteFile(srs1, []byte("changed-after-check"), 0o600)
	}
	if err := h.sup.connect(ruleSetConfig(t, srs1)); err != nil {
		t.Fatal(err)
	}
	path1 := sentRuleSetPath(t, h.configs[0])
	if path1 != checkedPath || filepath.Dir(path1) != store {
		t.Fatalf("connect must run the checked copy from the store: check=%q run=%q", checkedPath, path1)
	}

	h.sup.check = func(_ string, config []byte) error {
		checkedPath = sentRuleSetPath(t, config)
		return os.Remove(srs2)
	}
	if err := h.sup.reload(ruleSetConfig(t, srs2)); err != nil {
		t.Fatal(err)
	}
	path2 := sentRuleSetPath(t, h.configs[1])
	if path2 != checkedPath || path2 == path1 || filepath.Dir(path2) != store {
		t.Fatalf("reload must run the new checked copy from the store: check=%q run=%q", checkedPath, path2)
	}
	if data, err := os.ReadFile(path2); err != nil || string(data) != "second-set" {
		t.Fatalf("new copy mismatch: %q %v", data, err)
	}
	if data, err := os.ReadFile(path1); err != nil || string(data) != "first-set" {
		t.Fatalf("previous copy must remain for rollback: %q %v", data, err)
	}
	if h.sup.snapshot().Status != statusConnected {
		t.Fatalf("status = %s", h.sup.snapshot().Status)
	}
}

func TestReloadRollbackKeepsPreviousRuleSetAvailable(t *testing.T) {
	useTempRuleSetStore(t)
	srs1 := writeSourceRuleSet(t, "one.srs", "first-set")
	srs2 := writeSourceRuleSet(t, "two.srs", "second-set")

	h := newHarness(t)
	if err := h.sup.connect(ruleSetConfig(t, srs1)); err != nil {
		t.Fatal(err)
	}
	if err := os.Remove(srs1); err != nil {
		t.Fatal(err)
	}
	attempts := 0
	origStart := h.sup.start
	h.sup.start = func(corePath string, config []byte) (coreProcess, error) {
		attempts++
		if attempts == 1 {
			return nil, fmt.Errorf("new core failed")
		}
		return origStart(corePath, config)
	}

	if err := h.sup.reload(ruleSetConfig(t, srs2)); err == nil {
		t.Fatal("reload must fail when the new core cannot start")
	}
	if h.sup.snapshot().Status != statusConnected {
		t.Fatalf("rollback must restore the session: %+v", h.sup.snapshot())
	}
	// Откатное ядро работает на копии старого набора.
	if got := sentRuleSetPath(t, h.configs[len(h.configs)-1]); got == "" {
		t.Fatal("rollback config lost the rule set")
	}
	data, err := os.ReadFile(sentRuleSetPath(t, h.configs[len(h.configs)-1]))
	if err != nil || string(data) != "first-set" {
		t.Fatalf("rollback must use the previous rule set: %q %v", data, err)
	}
}

// prepareCoreConfig обязан переносить наборы до передачи ядру.
func TestPrepareCoreConfigIsolatesRuleSets(t *testing.T) {
	useTempRuleSetStore(t)
	source := writeSourceRuleSet(t, "one.srs", "prepared-content")

	config, err := prepareCoreConfig(ruleSetConfig(t, source), false)
	if err != nil {
		t.Fatal(err)
	}
	stored := sentRuleSetPath(t, mustMarshal(t, config))
	if filepath.Dir(stored) == filepath.Dir(source) {
		t.Fatalf("prepareCoreConfig left the user-space path: %q", stored)
	}
	if data, err := os.ReadFile(stored); err != nil || string(data) != "prepared-content" {
		t.Fatalf("isolated copy mismatch: %q %v", data, err)
	}
}

func TestIsolateRuleSetsNoRuleSetsIsNoOp(t *testing.T) {
	config, err := validateConfig([]byte(validConfig))
	if err != nil {
		t.Fatal(err)
	}
	if err := isolateRuleSets(config); err != nil {
		t.Fatalf("no rule_set must be a no-op: %v", err)
	}
}

func TestSweepKeepsActiveSessionCopies(t *testing.T) {
	store := useTempRuleSetStore(t)
	stale := filepath.Join(store, fmt.Sprintf("%x.srs", sha256.Sum256([]byte("stale"))))
	if err := os.WriteFile(stale, []byte("stale"), 0o600); err != nil {
		t.Fatal(err)
	}
	old := time.Now().Add(-ruleSetStaleTTL - time.Hour)
	if err := os.Chtimes(stale, old, old); err != nil {
		t.Fatal(err)
	}

	// Копия активной сессии не удаляется, даже если она старше TTL.
	sweepRuleSetStore(stale)

	if _, err := os.Stat(stale); err != nil {
		t.Fatalf("active copy must survive the sweep: %v", err)
	}
}

// Wake после удаления исходника в пользовательском каталоге: ядро обязано
// подняться на изолированной копии (lastConfig хранит пути хранилища).
func TestWakeAfterSourceRemovalRestartsFromIsolatedCopy(t *testing.T) {
	useTempRuleSetStore(t)
	source := writeSourceRuleSet(t, "one.srs", "wake-set")

	h := newHarness(t)
	resetCalls := 0
	h.sup.resetConns = func(int, string) bool {
		resetCalls++
		return resetCalls == 1
	}
	if err := h.sup.connect(ruleSetConfig(t, source)); err != nil {
		t.Fatal(err)
	}
	var profile map[string]json.RawMessage
	if err := json.Unmarshal(h.sup.lastConfig, &profile); err != nil {
		t.Fatal(err)
	}
	if _, ok := profile["experimental"]; ok {
		t.Fatal("saved profile must exclude the runtime Clash configuration")
	}
	if err := os.Remove(source); err != nil {
		t.Fatal(err)
	}

	// Первый wake — здоровое ядро, перезапуска не требуется.
	if err := h.sup.handleWake(); err != nil {
		t.Fatal(err)
	}
	// Второй wake — «зависшее» ядро: перезапуск обязан работать без
	// пользовательского каталога.
	if err := h.sup.handleWake(); err != nil {
		t.Fatalf("wake after source removal: %v", err)
	}
	if len(h.started) != 2 {
		t.Fatalf("wake must restart the core: starts=%d", len(h.started))
	}
	if h.sup.snapshot().Status != statusConnected {
		t.Fatalf("status = %s", h.sup.snapshot().Status)
	}
	data, err := os.ReadFile(sentRuleSetPath(t, h.configs[1]))
	if err != nil || string(data) != "wake-set" {
		t.Fatalf("restarted core must use the isolated copy: %q %v", data, err)
	}
}

func TestWakeRejectsMissingOrChangedRuleSet(t *testing.T) {
	for name, change := range map[string]func(string) error{
		"missing": os.Remove,
		"changed": func(path string) error { return os.WriteFile(path, []byte("changed-set"), 0o600) },
	} {
		t.Run(name, func(t *testing.T) {
			useTempRuleSetStore(t)
			source := writeSourceRuleSet(t, "one.srs", "original-set")
			h := newHarness(t)
			h.sup.resetConns = func(int, string) bool { return false }
			if err := h.sup.connect(ruleSetConfig(t, source)); err != nil {
				t.Fatal(err)
			}
			if err := change(sentRuleSetPath(t, h.configs[0])); err != nil {
				t.Fatal(err)
			}
			if err := h.sup.handleWake(); !errors.Is(err, errInvalidConfig) {
				t.Fatalf("wake must reject the unavailable checked copy: %v", err)
			}
			if snap := h.sup.snapshot(); snap.Status != statusError || len(h.started) != 1 {
				t.Fatalf("wake reported %+v after %d starts", snap, len(h.started))
			}
		})
	}
}
