//go:build windows

package main

import (
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"strings"
	"unsafe"

	"golang.org/x/sys/windows"
)

const (
	windowsDataACL      = "O:BAD:P(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)(A;;FRFX;;;BU)"
	windowsPrivateACL   = "D:P(A;;FA;;;SY)(A;;FA;;;BA)"
	windowsInstallDir   = "FetuVpnService"
	trustedInstallerSID = "S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464"
)

func windowsDataDir() (string, error) {
	base, err := windows.KnownFolderPath(windows.FOLDERID_ProgramData, 0)
	if err != nil {
		return "", err
	}
	return filepath.Join(base, windowsInstallDir), nil
}

func attributes(sddl string) (*windows.SecurityAttributes, error) {
	sd, err := windows.SecurityDescriptorFromString(sddl)
	if err != nil {
		return nil, err
	}
	return &windows.SecurityAttributes{
		Length: uint32(unsafe.Sizeof(windows.SecurityAttributes{})), SecurityDescriptor: sd,
	}, nil
}

func prepareDataDir(dir string, create bool) error {
	if err := verifyWindowsPath(filepath.Dir(dir), true, true); err != nil {
		return fmt.Errorf("ProgramData: %w", err)
	}
	if create {
		path, err := windows.UTF16PtrFromString(dir)
		if err != nil {
			return err
		}
		acl, err := attributes(windowsDataACL)
		if err != nil {
			return err
		}
		if err := windows.CreateDirectory(path, acl); err != nil && !errors.Is(err, windows.ERROR_ALREADY_EXISTS) {
			return err
		}
	}
	return verifyWindowsPath(dir, true, false)
}

func openWindowsPath(path string, dir bool, access uint32) (windows.Handle, error) {
	ptr, err := windows.UTF16PtrFromString(path)
	if err != nil {
		return 0, err
	}
	h, err := windows.CreateFile(ptr, access, windows.FILE_SHARE_READ|windows.FILE_SHARE_WRITE|windows.FILE_SHARE_DELETE,
		nil, windows.OPEN_EXISTING, windows.FILE_FLAG_OPEN_REPARSE_POINT|windows.FILE_FLAG_BACKUP_SEMANTICS, 0)
	if err != nil {
		return 0, err
	}
	var info windows.ByHandleFileInformation
	if err = windows.GetFileInformationByHandle(h, &info); err == nil {
		if info.FileAttributes&windows.FILE_ATTRIBUTE_REPARSE_POINT != 0 ||
			(info.FileAttributes&windows.FILE_ATTRIBUTE_DIRECTORY != 0) != dir || (!dir && info.NumberOfLinks != 1) {
			err = errors.New("untrusted path type")
		}
	}
	if err != nil {
		_ = windows.CloseHandle(h)
		return 0, err
	}
	return h, nil
}

func verifyWindowsPath(path string, dir, systemParent bool) error {
	h, err := openWindowsPath(path, dir, windows.READ_CONTROL|windows.FILE_READ_ATTRIBUTES)
	if err != nil {
		return err
	}
	defer windows.CloseHandle(h)
	return verifyWindowsACL(h, systemParent)
}

// verifyWindowsACL исключает владельца или разрешающие записи, дающие посторонним возможность менять объект.
// Системный родитель может разрешать создавать соседние каталоги и наследовать права создателю.
func verifyWindowsACL(h windows.Handle, systemParent bool) error {
	return verifyWindowsPermissions(h, systemParent, false)
}

