package main

import (
	"encoding/json"
	"errors"
	"fmt"
	"net"
	"os"
	"sync"
	"time"
)

// Коды состояния, которые видит клиент. Тексты ошибок ядра наружу не уходят
// (они могут содержать адреса назначения).
const (
	statusDisconnected = "disconnected"
	statusConnecting   = "connecting"
	statusConnected    = "connected"
	statusError        = "error"

	errCodeStartFailed = "start_failed"
	errCodeCoreExited  = "core_exited"
	errCodeKillSwitch  = "kill_switch_active"

	coreStartTimeout   = 20 * time.Second
	coreStopTimeout    = 5 * time.Second
	readyPollInterval  = 300 * time.Millisecond
	readyRequestLimit  = 2 * time.Second
	clashHost          = "127.0.0.1"
	defaultTunAlias    = "FetuVPN"
	coreLogLevel       = "warn"
	secretBytesLen     = 24
	trafficRequestPath = "/connections"
)

// Ошибки операций.
var (
	errAlreadyConnected = errors.New("already_connected")
	errNotConnected     = errors.New("not_connected")
	errStartFailed      = errors.New(errCodeStartFailed)
)

// coreProcess — запущенное ядро (интерфейс нужен для тестов).
type coreProcess interface {
	Kill() error
	Done() <-chan struct{}
}

// logStreamProcess — необязательный поток логов реального процесса ядра.
type logStreamProcess interface {
	Lines() <-chan string
}

// startFunc запускает ядро [corePath], передавая конфиг через stdin.
type startFunc func(corePath string, config []byte) (coreProcess, error)

// checkFunc проверяет конфиг перед остановкой работающего ядра.
type checkFunc func(corePath string, config []byte) error

// supervisor управляет жизненным циклом ядра. Операции сериализуются (правило 8).
type supervisor struct {
	corePath   string
	start      startFunc
	check      checkFunc
	pickPort   func() (int, error)
	ready      func(port int, secret string) bool
	resetConns func(port int, secret string) bool
	timeout    time.Duration
	killSwitch killSwitchManager
	prober     netProber
	events     *eventHub

	opMu sync.Mutex // сериализация connect/reload/disconnect/wake

	stateMu           sync.Mutex
	status            string
	errCode           string
	current           coreProcess
	port              int
	secret            string
	lastConfig        []byte
	killSwitchEnabled bool
	tunAlias          string
	allowLAN          bool
	coreError         string
	coreErrorSeq      int64
	coreLogs          []string
	connectedAt       time.Time
}

func newSupervisor(corePath string) *supervisor {
	return &supervisor{
		corePath:   corePath,
		start:      startExec,
		check:      checkExec,
		pickPort:   pickFreePort,
		ready:      clashReady,
		resetConns: clashResetConnections,
		timeout:    coreStartTimeout,
		killSwitch: newPlatformKillSwitch(),
		prober:     newPlatformProber(),
		events:     newEventHub(),
		status:     statusDisconnected,
		tunAlias:   defaultTunAlias,
		allowLAN:   false,
	}
}

func (s *supervisor) killSwitchSupported() bool {
	return s.killSwitch != nil && s.killSwitch.Supported()
}

func pickFreePort() (int, error) {
	listener, err := net.Listen("tcp", net.JoinHostPort(clashHost, "0"))
	if err != nil {
		return 0, fmt.Errorf("pick port: %w", err)
	}
	defer listener.Close()
	return listener.Addr().(*net.TCPAddr).Port, nil
}

func (s *supervisor) setStatus(status, code string) {
	s.stateMu.Lock()
	s.status, s.errCode = status, code
	if status != statusConnected {
		s.connectedAt = time.Time{}
	} else if s.connectedAt.IsZero() {
		s.connectedAt = time.Now()
	}
	s.stateMu.Unlock()
	s.events.notify()
}

func (s *supervisor) markConnected(fresh bool) {
	s.stateMu.Lock()
	s.status, s.errCode = statusConnected, ""
	if fresh || s.connectedAt.IsZero() {
		s.connectedAt = time.Now()
	}
	s.stateMu.Unlock()
	s.events.notify()
}

// connect запускает ядро с конфигурацией [raw].
func (s *supervisor) connect(raw []byte) error {
	return s.connectWithOptions(raw, nil)
}

