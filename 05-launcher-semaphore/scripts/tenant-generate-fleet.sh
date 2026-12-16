#!/usr/bin/env bash
# ==============================================================================
# tenant-generate-fleet.sh
# Ejecutado por Semaphore UI (`04b - Tenant: Generar Manifiesto GitOps (fleet.yaml)`).
# Crea o actualiza `04-product-workloads/tenants/<region>/<tenant>/fleet.yaml`
# con los datos introducidos en el formulario de Semaphore.
# ==============================================================================
set -euo pipefail

REPO_ROOT="/workspace/rke2-rancher-platform"

for arg in "$@"; do
  case "${arg}" in
    TENANT_NAME=*)        TENANT_NAME="${arg#*=}" ;;
    TENANT_REGION=*)      TENANT_REGION="${arg#*=}" ;;
    TENANT_HOSTNAME=*)    TENANT_HOSTNAME="${arg#*=}" ;;
    TENANT_DOMAIN=*)      TENANT_DOMAIN="${arg#*=}" ;;
    EXTRA_SERVER_NAMES=*) EXTRA_SERVER_NAMES="${arg#*=}" ;;
    VIP_DMZ=*)            VIP_DMZ="${arg#*=}" ;;
    SAPHA_IP=*)           SAPHA_IP="${arg#*=}" ;;
    SAPINT_IP=*)          SAPINT_IP="${arg#*=}" ;;
    EXPOSE_SL_50000=*)    EXPOSE_SL_50000="${arg#*=}" ;;
    ENABLE_MULTUS=*)      ENABLE_MULTUS="${arg#*=}" ;;
    REPLICAS=*)           REPLICAS="${arg#*=}" ;;
  esac
done

TENANT_NAME="${TENANT_NAME:-}"
TENANT_REGION="${TENANT_REGION:-europa}"
TENANT_HOSTNAME="${TENANT_HOSTNAME:-sapproxy-${TENANT_NAME}}"
TENANT_DOMAIN="${TENANT_DOMAIN:-sapb1.local}"
EXTRA_SERVER_NAMES="${EXTRA_SERVER_NAMES:-}"
VIP_DMZ="${VIP_DMZ:-192.168.56.201}"
SAPHA_IP="${SAPHA_IP:-10.234.104.2}"
SAPINT_IP="${SAPINT_IP:-10.234.104.3}"
EXPOSE_SL_50000="${EXPOSE_SL_50000:-true}"
ENABLE_MULTUS="${ENABLE_MULTUS:-false}"
REPLICAS="${REPLICAS:-2}"

if [[ -z "${TENANT_NAME}" ]]; then
  echo "[ERROR] Debes indicar TENANT_NAME (ej. mexico, colombia, chile, seidor-argentina)." >&2
  exit 1
fi

NAD_NAME="default/lan-sap-${TENANT_REGION}"
OUT_DIR="${REPO_ROOT}/04-product-workloads/tenants/${TENANT_REGION}/${TENANT_NAME}"
OUT_FILE="${OUT_DIR}/fleet.yaml"
mkdir -p "${OUT_DIR}"

# Formatear lista de extraServerNames (si se pasaron separados por comas)
EXTRA_YAML="[]"
if [[ -n "${EXTRA_SERVER_NAMES}" ]]; then
  EXTRA_YAML=""
  IFS=',' read -ra NAMES <<< "${EXTRA_SERVER_NAMES}"
  for n in "${NAMES[@]}"; do
    trimmed="$(echo "${n}" | xargs)"
    [[ -n "${trimmed}" ]] && EXTRA_YAML+=$'\n'"        - \"${trimmed}\""
  done
fi

cat <<EOF > "${OUT_FILE}"
# ==============================================================================
# Tenant Fleet — ${TENANT_REGION}: ${TENANT_NAME}
# Generado automáticamente desde Semaphore UI
# ==============================================================================
defaultNamespace: tenant-${TENANT_NAME}
helm:
  chart: ../../../charts/sap-b1-tenant
  releaseName: sap-b1-${TENANT_NAME}
  values:
    tenant:
      name: "${TENANT_NAME}"
      region: "${TENANT_REGION}"
      hostname: "${TENANT_HOSTNAME}"
      domain: "${TENANT_DOMAIN}"
      extraServerNames: ${EXTRA_YAML}
      createNamespace: false

    replicaCount: ${REPLICAS}

    service:
      loadBalancerIP: "${VIP_DMZ}"
      exposeServiceLayerDirect: ${EXPOSE_SL_50000}

    multus:
      enabled: ${ENABLE_MULTUS}
      networkAttachmentDefinition: "${NAD_NAME}"

    tls:
      secretName: "${TENANT_NAME}-tls"
      internalCaSecretName: ""

    backends:
      webClient:
        host: "${SAPHA_IP}"
        port: 443
      sld:
        host: "${SAPHA_IP}"
        port: 40000
      keycloak:
        host: "${SAPHA_IP}"
        port: 40020
      serviceLayer:
        host: "${SAPHA_IP}"
        port: 50000
      analytics:
        host: "${SAPHA_IP}"
        port: 40003
      mobileService:
        host: "${SAPHA_IP}"
        port: 40005
      bas:
        host: "${SAPINT_IP}"
        port: 8100
      b1i:
        host: "${SAPINT_IP}"
        port: 8443
EOF

echo "[OK] Manifiesto Fleet generado en: ${OUT_FILE}"
