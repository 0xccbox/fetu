package main

import (
	"bufio"
	"bytes"
	"context"
	"crypto/sha256"
	"encoding/hex"
	"io"
	"os/exec"
	"path/filepath"
	"runtime"
	"time"
)

const (
	shoesReadyMessage       = "Servers ready"
	shoesModuleDir          = "shoes"
	shoesWorkerStartTimeout = 5 * time.Second
)

// shoesCoreSHA256 is set by the service build when it bundles the shoes worker.
// A service built without this value cannot execute the optional module.
var shoesCoreSHA256 string

type shoesWorker struct {
	process *execProcess
	ready   <-chan struct{}
}

func (p *shoesWorker) Done() <-chan struct{} { return p.process.Done() }
func (p *shoesWorker) Kill() error           { return p.process.Kill() }

func shoesExecutable(singBoxPath string) string {
	name := "shoes"
	if runtime.GOOS == "windows" {
		name += ".exe"
	}
	return filepath.Join(filepath.Dir(singBoxPath), shoesModuleDir, name)
}

func verifyShoesExecutable(singBoxPath string) error {
	if runtime.GOOS != "windows" && runtime.GOOS != "linux" {
		return errNoCore
	}
	expected, err := hex.DecodeString(shoesCoreSHA256)
	if err != nil || len(expected) != sha256.Size {
		return errNoCore
	}
	return verifyShoesPlatformFile(singBoxPath, shoesExecutable(singBoxPath), expected)
}

func sha256Matches(file io.Reader, expected []byte) bool {
	hash := sha256.New()
	_, err := io.Copy(hash, file)
	return err == nil && bytes.Equal(hash.Sum(nil), expected)
}

// checkShoesConfig validates the memory-only payload with the actual worker
// before the service changes routes or replaces the active worker.
func checkShoesConfig(singBoxPath string, config []byte) error {
	if err := verifyShoesExecutable(singBoxPath); err != nil {
		return err
	}
	ctx, cancel := context.WithTimeout(context.Background(), coreCheckTimeout)
	defer cancel()
	cmd := exec.CommandContext(ctx, shoesExecutable(singBoxPath), "check", "--stdin")
	if err := prepareShoesCommand(cmd, config); err != nil {
		return err
	}
	if err := cmd.Run(); err != nil {
		return errInvalidConfig
	}
	return nil
}

func prepareShoesCommand(cmd *exec.Cmd, config []byte) error {
	cmd.Dir = filepath.Dir(cmd.Path)
	cmd.Stdin = bytes.NewReader(config)
	cmd.Stderr = io.Discard
	if err := configureCmd(cmd); err != nil {
		return errStartFailed
	}
	return nil
}

func launchShoesWorker(singBoxPath string, config []byte) (*shoesWorker, error) {
	if err := verifyShoesExecutable(singBoxPath); err != nil {
		return nil, err
	}
	cmd := exec.Command(shoesExecutable(singBoxPath), "--stdin")
	if err := prepareShoesCommand(cmd, config); err != nil {
		return nil, err
	}
	stdout, err := cmd.StdoutPipe()
	if err != nil {
		return nil, errStartFailed
	}
	if err := cmd.Start(); err != nil {
		_ = stdout.Close()
		return nil, errStartFailed
	}
	process := &execProcess{cmd: cmd, done: make(chan struct{})}
	ready := make(chan struct{})
	go func() {
		defer close(process.done)
		consumeShoesReadiness(stdout, ready)
		_ = cmd.Wait()
	}()
	return &shoesWorker{process: process, ready: ready}, nil
}

func consumeShoesReadiness(stdout io.Reader, ready chan struct{}) {
	scanner := bufio.NewScanner(stdout)
	for scanner.Scan() {
		if scanner.Text() == shoesReadyMessage {
			close(ready)
			break
		}
	}
	_, _ = io.Copy(io.Discard, stdout)
}

func (p *shoesWorker) waitReady(port uint16) bool {
	timer := time.NewTimer(shoesWorkerStartTimeout)
	defer timer.Stop()
	select {
	case <-p.Done():
		return false
	case <-timer.C:
		return false
	case <-p.ready:
		return ownsCoreListener(p.process, int(port))
	}
}
