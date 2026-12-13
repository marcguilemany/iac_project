output "provider_name" {
  value = "kvm-libvirt"
}

output "environment" {
  value = "pre"
}

output "vms" {
  description = "Inventario de máquinas creadas en PRE."
  value       = module.stack.vms
}
