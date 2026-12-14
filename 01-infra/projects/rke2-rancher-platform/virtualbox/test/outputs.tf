output "provider_name" {
  value = "virtualbox"
}

output "environment" {
  value = "test"
}

output "vbox_environment" {
  value = module.stack.vbox_environment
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
