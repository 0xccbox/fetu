package main

import (
	"errors"
	"net/netip"
	"testing"
)

func TestShoesUplinkLeaseKeepsSharedRouteAndRetriesCleanup(t *testing.T) {
	var routes shoesUplinkRoutes
	peer := netip.MustParseAddr("192.0.2.1")
	created, cleaned := 0, 0
	install := func() (func() error, error) {
		created++
		return func() error {
			cleaned++
			if cleaned == 1 {
				return errors.New("simulated OS cleanup failure")
			}
			return nil
		}, nil
	}
	first, err := routes.acquire(peer, install)
	if err != nil {
		t.Fatal(err)
	}
	second, err := routes.acquire(peer, install)
	if err != nil {
		t.Fatal(err)
	}
	if err := first(); err != nil || created != 1 || cleaned != 0 {
		t.Fatal("retiring a worker removed a route still in use")
	}
	if err := second(); err == nil || cleaned != 1 {
		t.Fatal("expected the simulated cleanup failure")
	}
	if err := second(); err != nil || cleaned != 2 || len(routes.routes) != 0 {
		t.Fatal("explicit retry did not remove the remaining route")
	}
}

func TestShoesUplinkRollbackKeepsFailedInstallCleanup(t *testing.T) {
	var routes shoesUplinkRoutes
	peer := netip.MustParseAddr("2001:db8::1")
	cleaned := false
	if _, err := routes.acquire(peer, func() (func() error, error) {
		return func() error { cleaned = true; return nil }, errors.New("simulated partial setup failure")
	}); err == nil {
		t.Fatal("expected the simulated setup failure")
	}
	if err := routes.cleanup(); err != nil || !cleaned || len(routes.routes) != 0 {
		t.Fatal("rollback forgot a route installed before the setup failure")
	}
}
