#!/usr/bin/env bash
# ==============================================================================
# infra-destroy.sh
# Ejecutado por Semaphore UI (`01d - Infra: Destroy`).
# Destruye la infraestructura del proveedor seleccionado para evitar costes.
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

rm -f "${ENV_DIR}/tfplan"
echo "[INFO] Destruyendo infraestructura en '${ENV_DIR}'..."
tofu -chdir="${ENV_DIR}" init -input=false
tofu -chdir="${ENV_DIR}" destroy -auto-approve -input=false
