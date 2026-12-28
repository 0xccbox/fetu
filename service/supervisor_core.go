package main

import (
	"bufio"
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"maps"
	"net/http"
	"os/exec"
	"path/filepath"
	"regexp"
	"strings"
	"sync"
	"time"
)

const coreCheckTimeout = 5 * time.Second

// execProcess — запущенный процесс sing-box с безопасным чтением stdout/stderr.
type execProcess struct {
	cmd   *exec.Cmd
	done  chan struct{}
	lines chan string
}

func (p *execProcess) Kill() error {
	if p.cmd.Process == nil {
		return nil
	}
	return killProcess(p.cmd)
}

// checkExec проверяет конфигурацию через `sing-box check -c stdin` до остановки
// работающего туннеля. Содержимое stderr не пробрасывается наружу (правило 16).
func checkExec(corePath string, config []byte) error {
	if err := verifyCoreFiles(corePath); err != nil {
		return err
	}
	ctx, cancel := context.WithTimeout(context.Background(), coreCheckTimeout)
	defer cancel()
	cmd := exec.CommandContext(ctx, corePath, "check", "-c", "stdin")
	cmd.Dir = filepath.Dir(corePath)
	cmd.Stdin = bytes.NewReader(config)
	if err := configureCmd(cmd); err != nil {
		return errStartFailed
	}
	if err := cmd.Run(); err != nil {
		return errInvalidConfig
	}
	return nil
}

func (p *execProcess) Done() <-chan struct{} { return p.done }
func (p *execProcess) Lines() <-chan string  { return p.lines }

// startExec запускает sing-box: конфиг идёт в stdin и не касается диска.
func startExec(corePath string, config []byte) (coreProcess, error) {
	if err := verifyCoreFiles(corePath); err != nil {
		return nil, err
	}
	cmd := exec.Command(corePath, "run", "-c", "stdin")
	cmd.Dir = filepath.Dir(corePath)
	cmd.Stdin = bytes.NewReader(config)
	if err := configureCmd(cmd); err != nil {
		return nil, err
	}
	stdoutPipe, err := cmd.StdoutPipe()
	if err != nil {
		return nil, err
	}
	stderrPipe, err := cmd.StderrPipe()
	if err != nil {
		_ = stdoutPipe.Close()
		return nil, err
	}
	if err := cmd.Start(); err != nil {
		return nil, fmt.Errorf("start core: %w", err)
	}
	process := &execProcess{
		cmd:   cmd,
		done:  make(chan struct{}),
		lines: make(chan string, 64),
	}
	var pipeWg sync.WaitGroup
	drainPipe := func(r io.ReadCloser) {
		if r == nil {
			return
		}
		pipeWg.Add(1)
		go func() {
			defer pipeWg.Done()
			scanner := bufio.NewScanner(r)
			scanner.Buffer(make([]byte, 4096), 64*1024)
			for scanner.Scan() {
				line := scanner.Text()
				// В канал попадают только строки, несущие код ошибки/предупреждения:
				// их нельзя терять при переполнении (иначе failover/Kill Switch не
				// узнают о смерти или деградации ядра). Остальной шум не нужен.
				if classifyCoreLogLine(line) == "" {
					continue
				}
				process.lines <- line
			}
			if scanner.Err() != nil {
				// Продолжаем читать трубку, если ядро напечатало слишком длинную строку.
				_, _ = io.Copy(io.Discard, r)
			}
		}()
	}
	drainPipe(stdoutPipe)
	drainPipe(stderrPipe)
	go func() {
		pipeWg.Wait()
		_ = cmd.Wait()
		close(process.lines)
		close(process.done)
	}()
	return process, nil
}

