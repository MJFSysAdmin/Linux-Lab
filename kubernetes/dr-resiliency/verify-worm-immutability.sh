#!/usr/bin/env bash
set -euo pipefail

ENDPOINT="${S3_ENDPOINT:-http://192.168.0.51:9000}"
BUCKET="${IMMUTABLE_BUCKET:-k8s01-immutable-backups}"
TEST_KEY="worm-audit-probe-$(date +%s).txt"

echo "[1/3] Subiendo objeto de prueba al bucket WORM (${BUCKET})..."
echo "Linux-Lab Plus 09 WORM Compliance Audit" > "/tmp/${TEST_KEY}"
aws --endpoint-url "${ENDPOINT}" s3 cp "/tmp/${TEST_KEY}" "s3://${BUCKET}/${TEST_KEY}"

VERSION_ID=$(aws --endpoint-url "${ENDPOINT}" s3api list-object-versions \
  --bucket "${BUCKET}" --prefix "${TEST_KEY}" \
  --query 'Versions[0].VersionId' --output text)

echo "[2/3] Intentando borrado forzado con bypass-governance-retention (VersionId: ${VERSION_ID})..."
if aws --endpoint-url "${ENDPOINT}" s3api delete-object \
  --bucket "${BUCKET}" \
  --key "${TEST_KEY}" \
  --version-id "${VERSION_ID}" \
  --bypass-governance-retention 2>/tmp/worm_err.log; then
  echo "❌ FALLO CRÍTICO: El objeto pudo ser eliminado. Revisar modo Compliance."
  exit 1
else
  echo "✅ ÉXITO WORM: MinIO bloqueó el borrado forzado:"
  cat /tmp/worm_err.log
fi

rm -f "/tmp/${TEST_KEY}" /tmp/worm_err.log
echo "[3/3] Evidencia de inmutabilidad verificada."
