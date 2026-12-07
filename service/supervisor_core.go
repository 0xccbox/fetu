package main

import (
	"bufio"
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"io"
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
	ctx, cancel := context.WithTimeout(context.Background(), coreCheckTimeout)
	defer cancel()
	cmd := exec.CommandContext(ctx, corePath, "check", "-c", "stdin")
	cmd.Dir = filepath.Dir(corePath)
	cmd.Stdin = bytes.NewReader(config)
	configureCmd(cmd)
	if err := cmd.Run(); err != nil {
		return errInvalidConfig
	}
	return nil
}

func (p *execProcess) Done() <-chan struct{} { return p.done }
func (p *execProcess) Lines() <-chan string  { return p.lines }

// startExec запускает sing-box: конфиг идёт в stdin и не касается диска.
func startExec(corePath string, config []byte) (coreProcess, error) {
	cmd := exec.Command(corePath, "run", "-c", "stdin")
	cmd.Dir = filepath.Dir(corePath)
	cmd.Stdin = bytes.NewReader(config)
	stdoutPipe, _ := cmd.StdoutPipe()
	stderrPipe, _ := cmd.StderrPipe()
	configureCmd(cmd)
	if err := cmd.Start(); err != nil {
		return nil, fmt.Errorf("start core: %w", err)
	}
	afterStart(cmd)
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
				select {
				case process.lines <- scanner.Text():
				default:
				}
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

var (
	coreLogAnsiRe       = regexp.MustCompile(`\x1b\[[0-9;]*[A-Za-z]`)
	coreLogURLRe        = regexp.MustCompile(`(?i)(?:https?|wss?|quic|h3|tls|vpn|vless|vmess|hysteria2|hy2|tuic|ss|ssr|anytls|trojan|wg|awg|socks5?)://[^\s"'<>\)\]]+`)
	coreLogUUIDRe       = regexp.MustCompile(`\b[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}\b`)
	coreLogJsonSecretRe = regexp.MustCompile(`(?i)"(password|passwd|pass|secret|token|auth|api_?key|private_?key|public_?key|short_?id|uuid|obfs-password|credential|authorization)"\s*:\s*"[^"]*"`)
	coreLogBearerRe     = regexp.MustCompile(`(?i)(?:authorization\s*[:=]\s*)?(?:bearer|basic)\s+[^\s,;'"\)\]]+`)
	coreLogSecretRe     = regexp.MustCompile(`(?i)\b(password|passwd|pass|secret|token|key|uuid|private_?key|public_?key|short_?id)\b\s*[:=]\s*[^\s,;[\]"']+`)
	coreLogEmailRe      = regexp.MustCompile(`[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+`)
	coreLogIPv6BrRe     = regexp.MustCompile(`\[(?:[0-9a-fA-F:]*::[0-9a-fA-F:]*|(?:[0-9a-fA-F]{1,4}:){3,7}[0-9a-fA-F]{1,4})\](?::\d{1,5})?`)
	coreLogIPv4Re       = regexp.MustCompile(`\b(?:\d{1,3}\.){3}\d{1,3}(?::\d{1,5})?\b`)
	coreLogIPv6BarRe    = regexp.MustCompile(`(^|[^\w:])(?:(?:[0-9a-fA-F]{1,4}:){3,7}[0-9a-fA-F]{1,4}|(?:[0-9a-fA-F]{1,4}:){1,7}:[0-9a-fA-F:]*|::[0-9a-fA-F:]*)(?::\d{1,5})?`)
	coreLogDomainRe     = regexp.MustCompile(`\b(?:[a-zA-Z0-9-]+\.)+[a-zA-Z]{2,}(?::\d{1,5})?\b`)
)

// sanitizeCoreLogLine очищает warn/error/fatal строки ядра от IP, доменов, URL и секретов (правило 16).
func sanitizeCoreLogLine(line string) string {
	trimmed := strings.TrimSpace(line)
	if trimmed == "" {
		return ""
	}
	lower := strings.ToLower(trimmed)
	important := strings.Contains(lower, "warn") ||
		strings.Contains(lower, "error") ||
		strings.Contains(lower, "fatal") ||
		strings.Contains(lower, "panic") ||
		strings.Contains(lower, "failed")
	if !important {
		return ""
	}
	clean := coreLogAnsiRe.ReplaceAllString(trimmed, " ")
	clean = coreLogURLRe.ReplaceAllString(clean, "[url]")
	clean = coreLogUUIDRe.ReplaceAllString(clean, "[id]")
	clean = coreLogJsonSecretRe.ReplaceAllString(clean, `"$1":"[redacted]"`)
	clean = coreLogBearerRe.ReplaceAllString(clean, "[redacted]")
	clean = coreLogSecretRe.ReplaceAllString(clean, "$1=[redacted]")
	clean = coreLogEmailRe.ReplaceAllString(clean, "[email]")
	clean = coreLogIPv6BrRe.ReplaceAllString(clean, "[ipv6]")
	clean = coreLogIPv4Re.ReplaceAllString(clean, "[ip]")
	clean = coreLogIPv6BarRe.ReplaceAllString(clean, "${1}[ipv6]")
	clean = coreLogDomainRe.ReplaceAllStringFunc(clean, func(m string) string {
		lm := strings.ToLower(m)
		if strings.HasSuffix(lm, ".exe") ||
			strings.HasSuffix(lm, ".srs") ||
			strings.HasSuffix(lm, ".dll") ||
			strings.HasSuffix(lm, ".so") ||
			strings.HasSuffix(lm, ".json") {
			return m
		}
		return "[host]"
	})
	clean = strings.Join(strings.Fields(clean), " ")
	if clean == "" {
		return ""
	}
	runes := []rune(clean)
	if len(runes) > 220 {
		return string(runes[:219]) + "…"
	}
	return clean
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

var clashClient = &http.Client{Timeout: readyRequestLimit}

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

func clashReady(port int, secret string) bool {
	response, err := clashGet(port, secret, "/version")
	if err != nil {
		return false
	}
	defer response.Body.Close()
	return response.StatusCode == http.StatusOK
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
	if json.NewDecoder(response.Body).Decode(&body) != nil {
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
	if proc == nil || s.resetConns == nil {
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
		if s.ready(port, secret) {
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

// snapshot — состояние для клиента.
type snapshot struct {
	Status              string `json:"status"`
	Error               string `json:"error,omitempty"`
	DownloadBytes       int64  `json:"downloadBytes"`
	UploadBytes         int64  `json:"uploadBytes"`
	DurationSeconds     int64  `json:"durationSeconds,omitempty"`
	KillSwitchEnabled   bool   `json:"killSwitchEnabled"`
	KillSwitchActive    bool   `json:"killSwitchActive"`
	KillSwitchSupported bool   `json:"killSwitchSupported"`
	CoreError           string `json:"coreError,omitempty"`
	CoreErrorSeq        int64  `json:"coreErrorSeq,omitempty"`
}

func (s *supervisor) snapshot() snapshot {
	s.stateMu.Lock()
	ksArmed := s.killSwitch != nil && s.killSwitch.IsArmed()
	var durationSec int64
	if s.status == statusConnected && !s.connectedAt.IsZero() {
		if sec := int64(time.Since(s.connectedAt).Seconds()); sec > 0 {
			durationSec = sec
		}
	}
	result := snapshot{
		Status:              s.status,
		Error:               s.errCode,
		DurationSeconds:     durationSec,
		KillSwitchEnabled:   s.killSwitchEnabled,
		KillSwitchActive:    ksArmed,
		KillSwitchSupported: s.killSwitchSupported(),
		CoreError:           s.coreError,
		CoreErrorSeq:        s.coreErrorSeq,
	}
	running := s.current != nil
	port, secret := s.port, s.secret
	s.stateMu.Unlock()
	if running {
		if download, upload, ok := fetchTotals(port, secret); ok {
			result.DownloadBytes, result.UploadBytes = download, upload
		}
	}
	return result
}
