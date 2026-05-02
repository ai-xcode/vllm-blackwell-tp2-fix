#!/bin/bash
# Set NVIDIA GPU power limit on all detected cards. Default 300W.
#
# Why 300W: on RTX PRO 6000 Blackwell running vLLM inference, the GPU draws
# ~255W under full load and reaches its boost clock of ~2805 MHz. Setting
# the cap at 300W gives the same throughput as 600W (memory-bandwidth bound,
# not power bound) with ~150W less heat per card. See RESULTS.md.
#
# Usage:
#   set-gpu-power.sh        # uses 300W
#   set-gpu-power.sh 400    # custom wattage
#
# Install (system-wide on boot via systemd):
#   sudo install -m 0755 set-gpu-power.sh /usr/local/bin/set-gpu-power.sh
#   sudo install -m 0644 gpu-power-limit.service /etc/systemd/system/
#   sudo systemctl daemon-reload
#   sudo systemctl enable --now gpu-power-limit.service

set -e
W="${1:-300}"

# Sanity: must run as root (nvidia-smi -pl needs it)
[ "$(id -u)" -eq 0 ] || { echo "must be root (try: sudo $0 $W)"; exit 1; }

# Sanity: number is an integer in the legal range
case "$W" in ''|*[!0-9]*) echo "wattage must be a positive integer"; exit 1;; esac
[ "$W" -lt 100 ] && { echo "refusing to set < 100W"; exit 1; }
[ "$W" -gt 700 ] && { echo "refusing to set > 700W (driver/hw limit)"; exit 1; }

COUNT=$(nvidia-smi --query-gpu=count --format=csv,noheader 2>/dev/null | head -1)
[ -z "$COUNT" ] && { echo "no NVIDIA GPUs detected"; exit 1; }

for i in $(seq 0 $((COUNT-1))); do
    nvidia-smi -i "$i" -pl "$W" >/dev/null
done

echo "set ${COUNT} GPU(s) to ${W}W"
