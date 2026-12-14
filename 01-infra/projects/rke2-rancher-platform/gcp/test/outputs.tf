output "provider_name" {
  value = "gcp"
}

output "environment" {
  value = "test"
}

output "networks" {
  description = "Identificadores de las VPCs y subredes DMZ/LAN en GCP."
  value       = module.stack.networks
}

output "rancher_node" {
  description = "Nodo de gestión Rancher (contrato común Fase 1)."
  value       = module.stack.vms["rancher-mgmt-test-01"]
}

output "rke2_nodes" {
  description = "Lista de nodos RKE2 HA (contrato común Fase 1)."
  value = [
    for name, vm in module.stack.vms : vm
    if vm.group == "rke2_cluster"
  ]
}
