# Backlog Pendiente — Validación en Vivo y Operación

> **Nota:** Las **Fases 1, 2, 3, 4** y el lanzador **Semaphore UI (`05-launcher-semaphore/`)** ya están construidos y registrados en [`backlog_done.md`](backlog_done.md). Este fichero recoge únicamente las validaciones en vivo y pasos operativos pendientes.

## Pendiente de Ejecución y Validación en Vivo
1. **Validación de sintaxis con herramientas CLI (en contenedor Semaphore o WSL2):**
   - `ansible-playbook --syntax-check -i 03-platform-rke2/inventory.ini 03-platform-rke2/site.yml`
   - `tofu -chdir=03-platform-rke2/tofu init -backend=false && tofu -chdir=03-platform-rke2/tofu validate`
   - `helm lint 04-product-workloads/charts/sap-b1-tenant` y `helm template` contra `argdemo` y `piloto-us`
   - `xmllint --noout 02-os-provisioning/autoyast.xml`
2. **Instalación de SO en las 4 VMs de VirtualBox (Fase 2):**
   - Generar ISO desatendida SLES 16 SP1 con `02-os-provisioning/build-iso.sh` (`--mode agama` o `--mode autoyast`).
   - Configurar `iso_path` y `start_vms = true` en `01-infra/projects/rke2-rancher-platform/virtualbox/test/terraform.tfvars` y aplicar desde Semaphore (`01b` → `01c`).
3. **Bootstrap de Rancher y RKE2 (Fase 3):**
   - Verificar acceso SSH (`ssh devops@192.168.56.10..13`) tras la instalación del SO.
   - Ejecutar la plantilla **`03 - Platform: Bootstrap Rancher & RKE2`** en Semaphore UI.
4. **Despliegue GitOps de Producto (Fase 4):**
   - Crear los Secrets TLS (`argdemo-tls`, `piloto-us-tls`, `sap-internal-ca`) en los namespaces de cliente.
   - Publicar el repositorio en Gitea y verificar la sincronización de Rancher Fleet (`MetalLB`, `Multus` y tenants).
