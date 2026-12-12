#!/usr/bin/env bash
# ==============================================================================
# Script: deploy-agents.sh
# Purpose: Idempotently deploy and configure Zabbix Agent and Wazuh Agent on
#          Debian/Ubuntu-based hosts and Proxmox VE hypervisors.
# Usage:   sudo ./deploy-agents.sh
# ==============================================================================

set -euo pipefail

# --- Configuration ---
ZABBIX_SERVER="10.10.10.20"
WAZUH_MANAGER="10.10.30.40"
HOST_NAME="$(hostname -s)"

# --- Logging helpers for clear operator feedback ---
log_info()  { printf '[INFO]  %s\n' "$1"; }
log_ok()    { printf '[OK]    %s\n' "$1"; }
log_warn()  { printf '[WARN]  %s\n' "$1"; }
log_error() { printf '[ERROR] %s\n' "$1" >&2; }

# --- Trap unexpected errors and report the failing line ---
trap 'log_error "Script failed at line ${LINENO}. Aborting."; exit 1' ERR

# --- Block 1: Privilege validation ---
# Ensures the script is executed with root privileges required for package
# installation, service management, and configuration edits.
if [[ "${EUID}" -ne 0 ]]; then
  log_error "This script must be run as root (use: sudo ./deploy-agents.sh)."
  exit 1
fi

log_info "Starting agent deployment on host '${HOST_NAME}'..."

# --- Block 2: Network & firewall pre-flight check ---
# Verifies TCP reachability to MON01 (Zabbix 10051) and SIEM01 (Wazuh 1514/1515)
# before making any local changes to avoid partial or broken installations.
log_info "[1/4] Checking TCP connectivity to MON01 and SIEM01..."
CONNECTIVITY_OK=true
for target in "${ZABBIX_SERVER}:10051" "${WAZUH_MANAGER}:1514" "${WAZUH_MANAGER}:1515"; do
  host="${target%:*}"
  port="${target#*:}"
  if timeout 3 bash -c "</dev/tcp/${host}/${port}" 2>/dev/null; then
    log_ok "Reachable: ${host}:${port}"
  else
    log_error "Unreachable: ${host}:${port} (verify routing and FW01 rules)"
    CONNECTIVITY_OK=false
  fi
done

if [[ "${CONNECTIVITY_OK}" != true ]]; then
  log_error "Pre-flight connectivity checks failed. Fix FW01/routing and re-run."
  exit 2
fi

# --- Block 3: Zabbix Agent installation and configuration ---
# Installs zabbix-agent if absent, configures Server/ServerActive/Hostname and
# HostMetadata=Linux for Zabbix Auto-registration, and enables the service.
log_info "[2/4] Deploying and configuring Zabbix Agent..."
if ! dpkg -s zabbix-agent >/dev/null 2>&1; then
  log_info "Installing zabbix-agent package..."
  if ! apt-get update -qq || ! DEBIAN_FRONTEND=noninteractive apt-get install -y -qq zabbix-agent; then
    log_error "Failed to install zabbix-agent via apt."
    exit 3
  fi
  log_ok "zabbix-agent installed."
else
  log_ok "zabbix-agent is already installed. Updating configuration."
fi

ZBX_CONF="/etc/zabbix/zabbix_agentd.conf"
if [[ ! -f "${ZBX_CONF}" ]]; then
  log_error "Configuration file not found: ${ZBX_CONF}"
  exit 3
fi

sed -i "s/^Server=.*/Server=${ZABBIX_SERVER}/" "${ZBX_CONF}"
sed -i "s/^ServerActive=.*/ServerActive=${ZABBIX_SERVER}/" "${ZBX_CONF}"
sed -i "s/^Hostname=.*/Hostname=${HOST_NAME}/" "${ZBX_CONF}"

if grep -q "^#\? *HostMetadata=" "${ZBX_CONF}"; then
  sed -i "s/^#\? *HostMetadata=.*/HostMetadata=Linux/" "${ZBX_CONF}"
else
  echo "HostMetadata=Linux" >> "${ZBX_CONF}"
fi

if systemctl enable --now zabbix-agent && systemctl restart zabbix-agent; then
  log_ok "zabbix-agent configured and running (${HOST_NAME} -> ${ZABBIX_SERVER})."
else
  log_error "Failed to start zabbix-agent service. Check: journalctl -u zabbix-agent -n 20"
  exit 3
fi

# --- Block 4: Wazuh Agent installation and configuration ---
# Adds the official Wazuh 4.x APT repository if missing, installs wazuh-agent
# with auto-enrollment variables pointing to SIEM01, and enables the service.
log_info "[3/4] Deploying and configuring Wazuh Agent..."
if ! dpkg -s wazuh-agent >/dev/null 2>&1; then
  if [[ ! -f /usr/share/keyrings/wazuh.gpg ]]; then
    log_info "Importing Wazuh GPG key..."
    if ! curl -fsSL https://packages.wazuh.com/key/GPG-KEY-WAZUH | \
      gpg --no-default-keyring --keyring gnupg-ring:/usr/share/keyrings/wazuh.gpg --import; then
      log_error "Failed to import Wazuh GPG key."
      exit 4
    fi
    chmod 644 /usr/share/keyrings/wazuh.gpg
  fi

  echo "deb [signed-by=/usr/share/keyrings/wazuh.gpg] https://packages.wazuh.com/4.x/apt/ stable main" \
    > /etc/apt/sources.list.d/wazuh.list

  log_info "Installing wazuh-agent package (Manager: ${WAZUH_MANAGER})..."
  if ! apt-get update -qq || \
     ! WAZUH_MANAGER="${WAZUH_MANAGER}" WAZUH_AGENT_NAME="${HOST_NAME}" \
       DEBIAN_FRONTEND=noninteractive apt-get install -y -qq wazuh-agent; then
    log_error "Failed to install wazuh-agent via apt."
    exit 4
  fi
  log_ok "wazuh-agent installed."
else
  log_ok "wazuh-agent is already installed. Ensuring service is running."
fi

systemctl daemon-reload
if systemctl enable --now wazuh-agent; then
  log_ok "wazuh-agent running (${HOST_NAME} -> ${WAZUH_MANAGER})."
else
  log_error "Failed to start wazuh-agent service. Check: journalctl -u wazuh-agent -n 20"
  exit 4
fi

# --- Block 5: Final service health summary ---
# Prints final operational status so the operator can confirm both agents at a glance.
log_info "[4/4] Verifying final service status..."
ZBX_STATE="$(systemctl is-active zabbix-agent || true)"
WZH_STATE="$(systemctl is-active wazuh-agent || true)"

log_info "Summary for '${HOST_NAME}':"
log_info "  - zabbix-agent : ${ZBX_STATE}"
log_info "  - wazuh-agent  : ${WZH_STATE}"

if [[ "${ZBX_STATE}" == "active" && "${WZH_STATE}" == "active" ]]; then
  log_ok "Deployment completed successfully."
  exit 0
else
  log_warn "One or more services are not active. Review logs above."
  exit 5
fi
