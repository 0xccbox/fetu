//go:build !windows && !linux

package shoesbridge

import "errors"

// OpenDevice returns an error on platforms without a bridge adapter.
func OpenDevice(DeviceOptions) (Device, error) {
	return nil, errors.New("shoes bridge device is unsupported on this platform")
}
