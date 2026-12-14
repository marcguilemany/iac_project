#!/usr/bin/env bash
# ==============================================================================
# infra-plan.sh
# Ejecutado por Semaphore UI (`01b - Infra: Plan (Dry-Run)`).
# Ejecuta `tofu init`, `tofu validate` y `tofu plan -out=tfplan` sin aplicar cambios.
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

echo "[INFO] Generando plan de ejecución en '${PROVIDER}/${ENV_NAME}' (${ENV_DIR})..."
tofu -chdir="${ENV_DIR}" init -input=false
tofu -chdir="${ENV_DIR}" validate
tofu -chdir="${ENV_DIR}" plan -input=false -out=tfplan
echo "[OK] Plan guardado en '${ENV_DIR}/tfplan'. Revisa la salida y lanza '01c - Infra: Apply' si es correcto."
