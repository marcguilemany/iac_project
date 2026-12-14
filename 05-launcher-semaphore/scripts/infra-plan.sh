#!/usr/bin/env bash
# ==============================================================================
# infra-plan.sh
# Ejecutado por Semaphore UI (`01b - Infra: Plan (Dry-Run)`).
# Requiere que `01a - Infra: Init & Validate` haya finalizado en SUCCESS.
# Genera `tfplan` y desbloquea `01c - Infra: Apply`.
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

if [[ ! -f "${GATE_DIR}/init.ok" ]]; then
  echo "[BLOQUEADO] Debes ejecutar y completar primero '01a - Infra: Init & Validate' para '${PROVIDER}/${ENV_NAME}'." >&2
  exit 1
fi

rm -f "${GATE_DIR}/plan.ok" "${ENV_DIR}/tfplan"

echo "[INFO] Generando plan de ejecución en '${PROVIDER}/${ENV_NAME}' (${ENV_DIR})..."
tofu -chdir="${ENV_DIR}" validate
tofu -chdir="${ENV_DIR}" plan -input=false -out=tfplan

date -u +"%Y-%m-%dT%H:%M:%SZ" > "${GATE_DIR}/plan.ok"
echo "[GATE] Paso 01b completado -> Plan guardado en '${ENV_DIR}/tfplan'. Desbloqueado '01c - Infra: Apply (Aplica Plan)'."
