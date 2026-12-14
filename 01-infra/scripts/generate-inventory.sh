#!/usr/bin/env bash
# ==============================================================================
# generate-inventory.sh
# Convierte la salida JSON de OpenTofu/Terraform (`tofu output -json`) de
# cualquier entorno (`01-infra/projects/<proyecto>/<entorno>`) en un inventario
# Ansible (por defecto `03-platform-rke2/inventory.ini`).
#
# Soporta dos formatos de salida:
#   1. Contrato Fase 1 RKE2/Rancher: `rancher_node` + `rke2_nodes`.
#   2. Formato genérico de `_template`: mapa `vms` (agrupa por `vm.group`).
#
# Uso:
#   ./01-infra/scripts/generate-inventory.sh <proveedor> [entorno] [ruta_salida]
#   ./01-infra/scripts/generate-inventory.sh <ruta_entorno> [ruta_salida]
# Ejemplos:
#   ./01-infra/scripts/generate-inventory.sh virtualbox test
#   ./01-infra/scripts/generate-inventory.sh gcp pre
#   ./01-infra/scripts/generate-inventory.sh 01-infra/projects/rke2-rancher-platform/virtualbox/test
# ==============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"

TARGET_ARG="${1:-}"
SECOND_ARG="${2:-}"
THIRD_ARG="${3:-}"
DEFAULT_OUTPUT="${REPO_ROOT}/03-platform-rke2/inventory.ini"

normalize_provider() {
  case "$1" in
    virtualbox)        echo "virtualbox" ;;
    docker|docker-k3d) echo "docker" ;;
    kvm|kvm-libvirt)   echo "kvm" ;;
    vmware|vsphere)    echo "vmware" ;;
    gcp|cloud-gcp)     echo "gcp" ;;
    *)                 echo "" ;;
  esac
}

usage() {
  cat <<EOF
Uso:
  $0 <proveedor> [entorno] [fichero_inventario_salida]
  $0 <directorio_entorno> [fichero_inventario_salida]

Argumentos:
  proveedor                 virtualbox, docker, kvm, vmware o gcp
  entorno                   test (por defecto), pre o pro
  directorio_entorno        Ruta completa al entorno del proyecto
                            (ej. 01-infra/projects/rke2-rancher-platform/virtualbox/test)
  fichero_inventario_salida Ruta de salida del inventario Ansible
                            (por defecto: 03-platform-rke2/inventory.ini)

Variables de entorno opcionales:
  TF_BIN                    Binario a usar (tofu o terraform). Se detecta automáticamente.
  SSH_PRIVATE_KEY_FILE      Ruta a la clave privada SSH (por defecto: ~/.ssh/id_ed25519).
EOF
}

if [[ -z "${TARGET_ARG}" || "${TARGET_ARG}" == "-h" || "${TARGET_ARG}" == "--help" ]]; then
  usage
  exit 1
fi

if [[ -d "${TARGET_ARG}" ]]; then
  ENV_DIR="${TARGET_ARG}"
  OUTPUT_FILE="${SECOND_ARG:-${DEFAULT_OUTPUT}}"
else
  PROVIDER_DIR="$(normalize_provider "${TARGET_ARG}")"
  if [[ -n "${PROVIDER_DIR}" ]]; then
    if [[ "${SECOND_ARG}" == "test" || "${SECOND_ARG}" == "pre" || "${SECOND_ARG}" == "pro" ]]; then
      ENV_NAME="${SECOND_ARG}"
      OUTPUT_FILE="${THIRD_ARG:-${DEFAULT_OUTPUT}}"
    else
      ENV_NAME="test"
      OUTPUT_FILE="${SECOND_ARG:-${DEFAULT_OUTPUT}}"
    fi
    ENV_DIR="${REPO_ROOT}/01-infra/projects/rke2-rancher-platform/${PROVIDER_DIR}/${ENV_NAME}"
  else
    ENV_DIR="${TARGET_ARG}"
    OUTPUT_FILE="${SECOND_ARG:-${DEFAULT_OUTPUT}}"
  fi
fi

if [[ ! -d "${ENV_DIR}" ]]; then
  echo "[ERROR] El directorio del entorno no existe: ${ENV_DIR}" >&2
  exit 1
fi

if ! command -v jq >/dev/null 2>&1; then
  echo "[ERROR] Se requiere 'jq' instalado para procesar la salida JSON." >&2
  exit 1
fi

if [[ -z "${TF_BIN:-}" ]]; then
  if command -v tofu >/dev/null 2>&1; then
    TF_BIN="tofu"
  elif command -v terraform >/dev/null 2>&1; then
    TF_BIN="terraform"
  else
    echo "[ERROR] No se encontró 'tofu' ni 'terraform' en el PATH." >&2
    exit 1
  fi
fi

SSH_KEY="${SSH_PRIVATE_KEY_FILE:-~/.ssh/id_ed25519}"

echo "[INFO] Extrayendo outputs desde '${ENV_DIR}' usando '${TF_BIN}'..."
TF_JSON="$("${TF_BIN}" -chdir="${ENV_DIR}" output -json)"

