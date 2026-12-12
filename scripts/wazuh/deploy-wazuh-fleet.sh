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

# ------------------------------------------------------------------------------
# Preflight en SIEM01: Control de espacio en disco y limpieza de vd_updater
#
# Por qué se agrega este bloque:
# Durante el despliegue se detectó que /var/ossec/queue/vd_updater (caché
# temporal de descompresión del módulo Vulnerability Detection en Wazuh 4.9.2)
# acumuló ~38 GB, llevando la partición raíz (/) de SIEM01 al 100% de uso.
# Esto provocaba dos fallos en cadena:
#   1. wazuh-authd generaba la key en memoria pero no podía escribir
#      /var/ossec/etc/client.keys ("No space left on device"), generando
#      errores falsos de "Duplicate agent name" en los agentes.
#   2. wazuh-manager no podía reiniciarse correctamente.
#
# Solución preventiva:
# Si el uso de "/" en SIEM01 alcanza o supera el 90%, se detiene el manager,
# se purgan /var/ossec/queue/vd_updater/{tmp,rocksdb} con permisos wazuh:wazuh
# (sin globs '*' para evitar fallos de expansión en shell sin sudo) y se
# vuelve a levantar wazuh-manager antes de desplegar/enrolar agentes.
# ------------------------------------------------------------------------------
DISK_USAGE="$(ssh -t "${SSH_USER}@${MANAGER_IP}" "df -P / | awk 'NR==2{gsub(/%/,\"\",\$5); print \$5}'" | tr -d '\r' | tail -n1 || echo "0")"
if [[ "$DISK_USAGE" =~ ^[0-9]+$ ]] && (( DISK_USAGE >= 90 )); then
  echo "[WARN] Uso de disco en SIEM01: ${DISK_USAGE}% (>=90%). Limpiando caché de vd_updater..."
  ssh -t "${SSH_USER}@${MANAGER_IP}" "sudo /var/ossec/bin/wazuh-control stop && sudo rm -rf /var/ossec/queue/vd_updater/tmp /var/ossec/queue/vd_updater/rocksdb && sudo mkdir -p /var/ossec/queue/vd_updater/tmp /var/ossec/queue/vd_updater/rocksdb && sudo chown -R wazuh:wazuh /var/ossec/queue/vd_updater && sudo systemctl start wazuh-manager"
  echo "[ OK ] Limpieza de vd_updater completada en SIEM01."
fi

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
AGENTS_TO_RESTART=()
for entry in "${HOSTS[@]}"; do
  NAME="${entry%%:*}"
  IP="${entry##*:}"

  if ! grep -qi " ${NAME} " <<<"$REGISTERED"; then
    echo "[WARN] ${NAME} no figura en client.keys de SIEM01. Limpiando key local para re-enrolar..."
    NEED_RESTART_MANAGER=1
    AGENTS_TO_RESTART+=("${NAME}:${IP}")
    if [[ "$IP" == "local" ]]; then
      sudo truncate -s 0 /var/ossec/etc/client.keys 2>/dev/null || true
    else
      ssh -t "${SSH_USER}@${IP}" "sudo truncate -s 0 /var/ossec/etc/client.keys 2>/dev/null || true"
    fi
  else
    # Si figura en SIEM01 pero el host perdió su client.keys local (ej. tras purge), eliminar registro huérfano para evitar 'Duplicate agent name'
    if [[ "$IP" == "local" ]]; then
      HAS_KEY="$(sudo test -s /var/ossec/etc/client.keys && echo "__HAS_KEY_YES__" || echo "__HAS_KEY_NO__")"
    else
      HAS_KEY="$(ssh -t "${SSH_USER}@${IP}" "sudo test -s /var/ossec/etc/client.keys && echo __HAS_KEY_YES__ || echo __HAS_KEY_NO__" 2>/dev/null | tr -d '\r' || true)"
    fi
    if ! grep -q "__HAS_KEY_YES__" <<<"$HAS_KEY"; then
      OLD_ID="$(awk -v n="$NAME" 'tolower($2)==tolower(n){print $1; exit}' <<<"$REGISTERED")"
      echo "[WARN] ${NAME} (ID ${OLD_ID}) existe en SIEM01 pero sin client.keys local. Eliminando entrada huérfana..."
      if [[ -n "$OLD_ID" ]]; then
        ssh -t "${SSH_USER}@${MANAGER_IP}" "sudo /var/ossec/bin/manage_agents -r ${OLD_ID}" >/dev/null
      fi
      NEED_RESTART_MANAGER=1
      AGENTS_TO_RESTART+=("${NAME}:${IP}")
    fi
  fi
done

if [[ "$NEED_RESTART_MANAGER" -eq 1 ]]; then
  echo "[INFO] Reiniciando wazuh-manager en SIEM01 para sincronizar authd/remoted..."
  ssh -t "${SSH_USER}@${MANAGER_IP}" "sudo systemctl restart wazuh-manager"
  sleep 5

  for entry in "${AGENTS_TO_RESTART[@]}"; do
    NAME="${entry%%:*}"
    IP="${entry##*:}"
    echo "[INFO] Reiniciando wazuh-agent en ${NAME} para completar enrolamiento..."
    if [[ "$IP" == "local" ]]; then
      sudo systemctl restart wazuh-agent
    else
      ssh -t "${SSH_USER}@${IP}" "sudo systemctl restart wazuh-agent"
    fi
  done
  sleep 10
fi

echo ""
echo "=================================================="
echo "  Verificación final en SIEM01 (${MANAGER_IP})"
echo "=================================================="
ssh -t "${SSH_USER}@${MANAGER_IP}" "sudo /var/ossec/bin/agent_control -l"
