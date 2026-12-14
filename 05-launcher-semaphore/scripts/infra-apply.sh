#!/usr/bin/env bash
# ==============================================================================
# infra-apply.sh
# Ejecutado por Semaphore UI (`01c - Infra: Apply`).
# Aplica el fichero `tfplan` generado en `01b - Infra: Plan` (si existe) o hace
# `tofu apply -auto-approve`, y regenera `03-platform-rke2/inventory.ini`.
# ==============================================================================
set -euo pipefail

REPO_ROOT="/workspace/rke2-rancher-platform"
PROVIDER="${INFRA_PROVIDER:-gcp}"

resolve_env_dir() {
  case "$1" in
    virtualbox|test)     echo "${REPO_ROOT}/01-infra/projects/rke2-rancher-platform/test" ;;
    docker-k3d|test-k3d) echo "${REPO_ROOT}/01-infra/projects/rke2-rancher-platform/test-k3d" ;;
    kvm-libvirt|pre)     echo "${REPO_ROOT}/01-infra/projects/rke2-rancher-platform/pre" ;;
    vsphere|pro)         echo "${REPO_ROOT}/01-infra/projects/rke2-rancher-platform/pro" ;;
    gcp|cloud-gcp)       echo "${REPO_ROOT}/01-infra/projects/rke2-rancher-platform/gcp" ;;
    *)                   echo "${REPO_ROOT}/$1" ;;
  esac
}

ENV_DIR="$(resolve_env_dir "${PROVIDER}")"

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

echo "[INFO] Generando inventario Ansible para Fase 3..."
"${REPO_ROOT}/01-infra/scripts/generate-inventory.sh" "${PROVIDER}"
