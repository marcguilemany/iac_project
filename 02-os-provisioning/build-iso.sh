#!/usr/bin/env bash
# ==============================================================================
# build-iso.sh
# Inyecta el perfil desatendido (AutoYaST o Agama para SLES 16 SP1) y la clave
# pública SSH del operador en una ISO oficial de SLES, generando una ISO
# booteable 100% autónoma para VirtualBox o VMware vSphere.
#
# Uso:
#   SLES16_ISO_PATH=/ruta/SLES-16-SP1-Full-x86_64.iso ./02-os-provisioning/build-iso.sh
#   ./02-os-provisioning/build-iso.sh --mode agama --iso /ruta/sles16.iso --out /ruta/sles16-ztp.iso
# ==============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MODE="autoyast" # autoyast (SLES 15 SP7 / compat SLES 16) | agama (nativo SLES 16 SP1)
INPUT_ISO="${SLES16_ISO_PATH:-${SLES_ISO_PATH:-}}"
OUTPUT_ISO="${SCRIPT_DIR}/sles16-ztp.iso"
SSH_PUB_KEY_FILE="${SSH_PUB_KEY_FILE:-${HOME}/.ssh/id_ed25519.pub}"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --mode)    MODE="$2"; shift 2 ;;
    --iso)     INPUT_ISO="$2"; shift 2 ;;
    --out)     OUTPUT_ISO="$2"; shift 2 ;;
    --ssh-pub) SSH_PUB_KEY_FILE="$2"; shift 2 ;;
    -h|--help)
      echo "Uso: $0 [--mode autoyast|agama] [--iso <origen.iso>] [--out <destino.iso>] [--ssh-pub <clave.pub>]"
      exit 0
      ;;
    *)
      echo "[ERROR] Argumento desconocido: $1" >&2
      exit 1
      ;;
  esac
done

if [[ -z "${INPUT_ISO}" || ! -f "${INPUT_ISO}" ]]; then
  echo "[ERROR] Debes indicar una ISO oficial de SLES existente mediante --iso o SLES16_ISO_PATH." >&2
  exit 1
fi

if [[ ! -f "${SSH_PUB_KEY_FILE}" ]]; then
  echo "[ERROR] No se encontró la clave pública SSH en '${SSH_PUB_KEY_FILE}'." >&2
  exit 1
fi

for bin in xorriso; do
  if ! command -v "${bin}" >/dev/null 2>&1; then
    echo "[ERROR] Se requiere '${bin}' instalado (en Ubuntu/WSL2: sudo apt install -y xorriso libxml2-utils jq)." >&2
    exit 1
  fi
done

SSH_PUB_KEY="$(tr -d '\r\n' < "${SSH_PUB_KEY_FILE}")"
WORK_DIR="$(mktemp -d)"
trap 'rm -rf "${WORK_DIR}"' EXIT

# 1. Preparar y validar perfil desatendido con la clave SSH inyectada
if [[ "${MODE}" == "agama" ]]; then
  PROFILE_SRC="${SCRIPT_DIR}/agama-sles16.json"
  PROFILE_NAME="agama-sles16.json"
  KERNEL_ARG="inst.auto=file:///${PROFILE_NAME}"
  sed "s|__SSH_PUB_KEY__|${SSH_PUB_KEY}|g" "${PROFILE_SRC}" > "${WORK_DIR}/${PROFILE_NAME}"
  if command -v jq >/dev/null 2>&1; then
    jq empty "${WORK_DIR}/${PROFILE_NAME}"
    echo "[OK] Perfil Agama validado correctamente con jq."
  fi
else
  PROFILE_SRC="${SCRIPT_DIR}/autoyast.xml"
  PROFILE_NAME="autoyast.xml"
  KERNEL_ARG="autoyast=device://sr0/${PROFILE_NAME}"
  sed "s|__SSH_PUB_KEY__|${SSH_PUB_KEY}|g" "${PROFILE_SRC}" > "${WORK_DIR}/${PROFILE_NAME}"
  if command -v xmllint >/dev/null 2>&1; then
    xmllint --noout "${WORK_DIR}/${PROFILE_NAME}"
    echo "[OK] Perfil AutoYaST validado correctamente con xmllint."
  fi
fi

# 2. Extraer y parchear grub.cfg de la ISO para arranque desatendido automático
GRUB_CFG_REL="EFI/BOOT/grub.cfg"
if xorriso -indev "${INPUT_ISO}" -osirrox on -extract "/${GRUB_CFG_REL}" "${WORK_DIR}/grub.cfg" >/dev/null 2>&1; then
  sed -i -E "s|^([[:space:]]*linux(efi)?[[:space:]].*)$|\1 ${KERNEL_ARG}|g" "${WORK_DIR}/grub.cfg"
  sed -i -E 's/^set timeout=.*/set timeout=2/' "${WORK_DIR}/grub.cfg"
  GRUB_MAP=(-map "${WORK_DIR}/grub.cfg" "/${GRUB_CFG_REL}")
  echo "[INFO] GRUB parcheado con '${KERNEL_ARG}'."
else
  echo "[WARN] No se encontró /${GRUB_CFG_REL} en la ISO; se inyectará solo /${PROFILE_NAME}."
  GRUB_MAP=()
fi

# 3. Generar la ISO remasterizada conservando sectores de arranque BIOS/UEFI
echo "[INFO] Generando ISO desatendida en '${OUTPUT_ISO}'..."
xorriso \
  -indev "${INPUT_ISO}" \
  -outdev "${OUTPUT_ISO}" \
  -boot_image any replay \
  -map "${WORK_DIR}/${PROFILE_NAME}" "/${PROFILE_NAME}" \
  "${GRUB_MAP[@]}"

echo "[OK] ISO desatendida creada: ${OUTPUT_ISO}"
echo "     Configura iso_path y start_vms = true en terraform.tfvars para arrancar las VMs."
