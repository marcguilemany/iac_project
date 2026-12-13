# Especificación de Proyecto IaC: Laboratorio de Pruebas en VirtualBox desde WSL2

## 1. Rol y Objetivo
Actúa como un **Ingeniero Senior DevOps / Infraestructura como Código (IaC)**. Tu objetivo es crear y validar un proyecto completo de **OpenTofu / Terraform + Cloud-Init** dentro de mi entorno **WSL2 (Ubuntu)** que aprovisione máquinas virtuales de prueba directamente sobre mi instalación de **Oracle VirtualBox en Windows** (sin instalar KVM/libvirt dentro de VirtualBox).

Este entorno servirá como laboratorio local de validación antes de migrar la definición declarativa hacia un hipervisor KVM/libvirt en producción.

---

## 2. Arquitectura y Entorno de Ejecución
* **Control Plane (donde ejecutas comandos):** WSL2 Ubuntu en Windows.
* **Hipervisor Destino:** Oracle VirtualBox instalado en el host Windows (`C:\Program Files\Oracle\VirtualBox\VBoxManage.exe`).
* **Herramientas IaC:** Terraform o OpenTofu (`>= 1.5.0`) con el proveedor `terra-farm/virtualbox` (`0.2.2-alpha.1`).
* **Red de las VMs:**
  * **Interfaz 1 (`nat`):** Para salida a Internet de las VMs (descarga de paquetes y actualizaciones).
  * **Interfaz 2 (`hostonly`):** Adaptador Host-Only de VirtualBox para comunicación directa por SSH desde WSL2/Windows hacia las VMs creadas.

---

## 3. Estructura de Directorios a Generar
Crea el proyecto en la carpeta `~/vbox-iac-lab/` con la siguiente estructura exacta:

```text
vbox-iac-lab/
├── main.tf              # Proveedor VirtualBox y definición del recurso virtualbox_vm
├── variables.tf         # Parámetros configurables (nodos, CPU, RAM, imagen, adaptador)
├── terraform.tfvars     # Valores de laboratorio (2 nodos, 2 vCPU, 2048 mib)
├── cloud-init/
│   └── user-data.yaml   # Inicialización (usuario devops, clave SSH, paquetes base)
└── outputs.tf           # Nombres e IPs Host-Only asignadas a cada VM
```

---

## 4. Requisitos Técnicos de Cada Componente

### A. Preparación del Puente WSL2 $\rightarrow$ VirtualBox (Windows)
Antes de inicializar Terraform, verifica y configura el acceso al binario de VirtualBox de Windows:
1. Comprueba si `/usr/local/bin/VBoxManage` existe; si no existe, créalo enlazando `"/mnt/c/Program Files/Oracle/VirtualBox/VBoxManage.exe"`.
2. Ejecuta `VBoxManage --version` para confirmar conectividad con el hipervisor de Windows.
3. Ejecuta `VBoxManage list hostonlyifs | grep "^Name:"` para detectar el nombre exacto del adaptador Host-Only activo en Windows (por ejemplo, `"VirtualBox Host-Only Ethernet Adapter"` o `"Adaptador de Ethernet VirtualBox Host-Only"`) e inyéctalo automáticamente en `terraform.tfvars`.
4. Verifica que exista una clave pública SSH en `~/.ssh/id_ed25519.pub` (si no existe, genérala sin passphrase o usa `~/.ssh/id_rsa.pub`).

### B. `variables.tf`
Define las siguientes variables con validación y valores por defecto razonables:
* `vm_count` (`number`, default `2`)
* `vm_prefix` (`string`, default `"rke2-lab"`)
* `cpus` (`number`, default `2`)
* `memory` (`string`, default `"2048 mib"`)
* `image_url` (`string`, default `"https://app.vagrantup.com/ubuntu/boxes/jammy64/versions/20241002.0.0/providers/virtualbox.box"`)
* `host_adapter` (`string`, nombre exacto del adaptador Host-Only detectado en el paso A.3)
* `ssh_public_key_path` (`string`, default `"~/.ssh/id_ed25519.pub"`)

### C. `cloud-init/user-data.yaml`
Configuración `#cloud-config` que:
1. Cree el usuario `devops` con permisos `sudo` sin contraseña (`ALL=(ALL) NOPASSWD:ALL`), shell `/bin/bash` e inyecte la clave pública SSH mediante la variable de plantilla `${ssh_public_key}`.
2. Actualice repositorios (`package_update: true`) e instale `curl`, `vim` y `net-tools`.

### D. `main.tf`
1. Configura `required_providers` con `virtualbox = { source = "terra-farm/virtualbox", version = "0.2.2-alpha.1" }`.
2. Configura `provider "virtualbox"` con `delay = 60` y `mintimeout = 5`.
3. Declara el recurso `virtualbox_vm.nodes` con `count = var.vm_count`:
   * `name = format("%s-%02d", var.vm_prefix, count.index + 1)`
   * `image = var.image_url`
   * `cpus = var.cpus`
   * `memory = var.memory`
   * `user_data` renderizado con `templatefile("${path.module}/cloud-init/user-data.yaml", ...)`
   * Primer `network_adapter`: `type = "nat"`, `device = "IntelPro1000MTServer"`
   * Segundo `network_adapter`: `type = "hostonly"`, `device = "IntelPro1000MTServer"`, `host_interface = var.host_adapter`

### E. `outputs.tf`
Expón:
* `vm_names`: lista con los nombres de las VMs creadas (`virtualbox_vm.nodes[*].name`).
* `vm_ips`: lista con las direcciones IPv4 asignadas en la interfaz Host-Only (`virtualbox_vm.nodes[*].network_adapter[1].ipv4_address`).

---

## 5. Flujo de Ejecución y Criterios de Aceptación (Verification)
Ejecuta los siguientes pasos de forma autónoma y corrige cualquier error de sintaxis, ruta o permisos hasta completarlos:

1. **Generación de código:** Crea todos los ficheros en `~/vbox-iac-lab/`.
2. **Inicialización y Planificación:** Ejecuta `terraform init` y `terraform plan` (o `tofu init` / `tofu plan`) verificando cero errores.
3. **Despliegue:** Ejecuta `terraform apply -auto-approve`.
4. **Verificación en Hipervisor y Red:**
   * Ejecuta `VBoxManage list runningvms` y confirma que `rke2-lab-01` y `rke2-lab-02` aparecen en ejecución.
   * Obtén las IPs de salida con `terraform output` y verifica conectividad SSH (`ssh -o StrictHostKeyChecking=no devops@<IP> "hostname && uname -a"`).
5. **Plan B automático (Contingencia):** Si el proveedor comunitario `terra-farm/virtualbox` falla al leer la IP desde Windows o presenta bloqueos con la imagen `.box`, genera automáticamente en `~/vbox-iac-lab/vagrant-fallback/` un `Vagrantfile` equivalente con las mismas especificaciones (2 nodos, NAT + Host-Only, provisioning SSH) y valídalo con `vagrant up`.