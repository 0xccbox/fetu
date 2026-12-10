package main

import (
	"crypto/sha256"
	"encoding/hex"
	"fmt"
	"io"
	"os"
	"path/filepath"
	"sort"
	"strconv"
	"strings"
	"time"
)

// Пределы хранилища `.srs`-копий. maxRuleSetBytes выровнен с клиентским
// hard-лимитом (SubscriptionConstants.srsHardMaxSizeKb = 15360 КБ).
const (
	maxRuleSetBytes = 16 << 20
	// ruleSetStoreMaxBytes — суммарный лимит хранилища.
	ruleSetStoreMaxBytes = 64 << 20
	// ruleSetTempTTL — возраст забытых временных файлов до удаления.
	ruleSetTempTTL = time.Hour
	// ruleSetStaleTTL — возраст неиспользуемой копии до удаления.
	ruleSetStaleTTL = 24 * time.Hour

	ruleSetTempPrefix = ".srs-tmp-"
)

// resolveRuleSetStore возвращает каталог хранилища копий; подменяется в тестах.
var resolveRuleSetStore = defaultRuleSetStore

func defaultRuleSetStore() (string, error) {
	base, err := configDir()
	if err != nil {
		return "", err
	}
	dir := filepath.Join(base, "rulesets")
	if err := ensureRuleSetStoreDir(dir); err != nil {
		return "", err
	}
	return dir, nil
}

// isolateRuleSets переносит локальные `.srs` в хранилище службы и
// переписывает пути в конфигурации: привилегированное ядро не должно
// читать файлы из пользовательских каталогов (подмена/TOCTOU, S-18).
func isolateRuleSets(config map[string]any) error {
	route, _ := config["route"].(map[string]any)
	if route == nil {
		return nil
	}
	sets, _ := route["rule_set"].([]any)
	if len(sets) == 0 {
		return nil
	}
	dir, err := resolveRuleSetStore()
	if err != nil {
		return fmt.Errorf("%w: rule-set store", errInvalidConfig)
	}
	copies := make(map[string]string, len(sets))
	for _, item := range sets {
		entry, ok := item.(map[string]any)
		if !ok || entry["type"] != "local" {
			// Формат допускается только validateRuleSets; прочее уже отклонено.
			continue
		}
		path, _ := entry["path"].(string)
		if path == "" {
			continue
		}
		stored, ok := copies[path]
		if !ok {
			stored, err = storeRuleSet(dir, path)
			if err != nil {
				return err
			}
			copies[path] = stored
		}
		entry["path"] = stored
	}
	return nil
}

func ruleSetPaths(config map[string]any) []string {
	route, _ := config["route"].(map[string]any)
	sets, _ := route["rule_set"].([]any)
	paths := make([]string, 0, len(sets))
	for _, item := range sets {
		entry, _ := item.(map[string]any)
		if path, ok := entry["path"].(string); ok && path != "" {
			paths = append(paths, path)
		}
	}
	return paths
}

// verifyStoredRuleSets checks the prepared copies in place during recovery.
func verifyStoredRuleSets(paths []string) error {
	if len(paths) == 0 {
		return nil
	}
	dir, err := resolveRuleSetStore()
	if err != nil {
		return fmt.Errorf("%w: rule-set store", errInvalidConfig)
	}
	seen := make(map[string]bool, len(paths))
	for _, path := range paths {
		if seen[path] {
			continue
		}
		sum, ok := ruleSetCopyDigest(filepath.Base(path))
		if !ok || filepath.Dir(path) != dir {
			return fmt.Errorf("%w: stored rule_set path", errInvalidConfig)
		}
		if err := storedMatches(path, sum); err != nil {
			return fmt.Errorf("%w: stored rule_set", errInvalidConfig)
		}
		seen[path] = true
	}
	return nil
}

func ruleSetCopyDigest(name string) ([sha256.Size]byte, bool) {
	var sum [sha256.Size]byte
	digest, ok := strings.CutSuffix(name, ".srs")
	if !ok || len(digest) != hex.EncodedLen(len(sum)) || digest != strings.ToLower(digest) {
		return sum, false
	}
	_, err := hex.Decode(sum[:], []byte(digest))
	return sum, err == nil
}

func isRuleSetTempName(name string) bool {
	number, ok := strings.CutPrefix(name, ruleSetTempPrefix)
	if !ok || len(number) > 10 {
		return false
	}
	// os.CreateTemp uses the decimal representation of a uint32 suffix.
	_, err := strconv.ParseUint(number, 10, 64)
	return err == nil
}

