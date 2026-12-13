# ==============================================================================
# Plantilla de entorno PRO (VMware vSphere)
# Llama a un único módulo `stack` (internamente orquesta network+image+storage+compute).
# ==============================================================================

terraform {
  required_version = ">= 1.6.0"

  required_providers {
    vsphere = {
      source  = "hashicorp/vsphere"
      version = "~> 2.10"
    }
  }
}

provider "vsphere" {
  user                 = var.vsphere_user
  password             = var.vsphere_password
  vsphere_server       = var.vsphere_server
  allow_unverified_ssl = var.vsphere_allow_unverified_ssl
}

module "stack" {
  source = "../../../modules/vsphere/stack"

  datacenter            = var.datacenter
  compute_cluster       = var.compute_cluster
  datastore             = var.datastore
  vm_folder             = var.vm_folder
  manage_dvs_portgroups = var.manage_dvs_portgroups
  dvs_name              = var.dvs_name
  portgroup_dmz_name    = var.portgroup_dmz_name
  portgroup_dmz_vlan_id = var.portgroup_dmz_vlan_id
  portgroup_lan_name    = var.portgroup_lan_name
  portgroup_lan_vlan_id = var.portgroup_lan_vlan_id
  iso_datastore         = var.iso_datastore
  iso_path              = var.iso_path
  ssh_user              = var.ssh_user
  vms                   = var.vms
}
