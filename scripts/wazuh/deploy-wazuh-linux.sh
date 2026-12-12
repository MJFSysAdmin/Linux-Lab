#!/usr/bin/env bash
set -euo pipefail

WAZUH_MANAGER="${1:-10.10.30.40}"
WAZUH_VERSION="${2:-4.9.2-1}"
WAZUH_AGENT_NAME="$(hostname -s)"

echo "=== Deploy Wazuh Agent (Linux) -> Manager: ${WAZUH_MANAGER} | Version: ${WAZUH_VERSION} | Agent: ${WAZUH_AGENT_NAME} ==="

sudo apt-get update -qq
sudo apt-get install -y -qq gnupg apt-transport-https curl

if [[ ! -f /usr/share/keyrings/wazuh.gpg ]]; then
  curl -s https://packages.wazuh.com/key/GPG-KEY-WAZUH | sudo gpg --no-default-keyring --keyring gnupg-ring:/usr/share/keyrings/wazuh.gpg --import
  sudo chmod 644 /usr/share/keyrings/wazuh.gpg
fi

if [[ ! -f /etc/apt/sources.list.d/wazuh.list ]]; then
  echo "deb [signed-by=/usr/share/keyrings/wazuh.gpg] https://packages.wazuh.com/4.x/apt/ stable main" | sudo tee /etc/apt/sources.list.d/wazuh.list > /dev/null
fi

sudo apt-get update -qq
sudo apt-mark unhold wazuh-agent >/dev/null 2>&1 || true
sudo DEBIAN_FRONTEND=noninteractive WAZUH_MANAGER="${WAZUH_MANAGER}" WAZUH_AGENT_NAME="${WAZUH_AGENT_NAME}" \
  apt-get install -y --allow-downgrades -o Dpkg::Options::="--force-confnew" "wazuh-agent=${WAZUH_VERSION}"

# Pinear versión para evitar que un apt upgrade vuelva a subirlo a 4.14.x
sudo apt-mark hold wazuh-agent

sudo systemctl daemon-reload
sudo systemctl enable --now wazuh-agent
sudo systemctl restart wazuh-agent

sudo systemctl is-active --quiet wazuh-agent && echo "[ OK ] wazuh-agent ${WAZUH_VERSION} activo en ${WAZUH_AGENT_NAME}" || { echo "[FAIL] wazuh-agent no levantó"; exit 1; }