// classifyCoreLogLine переводит строку журнала sing-box в обезличенный код
// (AGENTS.md, правило 16: никакие IP/домены/URL из лога наружу не выходят).
func classifyCoreLogLine(line string) string {
	lower := strings.ToLower(strings.TrimSpace(line))
	if lower == "" {
		return ""
	}
	isWarnOrError := strings.Contains(lower, "error") ||
		strings.Contains(lower, "fatal") ||
		strings.Contains(lower, "warn")
	if !isWarnOrError {
		return ""
	}
	switch {
	case strings.Contains(lower, "i/o timeout") ||
		strings.Contains(lower, "handshake timeout") ||
		strings.Contains(lower, "context deadline exceeded") ||
		strings.Contains(lower, "timeout"):
		return "core_warn:handshake_timeout"
	case strings.Contains(lower, "tls") ||
		strings.Contains(lower, "certificate") ||
		strings.Contains(lower, "x509") ||
		strings.Contains(lower, "reality"):
		return "core_warn:tls_error"
	case strings.Contains(lower, "authentication") ||
		strings.Contains(lower, "unauthorized") ||
		strings.Contains(lower, "bad password") ||
		strings.Contains(lower, "invalid uuid"):
		return "core_warn:auth_failed"
	case strings.Contains(lower, "connection reset") ||
		strings.Contains(lower, "broken pipe") ||
		strings.Contains(lower, "eof") ||
		strings.Contains(lower, "connection refused"):
		return "core_warn:connection_reset"
	case strings.Contains(lower, "network is unreachable") ||
		strings.Contains(lower, "no route to host") ||
		strings.Contains(lower, "unreachable"):
		return "core_warn:network_unreachable"
	case strings.Contains(lower, "route") ||
		strings.Contains(lower, "tun") ||
		strings.Contains(lower, "wintun"):
		return "core_warn:route_failed"
	default:
		return ""
	}
}

func extractTunPolicy(config map[string]any) (string, bool) {
	alias := defaultTunAlias
	allowLAN := false
	if inbounds, ok := config["inbounds"].([]any); ok {
		for _, item := range inbounds {
			m, ok := item.(map[string]any)
			if !ok || m["type"] != "tun" {
				continue
			}
			if name, ok := m["interface_name"].(string); ok && strings.TrimSpace(name) != "" {
				alias = strings.TrimSpace(name)
			}
			break
		}
	}
	if routeMap, ok := config["route"].(map[string]any); ok {
		if rules, ok := routeMap["rules"].([]any); ok {
			hasPrivateDirect := false
			hasPrivateBlock := false
			for _, r := range rules {
				rm, ok := r.(map[string]any)
				if !ok {
					continue
				}
				if ipPriv, ok := rm["ip_is_private"].(bool); ok && ipPriv {
					if rm["outbound"] == "direct" {
						hasPrivateDirect = true
					} else if rm["action"] == "reject" {
						hasPrivateBlock = true
					}
				}
			}
			allowLAN = hasPrivateDirect && !hasPrivateBlock
		}
	}
	return alias, allowLAN
}

var clashClient = &http.Client{
	Timeout:       readyRequestLimit,
	Transport:     &http.Transport{MaxIdleConnsPerHost: 2, IdleConnTimeout: 30 * time.Second},
	CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse },
}

func clashGet(port int, secret, path string) (*http.Response, error) {
	url := fmt.Sprintf("http://%s:%d%s", clashHost, port, path)
	request, err := http.NewRequest(http.MethodGet, url, nil)
	if err != nil {
		return nil, err
	}
	request.Header.Set("Authorization", "Bearer "+secret)
	return clashClient.Do(request)
}

// clashResetConnections закрывает зависшие после сна сокеты через `DELETE /connections`
// (sing-box вызывает CloseAllConnections + ResetNetwork).
func clashResetConnections(port int, secret string) bool {
	url := fmt.Sprintf("http://%s:%d%s", clashHost, port, trafficRequestPath)
	request, err := http.NewRequest(http.MethodDelete, url, nil)
	if err != nil {
		return false
	}
	request.Header.Set("Authorization", "Bearer "+secret)
	response, err := clashClient.Do(request)
	if err != nil {
		return false
	}
	_ = response.Body.Close()
	return response.StatusCode >= 200 && response.StatusCode < 300
}

