#!/usr/bin/env bash
# ==============================================================================
# infra-destroy.sh
# Ejecutado por Semaphore UI (`01d - Infra: Destroy`).
# Requiere infraestructura aplicada (`01c` en SUCCESS o estado existente).
# Destruye los recursos y reinicia las marcas del flujo para ese entorno.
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

if [[ ! -f "${GATE_DIR}/applied.ok" && ! -f "${ENV_DIR}/terraform.tfstate" ]]; then
  echo "[BLOQUEADO] No consta infraestructura aplicada para '${PROVIDER}/${ENV_NAME}'. Ejecuta el flujo '01a -> 01b -> 01c' antes de destruir." >&2
  exit 1
fi

echo "[INFO] Destruyendo infraestructura en '${PROVIDER}/${ENV_NAME}' (${ENV_DIR})..."
tofu -chdir="${ENV_DIR}" destroy -auto-approve -input=false

rm -rf "${GATE_DIR}" "${ENV_DIR}/tfplan"
echo "[GATE] Paso 01d completado -> Recursos destruidos y ciclo reiniciado para '${PROVIDER}/${ENV_NAME}'."
