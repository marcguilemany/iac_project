# Especificación Maestra del Proyecto: Plataforma RKE2 + Rancher Multi-Tenant (Lab -> Cloud VMware / KVM)

## 1. Visión General y Objetivo
Este proyecto implementa un despliegue **Zero-Touch Provisioning (ZTP)** dividido en **4 fases estrictamente desacopladas**. El objetivo es validar toda la cadena en un laboratorio local en Windows/WSL2 mediante **Terraform/OpenTofu** y poder trasladarla sin reescribir la lógica de plataforma ni de producto hacia **VMware vSphere (con SUSE Manager 5.0)** o hacia un hipervisor **KVM (`libvirt` / Harvester)**.

### Topología Lógica del Sistema (4 Nodos Base)
1. **1 Nodo de Gestión (`rancher-mgmt-01`):** SLES con RKE2 *Single-Node* + `cert-manager` + **Rancher Management Server** (incluye motor GitOps **Rancher Fleet** conectado a **Gitea**).
2. **3 Nodos de Clúster (`rke2-node-01`, `rke2-node-02`, `rke2-node-03`):** Clúster **RKE2** en Alta Disponibilidad (roles `etcd`, `controlplane` y `worker`) con **Cilium (eBPF)** + **Multus CNI** + **MetalLB** y doble interfaz de red:
   - `eth0`: Red DMZ / Pública (entrada VIPs MetalLB).
   - `net1` (sobre `eth1`): Red LAN Privada (salida aislada hacia backends internos).

---

## 2. Estructura Modular del Repositorio

```text
rke2-rancher-platform/
├── 01-infra/                        # FASE 1: Creación de infraestructura con Terraform/OpenTofu
│   ├── providers/
│   │   ├── virtualbox/              # [LAB A - COMPLETO] Terraform sobre VirtualBox (WSL2 -> VBoxManage)
│   │   ├── docker-k3d/              # [LAB B - RÁPIDO] Terraform sobre Docker/k3d (salta SO, prueba K8s en 1 min)
│   │   ├── vsphere/                 # [PROD CLOUD] Terraform sobre VMware vCenter (VLAN 1008 / VLAN 1009)
│   │   └── kvm-libvirt/             # [PROD KVM] Terraform sobre QEMU/KVM (`dmacvicar/libvirt`)
│   └── scripts/
│       └── generate-inventory.sh    # Convierte `tofu output -json` -> `03-platform-rke2/inventory.ini`
├── 02-os-provisioning/              # FASE 2: Instalación desatendida de SLES 16 / 15 SP7
│   ├── autoyast.xml                 # Perfil desatendido (particionado, red dual-NIC, SSH, módulos RKE2)
│   ├── build-iso.sh                 # Inyección AutoYaST en ISO para arranque autónomo en VirtualBox/vSphere
│   └── suse-manager-5/              # Scripts `mgrctl` para Cobbler PXE/DHCP (/29) en SUSE Manager 5.0
├── 03-platform-rke2/                # FASE 3: Despliegue de Rancher (1 nodo) + Clúster RKE2 (3 nodos)
│   ├── inventory.ini                # Generado automáticamente desde Fase 1
│   ├── site.yml                     # Ansible: prepara SO, levanta Rancher y une los 3 nodos RKE2
│   └── tofu/
│       └── main.tf                  # OpenTofu (`rancher/rancher2`): crea clúster RKE2 + vincula Gitea en Fleet
└── 04-product-workloads/            # FASE 4: Capa de Producto (GitOps en Gitea -> Rancher Fleet)
    ├── infrastructure/
    │   ├── metallb/                 # Pool de VIPs en DMZ (`IPAddressPool` + `L2Advertisement`)
    │   └── multus/                  # `NetworkAttachmentDefinition` (IPVLAN/Macvlan sobre `eth1`)
    ├── charts/
    │   └── sap-b1-tenant/           # Helm Chart estándar (NGINX no-root, 2 réplicas HA, NetworkPolicy eBPF)
    └── tenants/                     # Ficheros `fleet.yaml` por cliente (1 IP pública -> 3 VMs internas)
```

---

## 3. Detalle de Ejecución por Fases (Instrucciones para Antigravity)

