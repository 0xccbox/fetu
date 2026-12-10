package main

import (
	"encoding/hex"
	"errors"
	"net/netip"
	"path/filepath"
	"runtime"
)

const (
	serviceSingBoxCore = "singBox"
	serviceShoesCore   = "shoes"
	wintunAMD64SHA256  = "e5da8447dc2c320edc0fc52fa01885c103de8c118481f683643cacc3220dafce"
	wintunARM64SHA256  = "f7ba89005544be9d85231a9e0d5f23b2d15b3311667e2dad0debd344918a3f80"
)

func desktopWintunDigest() [32]byte {
	var expected [32]byte
	if runtime.GOOS == "windows" {
		var digest string
		switch runtime.GOARCH {
		case "amd64":
			digest = wintunAMD64SHA256
		case "arm64":
			digest = wintunARM64SHA256
		}
		decoded, _ := hex.DecodeString(digest)
		copy(expected[:], decoded)
	}
	return expected
}

func verifyShoesPackage(singBoxPath string) error {
	if err := verifyShoesExecutable(singBoxPath); err != nil {
		return err
	}
	if runtime.GOOS == "windows" {
		expected := desktopWintunDigest()
		if expected == ([32]byte{}) {
			return errNoCore
		}
		path := filepath.Join(filepath.Dir(shoesExecutable(singBoxPath)), "wintun.dll")
		return verifyShoesPlatformFile(singBoxPath, path, expected[:])
	}
	return nil
}

func (s *supervisor) shoesAvailable() bool {
	return s.shoesFirewall != nil && s.shoesFirewall.Available() && verifyShoesPackage(s.corePath) == nil
}

func (s *supervisor) shoesPolicy() shoesSessionPolicy {
	return shoesSessionPolicy{
		wintunHash: desktopWintunDigest(),
		arm: func(peers []netip.Addr) error {
			if err := s.shoesFirewall.Arm(shoesExecutable(s.corePath), peers); err != nil {
				return errKillSwitchActive
			}
			return nil
		},
		refresh: func() error {
			if err := s.shoesFirewall.RefreshTun(); err != nil {
				return errKillSwitchActive
			}
			return nil
		},
	}
}

func (s *supervisor) connectSelected(request connectRequest) error {
	switch request.CoreName {
	case "", serviceSingBoxCore:
		return s.connectWithOptions(request.Config, request.KillSwitch)
	case serviceShoesCore:
		s.opMu.Lock()
		defer s.opMu.Unlock()
		return s.connectShoesLocked(request.Config, request.KillSwitch)
	default:
		return errInvalidConfig
	}
}

func (s *supervisor) reloadSelected(request connectRequest) error {
	switch request.CoreName {
	case "", serviceSingBoxCore:
		return s.reloadWithOptions(request.Config, request.KillSwitch)
	case serviceShoesCore:
		s.opMu.Lock()
		defer s.opMu.Unlock()
		return s.reloadShoesLocked(request.Config, request.KillSwitch)
	default:
		return errInvalidConfig
	}
}

func (s *supervisor) connectShoesLocked(raw []byte, killSwitch *bool) error {
	if s.stopping {
		return errServiceStopping
	}
	if s.hasProcess() {
		return errAlreadyConnected
	}
	if !s.shoesAvailable() {
		return errNoCore
	}
	profile, err := parseShoesDesktopProfile(raw)
	if err != nil {
		return err
	}
	if err := s.stopShoesLocked(); err != nil {
		return err
	}
	s.stateMu.Lock()
	s.coreName = serviceShoesCore
	s.tunAlias, s.allowLAN, s.coreError = defaultTunAlias, false, ""
	if killSwitch != nil {
		s.killSwitchEnabled = *killSwitch
	}
	s.stateMu.Unlock()
	s.setStatus(statusConnecting, "")

	session, err := startDesktopShoes(s.corePath, profile, s.shoesPolicy())
	s.shoesSession = session
	if err != nil {
		code := errCodeStartFailed
		if s.shoesFirewall.IsArmed() {
			code = errCodeKillSwitch
			err = errors.Join(errKillSwitchActive, err)
		}
		s.setStatus(statusError, code)
		return err
	}
	s.stateMu.Lock()
	s.current, s.port, s.secret = session, 0, ""
	s.lastConfig = append([]byte(nil), raw...)
	s.stateMu.Unlock()
	go s.watch(session)
	if !s.markConnected(session, true) {
		return errStartFailed
	}
	return nil
}

