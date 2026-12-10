package main

import (
	"sync"
	"time"
)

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

func (s *supervisor) markConnected(process coreProcess, fresh bool) bool {
	s.stateMu.Lock()
	if s.current != process {
		s.stateMu.Unlock()
		return false
	}
	s.status, s.errCode = statusConnected, ""
	if fresh || s.connectedAt.IsZero() {
		s.connectedAt = time.Now()
	}
	s.stateMu.Unlock()
	s.events.notify()
	return true
}

func (s *supervisor) hasProcess() bool {
	s.stateMu.Lock()
	defer s.stateMu.Unlock()
	return s.current != nil
}

func (s *supervisor) consumeLogs(process logStreamProcess) {
	for line := range process.Lines() {
		code := classifyCoreLogLine(line)
		if code == "" {
			continue
		}
		s.stateMu.Lock()
		s.appendCoreLogLocked(code)
		s.coreError = code
		s.coreErrorSeq++
		s.stateMu.Unlock()
		s.events.notify()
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

// snapshot — состояние для клиента.
type snapshot struct {
	Status              string `json:"status"`
	CoreName            string `json:"coreName"`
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
	ksSupported := s.killSwitchSupported()
	if s.coreName == serviceShoesCore && s.shoesFirewall != nil {
		ksArmed = s.shoesFirewall.IsArmed()
		ksSupported = s.shoesFirewall.Available()
	}
	var durationSec int64
	if s.status == statusConnected && !s.connectedAt.IsZero() {
		if sec := int64(time.Since(s.connectedAt).Seconds()); sec > 0 {
			durationSec = sec
		}
	}
	result := snapshot{
		Status:              s.status,
		CoreName:            s.coreName,
		Error:               s.errCode,
		DurationSeconds:     durationSec,
		KillSwitchEnabled:   s.killSwitchEnabled,
		KillSwitchActive:    ksArmed,
		KillSwitchSupported: ksSupported,
		CoreError:           s.coreError,
		CoreErrorSeq:        s.coreErrorSeq,
	}
	process := s.current
	port, secret := s.port, s.secret
	s.stateMu.Unlock()
	if shoes, ok := process.(*desktopShoesSession); ok {
		result.DownloadBytes, result.UploadBytes = shoes.TrafficTotals()
	} else if process != nil && port != 0 && ownsCoreListener(process, port) {
		if download, upload, ok := s.metrics.get(port, secret); ok {
			result.DownloadBytes, result.UploadBytes = download, upload
		}
	}
	return result
}

// metricsCache объединяет запросы метрик от /state и всех подписчиков /events.
type metricsCache struct {
	mu               sync.Mutex
	secret           string
	until            time.Time
	download, upload int64
	ok               bool
}

func (m *metricsCache) get(port int, secret string) (int64, int64, bool) {
	m.mu.Lock()
	defer m.mu.Unlock()
	if m.secret != secret || !time.Now().Before(m.until) {
		m.download, m.upload, m.ok = fetchTotals(port, secret)
		m.secret = secret
		m.until = time.Now().Add(sseMetricsInterval)
	}
	return m.download, m.upload, m.ok
}
