//go:build !windows

package main

import "net"

func listenService() (net.Listener, error) { return net.Listen("tcp4", "127.0.0.1:0") }

func ownsCoreListener(coreProcess, int) bool { return true }
