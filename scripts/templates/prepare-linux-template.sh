#!/usr/bin/env bash
# Generalize an Ubuntu VM before converting it into a Proxmox template.
# Run INSIDE the template VM (never on your workstation!).
# It empties /etc/machine-id, so do not boot the VM again before converting it.
set -euo pipefail

echo "This will generalize host: $(hostname)"
read -r -p "Type the hostname to confirm: " answer
if [ "$answer" != "$(hostname)" ]; then
  echo "Hostname mismatch. Aborting."
  exit 1
fi

sudo cloud-init clean --logs
sudo truncate -s 0 /etc/machine-id
sudo rm -f /var/lib/dbus/machine-id
sudo ln -s /etc/machine-id /var/lib/dbus/machine-id
sudo apt clean
cat /dev/null > ~/.bash_history && history -c
sudo shutdown -h now
