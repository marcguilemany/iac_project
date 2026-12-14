# Fase 2 — Instalación Autónoma del Sistema Operativo (`02-os-provisioning/`)

Provee la instalación desatendida (*Zero-Touch Provisioning*) de **SLES 16 SP1** (y compatibilidad con **SLES 15 SP7**) para los 4 nodos de la plataforma (`rancher-mgmt-01` y `rke2-node-01..03`).

## Contenido
- **[autoyast.xml](autoyast.xml)**: perfil AutoYaST limpio (sin credenciales SCC ni paquetes de escritorio/HANA), adaptado para SLES 16 SP1 / 15 SP7 y SUSE Manager 5.0.
- **[agama-sles16.json](agama-sles16.json)**: perfil nativo **Agama** para instalaciones directas de **SLES 16 / 16 SP1**.
- **[build-iso.sh](build-iso.sh)**: inyecta el perfil elegido y `~/.ssh/id_ed25519.pub` en una ISO oficial de SLES usando `xorriso` para arranque autónomo en VirtualBox o VMware vSphere.
- **[suse-manager-5/setup-pxe-cobbler.sh](suse-manager-5/setup-pxe-cobbler.sh)**: automatiza el alta del perfil PXE/DHCP (`/29`) en Cobbler dentro de SUSE Manager 5.0 mediante `mgrctl`.

## Uso rápido en Laboratorio (VirtualBox)
1. Genera la ISO desatendida en WSL2:
   ```bash
   # Modo AutoYaST (SLES 15 SP7 o compatibilidad AutoYaST en SLES 16 SP1)
   SLES16_ISO_PATH=/mnt/c/ISOs/SLES-16-SP1.iso ./02-os-provisioning/build-iso.sh --out /mnt/c/ISOs/sles16-ztp.iso

   # Modo Agama nativo (SLES 16 SP1)
   ./02-os-provisioning/build-iso.sh --mode agama --iso /mnt/c/ISOs/SLES-16-SP1.iso --out /mnt/c/ISOs/sles16-ztp.iso
   ```
2. En `01-infra/projects/rke2-rancher-platform/virtualbox/test/terraform.tfvars`, indica:
   ```hcl
   iso_path  = "C:\\ISOs\\sles16-ztp.iso"
   start_vms = true
   ```
3. Ejecuta **`01b - Infra: Plan`** y **`01c - Infra: Apply`** en Semaphore UI para adjuntar la ISO y arrancar las 4 VMs.
