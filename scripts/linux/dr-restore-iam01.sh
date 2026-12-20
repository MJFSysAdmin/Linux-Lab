#!/usr/bin/env bash
set -euo pipefail
SNAPSHOT_ID="${1:-latest}"
RESTIC_ENV_FILE="/etc/restic/worm.env"
RESTORE_DIR="/restore/iam01"
[[ $EUID -ne 0 ]] && { echo "Run as root"; exit 1; }
[[ ! -f "$RESTIC_ENV_FILE" ]] && { echo "Missing $RESTIC_ENV_FILE"; exit 1; }

DR_START=$(date +%s)
sed -i "s/192\.168\.0\.1/10.10.10.10/g" /etc/netplan/*.yaml 2>/dev/null || true
netplan apply 2>/dev/null || true
grep -q "backup01.corp.marcelolab.local" /etc/hosts || echo "10.10.50.10 backup01.corp.marcelolab.local backup01" >> /etc/hosts

DEBIAN_FRONTEND=noninteractive apt-get update -qq && apt-get install -y -qq docker.io docker-compose-v2 restic curl ca-certificates
systemctl enable --now docker
openssl s_client -showcerts -connect backup01.corp.marcelolab.local:9000 </dev/null 2>/dev/null | openssl x509 -outform PEM > /usr/local/share/ca-certificates/backup01-minio.crt
update-ca-certificates >/dev/null

set -a && source "$RESTIC_ENV_FILE" && set +a
mkdir -p "$RESTORE_DIR"
restic --no-lock restore "$SNAPSHOT_ID" --host IAM01 --target "$RESTORE_DIR"

cp -a "${RESTORE_DIR}/opt/iam-stack" /opt/ && cp -a "${RESTORE_DIR}/opt/guacamole" /opt/
mkdir -p /srv/guacamole/pgdata /srv/guacamole/recordings && cp -a "${RESTORE_DIR}/srv/guacamole/." /srv/guacamole/

cd /opt/iam-stack && docker compose up -d postgres
until docker exec iam-postgres pg_isready -U keycloak >/dev/null 2>&1; do sleep 1; done; sleep 2
docker exec -i iam-postgres psql -U keycloak -d postgres < "${RESTORE_DIR}/var/backups/iam01-db/iam-postgres.sql" >/dev/null
docker compose up -d

cd /opt/guacamole && docker compose up -d postgres
until docker exec guac-postgres pg_isready -U guacamole_user -d guacamole_db >/dev/null 2>&1; do sleep 1; done; sleep 2
docker exec -i guac-postgres psql -U guacamole_user -d postgres < "${RESTORE_DIR}/var/backups/iam01-db/guac-postgres.sql" >/dev/null
docker compose up -d
echo "TOTAL RTO: $(( $(date +%s) - DR_START ))s"
