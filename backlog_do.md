# Especificación Maestra del Proyecto: Plataforma RKE2 + Rancher Multi-Tenant (Pendiente)

> **Nota:** La **Fase 1 (`01-infra/`)** y la documentación base ya están completadas y registradas en [`backlog_done.md`](backlog_done.md). Este fichero recoge exclusivamente las fases, artefactos y validaciones pendientes.

## 1. Visión General y Objetivo
Este proyecto implementa un despliegue **Zero-Touch Provisioning (ZTP)** dividido en **4 fases estrictamente desacopladas**. El objetivo es validar toda la cadena en un laboratorio local en Windows/WSL2 mediante **Terraform/OpenTofu** y poder trasladarla sin reescribir la lógica de plataforma ni de producto hacia **VMware vSphere (con SUSE Manager 5.0)** o hacia un hipervisor **KVM (`libvirt` / Harvester)**.

### Topología Lógica del Sistema (4 Nodos Base)
1. **1 Nodo de Gestión (`rancher-mgmt-01`):** SLES con RKE2 *Single-Node* + `cert-manager` + **Rancher Management Server** (incluye motor GitOps **Rancher Fleet** conectado a **Gitea**).
2. **3 Nodos de Clúster (`rke2-node-01`, `rke2-node-02`, `rke2-node-03`):** Clúster **RKE2** en Alta Disponibilidad (roles `etcd`, `controlplane` y `worker`) con **Cilium (eBPF)** + **Multus CNI** + **MetalLB** y doble interfaz de red:
   - `eth0`: Red DMZ / Pública (entrada VIPs MetalLB).
   - `net1` (sobre `eth1`): Red LAN Privada (salida aislada hacia backends internos).

---

## 2. Estructura Pendiente del Repositorio

```text
iac_project/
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
## Añadido Manual ##

## Objetivo
Añadir dos capacidades adicionales a `~/rke2-rancher-platform/` manteniendo el aislamiento estricto entre capas:
1. **Interfaz Web de Orquestación (`05-launcher-semaphore/`):** Desplegar **Semaphore UI** sobre Docker en WSL2 para lanzar de forma visual (con botones, inventarios y almacén de claves) los despliegues de Terraform/OpenTofu (Fase 1) y Ansible (Fase 3), dejando la Fase 4 (GitOps) a **Rancher Fleet**.
2. **Proveedor Cloud (`01-infra/providers/gcp/`):** Añadir **Google Cloud Platform (GCP)** como cuarto proveedor de Fase 1 (`virtualbox`, `docker-k3d`, `vsphere`, `kvm-libvirt`, **`gcp`**) cumpliendo exactamente el mismo contrato `outputs.tf` para probar el despliegue completo en nube pública.

---

## Parte 1: Lanzador Web con Semaphore UI (`05-launcher-semaphore/`)

### 1.1. Despliegue Docker (`docker-compose.yml`)
Crea `05-launcher-semaphore/docker-compose.yml` con:
- **Servicio `semaphore` (`semaphoreui/semaphore:latest`):**
  - Puerto expuesto: `3000:3000` (`http://localhost:3000`).
  - Base de datos embebida BoltDB (o SQLite) persistida en volumen local `./data/` para no necesitar levantar otro contenedor de base de datos en laboratorio.
  - Volumen montado de tu repositorio: `../:/workspace/rke2-rancher-platform` y tus claves SSH `~/.ssh:/root/.ssh:ro`.
  - Imagen o `Dockerfile` extendido ligero que incluya los binarios `tofu` (OpenTofu), `terraform`, `ansible-playbook` y `kubectl` listos para ejecutar tareas directamente desde la interfaz web.

### 1.2. Configuración de Proyectos y Plantillas en Semaphore UI
Documenta e inicializa (vía API de Semaphore o guía rápida) un proyecto llamado **`RKE2-Rancher-Platform`** con:
- **Key Store:** Clave SSH privada (`id_ed25519`) y credenciales de nube/vCenter.
- **Inventory:** Apuntando dinámicamente a `03-platform-rke2/inventory.ini` generado por la Fase 1.
- **Task Templates (Botones en UI):**
  1. `01 - Infra: Apply (Seleccionar Provider)` -> Ejecuta `tofu init && tofu apply -auto-approve` en `01-infra/providers/<provider>` y corre `generate-inventory.sh`.
  2. `01 - Infra: Destroy` -> Ejecuta `tofu destroy -auto-approve` para limpiar recursos y evitar costes en cloud.
  3. `03 - Platform: Bootstrap Rancher & RKE2` -> Ejecuta `ansible-playbook -i inventory.ini site.yml`[cite: 1].

---

## Parte 2: Proveedor Google Cloud (`01-infra/providers/gcp/`)

