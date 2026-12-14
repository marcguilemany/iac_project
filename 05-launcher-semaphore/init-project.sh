#!/usr/bin/env bash
# ==============================================================================
# init-project.sh
# Inicializa automáticamente en Semaphore UI el proyecto `RKE2-Rancher-Platform`
# mediante su API REST:
#   - Proyecto `RKE2-Rancher-Platform`
#   - Key Store (clave SSH `id_ed25519` + entrada vacía para entorno local)
#   - Repositorio local `/workspace/rke2-rancher-platform`
#   - Inventario dinámico apuntando a `03-platform-rke2/inventory.ini`
#   - Environment base
#   - 3 Task Templates:
#       1. `01 - Infra: Apply (Seleccionar Provider)`
#       2. `01 - Infra: Destroy`
#       3. `03 - Platform: Bootstrap Rancher & RKE2`
#
# Uso:
#   ./05-launcher-semaphore/init-project.sh
# ==============================================================================

set -euo pipefail

SEMAPHORE_URL="${SEMAPHORE_URL:-http://localhost:3000}"
SEMAPHORE_ADMIN="${SEMAPHORE_ADMIN:-admin}"
SEMAPHORE_ADMIN_PASSWORD="${SEMAPHORE_ADMIN_PASSWORD:-ChangeMeLab123!}"
SSH_KEY_FILE="${SSH_KEY_FILE:-${HOME}/.ssh/id_ed25519}"
PROJECT_NAME="RKE2-Rancher-Platform"

for cmd in curl jq; do
  if ! command -v "${cmd}" >/dev/null 2>&1; then
    echo "[ERROR] Se requiere '${cmd}' instalado." >&2
    exit 1
  fi
done

COOKIE_JAR="$(mktemp)"
trap 'rm -f "${COOKIE_JAR}"' EXIT

echo "[INFO] Autenticando contra Semaphore UI en ${SEMAPHORE_URL}..."
curl -fsSL -c "${COOKIE_JAR}" -X POST "${SEMAPHORE_URL}/api/auth/login" \
  -H "Content-Type: application/json" \
  -d "$(jq -n --arg u "${SEMAPHORE_ADMIN}" --arg p "${SEMAPHORE_ADMIN_PASSWORD}" '{auth: $u, password: $p}')" \
  >/dev/null

# 1. Crear o reutilizar proyecto
PROJECT_ID="$(curl -fsSL -b "${COOKIE_JAR}" "${SEMAPHORE_URL}/api/projects" \
  | jq -r --arg name "${PROJECT_NAME}" '.[] | select(.name == $name) | .id' | head -n1)"

if [[ -z "${PROJECT_ID}" ]]; then
  echo "[INFO] Creando proyecto '${PROJECT_NAME}'..."
  PROJECT_ID="$(curl -fsSL -b "${COOKIE_JAR}" -X POST "${SEMAPHORE_URL}/api/projects" \
    -H "Content-Type: application/json" \
    -d "$(jq -n --arg name "${PROJECT_NAME}" '{name: $name, alert: false, max_parallel_tasks: 1}')" \
    | jq -r '.id')"
else
  echo "[INFO] El proyecto '${PROJECT_NAME}' ya existe (ID: ${PROJECT_ID})."
fi

# 2. Key Store: clave vacía (para repositorios locales) y clave SSH
NONE_KEY_ID="$(curl -fsSL -b "${COOKIE_JAR}" -X POST "${SEMAPHORE_URL}/api/project/${PROJECT_ID}/keys" \
  -H "Content-Type: application/json" \
  -d '{"name": "Sin Autenticación (Local)", "type": "none", "project_id": '"${PROJECT_ID}"'}' \
  | jq -r '.id')"

if [[ -f "${SSH_KEY_FILE}" ]]; then
  SSH_PRIVATE_KEY="$(cat "${SSH_KEY_FILE}")"
  SSH_KEY_ID="$(curl -fsSL -b "${COOKIE_JAR}" -X POST "${SEMAPHORE_URL}/api/project/${PROJECT_ID}/keys" \
    -H "Content-Type: application/json" \
    -d "$(jq -n --argjson pid "${PROJECT_ID}" --arg key "${SSH_PRIVATE_KEY}" \
      '{name: "SSH id_ed25519 (devops)", type: "ssh", project_id: $pid, ssh: {login: "devops", private_key: $key}}')" \
    | jq -r '.id')"
  echo "[INFO] Clave SSH '${SSH_KEY_FILE}' registrada en Key Store (ID: ${SSH_KEY_ID})."
else
  echo "[WARN] No se encontró ${SSH_KEY_FILE}; se usará clave vacía temporalmente."
  SSH_KEY_ID="${NONE_KEY_ID}"
fi

# 3. Repositorio local montado en el contenedor
REPO_ID="$(curl -fsSL -b "${COOKIE_JAR}" -X POST "${SEMAPHORE_URL}/api/project/${PROJECT_ID}/repositories" \
  -H "Content-Type: application/json" \
  -d "$(jq -n --argjson pid "${PROJECT_ID}" --argjson kid "${NONE_KEY_ID}" \
    '{name: "Repo Local RKE2-Rancher", project_id: $pid, git_url: "/workspace/rke2-rancher-platform", git_branch: "main", ssh_key_id: $kid}')" \
  | jq -r '.id')"

