#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# Template de Deploy Masivo con Auto-Discovery (Linux + Windows)
# Uso:
#   ./deploy-wazuh-fleet.sh [MANAGER_IP] [VERSION] [SSH_USER]
# Variables opcionales (para reutilizar como template de otro agente):
#   SUBNETS="10.10.10 10.10.30"
#   LINUX_SCRIPT="scripts/wazuh/deploy-wazuh-linux.sh"
#   WIN_SCRIPT="scripts/wazuh/deploy-wazuh-windows.ps1"
#   INCLUDE_LOCAL="true"
# ==============================================================================
MANAGER_IP="${1:-10.10.30.40}"
WAZUH_VERSION="${2:-4.9.2-1}"
SSH_USER="${3:-administrator}"

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
LINUX_SCRIPT="${LINUX_SCRIPT:-${SCRIPT_DIR}/deploy-wazuh-linux.sh}"
WIN_SCRIPT="${WIN_SCRIPT:-${SCRIPT_DIR}/deploy-wazuh-windows.ps1}"
INCLUDE_LOCAL="${INCLUDE_LOCAL:-true}"
read -r -a SUBNET_LIST <<< "${SUBNETS:-10.10.10 10.10.30}"

echo "=================================================="
echo "  Linux-Lab | Fleet Deploy (Auto-Discovery)"
echo "  Manager: ${MANAGER_IP} | Version: ${WAZUH_VERSION}"
echo "  Subredes: ${SUBNET_LIST[*]}"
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
# ------------------------------------------------------------------------------
DISK_USAGE="$(ssh -t "${SSH_USER}@${MANAGER_IP}" "df -P / | awk 'NR==2{gsub(/%/,\"\",\$5); print \$5}'" 2>/dev/null | tr -d '\r' | tail -n1 || echo "0")"
if [[ "$DISK_USAGE" =~ ^[0-9]+$ ]] && (( DISK_USAGE >= 90 )); then
  echo "[WARN] Uso de disco en SIEM01: ${DISK_USAGE}% (>=90%). Limpiando caché de vd_updater..."
  ssh -t "${SSH_USER}@${MANAGER_IP}" "sudo /var/ossec/bin/wazuh-control stop && sudo rm -rf /var/ossec/queue/vd_updater/tmp /var/ossec/queue/vd_updater/rocksdb && sudo mkdir -p /var/ossec/queue/vd_updater/tmp /var/ossec/queue/vd_updater/rocksdb && sudo chown -R wazuh:wazuh /var/ossec/queue/vd_updater && sudo systemctl start wazuh-manager"
  echo "[ OK ] Limpieza de vd_updater completada en SIEM01."
fi

# ------------------------------------------------------------------------------
# Auto-Discovery de hosts Linux (SSH/22) y Windows (WinRM/5985 o OpenSSH/22)
# ------------------------------------------------------------------------------
discover_hosts() {
  echo ">>> Barriendo subredes (${SUBNET_LIST[*]}) en busca de hosts Linux/Windows..." >&2
  for prefix in "${SUBNET_LIST[@]}"; do
    for i in $(seq 1 254); do
      local ip="${prefix}.${i}"
      [[ "$ip" == "$MANAGER_IP" ]] && continue
      (
        # 1) Probar SSH (22/tcp) para Linux o Windows con OpenSSH
        if timeout 0.2 bash -c "</dev/tcp/${ip}/22" 2>/dev/null; then
          info="$(ssh -o BatchMode=yes -o ConnectTimeout=2 -o StrictHostKeyChecking=no \
            "${SSH_USER}@${ip}" "uname -s 2>/dev/null && hostname 2>/dev/null" 2>/dev/null || true)"
          os="$(sed -n '1p' <<<"$info" | tr -d '\r')"
          hname="$(sed -n '2p' <<<"$info" | tr -d '\r')"
          if [[ "$os" == "Linux" && -n "$hname" ]]; then
            echo "linux:${hname}:${ip}"
            exit 0
          fi
        fi
        # 2) Probar WinRM (5985/tcp) para hosts Windows sin SSH
        if timeout 0.2 bash -c "</dev/tcp/${ip}/5985" 2>/dev/null; then
          echo "windows:win-${ip//./-}:${ip}"
        fi
      ) &
    done
    wait
  done | sort -u
}

LINUX_HOSTS=()
WINDOWS_HOSTS=()

if [[ "$INCLUDE_LOCAL" == "true" ]]; then
  LOCAL_NAME="$(hostname)"
  LINUX_HOSTS+=("${LOCAL_NAME}:local")
fi

while IFS= read -r line; do
  [[ -z "$line" ]] && continue
  TYPE="${line%%:*}"
  REST="${line#*:}"
  if [[ "$TYPE" == "linux" ]]; then
    LINUX_HOSTS+=("$REST")
  elif [[ "$TYPE" == "windows" ]]; then
    WINDOWS_HOSTS+=("$REST")
  fi
done < <(discover_hosts)

echo "[INFO] Hosts Linux detectados: ${#LINUX_HOSTS[@]}"
for h in "${LINUX_HOSTS[@]}"; do echo "   - ${h}"; done
echo "[INFO] Hosts Windows detectados: ${#WINDOWS_HOSTS[@]}"
for h in "${WINDOWS_HOSTS[@]}"; do echo "   - ${h}"; done

# 1. Despliegue idempotente en flota Linux
for entry in "${LINUX_HOSTS[@]}"; do
  NAME="${entry%%:*}"
  IP="${entry##*:}"
  echo ""
  echo ">>> [LINUX] ${NAME} (${IP})"

  if [[ "$IP" == "local" ]]; then
    bash "$LINUX_SCRIPT" "$MANAGER_IP" "$WAZUH_VERSION"
  else
    scp -q "$LINUX_SCRIPT" "${SSH_USER}@${IP}:/tmp/deploy-agent-linux.sh"
    ssh -t "${SSH_USER}@${IP}" "bash /tmp/deploy-agent-linux.sh '${MANAGER_IP}' '${WAZUH_VERSION}'"
  fi
done

# 2. Reporte / despliegue en flota Windows
if [[ "${#WINDOWS_HOSTS[@]}" -gt 0 ]]; then
  echo ""
  if [[ -f "$WIN_SCRIPT" ]]; then
    for entry in "${WINDOWS_HOSTS[@]}"; do
      NAME="${entry%%:*}"
      IP="${entry##*:}"
      echo ">>> [WINDOWS] ${NAME} (${IP}) - Listo para ejecutar ${WIN_SCRIPT} vía WinRM/Ansible"
    done
  else
    echo "[INFO] Hosts Windows detectados, pero no existe ${WIN_SCRIPT}."
    echo "       Creá el script PowerShell de instalación MSI para automatizarlos."
  fi
fi

# 3. Sincronización de client.keys y limpieza de IDs huérfanos en SIEM01
echo ""
echo ">>> Sincronizando estado con SIEM01 (${MANAGER_IP})..."
REGISTERED="$(ssh -t "${SSH_USER}@${MANAGER_IP}" "sudo cat /var/ossec/etc/client.keys" 2>/dev/null | tr -d '\r' || true)"

NEED_RESTART_MANAGER=0
AGENTS_TO_RESTART=()

for entry in "${LINUX_HOSTS[@]}"; do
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
    # Validación robusta con marcadores para evitar falsos positivos por salida de PTY/sudo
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
