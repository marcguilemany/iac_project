# ==============================================================================
# Proyecto: rke2-rancher-platform | Proveedor: KVM/libvirt | Entorno: TEST (KVM/libvirt)
# ==============================================================================

terraform {
  required_version = ">= 1.6.0"

  required_providers {
    libvirt = {
      source  = "dmacvicar/libvirt"
      version = "~> 0.8"
    }
  }
}

provider "libvirt" {
  uri = var.libvirt_uri
}

module "stack" {
  source = "../../../../modules/kvm-libvirt/stack"

  storage_pool = var.storage_pool
  bridge_dmz   = var.bridge_dmz
  bridge_lan   = var.bridge_lan
  iso_path     = var.iso_path
  ssh_user     = var.ssh_user
  vms          = var.vms
}
