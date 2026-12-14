output "provider_name" {
  value = "docker-k3d"
}

output "environment" {
  value = "test"
}

output "kubeconfigs" {
  description = "Kubeconfigs exportados para Fases 3 y 4."
  value = {
    mgmt     = module.stack.clusters["rancher-mgmt-test"].kubeconfig_path
    workload = module.stack.clusters["rke2-workload-test"].kubeconfig_path
  }
}

output "rancher_node" {
  description = "Nodo de gestión Rancher (contrato común Fase 1)."
  value = {
    name     = "rancher-mgmt-test-01"
    ip_mgmt  = module.stack.clusters["rancher-mgmt-test"].server_ip
    ip_dmz   = module.stack.clusters["rancher-mgmt-test"].server_ip
    mac_dmz  = module.stack.clusters["rancher-mgmt-test"].server_mac
    ssh_user = var.ssh_user
  }
}

output "rke2_nodes" {
  description = "Nodos simulados del clúster RKE2 en k3d (contrato común Fase 1)."
  value = [
    for idx in [1, 2, 3] : {
      name     = "rke2-node-test-0${idx}"
      ip_mgmt  = module.stack.clusters["rke2-workload-test"].server_ip
      ip_dmz   = module.stack.clusters["rke2-workload-test"].server_ip
      ip_lan   = module.stack.clusters["rke2-workload-test"].server_ip
      mac_dmz  = module.stack.clusters["rke2-workload-test"].server_mac
      mac_lan  = module.stack.clusters["rke2-workload-test"].server_mac
      roles    = ["etcd", "controlplane", "worker"]
      ssh_user = var.ssh_user
    }
  ]
}
