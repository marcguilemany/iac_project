# ==============================================================================
# Plantilla de entorno TEST (VirtualBox en WSL2)
# Llama a un único módulo `stack` (internamente orquesta network+image+storage+compute).
# ==============================================================================

terraform {
  required_version = ">= 1.6.0"
}

module "stack" {
  source = "../../../modules/virtualbox/stack"

  vboxmanage_bin       = var.vboxmanage_bin
  vm_base_folder       = var.vm_base_folder
  iso_path             = var.iso_path
  hostonly_dmz_adapter = var.hostonly_dmz_adapter
  hostonly_lan_adapter = var.hostonly_lan_adapter
  start_vms            = var.start_vms
  ssh_user             = var.ssh_user
  vms                  = var.vms
}
