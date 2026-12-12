#!/usr/bin/env bash
set -euo pipefail

WAZUH_MANAGER="${1:-10.10.30.40}"
WAZUH_VERSION="${2:-4.9.2-1}"
WAZUH_AGENT_NAME="$(hostname -s)"

install_clean() {
  echo "[INFO] Instalando wazuh-agent ${WAZUH_VERSION} limpio..."
  sudo apt-mark unhold wazuh-agent >/dev/null 2>&1 || true
  sudo systemctl stop wazuh-agent >/dev/null 2>&1 || true
  sudo DEBIAN_FRONTEND=noninteractive apt-get purge -y -qq wazuh-agent >/dev/null 2>&1 || true
  sudo rm -rf /var/ossec
  sudo DEBIAN_FRONTEND=noninteractive WAZUH_MANAGER="${WAZUH_MANAGER}" WAZUH_AGENT_NAME="${WAZUH_AGENT_NAME}" \
    apt-get install -y --allow-downgrades -o Dpkg::Options::="--force-confnew" "wazuh-agent=${WAZUH_VERSION}"
  sudo apt-mark hold wazuh-agent >/dev/null
  sudo systemctl daemon-reload
  sudo systemctl enable --now wazuh-agent
}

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

CURRENT_VER="$(dpkg-query -W -f='${Version}' wazuh-agent 2>/dev/null || echo 'none')"

if [[ "$CURRENT_VER" != "$WAZUH_VERSION" ]]; then
  echo "[INFO] Versión actual (${CURRENT_VER}) != ${WAZUH_VERSION}. Reinstalando limpio..."
  install_clean
else
  sudo systemctl daemon-reload
  if ! sudo systemctl restart wazuh-agent >/dev/null 2>&1; then
    echo "[WARN] wazuh-agent ${WAZUH_VERSION} falló al iniciar (estado residual). Aplicando auto-repair limpio..."
    install_clean
  fi
fi

if sudo systemctl is-active --quiet wazuh-agent; then
  echo "[ OK ] wazuh-agent ${WAZUH_VERSION} activo en ${WAZUH_AGENT_NAME}"
else
  echo "[FAIL] wazuh-agent no levantó en ${WAZUH_AGENT_NAME}"
  sudo tail -n 15 /var/ossec/logs/ossec.log 2>/dev/null || true
  exit 1
fi
