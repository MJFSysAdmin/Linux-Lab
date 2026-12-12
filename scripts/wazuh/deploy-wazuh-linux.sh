#!/usr/bin/env bash
set -euo pipefail

WAZUH_MANAGER="${1:-10.10.30.40}"
WAZUH_AGENT_NAME="$(hostname -s)"

echo "=== Deploy Wazuh Agent (Linux) -> Manager: ${WAZUH_MANAGER} | Agent: ${WAZUH_AGENT_NAME} ==="

# 1. Dependencias y repo oficial de Wazuh (Debian/Ubuntu)
sudo apt-get update -qq
sudo apt-get install -y -qq gnupg apt-transport-https curl

if [[ ! -f /usr/share/keyrings/wazuh.gpg ]]; then
  curl -s https://packages.wazuh.com/key/GPG-KEY-WAZUH | sudo gpg --no-default-keyring --keyring gnupg-ring:/usr/share/keyrings/wazuh.gpg --import
  sudo chmod 644 /usr/share/keyrings/wazuh.gpg
fi

if [[ ! -f /etc/apt/sources.list.d/wazuh.list ]]; then
  echo "deb [signed-by=/usr/share/keyrings/wazuh.gpg] https://packages.wazuh.com/4.x/apt/ stable main" | sudo tee /etc/apt/sources.list.d/wazuh.list > /dev/null
fi

# 2. Instalación no interactiva
sudo apt-get update -qq
sudo WAZUH_MANAGER="${WAZUH_MANAGER}" WAZUH_AGENT_NAME="${WAZUH_AGENT_NAME}" apt-get install -y -qq wazuh-agent

# 3. Habilitar e iniciar servicio
sudo systemctl daemon-reload
sudo systemctl enable --now wazuh-agent

# 4. Verificación rápida
sudo systemctl is-active --quiet wazuh-agent && echo "[ OK ] wazuh-agent activo en ${WAZUH_AGENT_NAME}" || { echo "[FAIL] wazuh-agent no levantó"; exit 1; }
