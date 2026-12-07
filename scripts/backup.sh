#!/usr/bin/env bash
# Backup of the Vaultwarden data: consistent SQLite copy + keys + attachments + sends + config.
# Run as root (the container writes ./data as root):  sudo ./backup.sh
# Variables: BACKUP_DIR (default ./backups), KEEP (backups to keep, default 14),
#            BACKUP_OWNER (user that will own the files; defaults to the sudo user)
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"

DATA=./data
OUT=${BACKUP_DIR:-./backups}
KEEP=${KEEP:-14}

[[ -f $DATA/db.sqlite3 ]] || { echo "No $DATA/db.sqlite3 here." >&2; exit 1; }
command -v sqlite3 >/dev/null || { echo "Install sqlite3 first: sudo apt install sqlite3" >&2; exit 1; }

stamp=$(date +%Y%m%d-%H%M%S)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$OUT"
chmod 700 "$OUT"

# online backup: safe while the container is running
sqlite3 "$DATA/db.sqlite3" ".backup '$tmp/db.sqlite3'"
result=$(sqlite3 "$tmp/db.sqlite3" "PRAGMA integrity_check;")
[[ $result == ok ]] || { echo "Integrity check failed: $result" >&2; exit 1; }

for item in "$DATA"/rsa_key* "$DATA/attachments" "$DATA/sends" "$DATA/config.json"; do
  if [[ -e $item ]]; then cp -a "$item" "$tmp/"; fi
done

file="$OUT/vaultwarden-$stamp.tar.gz"
tar -C "$tmp" -czf "$file" .
chmod 600 "$file"
owner=${BACKUP_OWNER:-${SUDO_USER:-}}   # cron runs as root: set BACKUP_OWNER so the files can be pulled over SSH
if [[ -n $owner ]]; then chown -R "$owner" "$OUT"; fi

# retention
ls -1t "$OUT"/vaultwarden-*.tar.gz | tail -n +$((KEEP + 1)) | xargs -r rm -f

echo "Backup written: $file ($(du -h "$file" | cut -f1)), integrity: $result"
