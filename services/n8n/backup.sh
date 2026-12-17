#!/usr/bin/env bash
# Backup automatizado de base de datos SQLite y workflows de n8n
# Automated backup of n8n SQLite database and workflows
set -euo pipefail

BACKUP_DIR="/opt/n8n/backups"
TIMESTAMP=$(date +"%Y%m%d_%H%M%S")
mkdir -p "$BACKUP_DIR"

tar -czf "${BACKUP_DIR}/n8n_backup_${TIMESTAMP}.tar.gz" -C /opt/n8n data .env
find "$BACKUP_DIR" -type f -name "n8n_backup_*.tar.gz" -mtime +14 -delete
echo "[OK] Backup generado / Backup created: ${BACKUP_DIR}/n8n_backup_${TIMESTAMP}.tar.gz"
