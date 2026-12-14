# Entorno GCP — `rke2-rancher-platform` (`01-infra/projects/rke2-rancher-platform/gcp/{test,pre,pro}/`)

Despliega la topología de 4 nodos (`rancher-mgmt-01` + `rke2-node-01..03`) en **Google Cloud Platform (GCP)** respetando exactamente el contrato común de `outputs.tf` de la Fase 1 (`rancher_node` y `rke2_nodes`).

## Topología aprovisionada
- **`rke2-vpc-dmz` (`10.109.0.0/24`):** equivale a `VLAN_1009_DMZ`. Reglas de firewall para `22/tcp`, `80/tcp`, `443/tcp`, `6443/tcp`, `8443/tcp` y `50000/tcp`.
- **`rke2-vpc-lan` (`10.108.0.0/24`):** equivale a `VLAN_1008_LAN`. Tráfico interno abierto entre nodos y hacia backends privados.
- **Instancias (`e2-standard-2`, 2 vCPU, 8 GB RAM, disco `pd-ssd`):**
  - `rancher-mgmt-01`: 40 GB SSD, 1 NIC en `vpc-lan` (con IP externa efímera opcional para acceso desde WSL2/Semaphore).
  - `rke2-node-01`, `rke2-node-02`, `rke2-node-03`: 50 GB SSD, **2 NICs** (`nic0` en `vpc-dmz`, `nic1` en `vpc-lan`) y `can_ip_forward = true`.
- **Acceso SSH y Fase 2:** En GCP se omite la Fase 2 (AutoYaST), ya que las instancias arrancan directamente desde la imagen oficial de SUSE (`suse-cloud/sles-15-sp7` u `opensuse-cloud/opensuse-leap`) con la clave pública `~/.ssh/id_ed25519.pub` inyectada en `metadata.ssh-keys` para el usuario `devops`.

## Uso rápido

```bash
cd 01-infra/projects/rke2-rancher-platform/gcp/test
cp terraform.tfvars.example terraform.tfvars
# Edita terraform.tfvars con tu gcp_project_id

tofu init
tofu validate
tofu plan
tofu apply

# Generar inventario Ansible para la Fase 3 usando el alias `gcp`
cd ../../../../..
./01-infra/scripts/generate-inventory.sh gcp test
```

---

## Nota Técnica sobre Multus / VIPs en GCP

En nube pública (GCP), las redes VPC operan en **capa 3 (L3)** y **no permiten ARP gratuito (GARP) ni broadcast L2 tradicional** como ocurre en VMware vSphere o KVM/libvirt. Por ello, MetalLB en modo L2 (`L2Advertisement`) no puede anunciar VIPs directamente mediante ARP en `vpc-dmz`.

Para publicar las VIPs de clientes en GCP manteniendo **totalmente intacto el Helm Chart del producto en la Fase 4** (`04-product-workloads/charts/sap-b1-tenant/`), existen dos opciones soportadas:

1. **Alias IP Ranges en `nic0`:** Asignar rangos secundarios (`alias_ip_range`) en la interfaz `nic0` de los nodos RKE2 y enrutar el tráfico hacia los Pods con `can_ip_forward = true` (ya habilitado en los 3 nodos).
2. **External Passthrough Network Load Balancer (NLB):** Crear un NLB regional de GCP apuntando a un *Instance Group* con los 3 nodos RKE2 (`rke2-node-01..03`) en los puertos `80`, `443` y `8443` (preservando la IP origen del cliente y el tráfico TLS extremo a extremo sin terminación en el balanceador).

En ambos casos, el servicio interno de Kubernetes y las `NetworkPolicy` de Cilium del chart `sap-b1-tenant` no requieren ninguna modificación.
