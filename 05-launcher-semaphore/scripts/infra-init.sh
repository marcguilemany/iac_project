#!/usr/bin/env bash
# ==============================================================================
# infra-init.sh
# Ejecutado por Semaphore UI (`01a - Infra: Init & Validate`).
# Inicializa módulos/providers de OpenTofu, valida sintaxis y desbloquea `01b`.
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
GATE_DIR="${ENV_DIR}/.semaphore-gate"

if [[ ! -d "${ENV_DIR}" ]]; then
  echo "[ERROR] Directorio de entorno no encontrado: ${ENV_DIR}" >&2
  exit 1
fi

echo "[INFO] Inicializando y validando '${PROVIDER}/${ENV_NAME}' (${ENV_DIR})..."
tofu -chdir="${ENV_DIR}" init -input=false
tofu -chdir="${ENV_DIR}" validate

mkdir -p "${GATE_DIR}"
rm -f "${GATE_DIR}/plan.ok" "${ENV_DIR}/tfplan"
date -u +"%Y-%m-%dT%H:%M:%SZ" > "${GATE_DIR}/init.ok"

echo "[GATE] Paso 01a completado -> Desbloqueado '01b - Infra: Plan (Dry-Run)' para '${PROVIDER}/${ENV_NAME}'."
