#!/usr/bin/env bash
# ==============================================================================
# infra-apply.sh
# Ejecutado por Semaphore UI (`01c - Infra: Apply (Aplica Plan)`).
# Requiere un `tfplan` válido generado en `01b - Infra: Plan (Dry-Run)`.
# Al terminar, consume el `tfplan`, genera `inventory.ini` y desbloquea `01d`.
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

if [[ ! -f "${GATE_DIR}/plan.ok" || ! -f "${ENV_DIR}/tfplan" ]]; then
  echo "[BLOQUEADO] No existe un plan validado para '${PROVIDER}/${ENV_NAME}'. Ejecuta y revisa primero '01b - Infra: Plan (Dry-Run)'." >&2
  exit 1
fi

echo "[INFO] Aplicando el plan previamente revisado (${ENV_DIR}/tfplan)..."
tofu -chdir="${ENV_DIR}" apply -input=false tfplan

# Consumir el plan para evitar reaplicar planes obsoletos y desbloquear Destroy
rm -f "${ENV_DIR}/tfplan" "${GATE_DIR}/plan.ok"
date -u +"%Y-%m-%dT%H:%M:%SZ" > "${GATE_DIR}/applied.ok"

echo "[INFO] Generando inventario Ansible para Fase 3 (${PROVIDER}/${ENV_NAME})..."
"${REPO_ROOT}/01-infra/scripts/generate-inventory.sh" "${PROVIDER}" "${ENV_NAME}"

echo "[GATE] Paso 01c completado -> Desbloqueado '01d - Infra: Destroy' y listo para Fase 3."
