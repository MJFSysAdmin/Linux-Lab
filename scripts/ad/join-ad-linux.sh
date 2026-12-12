#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# Idempotent Active Directory Join Script (Ubuntu/Debian)
# Usage:
#   ./join-ad-linux.sh [DOMAIN] [DC_IP] [ADMIN_USER]
# ==============================================================================
DOMAIN="${1:-corp.marcelolab.local}"
DC_IP="${2:-10.10.10.10}"
ADMIN_USER="${3:-Administrator}"
REALM="${DOMAIN^^}"

echo "=================================================="
echo "  Linux-Lab | AD Domain Join (Linux)"
echo "  Host: $(hostname) | Domain: ${DOMAIN} | DC: ${DC_IP}"
echo "=================================================="

# 1. Verificar si ya está unido al dominio
if command -v realm >/dev/null 2>&1 && realm list 2>/dev/null | grep -qi "domain-name: ${DOMAIN}"; then
  echo "[ OK ] $(hostname) ya está unido a ${DOMAIN}."
  exit 0
fi

# 2. Instalar dependencias sin prompts de Kerberos
echo "[1/4] Instalando paquetes de realmd/sssd/krb5..."
sudo DEBIAN_FRONTEND=noninteractive apt-get update -qq
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq \
  realmd sssd sssd-tools libnss-sss libpam-sss \
  adcli samba-common-bin oddjob oddjob-mkhomedir packagekit krb5-user

# 3. Configurar DNS split-horizon hacia el DC
echo "[2/4] Configurando split-horizon DNS (~${DOMAIN} -> ${DC_IP})..."
IFACE="$(ip route show default | awk '{print $5; exit}')"
if [[ -n "$IFACE" ]]; then
  sudo resolvectl dns "$IFACE" "$DC_IP" || true
  sudo resolvectl domain "$IFACE" "~${DOMAIN}" || true
fi

# 4. Descubrir y unir al dominio
echo "[3/4] Descubriendo y uniendo a ${REALM}..."
realm discover "$DOMAIN" >/dev/null
sudo realm join -U "$ADMIN_USER" "$DOMAIN"

# 5. Habilitar mkhomedir y validar
echo "[4/4] Habilitando mkhomedir y validando..."
sudo pam-auth-update --enable mkhomedir
realm list
id "${ADMIN_USER}@${DOMAIN}"
echo "[ OK ] $(hostname) unido exitosamente a ${DOMAIN}."
