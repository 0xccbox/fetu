package shoesbridge

import (
	"bytes"
	"crypto/sha256"
	"errors"
	"fmt"
	"io"
	"os"
	"path/filepath"
	"strings"

	"golang.org/x/sys/windows"
)

const wintunDLLName = "wintun.dll"

func loadWintun(coreDir string, digest [32]byte) (windows.Handle, error) {
	volume := filepath.VolumeName(coreDir)
	if !filepath.IsAbs(coreDir) || len(volume) != 2 || volume[1] != ':' || digest == ([32]byte{}) {
		return 0, errors.New("Wintun requires an absolute local core directory and a trusted DLL digest")
	}
	path := filepath.Join(coreDir, wintunDLLName)
	name, err := windows.UTF16PtrFromString(path)
	if err != nil {
		return 0, errors.New("invalid Wintun DLL path")
	}
	// Open the DLL read-only and deny concurrent write/delete until the loader
	// has mapped it. Its parent directory must be protected by the installer.
	handle, err := windows.CreateFile(name, windows.GENERIC_READ, windows.FILE_SHARE_READ, nil,
		windows.OPEN_EXISTING, windows.FILE_FLAG_OPEN_REPARSE_POINT, 0)
	if err != nil {
		return 0, fmt.Errorf("open official Wintun DLL: %w", err)
	}
	file := os.NewFile(uintptr(handle), path)
	defer file.Close()
	var info windows.ByHandleFileInformation
	if err := windows.GetFileInformationByHandle(handle, &info); err != nil {
		return 0, fmt.Errorf("inspect Wintun DLL: %w", err)
	}
	if info.FileAttributes&(windows.FILE_ATTRIBUTE_REPARSE_POINT|windows.FILE_ATTRIBUTE_DIRECTORY) != 0 {
		return 0, errors.New("Wintun DLL must be a regular file in the core directory")
	}
	// A mismatching final path also rejects redirected parent directories.
	var finalPath [32768]uint16
	length, err := windows.GetFinalPathNameByHandle(handle, &finalPath[0], uint32(len(finalPath)), 0)
	if err != nil || length >= uint32(len(finalPath)) || !sameWindowsPath(windows.UTF16ToString(finalPath[:]), path) {
		return 0, errors.New("Wintun DLL path resolves outside the configured path")
	}
	verified := sha256.New()
	if _, err := io.Copy(verified, file); err != nil {
		return 0, fmt.Errorf("read Wintun DLL: %w", err)
	}
	if !bytes.Equal(verified.Sum(nil), digest[:]) {
		return 0, errors.New("Wintun DLL digest does not match the official release")
	}

	// Supply the exact verified path and keep dependencies limited to System32.
	module, err := windows.LoadLibraryEx(path, 0, windows.LOAD_LIBRARY_SEARCH_SYSTEM32)
	if err != nil {
		return 0, fmt.Errorf("load official Wintun DLL: %w", err)
	}
	length, err = windows.GetModuleFileName(module, &finalPath[0], uint32(len(finalPath)))
	if err != nil || length >= uint32(len(finalPath)) || !sameWindowsPath(windows.UTF16ToString(finalPath[:length]), path) {
		_ = windows.FreeLibrary(module)
		return 0, errors.New("the Windows loader returned a different Wintun DLL path")
	}
	return module, nil
}

func sameWindowsPath(actual, expected string) bool {
	return strings.EqualFold(strings.TrimPrefix(actual, `\\?\`), expected)
}
