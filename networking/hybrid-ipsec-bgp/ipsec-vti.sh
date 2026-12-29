#!/usr/bin/env bash
set -euo pipefail

VTI_IF="vti0"
VTI_LOCAL="169.254.100.1/30"
VTI_REMOTE="169.254.100.2"
MARK="100"

case "${PLUTO_VERB:-}" in
  up-client)
    ip tunnel add "${VTI_IF}" local "${PLUTO_ME}" remote "${PLUTO_PEER}" mode vti key "${MARK}" || true
    ip link set "${VTI_IF}" up mtu 1400
    ip addr add "${VTI_LOCAL}" dev "${VTI_IF}" || true
    sysctl -w "net.ipv4.conf.${VTI_IF}.disable_policy=1" >/dev/null
    sysctl -w "net.ipv4.conf.${VTI_IF}.rp_filter=0" >/dev/null
    ip route replace "${VTI_REMOTE}/32" dev "${VTI_IF}"
    ;;
  down-client)
    ip tunnel del "${VTI_IF}" || true
    ;;
esac
