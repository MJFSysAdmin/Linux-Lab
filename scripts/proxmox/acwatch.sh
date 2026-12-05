#!/bin/sh
# Log AC loss and shut the node down cleanly if the battery gets low.
# Installed on the Proxmox node as /usr/local/sbin/acwatch.sh, run by cron every minute.
LOW=${LOW:-20}
AC_FILE=${AC_FILE:-/sys/class/power_supply/AC/online}
BAT_FILE=${BAT_FILE:-/sys/class/power_supply/BAT0/capacity}
ac=$(cat "$AC_FILE" 2>/dev/null)
bat=$(cat "$BAT_FILE" 2>/dev/null)
[ "$ac" = "0" ] || exit 0
logger -t acwatch "AC OFFLINE - battery ${bat}%"
case "$bat" in ''|*[!0-9]*) exit 0 ;; esac
if [ "$bat" -le "$LOW" ]; then
  logger -t acwatch "Battery ${bat}% <= ${LOW}% on battery: clean shutdown"
  [ -n "$DRY" ] || /sbin/shutdown -h now "acwatch: low battery"
fi
