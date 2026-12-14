# Backlog Completado (`backlog_done.md`)

Registro de las tareas y entregables de la especificación maestra que ya han sido implementados en el repositorio.

---

## Documentación Base y Convenciones
- Definición de convenciones del repositorio en `AGENTS.md`.
- Documentación de arquitectura multi-tenant para SAP Business One en `docs/Arquitectura.md`.
- Configuración de `.gitignore` para artefactos de Terraform/OpenTofu y ficheros temporales.

---

## FASE 1: Infraestructura como Código (`01-infra/`)

Implementada con una **arquitectura modular en 2 niveles** (`modules/<proveedor>/{network,image,storage,compute,stack}` + `projects/<proyecto>/<proveedor>/{test,pre,pro}`) manteniendo el contrato común de salidas en `outputs.tf` (`rancher_node` y `rke2_nodes` con nombres, IPs y direcciones MAC).

### Estructura y Documentación
- `01-infra/README.md`: documentación de la arquitectura modular de 2 niveles y guía de uso rápido.
- `01-infra/projects/_template/`: plantilla reutilizable para nuevos proyectos con `README.md` y entornos `test/`, `pre/`, `pro/`.
- `01-infra/scripts/generate-inventory.sh`: convierte `tofu output -json` en `03-platform-rke2/inventory.ini` (soporta tanto el contrato `rancher_node` + `rke2_nodes` como el formato genérico `vms`).

### Opción A — VirtualBox (`01-infra/modules/virtualbox/` y `01-infra/projects/rke2-rancher-platform/virtualbox/{test,pre,pro}/`)
- Módulos atómicos `network`, `image`, `storage`, `compute` y orquestador `stack`.
- Script `01-infra/modules/virtualbox/network/scripts/detect-vbox-network.sh`: verifica `/usr/local/bin/VBoxManage` apuntando a `/mnt/c/Program Files/Oracle/VirtualBox/VBoxManage.exe` y detecta automáticamente los adaptadores Host-Only activos en Windows.
- Declaración de las 4 VMs con discos `.vdi` vacíos (`rancher-mgmt-01` y `rke2-node-01`, `rke2-node-02`, `rke2-node-03`), doble interfaz Host-Only (`eth0` DMZ y `eth1` LAN) + NAT y modo promiscuo habilitado en los 3 nodos RKE2 para Multus CNI.
- Ficheros del entorno `test/`: `main.tf`, `variables.tf`, `outputs.tf`, `terraform.tfvars.example`.

### Opción B — Docker / k3d (`01-infra/modules/docker-k3d/` y `01-infra/projects/rke2-rancher-platform/docker/{test,pre,pro}/`)
- Módulos atómicos `network`, `image`, `compute` (con `scripts/inspect-cluster.sh`) y orquestador `stack`.
- Red Docker `rancher-lab-net` (`kreuzwerker/docker`) y 2 clústeres:
  - `rancher-mgmt` (1 server exponiendo `8080:80` y `8443:443`).
  - `rke2-prod-sim` (1 server + 3 agents, con `--disable=servicelb` y `--disable=traefik` para usar MetalLB).
- Exportación de kubeconfigs a `03-platform-rke2/kubeconfigs/mgmt.yaml` y `workload.yaml`.
- Ficheros del entorno `test-k3d/`: `main.tf`, `variables.tf`, `outputs.tf`, `terraform.tfvars.example`.

### Opción C — VMware vSphere (`01-infra/modules/vsphere/` y `01-infra/projects/rke2-rancher-platform/vmware/{test,pre,pro}/`)
- Módulos atómicos `network`, `image`, `storage`, `compute` y orquestador `stack`.
- Preconfigurado para vCenter con PortGroups `VLAN_1009_DMZ` y `VLAN_1008_LAN`, con `allow_forged_transmits = true` y `allow_mac_changes = true` para Multus CNI y MetalLB.
- Ficheros del entorno `pro/`: `main.tf`, `variables.tf`, `outputs.tf`, `terraform.tfvars.example`.

### Opción D — KVM / libvirt (`01-infra/modules/kvm-libvirt/` y `01-infra/projects/rke2-rancher-platform/kvm/{test,pre,pro}/`)
- Módulos atómicos `network`, `image`, `storage`, `compute` y orquestador `stack` sobre `dmacvicar/libvirt`.
- Transformación XSLT `01-infra/modules/kvm-libvirt/compute/trust-guest-rx-filters.xsl` para habilitar `trustGuestRxFilters="yes"` en las interfaces virtio.
- Ficheros del entorno `pre/`: `main.tf`, `variables.tf`, `outputs.tf`, `terraform.tfvars.example`.

### Opción E — Google Cloud Platform (`01-infra/modules/gcp/` y `01-infra/projects/rke2-rancher-platform/gcp/{test,pre,pro}/`)
- Módulos atómicos `network`, `image`, `storage`, `compute` y orquestador `stack` sobre `hashicorp/google`.
- Redes `vpc-dmz` (`10.109.0.0/24`, puertos `22/80/443/6443/8443/50000`) y `vpc-lan` (`10.108.0.0/24`, tráfico interno abierto).
- Topología de 4 nodos `e2-standard-2` con discos `pd-ssd` (`rancher-mgmt-01` 40 GB en `vpc-lan`; `rke2-node-01..03` 50 GB dual-NIC con `can_ip_forward = true`), imagen SLES 15 SP7 / openSUSE Leap e inyección de clave SSH en `metadata.ssh-keys`.
- Contrato estándar en `outputs.tf` (`rancher_node`, `rke2_nodes`) y `README.md` con nota técnica sobre Multus/VIPs en GCP (Alias IP Ranges y External Passthrough NLB). Validado con `tofu init -backend=false && tofu validate`.
- Actualización de `01-infra/scripts/generate-inventory.sh` para aceptar alias directos de proveedor (`gcp`, `virtualbox`, `docker-k3d`, `kvm-libvirt`, `vsphere`) además de rutas completas.

---

## Lanzador Web de Orquestación — Semaphore UI (`05-launcher-semaphore/`)
- `05-launcher-semaphore/Dockerfile`: imagen basada en `semaphoreui/semaphore:latest` con `tofu` (y alias `terraform`), `ansible-playbook`, `kubectl`, `jq` y `openssh-client`.
- `05-launcher-semaphore/docker-compose.yml` y `.env.example`: puerto `3000:3000` (configurable con `SEMAPHORE_PORT`), SQLite persistido en `./data/`, montaje del repositorio en `/workspace/rke2-rancher-platform` y claves SSH en solo lectura. Validado con `docker compose config`.
- `05-launcher-semaphore/init-project.sh` y scripts `scripts/infra-{init,plan,apply,destroy}.sh`: inicialización idempotente vía API del proyecto `RKE2-Rancher-Platform`, Key Store, inventario dinámico `03-platform-rke2/inventory.ini` y las 5 Task Templates (`01a Init & Validate`, `01b Plan`, `01c Apply`, `01d Destroy`, `03 Bootstrap`).
- Documentación de despliegue y uso en `05-launcher-semaphore/README.md`.
