//go:build windows

package main

import (
	"errors"
	"os"
	"path/filepath"

	"golang.org/x/sys/windows"
)

// openRuleSetSource открывает источник `.srs` без следования reparse-точкам
// (symlink/junction), каталогам и hardlink'ам: привилегированная служба не
// должна читать по подменяемому пути.
func openRuleSetSource(path string) (*os.File, error) {
	handle, err := openWindowsPath(path, false, windows.GENERIC_READ)
	if err != nil {
		return nil, err
	}
	return os.NewFile(uintptr(handle), path), nil
}

// ensureRuleSetStoreDir ограничивает доступ к каталогу и его новым файлам
// учётной записью SYSTEM и администраторами.
func ensureRuleSetStoreDir(dir string) error {
	if err := prepareDataDir(filepath.Dir(dir), false); err != nil {
		return err
	}
	path, err := windows.UTF16PtrFromString(dir)
	if err != nil {
		return err
	}
	acl, err := attributes("O:BAD:P(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)")
	if err != nil {
		return err
	}
	if err := windows.CreateDirectory(path, acl); err != nil && !errors.Is(err, windows.ERROR_ALREADY_EXISTS) {
		return err
	}
	h, err := openWindowsPath(dir, true, windows.READ_CONTROL|windows.WRITE_DAC|windows.FILE_READ_ATTRIBUTES)
	if err != nil {
		return err
	}
	defer windows.CloseHandle(h)
	if verifyWindowsPermissions(h, false, true) == nil {
		return nil
	}

	// Старый каталог разрешал пользователям просмотр. Сужаем права только
	// после проверки владельца и запрета записи для посторонних.
	if err := verifyWindowsACL(h, false); err != nil {
		return err
	}
	dacl, _, err := acl.SecurityDescriptor.DACL()
	if err != nil {
		return err
	}
	if err := windows.SetSecurityInfo(h, windows.SE_FILE_OBJECT,
		windows.DACL_SECURITY_INFORMATION|windows.PROTECTED_DACL_SECURITY_INFORMATION, nil, nil, dacl, nil); err != nil {
		return err
	}
	return verifyWindowsPermissions(h, false, true)
}
