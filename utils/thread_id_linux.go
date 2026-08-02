//go:build linux

package utils

import "syscall"

func getPlatformThreadID() int64 {
	return int64(syscall.Gettid())
}
