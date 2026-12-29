#!/usr/bin/env bash
# ==============================================================================
# Script: setup-clamshell-mode.sh
# Descripción: Habilita modo clamshell (tapa cerrada) en Ubuntu GNOME (Wayland)
#              con wake por periféricos Bluetooth y salida HDMI estable (Intel).
# Uso: sudo ./setup-clamshell-mode.sh [usuario_sesion]
# ==============================================================================

set -euo pipefail

if [[ $EUID -ne 0 ]]; then
   echo "[ERROR] Ejecutá este script como root (sudo $0)."
   exit 1
fi

TARGET_USER="${1:-${SUDO_USER:-}}"
if [[ -z "$TARGET_USER" ]] || ! id "$TARGET_USER" &>/dev/null; then
    echo "[ERROR] No se pudo determinar el usuario de escritorio. Pasalo como argumento: sudo $0 <usuario>"
    exit 1
fi

TARGET_HOME=$(getent passwd "$TARGET_USER" | cut -d: -f6)
echo "[INFO] Configurando modo clamshell para el usuario: $TARGET_USER ($TARGET_HOME)"

# ------------------------------------------------------------------------------
# 1. Estabilizar link training HDMI en GPUs Intel (desactivar PSR)
# ------------------------------------------------------------------------------
if lspci -nn | grep -qiE "VGA.*Intel|Display.*Intel"; then
    echo "[1/5] GPU Intel detectada -> Configurando i915 enable_psr=0..."
    echo "options i915 enable_psr=0" > /etc/modprobe.d/i915-hdmi-fix.conf
    update-initramfs -u
else
    echo "[1/5] GPU no Intel detectada -> Omitiendo ajuste de i915."
fi

# ------------------------------------------------------------------------------
# 2. Evitar autosuspend del controlador Bluetooth y habilitar wake USB
# ------------------------------------------------------------------------------
echo "[2/5] Detectando controlador Bluetooth USB y configurando reglas udev..."
BT_SYS_PATH=""
for dev in /sys/bus/usb/devices/*; do
    if [[ -f "$dev/bDeviceClass" ]] && [[ "$(cat "$dev/bDeviceClass" 2>/dev/null)" == "e0" ]]; then
        # Clase e0 (Wireless Controller) / Subclase 01 / Protocolo 01 = Bluetooth
        if [[ "$(cat "$dev/bDeviceSubClass" 2>/dev/null)" == "01" ]] && [[ "$(cat "$dev/bDeviceProtocol" 2>/dev/null)" == "01" ]]; then
            BT_SYS_PATH="$dev"
            break
        fi
    fi
done

if [[ -n "$BT_SYS_PATH" ]]; then
    BT_KERNEL_NAME=$(basename "$BT_SYS_PATH")
    ROOT_HUB_NAME=$(echo "$BT_KERNEL_NAME" | cut -d'-' -f1)
    ROOT_HUB_KERNEL="usb${ROOT_HUB_NAME}"
    echo "      -> Controlador BT hallado en: $BT_KERNEL_NAME (Root Hub: $ROOT_HUB_KERNEL)"

    cat << EOF > /etc/udev/rules.d/99-usb-wakeup.rules
# Habilitar wakeup en dispositivos USB que lo soporten
ACTION=="add|change", SUBSYSTEM=="usb", ATTR{power/wakeup}=="disabled", ATTR{power/wakeup}="enabled"
# Evitar autosuspend eléctrico en el controlador Bluetooth y su Root Hub durante s2idle
ACTION=="add|change", SUBSYSTEM=="usb", KERNEL=="${ROOT_HUB_KERNEL}|${BT_KERNEL_NAME}", ATTR{power/control}="on"
EOF

    udevadm control --reload-rules
    echo "on" > "/sys/bus/usb/devices/${ROOT_HUB_KERNEL}/power/control" 2>/dev/null || true
    echo "on" > "/sys/bus/usb/devices/${BT_KERNEL_NAME}/power/control" 2>/dev/null || true
    echo "enabled" > "/sys/bus/usb/devices/${ROOT_HUB_KERNEL}/power/wakeup" 2>/dev/null || true
    echo "enabled" > "/sys/bus/usb/devices/${BT_KERNEL_NAME}/power/wakeup" 2>/dev/null || true
else
    echo "      -> [WARN] No se detectó controlador Bluetooth USB interno. Creando regla genérica de wakeup."
    echo 'ACTION=="add|change", SUBSYSTEM=="usb", ATTR{power/wakeup}=="disabled", ATTR{power/wakeup}="enabled"' > /etc/udev/rules.d/99-usb-wakeup.rules
    udevadm control --reload-rules
fi

# ------------------------------------------------------------------------------
# 3. Configurar systemd-logind para ignorar cierre de tapa con monitor/corriente
# ------------------------------------------------------------------------------
echo "[3/5] Configurando políticas de tapa en /etc/systemd/logind.conf..."
LOGIND_CONF="/etc/systemd/logind.conf"
cp -n "$LOGIND_CONF" "${LOGIND_CONF}.bak"

set_logind_param() {
    local key="$1"
    local val="$2"
    if grep -qE "^#?${key}=" "$LOGIND_CONF"; then
        sed -i "s/^#\?${key}=.*/${key}=${val}/" "$LOGIND_CONF"
    else
        echo "${key}=${val}" >> "$LOGIND_CONF"
    fi
}

set_logind_param "HandleLidSwitch" "suspend"
set_logind_param "HandleLidSwitchExternalPower" "ignore"
set_logind_param "HandleLidSwitchDocked" "ignore"

# ------------------------------------------------------------------------------
# 4. Configurar GNOME (gsettings) para no suspender con monitor externo
# ------------------------------------------------------------------------------
echo "[4/5] Ajustando GNOME power settings para $TARGET_USER..."
TARGET_UID=$(id -u "$TARGET_USER")
if [[ -S "/run/user/${TARGET_UID}/bus" ]]; then
    sudo -u "$TARGET_USER" DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/${TARGET_UID}/bus" \
        gsettings set org.gnome.settings-daemon.plugins.power lid-close-suspend-with-external-monitor false || true
else
    echo "      -> [INFO] Sin sesión gráfica activa; omitiendo gsettings en vivo."
fi

# ------------------------------------------------------------------------------
# 5. Sincronizar monitors.xml del usuario hacia GDM (pantalla de login)
# ------------------------------------------------------------------------------
echo "[5/5] Sincronizando configuración de monitores hacia GDM..."
if [[ -f "${TARGET_HOME}/.config/monitors.xml" ]]; then
    GDM_USER=$(getent passwd gdm gdm3 | head -n1 | cut -d: -f1)
    GDM_HOME=$(getent passwd "$GDM_USER" | cut -d: -f6)
    mkdir -p "${GDM_HOME}/.config"
    cp "${TARGET_HOME}/.config/monitors.xml" "${GDM_HOME}/.config/monitors.xml"
    chown -R "${GDM_USER}:${GDM_USER}" "${GDM_HOME}/.config"
    echo "      -> Copiado a ${GDM_HOME}/.config/monitors.xml"
else
    echo "      -> [WARN] No existe ${TARGET_HOME}/.config/monitors.xml. Configurá el monitor externo como Pantalla Única en Ajustes -> Pantallas y volvé a correr este script."
fi

echo "=============================================================================="
echo "[OK] Configuración completada. Reiniciá el equipo para aplicar initramfs y logind."
echo "=============================================================================="