// connectWithOptions запускает ядро с необязательным флагом Kill Switch.
func (s *supervisor) connectWithOptions(raw []byte, killSwitch *bool) error {
	s.opMu.Lock()
	defer s.opMu.Unlock()
	if s.hasProcess() {
		return errAlreadyConnected
	}
	if _, err := validateConfig(raw); err != nil {
		return err
	}
	if s.check != nil {
		if err := s.check(s.corePath, raw); err != nil {
			return errInvalidConfig
		}
	}
	if killSwitch != nil {
		if *killSwitch && !s.killSwitchSupported() {
			return errKillSwitchUnsupported
		}
		s.stateMu.Lock()
		s.killSwitchEnabled = *killSwitch
		s.stateMu.Unlock()
		if !*killSwitch && s.killSwitch != nil {
			_ = s.killSwitch.Disarm()
		}
	}
	err := s.startCore(raw, true)
	if err == nil {
		s.stateMu.Lock()
		s.lastConfig = append([]byte(nil), raw...)
		s.stateMu.Unlock()
	}
	return err
}

// reload заменяет ядро новой конфигурацией внутри мьютекса.
func (s *supervisor) reload(raw []byte) error {
	return s.reloadWithOptions(raw, nil)
}

// reloadWithOptions заменяет ядро с необязательным обновлением Kill Switch.
func (s *supervisor) reloadWithOptions(raw []byte, killSwitch *bool) error {
	s.opMu.Lock()
	defer s.opMu.Unlock()
	if !s.hasProcess() {
		return errNotConnected
	}
	// Конфиг полностью валидируется и проверяется до остановки работающего туннеля.
	if _, err := validateConfig(raw); err != nil {
		return err
	}
	if s.check != nil {
		if err := s.check(s.corePath, raw); err != nil {
			return errInvalidConfig
		}
	}
	if killSwitch != nil && *killSwitch && !s.killSwitchSupported() {
		return errKillSwitchUnsupported
	}

	s.stateMu.Lock()
	prevConfig := append([]byte(nil), s.lastConfig...)
	prevKS := s.killSwitchEnabled
	if killSwitch != nil {
		s.killSwitchEnabled = *killSwitch
	}
	s.stateMu.Unlock()

	s.stopCore()
	err := s.startCore(raw, false)
	if err != nil {
		if len(prevConfig) > 0 {
			s.stateMu.Lock()
			s.killSwitchEnabled = prevKS
			s.stateMu.Unlock()
			_ = s.startCore(prevConfig, false)
		}
		return err
	}
	s.stateMu.Lock()
	s.lastConfig = append([]byte(nil), raw...)
	s.stateMu.Unlock()
	if killSwitch != nil && !*killSwitch && s.killSwitch != nil {
		_ = s.killSwitch.Disarm()
	}
	s.events.notify()
	return nil
}

// handleWake сбрасывает зависшие сокеты после пробуждения ОС или перезапускает ядро
// на последнем рабочем конфиге.
func (s *supervisor) handleWake() error {
	s.opMu.Lock()
	defer s.opMu.Unlock()
	s.stateMu.Lock()
	proc := s.current
	port := s.port
	secret := s.secret
	lastCfg := append([]byte(nil), s.lastConfig...)
	s.stateMu.Unlock()

	if proc == nil {
		if len(lastCfg) == 0 {
			return errNotConnected
		}
		return s.startCore(lastCfg, false)
	}
	if s.resetConns != nil && s.resetConns(port, secret) && s.ready(port, secret) {
		s.events.notify()
		return nil
	}
	if len(lastCfg) == 0 {
		return errStartFailed
	}
	s.stopCore()
	return s.startCore(lastCfg, false)
}

// setKillSwitch управляет Kill Switch на лету; при выключении из удержания
// после сбоя гасит неисправное ядро, снимает блокировку и переводит в disconnected.
func (s *supervisor) setKillSwitch(enabled bool) error {
	s.opMu.Lock()
	defer s.opMu.Unlock()
	if enabled && !s.killSwitchSupported() {
		return errKillSwitchUnsupported
	}
	s.stateMu.Lock()
	s.killSwitchEnabled = enabled
	alias := s.tunAlias
	allowLAN := s.allowLAN
	wasError := s.status == statusError
	s.stateMu.Unlock()

	if enabled {
		if err := s.killSwitch.Arm(s.corePath, alias, allowLAN); err != nil {
			return err
		}
		s.events.notify()
		return nil
	}
	if wasError {
		s.stopCore()
	}
	if s.killSwitch != nil {
		_ = s.killSwitch.Disarm()
	}
	if wasError {
		s.setStatus(statusDisconnected, "")
		return nil
	}
	s.events.notify()
	return nil
}

