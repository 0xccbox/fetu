package main

import (
	"bytes"
	"encoding/json"
	"errors"
	"fmt"
	"net"
	"net/http"
	"os"
	"os/exec"
	"path/filepath"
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

	coreStartTimeout   = 20 * time.Second
	coreStopTimeout    = 5 * time.Second
	readyPollInterval  = 300 * time.Millisecond
	readyRequestLimit  = 2 * time.Second
	clashHost          = "127.0.0.1"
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

// startFunc запускает ядро [corePath], передавая конфиг через stdin.
type startFunc func(corePath string, config []byte) (coreProcess, error)

// execProcess — настоящий процесс sing-box.
type execProcess struct {
	cmd  *exec.Cmd
	done chan struct{}
}

func (p *execProcess) Kill() error {
	if p.cmd.Process == nil {
		return nil
	}
	return p.cmd.Process.Kill()
}

func (p *execProcess) Done() <-chan struct{} { return p.done }

// startExec запускает sing-box: конфиг идёт в stdin и не касается диска.
func startExec(corePath string, config []byte) (coreProcess, error) {
	cmd := exec.Command(corePath, "run", "-c", "stdin")
	cmd.Dir = filepath.Dir(corePath)
	cmd.Stdin = bytes.NewReader(config)
	configureCmd(cmd)
	if err := cmd.Start(); err != nil {
		return nil, fmt.Errorf("start core: %w", err)
	}
	afterStart(cmd)
	process := &execProcess{cmd: cmd, done: make(chan struct{})}
	go func() {
		_ = cmd.Wait()
		close(process.done)
	}()
	return process, nil
}

// supervisor управляет жизненным циклом ядра. Операции сериализуются (правило 8).
type supervisor struct {
	corePath string
	start    startFunc
	pickPort func() (int, error)
	ready    func(port int, secret string) bool
	timeout  time.Duration

	opMu sync.Mutex // сериализация connect/reload/disconnect

	stateMu sync.Mutex
	status  string
	errCode string
	current coreProcess
	port    int
	secret  string
}

func newSupervisor(corePath string) *supervisor {
	return &supervisor{
		corePath: corePath,
		start:    startExec,
		pickPort: pickFreePort,
		ready:    clashReady,
		timeout:  coreStartTimeout,
		status:   statusDisconnected,
	}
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
	s.stateMu.Unlock()
}

// connect запускает ядро с конфигурацией [raw].
func (s *supervisor) connect(raw []byte) error {
	s.opMu.Lock()
	defer s.opMu.Unlock()
	if s.hasProcess() {
		return errAlreadyConnected
	}
	return s.startCore(raw, true)
}

// reload заменяет ядро новой конфигурацией внутри мьютекса.
func (s *supervisor) reload(raw []byte) error {
	s.opMu.Lock()
	defer s.opMu.Unlock()
	if !s.hasProcess() {
		return errNotConnected
	}
	// Конфиг проверяется до остановки работающего туннеля.
	if _, err := validateConfig(raw); err != nil {
		return err
	}
	s.stopCore()
	return s.startCore(raw, false)
}

// disconnect останавливает ядро.
func (s *supervisor) disconnect() {
	s.opMu.Lock()
	defer s.opMu.Unlock()
	s.stopCore()
	s.setStatus(statusDisconnected, "")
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
	process, err := s.start(s.corePath, payload)
	if err != nil {
		s.setStatus(statusError, errCodeStartFailed)
		return errStartFailed
	}
	s.stateMu.Lock()
	s.current, s.port, s.secret = process, port, secret
	s.stateMu.Unlock()
	go s.watch(process)

	if !s.waitReady(process, port, secret) {
		s.stopCore()
		s.setStatus(statusError, errCodeStartFailed)
		return errStartFailed
	}
	s.setStatus(statusConnected, "")
	return nil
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
	s.stateMu.Lock()
	defer s.stateMu.Unlock()
	if s.current == process {
		s.current = nil
		s.status, s.errCode = statusError, errCodeCoreExited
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
	Status        string `json:"status"`
	Error         string `json:"error,omitempty"`
	DownloadBytes int64  `json:"downloadBytes"`
	UploadBytes   int64  `json:"uploadBytes"`
}

func (s *supervisor) snapshot() snapshot {
	s.stateMu.Lock()
	result := snapshot{Status: s.status, Error: s.errCode}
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
