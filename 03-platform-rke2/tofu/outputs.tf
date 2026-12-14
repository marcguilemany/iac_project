# ==============================================================================
# Outputs de Fase 3 (`03-platform-rke2/tofu/`)
# ==============================================================================

output "cluster_id" {
  description = "ID interno del clúster RKE2 en Rancher."
  value       = rancher2_cluster_v2.rke2_prod.cluster_v1_id
}

output "cluster_name" {
  description = "Nombre del clúster RKE2 creado en Rancher."
  value       = rancher2_cluster_v2.rke2_prod.name
}

output "insecure_node_command" {
  description = "Comando de registro para unir nodos RKE2 (usado por Ansible en Fase 3.3)."
  value       = try(rancher2_cluster_v2.rke2_prod.cluster_registration_token[0].insecure_node_command, "")
  sensitive   = true
}

output "fleet_gitrepo_manifest" {
  description = "Ruta al manifiesto GitRepo de Fleet generado."
  value       = local_file.fleet_gitrepo_manifest.filename
}
