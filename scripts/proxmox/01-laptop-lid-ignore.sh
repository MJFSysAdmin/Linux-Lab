#!/usr/bin/env bash
# Keep a laptop-based Proxmox host running when the lid is closed.
# Run as root on the Proxmox node.
set -euo pipefail

CONF=/etc/systemd/logind.conf

for key in HandleLidSwitch HandleLidSwitchExternalPower; do
  if grep -qE "^#?${key}=" "$CONF"; then
    sed -i "s/^#\?${key}=.*/${key}=ignore/" "$CONF"
  else
    echo "${key}=ignore" >> "$CONF"
  fi
done

systemctl restart systemd-logind
grep -E '^HandleLidSwitch' "$CONF"
