output "provider_name" {
  value = "vsphere"
}

output "environment" {
  value = "pro"
}

output "vms" {
  description = "Inventario de máquinas creadas en PRO."
  value       = module.stack.vms
}
