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

# 1. Asegurar despliegue idempotente en cada nodo de la flota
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

# 2. Leer claves registradas actualmente en SIEM01 (reiniciando si hace falta sincronizar authd/client.keys)
echo ""
echo ">>> Sincronizando estado con SIEM01 (${MANAGER_IP})..."
REGISTERED="$(ssh -t "${SSH_USER}@${MANAGER_IP}" "sudo cat /var/ossec/etc/client.keys" | tr -d '\r' || true)"

NEED_RESTART_MANAGER=0
for entry in "${HOSTS[@]}"; do
  NAME="${entry%%:*}"
  IP="${entry##*:}"

  # Si el agente NO figura en client.keys del manager, forzar re-enrolamiento limpio en el nodo
  if ! grep -qi " ${NAME} " <<<"$REGISTERED"; then
    echo "[WARN] ${NAME} no figura en client.keys de SIEM01. Limpiando key local para re-enrolar..."
    NEED_RESTART_MANAGER=1
    if [[ "$IP" == "local" ]]; then
      sudo truncate -s 0 /var/ossec/etc/client.keys 2>/dev/null || true
    else
      ssh -t "${SSH_USER}@${IP}" "sudo truncate -s 0 /var/ossec/etc/client.keys 2>/dev/null || true"
    fi
  fi
done

# Si hubo desincronización, reiniciar wazuh-manager primero para limpiar caché de wazuh-authd
if [[ "$NEED_RESTART_MANAGER" -eq 1 ]]; then
  echo "[INFO] Reiniciando wazuh-manager en SIEM01 para sincronizar authd/remoted..."
  ssh -t "${SSH_USER}@${MANAGER_IP}" "sudo systemctl restart wazuh-manager"
  sleep 5

  for entry in "${HOSTS[@]}"; do
    NAME="${entry%%:*}"
    IP="${entry##*:}"
    if ! grep -qi " ${NAME} " <<<"$REGISTERED"; then
      echo "[INFO] Reiniciando wazuh-agent en ${NAME} para completar enrolamiento..."
      if [[ "$IP" == "local" ]]; then
        sudo systemctl restart wazuh-agent
      else
        ssh -t "${SSH_USER}@${IP}" "sudo systemctl restart wazuh-agent"
      fi
    fi
  done
  sleep 10
fi

echo ""
echo "=================================================="
echo "  Verificación final en SIEM01 (${MANAGER_IP})"
echo "=================================================="
ssh -t "${SSH_USER}@${MANAGER_IP}" "sudo /var/ossec/bin/agent_control -l"
