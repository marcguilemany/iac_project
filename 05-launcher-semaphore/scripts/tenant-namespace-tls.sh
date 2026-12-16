#!/usr/bin/env bash
# ==============================================================================
# tenant-namespace-tls.sh
# Ejecutado por Semaphore UI (`04a - Tenant: Crear Namespace y Secret TLS`).
# Crea el Namespace aislado `tenant-<TENANT_NAME>` y el Secret TLS `<TENANT_NAME>-tls`.
# Si no se indican ficheros de certificado, genera un certificado autofirmado
# válido para pruebas inmediatas en laboratorio.
# ==============================================================================
set -euo pipefail

REPO_ROOT="/workspace/rke2-rancher-platform"
DEFAULT_KUBECONFIG="${REPO_ROOT}/03-platform-rke2/kubeconfigs/rke2-prod.yaml"

for arg in "$@"; do
  case "${arg}" in
    TENANT_NAME=*)       TENANT_NAME="${arg#*=}" ;;
    TENANT_REGION=*)     TENANT_REGION="${arg#*=}" ;;
    TENANT_HOSTNAME=*)   TENANT_HOSTNAME="${arg#*=}" ;;
    TENANT_DOMAIN=*)     TENANT_DOMAIN="${arg#*=}" ;;
    TLS_CERT_PATH=*)     TLS_CERT_PATH="${arg#*=}" ;;
    TLS_KEY_PATH=*)      TLS_KEY_PATH="${arg#*=}" ;;
    TARGET_KUBECONFIG=*) TARGET_KUBECONFIG="${arg#*=}" ;;
  esac
done

TENANT_NAME="${TENANT_NAME:-}"
TENANT_REGION="${TENANT_REGION:-europa}"
TENANT_HOSTNAME="${TENANT_HOSTNAME:-}"
TENANT_DOMAIN="${TENANT_DOMAIN:-sapb1.local}"
if [[ -n "${TENANT_HOSTNAME}" ]]; then
  TENANT_FQDN="${TENANT_HOSTNAME}.${TENANT_DOMAIN}"
else
  TENANT_FQDN="${TENANT_DOMAIN}"
fi
TLS_CERT_PATH="${TLS_CERT_PATH:-}"
TLS_KEY_PATH="${TLS_KEY_PATH:-}"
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

NAMESPACE="tenant-${TENANT_NAME}"
SECRET_NAME="${TENANT_NAME}-tls"

echo "[INFO] Creando/asegurando Namespace '${NAMESPACE}'..."
kubectl --kubeconfig "${KUBECONFIG_FILE}" --insecure-skip-tls-verify create namespace "${NAMESPACE}" \
  --dry-run=client -o yaml | kubectl --kubeconfig "${KUBECONFIG_FILE}" --insecure-skip-tls-verify apply -f -

kubectl --kubeconfig "${KUBECONFIG_FILE}" --insecure-skip-tls-verify label namespace "${NAMESPACE}" \
  "platform.sap-b1/tenant=${TENANT_NAME}" \
  "platform.sap-b1/region=${TENANT_REGION}" \
  "pod-security.kubernetes.io/enforce=restricted" \
  --overwrite

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "${TMP_DIR}"' EXIT

if [[ -n "${TLS_CERT_PATH}" && -n "${TLS_KEY_PATH}" && -f "${TLS_CERT_PATH}" && -f "${TLS_KEY_PATH}" ]]; then
  CERT_FILE="${TLS_CERT_PATH}"
  KEY_FILE="${TLS_KEY_PATH}"
  echo "[INFO] Usando certificado TLS proporcionado: ${CERT_FILE}"
else
  CERT_FILE="${TMP_DIR}/tls.crt"
  KEY_FILE="${TMP_DIR}/tls.key"
  echo "[INFO] Generando certificado TLS autofirmado de laboratorio para '${TENANT_FQDN}'..."
  openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
    -keyout "${KEY_FILE}" \
    -out "${CERT_FILE}" \
    -subj "/CN=${TENANT_FQDN}/O=Seidor-SAP-B1-Lab" \
    -addext "subjectAltName=DNS:${TENANT_FQDN},DNS:*.${TENANT_DOMAIN}" \
    >/dev/null 2>&1
fi

echo "[INFO] Creando/actualizando Secret TLS '${SECRET_NAME}' en '${NAMESPACE}'..."
kubectl --kubeconfig "${KUBECONFIG_FILE}" --insecure-skip-tls-verify -n "${NAMESPACE}" \
  create secret tls "${SECRET_NAME}" \
  --cert="${CERT_FILE}" \
  --key="${KEY_FILE}" \
  --dry-run=client -o yaml | kubectl --kubeconfig "${KUBECONFIG_FILE}" --insecure-skip-tls-verify apply -f -

echo "[OK] Namespace '${NAMESPACE}' y Secret TLS '${SECRET_NAME}' listos."
