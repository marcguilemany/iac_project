output "provider_name" {
  value = "virtualbox"
}

output "environment" {
  value = "test"
}

output "vms" {
  description = "Inventario de máquinas creadas en TEST."
  value       = module.stack.vms
}
