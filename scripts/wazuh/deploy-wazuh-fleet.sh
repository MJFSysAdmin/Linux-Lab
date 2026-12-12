#!/usr/bin/env bash
set -euo pipefail

MANAGER_IP="${1:-10.10.30.40}"
WAZUH_VERSION="${2:-4.9.2-1}"
SSH_USER="${3:-administrator}"
AGENT_SCRIPT="$(dirname "$0")/deploy-wazuh-linux.sh"

# Flota Linux (hostname:ip). Agregar aquí cualquier nuevo nodo Linux del lab.
HOSTS=(
  "marce-Latitude-5440:local"
  "MON01:10.10.10.20"
  "IAM01:10.10.30.30"
)

echo "=================================================="
echo "  Linux-Lab | Wazuh Fleet Deploy (Linux)"
echo "  Manager: ${MANAGER_IP} | Version: ${WAZUH_VERSION}"
echo "=================================================="

for entry in "${HOSTS[@]}"; do
  NAME="${entry%%:*}"
  IP="${entry##*:}"
  echo ""
  echo ">>> [${NAME}] (${IP})"

  if [[ "$IP" == "local" ]]; then
    bash "$AGENT_SCRIPT" "$MANAGER_IP" "$WAZUH_VERSION"
  else
    scp -q "$AGENT_SCRIPT" "${SSH_USER}@${IP}:/tmp/deploy-wazuh-linux.sh"
    ssh -t "${SSH_USER}@${IP}" "bash /tmp/deploy-wazuh-linux.sh '${MANAGER_IP}' '${WAZUH_VERSION}'"
  fi
done

echo ""
echo "=================================================="
echo "  Verificación final en SIEM01 (${MANAGER_IP})"
echo "=================================================="
ssh "${SSH_USER}@${MANAGER_IP}" "sudo /var/ossec/bin/agent_control -l"
