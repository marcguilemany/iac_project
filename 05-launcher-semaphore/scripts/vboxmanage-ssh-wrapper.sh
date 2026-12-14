#!/usr/bin/env bash
# ==============================================================================
# vboxmanage-ssh-wrapper.sh
# Instalado como /usr/local/bin/VBoxManage dentro del contenedor de Semaphore UI.
# Delega la ejecución de VBoxManage por SSH hacia el host WSL2 o Windows,
# permitiendo que los módulos OpenTofu `virtualbox/*` operen de forma transparente.
# ==============================================================================
set -euo pipefail

# Semaphore UI limpia las variables de entorno del contenedor al lanzar tareas.
# Si VBOX_SSH_USER no viene en el entorno, cargamos las variables VBOX_SSH_* desde .env.
ENV_FILE="${VBOX_SSH_ENV_FILE:-/workspace/rke2-rancher-platform/05-launcher-semaphore/.env}"
if [[ -z "${VBOX_SSH_USER:-}" && -r "${ENV_FILE}" ]]; then
  while IFS='=' read -r key val; do
    key="${key//$'\r'/}"
    val="${val//$'\r'/}"
    val="${val#\"}" ; val="${val%\"}"
    val="${val#\'}" ; val="${val%\'}"
    case "${key}" in
      VBOX_SSH_HOST|VBOX_SSH_PORT|VBOX_SSH_USER|VBOX_SSH_KEY|VBOX_SSH_TARGET_OS|VBOX_SSH_REMOTE_BIN)
        if [[ -z "${!key:-}" ]]; then
          export "${key}=${val}"
        fi
        ;;
    esac
  done < <(grep -E '^[[:space:]]*VBOX_SSH_[A-Z_]+=' "${ENV_FILE}" | sed 's/^[[:space:]]*//')
fi

SSH_HOST="${VBOX_SSH_HOST:-host.docker.internal}"
SSH_PORT="${VBOX_SSH_PORT:-22}"
SSH_USER="${VBOX_SSH_USER:-}"
TARGET_OS="${VBOX_SSH_TARGET_OS:-wsl2}"

if [[ -z "${SSH_USER}" ]]; then
  echo "[ERROR] VBOX_SSH_USER no está definido en el contenedor de Semaphore." >&2
  echo "        Configura VBOX_SSH_USER (y opcionalmente VBOX_SSH_HOST/VBOX_SSH_PORT/VBOX_SSH_KEY) en 05-launcher-semaphore/.env y recrea el contenedor." >&2
  exit 1
fi

# Detectar clave privada SSH si no se especificó explícitamente
SSH_KEY="${VBOX_SSH_KEY:-}"
if [[ -z "${SSH_KEY}" ]]; then
  for candidate in /home/semaphore/.ssh/id_ed25519 /home/semaphore/.ssh/id_rsa; do
    if [[ -r "${candidate}" ]]; then
      SSH_KEY="${candidate}"
      break
    fi
  done
fi

if [[ -z "${SSH_KEY}" || ! -r "${SSH_KEY}" ]]; then
  echo "[ERROR] No se encontró una clave privada SSH legible en /home/semaphore/.ssh (ni en VBOX_SSH_KEY='${VBOX_SSH_KEY:-}')." >&2
  echo "        Verifica el montaje SSH_DIR en 05-launcher-semaphore/.env y los permisos de la clave." >&2
  exit 1
fi

# Copiar la clave a /tmp con permisos 0600 para evitar rechazos de OpenSSH en montajes Windows/WSL2 (0777)
TMP_KEY="$(mktemp /tmp/vbox-ssh-key.XXXXXX)"
trap 'rm -f "${TMP_KEY}"' EXIT
cp "${SSH_KEY}" "${TMP_KEY}"
chmod 600 "${TMP_KEY}"

SSH_OPTS=(
  -i "${TMP_KEY}"
  -p "${SSH_PORT}"
  -o BatchMode=yes
  -o StrictHostKeyChecking=accept-new
  -o UserKnownHostsFile=/tmp/vbox-known-hosts
  -o ConnectTimeout=10
)

if [[ "${TARGET_OS}" == "windows" ]]; then
  REMOTE_BIN="${VBOX_SSH_REMOTE_BIN:-C:\\Program Files\\Oracle\\VirtualBox\\VBoxManage.exe}"
  REMOTE_CMD="\"${REMOTE_BIN}\""
  for arg in "$@"; do
    # Escapar comillas dobles para cmd.exe / Windows OpenSSH
    escaped="${arg//\"/\\\"}"
    REMOTE_CMD+=" \"${escaped}\""
  done
else
  REMOTE_BIN="${VBOX_SSH_REMOTE_BIN:-/usr/local/bin/VBoxManage}"
  REMOTE_CMD="$(printf '%q' "${REMOTE_BIN}")"
  for arg in "$@"; do
    REMOTE_CMD+=" $(printf '%q' "${arg}")"
  done
fi

ssh "${SSH_OPTS[@]}" "${SSH_USER}@${SSH_HOST}" "${REMOTE_CMD}"
