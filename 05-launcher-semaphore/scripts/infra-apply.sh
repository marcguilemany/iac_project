#!/usr/bin/env bash
# ==============================================================================
# infra-apply.sh
# Ejecutado por Semaphore UI (`01 - Infra: Apply (Seleccionar Provider)`).
# Aplica OpenTofu sobre el proveedor seleccionado y genera el inventario Ansible.
# ==============================================================================
set -euo pipefail

REPO_ROOT="/workspace/rke2-rancher-platform"
PROVIDER="${INFRA_PROVIDER:-gcp}"

resolve_env_dir() {
  case "$1" in
    virtualbox|test)    echo "${REPO_ROOT}/01-infra/projects/rke2-rancher-platform/test" ;;
    docker-k3d|test-k3d) echo "${REPO_ROOT}/01-infra/projects/rke2-rancher-platform/test-k3d" ;;
    kvm-libvirt|pre)    echo "${REPO_ROOT}/01-infra/projects/rke2-rancher-platform/pre" ;;
    vsphere|pro)        echo "${REPO_ROOT}/01-infra/projects/rke2-rancher-platform/pro" ;;
    gcp|cloud-gcp)      echo "${REPO_ROOT}/01-infra/projects/rke2-rancher-platform/gcp" ;;
    *)                  echo "${REPO_ROOT}/$1" ;;
  esac
}

ENV_DIR="$(resolve_env_dir "${PROVIDER}")"

if [[ ! -d "${ENV_DIR}" ]]; then
  echo "[ERROR] Directorio de entorno no encontrado: ${ENV_DIR}" >&2
  exit 1
fi

echo "[INFO] Aplicando Fase 1 en '${ENV_DIR}'..."
tofu -chdir="${ENV_DIR}" init -input=false
tofu -chdir="${ENV_DIR}" apply -auto-approve -input=false

echo "[INFO] Generando inventario Ansible para Fase 3..."
"${REPO_ROOT}/01-infra/scripts/generate-inventory.sh" "${PROVIDER}"