# 4. Inventario dinámico (fichero generado por Fase 1)
INVENTORY_ID="$(curl -fsSL -b "${COOKIE_JAR}" -X POST "${SEMAPHORE_URL}/api/project/${PROJECT_ID}/inventory" \
  -H "Content-Type: application/json" \
  -d "$(jq -n --argjson pid "${PROJECT_ID}" --argjson kid "${SSH_KEY_ID}" \
    '{name: "Inventario Dinámico Fase 1 (inventory.ini)", project_id: $pid, inventory: "03-platform-rke2/inventory.ini", ssh_key_id: $kid, type: "file"}')" \
  | jq -r '.id')"

# 5. Variable Group (Environment)
ENV_ID="$(curl -fsSL -b "${COOKIE_JAR}" -X POST "${SEMAPHORE_URL}/api/project/${PROJECT_ID}/environment" \
  -H "Content-Type: application/json" \
  -d "$(jq -n --argjson pid "${PROJECT_ID}" \
    '{name: "Entorno Base (Seleccionar Provider)", project_id: $pid, json: "{}", env: "{\"INFRA_PROVIDER\": \"gcp\"}"}')" \
  | jq -r '.id')"

# 6. Task Templates
echo "[INFO] Creando Task Templates..."

curl -fsSL -b "${COOKIE_JAR}" -X POST "${SEMAPHORE_URL}/api/project/${PROJECT_ID}/templates" \
  -H "Content-Type: application/json" \
  -d "$(jq -n \
    --argjson pid "${PROJECT_ID}" \
    --argjson rid "${REPO_ID}" \
    --argjson iid "${INVENTORY_ID}" \
    --argjson eid "${ENV_ID}" \
    '{
      project_id: $pid,
      inventory_id: $iid,
      repository_id: $rid,
      environment_id: $eid,
      name: "01 - Infra: Apply (Seleccionar Provider)",
      app: "bash",
      playbook: "05-launcher-semaphore/scripts/infra-apply.sh",
      description: "Ejecuta tofu init && tofu apply -auto-approve en el entorno indicado y regenera 03-platform-rke2/inventory.ini",
      survey_vars: [
        {
          name: "INFRA_PROVIDER",
          title: "Proveedor / Entorno (gcp, virtualbox, docker-k3d, kvm-libvirt, vsphere)",
          type: "enum",
          required: true,
          values: [
            {name: "Google Cloud (gcp)", value: "gcp"},
            {name: "VirtualBox (test)", value: "virtualbox"},
            {name: "Docker/k3d (test-k3d)", value: "docker-k3d"},
            {name: "KVM/libvirt (pre)", value: "kvm-libvirt"},
            {name: "VMware vSphere (pro)", value: "vsphere"}
          ]
        }
      ]
    }')" >/dev/null

curl -fsSL -b "${COOKIE_JAR}" -X POST "${SEMAPHORE_URL}/api/project/${PROJECT_ID}/templates" \
  -H "Content-Type: application/json" \
  -d "$(jq -n \
    --argjson pid "${PROJECT_ID}" \
    --argjson rid "${REPO_ID}" \
    --argjson iid "${INVENTORY_ID}" \
    --argjson eid "${ENV_ID}" \
    '{
      project_id: $pid,
      inventory_id: $iid,
      repository_id: $rid,
      environment_id: $eid,
      name: "01 - Infra: Destroy",
      app: "bash",
      playbook: "05-launcher-semaphore/scripts/infra-destroy.sh",
      description: "Ejecuta tofu destroy -auto-approve para limpiar recursos y evitar costes en cloud",
      survey_vars: [
        {
          name: "INFRA_PROVIDER",
          title: "Proveedor / Entorno a destruir",
          type: "enum",
          required: true,
          values: [
            {name: "Google Cloud (gcp)", value: "gcp"},
            {name: "VirtualBox (test)", value: "virtualbox"},
            {name: "Docker/k3d (test-k3d)", value: "docker-k3d"},
            {name: "KVM/libvirt (pre)", value: "kvm-libvirt"},
            {name: "VMware vSphere (pro)", value: "vsphere"}
          ]
        }
      ]
    }')" >/dev/null

curl -fsSL -b "${COOKIE_JAR}" -X POST "${SEMAPHORE_URL}/api/project/${PROJECT_ID}/templates" \
  -H "Content-Type: application/json" \
  -d "$(jq -n \
    --argjson pid "${PROJECT_ID}" \
    --argjson rid "${REPO_ID}" \
    --argjson iid "${INVENTORY_ID}" \
    --argjson eid "${ENV_ID}" \
    '{
      project_id: $pid,
      inventory_id: $iid,
      repository_id: $rid,
      environment_id: $eid,
      name: "03 - Platform: Bootstrap Rancher & RKE2",
      app: "ansible",
      playbook: "03-platform-rke2/site.yml",
      description: "Ejecuta ansible-playbook -i 03-platform-rke2/inventory.ini 03-platform-rke2/site.yml"
    }')" >/dev/null

echo "[OK] Proyecto '${PROJECT_NAME}' y sus 3 Task Templates creados correctamente en ${SEMAPHORE_URL}."