// sing-box-lx отдаёт версию с префиксом продукта ("sing-box 1.14.11-lx.62"),
// поэтому принимаем и старый формат без префикса.
var clashVersionPattern = regexp.MustCompile(`^(?:sing-box\s+)?v?[0-9]+\.[0-9]+\.[0-9]+([-+][a-zA-Z0-9.+-]+)?$`)

func clashReady(port int, secret string) bool {
	response, err := clashGet(port, secret, "/version")
	if err != nil {
		return false
	}
	defer response.Body.Close()
	var version struct {
		Version string `json:"version"`
	}
	return response.StatusCode == http.StatusOK &&
		json.NewDecoder(io.LimitReader(response.Body, 4096)).Decode(&version) == nil &&
		clashVersionPattern.MatchString(version.Version)
}

func fetchTotals(port int, secret string) (download, upload int64, ok bool) {
	response, err := clashGet(port, secret, trafficRequestPath)
	if err != nil {
		return 0, 0, false
	}
	defer response.Body.Close()
	var body struct {
		DownloadTotal int64 `json:"downloadTotal"`
		UploadTotal   int64 `json:"uploadTotal"`
	}
	if response.StatusCode != http.StatusOK || json.NewDecoder(io.LimitReader(response.Body, 256<<10)).Decode(&body) != nil {
		return 0, 0, false
	}
	return body.DownloadTotal, body.UploadTotal, true
}

// resetConnections принудительно закрывает активные сокеты в работающем ядре
// без перезапуска процесса и без снятия WFP-фильтров.
func (s *supervisor) resetConnections() bool {
	s.opMu.Lock()
	defer s.opMu.Unlock()
	s.stateMu.Lock()
	proc := s.current
	port := s.port
	secret := s.secret
	s.stateMu.Unlock()
	if proc == nil || port == 0 || s.resetConns == nil || !ownsCoreListener(proc, port) {
		return false
	}
	return s.resetConns(port, secret)
}

func (s *supervisor) waitReady(process coreProcess, port int, secret string) bool {
	deadline := time.Now().Add(s.timeout)
	for time.Now().Before(deadline) {
		select {
		case <-process.Done():
			return false
		default:
		}
		if ownsCoreListener(process, port) && s.ready(port, secret) {
			return true
		}
		time.Sleep(readyPollInterval)
	}
	return false
}

// watch переводит службу в error, если ядро умерло без нашего ведома.
func (s *supervisor) watch(process coreProcess) {
	<-process.Done()
	notify := false
	s.stateMu.Lock()
	if s.current == process {
		s.current = nil
		code := errCodeCoreExited
		if s.killSwitchEnabled && s.killSwitch != nil && s.killSwitch.IsArmed() {
			// Kill Switch намеренно остаётся взведённым, блокируя утечку трафика.
			code = errCodeKillSwitch
		}
		s.status, s.errCode = statusError, code
		s.appendCoreLogLocked("warn: core exited unexpectedly")
		notify = true
	}
	s.stateMu.Unlock()
	if notify {
		s.events.notify()
	}
}

func (s *supervisor) stopCore() {
	s.stateMu.Lock()
	process := s.current
	s.current = nil
	s.stateMu.Unlock()
	if process == nil {
		return
	}
	_ = process.Kill()
	select {
	case <-process.Done():
	case <-time.After(coreStopTimeout):
	}
}

// restartCore восстанавливает профиль и использует сохранённые копии .srs.
func (s *supervisor) restartCore(profile []byte, killSwitch bool) error {
	config, err := restoreCoreConfig(profile, killSwitch)
	if err != nil {
		s.setStatus(statusError, errCodeInvalidConfig)
		return err
	}
	return s.startCore(config, false, nil)
}

