#!/usr/bin/env bash
set -euo pipefail

MANAGER_IP="${1:-10.10.30.40}"
WAZUH_VERSION="${2:-4.9.2-1}"
SSH_USER="${3:-administrator}"
AGENT_SCRIPT="$(dirname "$0")/deploy-wazuh-linux.sh"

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

  # Si el agente no tiene client.keys válido en el host, limpiar posible duplicado previo en SIEM01
  if [[ "$IP" == "local" ]]; then
    if [[ ! -s /var/ossec/etc/client.keys ]]; then
      echo "[INFO] Sin client.keys local en ${NAME}. Limpiando posible entrada duplicada en SIEM01..."
      DUP_ID="$(ssh "${SSH_USER}@${MANAGER_IP}" "sudo /var/ossec/bin/manage_agents -l | awk -F'[:,]' '/Name: ${NAME},/{gsub(/ /,\"\",\$2); print \$2}'" || true)"
      if [[ -n "$DUP_ID" ]]; then
        ssh "${SSH_USER}@${MANAGER_IP}" "sudo /var/ossec/bin/manage_agents -r ${DUP_ID}" >/dev/null
        echo "[INFO] Eliminado agente duplicado ID ${DUP_ID} (${NAME}) en SIEM01"
      fi
    fi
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
sleep 5
ssh -t "${SSH_USER}@${MANAGER_IP}" "sudo /var/ossec/bin/agent_control -l"