// storeRuleSet копирует источник в хранилище с именем по sha256 содержимого
// и возвращает путь копии. Повторный вызов с тем же содержимым — no-op.
func storeRuleSet(dir, source string) (string, error) {
	file, err := openRuleSetSource(source)
	if err != nil {
		return "", fmt.Errorf("%w: rule_set source", errInvalidConfig)
	}
	defer file.Close()
	data, err := readCapped(file, maxRuleSetBytes)
	if err != nil || len(data) == 0 {
		return "", fmt.Errorf("%w: rule_set source", errInvalidConfig)
	}
	sum := sha256.Sum256(data)
	target := filepath.Join(dir, hex.EncodeToString(sum[:])+".srs")
	if storedMatches(target, sum) == nil {
		return target, nil
	}
	if err := writeRuleSetAtomic(dir, target, data); err != nil {
		return "", fmt.Errorf("%w: rule_set store", errInvalidConfig)
	}
	return target, nil
}

// storedMatches проверяет существующую копию по хешу: имя адресует
// содержимое, несовпадение означает подмену и требует перезаписи.
func storedMatches(target string, sum [sha256.Size]byte) error {
	file, err := openRuleSetSource(target)
	if err != nil {
		return err
	}
	defer file.Close()
	data, err := readCapped(file, maxRuleSetBytes)
	if err != nil {
		return err
	}
	if sha256.Sum256(data) != sum {
		return fmt.Errorf("stored rule set hash mismatch")
	}
	return nil
}

// writeRuleSetAtomic пишет копию через временный файл и замену имени.
func writeRuleSetAtomic(dir, target string, data []byte) (err error) {
	tmp, err := os.CreateTemp(dir, ruleSetTempPrefix+"*")
	if err != nil {
		return err
	}
	tmpName := tmp.Name()
	defer func() {
		if err != nil {
			_ = os.Remove(tmpName)
		}
	}()
	if _, err := tmp.Write(data); err != nil {
		_ = tmp.Close()
		return err
	}
	if err := tmp.Close(); err != nil {
		return err
	}
	return os.Rename(tmpName, target)
}

func readCapped(file *os.File, limit int64) ([]byte, error) {
	data, err := io.ReadAll(io.LimitReader(file, limit+1))
	if err != nil {
		return nil, err
	}
	if int64(len(data)) > limit {
		return nil, fmt.Errorf("rule set exceeds %d bytes", limit)
	}
	return data, nil
}

// sweepRuleSetStore удаляет забытые временные файлы и устаревшие копии,
// удерживая суммарный размер в лимите; [keep] — пути копий активной сессии
// (wake и откат обязаны найти их на месте). Ошибки не фатальны: чистка
// повторится при следующем запуске/подключении.
func sweepRuleSetStore(keep ...string) {
	keepSet := make(map[string]bool, len(keep))
	for _, path := range keep {
		keepSet[filepath.Clean(path)] = true
	}
	dir, err := resolveRuleSetStore()
	if err != nil {
		return
	}
	entries, err := os.ReadDir(dir)
	if err != nil {
		return
	}
	type copyInfo struct {
		path    string
		size    int64
		modTime time.Time
	}
	var kept []copyInfo
	var total int64
	for _, entry := range entries {
		info, err := entry.Info()
		if err != nil || !info.Mode().IsRegular() {
			continue
		}
		age := time.Since(info.ModTime())
		path := filepath.Join(dir, entry.Name())
		if isRuleSetTempName(entry.Name()) {
			if age > ruleSetTempTTL {
				_ = os.Remove(path)
			}
			continue
		}
		if _, ok := ruleSetCopyDigest(entry.Name()); !ok {
			continue
		}
		if !keepSet[path] && age > ruleSetStaleTTL {
			_ = os.Remove(path)
			continue
		}
		kept = append(kept, copyInfo{path: path, size: info.Size(), modTime: info.ModTime()})
		total += info.Size()
	}
	if total <= ruleSetStoreMaxBytes {
		return
	}
	sort.Slice(kept, func(i, j int) bool { return kept[i].modTime.Before(kept[j].modTime) })
	for _, item := range kept {
		if total <= ruleSetStoreMaxBytes {
			break
		}
		if keepSet[item.path] {
			continue
		}
		if os.Remove(item.path) == nil {
			total -= item.size
		}
	}
}
