#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# Idempotent Active Directory Join Script with Auto-Discovery (Ubuntu/Debian)
# Usage:
#   ./join-ad-linux.sh [ADMIN_USER]
# Optional env:
#   SUBNETS="10.10.10 10.10.30"   (si no se pasa, autodetecta subredes locales)
# ==============================================================================
ADMIN_USER="${1:-Administrator}"

echo "=================================================="
echo "  Linux-Lab | AD Domain Join (Auto-Discovery)"
echo "  Host: $(hostname)"
echo "=================================================="

# 1. Instalar dependencias mínimas sin prompts de Kerberos
if ! command -v realm >/dev/null 2>&1 || ! command -v ldapsearch >/dev/null 2>&1; then
  echo "[1/5] Instalando paquetes de realmd/sssd/krb5/ldap-utils..."
  sudo DEBIAN_FRONTEND=noninteractive apt-get update -qq
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq \
    realmd sssd sssd-tools libnss-sss libpam-sss \
    adcli samba-common-bin oddjob oddjob-mkhomedir packagekit \
    krb5-user ldap-utils
fi

# 2. Verificar si ya está unido a algún dominio
if realm list 2>/dev/null | grep -qi "configured: kerberos-member"; then
  EXISTING_DOM="$(realm list 2>/dev/null | awk '/domain-name:/{print $2; exit}')"
  echo "[ OK ] $(hostname) ya está unido al dominio: ${EXISTING_DOM}"
  exit 0
fi

# 3. Autodetectar subredes o usar SUBNETS si fue provisto
if [[ -n "${SUBNETS:-}" ]]; then
  read -r -a SUBNET_LIST <<< "$SUBNETS"
else
  # Incluye subredes locales + rutas estáticas privadas
  mapfile -t SUBNET_LIST < <(ip -4 route show | awk '/^[0-9]+\.[0-9]+\.[0-9]+\.0\/24/ {split($1,a,"."); print a[1]"."a[2]"."a[3]}' | sort -u)
  if [[ "${#SUBNET_LIST[@]}" -eq 0 ]]; then
    SUBNET_LIST=("10.10.10" "10.10.30")
  fi
fi

echo "[2/5] Barriendo subredes (${SUBNET_LIST[*]}) en busca de Domain Controller (LDAP/389)..."
discover_dc() {
  for raw in "${SUBNET_LIST[@]}"; do
    local prefix="${raw%%/*}"; prefix="$(echo "$prefix" | awk -F. '{print $1"."$2"."$3}')"
    for i in $(seq 1 254); do
      local ip="${prefix}.${i}"
      (
        if timeout 0.2 bash -c "</dev/tcp/${ip}/389" 2>/dev/null; then
          # Consultar RootDSE anónimo para extraer el dominio real del AD
          dn="$(ldapsearch -x -H "ldap://${ip}" -b "" -s base defaultNamingContext 2>/dev/null | awk '/^defaultNamingContext:/{print $2; exit}' || true)"
          if [[ -n "$dn" ]]; then
            dom="$(echo "$dn" | sed -E 's/DC=//Ig; s/,/./g')"
            echo "${ip}:${dom}"
          fi
        fi
      ) &
    done
    wait
  done | sort -u | head -n 1
}

DC_INFO="$(discover_dc || true)"
if [[ -z "$DC_INFO" && -z "${SUBNETS:-}" ]]; then
  echo "[WARN] No se encontró un DC en (${SUBNET_LIST[*]})."
  read -r -p "Ingresá subredes /24 separadas por espacio (ej: 10.10.10 10.10.30): " EXTRA_SUBNETS
  if [[ -n "$EXTRA_SUBNETS" ]]; then
    read -r -a SUBNET_LIST <<< "$EXTRA_SUBNETS"
    echo "[2/5] Barriendo subredes (${SUBNET_LIST[*]}) en busca de Domain Controller (LDAP/389)..."
    DC_INFO="$(discover_dc || true)"
  fi
fi

if [[ -z "$DC_INFO" ]]; then
  echo "[FAIL] No se encontró ningún Domain Controller con LDAP/389 accesible."
  exit 1
fi

DC_IP="${DC_INFO%%:*}"
DOMAIN="${DC_INFO##*:}"
REALM="${DOMAIN^^}"

echo ""
echo ">>> Dominio descubierto:"
echo "    Domain : ${DOMAIN}"
echo "    Realm  : ${REALM}"
echo "    DC IP  : ${DC_IP}"
echo ""

read -r -p "¿Continuar y unir $(hostname) a ${DOMAIN}? [s/N]: " CONFIRM
if [[ ! "$CONFIRM" =~ ^[sSyY]$ ]]; then
  echo "[INFO] Operación cancelada por el usuario."
  exit 0
fi

# 4. Configurar DNS split-horizon hacia el DC descubierto
echo "[3/5] Configurando split-horizon DNS (~${DOMAIN} -> ${DC_IP})..."
IFACE="$(ip route show default | awk '{print $5; exit}')"
if [[ -n "$IFACE" ]]; then
  sudo resolvectl dns "$IFACE" "$DC_IP" || true
  sudo resolvectl domain "$IFACE" "~${DOMAIN}" || true
fi

# 5. Descubrir vía Kerberos y unir al dominio
echo "[4/5] Uniendo a ${REALM}..."
realm discover "$DOMAIN" >/dev/null
sudo realm join -U "$ADMIN_USER" "$DOMAIN"

# 6. Habilitar mkhomedir y validar
echo "[5/5] Habilitando mkhomedir y validando..."
sudo pam-auth-update --enable mkhomedir
realm list
id "${ADMIN_USER}@${DOMAIN}"
echo "[ OK ] $(hostname) unido exitosamente a ${DOMAIN}."
