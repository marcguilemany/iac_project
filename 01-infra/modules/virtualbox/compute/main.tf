# ==============================================================================
# Módulo: virtualbox/compute
# Ensambla las VMs consumiendo los outputs de los módulos `network`, `image`
# y `storage`.
# ==============================================================================

terraform {
  required_version = ">= 1.6.0"

  required_providers {
    null = {
      source  = "hashicorp/null"
      version = "~> 3.2"
    }
  }
}

variable "vbox_bin" {
  description = "Ruta al ejecutable VBoxManage (output de virtualbox/network)."
  type        = string
}

variable "dmz_adapter" {
  description = "Adaptador Host-Only DMZ (output de virtualbox/network)."
  type        = string
}

variable "lan_adapter" {
  description = "Adaptador Host-Only LAN (output de virtualbox/network)."
  type        = string
}

variable "base_folder" {
  description = "Carpeta base opcional para registrar las VMs."
  type        = string
  default     = ""
}

variable "os_type" {
  description = "Tipo de SO guest (output de virtualbox/image)."
  type        = string
}

variable "iso_path" {
  description = "Ruta a la ISO de arranque (output de virtualbox/image)."
  type        = string
  default     = ""
}

variable "disk_paths" {
  description = "Mapa de rutas de discos .vdi por VM (output de virtualbox/storage)."
  type        = map(string)
}

variable "start_vms" {
  description = "Arrancar las VMs en modo headless tras crearlas."
  type        = bool
  default     = false
}

variable "ssh_user" {
  description = "Usuario SSH por defecto."
  type        = string
  default     = "devops"
}

variable "vms" {
  description = "Definición de cómputo y red por máquina virtual."
  type = map(object({
    cpus             = number
    ram_mb           = number
    disk_gb          = number
    ip_mgmt          = string
    ip_dmz           = string
    ip_lan           = optional(string, "")
    mac_dmz          = string
    mac_lan          = optional(string, "")
    enable_lan_nic   = optional(bool, false)
    promiscuous_mode = optional(bool, false)
    group            = optional(string, "nodes")
    roles            = optional(list(string), [])
  }))
}

resource "null_resource" "vm" {
  for_each = var.vms

  triggers = {
    vbox_bin         = var.vbox_bin
    vm_name          = each.key
    os_type          = var.os_type
    cpus             = tostring(each.value.cpus)
    ram_mb           = tostring(each.value.ram_mb)
    disk_path        = var.disk_paths[each.key]
    dmz_adapter      = var.dmz_adapter
    lan_adapter      = var.lan_adapter
    mac_dmz_raw      = replace(upper(each.value.mac_dmz), ":", "")
    mac_lan_raw      = replace(upper(each.value.mac_lan), ":", "")
    enable_lan_nic   = tostring(each.value.enable_lan_nic)
    promiscuous_mode = tostring(each.value.promiscuous_mode)
    base_folder      = var.base_folder
    iso_path         = var.iso_path
    start_vms        = tostring(var.start_vms)
  }

  provisioner "local-exec" {
    interpreter = ["bash", "-euo", "pipefail", "-c"]
    command     = <<-EOT
      VBOX="${self.triggers.vbox_bin}"
      VM="${self.triggers.vm_name}"

      if "$VBOX" list vms | tr -d '\r' | grep -q "\"$VM\""; then
        echo "[INFO] La VM $VM ya existe en VirtualBox; se omite creación."
        exit 0
      fi

      if [[ -n "${self.triggers.base_folder}" ]]; then
        "$VBOX" createvm --name "$VM" --ostype "${self.triggers.os_type}" --basefolder "${self.triggers.base_folder}" --register
      else
        "$VBOX" createvm --name "$VM" --ostype "${self.triggers.os_type}" --register
      fi

      "$VBOX" modifyvm "$VM" \
        --cpus "${self.triggers.cpus}" \
        --memory "${self.triggers.ram_mb}" \
        --vram 32 \
        --graphicscontroller vmsvga \
        --firmware efi \
        --ioapic on \
        --rtcuseutc on \
        --boot1 dvd --boot2 disk --boot3 none --boot4 none

      # NIC1: NAT | NIC2: Host-Only principal (DMZ)
      "$VBOX" modifyvm "$VM" \
        --nic1 nat --nictype1 virtio \
        --nic2 hostonly --nictype2 virtio \
        --hostonlyadapter2 "${self.triggers.dmz_adapter}" \
        --macaddress2 "${self.triggers.mac_dmz_raw}"

      if [[ "${self.triggers.promiscuous_mode}" == "true" ]]; then
        "$VBOX" modifyvm "$VM" --nicpromisc2 allow-all
      fi

      # NIC3 opcional: Host-Only LAN privada
      if [[ "${self.triggers.enable_lan_nic}" == "true" ]]; then
        "$VBOX" modifyvm "$VM" \
          --nic3 hostonly --nictype3 virtio \
          --hostonlyadapter3 "${self.triggers.lan_adapter}" \
          --macaddress3 "${self.triggers.mac_lan_raw}"
        if [[ "${self.triggers.promiscuous_mode}" == "true" ]]; then
          "$VBOX" modifyvm "$VM" --nicpromisc3 allow-all
        fi
      fi

      # Adjuntar disco .vdi creado por el módulo virtualbox/storage
      "$VBOX" storagectl "$VM" --name "SATA" --add sata --controller IntelAhci --portcount 2 --bootable on
      "$VBOX" storageattach "$VM" --storagectl "SATA" --port 0 --device 0 --type hdd --medium "${self.triggers.disk_path}"

      # Montar ISO del módulo virtualbox/image
      "$VBOX" storagectl "$VM" --name "IDE" --add ide --controller PIIX4 --bootable on
      if [[ -n "${self.triggers.iso_path}" ]]; then
        "$VBOX" storageattach "$VM" --storagectl "IDE" --port 0 --device 0 --type dvddrive --medium "${self.triggers.iso_path}"
      else
        "$VBOX" storageattach "$VM" --storagectl "IDE" --port 0 --device 0 --type dvddrive --medium emptydrive
      fi

      if [[ "${self.triggers.start_vms}" == "true" ]]; then
        "$VBOX" startvm "$VM" --type headless
      fi
    EOT
  }

  provisioner "local-exec" {
    when        = destroy
    interpreter = ["bash", "-euo", "pipefail", "-c"]
    command     = <<-EOT
      VBOX="${self.triggers.vbox_bin}"
      VM="${self.triggers.vm_name}"
      if "$VBOX" list runningvms | tr -d '\r' | grep -q "\"$VM\""; then
        "$VBOX" controlvm "$VM" poweroff || true
        sleep 2
      fi
      if "$VBOX" list vms | tr -d '\r' | grep -q "\"$VM\""; then
        # Desadjuntar el disco antes de eliminar la VM para que su ciclo de vida lo gestione `storage`
        "$VBOX" storageattach "$VM" --storagectl "SATA" --port 0 --device 0 --type hdd --medium none 2>/dev/null || true
        "$VBOX" unregistervm "$VM" --delete
      fi
    EOT
  }
}

output "vms" {
  description = "Mapa de VMs aprovisionadas con su metadata."
  value = {
    for name, vm in var.vms : name => {
      name     = name
      ip_mgmt  = vm.ip_mgmt
      ip_dmz   = vm.ip_dmz
      ip_lan   = vm.ip_lan
      mac_dmz  = vm.mac_dmz
      mac_lan  = vm.mac_lan
      group    = vm.group
      roles    = vm.roles
      ssh_user = var.ssh_user
    }
  }
  depends_on = [null_resource.vm]
}