PROVIDER_NAME="$(echo "${TF_JSON}" | jq -r '.provider_name.value // "desconocido"')"
ENVIRONMENT_NAME="$(echo "${TF_JSON}" | jq -r '.environment.value // "default"')"

mkdir -p "$(dirname "${OUTPUT_FILE}")"

if echo "${TF_JSON}" | jq -e '.rancher_node.value and .rke2_nodes.value' >/dev/null 2>&1; then
  RANCHER_NAME="$(echo "${TF_JSON}" | jq -r '.rancher_node.value.name')"
  RANCHER_IP_MGMT="$(echo "${TF_JSON}" | jq -r '.rancher_node.value.ip_mgmt')"
  RANCHER_IP_DMZ="$(echo "${TF_JSON}" | jq -r '.rancher_node.value.ip_dmz // ""')"
  RANCHER_IP_LAN="$(echo "${TF_JSON}" | jq -r '.rancher_node.value.ip_lan // ""')"
  RANCHER_MAC_DMZ="$(echo "${TF_JSON}" | jq -r '.rancher_node.value.mac_dmz // ""')"
  RANCHER_USER="$(echo "${TF_JSON}" | jq -r '.rancher_node.value.ssh_user // "devops"')"

  {
    echo "# =============================================================================="
    echo "# Inventario Ansible generado automáticamente desde Fase 1 (01-infra)"
    echo "# Proveedor: ${PROVIDER_NAME} | Entorno: ${ENVIRONMENT_NAME}"
    echo "# Fecha:     $(date -u +"%Y-%m-%dT%H:%M:%SZ")"
    echo "# =============================================================================="
    echo ""
    echo "[rancher_mgmt]"
    printf "%s ansible_host=%s ansible_user=%s node_ip_dmz=%s node_ip_lan=%s node_mac_dmz=%s\n" \
      "${RANCHER_NAME}" "${RANCHER_IP_MGMT}" "${RANCHER_USER}" "${RANCHER_IP_DMZ}" "${RANCHER_IP_LAN}" "${RANCHER_MAC_DMZ}"
    echo ""
    echo "[rke2_cluster]"
    echo "${TF_JSON}" | jq -r '.rke2_nodes.value[] | "\(.name) ansible_host=\(.ip_mgmt) ansible_user=\(.ssh_user // "devops") node_ip_dmz=\(.ip_dmz) node_ip_lan=\(.ip_lan) node_mac_dmz=\(.mac_dmz) node_mac_lan=\(.mac_lan) rke2_roles=\((.roles // ["etcd","controlplane","worker"]) | join(","))"'
    echo ""
    echo "[all_nodes:children]"
    echo "rancher_mgmt"
    echo "rke2_cluster"
    echo ""
    echo "[all:vars]"
    echo "infra_provider=${PROVIDER_NAME}"
    echo "infra_environment=${ENVIRONMENT_NAME}"
    echo "ansible_ssh_private_key_file=${SSH_KEY}"
    echo "ansible_ssh_common_args='-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null'"
    echo "ansible_python_interpreter=/usr/bin/python3"
  } > "${OUTPUT_FILE}"

elif echo "${TF_JSON}" | jq -e '.vms.value' >/dev/null 2>&1; then
  {
    echo "# =============================================================================="
    echo "# Inventario Ansible genérico generado desde 01-infra"
    echo "# Proveedor: ${PROVIDER_NAME} | Entorno: ${ENVIRONMENT_NAME}"
    echo "# Fecha:     $(date -u +"%Y-%m-%dT%H:%M:%SZ")"
    echo "# =============================================================================="
    echo ""
    # Agrupar máquinas por vm.group (compatible con bash 3.2+ en macOS y bash 5 en Linux/WSL2)
    while IFS= read -r grp; do
      [[ -z "${grp}" ]] && continue
      echo "[${grp}]"
      echo "${TF_JSON}" | jq -r --arg g "${grp}" '.vms.value[] | select((.group // "nodes") == $g) | "\(.name) ansible_host=\(.ip_mgmt) ansible_user=\(.ssh_user // "devops") node_ip_dmz=\(.ip_dmz) node_ip_lan=\(.ip_lan // "") node_mac_dmz=\(.mac_dmz // "") node_mac_lan=\(.mac_lan // "")"'
      echo ""
    done < <(echo "${TF_JSON}" | jq -r '[.vms.value[] | (.group // "nodes")] | unique | .[]')
    echo "[all:vars]"
    echo "infra_provider=${PROVIDER_NAME}"
    echo "infra_environment=${ENVIRONMENT_NAME}"
    echo "ansible_ssh_private_key_file=${SSH_KEY}"
    echo "ansible_ssh_common_args='-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null'"
    echo "ansible_python_interpreter=/usr/bin/python3"
  } > "${OUTPUT_FILE}"
else
  echo "[ERROR] Los outputs de '${ENV_DIR}' no contienen ni (rancher_node + rke2_nodes) ni (vms)." >&2
  exit 1
fi

echo "[OK] Inventario generado correctamente en: ${OUTPUT_FILE}"
