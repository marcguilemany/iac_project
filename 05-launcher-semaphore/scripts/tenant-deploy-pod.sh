#!/usr/bin/env bash
# ==============================================================================
# tenant-deploy-pod.sh
# Ejecutado por Semaphore UI (`04c - Tenant: Desplegar / Actualizar Pod NGINX (Helm)`).
# Despliega el Helm Chart `04-product-workloads/charts/sap-b1-tenant` en el
# clúster RKE2 usando el `fleet.yaml` del tenant (o valores directos si aún no existe).
# ==============================================================================
set -euo pipefail

REPO_ROOT="/workspace/rke2-rancher-platform"
CHART_DIR="${REPO_ROOT}/04-product-workloads/charts/sap-b1-tenant"
DEFAULT_KUBECONFIG="${REPO_ROOT}/03-platform-rke2/kubeconfigs/rke2-prod.yaml"

for arg in "$@"; do
  case "${arg}" in
    TENANT_NAME=*)       TENANT_NAME="${arg#*=}" ;;
    TENANT_REGION=*)     TENANT_REGION="${arg#*=}" ;;
    TARGET_KUBECONFIG=*) TARGET_KUBECONFIG="${arg#*=}" ;;
  esac
done

TENANT_NAME="${TENANT_NAME:-}"
TENANT_REGION="${TENANT_REGION:-europa}"
KUBECONFIG_FILE="${TARGET_KUBECONFIG:-${DEFAULT_KUBECONFIG}}"

if [[ -z "${TENANT_NAME}" ]]; then
  echo "[ERROR] Debes indicar TENANT_NAME (ej. seidor-argentina, mexico, colombia, chile)." >&2
  exit 1
fi

if [[ ! -f "${KUBECONFIG_FILE}" ]]; then
  echo "[ERROR] No se encuentra el kubeconfig del clúster en '${KUBECONFIG_FILE}'." >&2
  echo "        Descarga el kubeconfig de 'rke2-prod-cluster' desde Rancher UI y guárdalo en:" >&2
  echo "        03-platform-rke2/kubeconfigs/rke2-prod.yaml" >&2
  exit 1
fi

FLEET_FILE="${REPO_ROOT}/04-product-workloads/tenants/${TENANT_REGION}/${TENANT_NAME}/fleet.yaml"
if [[ ! -f "${FLEET_FILE}" ]]; then
  echo "[ERROR] No existe '${FLEET_FILE}'. Ejecuta primero '04b - Tenant: Generar Manifiesto GitOps (fleet.yaml)'." >&2
  exit 1
fi

NAMESPACE="tenant-${TENANT_NAME}"
RELEASE_NAME="sap-b1-${TENANT_NAME}"

TMP_VALUES="$(mktemp /tmp/tenant-values.XXXXXX)"
trap 'rm -f "${TMP_VALUES}"' EXIT

# Extraer bloque `helm.values` desde fleet.yaml a un fichero temporal de values para Helm
python3 - "${FLEET_FILE}" "${TMP_VALUES}" <<'PY'
import sys, yaml
src, dst = sys.argv[1], sys.argv[2]
data = yaml.safe_load(open(src))
values = (data or {}).get("helm", {}).get("values", {})
with open(dst, "w") as f:
    yaml.safe_dump(values, f, sort_keys=False)
PY

echo "[INFO] Validando Helm Chart '${CHART_DIR}'..."
helm lint "${CHART_DIR}" -f "${TMP_VALUES}"

echo "[INFO] Desplegando release '${RELEASE_NAME}' en namespace '${NAMESPACE}'..."
helm upgrade --install "${RELEASE_NAME}" "${CHART_DIR}" \
  --kubeconfig "${KUBECONFIG_FILE}" \
  --kube-insecure-skip-tls-verify \
  --namespace "${NAMESPACE}" \
  -f "${TMP_VALUES}"

echo "[INFO] Esperando a que los Pods NGINX estén Ready..."
kubectl --kubeconfig "${KUBECONFIG_FILE}" --insecure-skip-tls-verify -n "${NAMESPACE}" \
  rollout status "deployment/sap-b1-proxy-${TENANT_NAME}" --timeout=180s

echo ""
echo "[OK] Tenant '${TENANT_NAME}' desplegado correctamente. Estado de recursos:"
kubectl --kubeconfig "${KUBECONFIG_FILE}" --insecure-skip-tls-verify -n "${NAMESPACE}" \
  get pods,svc,pdb,networkpolicy -o wide
