package main

import (
	"context"
	"errors"
	"net"
	"net/netip"
	"sync"
	"time"

	"fetu-service/internal/shoesbridge"
)

const shoesProxyUser = "fetu"

type shoesWorkerCandidate struct {
	worker      *shoesWorker
	endpoint    netip.Addr
	proxy       netip.AddrPort
	password    string
	certificate []byte
	release     func() error
	stopMu      sync.Mutex
}

func (c *shoesWorkerCandidate) stop() error {
	c.stopMu.Lock()
	defer c.stopMu.Unlock()
	if c.worker != nil {
		select {
		case <-c.worker.Done():
		default:
			_ = c.worker.Kill()
			timer := time.NewTimer(coreStopTimeout)
			defer timer.Stop()
			select {
			case <-c.worker.Done():
			case <-timer.C:
				return errStartFailed
			}
		}
		c.worker = nil
	}
	if c.release != nil {
		if err := c.release(); err != nil {
			return err
		}
		c.release = nil
	}
	return nil
}

// shoesUplinkRoutes keeps one exception per active first-hop IP, even when
// both the retiring and replacement process use that IP.
type shoesUplinkRoutes struct {
	mu     sync.Mutex
	routes map[netip.Addr]*shoesRouteLease
}

type shoesRouteLease struct {
	refs    int
	cleanup func() error
}

func (r *shoesUplinkRoutes) acquire(endpoint netip.Addr, install func() (func() error, error)) (func() error, error) {
	r.mu.Lock()
	defer r.mu.Unlock()
	if r.routes == nil {
		r.routes = make(map[netip.Addr]*shoesRouteLease)
	}
	lease := r.routes[endpoint]
	if lease != nil && lease.refs == 0 {
		if err := lease.cleanup(); err != nil {
			return nil, err
		}
		delete(r.routes, endpoint)
		lease = nil
	}
	if lease == nil {
		cleanup, err := install()
		if err != nil {
			if cleanup != nil {
				r.routes[endpoint] = &shoesRouteLease{cleanup: cleanup}
			}
			return nil, err
		}
		if cleanup == nil {
			cleanup = func() error { return nil }
		}
		lease = &shoesRouteLease{cleanup: cleanup}
		r.routes[endpoint] = lease
	}
	lease.refs++
	released := false
	return func() error {
		r.mu.Lock()
		defer r.mu.Unlock()
		if !released {
			lease.refs--
			released = true
		}
		if lease.refs != 0 || r.routes[endpoint] != lease {
			return nil
		}
		if err := lease.cleanup(); err != nil {
			return err
		}
		delete(r.routes, endpoint)
		return nil
	}, nil
}

func (r *shoesUplinkRoutes) cleanup() error {
	r.mu.Lock()
	defer r.mu.Unlock()
	var result error
	for endpoint, lease := range r.routes {
		if lease.refs > 0 {
			continue
		}
		if err := lease.cleanup(); err != nil {
			result = errors.Join(result, err)
		} else {
			delete(r.routes, endpoint)
		}
	}
	return result
}

func shoesPeerRoute(ctx context.Context, host, name string) (netip.Addr, func() (func() error, error), error) {
	resolveCtx, cancel := context.WithTimeout(ctx, coreCheckTimeout)
	defer cancel()
	addresses, err := net.DefaultResolver.LookupNetIP(resolveCtx, "ip", host)
	if err != nil {
		return netip.Addr{}, nil, errStartFailed
	}
	for _, endpoint := range addresses {
		endpoint = endpoint.Unmap()
		if !endpoint.IsValid() || endpoint.IsLoopback() || endpoint.IsUnspecified() || endpoint.IsMulticast() || endpoint.IsLinkLocalUnicast() {
			continue
		}
		if install, err := prepareShoesUplink(endpoint, name); err == nil {
			return endpoint, install, nil
		}
	}
	return netip.Addr{}, nil, errStartFailed
}

func prepareShoesCandidate(ctx context.Context, singBoxPath, tunName string, profile shoesDesktopProfile) (*shoesWorkerCandidate, []byte, func() (func() error, error), error) {
	host, _, _ := splitShoesAddress(profile.chain[0].Address)
	endpoint, install, err := shoesPeerRoute(ctx, host, tunName)
	if err != nil {
		return nil, nil, nil, err
	}
	port, err := pickFreePort()
	if err != nil {
		return nil, nil, nil, errStartFailed
	}
	password, err := newToken()
	if err != nil {
		return nil, nil, nil, errStartFailed
	}
	identity, err := newShoesLoopbackIdentity()
	if err != nil {
		return nil, nil, nil, err
	}
	defer clear(identity.keyPEM)
	proxy := netip.AddrPortFrom(netip.AddrFrom4([4]byte{127, 0, 0, 1}), uint16(port))
	payload, err := renderShoesProxyConfig(profile.chain, endpoint, proxy.Port(), shoesProxyUser, password, identity, profile.blockRules()...)
	if err != nil {
		return nil, nil, nil, err
	}
	if err := checkShoesConfig(singBoxPath, payload); err != nil {
		clear(payload)
		return nil, nil, nil, err
	}
	return &shoesWorkerCandidate{endpoint: endpoint, proxy: proxy, password: password, certificate: identity.certificate}, payload, install, nil
}

func (c *shoesWorkerCandidate) start(singBoxPath string, payload []byte, install func() (func() error, error), routes *shoesUplinkRoutes) error {
	var err error
	c.release, err = routes.acquire(c.endpoint, install)
	if err != nil {
		return errStartFailed
	}
	c.worker, err = launchShoesWorker(singBoxPath, payload)
	if err == nil && !c.worker.waitReady(c.proxy.Port()) {
		err = errStartFailed
	}
	return nil
}

func (c *shoesWorkerCandidate) probe(ctx context.Context, profile shoesDesktopProfile) error {
	dial, err := shoesbridge.NewProxyDialer(c.proxy, shoesProxyUser, c.password, c.certificate, coreCheckTimeout)
	if err != nil {
		return errStartFailed
	}
	dns, err := newShoesDNSClient(shoesDNSOptions{
		Primary: profile.PrimaryDNS, Backup: profile.BackupDNS, Dial: dial,
	})
	if err != nil {
		return errInvalidConfig
	}
	// Resolve the root DNS zone's NS record without sending a user hostname.
	query := []byte{0, 0, 1, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 2, 0, 1}
	if _, err := dns.DNSQuery(ctx, query); err != nil {
		return errStartFailed
	}
	return nil
}