// holdKillSwitch гасит неисправное ядро, удерживает WFP-блокировку и ставит `error`.
func (s *supervisor) holdKillSwitch() error {
	s.opMu.Lock()
	defer s.opMu.Unlock()
	if !s.killSwitchSupported() {
		return errKillSwitchUnsupported
	}
	s.stopCore()
	s.stateMu.Lock()
	s.killSwitchEnabled = true
	alias := s.tunAlias
	allowLAN := s.allowLAN
	s.stateMu.Unlock()

	if err := s.killSwitch.Arm(s.corePath, alias, allowLAN); err != nil {
		s.setStatus(statusError, errCodeStartFailed)
		return err
	}
	s.setStatus(statusError, errCodeKillSwitch)
	return nil
}

// disconnect останавливает ядро и гарантированно снимает Kill Switch.
func (s *supervisor) disconnect() {
	s.opMu.Lock()
	defer s.opMu.Unlock()
	s.stopCore()
	if s.killSwitch != nil {
		_ = s.killSwitch.Disarm()
	}
	s.stateMu.Lock()
	s.status = statusDisconnected
	s.errCode = ""
	s.coreError = ""
	s.lastConfig = nil
	s.connectedAt = time.Time{}
	s.stateMu.Unlock()
	s.events.notify()
}

func (s *supervisor) hasProcess() bool {
	s.stateMu.Lock()
	defer s.stateMu.Unlock()
	return s.current != nil
}

func (s *supervisor) startCore(raw []byte, announce bool) error {
	config, err := validateConfig(raw)
	if err != nil {
		return err
	}
	if _, err := os.Stat(s.corePath); err != nil {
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
	config["log"] = map[string]any{"level": coreLogLevel}
	config["experimental"] = map[string]any{
		"clash_api": map[string]any{
			"external_controller": fmt.Sprintf("%s:%d", clashHost, port),
			"secret":              secret,
		},
	}
	payload, err := json.Marshal(config)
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
	ksEnabled := s.killSwitchEnabled
	s.stateMu.Unlock()

	if ksEnabled && s.killSwitch != nil {
		if ksErr := s.killSwitch.Arm(s.corePath, tunAlias, allowLAN); ksErr != nil {
			s.setStatus(statusError, errCodeStartFailed)
			return errStartFailed
		}
	}

	process, err := s.start(s.corePath, payload)
	if err != nil {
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
	if ksEnabled && s.killSwitch != nil {
		_ = s.killSwitch.RefreshTun(tunAlias)
	}
	s.markConnected(announce)
	return nil
}

func (s *supervisor) consumeLogs(process logStreamProcess) {
	for line := range process.Lines() {
		sanitized := sanitizeCoreLogLine(line)
		code := classifyCoreLogLine(line)
		if sanitized == "" && code == "" {
			continue
		}
		notify := false
		s.stateMu.Lock()
		if sanitized != "" {
			s.appendCoreLogLocked(sanitized)
		}
		if code != "" {
			s.coreError = code
			s.coreErrorSeq++
			notify = true
		}
		s.stateMu.Unlock()
		if notify {
			s.events.notify()
		}
	}
}

const maxCoreLogEntries = 60

func (s *supervisor) appendCoreLog(line string) {
	if line == "" {
		return
	}
	s.stateMu.Lock()
	s.appendCoreLogLocked(line)
	s.stateMu.Unlock()
}

func (s *supervisor) appendCoreLogLocked(line string) {
	s.coreLogs = append(s.coreLogs, line)
	if len(s.coreLogs) > maxCoreLogEntries {
		s.coreLogs = s.coreLogs[len(s.coreLogs)-maxCoreLogEntries:]
	}
}

func (s *supervisor) logs() []string {
	s.stateMu.Lock()
	defer s.stateMu.Unlock()
	if len(s.coreLogs) == 0 {
		return []string{}
	}
	out := make([]string, len(s.coreLogs))
	copy(out, s.coreLogs)
	return out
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
