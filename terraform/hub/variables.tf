variable "region" {
  type    = string
  default = "us-east-1"
}

variable "name" {
  description = "Name of the hub cluster and prefix for its resources."
  type        = string
  default     = "clusterkit-hub"
}

variable "kubernetes_version" {
  type    = string
  default = "1.34" # matches ClusterKit's workload clusters
}

variable "vpc_cidr" {
  description = "Hub VPC range. Kept apart from ClusterKit's workload VPCs in case they are ever peered."
  type        = string
  default     = "10.80.0.0/16"
}

variable "public_access_cidrs" {
  description = "Who can reach the hub's Kubernetes API. Narrow this to your own IP."
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "admin_principal_arns" {
  description = "Extra IAM principals given cluster admin (the principal running Terraform already is)."
  type        = list(string)
  default     = []
}

# ---- Nodes ------------------------------------------------------------------

variable "node_instance_types" {
  description = "Several similar types so Spot has more capacity pools to draw from."
  type        = list(string)
  default     = ["t3.large", "t3a.large", "m5.large", "m6i.large"]
}

variable "use_spot" {
  type    = bool
  default = true
}

variable "node_min" {
  type    = number
  default = 2
}

variable "node_max" {
  type    = number
  default = 4
}

# ---- DNS and TLS ------------------------------------------------------------

variable "base_domain" {
  description = "Hub services live under this domain, e.g. ops.example.com -> argocd.ops.example.com, grafana.ops.example.com."
  type        = string
}

variable "route53_zone_id" {
  description = "Hosted zone that contains base_domain (ClusterKit's route53_zone_id)."
  type        = string
}

variable "letsencrypt_email" {
  type = string
}

variable "letsencrypt_staging" {
  description = "Use Let's Encrypt staging while iterating, to stay clear of production rate limits."
  type        = bool
  default     = true
}

# ---- GitOps -----------------------------------------------------------------

variable "gitops_repo_url" {
  description = "HTTPS URL of this repository. Argo CD reads gitops/ from it (public repo, or add credentials; see README)."
  type        = string
}

variable "gitops_revision" {
  type    = string
  default = "main"
}

variable "argocd_chart_version" {
  type    = string
  default = "10.20.4" # Argo CD v3.6
}

variable "argocd_apps_chart_version" {
  type    = string
  default = "2.0.10"
}

# ---- Telemetry storage ------------------------------------------------------

variable "telemetry_bucket_expiry_days" {
  description = "Safety net under Loki/Tempo retention: S3 deletes anything older than this."
  type        = number
  default     = 30
}
