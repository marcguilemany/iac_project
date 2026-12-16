#!/usr/bin/env bash
# ==============================================================================
# init-project.sh (Idempotente)
# Inicializa o actualiza en Semaphore UI el proyecto `RKE2-Rancher-Platform`
# mediante su API REST con el flujo completo:
#   - 01a - Infra: Init & Validate
#   - 01b - Infra: Plan (Dry-Run -> guarda tfplan)
#   - 01c - Infra: Apply (Aplica tfplan + genera inventory.ini)
#   - 01d - Infra: Destroy
#   - 03  - Platform: Bootstrap Rancher & RKE2
#
# Uso (dentro del contenedor):
#   docker exec -it rke2-semaphore-ui bash 05-launcher-semaphore/init-project.sh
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
  echo "[INFO] Reutilizando proyecto existente '${PROJECT_NAME}' (ID: ${PROJECT_ID})."
fi

# 2. Key Store (reutiliza si ya existen)
KEYS_JSON="$(curl -fsSL -b "${COOKIE_JAR}" "${SEMAPHORE_URL}/api/project/${PROJECT_ID}/keys")"

NONE_KEY_ID="$(echo "${KEYS_JSON}" | jq -r '.[] | select(.name == "Sin Autenticación (Local)") | .id' | head -n1)"
if [[ -z "${NONE_KEY_ID}" ]]; then
  NONE_KEY_ID="$(curl -fsSL -b "${COOKIE_JAR}" -X POST "${SEMAPHORE_URL}/api/project/${PROJECT_ID}/keys" \
    -H "Content-Type: application/json" \
    -d '{"name": "Sin Autenticación (Local)", "type": "none", "project_id": '"${PROJECT_ID}"'}' \
    | jq -r '.id')"
fi

SSH_KEY_ID="$(echo "${KEYS_JSON}" | jq -r '.[] | select(.name == "SSH id_ed25519 (devops)") | .id' | head -n1)"
if [[ -z "${SSH_KEY_ID}" ]]; then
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
fi

# 3. Repositorio local (reutiliza si ya existe)
REPO_ID="$(curl -fsSL -b "${COOKIE_JAR}" "${SEMAPHORE_URL}/api/project/${PROJECT_ID}/repositories" \
  | jq -r '.[] | select(.name == "Repo Local RKE2-Rancher") | .id' | head -n1)"
if [[ -z "${REPO_ID}" ]]; then
  REPO_ID="$(curl -fsSL -b "${COOKIE_JAR}" -X POST "${SEMAPHORE_URL}/api/project/${PROJECT_ID}/repositories" \
    -H "Content-Type: application/json" \
    -d "$(jq -n --argjson pid "${PROJECT_ID}" --argjson kid "${NONE_KEY_ID}" \
      '{name: "Repo Local RKE2-Rancher", project_id: $pid, git_url: "/workspace/rke2-rancher-platform", git_branch: "main", ssh_key_id: $kid}')" \
    | jq -r '.id')"
fi

# 4. Inventario dinámico (reutiliza si ya existe)
INVENTORY_ID="$(curl -fsSL -b "${COOKIE_JAR}" "${SEMAPHORE_URL}/api/project/${PROJECT_ID}/inventory" \
  | jq -r '.[] | select(.name == "Inventario Dinámico Fase 1 (inventory.ini)") | .id' | head -n1)"
if [[ -z "${INVENTORY_ID}" ]]; then
  INVENTORY_ID="$(curl -fsSL -b "${COOKIE_JAR}" -X POST "${SEMAPHORE_URL}/api/project/${PROJECT_ID}/inventory" \
    -H "Content-Type: application/json" \
    -d "$(jq -n --argjson pid "${PROJECT_ID}" --argjson kid "${SSH_KEY_ID}" \
      '{name: "Inventario Dinámico Fase 1 (inventory.ini)", project_id: $pid, inventory: "03-platform-rke2/inventory.ini", ssh_key_id: $kid, type: "file"}')" \
    | jq -r '.id')"
fi

# 5. Variable Group (crea o actualiza limpiando valores fijos antiguos)
ENV_ID="$(curl -fsSL -b "${COOKIE_JAR}" "${SEMAPHORE_URL}/api/project/${PROJECT_ID}/environment" \
  | jq -r '.[] | select(.name == "Entorno Base (Seleccionar Provider)") | .id' | head -n1)"
if [[ -z "${ENV_ID}" ]]; then
  ENV_ID="$(curl -fsSL -b "${COOKIE_JAR}" -X POST "${SEMAPHORE_URL}/api/project/${PROJECT_ID}/environment" \
    -H "Content-Type: application/json" \
    -d "$(jq -n --argjson pid "${PROJECT_ID}" \
      '{name: "Entorno Base (Seleccionar Provider)", project_id: $pid, json: "{}", env: "{}"}')" \
    | jq -r '.id')"
