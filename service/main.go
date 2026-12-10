package main

import (
	"errors"
	"fmt"
	"log"
	"net"
	"net/http"
	"os"
	"path/filepath"
	"runtime"
	"time"

	"github.com/kardianos/service"
)

func fileExists(path string) bool {
	info, err := os.Stat(path)
	return err == nil && !info.IsDir()
}

// program — жизненный цикл службы для kardianos/service.
type program struct {
	dir    string
	core   string
	server *http.Server
	sup    *supervisor
}

// Start поднимает API и возвращается сразу (требование service.Interface).
func (p *program) Start(svc service.Service) error {
	logger, err := svc.Logger(nil)
	if err != nil {
		return err
	}
	if err := verifyServiceLocation(p.core); err != nil {
		_ = logger.Error("Fetu service location is untrusted")
		return err
	}
	if err := prepareDataDir(p.dir, false); err != nil {
		_ = logger.Error("Fetu service data directory is untrusted or unavailable")
		return err
	}
	// Чистим забытые временные файлы и устаревшие `.srs`-копии прошлого запуска.
	sweepRuleSetStore()
	user, err := readInstallUser(p.dir)
	if err != nil {
		_ = logger.Error("Fetu service installation metadata is unavailable")
		return err
	}
	token, err := newToken()
	if err != nil {
		return err
	}
	listener, err := listenService()
	if err != nil {
		return fmt.Errorf("listen: %w", err)
	}
	port := listener.Addr().(*net.TCPAddr).Port

	if err := writeConnectionInfo(p.dir, connectionInfo{
		Port: port, Token: token, Version: Version,
	}, user); err != nil {
		_ = listener.Close()
		_ = logger.Error("Fetu service could not publish its local endpoint")
		return err
	}
	p.sup = newSupervisor(p.core)
	p.sup.recoverShoesProtection()
	p.server = &http.Server{
		Handler:           newAPI(p.sup, token, port),
		ReadHeaderTimeout: 5 * time.Second,
		ReadTimeout:       10 * time.Second,
		IdleTimeout:       60 * time.Second,
		MaxHeaderBytes:    16 << 10,
		ErrorLog:          log.New(serviceHTTPLog{logger}, "", 0),
	}
	go func() {
		if err := p.server.Serve(listener); err != nil && !errors.Is(err, http.ErrServerClosed) {
			_ = logger.Error("Fetu local API stopped unexpectedly")
		}
	}()
	return nil
}

type serviceHTTPLog struct{ logger service.Logger }

func (l serviceHTTPLog) Write(message []byte) (int, error) {
	return len(message), l.logger.Error("Fetu local API request failed")
}

// Stop останавливает API и ядро.
func (p *program) Stop(service.Service) error {
	if p.server != nil {
		_ = p.server.Close()
	}
	var stopErr error
	if p.sup != nil {
		stopErr = p.sup.shutdown()
	}
	err := os.Remove(filepath.Join(p.dir, "service.json"))
	if errors.Is(err, os.ErrNotExist) {
		return stopErr
	}
	return errors.Join(stopErr, err)
}

func main() {
	core, err := defaultCorePath()
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
	dir, err := configDir()
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
	prog := &program{dir: dir, core: core}
	svc, err := service.New(prog, &service.Config{
		Name:        serviceName,
		DisplayName: "Fetu VPN Service",
		Description: "Runs the Fetu network core with system privileges.",
		Option:      service.KeyValue{"RunAtLoad": true, "KeepAlive": true},
	})
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}

	if len(os.Args) > 1 {
		os.Exit(runCommand(svc, prog, os.Args[1:]))
	}
	if err := svc.Run(); err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
}

// runCommand выполняет install / uninstall / start / stop / run.
// install принимает имя пользователя, которому разрешено читать service.json.
func runCommand(svc service.Service, prog *program, args []string) int {
	switch args[0] {
	case "verify-shoes":
		return report(verifyShoesPackage(prog.core))
	case "clear-shoes-protection":
		if runtime.GOOS != "linux" || os.Geteuid() != 0 {
			return report(errKillSwitchUnsupported)
		}
		return report(clearShoesProtection())
	case "install":
		if err := verifyCoreFiles(prog.core); err != nil {
			return report(err)
		}
		user := ""
		if len(args) > 1 {
			user = args[1]
		} else if runtime.GOOS != "windows" {
			if sudoUser := os.Getenv("SUDO_USER"); sudoUser != "root" {
				user = sudoUser
			}
		}
		if err := writeInstallUser(prog.dir, user); err != nil {
			fmt.Fprintln(os.Stderr, "install user:", err)
			return 1
		}
		return report(service.Control(svc, "install"))
	case "uninstall", "start", "stop":
		return report(service.Control(svc, args[0]))
	case "run":
		if err := svc.Run(); err != nil {
			fmt.Fprintln(os.Stderr, err)
			return 1
		}
		return 0
	default:
		fmt.Fprintln(os.Stderr, "usage: fetu-service install [user]|uninstall|start|stop|run")
		return 2
	}
}

func report(err error) int {
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		return 1
	}
	return 0
}
