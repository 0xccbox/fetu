package main

import (
	"encoding/json"
	"errors"
	"fmt"
	"net"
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

	errCodeStartFailed   = "start_failed"
	errCodeCoreExited    = "core_exited"
	errCodeKillSwitch    = "kill_switch_active"
	errCodeInvalidConfig = "invalid_config"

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
	errKillSwitchActive = errors.New(errCodeKillSwitch)
	errServiceStopping  = errors.New("service_stopping")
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
	corePath      string
	shoesFirewall shoesFirewall
	shoesSession  *desktopShoesSession
	start         startFunc
	check         checkFunc
	pickPort      func() (int, error)
	ready         func(port int, secret string) bool
	resetConns    func(port int, secret string) bool
	timeout       time.Duration
	killSwitch    killSwitchManager
	prober        netProber
	events        *eventHub
	metrics       metricsCache

	opMu     sync.Mutex // сериализация connect/reload/disconnect/wake
	stopping bool

	stateMu           sync.Mutex
	status            string
	coreName          string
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
	sup := &supervisor{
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
		coreName:   serviceSingBoxCore,
		tunAlias:   defaultTunAlias,
		allowLAN:   false,
	}
	sup.shoesFirewall = newShoesFirewall(sup.killSwitch)
	return sup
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

// prepareCheckedConfig готовит один профиль для check и последующего запуска.
func (s *supervisor) prepareCheckedConfig(raw []byte, killSwitch bool) (map[string]any, error) {
	config, err := prepareCoreConfig(raw, killSwitch)
	if err != nil || s.check == nil {
		return config, err
	}
	payload, err := json.Marshal(config)
	if err != nil {
		return nil, errInvalidConfig
	}
	if err := s.check(s.corePath, payload); err != nil {
		if errors.Is(err, errNoCore) || errors.Is(err, errUntrustedCore) || errors.Is(err, errStartFailed) {
			return nil, err
		}
		return nil, errInvalidConfig
	}
	return config, nil
}

// connect запускает ядро с конфигурацией [raw].
func (s *supervisor) connect(raw []byte) error {
	return s.connectWithOptions(raw, nil)
}

// connectWithOptions запускает ядро с необязательным флагом Kill Switch.
func (s *supervisor) connectWithOptions(raw []byte, killSwitch *bool) error {
	s.opMu.Lock()
	defer s.opMu.Unlock()
	if s.stopping {
		return errServiceStopping
	}
	if s.hasProcess() {
		return errAlreadyConnected
	}
	s.stateMu.Lock()
	leavingShoes := s.coreName == serviceShoesCore
	enabled := s.killSwitchEnabled || leavingShoes
	s.stateMu.Unlock()
	if killSwitch != nil {
		enabled = *killSwitch
	}
	config, err := s.prepareCheckedConfig(raw, enabled)
	if err != nil {
		return err
	}
	if leavingShoes {
		if err := s.leaveShoesLocked(killSwitch); err != nil {
			return err
		}
	}
	s.stateMu.Lock()
	s.coreName = serviceSingBoxCore
	s.stateMu.Unlock()
	if killSwitch != nil {
		if *killSwitch && !s.killSwitchSupported() {
			return errKillSwitchUnsupported
		}
		if !*killSwitch {
			if err := s.disarmKillSwitch(); err != nil {
				return err
			}
		}
		s.stateMu.Lock()
		s.killSwitchEnabled = *killSwitch
		s.stateMu.Unlock()
	}
	err = s.startCore(config, true, nil)
	if err == nil {
		s.sweepRuleSetStore()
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
	return s.reloadLocked(raw, killSwitch)
}

// reloadLocked выполняет reload; вызывающий уже держит opMu.
func (s *supervisor) reloadLocked(raw []byte, killSwitch *bool) error {
	if s.stopping {
		return errServiceStopping
	}
	if s.activeCoreName() == serviceShoesCore || !s.hasProcess() {
		return errNotConnected
	}
	s.stateMu.Lock()
	prevConfig := s.lastConfig
	prevKS := s.killSwitchEnabled
	prevConnectedAt := s.connectedAt
	alias, allowLAN := s.tunAlias, s.allowLAN
	s.stateMu.Unlock()
	nextKS := prevKS
	if killSwitch != nil {
		nextKS = *killSwitch
	}
	// Конфиг полностью валидируется и проверяется до остановки работающего туннеля.
	config, err := s.prepareCheckedConfig(raw, nextKS)
	if err != nil {
		return err
	}
	if killSwitch != nil && nextKS && !s.killSwitchSupported() {
		return errKillSwitchUnsupported
	}

	s.stateMu.Lock()
	s.killSwitchEnabled = nextKS
	s.stateMu.Unlock()

	// Включение Kill Switch взводит WFP до остановки старого ядра: между
	// исчезновением TUN и новой блокировкой не остаётся окна утечки.
	if nextKS && !prevKS {
		if err := s.killSwitch.Arm(s.corePath, alias, allowLAN); err != nil {
			s.stateMu.Lock()
			s.killSwitchEnabled = prevKS
			s.stateMu.Unlock()
			return err
		}
	}
	s.stopCore()
	var beforeConnected func() error
	if !nextKS && prevKS {
		beforeConnected = s.disarmKillSwitch
	}
	err = s.startCore(config, false, beforeConnected)
	if err != nil {
		s.stopCore()
		s.stateMu.Lock()
		s.killSwitchEnabled = prevKS
		s.stateMu.Unlock()
		if !prevKS {
			if disarmErr := s.disarmKillSwitch(); disarmErr != nil {
				return disarmErr
			}
		}
		if len(prevConfig) > 0 {
			if rollbackErr := s.restartCore(prevConfig, prevKS); rollbackErr == nil {
				// Счётчик длительности переживает неудачный reload.
				s.stateMu.Lock()
				if !prevConnectedAt.IsZero() {
					s.connectedAt = prevConnectedAt
				}
				s.stateMu.Unlock()
				if errors.Is(err, errKillSwitchActive) {
					return errStartFailed
				}
			}
		}
		return err
	}
	s.sweepRuleSetStore()
	s.events.notify()
	return nil
}

// handleWake сбрасывает зависшие сокеты после пробуждения ОС или перезапускает ядро
// на последнем рабочем конфиге.
func (s *supervisor) handleWake() error {
	s.opMu.Lock()
	defer s.opMu.Unlock()
	if s.stopping {
		return errServiceStopping
	}
	s.stateMu.Lock()
	proc := s.current
	port := s.port
	secret := s.secret
	lastCfg := append([]byte(nil), s.lastConfig...)
	ksEnabled, alias, coreName := s.killSwitchEnabled, s.tunAlias, s.coreName
	s.stateMu.Unlock()
	if coreName == serviceShoesCore {
		if len(lastCfg) == 0 {
			return errNotConnected
		}
		if proc == nil {
			return s.connectShoesLocked(lastCfg, nil)
		}
		return s.reloadShoesLocked(lastCfg, nil)
	}

	if proc == nil {
		if len(lastCfg) == 0 {
			return errNotConnected
		}
		return s.restartCore(lastCfg, ksEnabled)
	}
	if s.resetConns != nil && ownsCoreListener(proc, port) && s.resetConns(port, secret) && s.ready(port, secret) {
		if ksEnabled {
			if err := s.refreshKillSwitchTun(alias); err != nil {
				return err
			}
		}
		s.events.notify()
		return nil
	}
	if len(lastCfg) == 0 {
		return errStartFailed
	}
	s.stopCore()
	return s.restartCore(lastCfg, ksEnabled)
}

// setKillSwitch переключает WFP у работающего туннеля. Параметр strict_route
// sing-box читает при следующем создании интерфейса.
func (s *supervisor) setKillSwitch(enabled bool) error {
	s.opMu.Lock()
	defer s.opMu.Unlock()
	if s.stopping {
		return errServiceStopping
	}
	if s.activeCoreName() == serviceShoesCore {
		return s.setShoesKillSwitchLocked(enabled)
	}
	if enabled && !s.killSwitchSupported() {
		return errKillSwitchUnsupported
	}
	s.stateMu.Lock()
	alias, allowLAN := s.tunAlias, s.allowLAN
	wasError := s.status == statusError
	s.stateMu.Unlock()

	if enabled {
		if err := s.killSwitch.Arm(s.corePath, alias, allowLAN); err != nil {
			return err
		}
	} else if err := s.disarmKillSwitch(); err != nil {
		return err
	}
	s.stateMu.Lock()
	s.killSwitchEnabled = enabled
	s.stateMu.Unlock()
	if !enabled && wasError {
		s.stopCore()
		s.setStatus(statusDisconnected, "")
		return nil
	}
	if enabled && s.hasProcess() {
		if err := s.refreshKillSwitchTun(alias); err != nil {
			return err
		}
	}
	s.events.notify()
	return nil
}

func (s *supervisor) disarmKillSwitch() error {
	if s.killSwitch != nil && s.killSwitch.IsArmed() {
		if err := s.killSwitch.Disarm(); err != nil {
			s.appendCoreLog("error: kill switch could not be disarmed")
			s.setStatus(statusError, errCodeKillSwitch)
			return errKillSwitchActive
		}
	}
	return nil
}

// holdKillSwitch ставит WFP-блокировку до остановки неисправного ядра.
func (s *supervisor) holdKillSwitch() error {
	s.opMu.Lock()
	defer s.opMu.Unlock()
	if s.stopping {
		return errServiceStopping
	}
	if s.activeCoreName() == serviceShoesCore {
		return s.holdShoesLocked()
	}
	if !s.killSwitchSupported() {
		return errKillSwitchUnsupported
	}
	s.stateMu.Lock()
	alias, allowLAN := s.tunAlias, s.allowLAN
	s.stateMu.Unlock()
	if err := s.killSwitch.Arm(s.corePath, alias, allowLAN); err != nil {
		return err
	}
	s.stopCore()
	s.stateMu.Lock()
	s.killSwitchEnabled = true
	s.stateMu.Unlock()
	s.setStatus(statusError, errCodeKillSwitch)
	return nil
}

// disconnect останавливает ядро и возвращает ошибку, если блокировка осталась активна.
func (s *supervisor) disconnect() error {
	s.opMu.Lock()
	defer s.opMu.Unlock()
	return s.disconnectLocked()
}

func (s *supervisor) shutdown() error {
	s.opMu.Lock()
	defer s.opMu.Unlock()
	s.stopping = true
	return s.disconnectLocked()
}

func (s *supervisor) disconnectLocked() error {
	if s.activeCoreName() == serviceShoesCore {
		return s.disconnectShoesLocked()
	}
	s.stopCore()
	s.stateMu.Lock()
	s.coreError = ""
	s.lastConfig = nil
	s.stateMu.Unlock()
	if err := s.disarmKillSwitch(); err != nil {
		return err
	}
	s.setStatus(statusDisconnected, "")
	return nil
}