else
  curl -fsSL -b "${COOKIE_JAR}" -X PUT "${SEMAPHORE_URL}/api/project/${PROJECT_ID}/environment/${ENV_ID}" \
    -H "Content-Type: application/json" \
    -d "$(jq -n --argjson id "${ENV_ID}" --argjson pid "${PROJECT_ID}" \
      '{id: $id, name: "Entorno Base (Seleccionar Provider)", project_id: $pid, json: "{}", env: "{}"}')" \
    >/dev/null
fi

# 6. Limpiar templates anteriores del proyecto para evitar duplicados
echo "[INFO] Sincronizando Task Templates..."
EXISTING_TEMPLATES="$(curl -fsSL -b "${COOKIE_JAR}" "${SEMAPHORE_URL}/api/project/${PROJECT_ID}/templates" | jq -r '.[].id')"
for tid in ${EXISTING_TEMPLATES}; do
  curl -fsSL -b "${COOKIE_JAR}" -X DELETE "${SEMAPHORE_URL}/api/project/${PROJECT_ID}/templates/${tid}" >/dev/null
done

PROVIDER_SURVEY='[
  {
    "name": "INFRA_PROVIDER",
    "title": "Proveedor",
    "type": "enum",
    "required": true,
    "values": [
      {"name": "VirtualBox (virtualbox)", "value": "virtualbox"},
      {"name": "Docker / k3d (docker)", "value": "docker"},
      {"name": "KVM / libvirt (kvm)", "value": "kvm"},
      {"name": "VMware vSphere (vmware)", "value": "vmware"},
      {"name": "Google Cloud (gcp)", "value": "gcp"}
    ]
  },
  {
    "name": "INFRA_ENV",
    "title": "Entorno",
    "type": "enum",
    "required": true,
    "values": [
      {"name": "TEST (test)", "value": "test"},
      {"name": "PRE (pre)", "value": "pre"},
      {"name": "PRO (pro)", "value": "pro"}
    ]
  }
]'

create_bash_template() {
  local name="$1"
  local script="$2"
  local desc="$3"
  local survey="${4:-${PROVIDER_SURVEY}}"
  curl -fsSL -b "${COOKIE_JAR}" -X POST "${SEMAPHORE_URL}/api/project/${PROJECT_ID}/templates" \
    -H "Content-Type: application/json" \
    -d "$(jq -n \
      --argjson pid "${PROJECT_ID}" \
      --argjson rid "${REPO_ID}" \
      --argjson iid "${INVENTORY_ID}" \
      --argjson eid "${ENV_ID}" \
      --arg name "${name}" \
      --arg script "${script}" \
      --arg desc "${desc}" \
      --argjson survey "${survey}" \
      '{
        project_id: $pid,
        inventory_id: $iid,
        repository_id: $rid,
        environment_id: $eid,
        name: $name,
        app: "bash",
        playbook: $script,
        description: $desc,
        survey_vars: $survey
      }')" >/dev/null
}

create_bash_template \
  "01a - Infra: Init & Validate" \
  "05-launcher-semaphore/scripts/infra-init.sh" \
  "Ejecuta tofu init && tofu validate sin modificar recursos"

create_bash_template \
  "01b - Infra: Plan (Dry-Run)" \
  "05-launcher-semaphore/scripts/infra-plan.sh" \
  "Ejecuta tofu init && tofu validate && tofu plan -out=tfplan para revisar cambios antes de aplicar"

create_bash_template \
  "01c - Infra: Apply (Aplica Plan)" \
  "05-launcher-semaphore/scripts/infra-apply.sh" \
  "Aplica el tfplan revisado y regenera 03-platform-rke2/inventory.ini"

create_bash_template \
  "01d - Infra: Destroy" \
  "05-launcher-semaphore/scripts/infra-destroy.sh" \
  "Ejecuta tofu destroy -auto-approve para limpiar recursos y evitar costes"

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

# ------------------------------------------------------------------------------
# Survey Variables y Task Templates de Fase 4 (Despliegue rápido de Tenants/Pods)
# ------------------------------------------------------------------------------
TENANT_NS_TLS_SURVEY='[
  {"name": "TENANT_NAME", "title": "Nombre del Tenant (ej. seidor-argentina, mexico, colombia, chile)", "type": "", "required": true},
  {"name": "TENANT_REGION", "title": "Región / CPD", "type": "enum", "required": true, "values": [{"name": "Europa (europa)", "value": "europa"}, {"name": "USA (usa)", "value": "usa"}]},
  {"name": "TENANT_HOSTNAME", "title": "Hostname del servidor/proxy (ej. sapproxy-argdemo)", "type": "", "required": true},
  {"name": "TENANT_DOMAIN", "title": "Dominio DNS (ej. seidor.com.ar)", "type": "", "required": true},
  {"name": "TLS_CERT_PATH", "title": "Ruta .crt (vacío = autofirmado lab)", "type": "", "required": false},
  {"name": "TLS_KEY_PATH", "title": "Ruta .key (vacío = autofirmado lab)", "type": "", "required": false}
]'