### 2.1. Arquitectura de Red y Cómputo en GCP
Crea el módulo `01-infra/providers/gcp/` (`main.tf`, `variables.tf`, `outputs.tf`, `terraform.tfvars.example`) respetando la misma topología de 4 nodos y doble red:
1. **Redes VPC (Simulando VLAN 1009 DMZ y VLAN 1008 LAN):**
   - `vpc-dmz` + subred `10.109.0.0/24` (equivale a VLAN 1009 DMZ) con reglas de firewall permitiendo `22/tcp`, `80/tcp`, `443/tcp`, `6443/tcp`, `8443/tcp` y `50000/tcp`[cite: 1, 2].
   - `vpc-lan` + subred `10.108.0.0/24` (equivale a VLAN 1008 LAN privada) con tráfico interno abierto entre nodos y hacia backends[cite: 1].
2. **Máquinas Virtuales (`google_compute_instance`):**
   - **`rancher-mgmt-01`:** `e2-standard-2` (2 vCPU, 8 GB RAM), imagen SLES 15 SP7 (`suse-cloud/sles-15-sp7`) o openSUSE Leap, disco SSD 40 GB, 1 interfaz en `vpc-lan` (con IP externa efímera opcional para acceso desde WSL2/Semaphore).
   - **`rke2-node-01`, `rke2-node-02`, `rke2-node-03`:** `e2-standard-2` (2 vCPU, 8 GB RAM), disco SSD 50 GB, **2 interfaces de red** (`nic0` en `vpc-dmz` y `nic1` en `vpc-lan`) y `can_ip_forward = true` (obligatorio en GCP para que Cilium y MetalLB/Alias IPs enruten tráfico entre Pods).
   - Inyección automática de la clave pública SSH (`~/.ssh/id_ed25519.pub`) mediante `metadata.ssh-keys` para que Ansible entre directo sin contraseña (en cloud pública se omite la Fase 2 de AutoYaST porque GCP arranca directamente desde la imagen oficial de SUSE).

### 2.2. Contrato de Salida (`outputs.tf`) Estándar
Debe exportar exactamente las mismas estructuras que `virtualbox`, `vsphere` y `kvm-libvirt` (`rancher_node` y `rke2_nodes` con `name`, `ip_dmz`, `ip_lan`, `mac_dmz`) para que `01-infra/scripts/generate-inventory.sh` genere el `inventory.ini` sin modificar ni una línea de la Fase 3.

### 2.3. Nota Técnica sobre Multus / VIPs en GCP
- En nube pública (GCP), las redes VPC son capa 3 (no permiten ARP gratuito L2 tradicional como en VMware/KVM). Documenta en el `README.md` de `gcp/` que para publicar VIPs de clientes en GCP se utilizan **Alias IP Ranges** en `nic0` o un **Network Load Balancer (Passthrough)** apuntando a los 3 nodos RKE2, manteniendo intacto el Helm Chart del producto en Fase 4.

---

## Tareas para Antigravity
1. Crea `05-launcher-semaphore/` con su `Dockerfile` (con `tofu`, `ansible` y `kubectl` preinstalados) y `docker-compose.yml`, validando con `docker compose config`.
2. Crea `01-infra/providers/gcp/` con todos sus ficheros Terraform/OpenTofu y valida la sintaxis con `tofu validate` (o `terraform validate`).
3. Actualiza `01-infra/scripts/generate-inventory.sh` para que acepte `gcp` como argumento (`./generate-inventory.sh gcp`) además de `virtualbox`, `vsphere` y `kvm-libvirt`.


## 3. Detalle de Ejecución por Fases Pendientes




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

## 4. Validación y Arranque Pendientes
1. Generar los directorios y ficheros de las **Fases 2, 3 y 4** descritos arriba.
2. Validar la sintaxis de todos los artefactos generados:
   - Terraform / OpenTofu (`tofu validate`) en los 4 entornos de `01-infra/projects/rke2-rancher-platform/` (`test`, `test-k3d`, `pre`, `pro`) y en `03-platform-rke2/tofu/`.
   - AutoYaST (`xmllint --noout 02-os-provisioning/autoyast.xml`).
   - Ansible (`ansible-playbook --syntax-check 03-platform-rke2/site.yml`).
   - Helm (`helm lint 04-product-workloads/charts/sap-b1-tenant`).
3. Para el arranque inicial en WSL2, elegir y ejecutar:
   - `01-infra/projects/rke2-rancher-platform/test-k3d` (validación rápida de Rancher + Fleet + Producto en Docker/k3d), o
   - `01-infra/projects/rke2-rancher-platform/test` (validación completa de creación de VMs en VirtualBox + AutoYaST).
