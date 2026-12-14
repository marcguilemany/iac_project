#!/usr/bin/env bash
# ==============================================================================
# infra-apply.sh
# Ejecutado por Semaphore UI (`01c - Infra: Apply (Aplica Plan)`).
# Aplica el fichero `tfplan` generado en `01b - Infra: Plan` (si existe) o hace
# `tofu apply -auto-approve`, y regenera `03-platform-rke2/inventory.ini`.
# ==============================================================================
set -euo pipefail

REPO_ROOT="/workspace/rke2-rancher-platform"

# Semaphore UI pasa las Survey Variables a scripts bash como argumentos KEY=VALUE
for arg in "$@"; do
  case "${arg}" in
    INFRA_PROVIDER=*) INFRA_PROVIDER="${arg#*=}" ;;
    INFRA_ENV=*)      INFRA_ENV="${arg#*=}" ;;
  esac
done

PROVIDER="${INFRA_PROVIDER:-virtualbox}"
ENV_NAME="${INFRA_ENV:-test}"

ENV_DIR="${REPO_ROOT}/01-infra/projects/rke2-rancher-platform/${PROVIDER}/${ENV_NAME}"

if [[ ! -d "${ENV_DIR}" ]]; then
  echo "[ERROR] Directorio de entorno no encontrado: ${ENV_DIR}" >&2
  exit 1
fi

tofu -chdir="${ENV_DIR}" init -input=false

if [[ -f "${ENV_DIR}/tfplan" ]]; then
  echo "[INFO] Aplicando el plan previamente revisado (${ENV_DIR}/tfplan)..."
  tofu -chdir="${ENV_DIR}" apply -input=false tfplan
  rm -f "${ENV_DIR}/tfplan"
else
  echo "[WARN] No se encontró '${ENV_DIR}/tfplan'; aplicando directamente (recomendado ejecutar '01b - Infra: Plan' antes)."
  tofu -chdir="${ENV_DIR}" apply -auto-approve -input=false
fi

echo "[INFO] Generando inventario Ansible para Fase 3 (${PROVIDER}/${ENV_NAME})..."
"${REPO_ROOT}/01-infra/scripts/generate-inventory.sh" "${PROVIDER}" "${ENV_NAME}"