TENANT_FULL_SURVEY='[
  {"name": "TENANT_NAME", "title": "Nombre del Tenant (ej. seidor-argentina, mexico, colombia, chile)", "type": "", "required": true},
  {"name": "TENANT_REGION", "title": "Región / CPD", "type": "enum", "required": true, "values": [{"name": "Europa (europa)", "value": "europa"}, {"name": "USA (usa)", "value": "usa"}]},
  {"name": "TENANT_HOSTNAME", "title": "Hostname del servidor/proxy (ej. sapproxy-argdemo)", "type": "", "required": true},
  {"name": "TENANT_DOMAIN", "title": "Dominio DNS (ej. seidor.com.ar)", "type": "", "required": true},
  {"name": "EXTRA_SERVER_NAMES", "title": "Dominios/IPs extra separados por coma (opcional)", "type": "", "required": false},
  {"name": "VIP_DMZ", "title": "VIP MetalLB en DMZ (lab: 192.168.56.201-250)", "type": "", "required": true},
  {"name": "SAPHA_IP", "title": "IP Backend SAP HANA / SLD / WebClient (ej. 10.234.104.2)", "type": "", "required": true},
  {"name": "SAPINT_IP", "title": "IP Backend SAP Integración BAS / B1i (ej. 10.234.104.3)", "type": "", "required": true},
  {"name": "EXPOSE_SL_50000", "title": "Exponer puerto directo 50000 (Service Layer)", "type": "enum", "required": true, "values": [{"name": "Sí (true)", "value": "true"}, {"name": "No (false)", "value": "false"}]},
  {"name": "ENABLE_MULTUS", "title": "Activar interfaz LAN Multus (false en lab VirtualBox)", "type": "enum", "required": true, "values": [{"name": "No - Laboratorio (false)", "value": "false"}, {"name": "Sí - Producción CPD (true)", "value": "true"}]},
  {"name": "REPLICAS", "title": "Réplicas NGINX HA (mínimo 2)", "type": "enum", "required": true, "values": [{"name": "2 réplicas (HA)", "value": "2"}, {"name": "3 réplicas", "value": "3"}]}
]'

TENANT_DEPLOY_SURVEY='[
  {"name": "TENANT_NAME", "title": "Nombre del Tenant existente (ej. seidor-argentina)", "type": "", "required": true},
  {"name": "TENANT_REGION", "title": "Región / CPD", "type": "enum", "required": true, "values": [{"name": "Europa (europa)", "value": "europa"}, {"name": "USA (usa)", "value": "usa"}]}
]'

TENANT_DESTROY_SURVEY='[
  {"name": "TENANT_NAME", "title": "Nombre del Tenant a eliminar", "type": "", "required": true},
  {"name": "DELETE_NAMESPACE", "title": "Eliminar también el Namespace", "type": "enum", "required": true, "values": [{"name": "Sí (true)", "value": "true"}, {"name": "No, solo Helm release (false)", "value": "false"}]}
]'

create_bash_template \
  "04a - Tenant: Crear Namespace y Secret TLS" \
  "05-launcher-semaphore/scripts/tenant-namespace-tls.sh" \
  "Crea el namespace tenant-<nombre> y su Secret TLS (autofirmado automático si no se pasan rutas)" \
  "${TENANT_NS_TLS_SURVEY}"

create_bash_template \
  "04b - Tenant: Generar Manifiesto GitOps (fleet.yaml)" \
  "05-launcher-semaphore/scripts/tenant-generate-fleet.sh" \
  "Genera 04-product-workloads/tenants/<region>/<nombre>/fleet.yaml con el formulario" \
  "${TENANT_FULL_SURVEY}"

create_bash_template \
  "04c - Tenant: Desplegar / Actualizar Pod NGINX (Helm)" \
  "05-launcher-semaphore/scripts/tenant-deploy-pod.sh" \
  "Instala o actualiza el Helm Chart sap-b1-tenant en el clúster RKE2 desde fleet.yaml" \
  "${TENANT_DEPLOY_SURVEY}"

create_bash_template \
  "04d - Tenant: Todo en Uno (Namespace + TLS + fleet.yaml + Pod)" \
  "05-launcher-semaphore/scripts/tenant-all-in-one.sh" \
  "Crea un escenario completo de cliente (Namespace + Secret TLS + fleet.yaml + Pod NGINX) en 1 clic" \
  "${TENANT_FULL_SURVEY}"

create_bash_template \
  "04e - Tenant: Eliminar Tenant (Pod + Namespace)" \
  "05-launcher-semaphore/scripts/tenant-destroy.sh" \
  "Desinstala el release Helm del tenant y opcionalmente elimina su namespace" \
  "${TENANT_DESTROY_SURVEY}"

echo "[OK] Proyecto '${PROJECT_NAME}' actualizado con las 10 Task Templates (Fase 1, Fase 3 y Fase 4 Tenants)."
