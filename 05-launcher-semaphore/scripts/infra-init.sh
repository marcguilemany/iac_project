#!/usr/bin/env bash
# ==============================================================================
# infra-init.sh
# Ejecutado por Semaphore UI (`01a - Infra: Init & Validate`).
# Inicializa módulos/providers de OpenTofu y valida sintaxis sin modificar nada.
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

echo "[INFO] Inicializando y validando '${PROVIDER}/${ENV_NAME}' (${ENV_DIR})..."
tofu -chdir="${ENV_DIR}" init -input=false
tofu -chdir="${ENV_DIR}" validate
echo "[OK] Init y Validate completados correctamente para '${PROVIDER}/${ENV_NAME}'."
