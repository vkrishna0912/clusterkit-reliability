output "cluster_name" {
  value = module.eks.cluster_name
}

output "kubeconfig_command" {
  value = "aws eks update-kubeconfig --region ${var.region} --name ${module.eks.cluster_name}"
}

output "argocd_url" {
  value = "https://${local.argocd_host}"
}

output "argocd_admin_password_command" {
  value = "kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d; echo"
}

output "grafana_url" {
  value = "https://${local.grafana_host}"
}

output "grafana_admin_password_command" {
  value = "kubectl -n monitoring get secret grafana-admin -o jsonpath='{.data.admin-password}' | base64 -d; echo"
}

output "telemetry_buckets" {
  value = { for k, b in aws_s3_bucket.telemetry : k => b.bucket }
}

output "vpc_id" {
  value = module.vpc.vpc_id
}

output "nat_public_ips" {
  description = "Egress IPs of the hub. Phase 3 can restrict workload clusters' API endpoints to these."
  value       = module.vpc.nat_public_ips
}