### FASE 1: Infraestructura como Código (`01-infra/`)
**Regla de diseño obligatoria:** Todas las variantes de `01-infra/providers/*` deben exportar el mismo contrato en `outputs.tf` (`rancher_node` y `rke2_nodes` con sus nombres, IPs y direcciones MAC) para que las fases siguientes sean completamente agnósticas al hipervisor.

#### Opción A: `01-infra/providers/virtualbox/` (Prueba completa de punta a punta en Windows/WSL2)
- Verifica que `/usr/local/bin/VBoxManage` apunta a `/mnt/c/Program Files/Oracle/VirtualBox/VBoxManage.exe`.
- Detecta el nombre exacto de los adaptadores Host-Only activos en Windows (`VBoxManage list hostonlyifs`).
- Declara en Terraform 4 VMs con discos `.vdi` vacíos:
  - `rancher-mgmt-01`: 2 vCPU, 4 GB RAM, 40 GB disco, 1 interfaz Host-Only + 1 NAT.
  - `rke2-node-01`, `rke2-node-02`, `rke2-node-03`: 2 vCPU, 4 GB RAM, 50 GB disco, **2 interfaces Host-Only** (`eth0` DMZ y `eth1` LAN) + 1 NAT.
- Habilita modo promiscuo (`--nicpromisc2 allow-all` y `--nicpromisc3 allow-all`) en los 3 nodos RKE2 para soportar Multus CNI.

#### Opción B: `01-infra/providers/docker-k3d/` (Prueba rápida en contenedores sin esperar instalación de SO)
- Usa Terraform (provider `pvotal/k3d` o `kreuzwerker/docker`) para levantar en WSL2 una red Docker `rancher-lab-net` (`172.28.0.0/16`) con 2 clústeres:
  - `rancher-mgmt` (1 nodo exponiendo `8080:80` y `8443:443`).
  - `rke2-prod-sim` (1 server + 3 workers, con `--disable=servicelb` para usar MetalLB).
- Exporta los kubeconfigs a `03-platform-rke2/kubeconfigs/mgmt.yaml` y `workload.yaml` para ejecutar directamente la Fase 3 (Rancher + Fleet) y la Fase 4 (Producto).

#### Opción C y D: `01-infra/providers/vsphere/` y `01-infra/providers/kvm-libvirt/` (Plantillas listas para producción)
- `vsphere/`: Preconfigurado para vCenter, PortGroups `VLAN_1009_DMZ` (`100.75.9.128/25`) y `VLAN_1008_LAN` (`100.75.9.0/25`), con `forged_transmits = true` y `allow_mac_changes = true` en el PortGroup para Multus.
- `kvm-libvirt/`: Preconfigurado para `qemu+ssh://.../system` (`dmacvicar/libvirt`) con `trust_guest_rx_filters = true`.

---

### FASE 2: Instalación Autónoma del Sistema Operativo (`02-os-provisioning/`)
*(Se omite únicamente si se utiliza `docker-k3d` en la Fase 1).*

1. **`autoyast.xml` (SLES 16 / SLES 15 SP7):**
   - Particionado automático completo sobre `/dev/sda` sin confirmación interactiva.
   - Configuración de interfaces de red (DHCP en NAT y direccionamiento estático/reservado en redes privadas).
   - Desactivación de `firewalld`, habilitación de `sshd`, creación del usuario `devops` (`sudo` sin contraseña) e inyección automática de `~/.ssh/id_ed25519.pub`.
   - Carga persistente de módulos de kernel (`br_netfilter`, `overlay`, `ip_tables`, `iptable_nat`).
   - Paquetes base: `curl`, `vim`, `git`, `iptables`, `conntrack-tools`, `open-iscsi`.
   - Reinicio automático al finalizar (`<reboot config:type="boolean">true</reboot>`).
2. **En Laboratorio VirtualBox (`build-iso.sh`):**
   - Toma la ISO oficial de SLES (`SLES16_ISO_PATH`), inyecta el `autoyast.xml` y modifica GRUB con `xorriso` añadiendo `autoyast=device://sr0/autoyast.xml` para arranque 100% desatendido.
   - Valida el XML con `xmllint --noout autoyast.xml`.
3. **En Producción VMware + SUSE Manager 5.0 (`suse-manager-5/`):**
   - El mismo `autoyast.xml` se registra en SUSE Manager (`Autoinstallation -> Profiles`) vinculado a una *Activation Key* (registro Salt automático) y se sirve vía PXE/DHCP (subred `/29` en Cobbler configurada mediante `mgrctl term` y `cobbler sync`).

