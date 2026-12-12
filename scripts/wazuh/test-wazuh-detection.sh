#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# Wazuh Detection Validation Script (Safe Purple Team Test)
# Simula actividad sospechosa inocua (EICAR + FIM + syslog) para verificar que
# wazuh-agent envía eventos y SIEM01 los correlaciona en alerts.json.
#
# Uso:
#   ./scripts/wazuh/test-wazuh-detection.sh [TARGET_IP|local] [MANAGER_IP] [SSH_USER]
# ==============================================================================
TARGET="${1:-local}"
MANAGER_IP="${2:-10.10.30.40}"
SSH_USER="${3:-administrator}"
STAMP="$(date +%Y%m%d-%H%M%S)"
TEST_FILE="/etc/wazuh-fim-test-${STAMP}.tmp"
EICAR_FILE="/tmp/eicar-test-${STAMP}.com"
MARKER="WAZUH_DETECTION_TEST_${STAMP}"

# Cadena estándar de prueba antivirus EICAR (completamente inofensiva)
EICAR_STRING='X5O!P%@AP[4\PZX54(P^)7CC)7}$EICAR-STANDARD-ANTIVIRUS-TEST-FILE!$H+H*'

echo "=================================================="
echo "  Linux-Lab | Wazuh Detection Test"
echo "  Target: ${TARGET} | Manager: ${MANAGER_IP}"
echo "  Marker: ${MARKER}"
echo "=================================================="

run_on_target() {
  local cmd="$1"
  if [[ "$TARGET" == "local" ]]; then
    bash -c "$cmd"
  else
    ssh -t "${SSH_USER}@${TARGET}" "$cmd"
  fi
}

echo ""
echo "[1/3] Creando y modificando archivo EICAR inofensivo en ${EICAR_FILE}..."
run_on_target "printf '%s\n' '${EICAR_STRING}' > '${EICAR_FILE}' && chmod 644 '${EICAR_FILE}'"

echo "[2/3] Disparando evento FIM (Syscheck) en ${TEST_FILE}..."
run_on_target "echo '${MARKER}' | sudo tee '${TEST_FILE}' >/dev/null && sleep 2 && sudo rm -f '${TEST_FILE}'"

echo "[3/3] Generando evento de prueba en syslog/journald..."
run_on_target "logger -t wazuh-purple-test 'Simulated suspicious command execution ${MARKER}'"

echo ""
echo "[INFO] Esperando 10s a que SIEM01 procese los eventos..."
sleep 10

echo ""
echo "=================================================="
echo "  Buscando evidencias en SIEM01 (${MANAGER_IP})"
echo "=================================================="
ssh -t "${SSH_USER}@${MANAGER_IP}" "sudo grep -i -E '${MARKER}|wazuh-fim-test-${STAMP}|wazuh-purple-test' /var/ossec/logs/alerts/alerts.json /var/ossec/logs/alerts/alerts.log 2>/dev/null | tail -n 15 || echo '[WARN] Aún no aparece en alerts.json (Syscheck por defecto escanea cada 12h si no tiene realtime=\"yes\" en /etc).'"

echo ""
echo "[CLEANUP] Eliminando archivo EICAR temporal en ${TARGET}..."
run_on_target "rm -f '${EICAR_FILE}'"
echo "[ OK ] Prueba finalizada. Revisá en Wazuh Dashboard: Threat Hunting / Integrity Monitoring."
