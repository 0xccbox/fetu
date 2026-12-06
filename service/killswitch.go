package main

import (
	"errors"
	"time"
)

var errKillSwitchUnsupported = errors.New("kill_switch_unsupported")

// killSwitchManager управляет блокировкой исходящего трафика на уровне ОС,
// когда включён Kill Switch (защита от утечек при падении sing-box).
type killSwitchManager interface {
	Supported() bool
	Arm(corePath string, tunAlias string, allowLAN bool) error
	RefreshTun(tunAlias string) error
	Disarm() error
	IsArmed() bool
}

// netProber выполняет зонды в обход TUN-маршрутов на физическом адаптере.
type netProber interface {
	ProbeTCP(host string, port int, timeout time.Duration) (supported bool, ok bool)
}
