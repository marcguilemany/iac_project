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
  KERNEL_ARG="inst.auto=device://sr0/${PROFILE_NAME} inst.finish=reboot nomodeset plymouth.enable=0"
  sed "s|__SSH_PUB_KEY__|${SSH_PUB_KEY}|g" "${PROFILE_SRC}" > "${WORK_DIR}/${PROFILE_NAME}"
  if command -v jq >/dev/null 2>&1; then
    jq empty "${WORK_DIR}/${PROFILE_NAME}"
    echo "[OK] Perfil Agama validado correctamente con jq."
  fi
else
  PROFILE_SRC="${SCRIPT_DIR}/autoyast.xml"
  PROFILE_NAME="autoyast.xml"
  KERNEL_ARG="autoyast=device://sr0/${PROFILE_NAME} plymouth.enable=0"
  sed "s|__SSH_PUB_KEY__|${SSH_PUB_KEY}|g" "${PROFILE_SRC}" > "${WORK_DIR}/${PROFILE_NAME}"
  if command -v xmllint >/dev/null 2>&1; then
    xmllint --noout "${WORK_DIR}/${PROFILE_NAME}"
    echo "[OK] Perfil AutoYaST validado correctamente con xmllint."
  fi
fi

# 2. Extraer y parchear el grub.cfg real de la ISO (SLES 16 usa /boot/grub2/grub.cfg para BIOS y UEFI)
GRUB_CFG_REL=""
for candidate in "boot/grub2/grub.cfg" "EFI/BOOT/grub.cfg"; do
  if xorriso -indev "${INPUT_ISO}" -osirrox on -extract "/${candidate}" "${WORK_DIR}/grub.cfg" >/dev/null 2>&1; then
    if grep -Eq '^[[:space:]]*linux(efi)?[[:space:]]' "${WORK_DIR}/grub.cfg"; then
      GRUB_CFG_REL="${candidate}"
      break
    fi
  fi
done

if [[ -n "${GRUB_CFG_REL}" ]]; then
  # Fijar como entrada por defecto la primera entrada "Install ..." (evita "Boot from Hard Disk" en BIOS)
  INSTALL_TITLE="$(sed -n -E 's/^[[:space:]]*menuentry[[:space:]]+"(Install[^"]+)".*/\1/p' "${WORK_DIR}/grub.cfg" | head -n1)"
  if [[ -n "${INSTALL_TITLE}" ]]; then
    sed -i -E "s|^set default=.*|set default=\"${INSTALL_TITLE}\"|" "${WORK_DIR}/grub.cfg"
    echo "[INFO] Entrada por defecto de GRUB fijada en: '${INSTALL_TITLE}'."
  fi

  # Reducir timeout a 3 segundos
  sed -i -E 's/^set timeout=.*/set timeout=3/' "${WORK_DIR}/grub.cfg"

  # Añadir KERNEL_ARG únicamente a las entradas de instalación (Install / Failsafe), no a Rescue ni Mediacheck
  awk -v karg="${KERNEL_ARG}" '
    /^[[:space:]]*menuentry[[:space:]]+"/ {
      in_install = ($0 ~ /"(Install|Failsafe)/)
    }
    in_install && /^[[:space:]]*linux(efi)?[[:space:]]/ {
      print $0 " " karg
      next
    }
    { print }
  ' "${WORK_DIR}/grub.cfg" > "${WORK_DIR}/grub.cfg.patched"
  mv "${WORK_DIR}/grub.cfg.patched" "${WORK_DIR}/grub.cfg"

  GRUB_MAP=(-map "${WORK_DIR}/grub.cfg" "/${GRUB_CFG_REL}")
  echo "[INFO] /${GRUB_CFG_REL} parcheado con '${KERNEL_ARG}'."
else
  echo "[WARN] No se encontró un grub.cfg con líneas linux en la ISO; se inyectará solo /${PROFILE_NAME}."
  GRUB_MAP=()
fi

# 3. Detectar y preservar imagen El-Torito EFI oculta (SLES 16.1 la guarda fuera del árbol ISO)
EFI_BOOT_ARGS=()
EFI_LINE="$(xorriso -indev "${INPUT_ISO}" -report_el_torito plain 2>&1 | grep -E 'EFI image start and size:' || true)"
if [[ -n "${EFI_LINE}" ]]; then
  EFI_LBA="$(echo "${EFI_LINE}" | sed -n -E 's/.*size:[[:space:]]*([0-9]+)[[:space:]]*\*[[:space:]]*2048.*/\1/p')"
  EFI_SECTORS="$(echo "${EFI_LINE}" | sed -n -E 's/.*,([[:space:]]*)([0-9]+)[[:space:]]*\*[[:space:]]*512.*/\2/p')"
  if [[ -n "${EFI_LBA}" && -n "${EFI_SECTORS}" ]]; then
    dd if="${INPUT_ISO}" of="${WORK_DIR}/efi.img" bs=512 skip="$((EFI_LBA * 4))" count="${EFI_SECTORS}" status=none
    EFI_BOOT_ARGS=(
      -map "${WORK_DIR}/efi.img" "/boot/x86_64/efi"
      -boot_image any next
      -boot_image any efi_path=/boot/x86_64/efi
      -boot_image any platform_id=0xef
      -boot_image any emul_type=no_emulation
    )
    echo "[INFO] Imagen EFI oculta preservada (LBA=${EFI_LBA}, sectores=${EFI_SECTORS})."
  fi
fi

# 4. Generar la ISO remasterizada conservando sectores de arranque BIOS y UEFI
rm -f "${OUTPUT_ISO}"
echo "[INFO] Generando ISO desatendida en '${OUTPUT_ISO}'..."
xorriso \
  -return_with FAILURE 32 \
  -indev "${INPUT_ISO}" \
  -outdev "${OUTPUT_ISO}" \
  -boot_image any replay \
  "${EFI_BOOT_ARGS[@]}" \
  -map "${WORK_DIR}/${PROFILE_NAME}" "/${PROFILE_NAME}" \
  "${GRUB_MAP[@]}"

echo "[OK] ISO desatendida creada: ${OUTPUT_ISO}"
echo "     Configura iso_path y start_vms = true en terraform.tfvars para arrancar las VMs."
