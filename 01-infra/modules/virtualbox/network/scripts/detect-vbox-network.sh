#!/usr/bin/env bash
# ==============================================================================
# detect-vbox-network.sh
# Verifica VBoxManage en WSL2, detecta adaptadores Host-Only activos y consulta
# la carpeta por defecto de máquinas VirtualBox.
# ==============================================================================

set -euo pipefail

INPUT_JSON="$(cat)"

VBOX_BIN="$(echo "${INPUT_JSON}" | jq -r '.vboxmanage_bin // "/usr/local/bin/VBoxManage"')"
EXPECTED_TARGET="$(echo "${INPUT_JSON}" | jq -r '.expected_target // "/mnt/c/Program Files/Oracle/VirtualBox/VBoxManage.exe"')"
OVERRIDE_DMZ="$(echo "${INPUT_JSON}" | jq -r '.override_dmz // ""')"
OVERRIDE_LAN="$(echo "${INPUT_JSON}" | jq -r '.override_lan // ""')"

if [[ ! -x "${VBOX_BIN}" ]]; then
  echo "[ERROR] No se encuentra ejecutable VBoxManage en '${VBOX_BIN}'." >&2
  echo "        En WSL2 crea el symlink con: sudo ln -sf '${EXPECTED_TARGET}' '${VBOX_BIN}'" >&2
  exit 1
fi

RESOLVED_TARGET="$(readlink -f "${VBOX_BIN}" 2>/dev/null || echo "${VBOX_BIN}")"
SYMLINK_VALID="true"
[[ "${RESOLVED_TARGET}" != "${EXPECTED_TARGET}" ]] && SYMLINK_VALID="false"

HOSTONLY_ADAPTERS=()
while IFS= read -r adapter; do
  [[ -n "${adapter}" ]] && HOSTONLY_ADAPTERS+=("${adapter}")
done < <("${VBOX_BIN}" list hostonlyifs | tr -d '\r' | awk -F': *' '/^Name:/ {print $2}')

if [[ "${#HOSTONLY_ADAPTERS[@]}" -eq 0 && ( -z "${OVERRIDE_DMZ}" || -z "${OVERRIDE_LAN}" ) ]]; then
  echo "[ERROR] No se detectaron adaptadores Host-Only en VirtualBox." >&2
  exit 1
fi

DMZ_ADAPTER="${OVERRIDE_DMZ:-${HOSTONLY_ADAPTERS[0]:-}}"
if [[ -n "${OVERRIDE_LAN}" ]]; then
  LAN_ADAPTER="${OVERRIDE_LAN}"
elif [[ "${#HOSTONLY_ADAPTERS[@]}" -ge 2 ]]; then
  LAN_ADAPTER="${HOSTONLY_ADAPTERS[1]}"
else
  LAN_ADAPTER="${DMZ_ADAPTER}"
fi

DEFAULT_FOLDER="$("${VBOX_BIN}" list systemproperties | tr -d '\r' | awk -F': *' '/^Default machine folder:/ {print $2}')"

jq -n \
  --arg vbox_bin "${VBOX_BIN}" \
  --arg symlink_valid "${SYMLINK_VALID}" \
  --arg dmz_adapter "${DMZ_ADAPTER}" \
  --arg lan_adapter "${LAN_ADAPTER}" \
  --arg default_machine_folder "${DEFAULT_FOLDER}" \
  '{
    vbox_bin: $vbox_bin,
    symlink_valid: $symlink_valid,
    dmz_adapter: $dmz_adapter,
    lan_adapter: $lan_adapter,
    default_machine_folder: $default_machine_folder
  }'
