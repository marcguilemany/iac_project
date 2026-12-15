#!/usr/bin/env bash
# ==============================================================================
# tenant-all-in-one.sh
# Ejecutado por Semaphore UI (`04d - Tenant: Todo en Uno (Namespace + TLS + fleet.yaml + Pod)`).
# Crea un escenario completo de Reverse Proxy SAP B1 en menos de 1 minuto:
#   1. Namespace `tenant-<nombre>` + Secret TLS (autofirmado o real)
#   2. Manifiesto GitOps `04-product-workloads/tenants/<region>/<nombre>/fleet.yaml`
#   3. Despliegue inmediato del Pod NGINX HA con Helm
# ==============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "=== [1/3] Creando Namespace y Secret TLS ==="
"${SCRIPT_DIR}/tenant-namespace-tls.sh" "$@"

echo ""
echo "=== [2/3] Generando manifiesto GitOps (fleet.yaml) ==="
"${SCRIPT_DIR}/tenant-generate-fleet.sh" "$@"

echo ""
echo "=== [3/3] Desplegando Pod NGINX con Helm ==="
"${SCRIPT_DIR}/tenant-deploy-pod.sh" "$@"
