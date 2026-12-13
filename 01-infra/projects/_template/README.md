# Plantilla de Proyecto Terraform / OpenTofu (`_template`)

Esta carpeta es la **plantilla base** para crear cualquier nuevo proyecto separado en entornos independientes (**`test/`**, **`pre/`**, **`pro/`**).

Cada entorno tiene un `main.tf` mínimo con **un único bloque `module "stack"`**, que por debajo orquesta automáticamente los módulos atómicos de **red (`network`)**, **imagen (`image`)**, **discos (`storage`)** y **cómputo (`compute`)**.

Cada entorno mantiene su propio `terraform.tfstate` y su propia lista de máquinas (`vms`), así que modificar o destruir `test/` nunca afecta a `pre/` ni a `pro/`.

---

## 1. Crear un proyecto nuevo

```bash
# 1. Copiar la plantilla con el nombre de tu proyecto
cp -r 01-infra/projects/_template 01-infra/projects/mi-nuevo-proyecto

# 2. Entrar en el entorno deseado (test, pre o pro)
cd 01-infra/projects/mi-nuevo-proyecto/test

# 3. Copiar el ejemplo de variables y definir las máquinas del entorno
cp terraform.tfvars.example terraform.tfvars
vim terraform.tfvars
```

---

## 2. Stacks disponibles (`source` en `main.tf`)

| Stack (`source`) | Hipervisor | Capas internas |
| :--- | :--- | :--- |
| `../../../modules/virtualbox/stack` | VirtualBox (Windows/WSL2) | `network` + `image` + `storage` + `compute` |
| `../../../modules/docker-k3d/stack` | Docker / k3d | `network` + `image` + `compute` |
| `../../../modules/kvm-libvirt/stack` | QEMU / KVM (`libvirt`) | `network` + `image` + `storage` + `compute` |
| `../../../modules/vsphere/stack` | VMware vSphere / vCenter | `network` + `image` + `storage` + `compute` |

---

## 3. Definir las máquinas del entorno (`terraform.tfvars`)

```hcl
vms = {
  "app-test-01" = {
    cpus             = 2
    ram_mb           = 4096
    disk_gb          = 40
    ip_mgmt          = "192.168.56.21"
    ip_dmz           = "192.168.56.21"
    mac_dmz          = "08:00:27:30:00:21"
    enable_lan_nic   = false
    promiscuous_mode = false
    group            = "app"
    roles            = ["app"]
  }
}
```

---

## 4. Ciclo de vida (chuleta rápida)

```bash
tofu init       # Descarga proveedores y enlaza módulos
tofu validate   # Valida sintaxis HCL
tofu plan       # Previsualiza cambios sin aplicar
tofu apply      # Aplica los cambios
tofu output     # Muestra IPs, MACs y metadata exportada
tofu destroy    # Destruye SOLO las máquinas de este entorno
```

*(Si usas `terraform` en lugar de `tofu`, los comandos son exactamente iguales.)*
