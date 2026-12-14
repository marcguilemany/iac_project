# Backlog Completado (`backlog_done.md`)

Registro de las tareas y entregables de la especificación maestra que ya han sido implementados en el repositorio.

---

## Documentación Base y Convenciones
- Definición de convenciones del repositorio en `AGENTS.md`.
- Documentación de arquitectura multi-tenant para SAP Business One en `docs/Arquitectura.md`.
- Configuración de `.gitignore` para artefactos de Terraform/OpenTofu y ficheros temporales.

---

## FASE 1: Infraestructura como Código (`01-infra/`)

Implementada con una **arquitectura modular en 2 niveles** (`modules/<proveedor>/{network,image,storage,compute,stack}` + `projects/<proyecto>/<entorno>`) que sustituye y mejora la estructura plana `providers/*` prevista inicialmente, manteniendo el contrato común de salidas en `outputs.tf` (`rancher_node` y `rke2_nodes` con nombres, IPs y direcciones MAC).

### Estructura y Documentación
- `01-infra/README.md`: documentación de la arquitectura modular de 2 niveles y guía de uso rápido.
- `01-infra/projects/_template/`: plantilla reutilizable para nuevos proyectos con `README.md` y entornos `test/`, `pre/`, `pro/`.
- `01-infra/scripts/generate-inventory.sh`: convierte `tofu output -json` en `03-platform-rke2/inventory.ini` (soporta tanto el contrato `rancher_node` + `rke2_nodes` como el formato genérico `vms`).

### Opción A — VirtualBox (`01-infra/modules/virtualbox/` y `01-infra/projects/rke2-rancher-platform/test/`)
- Módulos atómicos `network`, `image`, `storage`, `compute` y orquestador `stack`.
- Script `01-infra/modules/virtualbox/network/scripts/detect-vbox-network.sh`: verifica `/usr/local/bin/VBoxManage` apuntando a `/mnt/c/Program Files/Oracle/VirtualBox/VBoxManage.exe` y detecta automáticamente los adaptadores Host-Only activos en Windows.
- Declaración de las 4 VMs con discos `.vdi` vacíos (`rancher-mgmt-01` y `rke2-node-01`, `rke2-node-02`, `rke2-node-03`), doble interfaz Host-Only (`eth0` DMZ y `eth1` LAN) + NAT y modo promiscuo habilitado en los 3 nodos RKE2 para Multus CNI.
- Ficheros del entorno `test/`: `main.tf`, `variables.tf`, `outputs.tf`, `terraform.tfvars.example`.

### Opción B — Docker / k3d (`01-infra/modules/docker-k3d/` y `01-infra/projects/rke2-rancher-platform/test-k3d/`)
- Módulos atómicos `network`, `image`, `compute` (con `scripts/inspect-cluster.sh`) y orquestador `stack`.
- Red Docker `rancher-lab-net` (`kreuzwerker/docker`) y 2 clústeres:
  - `rancher-mgmt` (1 server exponiendo `8080:80` y `8443:443`).
  - `rke2-prod-sim` (1 server + 3 agents, con `--disable=servicelb` y `--disable=traefik` para usar MetalLB).
- Exportación de kubeconfigs a `03-platform-rke2/kubeconfigs/mgmt.yaml` y `workload.yaml`.
- Ficheros del entorno `test-k3d/`: `main.tf`, `variables.tf`, `outputs.tf`, `terraform.tfvars.example`.

### Opción C — VMware vSphere (`01-infra/modules/vsphere/` y `01-infra/projects/rke2-rancher-platform/pro/`)
- Módulos atómicos `network`, `image`, `storage`, `compute` y orquestador `stack`.
- Preconfigurado para vCenter con PortGroups `VLAN_1009_DMZ` y `VLAN_1008_LAN`, con `allow_forged_transmits = true` y `allow_mac_changes = true` para Multus CNI y MetalLB.
- Ficheros del entorno `pro/`: `main.tf`, `variables.tf`, `outputs.tf`, `terraform.tfvars.example`.

### Opción D — KVM / libvirt (`01-infra/modules/kvm-libvirt/` y `01-infra/projects/rke2-rancher-platform/pre/`)
- Módulos atómicos `network`, `image`, `storage`, `compute` y orquestador `stack` sobre `dmacvicar/libvirt`.
- Transformación XSLT `01-infra/modules/kvm-libvirt/compute/trust-guest-rx-filters.xsl` para habilitar `trustGuestRxFilters="yes"` en las interfaces virtio.
- Ficheros del entorno `pre/`: `main.tf`, `variables.tf`, `outputs.tf`, `terraform.tfvars.example`.