func verifyWindowsPermissions(h windows.Handle, systemParent, private bool) error {
	sd, err := windows.GetSecurityInfo(h, windows.SE_FILE_OBJECT, windows.OWNER_SECURITY_INFORMATION|windows.DACL_SECURITY_INFORMATION)
	if err != nil {
		return err
	}
	owner, _, err := sd.Owner()
	if err != nil || !trustedWindowsSID(owner, systemParent) {
		return errors.New("untrusted Windows owner")
	}
	acl, _, err := sd.DACL()
	if err != nil || acl == nil || acl.AceCount == 0 {
		return errors.New("missing Windows DACL")
	}
	mask := uint32(windows.FILE_WRITE_DATA | windows.FILE_APPEND_DATA | windows.FILE_WRITE_ATTRIBUTES |
		windows.FILE_WRITE_EA | 0x40 /* FILE_DELETE_CHILD */ | windows.DELETE | windows.WRITE_DAC |
		windows.WRITE_OWNER | windows.GENERIC_WRITE | windows.GENERIC_ALL | windows.MAXIMUM_ALLOWED)
	if private {
		control, _, err := sd.Control()
		if err != nil || control&windows.SE_DACL_PROTECTED == 0 {
			return errors.New("Windows path inherits its DACL")
		}
		mask = ^uint32(0)
	} else if systemParent {
		mask &^= windows.FILE_WRITE_DATA | windows.FILE_APPEND_DATA | windows.FILE_WRITE_ATTRIBUTES | windows.FILE_WRITE_EA
	}
	for i := uint32(0); i < uint32(acl.AceCount); i++ {
		var ace *windows.ACCESS_ALLOWED_ACE
		if err := windows.GetAce(acl, i, &ace); err != nil {
			return err
		}
		if systemParent && ace.Header.AceFlags&windows.INHERIT_ONLY_ACE != 0 {
			continue
		}
		if ace.Header.AceType == windows.ACCESS_DENIED_ACE_TYPE {
			continue
		}
		if ace.Header.AceType != windows.ACCESS_ALLOWED_ACE_TYPE {
			return errors.New("unsupported Windows access rule")
		}
		sid := (*windows.SID)(unsafe.Pointer(&ace.SidStart))
		if uint32(ace.Mask)&mask != 0 && !trustedWindowsSID(sid, systemParent) {
			return errors.New("Windows path grants untrusted access")
		}
	}
	return nil
}

func trustedWindowsSID(sid *windows.SID, systemParent bool) bool {
	return sid != nil && (sid.IsWellKnown(windows.WinLocalSystemSid) ||
		sid.IsWellKnown(windows.WinBuiltinAdministratorsSid) || (systemParent && sid.String() == trustedInstallerSID))
}

func normalizeInstallUser(account string) (string, error) {
	if account == "" {
		return "", nil
	}
	sid, _, accountType, err := windows.LookupSID("", account)
	if strings.HasPrefix(account, "S-1-") {
		sid, err = windows.StringToSid(account)
		if err == nil {
			_, _, accountType, err = sid.LookupAccount("")
		}
	}
	if err != nil || accountType != windows.SidTypeUser {
		return "", errors.New("install reader must be a Windows user account")
	}
	return sid.String(), nil
}

func readInstallIdentity(account string) (string, error) {
	if account == "" {
		return "", nil
	}
	sid, err := windows.StringToSid(account)
	if err != nil {
		return "", errors.New("invalid Windows reader SID")
	}
	return sid.String(), nil
}

func createPrivateFile(path, user string) (*os.File, error) {
	acl := windowsPrivateACL
	if user != "" {
		sid, err := windows.StringToSid(user)
		if err != nil {
			return nil, err
		}
		acl += "(A;;FR;;;" + sid.String() + ")"
	}
	sa, err := attributes(acl)
	if err != nil {
		return nil, err
	}
	ptr, err := windows.UTF16PtrFromString(path)
	if err != nil {
		return nil, err
	}
	h, err := windows.CreateFile(ptr, windows.GENERIC_WRITE, 0, sa, windows.CREATE_NEW, windows.FILE_ATTRIBUTE_NORMAL, 0)
	if err != nil {
		return nil, err
	}
	return os.NewFile(uintptr(h), path), nil
}

func openInstallFile(path string) (*os.File, error) {
	h, err := openWindowsPath(path, false, windows.GENERIC_READ)
	if err != nil {
		return nil, err
	}
	if err := verifyWindowsACL(h, false); err != nil {
		_ = windows.CloseHandle(h)
		return nil, err
	}
	return os.NewFile(uintptr(h), path), nil
}