func (s *supervisor) startCore(config map[string]any, announce bool, beforeConnected func() error) error {
	s.stateMu.Lock()
	ksEnabled := s.killSwitchEnabled
	s.stateMu.Unlock()
	profile, err := json.Marshal(config)
	if err != nil {
		s.setStatus(statusError, errCodeInvalidConfig)
		return errInvalidConfig
	}
	if !fileExists(s.corePath) {
		s.setStatus(statusError, "core_not_found")
		return errNoCore
	}
	port, err := s.pickPort()
	if err != nil {
		s.setStatus(statusError, errCodeStartFailed)
		return errStartFailed
	}
	secret, err := newToken()
	if err != nil {
		s.setStatus(statusError, errCodeStartFailed)
		return errStartFailed
	}
	runtimeConfig := maps.Clone(config)
	runtimeConfig["experimental"] = map[string]any{
		"clash_api": map[string]any{
			"external_controller": fmt.Sprintf("%s:%d", clashHost, port),
			"secret":              secret,
		},
	}
	payload, err := json.Marshal(runtimeConfig)
	if err != nil {
		s.setStatus(statusError, errCodeStartFailed)
		return errStartFailed
	}

	if announce {
		s.setStatus(statusConnecting, "")
	}
	tunAlias, allowLAN := extractTunPolicy(config)
	s.stateMu.Lock()
	s.tunAlias = tunAlias
	s.allowLAN = allowLAN
	s.coreError = ""
	s.stateMu.Unlock()

	if ksEnabled && s.killSwitch != nil {
		if ksErr := s.killSwitch.Arm(s.corePath, tunAlias, allowLAN); ksErr != nil {
			s.setStatus(statusError, errCodeStartFailed)
			return errStartFailed
		}
	}

	process, err := s.start(s.corePath, payload)
	if err != nil {
		if errors.Is(err, errNoCore) || errors.Is(err, errUntrustedCore) {
			s.setStatus(statusError, "core_not_found")
			return err
		}
		s.appendCoreLog("error: core start failed")
		code := errCodeStartFailed
		if ksEnabled && s.killSwitch != nil && s.killSwitch.IsArmed() {
			code = errCodeKillSwitch
		}
		s.setStatus(statusError, code)
		return errStartFailed
	}
	s.stateMu.Lock()
	s.current, s.port, s.secret = process, port, secret
	s.stateMu.Unlock()
	if logProc, ok := process.(logStreamProcess); ok {
		go s.consumeLogs(logProc)
	}
	go s.watch(process)

	if !s.waitReady(process, port, secret) {
		s.stopCore()
		s.appendCoreLog("error: core failed to become ready")
		code := errCodeStartFailed
		if ksEnabled && s.killSwitch != nil && s.killSwitch.IsArmed() {
			code = errCodeKillSwitch
		}
		s.setStatus(statusError, code)
		return errStartFailed
	}
	if ksEnabled {
		if err := s.refreshKillSwitchTun(tunAlias); err != nil {
			return err
		}
	}
	if beforeConnected != nil {
		if err := beforeConnected(); err != nil {
			return err
		}
	}
	if !s.markConnected(process, announce) {
		return errStartFailed
	}
	s.stateMu.Lock()
	s.lastConfig = profile
	s.stateMu.Unlock()
	return nil
}

// activeRuleSetPaths возвращает `.srs`-пути текущей сессии: эти копии
// свипка обязана оставлять на месте для wake и откката.
func (s *supervisor) activeRuleSetPaths() []string {
	s.stateMu.Lock()
	raw := s.lastConfig
	s.stateMu.Unlock()
	if len(raw) == 0 {
		return nil
	}
	var config map[string]any
	if json.Unmarshal(raw, &config) != nil {
		return nil
	}
	return ruleSetPaths(config)
}

// sweepRuleSetStore чистит хранилище копий, не трогая активную сессию.
func (s *supervisor) sweepRuleSetStore() {
	sweepRuleSetStore(s.activeRuleSetPaths()...)
}

func (s *supervisor) refreshKillSwitchTun(tunAlias string) error {
	if s.killSwitch != nil && s.killSwitch.RefreshTun(tunAlias) != nil {
		s.stopCore()
		s.appendCoreLog("error: kill switch tunnel interface could not be refreshed")
		s.setStatus(statusError, errCodeKillSwitch)
		return errKillSwitchActive
	}
	return nil
}
