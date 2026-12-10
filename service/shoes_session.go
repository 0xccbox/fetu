package main

import (
	"context"
	"errors"
	"net"
	"net/netip"
	"path/filepath"
	"sync"
	"sync/atomic"
	"time"

	"fetu-service/internal/shoesbridge"
)

const (
	shoesTunnelMTU        = 1500
	shoesWorkerLimit      = 4
	shoesWorkerDrainLimit = 30 * time.Second
)

var (
	shoesTunnelIPv4 = netip.MustParsePrefix("172.31.250.1/30")
	shoesTunnelIPv6 = netip.MustParsePrefix("fdfe:dcba:9877::1/126")
	shoesStubDNS    = []netip.Addr{shoesTunnelIPv4.Addr().Next(), shoesTunnelIPv6.Addr().Next()}
)

// desktopShoesSession owns the operating-system tunnel independently of the
// current worker. A validated worker can replace another while traffic is live.
type desktopShoesSession struct {
	path   string
	ctx    context.Context
	stop   context.CancelFunc
	done   chan struct{}
	routes shoesUplinkRoutes

	mu        sync.Mutex
	current   *shoesWorkerCandidate
	workers   map[*shoesWorkerCandidate]struct{}
	bridge    atomic.Pointer[shoesbridge.Bridge]
	dns       atomic.Pointer[shoesDNSClient]
	network   func() error
	ipv6      bool
	strict    bool
	stun      bool
	stunPorts bool
}

// shoesSessionPolicy installs protection before a worker can use its physical
// route, then enables the TUN exception after the adapter is configured.
type shoesSessionPolicy struct {
	arm        func([]netip.Addr) error
	refresh    func() error
	wintunHash [32]byte
}

func startDesktopShoes(singBoxPath string, profile shoesDesktopProfile, policy shoesSessionPolicy) (*desktopShoesSession, error) {
	ctx, cancel := context.WithCancel(context.Background())
	session := &desktopShoesSession{
		path: singBoxPath, ctx: ctx, stop: cancel, done: make(chan struct{}),
		workers: make(map[*shoesWorkerCandidate]struct{}),
		ipv6:    profile.IPv6Enabled, strict: profile.StrictIsolation,
		stun: profile.BlockStun, stunPorts: profile.BlockStunPorts,
	}
	if err := session.start(profile, policy); err != nil {
		cleanupErr := session.cleanup()
		close(session.done)
		return session, errors.Join(err, cleanupErr)
	}
	go func() {
		select {
		case <-ctx.Done():
		case <-session.bridge.Load().Done():
		}
		_ = session.cleanup()
		close(session.done)
	}()
	return session, nil
}

func (s *desktopShoesSession) start(profile shoesDesktopProfile, policy shoesSessionPolicy) error {
	dns, err := s.newDNS(profile)
	if err != nil {
		return errInvalidConfig
	}
	candidate, payload, install, err := prepareShoesCandidate(s.ctx, s.path, defaultTunAlias, profile)
	if err != nil {
		return err
	}
	defer clear(payload)
	if err := policy.arm([]netip.Addr{candidate.endpoint}); err != nil {
		return err
	}
	s.workers[candidate] = struct{}{}
	if err := candidate.start(s.path, payload, install, &s.routes); err != nil {
		return err
	}
	if err := candidate.probe(s.ctx, profile); err != nil {
		return err
	}
	s.current = candidate
	device, err := shoesbridge.OpenDevice(shoesbridge.DeviceOptions{
		Name: defaultTunAlias, MTU: shoesTunnelMTU,
		CoreDir: filepath.Dir(shoesExecutable(s.path)), WintunSHA256: policy.wintunHash,
	})
	if err != nil {
		return errStartFailed
	}
	if device.Name() != defaultTunAlias {
		_ = device.Close()
		return errStartFailed
	}
	s.dns.Store(dns)
	bridge, err := shoesbridge.New(device, shoesbridge.Options{
		ProxyAddr: candidate.proxy, Username: shoesProxyUser, Password: candidate.password,
		ProxyCertificate: candidate.certificate, BlockIPv6: !s.ipv6, DNSQuery: s.queryDNS,
	})
	if err != nil {
		return errors.Join(errStartFailed, device.Close())
	}
	s.bridge.Store(bridge)
	s.network, err = configureShoesTunnel(defaultTunAlias, shoesTunnelIPv4, shoesTunnelIPv6, shoesStubDNS)
	if err != nil {
		return errStartFailed
	}
	if err := policy.refresh(); err != nil {
		return err
	}
	s.watchWorker(candidate)
	return nil
}

func (s *desktopShoesSession) newDNS(profile shoesDesktopProfile) (*shoesDNSClient, error) {
	return newShoesDNSClient(shoesDNSOptions{
		Primary: profile.PrimaryDNS, Backup: profile.BackupDNS,
		Dial: func(ctx context.Context, address string) (net.Conn, error) {
			if bridge := s.bridge.Load(); bridge != nil {
				return bridge.DialTCP(ctx, address)
			}
			return nil, errNotConnected
		},
	})
}