---

### FASE 3: Despliegue de Rancher y Clúster RKE2 de 3 Nodos (`03-platform-rke2/`)
1. **Ansible (`site.yml`):**
   - Aplica parámetros `sysctl` (`net.ipv4.ip_forward=1`, `net.bridge.bridge-nf-call-iptables=1`, `net.ipv4.conf.all.rp_filter=0`) en los 4 nodos.
   - Instala **RKE2 Server** en `rancher-mgmt-01`, despliega `cert-manager` y **Rancher Server** mediante Helm en el namespace `cattle-system`, y extrae el token de API.
2. **OpenTofu (`tofu/main.tf` con provider `rancher/rancher2`):**
   - Declara el clúster `rke2-prod-cluster` en Rancher con CNI `["multus", "cilium"]` y `disable-kube-proxy: true`.
   - Registra el repositorio de **Gitea** en **Rancher Fleet** (`fleet.cattle.io/v1alpha1.GitRepo`).
   - Extrae el comando de registro (`insecure_node_command`) y Ansible lo ejecuta en `rke2-node-01`, `rke2-node-02` y `rke2-node-03` con los flags `--etcd --controlplane --worker`.

---

### FASE 4: Capa de Producto — Reverse Proxy Multi-Tenant (`04-product-workloads/`)
1. **Infraestructura de Red del Clúster (`infrastructure/`):**
   - **MetalLB:** Publica 1 VIP fija en la DMZ (`eth0`) por cada cliente (`autoAssign: false`).
   - **Multus CNI:** Crea la segunda interfaz `net1` en cada Pod conectada a la LAN (`eth1`) con rutas estáticas hacia los backends internos (manteniendo el *default gateway* siempre en `eth0`).
2. **Helm Chart Estándar (`charts/sap-b1-tenant/`):**
   - Despliega por cada cliente un `Namespace` aislado (`tenant-<nombre>`), un `Deployment` de NGINX no-root (`nginx:1.27-alpine`, `UID 101`, `readOnlyRootFilesystem: true`, `replicas: 2` con `podAntiAffinity` en nodos distintos) y un `PodDisruptionBudget` (`minAvailable: 1`).
   - Aplica una `NetworkPolicy` estricta en Cilium (*Zero Cross-Tenant*: deniega tráfico entre namespaces y solo permite salida hacia CoreDNS y las IPs/puertos SAP autorizados del cliente).
   - Mapeo de puertos validado para SAP B1:
     - `80 -> 8080`: Redirección permanente `301` hacia HTTPS.
     - `443 -> 8444`: Exclusivo para Web Client Fiori (`/`, `/webx`, `/sapui5`, `/auth/auth/`, `/auth/sp/`).
     - `8443 -> 8443`: Concentrador de servicios (`/ControlCenter`, `/sld`, `/auth/` Keycloak, `/b1s`, `/Enablement`, `/dispatcher`, `/B1iXcellerator`, `/mobileservice`).
   - Incluye buffers dimensionados para tokens OIDC/SAML (`proxy_buffer_size 128k`, `proxy_buffers 4 256k`) y soporte WebSockets (`HTTP/1.1` + `Upgrade`).

---

## 4. Orden de Ejecución y Validación para Antigravity
1. Genera toda la estructura de directorios y ficheros de las 4 fases descrita en este documento dentro de `~/rke2-rancher-platform/`.
2. Valida la sintaxis de todos los artefactos generados:
   - Terraform / OpenTofu (`tofu validate`) en los 4 proveedores y en `03-platform-rke2/tofu/`.
   - AutoYaST (`xmllint --noout 02-os-provisioning/autoyast.xml`).
   - Ansible (`ansible-playbook --syntax-check 03-platform-rke2/site.yml`).
   - Helm (`helm lint 04-product-workloads/charts/sap-b1-tenant`).
3. Para el arranque inicial en este entorno WSL2, pregunta al usuario si desea ejecutar primero `01-infra/providers/docker-k3d` (validación rápida de Rancher + Fleet + Producto en 2 minutos) o `01-infra/providers/virtualbox` (validación completa de creación de VMs + AutoYaST).