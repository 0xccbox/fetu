package shoesbridge

import (
	"crypto/sha256"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func TestWintunRejectsMissingOrWrongDLL(t *testing.T) {
	digest := sha256.Sum256([]byte("expected test DLL"))
	if _, err := loadWintun("core", digest); err == nil || !strings.Contains(err.Error(), "absolute") {
		t.Fatalf("relative directory result: %v", err)
	}
	// Windows runners can create temp files under a short or redirected path.
	// Use the canonical directory so this test reaches digest verification.
	dir, err := filepath.EvalSymlinks(t.TempDir())
	if err != nil {
		t.Fatal(err)
	}
	if _, err := loadWintun(dir, digest); err == nil || !strings.Contains(err.Error(), "open official Wintun DLL") {
		t.Fatalf("missing exact DLL result: %v", err)
	}
	if err := os.WriteFile(filepath.Join(dir, "wintun.dll"), []byte("replacement test DLL"), 0600); err != nil {
		t.Fatal(err)
	}
	if _, err := loadWintun(dir, digest); err == nil || !strings.Contains(err.Error(), "digest") {
		t.Fatalf("wrong hash result: %v", err)
	}
}