func (s *desktopShoesSession) queryDNS(ctx context.Context, packet []byte) ([]byte, error) {
	return s.dns.Load().DNSQuery(ctx, packet)
}

func (s *desktopShoesSession) Done() <-chan struct{} { return s.done }
func (s *desktopShoesSession) Kill() error           { s.stop(); return nil }

func (s *desktopShoesSession) TrafficTotals() (download, upload int64) {
	if bridge := s.bridge.Load(); bridge != nil {
		return bridge.TrafficTotals()
	}
	return 0, 0
}

func (s *desktopShoesSession) peers() []netip.Addr {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.peersLocked()
}

func (s *desktopShoesSession) peersLocked() []netip.Addr {
	peers := make([]netip.Addr, 0, len(s.workers))
	for worker := range s.workers {
		peers = append(peers, worker.endpoint)
	}
	return peers
}

func (s *desktopShoesSession) reload(profile shoesDesktopProfile, policy shoesSessionPolicy) error {
	if profile.IPv6Enabled != s.ipv6 || profile.StrictIsolation != s.strict || profile.BlockStun != s.stun || profile.BlockStunPorts != s.stunPorts {
		return errInvalidConfig
	}
	dns, err := s.newDNS(profile)
	if err != nil {
		return errInvalidConfig
	}
	candidate, payload, install, err := prepareShoesCandidate(s.ctx, s.path, defaultTunAlias, profile)
	if err != nil {
		return err
	}
	defer clear(payload)
	s.mu.Lock()
	defer s.mu.Unlock()
	if s.ctx.Err() != nil {
		return errNotConnected
	}
	if len(s.workers) >= shoesWorkerLimit {
		return errStartFailed
	}
	peers := s.peersLocked()
	if err := policy.arm(append(peers, candidate.endpoint)); err != nil {
		return err
	}
	s.workers[candidate] = struct{}{}
	if err := candidate.start(s.path, payload, install, &s.routes); err != nil {
		return errors.Join(err, s.stopCandidate(candidate), policy.arm(peers))
	}
	if err := candidate.probe(s.ctx, profile); err != nil {
		return errors.Join(err, s.stopCandidate(candidate), policy.arm(peers))
	}
	drained, err := s.bridge.Load().SwapProxy(candidate.proxy, shoesProxyUser, candidate.password, candidate.certificate)
	if err != nil {
		return errors.Join(errStartFailed, s.stopCandidate(candidate), policy.arm(peers))
	}
	retiring := s.current
	s.current = candidate
	s.dns.Store(dns)
	s.watchWorker(candidate)
	go s.retire(retiring, drained, policy)
	return nil
}

func (s *desktopShoesSession) retire(candidate *shoesWorkerCandidate, drained <-chan struct{}, policy shoesSessionPolicy) {
	timer := time.NewTimer(shoesWorkerDrainLimit)
	defer timer.Stop()
	select {
	case <-s.ctx.Done():
		return
	case <-drained:
	case <-timer.C:
	}
	s.mu.Lock()
	defer s.mu.Unlock()
	if s.ctx.Err() != nil {
		return
	}
	if err := s.stopCandidate(candidate); err != nil {
		return
	}
	_ = policy.arm(s.peersLocked())
}

func (s *desktopShoesSession) watchWorker(candidate *shoesWorkerCandidate) {
	workerDone := candidate.worker.Done()
	go func() {
		select {
		case <-s.ctx.Done():
		case <-workerDone:
			s.mu.Lock()
			if s.current == candidate {
				s.stop()
			}
			s.mu.Unlock()
		}
	}()
}

func (s *desktopShoesSession) stopCandidate(worker *shoesWorkerCandidate) error {
	if err := worker.stop(); err != nil {
		return err
	}
	delete(s.workers, worker)
	return nil
}

func (s *desktopShoesSession) cleanup() error {
	s.stop()
	s.mu.Lock()
	defer s.mu.Unlock()
	var result error
	if s.network != nil {
		if err := s.network(); err == nil {
			s.network = nil
		} else {
			result = errors.Join(result, err)
		}
	}
	if bridge := s.bridge.Load(); bridge != nil {
		ctx, cancel := context.WithTimeout(context.Background(), coreStopTimeout)
		err := bridge.Close(ctx)
		cancel()
		select {
		case <-bridge.Done():
			s.bridge.Store(nil)
		default:
			return errors.Join(errStartFailed, err)
		}
	}
	for worker := range s.workers {
		if err := worker.stop(); err == nil {
			delete(s.workers, worker)
		} else {
			result = errors.Join(result, err)
		}
	}
	return errors.Join(result, s.routes.cleanup())
}

// waitStop keeps the operation queue held while normal disconnect unwinds the
// worker, routes and adapter. The supervisor controls when to disarm the firewall.
func (s *desktopShoesSession) waitStop() error {
	timer := time.NewTimer(3 * coreStopTimeout)
	defer timer.Stop()
	select {
	case <-s.Done():
		return nil
	case <-timer.C:
		return errStartFailed
	}
}
