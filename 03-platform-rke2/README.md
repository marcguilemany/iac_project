# Fase 3 — Plataforma Rancher Management + Clúster RKE2 HA (`03-platform-rke2/`)

Despliega la capa de plataforma sobre los 4 nodos aprovisionados en las Fases 1 y 2:
1. **`site.yml` (Ansible)**:
   - Prepara los 4 nodos (módulos kernel, `sysctl`, desactivación de `swap`/`firewalld`, exclusión CNI en NetworkManager).
   - Instala RKE2 Single-Node, `cert-manager` y **Rancher Server** en `rancher-mgmt-*`.
   - Invoca OpenTofu (`tofu/`) y une los 3 nodos `rke2-node-*` con `--etcd --controlplane --worker`.
2. **`tofu/` (OpenTofu `rancher/rancher2`)**:
   - Declara el clúster `rke2-prod-cluster` con CNI `multus,cilium` (eBPF) y `disable-kube-proxy: true`.
   - Genera y aplica el recurso `GitRepo` de **Rancher Fleet** conectado a **Gitea** (`04-product-workloads/`).

## Ejecución
- **Desde Semaphore UI:** lanza la plantilla **`03 - Platform: Bootstrap Rancher & RKE2`**.
- **Manual:**
  ```bash
  ansible-playbook -i 03-platform-rke2/inventory.ini 03-platform-rke2/site.yml
  ```
