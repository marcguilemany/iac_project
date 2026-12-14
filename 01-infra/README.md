# Fase 1 — Infraestructura como Código Modular (`01-infra/`)

La infraestructura utiliza una arquitectura modular en **2 niveles** y **aislada por proyecto y entorno (`test/`, `pre/`, `pro/`)**:

1. **Módulos atómicos por capa** (`network/`, `image/`, `storage/`, `compute/`): desacoplan red, imagen, discos y cómputo.
2. **Módulo `stack/` (orquestador único por hipervisor)**: ensambla internamente las 4 capas para que el `main.tf` de cada proyecto/entorno solo tenga **un único bloque `module "stack"`**.

```text
  projects/<proyecto>/<proveedor>/<entorno>/main.tf
                 │
                 ▼
       module.<proveedor>/stack
         ├── ../network   (VLANs / bridges / Host-Only / red Docker / VPC)
         ├── ../image     (ISO AutoYaST / imagen base / imagen k3s / SLES GCP)
         ├── ../storage   (discos .vdi / volúmenes .qcow2 / Datastore / pd-ssd)
         └── ../compute   (ensamblaje de VMs o clústeres k3d)
```

```text
01-infra/
├── modules/
│   ├── virtualbox/      { stack, network, image, storage, compute }
│   ├── docker-k3d/      { stack, network, image, compute }
│   ├── kvm-libvirt/     { stack, network, image, storage, compute }
│   ├── vsphere/         { stack, network, image, storage, compute }
│   └── gcp/             { stack, network, image, storage, compute }
├── projects/
│   ├── _template/                   # Plantilla lista para copiar (README + test/pre/pro)
│   └── rke2-rancher-platform/       # Proyecto concreto: <proveedor>/{test,pre,pro}
│       ├── virtualbox/{test,pre,pro}
│       ├── docker/{test,pre,pro}
│       ├── kvm/{test,pre,pro}
│       ├── vmware/{test,pre,pro}
│       └── gcp/{test,pre,pro}
└── scripts/
    └── generate-inventory.sh        # Convierte `tofu output -json` -> inventario Ansible
```

---

## Uso rápido

- **Crear un nuevo proyecto desde la plantilla:** sigue [projects/_template/README.md](projects/_template/README.md).
- **Desplegar `rke2-rancher-platform`:**

```bash
cd 01-infra/projects/rke2-rancher-platform/virtualbox/test
cp terraform.tfvars.example terraform.tfvars
tofu init
tofu validate
tofu plan
tofu apply

# Generar inventario Ansible para la Fase 3 (<proveedor> <entorno>)
cd ../../../../..
./01-infra/scripts/generate-inventory.sh virtualbox test
```