func (s *supervisor) reloadShoesLocked(raw []byte, killSwitch *bool) error {
	if s.stopping {
		return errServiceStopping
	}
	s.stateMu.Lock()
	session, ok := s.current.(*desktopShoesSession)
	s.stateMu.Unlock()
	if !ok {
		return errNotConnected
	}
	profile, err := parseShoesDesktopProfile(raw)
	if err != nil {
		return err
	}
	if err := session.reload(profile, s.shoesPolicy()); err != nil {
		return err
	}
	s.stateMu.Lock()
	s.lastConfig = append([]byte(nil), raw...)
	if killSwitch != nil {
		s.killSwitchEnabled = *killSwitch
	}
	s.stateMu.Unlock()
	s.events.notify()
	return nil
}

// stopShoesLocked is also used when a worker has already failed. A cleanup
// error keeps the guard active and lets the next explicit disconnect retry it.
func (s *supervisor) stopShoesLocked() error {
	session := s.shoesSession
	if session == nil {
		return nil
	}
	_ = session.Kill()
	if err := session.waitStop(); err != nil {
		return errKillSwitchActive
	}
	if err := session.cleanup(); err != nil {
		return errKillSwitchActive
	}
	s.shoesSession = nil
	return nil
}

func (s *supervisor) disarmShoesLocked() error {
	if s.shoesFirewall == nil {
		return nil
	}
	if err := s.stopShoesLocked(); err != nil {
		return err
	}
	if err := s.shoesFirewall.Disarm(); err != nil {
		return errKillSwitchActive
	}
	return nil
}

// leaveShoesLocked preserves the active Windows WFP transaction until the
// sing-box policy replaces it. On Linux an explicit disable is needed when
// the requested replacement has no equivalent protection.
func (s *supervisor) leaveShoesLocked(requested *bool) error {
	enabled := true
	if requested != nil {
		enabled = *requested
	}
	if !enabled {
		return s.disarmShoesLocked()
	}
	if !s.killSwitchSupported() {
		return errKillSwitchUnsupported
	}
	if err := s.stopShoesLocked(); err != nil {
		return err
	}
	s.stateMu.Lock()
	s.killSwitchEnabled = true
	s.stateMu.Unlock()
	return nil
}

func (s *supervisor) activeCoreName() string {
	s.stateMu.Lock()
	defer s.stateMu.Unlock()
	return s.coreName
}

func (s *supervisor) disconnectShoesLocked() error {
	s.stateMu.Lock()
	s.current = nil
	s.stateMu.Unlock()
	if err := s.disarmShoesLocked(); err != nil {
		s.setStatus(statusError, errCodeKillSwitch)
		return err
	}
	s.stateMu.Lock()
	s.coreName, s.coreError = serviceSingBoxCore, ""
	s.lastConfig = nil
	s.stateMu.Unlock()
	s.setStatus(statusDisconnected, "")
	return nil
}

func (s *supervisor) setShoesKillSwitchLocked(enabled bool) error {
	if s.shoesFirewall == nil || !s.shoesFirewall.Available() {
		return errKillSwitchUnsupported
	}
	if !s.hasProcess() {
		if enabled {
			return s.holdShoesLocked()
		}
		if err := s.disconnectShoesLocked(); err != nil {
			return err
		}
	}
	// The active desktop tunnel always keeps its DNS and routing guard. The
	// setting controls explicit recovery after the tunnel has stopped.
	s.stateMu.Lock()
	s.killSwitchEnabled = enabled
	s.stateMu.Unlock()
	s.events.notify()
	return nil
}

func (s *supervisor) holdShoesLocked() error {
	if s.shoesFirewall == nil || !s.shoesFirewall.Available() {
		return errKillSwitchUnsupported
	}
	s.stateMu.Lock()
	s.current = nil
	s.killSwitchEnabled = true
	s.stateMu.Unlock()
	if err := s.stopShoesLocked(); err != nil {
		s.setStatus(statusError, errCodeKillSwitch)
		return err
	}
	if err := s.shoesPolicy().arm(nil); err != nil {
		s.setStatus(statusError, errCodeKillSwitch)
		return err
	}
	s.setStatus(statusError, errCodeKillSwitch)
	return nil
}

// recoverShoesProtection reports a persistent Linux guard left by abrupt
// service termination. The user can retry shoes or explicitly disconnect.
func (s *supervisor) recoverShoesProtection() {
	if runtime.GOOS != "linux" || s.shoesFirewall == nil || !s.shoesFirewall.Available() || !s.shoesFirewall.IsArmed() {
		return
	}
	s.coreName = serviceShoesCore
	s.status, s.errCode = statusError, errCodeKillSwitch
}
