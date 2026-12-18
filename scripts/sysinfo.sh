#!/bin/bash
# sysinfo.sh - report the host environment.
# Note: the assessment mandates `set -euo pipefail`, which is a bash feature, so the
# shebang is bash; everything else in this script is kept POSIX-style.
set -euo pipefail

echo "=== Host report ==="
echo "User            : $(id -un) (effective UID $(id -u))"
echo "Hostname        : $(hostname)"
echo "Kernel release  : $(uname -r)"
echo "Date (ISO-8601) : $(date +%Y-%m-%dT%H:%M:%S%z)"

echo
echo "--- Disk usage (/) ---"
df -h /

echo
echo "--- Memory usage ---"
if command -v free >/dev/null 2>&1; then
  free -h
elif [ -r /proc/meminfo ]; then
  grep -E '^(MemTotal|MemAvailable):' /proc/meminfo
else
  echo "memory information unavailable on this platform"
fi

echo
echo "--- Docker daemon ---"
if ! command -v docker >/dev/null 2>&1; then
  echo "Docker CLI: not installed"
elif docker info >/dev/null 2>&1; then
  echo "Docker daemon: running (server $(docker version --format '{{.Server.Version}}' 2>/dev/null || echo unknown))"
else
  echo "Docker daemon: NOT reachable (stopped, or no permission on the socket)"
fi
