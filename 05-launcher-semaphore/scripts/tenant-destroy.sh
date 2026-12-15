#!/usr/bin/env bash
# ==============================================================================
# tenant-destroy.sh
# Ejecutado por Semaphore UI (`04e - Tenant: Eliminar Tenant (Pod + Namespace)`).
# Desinstala el release Helm del tenant y opcionalmente borra su Namespace.
# ==============================================================================
set -euo pipefail

REPO_ROOT="/workspace/rke2-rancher-platform"
DEFAULT_KUBECONFIG="${REPO_ROOT}/03-platform-rke2/kubeconfigs/rke2-prod.yaml"

for arg in "$@"; do
  case "${arg}" in
    TENANT_NAME=*)       TENANT_NAME="${arg#*=}" ;;
    DELETE_NAMESPACE=*)  DELETE_NAMESPACE="${arg#*=}" ;;
    TARGET_KUBECONFIG=*) TARGET_KUBECONFIG="${arg#*=}" ;;
  esac
done

TENANT_NAME="${TENANT_NAME:-}"
DELETE_NAMESPACE="${DELETE_NAMESPACE:-true}"
KUBECONFIG_FILE="${TARGET_KUBECONFIG:-${DEFAULT_KUBECONFIG}}"

if [[ -z "${TENANT_NAME}" ]]; then
  echo "[ERROR] Debes indicar TENANT_NAME (ej. mexico, colombia, chile)." >&2
  exit 1
fi

if [[ ! -f "${KUBECONFIG_FILE}" ]]; then
  echo "[ERROR] No se encuentra el kubeconfig del clúster en '${KUBECONFIG_FILE}'." >&2
  exit 1
fi

NAMESPACE="tenant-${TENANT_NAME}"
RELEASE_NAME="sap-b1-${TENANT_NAME}"

echo "[INFO] Desinstalando release Helm '${RELEASE_NAME}' en '${NAMESPACE}'..."
helm uninstall "${RELEASE_NAME}" \
  --kubeconfig "${KUBECONFIG_FILE}" \
  --kube-insecure-skip-tls-verify \
  --namespace "${NAMESPACE}" 2>/dev/null || echo "[WARN] Release '${RELEASE_NAME}' no existía."

if [[ "${DELETE_NAMESPACE}" == "true" ]]; then
  echo "[INFO] Eliminando Namespace '${NAMESPACE}'..."
  kubectl --kubeconfig "${KUBECONFIG_FILE}" --insecure-skip-tls-verify \
    delete namespace "${NAMESPACE}" --ignore-not-found=true
fi

echo "[OK] Limpieza de tenant '${TENANT_NAME}' completada."
