# Fase 4 — Capa de Producto: Reverse Proxy Multi-Tenant SAP B1 (`04-product-workloads/`)

Gestionada mediante **GitOps (Gitea → Rancher Fleet)** sobre el clúster RKE2 aprovisionado en la Fase 3.

## Estructura
- **`infrastructure/metallb/`**: pools de VIPs fijas en DMZ (`autoAssign: false`) y `L2Advertisement` sobre `eth0`.
- **`infrastructure/multus/`**: `NetworkAttachmentDefinition` (`lan-sap-europa` y `lan-sap-usa`) sobre `eth1` con rutas estáticas hacia las subredes privadas SAP.
- **`charts/sap-b1-tenant/`**: Helm Chart estándar no-root (`nginx:1.27-alpine`, `UID 101`, `readOnlyRootFilesystem: true`, `replicas >= 2`, `podAntiAffinity`, `PodDisruptionBudget`, `NetworkPolicy` Zero Cross-Tenant y mapeo de puertos `80->8080`, `443->8444`, `8443->8443`).
- **`tenants/`**: definiciones `fleet.yaml` por región y cliente:
  - [europa/argdemo/fleet.yaml](tenants/europa/argdemo/fleet.yaml)
  - [usa/piloto-us/fleet.yaml](tenants/usa/piloto-us/fleet.yaml)

## Validación local con Helm
```bash
helm lint 04-product-workloads/charts/sap-b1-tenant
helm template argdemo 04-product-workloads/charts/sap-b1-tenant \
  -f <(yq '.helm.values' 04-product-workloads/tenants/europa/argdemo/fleet.yaml)
```
