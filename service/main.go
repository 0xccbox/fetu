package main

import (
	"context"
	"errors"
	"fmt"
	"net"
	"net/http"
	"os"
	"strconv"
	"time"

	"github.com/kardianos/service"
)

const shutdownTimeout = 5 * time.Second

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
func (p *program) Start(service.Service) error {
	token, err := newToken()
	if err != nil {
		return err
	}
	listener, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		return fmt.Errorf("listen: %w", err)
	}
	port := listener.Addr().(*net.TCPAddr).Port

	if err := writeConnectionInfo(p.dir, connectionInfo{
		Port: port, Token: token, Version: Version,
	}, readInstallUser(p.dir)); err != nil {
		_ = listener.Close()
		return err
	}
	p.sup = newSupervisor(p.core)
	p.server = &http.Server{
		Handler:           newAPI(p.sup, token, port),
		ReadHeaderTimeout: 5 * time.Second,
	}
	go func() {
		if err := p.server.Serve(listener); err != nil && !errors.Is(err, http.ErrServerClosed) {
			fmt.Fprintln(os.Stderr, "serve:", err)
		}
	}()
	return nil
}

// Stop останавливает ядро и API.
func (p *program) Stop(service.Service) error {
	if p.sup != nil {
		p.sup.disconnect()
	}
	if p.server != nil {
		ctx, cancel := context.WithTimeout(context.Background(), shutdownTimeout)
		defer cancel()
		_ = p.server.Shutdown(ctx)
	}
	_ = os.Remove(p.dir + string(os.PathSeparator) + "service.json")
	return nil
}

func main() {
	core, err := defaultCorePath()
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
	prog := &program{dir: configDir(), core: core}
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
	case "install":
		user := ""
		if len(args) > 1 {
			user = args[1]
		} else if sudoUser := os.Getenv("SUDO_USER"); sudoUser != "" && sudoUser != "root" {
			user = sudoUser
		}
		if err := writeInstallUser(prog.dir, user); err != nil {
			fmt.Fprintln(os.Stderr, "install user:", err)
			return 1
		}
		return report(service.Control(svc, "install"))
	case "uninstall", "start", "stop":
		return report(service.Control(svc, args[0]))
	case "run":
		// Запуск на переднем плане для отладки: порт можно задать через FETU_PORT.
		if v := os.Getenv("FETU_PORT"); v != "" {
			if _, err := strconv.Atoi(v); err != nil {
				fmt.Fprintln(os.Stderr, "bad FETU_PORT")
				return 1
			}
		}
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
