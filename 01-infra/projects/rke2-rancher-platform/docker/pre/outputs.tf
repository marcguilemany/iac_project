output "provider_name" {
  value = "docker-k3d"
}

output "environment" {
  value = "pre"
}

output "kubeconfigs" {
  description = "Kubeconfigs exportados para Fases 3 y 4."
  value = {
    mgmt     = module.stack.clusters["rancher-mgmt-pre"].kubeconfig_path
    workload = module.stack.clusters["rke2-workload-pre"].kubeconfig_path
  }
}

output "rancher_node" {
  description = "Nodo de gestión Rancher (contrato común Fase 1)."
  value = {
    name     = "rancher-mgmt-pre-01"
    ip_mgmt  = module.stack.clusters["rancher-mgmt-pre"].server_ip
    ip_dmz   = module.stack.clusters["rancher-mgmt-pre"].server_ip
    mac_dmz  = module.stack.clusters["rancher-mgmt-pre"].server_mac
    ssh_user = var.ssh_user
  }
}

output "rke2_nodes" {
  description = "Nodos simulados del clúster RKE2 en k3d (contrato común Fase 1)."
  value = [
    for idx in [1, 2, 3] : {
      name     = "rke2-node-pre-0${idx}"
      ip_mgmt  = module.stack.clusters["rke2-workload-pre"].server_ip
      ip_dmz   = module.stack.clusters["rke2-workload-pre"].server_ip
      ip_lan   = module.stack.clusters["rke2-workload-pre"].server_ip
      mac_dmz  = module.stack.clusters["rke2-workload-pre"].server_mac
      mac_lan  = module.stack.clusters["rke2-workload-pre"].server_mac
      roles    = ["etcd", "controlplane", "worker"]
      ssh_user = var.ssh_user
    }
  ]
}
