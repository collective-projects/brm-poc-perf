//go:build !linux

package utils

func getPlatformThreadID() int64 {
	return 0
}
