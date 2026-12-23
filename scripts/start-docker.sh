#!/bin/bash
# Start Docker in the cloud environment when it is not running, and wait until
# it answers. Exits with an error when Docker cannot be started.
#
# After the virtual machine is restored, the PID files can name a process that
# has nothing to do with Docker, and dockerd then refuses to start. Such files
# are removed first. No process is stopped.
#
# Usage: scripts/start-docker.sh
set -euo pipefail
LOG=/tmp/dockerd.log

# Remove a PID file that does not belong to a running process of that name.
remove_stale_pid() {
    local file=$1 name=$2 pid
    [ -f "$file" ] || return 0
    pid=$(cat "$file")
    if [ -n "$pid" ] && [ "$(cat "/proc/$pid/comm" 2>/dev/null)" = "$name" ]; then
        return 0
    fi
    rm -f "$file"
}

for _ in 1 2 3; do
    if docker info >/dev/null 2>&1; then
        echo "Docker is running"
        exit 0
    fi
    remove_stale_pid /var/run/docker.pid dockerd
    remove_stale_pid /run/docker/containerd/containerd.pid containerd
    if ! pgrep -x dockerd >/dev/null; then
        nohup dockerd >"$LOG" 2>&1 </dev/null &
    fi
    for _ in $(seq 1 30); do
        docker info >/dev/null 2>&1 && break
        pgrep -x dockerd >/dev/null || break
        sleep 1
    done
done
docker info >/dev/null 2>&1 && { echo "Docker is running"; exit 0; }
echo "cannot start Docker" >&2
tail -5 "$LOG" >&2 || true
exit 1
